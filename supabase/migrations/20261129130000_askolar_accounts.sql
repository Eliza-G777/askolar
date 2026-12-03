-- =====================================================================
-- Askolar accounts: independent teachers, independent students and school requests. Safe to run again.
--
--  • An independent teacher (profiles.role = 'educator') is not school staff. They create their own classes,
--    courses, exams and challenges, and see only the students who joined one of their classes: never the
--    rest of the platform. School teachers ('teacher') and admins keep the school-wide view they had.
--  • An independent student (profiles.independent = true) learns on their own or in an independent teacher's
--    class, and belongs to no school.
--  • A school asks to join through a school request; the platform admin follows it up. School spaces
--    themselves (askolar.com/<school>) arrive in the next phase.
-- =====================================================================

-- ---------- Account types ----------
alter table public.profiles drop constraint if exists profiles_role_check;
alter table public.profiles add constraint profiles_role_check
  check (role in ('student','teacher','admin','pending','parent','tutor','educator'));
alter table public.profiles add column if not exists independent boolean not null default false;

create or replace function public.is_educator() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select role = 'educator' from profiles where id = auth.uid()), false)
$$;
-- the class was made by this person (school staff and independent teachers alike)
create or replace function public.owns_class(p_class uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and exists (select 1 from classes where id = p_class and owner_id = auth.uid())
$$;
-- the student is in one of this person's classes
create or replace function public.teaches_student(p_user uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and exists (
    select 1 from class_members m join classes c on c.id = m.class_id
    where m.user_id = p_user and m.role = 'student' and c.owner_id = auth.uid())
$$;
create or replace function public.owns_exam(p_exam uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and exists (select 1 from exams where id = p_exam and created_by = auth.uid())
$$;
create or replace function public.owns_course(p_course uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and exists (select 1 from courses where id = p_course and created_by = auth.uid())
$$;

-- An independent teacher's classes, courses, exams and challenges belong to no school
create or replace function public.educator_no_school() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if public.is_educator() then new.school_id := null; end if;
  return new;
end $$;
drop trigger if exists classes_educator_school on public.classes;
create trigger classes_educator_school before insert on public.classes for each row execute function public.educator_no_school();
drop trigger if exists courses_educator_school on public.courses;
create trigger courses_educator_school before insert on public.courses for each row execute function public.educator_no_school();
drop trigger if exists exams_educator_school on public.exams;
create trigger exams_educator_school before insert on public.exams for each row execute function public.educator_no_school();
drop trigger if exists challenges_educator_school on public.challenges;
create trigger challenges_educator_school before insert on public.challenges for each row execute function public.educator_no_school();

-- Independent people have no school membership (platform-wide roles such as parent or tutor still count)
create or replace function public.sync_role_memberships(p_user uuid) returns void
language plpgsql security definer set search_path = public as $$
declare r text; ind boolean;
begin
  select role, independent into r, ind from profiles where id = p_user;
  delete from memberships where user_id = p_user and source = 'role';
  if r is null or r = 'pending' then return; end if;
  insert into memberships (user_id, school_id, role, source, created_by)
  select p_user, x.school_id, x.role, 'role', null
  from (values
    ('admin',   null::uuid,               'platform_admin'),
    ('admin',   public.default_school(),  'school_admin'),
    ('teacher', public.default_school(),  'teacher'),
    ('student', public.default_school(),  'student'),
    ('parent',  null::uuid,               'parent'),
    ('tutor',   null::uuid,               'tutor')
  ) as x(profile_role, school_id, role)
  where x.profile_role = r and (x.school_id is null or not coalesce(ind, false))
  on conflict do nothing;
end $$;
revoke execute on function public.sync_role_memberships(uuid) from public, anon, authenticated;
create or replace function public.profiles_role_sync() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' or new.role is distinct from old.role or new.independent is distinct from old.independent then
    perform public.sync_role_memberships(new.id);
  end if;
  return new;
end $$;
drop trigger if exists profiles_role_sync on public.profiles;
create trigger profiles_role_sync after insert or update of role, independent on public.profiles
  for each row execute function public.profiles_role_sync();
-- only the server and admins decide whether an account is independent
create or replace function public.protect_independent() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.independent is distinct from old.independent
     and not public.is_admin() and coalesce(auth.jwt()->>'role', '') <> 'service_role' then
    raise exception 'Only an admin can change this';
  end if;
  return new;
end $$;
drop trigger if exists profiles_protect_independent on public.profiles;
create trigger profiles_protect_independent before update on public.profiles for each row execute function public.protect_independent();

-- ---------- What an independent teacher may do (always only their own) ----------
drop policy if exists "classes educator" on public.classes;
create policy "classes educator" on public.classes for all
  using (public.is_educator() and owner_id = auth.uid()) with check (public.is_educator() and owner_id = auth.uid());
drop policy if exists "members educator add" on public.class_members;
create policy "members educator add" on public.class_members for insert with check (public.is_educator() and public.owns_class(class_id));
drop policy if exists "members educator remove" on public.class_members;
create policy "members educator remove" on public.class_members for delete using (public.is_educator() and public.owns_class(class_id));
drop policy if exists "posts educator" on public.class_posts;
create policy "posts educator" on public.class_posts for all
  using (public.is_educator() and public.owns_class(class_id)) with check (public.is_educator() and public.owns_class(class_id));
drop policy if exists "comments educator remove" on public.post_comments;
create policy "comments educator remove" on public.post_comments for delete
  using (public.is_educator() and exists (select 1 from class_posts p where p.id = post_id and public.owns_class(p.class_id)));
drop policy if exists "challenges educator" on public.challenges;
create policy "challenges educator" on public.challenges for all
  using (public.is_educator() and public.owns_class(class_id)) with check (public.is_educator() and public.owns_class(class_id));
drop policy if exists "keys educator" on public.challenge_keys;
create policy "keys educator" on public.challenge_keys for all
  using (public.is_educator() and exists (select 1 from challenges c where c.id = challenge_id and public.owns_class(c.class_id)))
  with check (public.is_educator() and exists (select 1 from challenges c where c.id = challenge_id and public.owns_class(c.class_id)));
drop policy if exists "subs educator read" on public.challenge_submissions;
create policy "subs educator read" on public.challenge_submissions for select
  using (public.is_educator() and exists (select 1 from challenges c where c.id = challenge_id and public.owns_class(c.class_id)));
drop policy if exists "badges educator read" on public.badges;
create policy "badges educator read" on public.badges for select using (public.is_educator() and public.teaches_student(user_id));
drop policy if exists "profiles educator read" on public.profiles;
create policy "profiles educator read" on public.profiles for select using (public.is_educator() and public.teaches_student(id));
drop policy if exists "progress educator read" on public.lab_progress;
create policy "progress educator read" on public.lab_progress for select using (public.is_educator() and public.teaches_student(user_id));
drop policy if exists "certificates educator read" on public.certificates;
create policy "certificates educator read" on public.certificates for select using (public.is_educator() and public.teaches_student(user_id));
drop policy if exists "lesson progress educator read" on public.lesson_progress;
create policy "lesson progress educator read" on public.lesson_progress for select using (public.is_educator() and public.owns_course(course_id));
drop policy if exists "reports educator read" on public.lab_reports;
create policy "reports educator read" on public.lab_reports for select
  using (public.is_educator() and (
    exists (select 1 from challenge_submissions s join challenges c on c.id = s.challenge_id where s.report_id = lab_reports.id and public.owns_class(c.class_id))
    or (shared and public.teaches_student(user_id))));
drop policy if exists "exams educator" on public.exams;
create policy "exams educator" on public.exams for all
  using (public.is_educator() and created_by = auth.uid()) with check (public.is_educator() and created_by = auth.uid());
drop policy if exists "questions educator" on public.exam_questions;
create policy "questions educator" on public.exam_questions for all
  using (public.is_educator() and public.owns_exam(exam_id)) with check (public.is_educator() and public.owns_exam(exam_id));
drop policy if exists "attempts educator read" on public.attempts;
create policy "attempts educator read" on public.attempts for select using (public.is_educator() and public.owns_exam(exam_id));
drop policy if exists "courses educator" on public.courses;
create policy "courses educator" on public.courses for all
  using (public.is_educator() and created_by = auth.uid()) with check (public.is_educator() and created_by = auth.uid());
drop policy if exists "lessons educator" on public.lessons;
create policy "lessons educator" on public.lessons for all
  using (public.is_educator() and public.owns_course(course_id)) with check (public.is_educator() and public.owns_course(course_id));
drop policy if exists "assignments educator" on public.assignments;
create policy "assignments educator" on public.assignments for all
  using (public.is_educator() and public.owns_course(course_id)) with check (public.is_educator() and public.owns_course(course_id));
drop policy if exists "submissions educator read" on public.submissions;
create policy "submissions educator read" on public.submissions for select
  using (public.is_educator() and exists (select 1 from assignments a where a.id = assignment_id and public.owns_course(a.course_id)));
drop policy if exists "submissions educator grade" on public.submissions;
create policy "submissions educator grade" on public.submissions for update
  using (public.is_educator() and exists (select 1 from assignments a where a.id = assignment_id and public.owns_course(a.course_id)))
  with check (public.is_educator() and exists (select 1 from assignments a where a.id = assignment_id and public.owns_course(a.course_id)));

-- ---------- Functions that checked "school staff" now also accept the owner ----------
create or replace function public.guard_submission() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if public.is_staff() or (public.is_educator() and exists (select 1 from assignments a where a.id = new.assignment_id and public.owns_course(a.course_id))) then
    if tg_op = 'UPDATE' and (new.grade is distinct from old.grade or new.feedback is distinct from old.feedback) then
      new.graded_at := now(); new.graded_by := auth.uid();
    end if;
    return new;
  end if;
  if tg_op = 'INSERT' then
    new.grade := null; new.feedback := ''; new.graded_at := null; new.graded_by := null; new.submitted_at := now();
  else
    new.grade := old.grade; new.feedback := old.feedback; new.graded_at := old.graded_at; new.graded_by := old.graded_by;
    new.user_id := old.user_id; new.assignment_id := old.assignment_id; new.submitted_at := now();
  end if;
  return new;
end $$;

create or replace function public.save_exam(p_exam jsonb, p_questions jsonb) returns uuid
language plpgsql security definer set search_path = public as $$
declare v_id uuid;
begin
  if not (is_staff() or is_educator()) then raise exception 'Only teachers can save exams'; end if;
  v_id := nullif(p_exam->>'id', '')::uuid;
  if v_id is not null and not is_staff() and not owns_exam(v_id) then raise exception 'You can only change your own exams'; end if;
  if v_id is null then
    insert into exams (title, subject_id, grade, description, time_limit, pass_mark, max_attempts, published, created_by)
    values (p_exam->>'title', coalesce(p_exam->>'subject_id', ''), coalesce(p_exam->>'grade', ''),
            coalesce(p_exam->>'description', ''), coalesce((p_exam->>'time_limit')::int, 20),
            coalesce((p_exam->>'pass_mark')::int, 60), coalesce((p_exam->>'max_attempts')::int, 1),
            coalesce((p_exam->>'published')::boolean, false), auth.uid())
    returning id into v_id;
  else
    update exams set
      title = p_exam->>'title', subject_id = coalesce(p_exam->>'subject_id', ''), grade = coalesce(p_exam->>'grade', ''),
      description = coalesce(p_exam->>'description', ''), time_limit = coalesce((p_exam->>'time_limit')::int, 20),
      pass_mark = coalesce((p_exam->>'pass_mark')::int, 60), max_attempts = coalesce((p_exam->>'max_attempts')::int, 1),
      published = coalesce((p_exam->>'published')::boolean, false), updated_at = now()
    where id = v_id;
  end if;
  delete from exam_questions where exam_id = v_id;
  insert into exam_questions (exam_id, position, question, options, answer, points)
  select v_id, (q.ord - 1)::int, q.val->>'question', coalesce(q.val->'options', '[]'::jsonb),
         coalesce((q.val->>'answer')::int, 0), greatest(coalesce((q.val->>'points')::int, 1), 0)
  from jsonb_array_elements(coalesce(p_questions, '[]'::jsonb)) with ordinality as q(val, ord);
  return v_id;
end $$;

create or replace function public.get_exam_paper(p_exam uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare e exams; used int;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into e from exams where id = p_exam;
  if e.id is null or (not e.published and not is_staff() and e.created_by is distinct from auth.uid()) then raise exception 'This exam is not available'; end if;
  select count(*) into used from attempts where exam_id = p_exam and user_id = auth.uid();
  return jsonb_build_object(
    'exam', to_jsonb(e),
    'attempts_used', used,
    'questions', coalesce((select jsonb_agg(jsonb_build_object('id', q.id, 'question', q.question, 'options', q.options, 'points', q.points) order by q.position)
                           from exam_questions q where q.exam_id = p_exam), '[]'::jsonb));
end $$;

create or replace function public.save_course(p_course jsonb, p_lessons jsonb, p_assignments jsonb) returns uuid
language plpgsql security definer set search_path = public as $$
declare v_id uuid; v_item uuid; x jsonb; i int := 0; keep uuid[] := '{}';
begin
  if not (is_staff() or is_educator()) then raise exception 'Only teachers can save courses'; end if;
  v_id := nullif(p_course->>'id', '')::uuid;
  if v_id is not null and exists (select 1 from courses where id = v_id) and not is_staff() and not owns_course(v_id) then
    raise exception 'You can only change your own courses';
  end if;
  if v_id is null or not exists (select 1 from courses where id = v_id) then
    insert into courses (id, title, subject_id, grade, description, color, published, position)
    values (coalesce(v_id, gen_random_uuid()), p_course->>'title', coalesce(p_course->>'subject_id', ''), coalesce(p_course->>'grade', ''),
            coalesce(p_course->>'description', ''), coalesce(p_course->>'color', '#1f3f99'), coalesce((p_course->>'published')::boolean, false),
            coalesce((p_course->>'position')::int, 0))
    returning id into v_id;
  else
    update courses set title = p_course->>'title', subject_id = coalesce(p_course->>'subject_id', ''), grade = coalesce(p_course->>'grade', ''),
      description = coalesce(p_course->>'description', ''), color = coalesce(p_course->>'color', '#1f3f99'),
      published = coalesce((p_course->>'published')::boolean, false), position = coalesce((p_course->>'position')::int, 0)
    where id = v_id;
  end if;
  for x in select * from jsonb_array_elements(coalesce(p_lessons, '[]')) loop
    i := i + 1;
    insert into lessons (id, course_id, position, title, body, video_url, resources, lab_id, exam_id, minutes)
    values (coalesce(nullif(x->>'id', '')::uuid, gen_random_uuid()), v_id, i, x->>'title', coalesce(x->>'body', ''), coalesce(x->>'video_url', ''),
            coalesce(x->>'resources', ''), coalesce(x->>'lab_id', ''), nullif(x->>'exam_id', '')::uuid, coalesce((x->>'minutes')::int, 10))
    on conflict (id) do update set position = excluded.position, title = excluded.title, body = excluded.body, video_url = excluded.video_url,
      resources = excluded.resources, lab_id = excluded.lab_id, exam_id = excluded.exam_id, minutes = excluded.minutes
    returning id into v_item;
    keep := keep || v_item;
  end loop;
  delete from lessons where course_id = v_id and not (id = any(keep));
  keep := '{}'; i := 0;
  for x in select * from jsonb_array_elements(coalesce(p_assignments, '[]')) loop
    i := i + 1;
    insert into assignments (id, course_id, position, title, instructions, due_date, points, published)
    values (coalesce(nullif(x->>'id', '')::uuid, gen_random_uuid()), v_id, i, x->>'title', coalesce(x->>'instructions', ''),
            nullif(x->>'due_date', '')::date, coalesce((x->>'points')::int, 10), coalesce((x->>'published')::boolean, true))
    on conflict (id) do update set position = excluded.position, title = excluded.title, instructions = excluded.instructions,
      due_date = excluded.due_date, points = excluded.points, published = excluded.published
    returning id into v_item;
    keep := keep || v_item;
  end loop;
  delete from assignments where course_id = v_id and not (id = any(keep));
  return v_id;
end $$;

create or replace function public.class_people(p_class uuid) returns table (user_id uuid, full_name text, username text, grade text, role text, joined_at timestamptz)
language sql stable security definer set search_path = public as $$
  select m.user_id, p.full_name, case when is_staff() or owns_class(p_class) then p.username else '' end, p.grade, m.role, m.joined_at
  from class_members m join profiles p on p.id = m.user_id
  where m.class_id = p_class and (is_staff() or is_class_member(p_class))
  order by m.role desc, p.full_name
$$;

create or replace function public.class_leaderboard(p_class uuid)
returns table (user_id uuid, full_name text, labs int, exams int, certificates int, lessons int, points int)
language sql stable security definer set search_path = public as $$
  with allowed as (
    select 1 from classes c
    where c.id = p_class and (is_staff() or owns_class(p_class) or (is_class_member(p_class) and c.leaderboard))
  ), kids as (
    select m.user_id, p.full_name from class_members m join profiles p on p.id = m.user_id
    where m.class_id = p_class and m.role = 'student' and exists (select 1 from allowed)
  ), s as (
    select k.user_id, k.full_name,
      (select count(*) from lab_progress lp where lp.user_id = k.user_id and lp.completed)::int as labs,
      (select count(distinct a.exam_id) from attempts a where a.user_id = k.user_id and a.passed)::int as exams,
      (select count(*) from certificates ce where ce.user_id = k.user_id)::int as certificates,
      (select count(*) from lesson_progress l where l.user_id = k.user_id)::int as lessons
    from kids k
  )
  select user_id, full_name, labs, exams, certificates, lessons,
         labs * 10 + exams * 20 + certificates * 30 + lessons * 5 as points
  from s order by points desc, full_name
$$;

create or replace function public.reset_class_code(p_class uuid) returns text
language plpgsql security definer set search_path = public as $$
declare c text;
begin
  if not (is_staff() or (is_educator() and owns_class(p_class))) then raise exception 'Teachers only'; end if;
  c := gen_class_code(); update classes set code = c where id = p_class; return c;
end $$;

create or replace function public.mark_submission(p_id uuid, p_score numeric, p_passed boolean, p_feedback text default '')
returns void language plpgsql security definer set search_path = public as $$
declare s challenge_submissions; ch challenges;
begin
  select * into s from challenge_submissions where id = p_id;
  if s.id is null then raise exception 'Submission not found'; end if;
  select * into ch from challenges where id = s.challenge_id;
  if not (is_staff() or (is_educator() and owns_class(ch.class_id))) then raise exception 'Only teachers can mark'; end if;
  update challenge_submissions set score = p_score, passed = p_passed, feedback = left(coalesce(p_feedback, ''), 2000) where id = p_id returning * into s;
  if p_passed and ch.badge <> '' then insert into badges (user_id, name, challenge_id, class_id) values (s.user_id, ch.badge, ch.id, ch.class_id) on conflict (user_id, challenge_id) do nothing; end if;
end $$;

create or replace function public.display_name(p_user uuid) returns text
language sql stable security definer set search_path = public as $$
  select case
    when p.id = auth.uid() or public.is_staff() or public.is_platform_admin() or not public.is_minor(p.id)
      or public.is_guardian_of(p.id) or public.teaches_student(p.id)
      or exists (select 1 from memberships a join memberships b on a.school_id = b.school_id
                 where a.user_id = auth.uid() and b.user_id = p.id and a.status = 'active' and b.status = 'active')
    then p.full_name
    else trim(split_part(trim(p.full_name), ' ', 1) ||
         case when split_part(trim(p.full_name), ' ', 2) <> '' then ' ' || left(split_part(trim(p.full_name), ' ', 2), 1) || '.' else '' end)
  end
  from profiles p where p.id = p_user
$$;

-- ---------- Schools that ask to join ----------
create table if not exists public.school_requests (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid references public.profiles on delete set null,
  school_name   text not null check (length(trim(school_name)) between 2 and 120),
  city          text not null default '' check (length(city) <= 80),
  region        text not null default '' check (length(region) <= 80),
  country       text not null default '' check (length(country) <= 60),
  students      int check (students is null or students between 0 and 100000),
  contact_name  text not null default '' check (length(contact_name) <= 80),
  contact_role  text not null default '' check (length(contact_role) <= 80),
  phone         text not null default '' check (length(phone) <= 40),
  email         text not null default '' check (length(email) <= 120),
  message       text not null default '' check (length(message) <= 2000),
  status        text not null default 'new' check (status in ('new','contacted','approved','declined')),
  handled_by    uuid references public.profiles on delete set null,
  handled_at    timestamptz,
  created_at    timestamptz not null default now()
);
create index if not exists school_requests_status on public.school_requests (status, created_at desc);
alter table public.school_requests enable row level security;
drop policy if exists "school requests read" on public.school_requests;
create policy "school requests read" on public.school_requests for select using (user_id = auth.uid() or public.is_platform_admin());
drop policy if exists "school requests admin" on public.school_requests;
create policy "school requests admin" on public.school_requests for update using (public.is_platform_admin()) with check (public.is_platform_admin());
grant select, update on public.school_requests to authenticated;
grant all on public.school_requests to service_role;
revoke insert, delete on public.school_requests from anon, authenticated;   -- requests are made by the sign-up server
create or replace function public.audit_school_request() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status is distinct from old.status then
    new.handled_by := auth.uid(); new.handled_at := now();
    perform public.audit('school_request.' || new.status, 'school_request', new.id::text, jsonb_build_object('name', new.school_name), null);
  end if;
  return new;
end $$;
drop trigger if exists school_requests_audit on public.school_requests;
create trigger school_requests_audit before update of status on public.school_requests for each row execute function public.audit_school_request();

-- Each kind of sign-up can be switched off in Admin → Users
insert into public.app_settings (key, value) values ('educator_signup', '{"enabled": true}'), ('school_signup', '{"enabled": true}')
on conflict (key) do nothing;

-- ---------- Permissions ----------
grant execute on function public.is_educator(), public.owns_class(uuid), public.teaches_student(uuid), public.owns_exam(uuid), public.owns_course(uuid)
  to anon, authenticated, service_role;
revoke execute on function public.educator_no_school(), public.protect_independent(), public.audit_school_request(), public.profiles_role_sync(),
  public.guard_submission() from public, anon, authenticated;
notify pgrst, 'reload schema';
