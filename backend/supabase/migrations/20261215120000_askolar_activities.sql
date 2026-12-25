-- =====================================================================
-- Askolar 2.0c: one activity, many steps.
-- A teacher builds one assignment from steps: read (a short lesson), a lab, a Python exercise and a quiz.
-- The student does them in one flow. Lab steps count when the database shows the lab was opened;
-- quizzes are marked here from answer keys students can never read. The teacher confirms the mark.
-- Safe to run more than once.
-- =====================================================================
alter table public.assignments add column if not exists steps jsonb not null default '[]';
alter table public.submissions add column if not exists auto_score numeric;
alter table public.submissions add column if not exists auto_max numeric;
alter table public.submissions add column if not exists steps_done jsonb not null default '{}';

-- quiz answers, per assignment: { "<step index>": [right option per question, …] } (teachers of the course only)
create table if not exists public.assignment_keys (
  assignment_id uuid primary key references public.assignments on delete cascade,
  answers       jsonb not null default '{}'
);
alter table public.assignment_keys enable row level security;
drop policy if exists "assignment keys staff" on public.assignment_keys;
create policy "assignment keys staff" on public.assignment_keys for all to authenticated
  using (exists (select 1 from assignments a where a.id = assignment_id and public.staff_of_course(a.course_id)))
  with check (exists (select 1 from assignments a where a.id = assignment_id and public.staff_of_course(a.course_id)));
grant select, insert, update, delete on public.assignment_keys to authenticated;

-- students change only their answer: the automatic mark and the steps done are written by submit_activity alone
create or replace function public.guard_submission() returns trigger
language plpgsql security definer set search_path = public as $$
declare by_fn boolean := coalesce(current_setting('askolar.activity', true), '') = '1';
begin
  if public.is_staff() then
    if tg_op = 'UPDATE' and (new.grade is distinct from old.grade or new.feedback is distinct from old.feedback) then
      new.graded_at := now(); new.graded_by := auth.uid();
    end if;
    if tg_op = 'UPDATE' and not by_fn then new.auto_score := old.auto_score; new.auto_max := old.auto_max; new.steps_done := old.steps_done; end if;
    return new;
  end if;
  if tg_op = 'INSERT' then
    new.grade := null; new.feedback := ''; new.graded_at := null; new.graded_by := null; new.submitted_at := now();
    if not by_fn then new.auto_score := null; new.auto_max := null; new.steps_done := '{}'; end if;
  else
    new.grade := old.grade; new.feedback := old.feedback; new.graded_at := old.graded_at; new.graded_by := old.graded_by;
    new.user_id := old.user_id; new.assignment_id := old.assignment_id; new.submitted_at := now();
    if not by_fn then new.auto_score := old.auto_score; new.auto_max := old.auto_max; new.steps_done := old.steps_done; end if;
  end if;
  return new;
end $$;

-- hand in an activity: the written answer, the quiz answers ({ "<step>": [choice, …] }) and the steps the student finished
create or replace function public.submit_activity(p_assignment uuid, p_answer text default '', p_quiz jsonb default '{}', p_done jsonb default '{}')
returns jsonb language plpgsql security definer set search_path = public as $$
declare a assignments; k jsonb; sc numeric := 0; mx numeric := 0; i int; st jsonb; j int; done jsonb := '{}'; s submissions;
begin
  if auth.uid() is null then raise exception 'Log in first'; end if;
  select * into a from assignments where id = p_assignment;
  if a.id is null or not ((a.published and public.course_visible(a.course_id)) or public.staff_of_course(a.course_id)) then raise exception 'Activity not found'; end if;
  select * into s from submissions where assignment_id = a.id and user_id = auth.uid();
  if s.grade is not null then raise exception 'This work has been marked, so it can no longer be changed'; end if;
  select answers into k from assignment_keys where assignment_id = a.id;
  for i in 0 .. coalesce(jsonb_array_length(a.steps), 0) - 1 loop
    st := a.steps -> i;
    if st->>'kind' = 'quiz' then
      for j in 0 .. coalesce(jsonb_array_length(st->'questions'), 0) - 1 loop
        mx := mx + 1;
        if (p_quiz -> i::text ->> j) is not null and (p_quiz -> i::text ->> j) = (k -> i::text ->> j) then sc := sc + 1; end if;
      end loop;
      done := done || jsonb_build_object(i::text, (p_quiz ? i::text));
    elsif st->>'kind' = 'lab' then   -- a lab counts when the database shows this student opened it
      done := done || jsonb_build_object(i::text, exists (select 1 from lab_progress lp where lp.user_id = auth.uid() and lp.lab_id = st->>'lab_id'));
    else
      done := done || jsonb_build_object(i::text, coalesce((p_done ->> i::text)::boolean, false));
    end if;
  end loop;
  perform set_config('askolar.activity', '1', true);
  insert into submissions (assignment_id, user_id, answer, auto_score, auto_max, steps_done)
  values (a.id, auth.uid(), left(coalesce(p_answer, ''), 20000), case when mx > 0 then sc end, case when mx > 0 then mx end, done)
  on conflict (assignment_id, user_id) do update set answer = excluded.answer, auto_score = excluded.auto_score, auto_max = excluded.auto_max, steps_done = excluded.steps_done;
  perform set_config('askolar.activity', '', true);
  return jsonb_build_object('score', case when mx > 0 then sc end, 'max', case when mx > 0 then mx end, 'done', done);
end $$;
revoke execute on function public.submit_activity(uuid, text, jsonb, jsonb) from public, anon;
grant execute on function public.submit_activity(uuid, text, jsonb, jsonb) to authenticated, service_role;
notify pgrst, 'reload schema';
