-- =====================================================================
-- Askolar Lecture Hall: school courses that work like university courses. Safe to run again.
--
--  • A course has a code (PHYS 101), an instructor, a term, when it meets, and a syllabus
--    (objectives, grading, textbook, office hours, policies).
--  • A course is organised in units (Week 1, Week 2 …). Each lecture belongs to a unit.
--  • A lecture has slides (typed in Askolar, or a link), a recording, notes, a transcript and key points; a lecturer and a room;
--    when it is given (scheduled_at) and when students can open it (release_at). Before release_at
--    the database does not send the lecture to students at all; the course's teachers always see it.
--  • A course can be limited to some of the school's sections (9A, 9B …). Without sections it is for
--    the whole school, as before.
--  • Each student keeps private notes on each lecture (only they can read them).
--  • Questions and answers under each lecture: students ask, others add "I have this question too",
--    the course's teachers answer, pin or hide. Students see other students' first name and initial only.
--  • Course announcements, sent to the course's students as notifications.
--
-- Also closes a hole in save_course: it could change another school's course, or move a lesson from
-- another course, because it ran with full rights and did not check whose course it was.
-- =====================================================================

-- ---------- Courses: code, instructor, term, meeting times, syllabus ----------
alter table public.courses add column if not exists code          text not null default '';
alter table public.courses add column if not exists instructor_id uuid references public.profiles on delete set null;
alter table public.courses add column if not exists term_id       uuid references public.school_terms on delete set null;
alter table public.courses add column if not exists meets         text not null default '';
alter table public.courses add column if not exists syllabus      jsonb not null default '{}'::jsonb;
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'courses_lecture_fields') then
    alter table public.courses add constraint courses_lecture_fields check (
      length(code) <= 20 and length(meets) <= 160 and jsonb_typeof(syllabus) = 'object' and length(syllabus::text) <= 20000);
  end if;
end $$;

-- ---------- Units (weeks or modules) ----------
create table if not exists public.course_units (
  id         uuid primary key default gen_random_uuid(),
  course_id  uuid not null references public.courses on delete cascade,
  position   int not null default 0,
  title      text not null check (length(trim(title)) between 1 and 120),
  summary    text not null default '' check (length(summary) <= 1000),
  starts_on  date
);
create index if not exists course_units_course on public.course_units (course_id, position);

-- ---------- Lectures: more fields on lessons ----------
alter table public.lessons add column if not exists unit_id      uuid references public.course_units on delete set null;
alter table public.lessons add column if not exists kind         text not null default 'lesson';
alter table public.lessons add column if not exists slides_url   text not null default '';
alter table public.lessons add column if not exists slides       text not null default '';   -- slides typed in Askolar, separated by lines of ---
alter table public.lessons add column if not exists transcript   text not null default '';
alter table public.lessons add column if not exists takeaways    text not null default '';
alter table public.lessons add column if not exists scheduled_at timestamptz;
alter table public.lessons add column if not exists release_at   timestamptz;
alter table public.lessons add column if not exists lecturer_id  uuid references public.profiles on delete set null;
alter table public.lessons add column if not exists room         text not null default '';
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'lessons_lecture_fields') then
    alter table public.lessons add constraint lessons_lecture_fields check (
      kind in ('lecture', 'lesson', 'reading', 'lab', 'tutorial')
      and (slides_url = '' or slides_url ~* '^https://') and length(slides_url) <= 500
      and length(slides) <= 60000 and length(transcript) <= 100000 and length(takeaways) <= 4000 and length(room) <= 60);
  end if;
end $$;
create index if not exists lessons_unit on public.lessons (unit_id);
create index if not exists lessons_scheduled on public.lessons (scheduled_at) where scheduled_at is not null;

-- ---------- Sections a course is for ----------
create table if not exists public.course_sections (
  course_id   uuid not null references public.courses on delete cascade,
  section_id  uuid not null references public.school_sections on delete cascade,
  primary key (course_id, section_id)
);

