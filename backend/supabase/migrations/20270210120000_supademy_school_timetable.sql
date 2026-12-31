-- The week of a school: which days it opens, when each lesson starts, and the lessons of each section with their teacher and room.
-- The school's admins write it; staff read all of it; a student reads the week of their section, and a linked parent the week of the child.
-- Only adds. Needs 20270208120000_supademy_school_office.sql. Safe to run again.

-- the lessons of a day are numbered from 1; a gap between two lessons is a break, so adding a break moves no lesson
create table if not exists public.school_days (
  school_id  uuid primary key references public.schools on delete cascade,
  days       int[] not null check (cardinality(days) between 1 and 7 and days <@ array[1,2,3,4,5,6,7]),   -- 1 is Monday
  periods    jsonb not null check (jsonb_typeof(periods) = 'array'),                                    -- [{"from":"08:30","to":"09:15"}, …]
  updated_by uuid references public.profiles on delete set null,
  updated_at timestamptz not null default now()
);
create table if not exists public.timetable_lessons (
  id         uuid primary key default gen_random_uuid(),
  school_id  uuid not null references public.schools on delete cascade,
  section_id uuid not null references public.school_sections on delete cascade,
  day        int not null check (day between 1 and 7),
  period     int not null check (period between 1 and 14),
  subject    text not null check (length(trim(subject)) between 1 and 60),
  teacher_id uuid references public.profiles on delete set null,
  room       text not null default '' check (length(room) <= 30),
  unique (section_id, day, period)
);
-- how often each section has each subject, for filling the week automatically
create table if not exists public.timetable_needs (
  id         uuid primary key default gen_random_uuid(),
  section_id uuid not null references public.school_sections on delete cascade,
  subject    text not null check (length(trim(subject)) between 1 and 60),
  teacher_id uuid references public.profiles on delete set null,
  room       text not null default '' check (length(room) <= 30),
  per_week   int not null check (per_week between 1 and 20),
  position   int not null default 0
);
create index if not exists school_days_updated_by on public.school_days (updated_by);
create index if not exists timetable_lessons_school on public.timetable_lessons (school_id, day, period);
create index if not exists timetable_lessons_teacher on public.timetable_lessons (teacher_id);
create index if not exists timetable_needs_section on public.timetable_needs (section_id);
create index if not exists timetable_needs_teacher on public.timetable_needs (teacher_id);
alter table public.school_days enable row level security;         -- no policy: only the functions below reach them
alter table public.timetable_lessons enable row level security;
alter table public.timetable_needs enable row level security;
revoke all on public.school_days, public.timetable_lessons, public.timetable_needs from anon, authenticated;

-- a teacher who leaves the school leaves its timetable; the lessons stay, without a teacher
create or replace function public.leave_school_timetable() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.school_id is distinct from old.school_id then
    update timetable_lessons set teacher_id = null where teacher_id = new.id and school_id is distinct from new.school_id;
    update timetable_needs n set teacher_id = null from school_sections s where s.id = n.section_id and n.teacher_id = new.id and s.school_id is distinct from new.school_id;
  end if;
  return new;
end $$;
drop trigger if exists profiles_leave_timetable on public.profiles;
create trigger profiles_leave_timetable after update of school_id on public.profiles for each row execute function public.leave_school_timetable();

/* ---------- The school's admins write ---------- */
create or replace function public.save_school_day(p_school uuid, p_days int[], p_periods jsonb) returns void
language plpgsql security definer set search_path = public as $$
declare d int[]; x jsonb; last text := '00:00'; n int;
begin
  if not school_admin_of(p_school) then raise exception 'Only the school''s admins can change the timetable'; end if;
  select array_agg(distinct v order by v) into d from unnest(p_days) v where v between 1 and 7;
  if d is null then raise exception 'Choose at least one day'; end if;
  if p_periods is null or jsonb_typeof(p_periods) <> 'array' or jsonb_array_length(p_periods) not between 1 and 14 then raise exception 'A day has 1 to 14 lessons'; end if;
  n := jsonb_array_length(p_periods);
  for x in select value from jsonb_array_elements(p_periods) loop
    if coalesce(x->>'from', '') !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' or coalesce(x->>'to', '') !~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' or x->>'from' >= x->>'to' or x->>'from' < last then
      raise exception 'The times of the lessons must follow each other'; end if;
    last := x->>'to';
  end loop;
  if exists (select 1 from timetable_lessons where school_id = p_school and (period > n or not day = any(d))) then
    raise exception 'There are lessons on a day or at a time you are removing. Move them first.'; end if;
  insert into school_days (school_id, days, periods, updated_by) values (p_school, d, (select jsonb_agg(jsonb_build_object('from', value->>'from', 'to', value->>'to') order by ordinality) from jsonb_array_elements(p_periods) with ordinality), auth.uid())
  on conflict (school_id) do update set days = excluded.days, periods = excluded.periods, updated_by = excluded.updated_by, updated_at = now();
  perform audit('timetable.day', 'school', p_school::text, jsonb_build_object('lessons', n), p_school);
