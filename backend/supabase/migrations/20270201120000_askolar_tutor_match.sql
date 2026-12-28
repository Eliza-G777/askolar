-- =====================================================================
-- Askolar: ask every matching tutor at once, and sell a course that opens at once. Safe to run again.
-- Needs 20270127120000_askolar_person_blocks.sql and everything before it.
--
--  • A family writes ONE request (subject, how, when). Every listed tutor who teaches it sees it, and the first to accept
--    gets it. From there it is an ordinary tutor request: messages, sessions, fees and reviews work as before.
--  • Safety is as strict as for a request to one tutor. A child's request waits for a linked parent, and no tutor sees it
--    before the yes. In person is asked for by a parent only. Until a tutor accepts, tutors see no name at all, only the
--    grade, the subject, the area and what was written. A linked parent may end it at any time, also after it was accepted.
--  • Only tutors the Askolar team checked and listed can see or accept a request.
--  • A tutor may say "available now" for some hours. Families see it, and it ends by itself.
--  • A tutor may let a course open at once: whoever asks gets a place without waiting for a yes. A fee still has to be paid
--    before the lectures open (course_fee_met), and linked parents are told, as before.
-- =====================================================================

-- ---------- Available now ----------
alter table public.tutor_profiles add column if not exists available_until timestamptz;
create or replace function public.set_tutor_available(p_hours int) returns timestamptz
language plpgsql security definer set search_path = public as $$
declare u timestamptz := case when coalesce(p_hours, 0) > 0 then now() + make_interval(hours => least(p_hours, 12)) end;
begin
  if not is_tutor() or not tutor_not_paused() or not tutor_is_open(auth.uid()) then raise exception 'You can take requests once the Askolar team lists your tutor profile'; end if;
  update tutor_profiles set available_until = u where user_id = auth.uid();
  return u;
end $$;

-- ---------- One request to every matching tutor ----------
create table if not exists public.tutor_calls (
  id                 uuid primary key default gen_random_uuid(),
  requester_id       uuid not null references public.profiles on delete cascade,
  subject_id         text not null check (length(subject_id) between 2 and 40),     -- matches tutor_profiles.subjects
  subject            text not null check (length(trim(subject)) between 2 and 60),  -- its name, as in tutor_requests
  mode               text not null check (mode in ('online', 'in_person')),
  area               text not null default '' check (length(area) <= 120),          -- town or sub-city, never an address
  learner_name       text not null default '' check (length(learner_name) <= 40),
  learner_grade      text not null default '' check (length(learner_grade) <= 20),
  times              text not null default '' check (length(times) <= 300),
  message            text not null default '' check (length(message) <= 1000),
  budget             int check (budget is null or budget between 0 and 100000),     -- birr an hour the family has in mind
  status             text not null default 'open' check (status in ('waiting_parent', 'parent_declined', 'open', 'taken', 'cancelled')),
  needs_parent       boolean not null default false,
  parent_ok          boolean,
  parent_id          uuid references public.profiles on delete set null,
  parent_answered_at timestamptz,
  tutor_id           uuid references public.profiles on delete set null,            -- who accepted
  request_id         uuid references public.tutor_requests on delete set null,      -- the ordinary request it became
  agreed_at          timestamptz not null,
  expires_at         timestamptz not null,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now()
);
create index if not exists tutor_calls_open on public.tutor_calls (subject_id, expires_at) where status = 'open';
create index if not exists tutor_calls_requester on public.tutor_calls (requester_id, created_at desc);
create index if not exists tutor_calls_parent on public.tutor_calls (parent_id);
create index if not exists tutor_calls_tutor on public.tutor_calls (tutor_id);
create index if not exists tutor_calls_request on public.tutor_calls (request_id);
drop trigger if exists tutor_calls_touch on public.tutor_calls;
create trigger tutor_calls_touch before update on public.tutor_calls for each row execute function public.touch_updated_at();
alter table public.tutor_calls enable row level security;
-- the family and the Askolar team read the rows. Tutors read open requests only through open_tutor_calls(), without a name.
drop policy if exists "tutor calls read" on public.tutor_calls;
create policy "tutor calls read" on public.tutor_calls for select to authenticated
  using (requester_id = (select auth.uid()) or requester_id in (select public.my_ward_ids()) or (select public.is_platform_admin()));