-- ---------- Helpers ----------
-- Who may see a course: its teachers; or, when published, people of its school (or everyone for a course
-- of no school), and when the course names sections, only the students of those sections (and the school's staff).
create or replace function public.course_visible(p_course uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select public.staff_of_course(p_course) or exists (
    select 1 from courses c where c.id = p_course and c.published
      and (c.school_id is null or c.school_id = public.my_school())
      and (not exists (select 1 from course_sections cs where cs.course_id = c.id)
           or public.staff_in(c.school_id)
           or exists (select 1 from course_sections cs join section_members sm on sm.section_id = cs.section_id
                      where cs.course_id = c.id and sm.user_id = auth.uid())))
$$;

-- A lecture is open to a student once the course is visible and its release time has come
create or replace function public.lesson_open(p_lesson uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from lessons l where l.id = p_lesson
    and (public.staff_of_course(l.course_id)
         or (public.course_visible(l.course_id) and (l.release_at is null or l.release_at <= now()))))
$$;

create or replace function public.lesson_course(p_lesson uuid) returns uuid
language sql stable security definer set search_path = public as $$
  select course_id from lessons where id = p_lesson
$$;

-- The instructor, the lecturer and the term must belong to the course's school (or, for a course of no
-- school, the instructor is the teacher who made it)
create or replace function public.guard_course_lecture() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.instructor_id is not null and not exists (select 1 from profiles p where p.id = new.instructor_id
      and ((new.school_id is not null and p.school_id = new.school_id and p.role in ('teacher', 'admin'))
           or (new.school_id is null and p.id = new.created_by))) then
    raise exception 'The instructor must be a teacher of this school';
  end if;
  if new.term_id is not null and not exists (select 1 from school_terms t where t.id = new.term_id and t.school_id = new.school_id) then
    raise exception 'The term must be one of this school''s terms';
  end if;
  return new;
end $$;
drop trigger if exists courses_lecture_guard on public.courses;
create trigger courses_lecture_guard before insert or update of instructor_id, term_id, school_id on public.courses
  for each row execute function public.guard_course_lecture();

create or replace function public.guard_lesson_lecture() returns trigger
language plpgsql security definer set search_path = public as $$
declare c courses;
begin
  if new.unit_id is not null and not exists (select 1 from course_units u where u.id = new.unit_id and u.course_id = new.course_id) then
    raise exception 'That unit belongs to another course';
  end if;
  if new.lecturer_id is not null then
    select * into c from courses where id = new.course_id;
    if not exists (select 1 from profiles p where p.id = new.lecturer_id
        and ((c.school_id is not null and p.school_id = c.school_id and p.role in ('teacher', 'admin'))
             or (c.school_id is null and p.id = c.created_by))) then
      raise exception 'The lecturer must be a teacher of this school';
    end if;
  end if;
  return new;
end $$;
drop trigger if exists lessons_lecture_guard on public.lessons;
create trigger lessons_lecture_guard before insert or update of unit_id, lecturer_id, course_id on public.lessons
  for each row execute function public.guard_lesson_lecture();

create or replace function public.guard_course_section() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from courses c join school_sections s on s.school_id = c.school_id
                 where c.id = new.course_id and s.id = new.section_id) then
    raise exception 'The section must be one of the course''s school';
  end if;
  return new;
end $$;
drop trigger if exists course_sections_guard on public.course_sections;
create trigger course_sections_guard before insert or update on public.course_sections
  for each row execute function public.guard_course_section();

-- ---------- Row-level security: units, sections, lectures ----------
alter table public.course_units    enable row level security;
alter table public.course_sections enable row level security;

drop policy if exists "units read" on public.course_units;
create policy "units read" on public.course_units for select using (auth.uid() is not null and public.course_visible(course_id));
drop policy if exists "units staff" on public.course_units;
create policy "units staff" on public.course_units for all using (public.staff_of_course(course_id)) with check (public.staff_of_course(course_id));

