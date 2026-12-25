-- =====================================================================
-- Askolar Live classroom (phase 15, v3.1). Run after 20261224120000_askolar_payments.sql. Safe to run again.
-- A lecture can be taught live in a video room (Jitsi, open source: Askolar's own server or a public one, set by the Askolar team).
--  • The room name is a random secret kept by the database. It is given only while the class is live, and only to
--    people who may be in it: the course's teacher or tutor (host), the course's students (a tutor course's student only with
--    a place whose fee is met) and a linked parent of a student with a place (observer, so a child is never alone with an adult).
--  • The host starts the class (a new room name each time, so an old link is dead) and ends it. A class ends by itself after 4 hours.
--  • Attendance is recorded when someone joins. Video is not recorded or stored by Askolar.
-- =====================================================================

create table if not exists public.lesson_rooms (
  lesson_id  uuid primary key references public.lessons on delete cascade,
  course_id  uuid not null references public.courses on delete cascade,
  room       text not null unique,
  started_at timestamptz not null default now(),
  started_by uuid references public.profiles on delete set null,
  ended_at   timestamptz
);
create table if not exists public.classroom_visits (
  lesson_id  uuid not null references public.lessons on delete cascade,
  user_id    uuid not null references public.profiles on delete cascade,
  session    timestamptz not null,                                  -- which start of the class
  role       text not null check (role in ('host', 'student', 'observer')),
  joined_at  timestamptz not null default now(),
  primary key (lesson_id, user_id, session)
);
create index if not exists classroom_visits_user on public.classroom_visits (user_id, joined_at desc);

alter table public.lesson_rooms enable row level security;
alter table public.classroom_visits enable row level security;
drop policy if exists "classroom visits read" on public.classroom_visits;
create policy "classroom visits read" on public.classroom_visits for select to authenticated
  using (user_id = auth.uid() or public.is_guardian_of(user_id)
         or exists (select 1 from lessons l where l.id = lesson_id and public.staff_of_course(l.course_id)));
revoke all on public.lesson_rooms, public.classroom_visits from anon, authenticated;     -- lesson_rooms: no one reads the room names directly
grant select on public.classroom_visits to authenticated;
grant all on public.lesson_rooms, public.classroom_visits to service_role;

-- ---------- Who may be in a class ----------
create or replace function public.classroom_role(p_course uuid) returns text
language sql stable security definer set search_path = public as $$
  select case
    when auth.uid() is null then null
    when public.staff_of_course(p_course) then 'host'
    when public.course_visible(p_course) then 'student'
    when exists (select 1 from courses c join course_members m on m.course_id = c.id and m.status = 'active'
                 where c.id = p_course and c.published and c.tutor_id is not null and public.tutor_is_open(c.tutor_id)
                   and public.is_guardian_of(m.user_id) and public.course_fee_met(c.id, m.user_id)) then 'observer'
  end
$$;
revoke execute on function public.classroom_role(uuid) from public, anon;
grant execute on function public.classroom_role(uuid) to authenticated, service_role;

-- The name others see in the video room: a teacher's or tutor's own name; anyone else (a child, a parent) first name and an initial
create or replace function public.classroom_name(p_user uuid) returns text
language sql stable security definer set search_path = public as $$
  select case when p.role in ('teacher', 'admin', 'educator', 'tutor') then coalesce(nullif(trim(p.full_name), ''), p.username)
    else coalesce(nullif(trim(split_part(trim(p.full_name), ' ', 1) || case when split_part(trim(p.full_name), ' ', 2) <> '' then ' ' || left(split_part(trim(p.full_name), ' ', 2), 1) || '.' else '' end), ''), 'Student') end
  from profiles p where p.id = p_user
$$;
revoke execute on function public.classroom_name(uuid) from public, anon, authenticated;

-- a class is live from its start until it is ended, or 4 hours
create or replace function public.classroom_is_live(r public.lesson_rooms) returns boolean
language sql stable as $$ select r.ended_at is null and r.started_at > now() - interval '4 hours' $$;

-- ---------- The host starts and ends the class ----------
create or replace function public.start_classroom(p_lesson uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lessons; c courses; r lesson_rooms; name text := 'askolar-' || replace(gen_random_uuid()::text, '-', '');
begin
  select * into l from lessons where id = p_lesson;
  if l.id is null or public.classroom_role(l.course_id) is distinct from 'host' then raise exception 'Lecture not found'; end if;
  select * into c from courses where id = l.course_id;
  if not c.published then raise exception 'Publish the course first'; end if;
  if c.tutor_id is not null and not tutor_is_open(c.tutor_id) then raise exception 'You can teach live once the Askolar team lists your tutor profile'; end if;
  select * into r from lesson_rooms where lesson_id = l.id;
  if r.lesson_id is not null and classroom_is_live(r) then
    return jsonb_build_object('room', r.room, 'started_at', r.started_at, 'role', 'host', 'name', classroom_name(auth.uid()));       -- already live: carry on
  end if;
  insert into lesson_rooms (lesson_id, course_id, room, started_at, started_by, ended_at) values (l.id, l.course_id, name, now(), auth.uid(), null)
  on conflict (lesson_id) do update set room = excluded.room, started_at = now(), started_by = auth.uid(), ended_at = null
  returning * into r;
  insert into classroom_visits (lesson_id, user_id, session, role) values (l.id, auth.uid(), r.started_at, 'host') on conflict do nothing;
  -- the students are told once per class
  insert into notifications (user_id, kind, title, body, link)
    select s, 'classroom.started', 'Class is live', left(l.title, 200), '#lesson-' || l.course_id || '-' || l.id
    from (select distinct s from public.course_students(l.course_id) s) q where s <> auth.uid() and public.course_fee_met(l.course_id, s);
  perform audit('classroom.start', 'lesson', l.id::text, jsonb_build_object('course', l.course_id), null);
  return jsonb_build_object('room', r.room, 'started_at', r.started_at, 'role', 'host', 'name', classroom_name(auth.uid()));
end $$;

create or replace function public.end_classroom(p_lesson uuid) returns void
language plpgsql security definer set search_path = public as $$
declare l lessons;
begin
  select * into l from lessons where id = p_lesson;
  if l.id is null or public.classroom_role(l.course_id) is distinct from 'host' then raise exception 'Lecture not found'; end if;
  update lesson_rooms set ended_at = now() where lesson_id = l.id and ended_at is null;
  perform audit('classroom.end', 'lesson', l.id::text, jsonb_build_object('course', l.course_id), null);
end $$;

-- ---------- Joining: the room name is given here and nowhere else ----------
create or replace function public.join_classroom(p_lesson uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lessons; r lesson_rooms; who text;
begin
  select * into l from lessons where id = p_lesson;
  who := case when l.id is null then null else public.classroom_role(l.course_id) end;
  if who is null then raise exception 'Lecture not found'; end if;
  select * into r from lesson_rooms where lesson_id = l.id;
  if r.lesson_id is null or not classroom_is_live(r) then raise exception 'This class is not live. The teacher starts it when it begins.'; end if;
  insert into classroom_visits (lesson_id, user_id, session, role) values (l.id, auth.uid(), r.started_at, who) on conflict do nothing;
  return jsonb_build_object('room', r.room, 'started_at', r.started_at, 'role', who, 'name', classroom_name(auth.uid()));
end $$;

-- ---------- What a page may know without the room name ----------
create or replace function public.classroom_state(p_lesson uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when l.id is null or public.classroom_role(l.course_id) is null then null else jsonb_build_object(
    'role', public.classroom_role(l.course_id),
    'live', coalesce(r.lesson_id is not null and public.classroom_is_live(r), false),
    'started_at', case when r.lesson_id is not null and public.classroom_is_live(r) then r.started_at end,
    'here', (select count(*) from classroom_visits v where r.lesson_id is not null and v.lesson_id = l.id and v.session = r.started_at and public.classroom_is_live(r))) end
  from (select 1) x left join lessons l on l.id = p_lesson left join lesson_rooms r on r.lesson_id = l.id
$$;
-- The classes I could join right now
create or replace function public.my_live_classes() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('lesson_id', l.id, 'course_id', c.id, 'title', l.title, 'course', c.title, 'started_at', r.started_at, 'role', public.classroom_role(c.id)) order by r.started_at desc), '[]'::jsonb)
  from lesson_rooms r join lessons l on l.id = r.lesson_id join courses c on c.id = l.course_id
  where auth.uid() is not null and public.classroom_is_live(r) and public.classroom_role(c.id) is not null
$$;
-- Who came to a class, for its host
create or replace function public.classroom_people(p_lesson uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when public.classroom_role(l.course_id) = 'host' then coalesce((select jsonb_agg(jsonb_build_object('user_id', v.user_id, 'name', display_name(v.user_id), 'role', v.role, 'joined_at', v.joined_at, 'session', v.session)
    order by v.session desc, v.joined_at) from classroom_visits v where v.lesson_id = l.id), '[]'::jsonb) end
  from lessons l where l.id = p_lesson
$$;

revoke execute on function public.start_classroom(uuid), public.end_classroom(uuid), public.join_classroom(uuid), public.classroom_state(uuid),
  public.my_live_classes(), public.classroom_people(uuid) from public, anon;
grant execute on function public.start_classroom(uuid), public.end_classroom(uuid), public.join_classroom(uuid), public.classroom_state(uuid),
  public.my_live_classes(), public.classroom_people(uuid) to authenticated, service_role;
revoke execute on function public.classroom_is_live(public.lesson_rooms) from public, anon, authenticated;
grant execute on function public.classroom_is_live(public.lesson_rooms) to service_role;
notify pgrst, 'reload schema';