revoke all on public.tutor_calls from anon, authenticated;       -- every change goes through the functions below
grant select on public.tutor_calls to authenticated;
grant all on public.tutor_calls to service_role;

-- May this tutor take this request? (listed, teaches the subject and that way, and not blocked by the family)
create or replace function public.tutor_fits_call(p_tutor uuid, c public.tutor_calls) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from tutor_profiles t join profiles p on p.id = t.user_id
    where t.user_id = p_tutor and t.status = 'approved' and t.listed and p.role = 'tutor' and c.subject_id = any(t.subjects)
      and case c.mode when 'online' then t.online else t.in_person end)
    and p_tutor <> c.requester_id
    and not exists (select 1 from person_blocks b where b.blocked_id = p_tutor and (b.user_id = c.requester_id or b.user_id = c.parent_id))
$$;

-- Tells the tutors who fit, those available now first (50 at most)
create or replace function public.announce_tutor_call(p_id uuid) returns int
language plpgsql security definer set search_path = public as $$
declare c tutor_calls; t record; n int := 0;
begin
  select * into c from tutor_calls where id = p_id and status = 'open';
  if c.id is null then return 0; end if;
  for t in select tp.user_id from tutor_profiles tp where tp.status = 'approved' and tp.listed and public.tutor_fits_call(tp.user_id, c)
           order by (tp.available_until > now()) desc nulls last, tp.reviewed_at desc nulls last limit 50 loop
    perform public.notify_t(t.user_id, 'tutor.call', 'tutor_call', jsonb_build_object('subject', c.subject, 'grade', c.learner_grade), '#my/tutors/requests');
    n := n + 1;
  end loop;
  return n;
end $$;

create or replace function public.call_tutors(p_subject_id text, p_subject text, p_mode text, p_area text default '', p_times text default '', p_message text default '',
  p_learner_name text default '', p_learner_grade text default '', p_budget int default null, p_agree boolean default false) returns uuid
language plpgsql security definer set search_path = public as $$
declare me profiles; waits boolean; cid uuid; g record;
begin
  select * into me from profiles where id = auth.uid();
  if me.id is null then raise exception 'Please log in'; end if;
  if me.role not in ('student', 'parent') then raise exception 'Only students and parents can ask a tutor for sessions'; end if;
  if not coalesce(p_agree, false) then raise exception 'Read and accept the safety rules first'; end if;
  if p_mode is null or p_mode not in ('online', 'in_person') then raise exception 'Choose online or in person'; end if;
  if p_mode = 'in_person' and me.role <> 'parent' then raise exception 'In-person sessions are asked for by a parent. Ask a parent to make an Askolar account, or choose online.'; end if;
  if length(trim(coalesce(p_subject_id, ''))) < 2 or length(trim(coalesce(p_subject, ''))) < 2 then raise exception 'Choose a subject'; end if;
  if p_budget is not null and p_budget not between 0 and 100000 then raise exception 'Check the price'; end if;
  perform pg_advisory_xact_lock(hashtext('tutor-call-' || me.id::text));
  if (select count(*) from tutor_calls where requester_id = me.id and status in ('waiting_parent', 'open') and expires_at > now()) >= 2 then
    raise exception 'You already have 2 open requests. Cancel one, or wait for a tutor.';
  end if;
  if (select count(*) from tutor_calls where requester_id = me.id and created_at > now() - interval '1 day') >= 6 then
    raise exception 'You asked many times today. Try again tomorrow.';
  end if;
  waits := me.role = 'student' and public.is_minor(me.id);
  insert into tutor_calls (requester_id, subject_id, subject, mode, area, learner_name, learner_grade, times, message, budget, status, needs_parent, agreed_at, expires_at)
  values (me.id, left(trim(p_subject_id), 40), left(trim(p_subject), 60), p_mode, case when p_mode = 'in_person' then left(trim(coalesce(p_area, '')), 120) else '' end,
    left(trim(coalesce(p_learner_name, '')), 40), left(trim(coalesce(p_learner_grade, '')), 20), left(trim(coalesce(p_times, '')), 300), left(trim(coalesce(p_message, '')), 1000), p_budget,
    case when waits then 'waiting_parent' else 'open' end, waits, now(), now() + interval '3 days')
  returning id into cid;
  if waits then
    for g in select gs.guardian_id from guardianships gs where gs.student_id = me.id and gs.status = 'active' and not public.is_minor(gs.guardian_id) loop
      perform public.notify_t(g.guardian_id, 'tutor.approval', 'tutor_call_approval', jsonb_build_object('child', me.full_name, 'subject', left(trim(p_subject), 60)), '#my/tutors/mine');
    end loop;
  else
    perform public.announce_tutor_call(cid);
  end if;
  return cid;