drop policy if exists "course sections read" on public.course_sections;
create policy "course sections read" on public.course_sections for select using (public.staff_of_course(course_id) or public.course_visible(course_id));
drop policy if exists "course sections staff" on public.course_sections;
create policy "course sections staff" on public.course_sections for all using (public.staff_of_course(course_id)) with check (public.staff_of_course(course_id));

-- students see a lecture only from its release time
drop policy if exists "lessons read" on public.lessons;
create policy "lessons read" on public.lessons for select
  using (auth.uid() is not null and public.course_visible(course_id) and (release_at is null or release_at <= now()));
drop policy if exists "lesson progress add" on public.lesson_progress;
create policy "lesson progress add" on public.lesson_progress for insert
  with check (user_id = auth.uid() and public.lesson_open(lesson_id) and public.lesson_course(lesson_id) = course_id);

grant select, insert, update, delete on public.course_units, public.course_sections to authenticated;
grant all on public.course_units, public.course_sections to service_role;

-- ---------- Private lecture notes ----------
create table if not exists public.lecture_notes (
  user_id    uuid not null references public.profiles on delete cascade default auth.uid(),
  lesson_id  uuid not null references public.lessons on delete cascade,
  body       text not null default '' check (length(body) <= 20000),
  updated_at timestamptz not null default now(),
  primary key (user_id, lesson_id)
);
alter table public.lecture_notes enable row level security;
drop policy if exists "lecture notes own" on public.lecture_notes;
create policy "lecture notes own" on public.lecture_notes for select using (user_id = auth.uid());
drop policy if exists "lecture notes add" on public.lecture_notes;
create policy "lecture notes add" on public.lecture_notes for insert with check (user_id = auth.uid() and public.lesson_open(lesson_id));
drop policy if exists "lecture notes edit" on public.lecture_notes;
create policy "lecture notes edit" on public.lecture_notes for update using (user_id = auth.uid()) with check (user_id = auth.uid() and public.lesson_open(lesson_id));
drop policy if exists "lecture notes remove" on public.lecture_notes;
create policy "lecture notes remove" on public.lecture_notes for delete using (user_id = auth.uid());
grant select, insert, update, delete on public.lecture_notes to authenticated;
grant all on public.lecture_notes to service_role;

-- ---------- Lecture questions and answers ----------
create table if not exists public.lecture_questions (
  id          uuid primary key default gen_random_uuid(),
  lesson_id   uuid not null references public.lessons on delete cascade,
  course_id   uuid not null references public.courses on delete cascade,
  author_id   uuid not null references public.profiles on delete cascade default auth.uid(),
  body        text not null check (length(trim(body)) between 1 and 2000),
  answer      text not null default '' check (length(answer) <= 4000),
  answered_by uuid references public.profiles on delete set null,
  answered_at timestamptz,
  pinned      boolean not null default false,
  hidden      boolean not null default false,
  created_at  timestamptz not null default now()
);
create index if not exists lecture_questions_lesson on public.lecture_questions (lesson_id, created_at);
create table if not exists public.lecture_question_votes (
  question_id uuid not null references public.lecture_questions on delete cascade,
  user_id     uuid not null references public.profiles on delete cascade default auth.uid(),
  primary key (question_id, user_id)
);

-- Students write questions; only the course's teachers answer, pin and hide
create or replace function public.guard_lecture_question() returns trigger
language plpgsql security definer set search_path = public as $$
declare staff boolean;
begin
  new.course_id := (select course_id from lessons where id = new.lesson_id);
  staff := public.staff_of_course(new.course_id);
  if tg_op = 'INSERT' then
    new.author_id := auth.uid(); new.created_at := now();
    if not staff then new.answer := ''; new.answered_by := null; new.answered_at := null; new.pinned := false; new.hidden := false; end if;
    if staff and new.answer <> '' then new.answered_by := auth.uid(); new.answered_at := now(); end if;
    return new;
  end if;
  new.id := old.id; new.lesson_id := old.lesson_id; new.course_id := old.course_id; new.author_id := old.author_id; new.created_at := old.created_at;
  if staff then
    if new.answer is distinct from old.answer then
      new.answered_by := case when new.answer = '' then null else auth.uid() end;
      new.answered_at := case when new.answer = '' then null else now() end;
    else new.answered_by := old.answered_by; new.answered_at := old.answered_at; end if;
    if old.author_id <> auth.uid() then new.body := old.body; end if;   -- teachers answer; they do not rewrite a student's question
  else
    if old.answer <> '' then raise exception 'This question has been answered and can no longer be changed'; end if;
    new.answer := old.answer; new.answered_by := old.answered_by; new.answered_at := old.answered_at; new.pinned := old.pinned; new.hidden := old.hidden;
  end if;
  return new;
