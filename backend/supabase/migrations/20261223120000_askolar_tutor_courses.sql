-- =====================================================================
-- Askolar Tutor courses (phase 13). Run after 20261222120000_askolar_competitions.sql. Safe to run again.
-- A tutor builds a course with the same weeks, lectures, theatre, notes, questions and timetable as a school course.
--  • courses.tutor_id says the course is a tutor's. The database sets it; nobody can give it away or take it.
--  • Only the tutor (while not paused) and the Askolar team run it. Only students with an active place can open it,
--    and only while the Askolar team lists the tutor: pausing a tutor closes their courses at once.
--  • A place: the student (or a linked parent) asks and the tutor accepts, or the tutor invites a student whose
--    request for sessions they accepted and the student says yes. The student, a linked parent or the tutor can end it.
--  • Visitors see a course's description and titles, never its content or who is in it.
--  • Online only: in-person sessions stay with the parents' requests. No payments of any kind.
-- =====================================================================

alter table public.courses add column if not exists tutor_id uuid references public.profiles on delete cascade;
create index if not exists courses_tutor on public.courses (tutor_id) where tutor_id is not null;

-- ---------- Places ----------
create table if not exists public.course_members (
  course_id     uuid not null references public.courses on delete cascade,
  user_id       uuid not null references public.profiles on delete cascade,
  status        text not null check (status in ('requested', 'invited', 'active', 'declined', 'left', 'removed', 'stopped')),
                -- declined: no to a request or an invitation · left: by the student · removed: by the tutor · stopped: by a linked parent
  note          text not null default '' check (length(note) <= 500),
  agreed_at     timestamptz,                                              -- the safety rules were read (by the student or a parent)
  changed_by    uuid references public.profiles on delete set null,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  primary key (course_id, user_id)
);
create index if not exists course_members_user on public.course_members (user_id, status);

-- ---------- Who runs and who may open a tutor's course ----------
-- this tutor is listed by the Askolar team (their students may open the courses)
create or replace function public.tutor_is_open(p_tutor uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from tutor_profiles t join profiles p on p.id = t.user_id where t.user_id = p_tutor and t.status = 'approved' and p.role = 'tutor')
$$;
-- the person logged in is a tutor the Askolar team has not paused
create or replace function public.tutor_not_paused() returns boolean
language sql stable security definer set search_path = public as $$
  select public.is_tutor() and not exists (select 1 from tutor_profiles where user_id = auth.uid() and status = 'suspended')
$$;
create or replace function public.staff_of_course(p_course uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from courses c where c.id = p_course
    and (public.staff_in(c.school_id)
         or (c.tutor_id is null and c.created_by = auth.uid() and public.is_teacher_role())
         or (c.tutor_id = auth.uid() and public.tutor_not_paused())))