end $$;

-- replaces the whole week of the sections it is given: [{"section_id":…, "lessons":[{"day":1,"period":1,"subject":…,"teacher_id":…,"room":…}]}]
create or replace function public.save_timetable(p_school uuid, p_sections jsonb) returns int
language plpgsql security definer set search_path = public as $$
declare s school_days; ids uuid[]; n int;
begin
  if not school_admin_of(p_school) then raise exception 'Only the school''s admins can change the timetable'; end if;
  perform pg_advisory_xact_lock(hashtextextended('timetable:' || p_school::text, 0));   -- two admins at once: one waits, so no clash slips through
  select * into s from school_days where school_id = p_school;
  if s.school_id is null then raise exception 'Set the days and times of the school first'; end if;
  if p_sections is null or jsonb_typeof(p_sections) <> 'array' or jsonb_array_length(p_sections) not between 1 and 300 then raise exception 'Choose a section'; end if;
  select array_agg((value->>'section_id')::uuid) into ids from jsonb_array_elements(p_sections);
  if exists (select 1 from unnest(ids) i where not exists (select 1 from school_sections where id = i and school_id = p_school)) then raise exception 'That section belongs to another school'; end if;
  delete from timetable_lessons where section_id = any(ids);
  insert into timetable_lessons (school_id, section_id, day, period, subject, teacher_id, room)
  select p_school, (x.value->>'section_id')::uuid, (l.value->>'day')::int, (l.value->>'period')::int, left(trim(coalesce(l.value->>'subject', '')), 60), nullif(l.value->>'teacher_id', '')::uuid, left(trim(coalesce(l.value->>'room', '')), 30)
    from jsonb_array_elements(p_sections) x cross join lateral jsonb_array_elements(coalesce(x.value->'lessons', '[]')) l;
  get diagnostics n = row_count;
  if exists (select 1 from timetable_lessons where section_id = any(ids) and (not day = any(s.days) or period > jsonb_array_length(s.periods))) then raise exception 'A lesson is outside the days and times of the school'; end if;
  if exists (select 1 from timetable_lessons l where l.section_id = any(ids) and l.teacher_id is not null and not exists (select 1 from profiles p where p.id = l.teacher_id and p.school_id = p_school and p.role in ('teacher','admin'))) then
    raise exception 'The teacher must be a teacher of this school'; end if;
  if exists (select 1 from timetable_lessons where school_id = p_school and teacher_id is not null group by teacher_id, day, period having count(*) > 1) then raise exception 'A teacher would be in two sections at the same time'; end if;
  if exists (select 1 from timetable_lessons where school_id = p_school and room <> '' group by lower(room), day, period having count(*) > 1) then raise exception 'A room would be used twice at the same time'; end if;
  perform audit('timetable.save', 'school', p_school::text, jsonb_build_object('sections', cardinality(ids), 'lessons', n), p_school);
  return n;
end $$;
create or replace function public.save_timetable_needs(p_section uuid, p_needs jsonb) returns void
language plpgsql security definer set search_path = public as $$
declare sc uuid := section_school(p_section);
begin
  if sc is null or not school_admin_of(sc) then raise exception 'Only the school''s admins can change the timetable'; end if;
  if p_needs is null or jsonb_typeof(p_needs) <> 'array' or jsonb_array_length(p_needs) > 40 then raise exception 'A section has at most 40 subjects'; end if;
  delete from timetable_needs where section_id = p_section;
  insert into timetable_needs (section_id, subject, teacher_id, room, per_week, position)
  select p_section, left(trim(coalesce(value->>'subject', '')), 60), nullif(value->>'teacher_id', '')::uuid, left(trim(coalesce(value->>'room', '')), 30), (value->>'per_week')::int, ordinality from jsonb_array_elements(p_needs) with ordinality;
  if exists (select 1 from timetable_needs n where n.section_id = p_section and n.teacher_id is not null and not exists (select 1 from profiles p where p.id = n.teacher_id and p.school_id = sc and p.role in ('teacher','admin'))) then
    raise exception 'The teacher must be a teacher of this school'; end if;