end $$;

-- A linked parent answers their child's request: only a yes shows it to tutors
create or replace function public.answer_child_tutor_call(p_id uuid, p_ok boolean) returns void
language plpgsql security definer set search_path = public as $$
declare c tutor_calls;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  if p_ok is null then raise exception 'Choose yes or no'; end if;
  select * into c from tutor_calls where id = p_id for update;
  if c.id is null or not c.needs_parent or auth.uid() = c.requester_id or not public.is_guardian_of(c.requester_id) or public.is_minor(auth.uid()) then
    raise exception 'Request not found';
  end if;
  if c.status <> 'waiting_parent' then raise exception 'That request was already answered'; end if;
  update tutor_calls set status = case when p_ok then 'open' else 'parent_declined' end, parent_ok = p_ok, parent_id = auth.uid(), parent_answered_at = now(),
    expires_at = case when p_ok then now() + interval '3 days' else expires_at end where id = p_id;
  perform public.notify_t(c.requester_id, case when p_ok then 'tutor.approval.yes' else 'tutor.approval.no' end, case when p_ok then 'tutor_call_yes' else 'tutor_call_no' end,
    jsonb_build_object('subject', c.subject), '#my/tutors/mine');
  if p_ok then perform public.announce_tutor_call(p_id); end if;
end $$;

-- What a tutor sees: open requests that fit them, without a name
create or replace function public.open_tutor_calls() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'subject_id', c.subject_id, 'subject', c.subject, 'mode', c.mode, 'area', c.area, 'learner_grade', c.learner_grade,
      'times', c.times, 'message', c.message, 'budget', c.budget, 'from', case when c.needs_parent then 'student' else (select role from profiles where id = c.requester_id) end,
      'created_at', c.created_at, 'expires_at', c.expires_at) order by c.created_at desc), '[]'::jsonb)
  from (select * from tutor_calls x where x.status = 'open' and x.expires_at > now() and public.tutor_not_paused() and public.tutor_fits_call(auth.uid(), x) order by x.created_at desc limit 50) c
$$;

