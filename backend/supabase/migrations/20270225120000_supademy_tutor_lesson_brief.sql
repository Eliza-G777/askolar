-- Supademy: before the lesson, a brief. A family turns sharing on for one tutor relationship (a row in
-- tutor_requests); only then can that tutor read, for the 21 days before today, which subjects the student's
-- marks were weakest in, and which labs they started but did not finish. Off by default, and only possible where
-- the request's own requester_id is the real learner -- the usual case for an online request a student makes
-- themselves, including one a parent approved (the trigger in 20270106120000_askolar_tutor_parent_ok.sql always
-- keeps requester_id as the child's own profile). A parent's own in-person request has no such learner profile
-- (learner_name is free text), so sharing is never offered for those; tutor_lesson_brief simply has nothing to
-- return for them. Safe to run again.

alter table public.tutor_requests add column if not exists share_progress boolean not null default false;

-- The student sets it themselves, or a linked (adult) parent does, any time after the request exists.
create or replace function public.set_tutor_request_progress(p_id uuid, p_on boolean) returns void
language plpgsql security definer set search_path = public as $$
declare r tutor_requests;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into r from tutor_requests where id = p_id for update;
  if r.id is null then raise exception 'Request not found'; end if;
  if not (r.requester_id = auth.uid() or (public.is_guardian_of(r.requester_id) and not public.is_minor(auth.uid()))) then
    raise exception 'Request not found';
  end if;
  update tutor_requests set share_progress = coalesce(p_on, false) where id = p_id;
end $$;
revoke execute on function public.set_tutor_request_progress(uuid, boolean) from public, anon;
grant execute on function public.set_tutor_request_progress(uuid, boolean) to authenticated;

-- Same as 20270106120000_askolar_tutor_parent_ok.sql's answer_child_tutor_request, plus one more box a parent can
-- tick in the same moment: share progress with this tutor too. The old two-argument function is dropped first,
-- or Postgres keeps both and a plain two-argument call becomes ambiguous.
do $$
declare r record;
begin
  for r in select oid from pg_proc where proname = 'answer_child_tutor_request' and pronamespace = 'public'::regnamespace
  loop
    execute format('drop function public.answer_child_tutor_request(%s)', pg_get_function_identity_arguments(r.oid));
  end loop;
end $$;
create or replace function public.answer_child_tutor_request(p_id uuid, p_ok boolean, p_share boolean default false) returns void
language plpgsql security definer set search_path = public as $$
declare r tutor_requests; tname text; child profiles;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into r from tutor_requests where id = p_id for update;
  if r.id is null or not r.needs_parent or auth.uid() = r.requester_id or not public.is_guardian_of(r.requester_id) or public.is_minor(auth.uid()) then
    raise exception 'Request not found';
  end if;
  if r.status <> 'waiting_parent' then raise exception 'That request was already answered'; end if;
  if p_ok is null then raise exception 'Choose yes or no'; end if;
  select full_name into tname from profiles where id = r.tutor_id;
  if p_ok then
    if not exists (select 1 from tutor_profiles t join profiles p on p.id = t.user_id where t.user_id = r.tutor_id and t.status = 'approved' and t.listed and p.role = 'tutor') then
      raise exception 'This tutor is not taking new students now';
    end if;
    update tutor_requests set status = 'requested', parent_ok = true, parent_id = auth.uid(), parent_answered_at = now(), share_progress = coalesce(p_share, false) where id = p_id;
    select * into child from profiles where id = r.requester_id;
    perform notify(r.tutor_id, 'tutor.request', 'New session request: ' || r.subject,
      public.arena_short_name(child.full_name) || case when r.mode = 'online' then ' · online' else ' · in person' end, '#my/tutors/requests');
    perform public.notify_t(r.requester_id, 'tutor.approval.yes', 'tutor_approval_yes', jsonb_build_object('tutor', coalesce(tname, '')), '#my/tutors/mine');
  else
    update tutor_requests set status = 'parent_declined', parent_ok = false, parent_id = auth.uid(), parent_answered_at = now() where id = p_id;
    perform public.notify_t(r.requester_id, 'tutor.approval.no', 'tutor_approval_no', jsonb_build_object('tutor', coalesce(tname, '')), '#my/tutors/mine');
  end if;
end $$;
revoke execute on function public.answer_child_tutor_request(uuid, boolean, boolean) from public, anon;
grant execute on function public.answer_child_tutor_request(uuid, boolean, boolean) to authenticated, service_role;

-- What a tutor sees before a lesson, for one accepted request whose family turned sharing on: the 21 days before
-- today, weakest subjects from marks (gradebook, marked assignments, best exam attempt per exam), and any labs
-- started but not finished. A plain suggested plan sentence, and one lab to open if there is an obvious one.
create or replace function public.tutor_lesson_brief(p_request uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare r tutor_requests; learner uuid; weak jsonb; labs_open jsonb; suggest text; result jsonb;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into r from tutor_requests where id = p_request;
  if r.id is null or r.tutor_id <> auth.uid() then raise exception 'Request not found'; end if;
  if r.status not in ('accepted', 'completed') or not r.share_progress then raise exception 'Not shared for this request'; end if;
  learner := r.requester_id;

  with marks as (
    select 100.0 * s.score / nullif(a.max_points, 0) as pct, c.subject_id as subject, coalesce(a.due_on, s.updated_at::date) as day
    from assessment_scores s join assessments a on a.id = s.assessment_id and a.published
    join classes c on c.id = a.class_id
    where s.score is not null and s.user_id = learner
    union all
    select 100.0 * s.grade / a.points, co.subject_id, coalesce(s.graded_at, s.submitted_at)::date
    from submissions s join assignments a on a.id = s.assignment_id join courses co on co.id = a.course_id
    where s.grade is not null and a.points > 0 and s.user_id = learner
    union all
    (select distinct on (t.exam_id) t.percent, e.subject_id, t.submitted_at::date
    from attempts t join exams e on e.id = t.exam_id
    where t.user_id = learner
    order by t.exam_id, t.percent desc)
  ), recent as (select * from marks where day > current_date - 21 and subject <> ''),
  by_subject as (select subject, round(avg(pct)) as avg_pct, count(*) as n from recent group by subject having count(*) >= 1)
  select coalesce(jsonb_agg(jsonb_build_object('subject', subject, 'percent', avg_pct, 'marks', n) order by avg_pct asc), '[]'::jsonb)
  into weak from by_subject where avg_pct < 70;

  with started as (
    select lp.lab_id, lp.subject_id, l.title, lp.last_at
    from lab_progress lp join labs l on l.id = lp.lab_id and l.published
    where lp.user_id = learner and not lp.completed and lp.last_at > now() - interval '21 days'
  )
  select coalesce(jsonb_agg(jsonb_build_object('lab_id', lab_id, 'subject', subject_id, 'title', title) order by last_at desc), '[]'::jsonb)
  into labs_open from started;

  suggest := case
    when jsonb_array_length(weak) > 0 then 'Start with ' || (weak->0->>'subject') || ': the last three weeks averaged ' || (weak->0->>'percent') || '%.'
    when jsonb_array_length(labs_open) > 0 then 'Finish the lab they already started: ' || (labs_open->0->>'title') || '.'
    else 'No clear weak spot from the last three weeks -- ask what they want to go over.' end;

  select jsonb_build_object('learner', public.display_name(learner), 'weak_subjects', weak, 'labs_to_finish', labs_open, 'plan', suggest,
      'lab_to_open', case when labs_open <> '[]'::jsonb then labs_open->0 else null end)
  into result;
  return result;
end $$;
revoke execute on function public.tutor_lesson_brief(uuid) from public, anon;
grant execute on function public.tutor_lesson_brief(uuid) to authenticated;

notify pgrst, 'reload schema';
