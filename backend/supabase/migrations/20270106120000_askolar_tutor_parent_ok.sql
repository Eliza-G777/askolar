-- Askolar, decision D2: a child's tutor request goes to a linked parent first.
--   * A request from a student who counts as a child (public.is_minor) waits as "waiting_parent". The tutor sees
--     nothing of it: not the request, not the name, not the message, and gets no notification.
--   * A linked parent says yes (the tutor is told) or no. With no linked parent it keeps waiting.
--   * Adults (18+) and parents ask directly, as before. In-person sessions are still asked for by a parent.
--   * A request from a child that the tutor has not answered yet is moved to waiting_parent too (the one change to
--     existing rows; accepted and finished ones are left as they are).
-- Safe to run again.

alter table public.tutor_requests
  add column if not exists needs_parent boolean not null default false,
  add column if not exists parent_ok boolean,
  add column if not exists parent_id uuid references public.profiles on delete set null,
  add column if not exists parent_answered_at timestamptz;
create index if not exists tutor_requests_parent_idx on public.tutor_requests (parent_id);
alter table public.tutor_requests drop constraint if exists tutor_requests_status_check;
alter table public.tutor_requests add constraint tutor_requests_status_check
  check (status in ('waiting_parent', 'requested', 'accepted', 'declined', 'cancelled', 'completed', 'parent_declined'));

-- ---------------------------------------------------------------------------------------------------------------
-- Who may see a request: the person who asked; the tutor, only when no parent's yes is needed or it was given;
-- a linked parent, for their child's requests that needed their yes; the Askolar team.
drop policy if exists "tutor requests read" on public.tutor_requests;
create policy "tutor requests read" on public.tutor_requests for select
  using (requester_id = (select auth.uid())
         or (tutor_id = (select auth.uid()) and (not needs_parent or parent_ok is true))
         or (needs_parent and requester_id in (select public.my_ward_ids()))
         or (select public.is_platform_admin()));

-- names shown with requests and messages follow the same rule
create or replace function public.tutor_request_people(p_ids uuid[]) returns table (id uuid, name text, role text)
language sql stable security definer set search_path = public as $$
  select p.id, display_name(p.id), p.role from profiles p
  where p.id = any(p_ids) and (p.id = auth.uid() or is_platform_admin() or exists (
    select 1 from tutor_requests r where p.id in (r.tutor_id, r.requester_id) and (
      r.requester_id = auth.uid()
      or (r.tutor_id = auth.uid() and (not r.needs_parent or r.parent_ok is true))
      or (r.needs_parent and r.requester_id in (select public.my_ward_ids())))))
$$;

create or replace function public.in_tutor_request(p_request uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from tutor_requests r where r.id = p_request
    and (r.requester_id = auth.uid() or (r.tutor_id = auth.uid() and (not r.needs_parent or r.parent_ok is true))))
$$;

-- ---------------------------------------------------------------------------------------------------------------
-- Notification texts, in the reader's language. The question to a parent is about a child's safety: it cannot be
-- turned off.
create or replace function public.notification_group(p_kind text) returns text
language sql immutable as $$
  select case
    when p_kind ~ '^tutor\.course\.guardian' then 'system'   -- a parent's approval for a child's course: never switched off
    when p_kind = 'tutor.approval' then 'system'             -- a parent's approval for a child's tutor request: never switched off
    when p_kind ~ '^(tutor|session)' then 'tutors'
    when p_kind ~ '^(competition|team|challenge|round)' then 'compete'
    when p_kind ~ '^(family|guardian|child)' then 'family'
    when p_kind ~ '^(assignment|class|classroom|community|course|lecture|exam|attendance|news|notice|school\.news|report|marks)' then 'school'
    else 'system'   -- account, school.ready, payment and the like
  end
$$;