-- The first tutor to accept gets it. It becomes an accepted tutor request.
create or replace function public.take_tutor_call(p_id uuid) returns uuid
language plpgsql security definer set search_path = public as $$
declare c tutor_calls; rid uuid; g record; tname text;
begin
  if not is_tutor() or not tutor_not_paused() then raise exception 'Only tutors can do this'; end if;
  select * into c from tutor_calls where id = p_id for update;           -- two tutors at once: the second waits here, then reads "taken"
  if c.id is null or not public.tutor_fits_call(auth.uid(), c) then raise exception 'Request not found'; end if;
  if c.status = 'taken' then raise exception 'Another tutor was faster'; end if;
  if c.status <> 'open' or c.expires_at <= now() then raise exception 'This request is no longer open'; end if;
  if c.needs_parent and c.parent_ok is not true then raise exception 'Request not found'; end if;
  if exists (select 1 from tutor_requests where tutor_id = auth.uid() and requester_id = c.requester_id and status in ('waiting_parent', 'requested', 'accepted')) then
    raise exception 'You already have an open request from this family';
  end if;
  insert into tutor_requests (tutor_id, requester_id, learner_name, learner_grade, subject, mode, area, times, message, status, agreed_at, responded_at, needs_parent, parent_ok, parent_id, parent_answered_at)
  values (auth.uid(), c.requester_id, c.learner_name, c.learner_grade, c.subject, c.mode, c.area, c.times, c.message, 'accepted', c.agreed_at, now(), c.needs_parent, c.parent_ok, c.parent_id, c.parent_answered_at)
  returning id into rid;
  update tutor_calls set status = 'taken', tutor_id = auth.uid(), request_id = rid where id = p_id;
  select full_name into tname from profiles where id = auth.uid();
  perform public.notify_t(c.requester_id, 'tutor.request.accepted', 'tutor_call_taken', jsonb_build_object('tutor', coalesce(tname, ''), 'subject', c.subject), '#my/tutors/mine');
  if c.needs_parent then
    for g in select gs.guardian_id from guardianships gs where gs.student_id = c.requester_id and gs.status = 'active' loop
      perform public.notify_t(g.guardian_id, 'tutor.approval', 'tutor_call_taken', jsonb_build_object('tutor', coalesce(tname, ''), 'subject', c.subject), '#my/tutors/mine');
    end loop;
  end if;
  return rid;
end $$;

-- The family ends it: the person who asked, or a linked parent. After a tutor accepted, this ends the sessions too.
create or replace function public.cancel_tutor_call(p_id uuid) returns void
language plpgsql security definer set search_path = public as $$
declare c tutor_calls; r tutor_requests;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into c from tutor_calls where id = p_id for update;
  if c.id is null or not (c.requester_id = auth.uid() or public.is_guardian_of(c.requester_id)) then raise exception 'Request not found'; end if;
  if c.status = 'taken' then select * into r from tutor_requests where id = c.request_id for update; end if;
  if not (c.status in ('waiting_parent', 'open') or coalesce(r.status = 'accepted', false)) then raise exception 'That change is not possible now'; end if;
  update tutor_calls set status = 'cancelled' where id = p_id;
  if r.id is not null then
    update tutor_requests set status = 'cancelled' where id = r.id;       -- its coming sessions close with it (close_request_sessions)
    perform notify(r.tutor_id, 'tutor.request.cancelled', 'A tutor request was cancelled', r.subject, '#my/tutors/requests');
  end if;
end $$;

-- The family's own list: their requests, and those of linked children
create or replace function public.my_tutor_calls() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'subject', c.subject, 'mode', c.mode, 'area', c.area, 'learner_name', c.learner_name, 'learner_grade', c.learner_grade, 'times', c.times,
      'message', c.message, 'budget', c.budget, 'status', case when c.status in ('open', 'waiting_parent') and c.expires_at <= now() then 'expired' else c.status end,
      'mine', c.requester_id = auth.uid(), 'child', case when c.requester_id <> auth.uid() then (select full_name from profiles where id = c.requester_id) end,
      'tutor', case when c.status = 'taken' then (select jsonb_build_object('name', p.full_name, 'username', p.username) from profiles p where p.id = c.tutor_id) end,
      'request_id', c.request_id, 'request_status', (select status from tutor_requests where id = c.request_id), 'created_at', c.created_at, 'expires_at', c.expires_at) order by c.created_at desc), '[]'::jsonb)
  from (select * from tutor_calls x where x.requester_id = auth.uid() or x.requester_id in (select public.my_ward_ids()) order by x.created_at desc limit 50) c
$$;