$$;
create or replace function public.course_visible(p_course uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select public.staff_of_course(p_course) or exists (
    select 1 from courses c where c.id = p_course and c.published and c.tutor_id is null
      and (c.school_id is null or c.school_id = public.my_school())
      and (not exists (select 1 from course_sections cs where cs.course_id = c.id)
           or public.staff_in(c.school_id)
           or exists (select 1 from course_sections cs join section_members sm on sm.section_id = cs.section_id
                      where cs.course_id = c.id and sm.user_id = auth.uid())))
  or exists (
    select 1 from courses c join course_members m on m.course_id = c.id and m.user_id = auth.uid() and m.status = 'active'
    where c.id = p_course and c.published and c.tutor_id is not null and public.tutor_is_open(c.tutor_id))
$$;
-- announcements go to the students with a place
create or replace function public.course_students(p_course uuid) returns setof uuid
language sql stable security definer set search_path = public as $$
  select p.id from courses c join profiles p on p.role = 'student'
  where c.id = p_course and c.published and c.school_id is not null and p.school_id = c.school_id
    and (not exists (select 1 from course_sections cs where cs.course_id = c.id)
         or exists (select 1 from course_sections cs join section_members sm on sm.section_id = cs.section_id where cs.course_id = c.id and sm.user_id = p.id))
  union
  select distinct lp.user_id from courses c join lesson_progress lp on lp.course_id = c.id
  where c.id = p_course and c.published and c.school_id is null and c.tutor_id is null
  union
  select m.user_id from courses c join course_members m on m.course_id = c.id and m.status = 'active'
  where c.id = p_course and c.published and c.tutor_id is not null
$$;
revoke execute on function public.course_students(uuid) from public, anon, authenticated;

create or replace function public.course_teacher_names(p_course uuid) returns table (id uuid, full_name text)
language sql stable security definer set search_path = public as $$
  select p.id, coalesce(nullif(p.full_name, ''), p.username) from profiles p
  where auth.uid() is not null and public.course_visible(p_course) and p.role in ('teacher', 'admin', 'educator', 'tutor')
    and (p.id in (select unnest(array[c.instructor_id, c.tutor_id]) from courses c where c.id = p_course)
         or p.id in (select lecturer_id from lessons where course_id = p_course and lecturer_id is not null))
$$;
revoke execute on function public.course_teacher_names(uuid) from public, anon;
grant execute on function public.course_teacher_names(uuid) to authenticated;

-- ---------- Ownership: set by the database, never by the page ----------
create or replace function public.guard_tutor_course() returns trigger
language plpgsql security definer set search_path = public as $$
declare trusted boolean := coalesce(auth.jwt()->>'role', '') = 'service_role' or auth.uid() is null;
begin
  if tg_op = 'UPDATE' then new.tutor_id := old.tutor_id;         -- a course never changes between a tutor's and a school's
  elsif public.is_tutor() then new.tutor_id := auth.uid();
  elsif not trusted then new.tutor_id := null; end if;
  if new.tutor_id is null then return new; end if;
  new.school_id := null; new.term_id := null;
  if tg_op = 'INSERT' or new.created_by is not null then new.created_by := new.tutor_id; end if;          -- empty only while the account is being deleted
  if tg_op = 'INSERT' or new.instructor_id is not null then new.instructor_id := new.tutor_id; end if;
  if not trusted and public.is_tutor() and not public.tutor_not_paused() then raise exception 'Your tutor profile is paused'; end if;
  if new.published and (tg_op = 'INSERT' or not old.published) and not public.tutor_is_open(new.tutor_id) then
    raise exception 'You can publish a course once the Askolar team lists your tutor profile. Save it as a draft until then.';
  end if;
  return new;
end $$;
drop trigger if exists courses_a_tutor_guard on public.courses;       -- "a": before the other guards of this table
create trigger courses_a_tutor_guard before insert or update on public.courses for each row execute function public.guard_tutor_course();

-- a tutor's lectures are online, so they have no room
create or replace function public.guard_tutor_lesson() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.room <> '' and exists (select 1 from courses where id = new.course_id and tutor_id is not null) then
    raise exception 'Tutor courses are online. In-person sessions are asked for by a parent in My requests.';
  end if;
  return new;
end $$;
drop trigger if exists lessons_tutor_guard on public.lessons;
create trigger lessons_tutor_guard before insert or update of room, course_id on public.lessons for each row execute function public.guard_tutor_lesson();

create or replace function public.tutor_course_changed() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'DELETE' then
    if old.tutor_id is not null and exists (select 1 from profiles where id = old.tutor_id) then
      insert into notifications (user_id, kind, title, body, link)
        select m.user_id, 'tutor.course.closed', 'A tutor course was closed', left(old.title, 200), '#my/tutors/places'
        from course_members m where m.course_id = old.id and m.status in ('active', 'requested', 'invited');
      perform audit('tutor.course.delete', 'course', old.id::text, jsonb_build_object('title', old.title), null);
    end if;
    return old;
  end if;
  if new.tutor_id is not null and ((tg_op = 'INSERT' and new.published) or (tg_op = 'UPDATE' and new.published is distinct from old.published)) then
    perform audit(case when new.published then 'tutor.course.publish' else 'tutor.course.unpublish' end, 'course', new.id::text, jsonb_build_object('title', new.title), null);
  end if;
  return new;
end $$;
drop trigger if exists courses_tutor_changed on public.courses;
create trigger courses_tutor_changed after insert or update on public.courses for each row execute function public.tutor_course_changed();
drop trigger if exists courses_tutor_deleted on public.courses;
create trigger courses_tutor_deleted before delete on public.courses for each row execute function public.tutor_course_changed();

-- ---------- Row-level security ----------
drop policy if exists "courses tutor" on public.courses;
create policy "courses tutor" on public.courses for all to authenticated
  using (tutor_id = auth.uid() and public.tutor_not_paused()) with check (tutor_id = auth.uid() and public.tutor_not_paused());

alter table public.course_members enable row level security;
drop policy if exists "course members read" on public.course_members;
create policy "course members read" on public.course_members for select to authenticated
  using (user_id = auth.uid() or public.is_guardian_of(user_id) or public.staff_of_course(course_id));
revoke all on public.course_members from anon, authenticated;          -- changes only through the functions below
grant select on public.course_members to authenticated;
grant all on public.course_members to service_role;

-- work in a tutor's course can be handed in only by its students
create or replace function public.can_hand_in(p_assignment uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select not exists (select 1 from assignments a join courses c on c.id = a.course_id
    where a.id = p_assignment and c.tutor_id is not null and not (a.published and public.course_visible(c.id)) and not public.staff_of_course(c.id))
$$;
drop policy if exists "submissions tutor course" on public.submissions;
create policy "submissions tutor course" on public.submissions as restrictive for insert to authenticated with check (public.can_hand_in(assignment_id));
drop policy if exists "submissions tutor course edit" on public.submissions;
create policy "submissions tutor course edit" on public.submissions as restrictive for update to authenticated
  using (public.can_hand_in(assignment_id)) with check (public.can_hand_in(assignment_id));

-- ---------- Saving and marking: the same functions, now also for the course's tutor ----------
create or replace function public._askolar_patch(p_fn regprocedure, p_pairs text[]) returns void
language plpgsql as $$
declare def text := pg_get_functiondef(p_fn); i int;
begin
  for i in 1 .. array_length(p_pairs, 1) / 2 loop
    if position(p_pairs[2*i] in def) > 0 then continue; end if;   -- already done
    if position(p_pairs[2*i-1] in def) = 0 then raise exception 'Cannot patch %: text not found: %', p_fn, p_pairs[2*i-1]; end if;
    def := replace(def, p_pairs[2*i-1], p_pairs[2*i]);
  end loop;
  execute def;
end $$;
select public._askolar_patch('public.save_course_v2(jsonb,jsonb,jsonb,jsonb,jsonb)',
  array['(is_staff() or is_educator())', '(is_staff() or is_educator() or tutor_not_paused())']);
-- the mark of the course's own teacher is kept (an independent teacher's marks were dropped since the activities update)
select public._askolar_patch('public.guard_submission()', array['if public.is_staff() then',
  'if public.is_staff() or exists (select 1 from assignments a where a.id = new.assignment_id and public.staff_of_course(a.course_id)) then']);
drop function public._askolar_patch(regprocedure, text[]);

-- ---------- What everyone may read about a tutor's course ----------
create or replace function public.tutor_course_card(c public.courses) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', c.id, 'title', c.title, 'subject_id', c.subject_id, 'grade', c.grade, 'description', c.description, 'color', c.color, 'logo', to_jsonb(c)->'logo',
    'meets', c.meets, 'published', c.published, 'tutor_id', c.tutor_id, 'tutor_username', p.username, 'tutor_name', p.full_name,
    'open', c.published and public.tutor_is_open(c.tutor_id),
    'weeks', (select count(*) from course_units u where u.course_id = c.id), 'lectures', (select count(*) from lessons l where l.course_id = c.id),
    'students', (select count(*) from course_members m where m.course_id = c.id and m.status = 'active'))
  from profiles p where p.id = c.tutor_id
