-- Askolar, decision D7 (first part): a tutor's sessions and timetable.
--   request -> accepted -> the tutor sets sessions (day, time, length, fee) -> done or cancelled.
-- A session exists only on an accepted request, so a child's sessions exist only after a parent said yes and the tutor
-- accepted. The fee is written on the session when it is made and cannot be edited: cancel and set a new one.
-- Paying a session's fee is not part of this file. Safe to run again.

create table if not exists public.tutor_sessions (
  id           uuid primary key default gen_random_uuid(),
  request_id   uuid not null references public.tutor_requests on delete cascade,
  starts_at    timestamptz not null,
  minutes      int not null check (minutes between 15 and 240),
  fee_minor    int not null default 0 check (fee_minor between 0 and 10000000),
  currency     text not null default 'ETB' check (currency = 'ETB'),
  status       text not null default 'scheduled' check (status in ('scheduled', 'done', 'cancelled')),
  note         text not null default '' check (length(note) <= 300),
  cancelled_by uuid references public.profiles on delete set null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);
create index if not exists tutor_sessions_request on public.tutor_sessions (request_id, starts_at);
create index if not exists tutor_sessions_time on public.tutor_sessions (starts_at) where status = 'scheduled';
create index if not exists tutor_sessions_cancelled_by on public.tutor_sessions (cancelled_by);

-- Who may see a request's sessions: the same people who may see the request.
create or replace function public.may_see_sessions(p_request uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from tutor_requests r where r.id = p_request and (
       r.requester_id = auth.uid()
    or (r.tutor_id = auth.uid() and (not r.needs_parent or r.parent_ok is true))
    or (r.needs_parent and r.requester_id in (select public.my_ward_ids()))
    or public.is_platform_admin()))
$$;

alter table public.tutor_sessions enable row level security;
drop policy if exists "tutor sessions read" on public.tutor_sessions;
create policy "tutor sessions read" on public.tutor_sessions for select using (public.may_see_sessions(request_id));
revoke insert, update, delete on public.tutor_sessions from anon, authenticated;   -- only through the functions below
grant select on public.tutor_sessions to authenticated;
grant all on public.tutor_sessions to service_role;

-- Tells the family: the person who asked, and a child's parents.
create or replace function public.tell_session_family(p_request tutor_requests, p_kind text, p_title text, p_body text) returns void
language plpgsql security definer set search_path = public as $$
declare g record;
begin
  perform notify(p_request.requester_id, p_kind, p_title, p_body, '#my/tutors/mine');
  if p_request.needs_parent then
    for g in select guardian_id from guardianships where student_id = p_request.requester_id and status = 'active' and not public.is_minor(guardian_id) loop
      perform notify(g.guardian_id, p_kind, p_title, p_body, '#my/tutors/mine');
    end loop;
  end if;
end $$;
revoke execute on function public.tell_session_family(tutor_requests, text, text, text) from public, anon, authenticated;

create or replace function public.schedule_session(p_request uuid, p_starts timestamptz, p_minutes int, p_fee_minor int default 0, p_note text default '') returns uuid
language plpgsql security definer set search_path = public as $$
declare r tutor_requests; sid uuid;
begin
  select * into r from tutor_requests where id = p_request for update;
  if r.id is null or r.tutor_id is distinct from auth.uid() or (r.needs_parent and r.parent_ok is not true) then raise exception 'Request not found'; end if;
  if not coalesce(tutor_not_paused(), false) then raise exception 'Your tutor profile is paused'; end if;
  if r.status <> 'accepted' then raise exception 'Accept the request first'; end if;
  if p_starts is null or p_starts < now() or p_starts > now() + interval '180 days' then raise exception 'Choose a time in the next six months'; end if;
  if p_minutes is null or p_minutes not between 15 and 240 then raise exception 'A session lasts from 15 minutes to 4 hours'; end if;
  if coalesce(p_fee_minor, 0) not between 0 and 10000000 then raise exception 'Check the fee'; end if;
  -- one tutor, one place at a time
  perform pg_advisory_xact_lock(hashtextextended('session:' || auth.uid()::text, 0));
  if exists (select 1 from tutor_sessions s join tutor_requests q on q.id = s.request_id
              where q.tutor_id = auth.uid() and s.status = 'scheduled'
                and s.starts_at < p_starts + make_interval(mins => p_minutes)
                and s.starts_at + make_interval(mins => s.minutes) > p_starts) then
    raise exception 'You already have a session at that time';
  end if;
  insert into tutor_sessions (request_id, starts_at, minutes, fee_minor, note)
    values (p_request, p_starts, p_minutes, coalesce(p_fee_minor, 0), left(trim(coalesce(p_note, '')), 300))
    returning id into sid;
  -- the time is written for Ethiopia, where the sessions are
  perform tell_session_family(r, 'session.scheduled', 'A tutoring session was set',
    r.subject || ' · ' || to_char(p_starts at time zone 'Africa/Addis_Ababa', 'DD Mon, HH24:MI'));
  return sid;
