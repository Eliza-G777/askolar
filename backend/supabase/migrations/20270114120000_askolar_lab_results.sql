-- Askolar: a student's result for the lab a lecture asks for (the journey lecture -> lab -> back to the lecture).
-- Lab progress only counts time. This keeps what the student found: a short note and the readings they noted, for
-- that lecture. The student sees their own; the people who teach the course see their students'. Safe to run again.

create table if not exists public.lab_results (
  user_id   uuid not null references public.profiles on delete cascade,
  lesson_id uuid not null references public.lessons on delete cascade,
  course_id uuid not null references public.courses on delete cascade,
  lab_id    text not null,
  note      text not null default '' check (length(note) <= 2000),
  readings  jsonb not null default '[]'::jsonb check (jsonb_typeof(readings) = 'array' and jsonb_array_length(readings) <= 20),
  saved_at  timestamptz not null default now(),
  primary key (user_id, lesson_id)
);
create index if not exists lab_results_lesson on public.lab_results (lesson_id, saved_at desc);
create index if not exists lab_results_course on public.lab_results (course_id);
alter table public.lab_results enable row level security;

drop policy if exists "lab results read" on public.lab_results;
create policy "lab results read" on public.lab_results for select
  using (user_id = (select auth.uid()) or course_id in (select public.my_staff_course_ids()));

revoke all on public.lab_results from anon;
revoke insert, update, delete on public.lab_results from authenticated;   -- only through save_lab_result()
grant select on public.lab_results to authenticated;
grant all on public.lab_results to service_role;

-- A student saves (or changes) their result for a lecture's lab. The lab and course come from the lecture, never from
-- the caller; the lecture must be open to them.
create or replace function public.save_lab_result(p_lesson uuid, p_note text default '', p_readings jsonb default '[]'::jsonb)
returns public.lab_results
language plpgsql security definer set search_path = public as $$
declare
  l public.lessons;
  r public.lab_results;
  v_note text := trim(coalesce(p_note, ''));
  v_read jsonb;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into l from lessons where id = p_lesson;
  if l.id is null or not public.lesson_open(p_lesson) then raise exception 'This lecture is not open to you'; end if;
  if coalesce(l.lab_id, '') = '' then raise exception 'This lecture has no lab'; end if;
  if public.staff_of_course(l.course_id) then raise exception 'Lab results are saved by students'; end if;
  if length(v_note) > 2000 then raise exception 'Keep the note under 2000 letters'; end if;
  -- readings are short "what: value" pairs; anything else is dropped
  select coalesce(jsonb_agg(jsonb_build_object('label', s.label, 'value', s.value) order by s.n), '[]'::jsonb)
    into v_read
    from (select x.n, left(trim(x.e->>'label'), 80) as label, left(trim(x.e->>'value'), 80) as value
            from jsonb_array_elements(case when jsonb_typeof(p_readings) = 'array' then p_readings else '[]'::jsonb end)
                 with ordinality as x(e, n)
           where jsonb_typeof(x.e) = 'object' and trim(coalesce(x.e->>'label', '')) <> '' and trim(coalesce(x.e->>'value', '')) <> ''
           order by x.n limit 20) s;
  if v_note = '' and jsonb_array_length(v_read) = 0 then raise exception 'Write what you found, or add a reading'; end if;
  insert into lab_results (user_id, lesson_id, course_id, lab_id, note, readings)
  values (auth.uid(), l.id, l.course_id, l.lab_id, v_note, v_read)
  on conflict (user_id, lesson_id) do update set
    course_id = excluded.course_id, lab_id = excluded.lab_id, note = excluded.note, readings = excluded.readings,
    saved_at = now()
  returning * into r;
  return r;
end $$;

-- The results for one lecture, for the people who teach its course. A tutor sees a child's short name, as elsewhere.
create or replace function public.lesson_lab_results(p_lesson uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('user_id', r.user_id, 'name', public.display_name(r.user_id),
                  'note', r.note, 'readings', r.readings, 'saved_at', r.saved_at) order by r.saved_at desc), '[]'::jsonb)
    from (select * from lab_results where lesson_id = p_lesson and course_id in (select public.my_staff_course_ids())
           order by saved_at desc limit 500) r
$$;

revoke execute on function public.save_lab_result(uuid, text, jsonb), public.lesson_lab_results(uuid) from public, anon;
grant execute on function public.save_lab_result(uuid, text, jsonb), public.lesson_lab_results(uuid) to authenticated, service_role;
