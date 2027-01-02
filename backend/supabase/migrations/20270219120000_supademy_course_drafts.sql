-- =====================================================================
-- Supademy 1.1: drafts of the AI course maker. Run after 20270218120000_supademy_questions.sql. Safe to run again.
--  • A draft belongs to one person who teaches; nobody else can read it, not even the school's admin. It keeps every step, so work goes on another day.
--  • finish_course_draft() publishes the course only when the teacher ticked every part of every lesson, and writes on the course who checked it.
-- =====================================================================
create table if not exists public.course_drafts (
  id         uuid primary key default gen_random_uuid(),
  owner_id   uuid not null default auth.uid() references public.profiles on delete cascade,
  title      text not null default '' check (length(title) <= 160),
  step       text not null default 'start' check (step in ('start', 'plan', 'lessons', 'check', 'done')),
  data       jsonb not null default '{}' check (jsonb_typeof(data) = 'object' and length(data::text) <= 3000000),
  course_id  uuid references public.courses on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists course_drafts_owner on public.course_drafts (owner_id, updated_at desc);
create index if not exists course_drafts_course on public.course_drafts (course_id);
alter table public.course_drafts enable row level security;

create or replace function public.guard_course_draft() returns trigger language plpgsql security definer set search_path = public as $$
begin
  new.updated_at := clock_timestamp();
  if tg_op = 'INSERT' then
    if auth.uid() is not null and not exists (select 1 from profiles where id = auth.uid() and role in ('teacher', 'admin', 'educator', 'tutor')) then raise exception 'Only people who teach can make a course'; end if;
    if (select count(*) from course_drafts where owner_id = new.owner_id) >= 40 then raise exception 'You have 40 drafts. Delete one that you no longer need.'; end if;
  end if;
  return new;
end $$;
revoke execute on function public.guard_course_draft() from public, anon, authenticated;
drop trigger if exists course_drafts_guard on public.course_drafts;
create trigger course_drafts_guard before insert or update on public.course_drafts for each row execute function public.guard_course_draft();
drop policy if exists "own drafts" on public.course_drafts;
create policy "own drafts" on public.course_drafts for all to authenticated using (owner_id = (select auth.uid())) with check (owner_id = (select auth.uid()));
revoke all on public.course_drafts from anon, authenticated;
grant select, delete on public.course_drafts to authenticated;
grant insert (id, title, step, data) on public.course_drafts to authenticated;
grant update (title, step, data) on public.course_drafts to authenticated;

-- Every part of every lesson needs its tick. A tutor's course is not published here: its price and places come first.
create or replace function public.finish_course_draft(p_draft uuid, p_course uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare d course_drafts; c courses; l jsonb; part text; n int := 0;
begin
  select * into d from course_drafts where id = p_draft and owner_id = auth.uid() for update;
  if d.id is null then raise exception 'Draft not found'; end if;
  select * into c from courses where id = p_course;
  if c.id is null or not staff_of_course(p_course) then raise exception 'You can only change your own courses'; end if;
  for l in select * from jsonb_array_elements(case when jsonb_typeof(d.data->'lessons') = 'array' then d.data->'lessons' else '[]' end) loop
    n := n + 1;
    foreach part in array array['goal', 'text', 'example', 'lab', 'questions', 'task'] loop
      if l->'ok'->part is distinct from 'true'::jsonb then raise exception 'Check every part first: lesson %', n; end if;
    end loop;
  end loop;
  if n = 0 or n <> (select count(*) from lessons where course_id = p_course) then raise exception 'The course and its draft are not the same'; end if;
  update courses set published = case when tutor_id is null then true else published end,
    syllabus = syllabus || jsonb_build_object('ai', jsonb_build_object('by', (select full_name from profiles where id = auth.uid()), 'at', current_date)) where id = p_course;
  update course_drafts set step = 'done', course_id = p_course where id = p_draft;
  return jsonb_build_object('published', c.tutor_id is null);
end $$;
revoke execute on function public.finish_course_draft(uuid, uuid) from public, anon;
grant execute on function public.finish_course_draft(uuid, uuid) to authenticated, service_role;

notify pgrst, 'reload schema';