end $$;
drop trigger if exists lecture_questions_guard on public.lecture_questions;
create trigger lecture_questions_guard before insert or update on public.lecture_questions
  for each row execute function public.guard_lecture_question();

create or replace function public.notify_lecture_answer() returns trigger
language plpgsql security definer set search_path = public as $$
declare t text;
begin
  if new.answer <> '' and (tg_op = 'INSERT' or new.answer is distinct from old.answer) and new.author_id is distinct from new.answered_by then
    select title into t from lessons where id = new.lesson_id;
    perform public.notify(new.author_id, 'lecture.answer', 'Your question was answered', coalesce(t, ''), '#lesson-' || new.course_id || '-' || new.lesson_id);
  end if;
  return new;
end $$;
drop trigger if exists lecture_questions_notify on public.lecture_questions;
create trigger lecture_questions_notify after insert or update of answer on public.lecture_questions
  for each row execute function public.notify_lecture_answer();

alter table public.lecture_questions      enable row level security;
alter table public.lecture_question_votes enable row level security;
drop policy if exists "lecture questions read" on public.lecture_questions;
create policy "lecture questions read" on public.lecture_questions for select
  using (public.staff_of_course(course_id) or (public.lesson_open(lesson_id) and (not hidden or author_id = auth.uid())));
drop policy if exists "lecture questions ask" on public.lecture_questions;
create policy "lecture questions ask" on public.lecture_questions for insert
  with check (author_id = auth.uid() and public.lesson_open(lesson_id));
drop policy if exists "lecture questions edit" on public.lecture_questions;
create policy "lecture questions edit" on public.lecture_questions for update
  using (author_id = auth.uid() or public.staff_of_course(course_id)) with check (author_id = auth.uid() or public.staff_of_course(course_id));
drop policy if exists "lecture questions remove" on public.lecture_questions;
create policy "lecture questions remove" on public.lecture_questions for delete
  using (author_id = auth.uid() or public.staff_of_course(course_id));
drop policy if exists "lecture votes read" on public.lecture_question_votes;
create policy "lecture votes read" on public.lecture_question_votes for select using (user_id = auth.uid());
drop policy if exists "lecture votes add" on public.lecture_question_votes;
create policy "lecture votes add" on public.lecture_question_votes for insert
  with check (user_id = auth.uid() and exists (select 1 from lecture_questions q where q.id = question_id and public.lesson_open(q.lesson_id) and not q.hidden));
drop policy if exists "lecture votes remove" on public.lecture_question_votes;
create policy "lecture votes remove" on public.lecture_question_votes for delete using (user_id = auth.uid());
grant select, insert, update, delete on public.lecture_questions, public.lecture_question_votes to authenticated;
grant all on public.lecture_questions, public.lecture_question_votes to service_role;