end $$;

-- The tutor marks a session done (after it started) or cancels it; the person who asked, or a child's parent, may cancel.
create or replace function public.set_session(p_id uuid, p_status text) returns void
language plpgsql security definer set search_path = public as $$
declare s tutor_sessions; r tutor_requests; is_tutor boolean; is_family boolean;
begin
  select * into s from tutor_sessions where id = p_id for update;
  if s.id is not null then select * into r from tutor_requests where id = s.request_id; end if;
  is_tutor := coalesce(r.tutor_id = auth.uid(), false);
  is_family := coalesce(r.requester_id = auth.uid() or (r.needs_parent and public.is_guardian_of(r.requester_id) and not public.is_minor(auth.uid())), false);
  if s.id is null or not (is_tutor or is_family) then raise exception 'Session not found'; end if;
  if s.status <> 'scheduled' or p_status not in ('done', 'cancelled') or (p_status = 'done' and not is_tutor) then raise exception 'That change is not possible now'; end if;
  if p_status = 'done' and s.starts_at > now() then raise exception 'The session has not started yet'; end if;
  update tutor_sessions set status = p_status, cancelled_by = case when p_status = 'cancelled' then auth.uid() end, updated_at = now() where id = p_id;
  if p_status = 'cancelled' then
    if is_tutor then
      perform tell_session_family(r, 'session.cancelled', 'A tutoring session was cancelled', r.subject);
    else
      perform notify(r.tutor_id, 'session.cancelled', 'A tutoring session was cancelled', r.subject, '#my/tutors/requests');
    end if;
  end if;
end $$;

-- A request that ends takes its coming sessions with it.
create or replace function public.close_request_sessions() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status is distinct from old.status and new.status <> 'accepted' then
    update tutor_sessions set status = 'cancelled', updated_at = now() where request_id = new.id and status = 'scheduled' and starts_at > now();
  end if;
  return new;
end $$;
drop trigger if exists tutor_request_sessions on public.tutor_requests;
create trigger tutor_request_sessions after update of status on public.tutor_requests for each row execute function public.close_request_sessions();

-- The timetable of the person asking: as tutor, as the one who asked, or as a child's parent. One call.
-- From 60 days ago onwards, at most 200.
create or replace function public.my_sessions() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(x.item order by x.starts_at), '[]'::jsonb) from (
    select s.starts_at, jsonb_build_object(
        'id', s.id, 'request_id', r.id, 'subject', r.subject, 'mode', r.mode,
        'starts_at', s.starts_at, 'minutes', s.minutes, 'fee_minor', s.fee_minor, 'currency', s.currency, 'status', s.status, 'note', s.note,
        'as_tutor', r.tutor_id = auth.uid(),
        -- each side sees the other's short name (a child's is first name and initial)
        'with', case when r.tutor_id = auth.uid() then public.display_name(r.requester_id) else public.display_name(r.tutor_id) end,
        'child', case when r.needs_parent and r.requester_id <> auth.uid() and r.tutor_id <> auth.uid() then public.display_name(r.requester_id) end) as item
      from tutor_requests r join tutor_sessions s on s.request_id = r.id
     where auth.uid() is not null and s.starts_at > now() - interval '60 days'
       and (   r.requester_id = auth.uid()
            or (r.tutor_id = auth.uid() and (not r.needs_parent or r.parent_ok is true))
            or (r.needs_parent and r.requester_id in (select public.my_ward_ids())))
     order by s.starts_at limit 200) x
$$;

revoke execute on function public.may_see_sessions(uuid), public.schedule_session(uuid, timestamptz, int, int, text), public.set_session(uuid, text), public.my_sessions() from public, anon;
grant execute on function public.may_see_sessions(uuid), public.schedule_session(uuid, timestamptz, int, int, text), public.set_session(uuid, text), public.my_sessions() to authenticated, service_role;
revoke execute on function public.close_request_sessions() from public, anon, authenticated;

notify pgrst, 'reload schema';