$$;
-- the published courses of listed tutors (of one tutor, when named)
create or replace function public.tutor_courses(p_username text default null) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(public.tutor_course_card(c) order by c.created_at desc), '[]'::jsonb)
  from courses c join profiles p on p.id = c.tutor_id join tutor_profiles t on t.user_id = c.tutor_id
  where c.published and t.status = 'approved' and t.listed and p.role = 'tutor' and (p_username is null or p.username = lower(trim(p_username)))
$$;
-- one course: its syllabus and the titles of its weeks and lectures, and the visitor's own (or children's) places
create or replace function public.tutor_course_page(p_course uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select public.tutor_course_card(c) || jsonb_build_object('syllabus', c.syllabus, 'mine', public.staff_of_course(c.id),
    'units', coalesce((select jsonb_agg(jsonb_build_object('id', u.id, 'title', u.title, 'summary', u.summary, 'starts_on', u.starts_on) order by u.position) from course_units u where u.course_id = c.id), '[]'::jsonb),
    'lessons', coalesce((select jsonb_agg(jsonb_build_object('unit_id', l.unit_id, 'title', l.title, 'kind', l.kind, 'minutes', l.minutes) order by l.position) from lessons l where l.course_id = c.id), '[]'::jsonb),
    'places', coalesce((select jsonb_agg(jsonb_build_object('user_id', m.user_id, 'status', m.status)) from course_members m
                        where m.course_id = c.id and auth.uid() is not null and (m.user_id = auth.uid() or public.is_guardian_of(m.user_id))), '[]'::jsonb))
  from courses c left join tutor_profiles t on t.user_id = c.tutor_id
  where c.id = p_course and c.tutor_id is not null and ((c.published and t.listed and public.tutor_is_open(c.tutor_id)) or public.staff_of_course(c.id)
    or (c.published and exists (select 1 from course_members m where m.course_id = c.id and auth.uid() is not null and (m.user_id = auth.uid() or public.is_guardian_of(m.user_id))
                 and m.status in ('requested', 'invited', 'active'))))
$$;

-- ---------- Places: asking, inviting, answering, ending ----------
create or replace function public.tell_guardians(p_student uuid, p_kind text, p_title text, p_body text) returns void
language plpgsql security definer set search_path = public as $$
declare g record;
begin
  for g in select guardian_id from guardianships where student_id = p_student and status = 'active' and guardian_id is distinct from auth.uid() loop
    perform notify(g.guardian_id, p_kind, p_title, p_body, '#my/tutors/places');
  end loop;
end $$;

-- A student asks for a place, or a parent asks for a linked child
create or replace function public.ask_tutor_course(p_course uuid, p_agree boolean default false, p_note text default '', p_student uuid default null) returns text
language plpgsql security definer set search_path = public as $$
declare c courses; m course_members; s uuid := coalesce(p_student, auth.uid()); by_parent boolean; st text;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  by_parent := s <> auth.uid();
  if by_parent and not is_guardian_of(s) then raise exception 'You can ask only for yourself or a child linked to your account'; end if;
  if not exists (select 1 from profiles where id = s and role = 'student') then raise exception 'Courses are for students. A parent asks for a linked child.'; end if;
  if not coalesce(p_agree, false) then raise exception 'Read and accept the safety rules first'; end if;
  perform pg_advisory_xact_lock(hashtext('tutor-place-' || s::text));
  select * into c from courses where id = p_course and published and tutor_id is not null;
  select * into m from course_members where course_id = p_course and user_id = s;
  -- a tutor who hides their profile takes no new requests, but an invitation still counts
  if c.id is null or not tutor_is_open(c.tutor_id) or (m.status is distinct from 'invited' and not exists (select 1 from tutor_profiles where user_id = c.tutor_id and listed)) then
    raise exception 'This course is not open';
  end if;
  if m.status = 'active' then raise exception 'This student already has a place'; end if;
  if m.status = 'requested' then raise exception 'You already asked. Wait for the tutor to answer.'; end if;
  if m.status = 'removed' then raise exception 'The tutor ended this place. Ask the tutor to invite you again.'; end if;
  if m.status = 'stopped' and not by_parent then raise exception 'A parent ended this place, so a parent has to ask again'; end if;
  if m.status is distinct from 'invited' and (select count(*) from course_members where user_id = s and status = 'requested') >= 5 then
    raise exception 'You have 5 requests waiting for an answer. Wait for a tutor to reply first.';
  end if;
  st := case when m.status = 'invited' then 'active' else 'requested' end;        -- an invitation is the tutor's yes
  insert into course_members (course_id, user_id, status, note, agreed_at, changed_by) values (c.id, s, st, left(trim(coalesce(p_note, '')), 500), now(), auth.uid())
  on conflict (course_id, user_id) do update set status = excluded.status, note = excluded.note, agreed_at = now(), changed_by = auth.uid(), updated_at = now();
  perform notify(c.tutor_id, case st when 'active' then 'tutor.course.joined' else 'tutor.course.request' end,
    case st when 'active' then 'A student accepted your invitation' else 'A student asks for a place in your course' end, c.title, '#my/tutors/courses/' || c.id);
  perform tell_guardians(s, 'tutor.course.guardian', case st when 'active' then 'Your child joined a tutor course' else 'Your child asked for a place in a tutor course' end, c.title);
  if by_parent then perform notify(s, 'tutor.course.asked', 'A parent asked for a place for you', c.title, '#my/tutors/places'); end if;
  return st;
end $$;

-- The tutor invites someone whose request for sessions they accepted. A student gets an invitation; a parent gets
-- a message with the course, and asks for the child themself.
create or replace function public.invite_tutor_course(p_course uuid, p_request uuid) returns text
language plpgsql security definer set search_path = public as $$
declare c courses; r tutor_requests; m course_members;
begin
  select * into c from courses where id = p_course and tutor_id = auth.uid();
  if c.id is null or not tutor_not_paused() then raise exception 'Course not found'; end if;
  if not c.published then raise exception 'Publish the course first'; end if;
  if not tutor_is_open(c.tutor_id) then raise exception 'This course is not open'; end if;
  select * into r from tutor_requests where id = p_request and tutor_id = auth.uid() and status in ('accepted', 'completed');
  if r.id is null then raise exception 'You can invite only people whose request for sessions you accepted'; end if;
  if (select role from profiles where id = r.requester_id) <> 'student' then
    if exists (select 1 from notifications where user_id = r.requester_id and kind = 'tutor.course.invited' and link = '#tutor-course/' || c.id and created_at > now() - interval '7 days') then
      raise exception 'You told this family about the course in the last 7 days';
    end if;
    perform notify(r.requester_id, 'tutor.course.invited', 'A tutor invites your child to a course', c.title, '#tutor-course/' || c.id);
    return 'told';
  end if;
  perform pg_advisory_xact_lock(hashtext('tutor-place-' || r.requester_id::text));
  select * into m from course_members where course_id = c.id and user_id = r.requester_id;
  if m.status = 'active' then raise exception 'This student already has a place'; end if;
  if m.status = 'invited' then raise exception 'You already invited this student'; end if;
  if m.status = 'requested' then raise exception 'This student already asked: accept the request'; end if;
  if m.status = 'stopped' then raise exception 'A parent ended this place, so a parent has to ask again'; end if;
  if m.status = 'declined' and m.changed_by = m.user_id and m.updated_at > now() - interval '7 days' then raise exception 'This student said no. You can invite again after 7 days.'; end if;
  insert into course_members (course_id, user_id, status, changed_by) values (c.id, r.requester_id, 'invited', auth.uid())
  on conflict (course_id, user_id) do update set status = 'invited', note = '', agreed_at = null, changed_by = auth.uid(), updated_at = now();
  perform notify(r.requester_id, 'tutor.course.invited', 'A tutor invites you to a course', c.title, '#tutor-course/' || c.id);
  perform tell_guardians(r.requester_id, 'tutor.course.guardian', 'A tutor invited your child to a course', c.title);
  return 'invited';
end $$;

-- Answering and ending. The tutor: accept, decline, take back an invitation, remove. The student: say no, leave. A linked parent: stop.
create or replace function public.set_course_place(p_course uuid, p_user uuid, p_status text) returns void
language plpgsql security definer set search_path = public as $$
declare c courses; m course_members; side text;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into m from course_members where course_id = p_course and user_id = p_user for update;
  select * into c from courses where id = p_course;
  side := case when m.user_id is null then null when m.user_id = auth.uid() then 'student'
    when c.tutor_id = auth.uid() and tutor_not_paused() then 'tutor' when is_guardian_of(m.user_id) then 'parent' when is_platform_admin() then 'tutor' end;
  if side is null then raise exception 'Place not found'; end if;
  if not coalesce(case side
    when 'tutor' then (m.status = 'requested' and p_status in ('active', 'declined')) or (m.status = 'invited' and p_status = 'declined') or (m.status = 'active' and p_status = 'removed')
    when 'student' then (m.status = 'invited' and p_status = 'declined') or (m.status in ('active', 'requested') and p_status = 'left')
    else m.status in ('active', 'requested', 'invited') and p_status = 'stopped' end, false) then
    raise exception 'That change is not possible now';
  end if;
  if p_status = 'active' and not (c.published and tutor_is_open(c.tutor_id)) then raise exception 'This course is not open'; end if;
  update course_members set status = p_status, changed_by = auth.uid(), updated_at = now() where course_id = p_course and user_id = p_user;
  if side = 'tutor' then
    perform notify(p_user, case p_status when 'active' then 'tutor.course.accepted' when 'declined' then 'tutor.course.declined' else 'tutor.course.ended' end,
      case when p_status = 'active' then 'You have a place in a tutor course' when m.status = 'invited' then 'A tutor took back an invitation' when p_status = 'declined' then 'The tutor could not give you a place' else 'Your place in a tutor course ended' end,
      c.title, case when p_status = 'active' then '#course-' || c.id else '#my/tutors/places' end);
    if m.status <> 'invited' then
      perform tell_guardians(p_user, 'tutor.course.guardian', case p_status when 'active' then 'Your child has a place in a tutor course' when 'declined' then 'The tutor could not give your child a place' else 'Your child''s place in a tutor course ended' end, c.title);
    end if;
  else
    perform notify(c.tutor_id, 'tutor.course.ended', case when p_status = 'declined' then 'A student said no to your invitation' when m.status = 'requested' then 'A student took back a request' else 'A student left your course' end, c.title, '#my/tutors/courses/' || c.id);
    if side = 'parent' then perform notify(p_user, 'tutor.course.ended', 'A parent ended your place in a tutor course', c.title, '#my/tutors/places'); end if;
  end if;
  if p_status in ('removed', 'stopped') then perform audit('tutor.course.' || p_status, 'course', c.id::text, jsonb_build_object('user', p_user, 'was', m.status), null); end if;
end $$;

-- The students of one course, for its tutor: a child's name is shortened, as everywhere for tutors
create or replace function public.tutor_course_people(p_course uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when public.staff_of_course(p_course) and exists (select 1 from courses where id = p_course and tutor_id is not null) then
    coalesce((select jsonb_agg(jsonb_build_object('user_id', m.user_id, 'name', display_name(m.user_id), 'grade', p.grade, 'status', m.status, 'note', m.note, 'updated_at', m.updated_at,
        'done', (select count(*) from lesson_progress lp where lp.course_id = p_course and lp.user_id = m.user_id)) order by m.updated_at desc)
      from course_members m join profiles p on p.id = m.user_id where m.course_id = p_course), '[]'::jsonb) end
$$;
-- My places (a student), or my linked children's (a parent)
create or replace function public.my_course_places() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(public.tutor_course_card(c) || jsonb_build_object('user_id', m.user_id, 'student', display_name(m.user_id), 'status', m.status, 'updated_at', m.updated_at,
      'done', (select count(*) from lesson_progress lp where lp.course_id = c.id and lp.user_id = m.user_id)) order by m.updated_at desc), '[]'::jsonb)
  from course_members m join courses c on c.id = m.course_id
  where auth.uid() is not null and (m.user_id = auth.uid() or public.is_guardian_of(m.user_id))
$$;
-- The tutor's own courses, with how many people wait for an answer
create or replace function public.my_tutor_courses() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(public.tutor_course_card(c) || jsonb_build_object('waiting', (select count(*) from course_members m where m.course_id = c.id and m.status = 'requested')) order by c.created_at desc), '[]'::jsonb)
  from courses c where c.tutor_id = auth.uid() and public.tutor_not_paused()
$$;

-- ---------- Permissions ----------
grant execute on function public.staff_of_course(uuid), public.course_visible(uuid), public.tutor_courses(text), public.tutor_course_page(uuid) to anon, authenticated, service_role;
revoke execute on function public.tutor_not_paused(), public.can_hand_in(uuid), public.ask_tutor_course(uuid, boolean, text, uuid), public.invite_tutor_course(uuid, uuid),
  public.set_course_place(uuid, uuid, text), public.tutor_course_people(uuid), public.my_course_places(), public.my_tutor_courses() from public, anon;
grant execute on function public.tutor_not_paused(), public.can_hand_in(uuid), public.ask_tutor_course(uuid, boolean, text, uuid), public.invite_tutor_course(uuid, uuid),
  public.set_course_place(uuid, uuid, text), public.tutor_course_people(uuid), public.my_course_places(), public.my_tutor_courses() to authenticated, service_role;
revoke execute on function public.tutor_course_card(public.courses), public.tutor_is_open(uuid), public.tell_guardians(uuid, text, text, text),
  public.guard_tutor_course(), public.guard_tutor_lesson(), public.tutor_course_changed() from public, anon, authenticated;
notify pgrst, 'reload schema';