revoke execute on function public.tutor_fits_call(uuid, public.tutor_calls), public.announce_tutor_call(uuid) from public, anon, authenticated;
revoke execute on function public.set_tutor_available(int), public.call_tutors(text, text, text, text, text, text, text, text, int, boolean), public.answer_child_tutor_call(uuid, boolean),
  public.open_tutor_calls(), public.take_tutor_call(uuid), public.cancel_tutor_call(uuid), public.my_tutor_calls() from public, anon;
grant execute on function public.set_tutor_available(int), public.call_tutors(text, text, text, text, text, text, text, text, int, boolean), public.answer_child_tutor_call(uuid, boolean),
  public.open_tutor_calls(), public.take_tutor_call(uuid), public.cancel_tutor_call(uuid), public.my_tutor_calls() to authenticated, service_role;

insert into public.notification_templates (template, lang, title, body) values
  ('tutor_call', 'en', 'A family needs a tutor: {subject}', '{grade} The first tutor to accept gets it.'),
  ('tutor_call', 'am', 'አስጠኚ የሚፈልግ ቤተሰብ አለ፦ {subject}', '{grade} መጀመሪያ የተቀበለ አስጠኚ ያገኘዋል።'),
  ('tutor_call', 'om', 'Maatiin tokko barsiisaa barbaada: {subject}', '{grade} Barsiisaan jalqaba fudhate argata.'),
  ('tutor_call_approval', 'en', '{child} asks for a tutor', '{subject}. Tutors see nothing until you say yes.'),
  ('tutor_call_approval', 'am', '{child} አስጠኚ ይፈልጋል', '{subject}። እርስዎ እስኪፈቅዱ ድረስ አስጠኚዎች ምንም አያዩም።'),
  ('tutor_call_approval', 'om', '{child} barsiisaa gaafateera', '{subject}. Hanga isin eeyyamtanitti barsiisonni homaa hin argan.'),
  ('tutor_call_yes', 'en', 'Your parent said yes', 'Tutors of {subject} can see your request now.'),
  ('tutor_call_yes', 'am', 'ወላጅዎ ፈቅደዋል', 'የ{subject} አስጠኚዎች አሁን ጥያቄዎን ማየት ይችላሉ።'),
  ('tutor_call_yes', 'om', 'Maatiin kee eeyyamaniiru', 'Barsiisonni {subject} amma gaaffii kee arguu danda''u.'),
  ('tutor_call_no', 'en', 'Your parent said no', 'Your request for {subject} was not sent.'),
  ('tutor_call_no', 'am', 'ወላጅዎ አልፈቀዱም', 'የ{subject} ጥያቄዎ አልተላከም።'),
  ('tutor_call_no', 'om', 'Maatiin kee hin eeyyamne', 'Gaaffiin kee kan {subject} hin ergamne.'),
  ('tutor_call_taken', 'en', '{tutor} accepted', '{subject}. You can now write to each other and agree on the first session.'),
  ('tutor_call_taken', 'am', '{tutor} ተቀብለዋል', '{subject}። አሁን መልእክት መጻጻፍና የመጀመሪያውን ክፍለ ጊዜ መወሰን ትችላላችሁ።'),
  ('tutor_call_taken', 'om', '{tutor} fudhateera', '{subject}. Amma walii barreessuu fi yeroo jalqabaa murteessuu dandeessu.')
on conflict (template, lang) do update set title = excluded.title, body = excluded.body;

-- ---------- A course that opens at once ----------
alter table public.courses add column if not exists instant boolean not null default false;
create or replace function public.set_course_instant(p_course uuid, p_on boolean) returns void
language plpgsql security definer set search_path = public as $$
declare c courses;
begin
  select * into c from courses where id = p_course and tutor_id = auth.uid();
  if c.id is null or not tutor_not_paused() then raise exception 'Course not found'; end if;
  update courses set instant = coalesce(p_on, false) where id = c.id;
end $$;
revoke execute on function public.set_course_instant(uuid, boolean) from public, anon;
grant execute on function public.set_course_instant(uuid, boolean) to authenticated, service_role;