insert into public.notification_templates (template, lang, title, body) values
  ('tutor_approval', 'en', '{child} asks for a tutor', '{tutor} · {subject}. The tutor sees nothing until you say yes.'),
  ('tutor_approval', 'am', '{child} አስጠኚ ይፈልጋል', '{tutor} · {subject}። እርስዎ እስኪፈቅዱ ድረስ አስጠኚው ምንም አያይም።'),
  ('tutor_approval', 'om', '{child} barsiisaa gaafateera', '{tutor} · {subject}. Hanga isin eeyyamtanitti barsiisaan homaa hin argu.'),
  ('tutor_approval_yes', 'en', 'Your parent said yes', 'Your request to {tutor} was sent.'),
  ('tutor_approval_yes', 'am', 'ወላጅዎ ፈቅደዋል', 'ለ{tutor} ጥያቄዎ ተልኳል።'),
  ('tutor_approval_yes', 'om', 'Maatiin kee eeyyamaniiru', 'Gaaffiin kee {tutor}f ergameera.'),
  ('tutor_approval_no', 'en', 'Your parent said no', 'Your request to {tutor} was not sent.'),
  ('tutor_approval_no', 'am', 'ወላጅዎ አልፈቀዱም', 'ለ{tutor} ጥያቄዎ አልተላከም።'),
  ('tutor_approval_no', 'om', 'Maatiin kee hin eeyyamne', 'Gaaffiin kee {tutor}f hin ergamne.')
on conflict (template, lang) do update set title = excluded.title, body = excluded.body;

-- ---------------------------------------------------------------------------------------------------------------
-- Asking. The same rules as before, plus: a child's request waits for a parent.
create or replace function public.request_tutor(p_tutor uuid, p_subject text, p_mode text, p_area text default '', p_times text default '',
  p_message text default '', p_learner_name text default '', p_learner_grade text default '', p_agree boolean default false) returns uuid
language plpgsql security definer set search_path = public as $$
declare me profiles; t tutor_profiles; rid uuid; waits boolean; g record; tname text; subj text;
begin
  select * into me from profiles where id = auth.uid();
  if me.id is null then raise exception 'Please log in'; end if;
  if me.role not in ('student','parent') then raise exception 'Only students and parents can ask a tutor for sessions'; end if;
  if not coalesce(p_agree, false) then raise exception 'Read and accept the safety rules first'; end if;
  select * into t from tutor_profiles where user_id = p_tutor and status = 'approved' and listed;
  if t.user_id is null or (select role from profiles where id = p_tutor) <> 'tutor' then raise exception 'This tutor is not available'; end if;
  if p_mode not in ('online','in_person') then raise exception 'Choose online or in person'; end if;
  if p_mode = 'in_person' and me.role <> 'parent' then raise exception 'In-person sessions are asked for by a parent. Ask a parent to make an Askolar account, or choose online.'; end if;
  if (p_mode = 'online' and not t.online) or (p_mode = 'in_person' and not t.in_person) then raise exception 'This tutor does not teach that way'; end if;
  if exists (select 1 from tutor_requests where tutor_id = p_tutor and requester_id = me.id and status in ('waiting_parent','requested','accepted')) then
    raise exception 'You already have an open request with this tutor';
  end if;
  if (select count(*) from tutor_requests where requester_id = me.id and status in ('waiting_parent','requested')) >= 5 then
    raise exception 'You have 5 requests waiting for an answer. Wait for a tutor to reply first.';
  end if;
  waits := me.role = 'student' and public.is_minor(me.id);
  subj := left(trim(p_subject), 60);
  insert into tutor_requests (tutor_id, requester_id, learner_name, learner_grade, subject, mode, area, times, message, agreed_at, needs_parent, status)
  values (p_tutor, me.id, left(trim(coalesce(p_learner_name, '')), 40), left(trim(coalesce(p_learner_grade, '')), 20), subj, p_mode,
          case when p_mode = 'in_person' then left(trim(coalesce(p_area, '')), 120) else '' end,
          left(trim(coalesce(p_times, '')), 300), left(trim(coalesce(p_message, '')), 1000), now(),
          waits, case when waits then 'waiting_parent' else 'requested' end)
  returning id into rid;
  if waits then
    select full_name into tname from profiles where id = p_tutor;
    for g in select gs.guardian_id from guardianships gs where gs.student_id = me.id and gs.status = 'active' and not public.is_minor(gs.guardian_id) loop
      perform public.notify_t(g.guardian_id, 'tutor.approval', 'tutor_approval',
        jsonb_build_object('child', me.full_name, 'tutor', coalesce(tname, ''), 'subject', subj), '#my/tutors/mine');
    end loop;
  else
    perform notify(p_tutor, 'tutor.request', 'New session request: ' || subj, display_name(me.id) || case when p_mode = 'online' then ' · online' else ' · in person' end, '#my/tutors/requests');
  end if;
  return rid;
