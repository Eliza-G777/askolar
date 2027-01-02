-- Supademy: the rest of tutor recruiting. Safe to run again. Needs 20270220120000_supademy_tutor_recruit.sql
-- and 20270218120000_supademy_questions.sql (exams of every kind).
--
-- The subject check reuses an ordinary exam (open to everyone, school_id null) that a platform admin marks
-- "tutor_check" for one subject. It can hold only rule-markable kinds (no "short"), so it is marked at once,
-- the same as the rest of item 2. recruit_record_subject_check() reads the applicant's own attempt and
-- writes only whether they passed, when, and which exam -- never the answers themselves.
--
-- recruit_save_review() is where the AI's transcript-and-checklist (item 4, point 4) is kept: the applicant's
-- own written safety answer, and -- for a voice sample only -- what the AI made of it. A video sample has no
-- AI step in this release: a person on the team watches it, the same as a talk with the team has no AI step
-- either. The AI never writes recruit_decision; only recruit_decide() (20270220120000) does that.

alter table public.exams add column if not exists tutor_check boolean not null default false;
create index if not exists exams_tutor_check on public.exams (subject_id) where tutor_check;

create or replace function public.recruit_set_subject_check_exam(p_exam uuid, p_on boolean) returns void
language plpgsql security definer set search_path = public as $$
declare e exams;
begin
  if not public.is_platform_admin() then raise exception 'Only the Supademy team sets up the subject check'; end if;
  select * into e from exams where id = p_exam;
  if e.id is null then raise exception 'Exam not found'; end if;
  if p_on then
    if not e.published or e.school_id is not null then raise exception 'A subject check must be published and open to everyone (no school)'; end if;
    if exists (select 1 from exam_questions where exam_id = p_exam and kind = 'short') then
      raise exception 'A subject check cannot have a "short answer" question: every question must be marked at once'; end if;
  end if;
  update exams set tutor_check = p_on where id = p_exam;
end $$;
revoke execute on function public.recruit_set_subject_check_exam(uuid, boolean) from public, anon;
grant execute on function public.recruit_set_subject_check_exam(uuid, boolean) to authenticated;

-- every subject that has one, for the applicant to choose from
create or replace function public.recruit_subject_check_exams() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', id, 'title', title, 'subject_id', subject_id, 'pass_mark', pass_mark) order by subject_id), '[]'::jsonb)
  from exams where tutor_check and published
$$;
revoke execute on function public.recruit_subject_check_exams() from public, anon;
grant execute on function public.recruit_subject_check_exams() to authenticated;

-- the applicant's own attempt at one of those exams decides their subject check; never the answers, only pass/fail
create or replace function public.recruit_record_subject_check(p_attempt uuid) returns boolean
language plpgsql security definer set search_path = public as $$
declare a attempts; e exams; ok boolean;
begin
  if auth.uid() is null or not public.is_tutor() then raise exception 'Tutors only'; end if;
  select * into a from attempts where id = p_attempt and user_id = auth.uid();
  if a.id is null then raise exception 'That attempt is not yours'; end if;
  select * into e from exams where id = a.exam_id and tutor_check;
  if e.id is null then raise exception 'That is not a subject check exam'; end if;
  ok := a.percent >= e.pass_mark;
  perform set_config('askolar.tutor_ok', '1', true);
  update tutor_profiles set subject_check = jsonb_build_object('passed', ok, 'at', now(), 'exam_id', e.id, 'subject_id', e.subject_id, 'percent', a.percent) where user_id = auth.uid();
  return ok;
end $$;
revoke execute on function public.recruit_record_subject_check(uuid) from public, anon;
grant execute on function public.recruit_record_subject_check(uuid) to authenticated;

-- the applicant's written safety answer, and (voice samples only) the AI's transcript and checklist points
create or replace function public.recruit_save_review(p_safety text, p_transcript jsonb default null) returns void
language plpgsql security definer set search_path = public as $$
declare mine tutor_profiles; t jsonb := coalesce(p_transcript, '{}'::jsonb);
begin
  if auth.uid() is null or not public.is_tutor() then raise exception 'Tutors only'; end if;
  select * into mine from tutor_profiles where user_id = auth.uid();
  if mine is null or mine.recruit_decision <> '' then raise exception 'Not now'; end if;
  if length(coalesce(p_safety, '')) > 3000 then raise exception 'That is too long'; end if;
  if length(t::text) > 20000 then raise exception 'That is too long'; end if;
  perform set_config('askolar.tutor_ok', '1', true);
  update tutor_profiles set safety_answer = trim(coalesce(p_safety, '')), sample_transcript = t where user_id = auth.uid();
end $$;
revoke execute on function public.recruit_save_review(text, jsonb) from public, anon;
grant execute on function public.recruit_save_review(text, jsonb) to authenticated;
notify pgrst, 'reload schema';