end $$;

/* ---------- Everybody reads what is theirs ---------- */
create or replace function public.school_timetable(p_school uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not coalesce(staff_in(p_school), false) then raise exception 'Only the staff of the school can see this'; end if;
  return jsonb_build_object(
    'days', (select to_jsonb(days) from school_days where school_id = p_school), 'periods', (select periods from school_days where school_id = p_school),
    'sections', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'name', name, 'grade', grade) order by grade, name) from school_sections where school_id = p_school and not archived), '[]'),
    'teachers', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'name', full_name) order by full_name) from profiles where school_id = p_school and role in ('teacher','admin')), '[]'),
    'lessons', coalesce((select jsonb_agg(jsonb_build_object('section_id', l.section_id, 'day', l.day, 'period', l.period, 'subject', l.subject, 'teacher_id', l.teacher_id, 'room', l.room) order by l.day, l.period)
        from timetable_lessons l join school_sections s on s.id = l.section_id and not s.archived where l.school_id = p_school), '[]'),
    'needs', case when school_admin_of(p_school) then coalesce((select jsonb_agg(jsonb_build_object('section_id', n.section_id, 'subject', n.subject, 'teacher_id', n.teacher_id, 'room', n.room, 'per_week', n.per_week) order by n.position)
        from timetable_needs n join school_sections s on s.id = n.section_id where s.school_id = p_school), '[]') end);
end $$;
-- a student's own week, a linked child's week, or a teacher's own lessons
create or replace function public.my_timetable(p_child uuid default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare who uuid := coalesce(p_child, auth.uid()); p profiles; sec school_sections; sc uuid;
begin
  if who is distinct from auth.uid() and not exists (select 1 from guardianships where guardian_id = auth.uid() and student_id = who and status = 'active') then raise exception 'Only a linked parent can see this'; end if;
  select * into p from profiles where id = who;
  if p.role = 'student' then
    select s.* into sec from section_members m join school_sections s on s.id = m.section_id and not s.archived where m.user_id = who;
    sc := sec.school_id;
  elsif p.role in ('teacher','admin') then sc := p.school_id; end if;
  if sc is null or not exists (select 1 from school_days where school_id = sc) then return null; end if;
  return (select jsonb_build_object('days', to_jsonb(d.days), 'periods', d.periods, 'section', sec.name,
    'holidays', coalesce((select jsonb_agg(jsonb_build_object('title', title, 'from', starts_on, 'to', coalesce(ends_on, starts_on)) order by starts_on) from school_events where school_id = sc and kind = 'holiday' and coalesce(ends_on, starts_on) >= current_date - 1 and starts_on <= current_date + 14), '[]'),
    'lessons', coalesce((select jsonb_agg(jsonb_build_object('day', l.day, 'period', l.period, 'subject', l.subject, 'room', l.room,
        'with', case when sec.id is not null then (select full_name from profiles where id = l.teacher_id) else s.name end,
        -- the class on Supademy that goes with this lesson, when there is exactly one
        'class_id', case when who = auth.uid() then (select case when count(*) = 1 then min(c.id::text) end from classes c where c.owner_id = l.teacher_id and c.school_id = sc and not c.archived and exists (select 1 from class_members m join section_members x on x.user_id = m.user_id and x.section_id = l.section_id
          where m.class_id = c.id and m.role = 'student' and (sec.id is null or m.user_id = who))) end) order by l.day, l.period)
      from timetable_lessons l join school_sections s on s.id = l.section_id and not s.archived where case when sec.id is not null then l.section_id = sec.id else l.school_id = sc and l.teacher_id = who end), '[]')) from school_days d where d.school_id = sc);
end $$;

/* ---------- Who may call what ---------- */
revoke all on function public.leave_school_timetable(), public.save_school_day(uuid, int[], jsonb), public.save_timetable(uuid, jsonb), public.save_timetable_needs(uuid, jsonb), public.school_timetable(uuid), public.my_timetable(uuid) from public, anon, authenticated;
grant execute on function public.save_school_day(uuid, int[], jsonb), public.save_timetable(uuid, jsonb), public.save_timetable_needs(uuid, jsonb), public.school_timetable(uuid), public.my_timetable(uuid) to authenticated, service_role;