end $$;

-- A linked parent answers: yes sends the request to the tutor, no ends it. The tutor is told only of a yes.
create or replace function public.answer_child_tutor_request(p_id uuid, p_ok boolean) returns void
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
    update tutor_requests set status = 'requested', parent_ok = true, parent_id = auth.uid(), parent_answered_at = now() where id = p_id;
    select * into child from profiles where id = r.requester_id;
    -- the tutor sees a child's short name, as in the request itself
    perform notify(r.tutor_id, 'tutor.request', 'New session request: ' || r.subject,
      public.arena_short_name(child.full_name) || case when r.mode = 'online' then ' · online' else ' · in person' end, '#my/tutors/requests');
    perform public.notify_t(r.requester_id, 'tutor.approval.yes', 'tutor_approval_yes', jsonb_build_object('tutor', coalesce(tname, '')), '#my/tutors/mine');
  else
    update tutor_requests set status = 'parent_declined', parent_ok = false, parent_id = auth.uid(), parent_answered_at = now() where id = p_id;
    perform public.notify_t(r.requester_id, 'tutor.approval.no', 'tutor_approval_no', jsonb_build_object('tutor', coalesce(tname, '')), '#my/tutors/mine');
  end if;
end $$;
revoke execute on function public.answer_child_tutor_request(uuid, boolean) from public, anon;
grant execute on function public.answer_child_tutor_request(uuid, boolean) to authenticated, service_role;

-- The tutor accepts, declines or completes; the family cancels (also while waiting for a parent).
create or replace function public.set_tutor_request(p_id uuid, p_status text, p_note text default '') returns void
language plpgsql security definer set search_path = public as $$
declare r tutor_requests; other uuid; ok boolean := false; hidden boolean;
begin
  select * into r from tutor_requests where id = p_id;
  -- a request still waiting for a parent does not exist for the tutor
  hidden := r.needs_parent and r.parent_ok is not true;
  if r.id is null or auth.uid() not in (r.tutor_id, r.requester_id) or (auth.uid() = r.tutor_id and hidden) then raise exception 'Request not found'; end if;
  if auth.uid() = r.tutor_id then
    ok := (r.status = 'requested' and p_status in ('accepted','declined')) or (r.status = 'accepted' and p_status in ('completed','cancelled'));
    other := r.requester_id;
  else
    ok := r.status in ('waiting_parent','requested','accepted') and p_status = 'cancelled';
    other := r.tutor_id;
  end if;
  if not ok then raise exception 'That change is not possible now'; end if;
  update tutor_requests set status = p_status, responded_at = coalesce(responded_at, now()),
    tutor_note = case when auth.uid() = r.tutor_id and p_note is not null and p_note <> '' then left(trim(p_note), 500) else tutor_note end
  where id = p_id;
  if other = r.tutor_id and hidden then return; end if;   -- the tutor never heard of it
  perform notify(other, 'tutor.request.' || p_status,
    case p_status when 'accepted' then 'Your tutor request was accepted' when 'declined' then 'Your tutor request was declined'
      when 'completed' then 'Sessions marked as finished: you can write a review' else 'A tutor request was cancelled' end,
    r.subject, case when other = r.tutor_id then '#my/tutors/requests' else '#my/tutors/mine' end);
end $$;