-- the public card, as in 20261224120000, plus "instant"
create or replace function public.tutor_course_card(c public.courses) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', c.id, 'title', c.title, 'subject_id', c.subject_id, 'grade', c.grade, 'description', c.description, 'color', c.color, 'logo', to_jsonb(c)->'logo',
    'meets', c.meets, 'published', c.published, 'tutor_id', c.tutor_id, 'tutor_username', p.username, 'tutor_name', p.full_name,
    'open', c.published and public.tutor_is_open(c.tutor_id), 'instant', c.instant,
    'weeks', (select count(*) from course_units u where u.course_id = c.id), 'lectures', (select count(*) from lessons l where l.course_id = c.id),
    'students', (select count(*) from course_members m where m.course_id = c.id and m.status = 'active'),
    'price', (select jsonb_build_object('amount_minor', x.amount_minor, 'currency', x.currency) from course_prices x where x.course_id = c.id))
  from profiles p where p.id = c.tutor_id
$$;

-- asking for a place, as in 20261223120000. New: in an "instant" course the place is active at once, unless the tutor said no before.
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
  if m.status = 'requested' and not c.instant then raise exception 'You already asked. Wait for the tutor to answer.'; end if;
  if m.status = 'removed' then raise exception 'The tutor ended this place. Ask the tutor to invite you again.'; end if;
  if m.status = 'stopped' and not by_parent then raise exception 'A parent ended this place, so a parent has to ask again'; end if;
  st := case when m.status = 'invited' then 'active'                                -- an invitation is the tutor's yes
             when c.instant and not (m.status is not distinct from 'declined' and m.changed_by is not distinct from c.tutor_id) then 'active' else 'requested' end;
  if st = 'requested' and (select count(*) from course_members where user_id = s and status = 'requested') >= 5 then
    raise exception 'You have 5 requests waiting for an answer. Wait for a tutor to reply first.';
  end if;
  insert into course_members (course_id, user_id, status, note, agreed_at, changed_by) values (c.id, s, st, left(trim(coalesce(p_note, '')), 500), now(), auth.uid())
  on conflict (course_id, user_id) do update set status = excluded.status, note = excluded.note, agreed_at = now(), changed_by = auth.uid(), updated_at = now();
  perform notify(c.tutor_id, case st when 'active' then 'tutor.course.joined' else 'tutor.course.request' end,
    case when st = 'requested' then 'A student asks for a place in your course' when m.status is not distinct from 'invited' then 'A student accepted your invitation' else 'A new student joined your course' end, c.title, '#my/tutors/courses/' || c.id);
  perform tell_guardians(s, 'tutor.course.guardian', case st when 'active' then 'Your child joined a tutor course' else 'Your child asked for a place in a tutor course' end, c.title);
  if by_parent then perform notify(s, 'tutor.course.asked', case st when 'active' then 'A parent got you a place in a course' else 'A parent asked for a place for you' end, c.title, '#my/tutors/places'); end if;
  return st;
end $$;

-- "Download my data" also holds the requests to every tutor
do $patch$
declare d text := pg_get_functiondef('public.my_data()'::regprocedure); mark text := '''requests_to_you'', coalesce(';
begin
  if position('requests_to_every_tutor' in d) > 0 then return; end if;
  if position(mark in d) = 0 then raise exception 'my_data() has changed: add tutor_calls to it by hand'; end if;
  execute replace(d, mark, $new$'requests_to_every_tutor', coalesce((select jsonb_agg(jsonb_build_object('subject', c.subject, 'mode', c.mode, 'area', c.area, 'learner_name', c.learner_name, 'learner_grade', c.learner_grade,
          'times', c.times, 'your_message', c.message, 'budget_birr', c.budget, 'status', c.status, 'parent_said_yes', c.parent_ok, 'asked', c.created_at) order by c.created_at)
        from tutor_calls c where c.requester_id = me.id), '[]'::jsonb),
      $new$ || mark);
end $patch$;
notify pgrst, 'reload schema';