-- The questions under one lecture, with names: teachers see full names; students see "You" for their own
-- and the first name and initial of others (children's privacy)
create or replace function public.lecture_qa(p_lesson uuid)
returns table (id uuid, body text, answer text, pinned boolean, hidden boolean, created_at timestamptz, answered_at timestamptz,
               mine boolean, author_name text, answerer_name text, votes int, voted boolean)
language sql stable security definer set search_path = public as $$
  select q.id, q.body, q.answer, q.pinned, q.hidden, q.created_at, q.answered_at,
         q.author_id = auth.uid(),
         case when q.author_id = auth.uid() then 'You'
              when public.staff_of_course(q.course_id) then coalesce(nullif(a.full_name, ''), a.username)
              else split_part(coalesce(nullif(trim(a.full_name), ''), a.username), ' ', 1)
                   || coalesce(' ' || nullif(left(split_part(trim(a.full_name), ' ', 2), 1), '') || '.', '') end,
         coalesce(nullif(b.full_name, ''), b.username),
         (select count(*)::int from lecture_question_votes v where v.question_id = q.id),
         exists (select 1 from lecture_question_votes v where v.question_id = q.id and v.user_id = auth.uid())
  from lecture_questions q
  join profiles a on a.id = q.author_id
  left join profiles b on b.id = q.answered_by
  where q.lesson_id = p_lesson and auth.uid() is not null
    and (public.staff_of_course(q.course_id) or (public.lesson_open(q.lesson_id) and (not q.hidden or q.author_id = auth.uid())))
  order by q.pinned desc, (select count(*) from lecture_question_votes v where v.question_id = q.id) desc, q.created_at
$$;
revoke execute on function public.lecture_qa(uuid) from public, anon;
grant execute on function public.lecture_qa(uuid) to authenticated;

-- ---------- Course announcements ----------
create table if not exists public.course_announcements (
  id         uuid primary key default gen_random_uuid(),
  course_id  uuid not null references public.courses on delete cascade,
  author_id  uuid references public.profiles on delete set null default auth.uid(),
  title      text not null check (length(trim(title)) between 1 and 120),
  body       text not null default '' check (length(body) <= 5000),
  pinned     boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists course_announcements_course on public.course_announcements (course_id, created_at desc);
alter table public.course_announcements enable row level security;
drop policy if exists "announcements read" on public.course_announcements;
create policy "announcements read" on public.course_announcements for select using (auth.uid() is not null and public.course_visible(course_id));
drop policy if exists "announcements staff" on public.course_announcements;
create policy "announcements staff" on public.course_announcements for all using (public.staff_of_course(course_id)) with check (public.staff_of_course(course_id));
grant select, insert, update, delete on public.course_announcements to authenticated;
grant all on public.course_announcements to service_role;

create or replace function public.stamp_announcement() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then new.author_id := auth.uid(); new.created_at := now();
  else new.author_id := old.author_id; new.created_at := old.created_at; new.course_id := old.course_id; end if;
  return new;
end $$;
drop trigger if exists course_announcements_stamp on public.course_announcements;
create trigger course_announcements_stamp before insert or update on public.course_announcements
  for each row execute function public.stamp_announcement();

-- The course's students: of the named sections; else every student of the school; for a course of no
-- school, the students who have started it
create or replace function public.course_students(p_course uuid) returns setof uuid
language sql stable security definer set search_path = public as $$
  select p.id from courses c join profiles p on p.role = 'student'
  where c.id = p_course and c.published and c.school_id is not null and p.school_id = c.school_id
    and (not exists (select 1 from course_sections cs where cs.course_id = c.id)
         or exists (select 1 from course_sections cs join section_members sm on sm.section_id = cs.section_id where cs.course_id = c.id and sm.user_id = p.id))
  union
  select distinct lp.user_id from courses c join lesson_progress lp on lp.course_id = c.id
  where c.id = p_course and c.published and c.school_id is null
$$;
revoke execute on function public.course_students(uuid) from public, anon, authenticated;

create or replace function public.notify_course_announcement() returns trigger
language plpgsql security definer set search_path = public as $$
declare c courses;
begin
  select * into c from courses where id = new.course_id;
  insert into notifications (user_id, kind, title, body, link)
  select s, 'course.announcement', left(coalesce(nullif(c.code, '') || ': ', '') || new.title, 200),
         left(regexp_replace(new.body, '\s+', ' ', 'g'), 1000), '#course-' || new.course_id
  from public.course_students(new.course_id) s where s is distinct from new.author_id
  limit 5000;
  return new;
end $$;
drop trigger if exists course_announcements_notify on public.course_announcements;
create trigger course_announcements_notify after insert on public.course_announcements
  for each row execute function public.notify_course_announcement();

-- ---------- Saving a course with its units, lectures, assignments and sections ----------
-- Only the course's own teachers may change it. A lesson or unit id that belongs to another course is refused.
-- Keys that are left out keep their current values (so the older save_course below still works).
create or replace function public.save_course_v2(p_course jsonb, p_units jsonb, p_lessons jsonb, p_assignments jsonb, p_sections jsonb default null)
returns uuid
language plpgsql security definer set search_path = public as $$
declare v_id uuid; v_item uuid; x jsonb; i int := 0; keep uuid[] := '{}'; v_new boolean;
begin
  if not (is_staff() or is_educator()) then raise exception 'Only teachers can save courses'; end if;
  v_id := nullif(p_course->>'id', '')::uuid;
  v_new := v_id is null or not exists (select 1 from courses where id = v_id);
  if not v_new and not public.staff_of_course(v_id) then raise exception 'You can only change your own school''s courses'; end if;
  if coalesce(trim(p_course->>'title'), '') = '' then raise exception 'Give the course a title'; end if;

  if v_new then
    insert into courses (id, title, subject_id, grade, description, color, published, position, code, instructor_id, term_id, meets, syllabus)
    values (coalesce(v_id, gen_random_uuid()), left(trim(p_course->>'title'), 160), coalesce(p_course->>'subject_id', ''), coalesce(p_course->>'grade', ''),
            coalesce(p_course->>'description', ''), coalesce(p_course->>'color', '#1f3f99'), coalesce((p_course->>'published')::boolean, false),
            coalesce((p_course->>'position')::int, 0), upper(trim(coalesce(p_course->>'code', ''))), nullif(p_course->>'instructor_id', '')::uuid,
            nullif(p_course->>'term_id', '')::uuid, trim(coalesce(p_course->>'meets', '')), coalesce(p_course->'syllabus', '{}'::jsonb))
    returning id into v_id;
  else
    update courses set title = left(trim(p_course->>'title'), 160), subject_id = coalesce(p_course->>'subject_id', ''), grade = coalesce(p_course->>'grade', ''),
      description = coalesce(p_course->>'description', ''), color = coalesce(p_course->>'color', '#1f3f99'),
      published = coalesce((p_course->>'published')::boolean, false), position = coalesce((p_course->>'position')::int, 0),
      code          = case when p_course ? 'code'          then upper(trim(coalesce(p_course->>'code', ''))) else code end,
      instructor_id = case when p_course ? 'instructor_id' then nullif(p_course->>'instructor_id', '')::uuid else instructor_id end,
      term_id       = case when p_course ? 'term_id'       then nullif(p_course->>'term_id', '')::uuid else term_id end,
      meets         = case when p_course ? 'meets'         then trim(coalesce(p_course->>'meets', '')) else meets end,
      syllabus      = case when p_course ? 'syllabus'      then coalesce(p_course->'syllabus', '{}'::jsonb) else syllabus end
    where id = v_id;
  end if;

  -- units (left alone when p_units is null)
  if p_units is not null then
    for x in select * from jsonb_array_elements(p_units) loop
      i := i + 1; v_item := null;
      insert into course_units (id, course_id, position, title, summary, starts_on)
      values (coalesce(nullif(x->>'id', '')::uuid, gen_random_uuid()), v_id, i, left(trim(coalesce(x->>'title', '')), 120), left(coalesce(x->>'summary', ''), 1000), nullif(x->>'starts_on', '')::date)
      on conflict (id) do update set position = excluded.position, title = excluded.title, summary = excluded.summary, starts_on = excluded.starts_on
        where course_units.course_id = v_id
      returning id into v_item;
      if v_item is null then raise exception 'That unit belongs to another course'; end if;
      keep := keep || v_item;
    end loop;
    update lessons set unit_id = null where course_id = v_id and unit_id is not null and not (unit_id = any(keep));
    delete from course_units where course_id = v_id and not (id = any(keep));
  end if;

  -- lectures and lessons
  keep := '{}'; i := 0;
  for x in select * from jsonb_array_elements(coalesce(p_lessons, '[]')) loop
    i := i + 1; v_item := null;
    insert into lessons (id, course_id, position, title, body, video_url, resources, lab_id, exam_id, minutes,
                         unit_id, kind, slides_url, slides, transcript, takeaways, scheduled_at, release_at, lecturer_id, room)
    values (coalesce(nullif(x->>'id', '')::uuid, gen_random_uuid()), v_id, i, x->>'title', coalesce(x->>'body', ''), coalesce(x->>'video_url', ''),
            coalesce(x->>'resources', ''), coalesce(x->>'lab_id', ''), nullif(x->>'exam_id', '')::uuid, coalesce((x->>'minutes')::int, 10),
            nullif(x->>'unit_id', '')::uuid, coalesce(nullif(x->>'kind', ''), 'lesson'), coalesce(x->>'slides_url', ''), coalesce(x->>'slides', ''), coalesce(x->>'transcript', ''),
            coalesce(x->>'takeaways', ''), nullif(x->>'scheduled_at', '')::timestamptz, nullif(x->>'release_at', '')::timestamptz,
            nullif(x->>'lecturer_id', '')::uuid, coalesce(x->>'room', ''))
    on conflict (id) do update set position = excluded.position, title = excluded.title, body = excluded.body, video_url = excluded.video_url,
      resources = excluded.resources, lab_id = excluded.lab_id, exam_id = excluded.exam_id, minutes = excluded.minutes,
      unit_id      = case when x ? 'unit_id'      then excluded.unit_id      else lessons.unit_id end,
      kind         = case when x ? 'kind'         then excluded.kind         else lessons.kind end,
      slides_url   = case when x ? 'slides_url'   then excluded.slides_url   else lessons.slides_url end,
      slides       = case when x ? 'slides'       then excluded.slides       else lessons.slides end,
      transcript   = case when x ? 'transcript'   then excluded.transcript   else lessons.transcript end,
      takeaways    = case when x ? 'takeaways'    then excluded.takeaways    else lessons.takeaways end,
      scheduled_at = case when x ? 'scheduled_at' then excluded.scheduled_at else lessons.scheduled_at end,
      release_at   = case when x ? 'release_at'   then excluded.release_at   else lessons.release_at end,
      lecturer_id  = case when x ? 'lecturer_id'  then excluded.lecturer_id  else lessons.lecturer_id end,
      room         = case when x ? 'room'         then excluded.room         else lessons.room end
      where lessons.course_id = v_id
    returning id into v_item;
    if v_item is null then raise exception 'That lesson belongs to another course'; end if;
    keep := keep || v_item;
  end loop;
  delete from lessons where course_id = v_id and not (id = any(keep));

  -- assignments
  keep := '{}'; i := 0;
  for x in select * from jsonb_array_elements(coalesce(p_assignments, '[]')) loop
    i := i + 1; v_item := null;
    insert into assignments (id, course_id, position, title, instructions, due_date, points, published)
    values (coalesce(nullif(x->>'id', '')::uuid, gen_random_uuid()), v_id, i, x->>'title', coalesce(x->>'instructions', ''),
            nullif(x->>'due_date', '')::date, coalesce((x->>'points')::int, 10), coalesce((x->>'published')::boolean, true))
    on conflict (id) do update set position = excluded.position, title = excluded.title, instructions = excluded.instructions,
      due_date = excluded.due_date, points = excluded.points, published = excluded.published
      where assignments.course_id = v_id
    returning id into v_item;
    if v_item is null then raise exception 'That assignment belongs to another course'; end if;
    keep := keep || v_item;
  end loop;
  delete from assignments where course_id = v_id and not (id = any(keep));

  -- sections (left alone when p_sections is null)
  if p_sections is not null then
    delete from course_sections where course_id = v_id;
    insert into course_sections (course_id, section_id)
    select v_id, (s #>> '{}')::uuid from jsonb_array_elements(p_sections) s on conflict do nothing;
  end if;
  return v_id;
end $$;
revoke execute on function public.save_course_v2(jsonb, jsonb, jsonb, jsonb, jsonb) from public, anon;
grant execute on function public.save_course_v2(jsonb, jsonb, jsonb, jsonb, jsonb) to authenticated;

-- The older entry point: same checks, keeps units and lecture fields as they are
create or replace function public.save_course(p_course jsonb, p_lessons jsonb, p_assignments jsonb) returns uuid
language sql security definer set search_path = public as $$
  select public.save_course_v2(p_course, null, p_lessons, p_assignments, null)
$$;

-- The outline of a course: every lecture's title, unit, time and room, with "open" saying whether its
-- content may be read now. Lectures that are not open yet show only these few facts, never their content.
create or replace function public.course_outline(p_course uuid)
returns table (id uuid, unit_id uuid, pos int, title text, kind text, minutes int, scheduled_at timestamptz,
               release_at timestamptz, room text, lecturer_id uuid, open boolean)
language sql stable security definer set search_path = public as $$
  select l.id, l.unit_id, l.position, l.title, l.kind, l.minutes, l.scheduled_at, l.release_at, l.room, l.lecturer_id,
         public.staff_of_course(l.course_id) or l.release_at is null or l.release_at <= now()
  from lessons l
  where l.course_id = p_course and auth.uid() is not null and public.course_visible(p_course)
  order by l.position
$$;
revoke execute on function public.course_outline(uuid) from public, anon;
grant execute on function public.course_outline(uuid) to authenticated;

-- Lectures given between two times in every course this person may see: the timetable
create or replace function public.lecture_timetable(p_from timestamptz, p_to timestamptz)
returns table (course_id uuid, course_title text, course_code text, color text, subject_id text, lesson_id uuid, title text,
               kind text, minutes int, scheduled_at timestamptz, room text, open boolean)
language sql stable security definer set search_path = public as $$
  select c.id, c.title, c.code, c.color, c.subject_id, l.id, l.title, l.kind, l.minutes, l.scheduled_at, l.room,
         public.staff_of_course(c.id) or l.release_at is null or l.release_at <= now()
  from lessons l join courses c on c.id = l.course_id
  where auth.uid() is not null and l.scheduled_at >= p_from and l.scheduled_at < p_to
    and p_to - p_from <= interval '62 days'
    and (c.school_id is null or c.school_id = public.my_school() or public.is_admin())
    and public.course_visible(c.id)
  order by l.scheduled_at
  limit 500
$$;
revoke execute on function public.lecture_timetable(timestamptz, timestamptz) from public, anon;
grant execute on function public.lecture_timetable(timestamptz, timestamptz) to authenticated;

-- The names of a course's instructor and lecturers (teachers), for anyone who may see the course
create or replace function public.course_teacher_names(p_course uuid) returns table (id uuid, full_name text)
language sql stable security definer set search_path = public as $$
  select p.id, coalesce(nullif(p.full_name, ''), p.username) from profiles p
  where auth.uid() is not null and public.course_visible(p_course) and p.role in ('teacher', 'admin', 'educator')
    and (p.id = (select instructor_id from courses where id = p_course)
         or p.id in (select lecturer_id from lessons where course_id = p_course and lecturer_id is not null))
$$;
revoke execute on function public.course_teacher_names(uuid) from public, anon;
grant execute on function public.course_teacher_names(uuid) to authenticated;

grant execute on function public.course_visible(uuid), public.lesson_open(uuid), public.lesson_course(uuid) to authenticated;

-- ---------- Live updates for the new tables (see 20261216120000_askolar_live.sql) ----------
do $$
declare t text; pub record;
begin
  select * into pub from pg_publication where pubname = 'supabase_realtime';
  if not found or pub.puballtables then return; end if;
  foreach t in array array['lecture_questions', 'course_announcements', 'lessons', 'course_units'] loop
    if to_regclass('public.' || t) is not null and not exists (
      select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;