-- ---------------------------------------------------------------------------------------------------------------
-- "Next up" tells a parent there is something to answer
create or replace function public.next_up(p_limit int default 8)
returns table (kind text, ref text, title text, detail text, due timestamptz, n int, link text, weight int)
language plpgsql stable security invoker set search_path = public as $$
declare me uuid := auth.uid(); r text; lim int := least(greatest(coalesce(p_limit, 8), 1), 20);
begin
  if me is null then return; end if;
  select role into r from profiles where id = me;
  return query
  with items as (
    -- a student: work with a due date that is not handed in yet (overdue ones first, up to two weeks back)
    select 'handin'::text k, a.id::text rf, a.title t, coalesce(c.title, '') d,
           (a.due_date + 1)::timestamptz - interval '1 second' du, 1 nn, '#assignment-' || a.id lk,
           case when a.due_date < current_date then 10 else 20 end w
      from assignments a join courses c on c.id = a.course_id
     where r = 'student' and a.published and a.due_date is not null and a.due_date >= current_date - 14
       and not exists (select 1 from submissions s where s.assignment_id = a.id and s.user_id = me)
    union all
    -- a student: a lecture that starts in the next two days, or started in the last two hours (and is already released)
    select 'lecture', l.id::text, l.title, coalesce(c.title, ''), l.scheduled_at, 1, '#lectures/' || to_char(l.scheduled_at at time zone 'UTC', 'YYYY-MM-DD'), 30
      from lessons l join courses c on c.id = l.course_id
     where r = 'student' and l.scheduled_at is not null
       and l.scheduled_at between now() - interval '2 hours' and now() + interval '2 days'
       and (l.release_at is null or l.release_at <= now())
    union all
    -- a teacher: hand-ins waiting for a mark in their own courses (one line, with the number)
    select 'mark', null, '', '', min(s.submitted_at), count(*)::int, '#my/academy/assignments', 15
      from submissions s join assignments a on a.id = s.assignment_id join courses c on c.id = a.course_id
     where r in ('teacher', 'educator') and c.created_by = me and s.grade is null
    having count(*) > 0
    union all
    -- a tutor: new requests waiting for an answer (what a tutor may read is decided by the requests table's own rules)
    select 'request', null, '', '', min(q.created_at), count(*)::int, '#my/tutors/requests', 12
      from tutor_requests q
     where r = 'tutor' and q.tutor_id = me and q.status = 'requested'
    having count(*) > 0
    union all
    -- a parent: a child's tutor requests waiting for their yes or no
    select 'approve', null, '', '', min(q.created_at), count(*)::int, '#my/tutors/mine', 9
      from tutor_requests q
     where r = 'parent' and q.needs_parent and q.status = 'waiting_parent' and q.requester_id in (select public.my_ward_ids())
    having count(*) > 0
    union all
    -- a parent: a linked child marked absent today (only for children the parent is linked to: the attendance rules decide)
    select 'absent', att.user_id::text, coalesce(public.linked_child_name(att.user_id), ''), '', att.day::timestamptz, 1, '#my/family', 11
      from attendance att
     where r = 'parent' and att.day = current_date and att.status = 'absent' and public.is_guardian_of(att.user_id)
  )
  select i.k, i.rf, i.t, i.d, i.du, i.nn, i.lk, i.w from items i order by i.w, i.du nulls last, i.t limit lim;
end $$;
revoke execute on function public.next_up(int) from public, anon;
grant execute on function public.next_up(int) to authenticated;

-- ---------------------------------------------------------------------------------------------------------------
-- A child's request the tutor has not answered waits for a parent too, and the parents are asked.
do $$
declare m record; g record;
begin
  for m in
    update tutor_requests q set status = 'waiting_parent', needs_parent = true
      from profiles p
     where p.id = q.requester_id and p.role = 'student' and public.is_minor(p.id) and q.status = 'requested' and not q.needs_parent
    returning q.id, q.requester_id, q.tutor_id, q.subject, p.full_name
  loop
    for g in select gs.guardian_id from guardianships gs where gs.student_id = m.requester_id and gs.status = 'active' and not public.is_minor(gs.guardian_id) loop
      perform public.notify_t(g.guardian_id, 'tutor.approval', 'tutor_approval',
        jsonb_build_object('child', m.full_name, 'tutor', (select full_name from profiles where id = m.tutor_id), 'subject', m.subject), '#my/tutors/mine');
    end loop;
  end loop;
end $$;

notify pgrst, 'reload schema';
