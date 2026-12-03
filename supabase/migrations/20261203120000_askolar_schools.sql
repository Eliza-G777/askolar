-- =====================================================================
-- Askolar schools: every school is its own private space. Safe to run again.
--
--  • Each person belongs to at most one school (profiles.school_id). Independent people belong to none.
--  • School teachers and school admins see only their own school's people, classes, courses, exams and results.
--    Before this, every teacher had a platform-wide view; that now belongs to the platform admin alone.
--  • A school admin (a teacher with the school_admin membership) customizes the school's public site
--    (askolar.com/<school>), its pages and notices, approves teachers and manages the school's people.
--  • The platform admin turns a school request into a school with one call (approve_school_request).
-- =====================================================================

-- ---------- Which school each person belongs to ----------
do $$
begin
  if not exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'profiles' and column_name = 'school_id') then
    alter table public.profiles add column school_id uuid references public.schools on delete set null;
    -- one time only: everyone who was in the one school so far stays in it
    update public.profiles p set school_id = public.default_school()
     where not p.independent and (p.role in ('student','teacher','admin')
        or (p.role = 'pending' and not exists (select 1 from public.school_requests r where r.user_id = p.id)));
  end if;
end $$;
create index if not exists profiles_school on public.profiles (school_id, role);

-- ---------- Helpers (all read the caller's own profile) ----------
create or replace function public.my_school() returns uuid
language sql stable security definer set search_path = public as $$
  select school_id from profiles where id = auth.uid()
$$;
create or replace function public.is_teacher_role() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select role in ('teacher','admin','educator') from profiles where id = auth.uid()), false)
$$;
-- staff of this school: its teachers and admins, and the platform admin
create or replace function public.staff_in(p_school uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select public.is_admin() or (p_school is not null and exists (
    select 1 from profiles where id = auth.uid() and role in ('teacher','admin') and school_id = p_school))
$$;
-- the school's own admins (and the platform admin)
create or replace function public.school_admin_of(p_school uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select public.is_platform_admin() or (p_school is not null and public.my_school() = p_school
    and public.has_school_role(p_school, array['school_admin']))
$$;
-- the student is in one of this teacher's classes (only for people who teach)
create or replace function public.teaches_student(p_user uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and public.is_teacher_role() and exists (
    select 1 from class_members m join classes c on c.id = m.class_id
    where m.user_id = p_user and m.role = 'student' and c.owner_id = auth.uid())
$$;
-- a teacher may see this person: same school, or a student in one of their classes
create or replace function public.staff_sees_user(p_user uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select public.is_admin() or public.teaches_student(p_user) or exists (
    select 1 from profiles me join profiles t on t.school_id = me.school_id
    where me.id = auth.uid() and me.role in ('teacher','admin') and me.school_id is not null and t.id = p_user)
$$;
create or replace function public.staff_of_class(p_class uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from classes c where c.id = p_class
    and (public.staff_in(c.school_id) or (c.owner_id = auth.uid() and public.is_teacher_role())))
$$;
create or replace function public.staff_of_course(p_course uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from courses c where c.id = p_course
    and (public.staff_in(c.school_id) or (c.created_by = auth.uid() and public.is_teacher_role())))
$$;
create or replace function public.staff_of_exam(p_exam uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from exams e where e.id = p_exam
    and (public.staff_in(e.school_id) or (e.created_by = auth.uid() and public.is_teacher_role())))
$$;
create or replace function public.staff_of_challenge(p_challenge uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from challenges c where c.id = p_challenge and public.staff_of_class(c.class_id))
$$;
create or replace function public.course_visible(p_course uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select public.staff_of_course(p_course) or exists (select 1 from courses c where c.id = p_course and c.published
    and (c.school_id is null or c.school_id = public.my_school()))
$$;

-- New school content belongs to the school of the person who makes it
alter table public.classes    alter column school_id set default public.my_school();
alter table public.courses    alter column school_id set default public.my_school();
alter table public.exams      alter column school_id set default public.my_school();
alter table public.news       alter column school_id set default public.my_school();
alter table public.challenges alter column school_id set default public.my_school();
alter table public.reports    alter column school_id set default public.my_school();

-- ---------- Memberships follow the profile's school ----------
create or replace function public.sync_role_memberships(p_user uuid) returns void
language plpgsql security definer set search_path = public as $$
declare r text; s uuid;
begin
  select role, school_id into r, s from profiles where id = p_user;
  delete from memberships where user_id = p_user and source = 'role';
  -- a person who left a school is no longer its admin
  delete from memberships where user_id = p_user and source = 'manual' and school_id is not null and school_id is distinct from s;
  if r is null or r = 'pending' then return; end if;
  insert into memberships (user_id, school_id, role, source, created_by)
  select p_user, x.school_id, x.role, 'role', null
  from (values
    ('admin',   null::uuid, 'platform_admin'),
    ('admin',   s,          'school_admin'),
    ('teacher', s,          'teacher'),
    ('student', s,          'student'),
    ('parent',  null::uuid, 'parent'),
    ('tutor',   null::uuid, 'tutor')
  ) as x(profile_role, school_id, role)
  where x.profile_role = r and (x.school_id is not null or x.role in ('platform_admin','parent','tutor'))
  on conflict do nothing;
end $$;
revoke execute on function public.sync_role_memberships(uuid) from public, anon, authenticated;
create or replace function public.profiles_role_sync() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' or new.role is distinct from old.role or new.independent is distinct from old.independent
     or new.school_id is distinct from old.school_id then
    perform public.sync_role_memberships(new.id);
  end if;
  return new;
end $$;
drop trigger if exists profiles_role_sync on public.profiles;
create trigger profiles_role_sync after insert or update of role, independent, school_id on public.profiles
  for each row execute function public.profiles_role_sync();
do $$ begin
  -- one time: sync everyone once school_id exists (only rows that are out of step)
  perform public.sync_role_memberships(p.id) from public.profiles p
   where p.role in ('teacher','student') and p.school_id is not null
     and not exists (select 1 from public.memberships m where m.user_id = p.id and m.school_id = p.school_id and m.source = 'role');
end $$;

-- Only the platform admin, the server or a database function may move someone between schools
-- (security invoker on purpose: current_user is the caller for a direct update, and the owner inside a function)
create or replace function public.protect_independent() returns trigger
language plpgsql security invoker set search_path = public as $$
begin
  if (new.independent is distinct from old.independent or new.school_id is distinct from old.school_id)
     and current_user in ('authenticated', 'anon') and not public.is_admin() then
    raise exception 'Only an admin can change this';
  end if;
  return new;
end $$;
drop trigger if exists profiles_protect_independent on public.profiles;
create trigger profiles_protect_independent before update on public.profiles for each row execute function public.protect_independent();

-- ---------- Every "teacher" rule is now limited to the teacher's own school ----------
drop policy if exists "profiles read" on public.profiles;
create policy "profiles read" on public.profiles for select using (id = auth.uid() or public.staff_sees_user(id));
drop policy if exists "profiles staff update" on public.profiles;
create policy "profiles staff update" on public.profiles for update
  using (public.is_admin() or (role = 'student' and public.staff_sees_user(id)))
  with check (public.is_admin() or (role = 'student' and public.staff_sees_user(id)));

drop policy if exists "ai usage read" on public.ai_usage;
create policy "ai usage read" on public.ai_usage for select using (user_id = auth.uid() or public.staff_sees_user(user_id));
drop policy if exists "attempts read" on public.attempts;
create policy "attempts read" on public.attempts for select using (user_id = auth.uid() or public.staff_of_exam(exam_id) or public.staff_sees_user(user_id));
drop policy if exists "badges read" on public.badges;
create policy "badges read" on public.badges for select using (user_id = auth.uid() or public.staff_sees_user(user_id));
drop policy if exists "badges staff" on public.badges;
create policy "badges staff" on public.badges for all using (public.staff_of_class(class_id)) with check (public.staff_of_class(class_id));
drop policy if exists "certificates read" on public.certificates;
create policy "certificates read" on public.certificates for select using (user_id = auth.uid() or public.staff_sees_user(user_id));
drop policy if exists "cv read" on public.cv_profiles;
create policy "cv read" on public.cv_profiles for select using (user_id = auth.uid() or public.staff_sees_user(user_id));
drop policy if exists "progress read" on public.lab_progress;
create policy "progress read" on public.lab_progress for select using (user_id = auth.uid() or public.staff_sees_user(user_id));
drop policy if exists "reports read" on public.lab_reports;
create policy "reports read" on public.lab_reports for select using (user_id = auth.uid() or public.staff_sees_user(user_id));
drop policy if exists "lesson progress read" on public.lesson_progress;
create policy "lesson progress read" on public.lesson_progress for select using (user_id = auth.uid() or public.staff_of_course(course_id) or public.staff_sees_user(user_id));
drop policy if exists "projects read" on public.projects;
create policy "projects read" on public.projects for select using (user_id = auth.uid() or public.staff_sees_user(user_id));
drop policy if exists "ratings read" on public.ratings;
create policy "ratings read" on public.ratings for select using (user_id = auth.uid() or public.staff_sees_user(user_id));

drop policy if exists "blog read" on public.blog_posts;
create policy "blog read" on public.blog_posts for select using (published or user_id = auth.uid() or public.staff_sees_user(user_id));
drop policy if exists "blog staff hide" on public.blog_posts;
create policy "blog staff hide" on public.blog_posts for update using (public.staff_sees_user(user_id));
drop policy if exists "blog staff delete" on public.blog_posts;
create policy "blog staff delete" on public.blog_posts for delete using (public.staff_sees_user(user_id));
drop policy if exists "blogc read" on public.blog_comments;
create policy "blogc read" on public.blog_comments for select
  using (exists (select 1 from blog_posts b where b.id = post_id and (b.published or b.user_id = auth.uid() or public.staff_sees_user(b.user_id))));
drop policy if exists "blogc del" on public.blog_comments;
create policy "blogc del" on public.blog_comments for delete using (user_id = auth.uid() or public.staff_sees_user(user_id));

drop policy if exists "classes read" on public.classes;
create policy "classes read" on public.classes for select using (public.staff_in(school_id) or public.is_class_member(id));
drop policy if exists "classes staff" on public.classes;
create policy "classes staff" on public.classes for all using (public.staff_in(school_id)) with check (public.staff_in(school_id));
drop policy if exists "members read" on public.class_members;
create policy "members read" on public.class_members for select using (public.staff_of_class(class_id) or user_id = auth.uid() or public.is_class_member(class_id));
drop policy if exists "members staff add" on public.class_members;
create policy "members staff add" on public.class_members for insert with check (public.staff_of_class(class_id));
drop policy if exists "members remove" on public.class_members;
create policy "members remove" on public.class_members for delete using (public.staff_of_class(class_id) or user_id = auth.uid());
drop policy if exists "posts read" on public.class_posts;
create policy "posts read" on public.class_posts for select using (public.staff_of_class(class_id) or public.is_class_member(class_id));
drop policy if exists "posts staff" on public.class_posts;
create policy "posts staff" on public.class_posts for all using (public.staff_of_class(class_id)) with check (public.staff_of_class(class_id));
drop policy if exists "comments read" on public.post_comments;
create policy "comments read" on public.post_comments for select
  using (exists (select 1 from class_posts p where p.id = post_id and (public.staff_of_class(p.class_id) or public.is_class_member(p.class_id))));
drop policy if exists "comments add" on public.post_comments;
create policy "comments add" on public.post_comments for insert
  with check (author_id = auth.uid() and exists (select 1 from class_posts p where p.id = post_id and (public.staff_of_class(p.class_id) or public.is_class_member(p.class_id))));
drop policy if exists "comments remove" on public.post_comments;
create policy "comments remove" on public.post_comments for delete
  using (author_id = auth.uid() or exists (select 1 from class_posts p where p.id = post_id and public.staff_of_class(p.class_id)));
drop policy if exists "likes read" on public.post_likes;
create policy "likes read" on public.post_likes for select
  using (exists (select 1 from class_posts p where p.id = post_id and (public.staff_of_class(p.class_id) or public.is_class_member(p.class_id))));
drop policy if exists "likes add" on public.post_likes;
create policy "likes add" on public.post_likes for insert
  with check (user_id = auth.uid() and exists (select 1 from class_posts p where p.id = post_id and (public.staff_of_class(p.class_id) or public.is_class_member(p.class_id))));

drop policy if exists "challenges read" on public.challenges;
create policy "challenges read" on public.challenges for select using (public.staff_of_class(class_id) or public.is_class_member(class_id));
drop policy if exists "challenges staff" on public.challenges;
create policy "challenges staff" on public.challenges for all using (public.staff_of_class(class_id)) with check (public.staff_of_class(class_id));
drop policy if exists "keys staff" on public.challenge_keys;
create policy "keys staff" on public.challenge_keys for all using (public.staff_of_challenge(challenge_id)) with check (public.staff_of_challenge(challenge_id));
drop policy if exists "subs read" on public.challenge_submissions;
create policy "subs read" on public.challenge_submissions for select using (user_id = auth.uid() or public.staff_of_challenge(challenge_id));
drop policy if exists "subs staff" on public.challenge_submissions;
create policy "subs staff" on public.challenge_submissions for update using (public.staff_of_challenge(challenge_id)) with check (public.staff_of_challenge(challenge_id));
drop policy if exists "subs staff delete" on public.challenge_submissions;
create policy "subs staff delete" on public.challenge_submissions for delete using (public.staff_of_challenge(challenge_id));

drop policy if exists "courses read" on public.courses;
create policy "courses read" on public.courses for select using (auth.uid() is not null and public.course_visible(id));
drop policy if exists "courses staff" on public.courses;
create policy "courses staff" on public.courses for all using (public.staff_in(school_id)) with check (public.staff_in(school_id));
drop policy if exists "lessons staff" on public.lessons;
create policy "lessons staff" on public.lessons for all using (public.staff_of_course(course_id)) with check (public.staff_of_course(course_id));
drop policy if exists "assignments read" on public.assignments;
create policy "assignments read" on public.assignments for select
  using ((published and auth.uid() is not null and public.course_visible(course_id)) or public.staff_of_course(course_id));
drop policy if exists "assignments staff" on public.assignments;
create policy "assignments staff" on public.assignments for all using (public.staff_of_course(course_id)) with check (public.staff_of_course(course_id));
drop policy if exists "submissions read" on public.submissions;
create policy "submissions read" on public.submissions for select
  using (user_id = auth.uid() or exists (select 1 from assignments a where a.id = assignment_id and public.staff_of_course(a.course_id)));
drop policy if exists "submissions grade" on public.submissions;
create policy "submissions grade" on public.submissions for update
  using (exists (select 1 from assignments a where a.id = assignment_id and public.staff_of_course(a.course_id)))
  with check (exists (select 1 from assignments a where a.id = assignment_id and public.staff_of_course(a.course_id)));

drop policy if exists "exams read" on public.exams;
create policy "exams read" on public.exams for select
  using ((published and auth.uid() is not null and (school_id is null or school_id = public.my_school())) or public.staff_of_exam(id));
drop policy if exists "exams staff" on public.exams;
create policy "exams staff" on public.exams for all using (public.staff_in(school_id)) with check (public.staff_in(school_id));
drop policy if exists "questions staff" on public.exam_questions;
create policy "questions staff" on public.exam_questions for all using (public.staff_of_exam(exam_id)) with check (public.staff_of_exam(exam_id));

drop policy if exists "news staff" on public.news;
create policy "news staff" on public.news for all using (public.staff_in(school_id)) with check (public.staff_in(school_id));

drop policy if exists "memberships read" on public.memberships;
create policy "memberships read" on public.memberships for select
  using (user_id = auth.uid() or public.school_admin_of(school_id) or public.is_platform_admin());

-- ---------- Functions: the same rule (small, exact edits, checked one by one) ----------
create or replace function public._askolar_patch(p_fn regprocedure, p_pairs text[]) returns void
language plpgsql as $$
declare def text := pg_get_functiondef(p_fn); i int;
begin
  for i in 1 .. array_length(p_pairs, 1) / 2 loop
    if position(p_pairs[2*i] in def) > 0 and position(p_pairs[2*i-1] in def) = 0 then continue; end if;   -- already done
    if position(p_pairs[2*i-1] in def) = 0 then raise exception 'Cannot patch %: text not found: %', p_fn, p_pairs[2*i-1]; end if;
    def := replace(def, p_pairs[2*i-1], p_pairs[2*i]);
  end loop;
  execute def;
end $$;
select public._askolar_patch('public.blog_get(uuid)', array['or is_staff())', 'or staff_sees_user(b.user_id))']);
select public._askolar_patch('public.blog_list(text)', array['or is_staff())', 'or staff_sees_user(b.user_id))']);
select public._askolar_patch('public.certificate_status(uuid)', array['not is_staff())', 'not staff_sees_user(uid))']);
select public._askolar_patch('public.class_leaderboard(uuid)', array['is_staff() or owns_class(p_class) or', 'staff_of_class(p_class) or']);
select public._askolar_patch('public.class_people(uuid)', array['case when is_staff() or owns_class(p_class) then', 'case when staff_of_class(p_class) then',
  '(is_staff() or is_class_member(p_class))', '(staff_of_class(p_class) or is_class_member(p_class))']);
select public._askolar_patch('public.display_name(uuid)', array['public.is_staff() or', 'public.staff_sees_user(p.id) or']);
select public._askolar_patch('public.guard_submission()', array[
  'public.is_staff() or (public.is_educator() and exists (select 1 from assignments a where a.id = new.assignment_id and public.owns_course(a.course_id)))',
  'exists (select 1 from assignments a where a.id = new.assignment_id and public.staff_of_course(a.course_id))']);
select public._askolar_patch('public.mark_submission(uuid,numeric,boolean,text)', array['(is_staff() or (is_educator() and owns_class(ch.class_id)))', 'staff_of_class(ch.class_id)']);
select public._askolar_patch('public.public_cv(text)', array['or is_staff() then', 'or staff_sees_user(p.id) then', 'or p.id = auth.uid() or is_staff())', 'or p.id = auth.uid() or staff_sees_user(p.id))']);
select public._askolar_patch('public.public_project(uuid)', array['or is_staff())', 'or staff_sees_user(x.user_id))']);
select public._askolar_patch('public.public_report(uuid)', array['or is_staff())', 'or staff_sees_user(r.user_id))']);
select public._askolar_patch('public.rate(text,text,integer,text)', array['(published or is_staff())', 'course_visible(id)']);
select public._askolar_patch('public.rating_details(text,text)', array['where is_staff() and', 'where staff_sees_user(r.user_id) and']);
select public._askolar_patch('public.reset_class_code(uuid)', array['(is_staff() or (is_educator() and owns_class(p_class)))', 'staff_of_class(p_class)']);
select public._askolar_patch('public.set_age_band(uuid,text)', array['(public.is_staff() and target.role', '(public.staff_sees_user(target.id) and target.role']);
select public._askolar_patch('public.submit_challenge(uuid,text,uuid,text)', array['and not is_staff()', 'and not staff_of_class(ch.class_id)']);
select public._askolar_patch('public.submit_exam(uuid,jsonb,timestamptz)', array['if e.id is null or not e.published then',
  'if e.id is null or not e.published or not (e.school_id is null or e.school_id = my_school() or staff_of_exam(e.id)) then']);
select public._askolar_patch('public.get_exam_paper(uuid)', array['(not e.published and not is_staff() and e.created_by is distinct from auth.uid())',
  'not (staff_of_exam(e.id) or (e.published and (e.school_id is null or e.school_id = my_school())))']);
select public._askolar_patch('public.save_course(jsonb,jsonb,jsonb)', array['and not is_staff() and not owns_course(v_id) then', 'and not staff_of_course(v_id) then']);
select public._askolar_patch('public.save_exam(jsonb,jsonb)', array['if v_id is not null and not is_staff() and not owns_exam(v_id) then', 'if v_id is not null and not staff_of_exam(v_id) then']);
select public._askolar_patch('public.audit_profile_change()', array['public.default_school())', 'coalesce(new.school_id, old.school_id))']);
select public._askolar_patch('public.audit_content_removed()', array[', public.default_school());', ', (select school_id from profiles where id = owner));']);
drop function public._askolar_patch(regprocedure, text[]);

-- Joining a class: a school's class is only for that school's people
create or replace function public.join_class(p_code text) returns classes
language plpgsql security definer set search_path = public as $$
declare c classes; me profiles;
begin
  select * into me from profiles where id = auth.uid();
  if me.id is null then raise exception 'Please log in'; end if;
  if me.role = 'pending' then raise exception 'Your account is waiting for approval.'; end if;
  select * into c from classes where code = upper(trim(p_code)) and not archived;
  if c.id is null then raise exception 'No class has that code. Check it with your teacher.'; end if;
  if c.school_id is not null and c.school_id is distinct from me.school_id and not is_admin() then
    raise exception 'This class belongs to another school on Askolar. Ask your teacher.';
  end if;
  insert into class_members (class_id, user_id, role)
  values (c.id, me.id, case when c.school_id is not null and staff_in(c.school_id) then 'teacher' else 'student' end) on conflict do nothing;
  return c;
end $$;

-- ---------- What a school can customize ----------
alter table public.schools add column if not exists tagline  text not null default '' check (length(tagline) <= 160);
alter table public.schools add column if not exists color    text not null default '#7c3aed' check (color ~ '^#[0-9a-fA-F]{6}$');
alter table public.schools add column if not exists accent   text not null default '#f59e0b' check (accent ~ '^#[0-9a-fA-F]{6}$');
alter table public.schools add column if not exists cover    text not null default '' check (length(cover) <= 600000 and (cover = '' or cover ~ '^https://' or cover ~ '^data:image/(png|jpeg|webp);base64,'));
alter table public.schools add column if not exists country  text not null default 'Ethiopia' check (length(country) <= 60);
alter table public.schools add column if not exists email    text not null default '' check (length(email) <= 120);
alter table public.schools add column if not exists phone    text not null default '' check (length(phone) <= 40);
alter table public.schools add column if not exists address  text not null default '' check (length(address) <= 200);
alter table public.schools add column if not exists website  text not null default '' check (website = '' or (website ~ '^https://' and length(website) <= 200));
alter table public.schools add column if not exists listed   boolean not null default true;     -- shown in the list of schools
alter table public.schools add column if not exists home     jsonb not null default '{"stats": true, "news": true, "clubs": true, "join": true}'::jsonb;
alter table public.schools add column if not exists teacher_requests boolean not null default true;   -- teachers may ask to join without the code
grant select on public.schools to anon, authenticated;

drop policy if exists "schools admin update" on public.schools;
create policy "schools admin update" on public.schools for update using (public.school_admin_of(id)) with check (public.school_admin_of(id));
drop policy if exists "schools read" on public.schools;
create policy "schools read" on public.schools for select using (status = 'active' or public.school_admin_of(id));

-- A school's own pages (About, Admissions, Clubs ...), written in simple formatting
create table if not exists public.school_pages (
  id          uuid primary key default gen_random_uuid(),
  school_id   uuid not null references public.schools on delete cascade,
  slug        text not null check (slug ~ '^[a-z0-9][a-z0-9-]{0,38}[a-z0-9]$' and slug not in ('news','join','login')),
  title       text not null check (length(trim(title)) between 1 and 80),
  body        text not null default '' check (length(body) <= 20000),
  position    int not null default 0,
  published   boolean not null default false,
  in_nav      boolean not null default true,
  created_by  uuid references public.profiles on delete set null default auth.uid(),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  unique (school_id, slug)
);
drop trigger if exists school_pages_touch on public.school_pages;
create trigger school_pages_touch before update on public.school_pages for each row execute function public.touch_updated_at();
alter table public.school_pages enable row level security;
drop policy if exists "school pages read" on public.school_pages;
create policy "school pages read" on public.school_pages for select
  using ((published and exists (select 1 from schools s where s.id = school_id and s.status = 'active')) or public.school_admin_of(school_id));
drop policy if exists "school pages admin" on public.school_pages;
create policy "school pages admin" on public.school_pages for all using (public.school_admin_of(school_id)) with check (public.school_admin_of(school_id));
grant select on public.school_pages to anon, authenticated;
grant insert, update, delete on public.school_pages to authenticated;
grant all on public.school_pages to service_role;

-- The school's teacher code: only its admins can see it; the sign-up server checks it
create table if not exists public.school_secrets (
  school_id     uuid primary key references public.schools on delete cascade,
  teacher_code  text not null unique check (teacher_code ~ '^[A-Z0-9]{6,12}$'),
  updated_at    timestamptz not null default now()
);
alter table public.school_secrets enable row level security;
drop policy if exists "school secrets admin read" on public.school_secrets;
create policy "school secrets admin read" on public.school_secrets for select using (public.school_admin_of(school_id));
revoke all on public.school_secrets from anon, authenticated;
grant select on public.school_secrets to authenticated;
grant all on public.school_secrets to service_role;
create or replace function public.gen_teacher_code() returns text
language plpgsql set search_path = public as $$
declare chars text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'; c text; i int;
begin
  loop
    c := 'T'; for i in 1..7 loop c := c || substr(chars, 1 + floor(random() * length(chars))::int, 1); end loop;
    exit when not exists (select 1 from school_secrets where teacher_code = c);
  end loop;
  return c;
end $$;
create or replace function public.school_new_secret() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into school_secrets (school_id, teacher_code) values (new.id, gen_teacher_code()) on conflict do nothing;
  return new;
end $$;
drop trigger if exists schools_secret on public.schools;
create trigger schools_secret after insert on public.schools for each row execute function public.school_new_secret();
-- schools that existed before (school 1 keeps the teacher code it already used, if it has one)
insert into public.school_secrets (school_id, teacher_code)
select s.id, case when s.id = public.default_school()
    and upper(coalesce((select value->>'code' from app_settings where key = 'teacher_code'), '')) ~ '^[A-Z0-9]{6,12}$'
    and not exists (select 1 from school_secrets x where x.teacher_code = upper((select value->>'code' from app_settings where key = 'teacher_code')))
  then upper((select value->>'code' from app_settings where key = 'teacher_code')) else public.gen_teacher_code() end
from public.schools s where not exists (select 1 from public.school_secrets x where x.school_id = s.id);

create or replace function public.reset_teacher_code(p_school uuid) returns text
language plpgsql security definer set search_path = public as $$
declare c text;
begin
  if not school_admin_of(p_school) then raise exception 'Only the school''s admins can do this'; end if;
  c := gen_teacher_code();
  insert into school_secrets (school_id, teacher_code) values (p_school, c)
  on conflict (school_id) do update set teacher_code = excluded.teacher_code, updated_at = now();
  perform audit('school.teacher_code', 'school', p_school::text, '{}'::jsonb, p_school);
  return c;
end $$;

-- Numbers shown on a school's public site (counts only, never names)
create or replace function public.school_stats(p_school uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when exists (select 1 from schools where id = p_school and (status = 'active' or school_admin_of(p_school))) then jsonb_build_object(
    'students', (select count(*) from profiles where school_id = p_school and role = 'student'),
    'teachers', (select count(*) from profiles where school_id = p_school and role in ('teacher','admin')),
    'classes',  (select count(*) from classes where school_id = p_school and not archived),
    'courses',  (select count(*) from courses where school_id = p_school and published)) end
$$;

-- ---------- A school admin manages the school's people ----------
--   approve  a teacher who asked to join  → teacher        decline  → no longer waiting for this school
--   admin    a teacher becomes a school admin             unadmin  → back to teacher (a school keeps at least one admin)
--   remove   the person leaves the school (their classes pass to the admin; a student leaves the school's classes)
create or replace function public.set_school_member(p_user uuid, p_action text) returns void
language plpgsql security definer set search_path = public as $$
declare t profiles; s uuid;
begin
  select * into t from profiles where id = p_user;
  if t.id is null then raise exception 'User not found'; end if;
  s := t.school_id;
  if s is null or not school_admin_of(s) then raise exception 'Only the school''s admins can do this'; end if;
  if t.role = 'admin' and not is_platform_admin() then raise exception 'This account is managed by the Askolar team'; end if;
  perform set_config('brana.role_ok', '1', true);
  if p_action = 'approve' then
    if t.role <> 'pending' then raise exception 'This person is not waiting for approval'; end if;
    update profiles set role = 'teacher', independent = false where id = p_user;
  elsif p_action = 'decline' then
    if t.role <> 'pending' then raise exception 'This person is not waiting for approval'; end if;
    update profiles set school_id = null where id = p_user;
  elsif p_action = 'admin' then
    if t.role <> 'teacher' then raise exception 'Only a teacher of the school can be a school admin'; end if;
    insert into memberships (user_id, school_id, role, source, status) values (p_user, s, 'school_admin', 'manual', 'active')
    on conflict (user_id, coalesce(school_id, '00000000-0000-0000-0000-000000000000'::uuid), role) do update set status = 'active', source = 'manual';
  elsif p_action = 'unadmin' then
    if (select count(*) from memberships m join profiles p on p.id = m.user_id
         where m.school_id = s and m.role = 'school_admin' and m.status = 'active' and p.school_id = s and m.user_id <> p_user) = 0 then
      raise exception 'A school needs at least one admin. Make someone else an admin first.';
    end if;
    delete from memberships where user_id = p_user and school_id = s and role = 'school_admin' and source = 'manual';
  elsif p_action = 'remove' then
    if p_user = auth.uid() then raise exception 'You cannot remove yourself'; end if;
    update classes set owner_id = auth.uid() where owner_id = p_user and school_id = s;
    delete from class_members m using classes c where c.id = m.class_id and c.school_id = s and m.user_id = p_user;
    delete from memberships where user_id = p_user and school_id = s;
    update profiles set school_id = null, independent = (t.role = 'student'),
      role = case when t.role = 'student' then 'student' else 'pending' end where id = p_user;
  else raise exception 'Unknown action';
  end if;
  perform audit('school.member.' || p_action, 'profile', p_user::text, jsonb_build_object('username', t.username), s);
end $$;

-- ---------- The platform admin turns a school request into a school ----------
alter table public.school_requests add column if not exists school_id uuid references public.schools on delete set null;
create or replace function public.approve_school_request(p_request uuid, p_slug text, p_name text default null) returns uuid
language plpgsql security definer set search_path = public as $$
declare r school_requests; sid uuid; sl text := lower(trim(p_slug));
begin
  if not is_platform_admin() then raise exception 'Only the Askolar team can approve schools'; end if;
  select * into r from school_requests where id = p_request;
  if r.id is null then raise exception 'Request not found'; end if;
  if r.school_id is not null then return r.school_id; end if;
  if sl !~ '^[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$' then raise exception 'The address may use small letters, numbers and dashes (3 to 50).'; end if;
  if exists (select 1 from schools where slug = sl) then raise exception 'Another school already uses that address'; end if;
  insert into schools (slug, name, city, region, country, email, phone, status)
  values (sl, coalesce(nullif(trim(p_name), ''), r.school_name), r.city, r.region, coalesce(nullif(r.country, ''), 'Ethiopia'), r.email, r.phone, 'active')
  returning id into sid;
  if r.user_id is not null then
    perform set_config('brana.role_ok', '1', true);
    update profiles set role = 'teacher', school_id = sid, independent = false where id = r.user_id;
    insert into memberships (user_id, school_id, role, source, status) values (r.user_id, sid, 'school_admin', 'manual', 'active')
    on conflict (user_id, coalesce(school_id, '00000000-0000-0000-0000-000000000000'::uuid), role) do update set status = 'active';
    perform notify(r.user_id, 'school.ready', 'Your school is ready on Askolar', 'Open My school to set up your school''s site, pages and teachers.', '#my/school');
  end if;
  update school_requests set status = 'approved', school_id = sid where id = r.id;
  perform audit('school.create', 'school', sid::text, jsonb_build_object('name', r.school_name, 'slug', sl), sid);
  return sid;
end $$;

-- ---------- Signing up with a code: the class or the teacher code decides the school ----------
create or replace function public.finish_signup(p_code text) returns text
language plpgsql security definer set search_path = public as $$
declare me profiles; c classes; tcode text; sid uuid;
begin
  select * into me from profiles where id = auth.uid();
  if me.id is null then raise exception 'Log in first'; end if;
  if me.role <> 'pending' then return me.role; end if;
  select * into c from classes where upper(code) = upper(trim(p_code)) and not archived;
  if c.id is not null then
    perform set_config('brana.role_ok', '1', true);
    update profiles set role = 'student', school_id = c.school_id, independent = (c.school_id is null) where id = me.id;
    insert into class_members (class_id, user_id, role) values (c.id, me.id, 'student') on conflict do nothing;
    return 'student';
  end if;
  select school_id into sid from school_secrets where teacher_code = upper(trim(p_code));
  if sid is null then
    select value->>'code' into tcode from app_settings where key = 'teacher_code' and coalesce((value->>'enabled')::boolean, true);
    if coalesce(tcode, '') <> '' and upper(trim(p_code)) = upper(tcode) then sid := default_school(); end if;
  end if;
  if sid is not null then
    perform set_config('brana.role_ok', '1', true);
    update profiles set role = 'teacher', school_id = sid, independent = false where id = me.id;
    return 'teacher';
  end if;
  raise exception 'That code is not right. Ask your teacher for your class code.';
end $$;

-- ---------- Permissions ----------
grant execute on function public.my_school(), public.is_teacher_role(), public.staff_in(uuid), public.school_admin_of(uuid), public.staff_sees_user(uuid),
  public.staff_of_class(uuid), public.staff_of_course(uuid), public.staff_of_exam(uuid), public.staff_of_challenge(uuid), public.course_visible(uuid),
  public.school_stats(uuid) to anon, authenticated, service_role;
grant execute on function public.reset_teacher_code(uuid), public.set_school_member(uuid, text), public.approve_school_request(uuid, text, text) to authenticated, service_role;
revoke execute on function public.reset_teacher_code(uuid), public.set_school_member(uuid, text), public.approve_school_request(uuid, text, text) from anon, public;
revoke execute on function public.school_new_secret(), public.gen_teacher_code() from public, anon, authenticated;
notify pgrst, 'reload schema';
