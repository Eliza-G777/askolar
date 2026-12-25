-- Askolar, Plan C Phase 5: what the API server needs from the database.
--   1. A job queue for slow work (report cards, certificates), with retries and a list of the jobs that gave up.
--   2. Rate limits for the public addresses.
--   3. Idempotency keys, so a request sent twice (slow network, double tap) is carried out once.
-- Safe to run again. Nothing here is used until the API functions are deployed; applying it changes nothing a person sees.

-- ---------- 1. The queue ----------
create table if not exists public.jobs (
  id           uuid primary key default gen_random_uuid(),
  lane         text not null default 'bulk' check (lane in ('interactive', 'bulk')),
  kind         text not null check (kind in ('report_cards_publish', 'certificates_issue')),
  payload      jsonb not null default '{}',
  requested_by uuid not null references public.profiles on delete cascade,
  status       text not null default 'queued' check (status in ('queued', 'running', 'done', 'failed', 'dead')),
  attempts     int not null default 0,
  max_attempts int not null default 6 check (max_attempts between 1 and 20),
  run_at       timestamptz not null default now(),
  locked_by    text,
  locked_until timestamptz,
  result       jsonb,
  last_error   text,
  idem_key     text,
  created_at   timestamptz not null default now(),
  finished_at  timestamptz
);
create index if not exists jobs_ready on public.jobs (lane, run_at) where status = 'queued';
create index if not exists jobs_running on public.jobs (locked_until) where status = 'running';
create index if not exists jobs_person on public.jobs (requested_by, created_at desc);
-- one waiting or running job per piece of work: asking again gives back the same job
create unique index if not exists jobs_one_open on public.jobs (idem_key) where status in ('queued', 'running') and idem_key is not null;
alter table public.jobs enable row level security;   -- no policy: read only through job_status()
revoke all on public.jobs from anon, authenticated;
grant all on public.jobs to service_role;

create or replace function public.add_job(p_kind text, p_payload jsonb, p_idem text) returns uuid
language plpgsql security definer set search_path = public as $$
declare j uuid;
begin
  if auth.uid() is null then raise exception 'Please log in first'; end if;
  insert into jobs (kind, payload, requested_by, idem_key) values (p_kind, p_payload, auth.uid(), p_idem)
    on conflict (idem_key) where status in ('queued', 'running') and idem_key is not null do nothing
    returning id into j;
  if j is null then select id into j from jobs where idem_key = p_idem and status in ('queued', 'running'); end if;
  return j;
end $$;
revoke execute on function public.add_job(text, jsonb, text) from public, anon, authenticated;

-- The two things a person may queue. Who may is decided here, and again by the function that does the work.
create or replace function public.enqueue_report_cards(p_term uuid, p_section uuid default null, p_publish boolean default true) returns uuid
language plpgsql security definer set search_path = public as $$
declare t school_terms;
begin
  select * into t from school_terms where id = p_term;
  if t.id is null or not coalesce(school_admin_of(t.school_id), false) then raise exception 'Only the school''s admins publish report cards'; end if;
  return add_job('report_cards_publish', jsonb_build_object('term', p_term, 'section', p_section, 'publish', coalesce(p_publish, true)),
    'report_cards:' || p_term || ':' || coalesce(p_section::text, 'all') || ':' || coalesce(p_publish, true));
end $$;

create or replace function public.enqueue_certificates(p_comp uuid) returns uuid
language plpgsql security definer set search_path = public as $$
begin
  if not coalesce(organizes_competition(p_comp), false) then raise exception 'Only the organizers can do this'; end if;
  return add_job('certificates_issue', jsonb_build_object('competition', p_comp), 'certificates:' || p_comp);
end $$;

-- What became of a job: only for the person who asked for it.
create or replace function public.job_status(p_id uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', id, 'kind', kind, 'status', status, 'attempts', attempts, 'result', result,
                            'created_at', created_at, 'finished_at', finished_at)
    from jobs where id = p_id and requested_by = auth.uid()
$$;

revoke execute on function public.enqueue_report_cards(uuid, uuid, boolean), public.enqueue_certificates(uuid), public.job_status(uuid) from public, anon;
grant execute on function public.enqueue_report_cards(uuid, uuid, boolean), public.enqueue_certificates(uuid), public.job_status(uuid) to authenticated, service_role;

-- ---------- The worker (service role only) ----------
create or replace function public.claim_jobs(p_worker text, p_n int default 5, p_lease_seconds int default 120) returns setof public.jobs
language plpgsql security definer set search_path = public as $$
begin
  -- a worker that stopped without answering: its job goes back, or gives up when it has had all its tries
  update jobs set status = case when attempts >= max_attempts then 'dead' else 'queued' end,
                  finished_at = case when attempts >= max_attempts then now() end,
                  last_error = 'The worker did not finish in time', locked_by = null, locked_until = null
   where status = 'running' and locked_until < now();
  return query
    update jobs j set status = 'running', attempts = j.attempts + 1, locked_by = p_worker,
                      locked_until = now() + make_interval(secs => greatest(p_lease_seconds, 10))
     where j.id in (select id from jobs where status = 'queued' and run_at <= now()
                     order by (lane = 'bulk'), run_at
                     for update skip locked limit least(greatest(p_n, 1), 50))
     returning j.*;
end $$;

-- Does one claimed job, in the name of the person who asked: the same rules decide as when they press the button.
-- A job that fails is tried again later (30 s, doubling, at most 1 hour); after max_attempts it is left as 'dead' for a person to look at.
-- A refusal by the rules is not tried again.
create or replace function public.run_job(p_id uuid, p_worker text) returns text
language plpgsql security definer set search_path = public as $$
declare j jobs; n int; before text := current_setting('request.jwt.claims', true); msg text; code text; wait int;
begin
  select * into j from jobs where id = p_id and status = 'running' and locked_by = p_worker for update;
  if j.id is null then return 'gone'; end if;
  begin
    perform set_config('request.jwt.claims', json_build_object('sub', j.requested_by, 'role', 'authenticated')::text, true);
    perform set_config('request.jwt.claim.sub', j.requested_by::text, true);
    if j.kind = 'report_cards_publish' then
      n := publish_report_cards((j.payload->>'term')::uuid, (j.payload->>'section')::uuid, coalesce((j.payload->>'publish')::boolean, true));
    elsif j.kind = 'certificates_issue' then
      n := issue_competition_certificates((j.payload->>'competition')::uuid);
    end if;
    perform set_config('request.jwt.claims', coalesce(before, ''), true);
    perform set_config('request.jwt.claim.sub', '', true);
    update jobs set status = 'done', result = jsonb_build_object('count', n), last_error = null, finished_at = now(), locked_by = null, locked_until = null where id = j.id;
    return 'done';
  exception when others then
    get stacked diagnostics msg = message_text, code = returned_sqlstate;
  end;
  perform set_config('request.jwt.claims', coalesce(before, ''), true);
  perform set_config('request.jwt.claim.sub', '', true);
  if code = 'P0001' then      -- raised on purpose by a rule
    update jobs set status = 'failed', last_error = left(msg, 500), finished_at = now(), locked_by = null, locked_until = null where id = j.id;
    return 'failed';
  end if;
  if j.attempts >= j.max_attempts then
    update jobs set status = 'dead', last_error = left(msg, 500), finished_at = now(), locked_by = null, locked_until = null where id = j.id;
    return 'dead';
  end if;
  wait := least(3600, 30 * (2 ^ j.attempts)::int);
  update jobs set status = 'queued', last_error = left(msg, 500), locked_by = null, locked_until = null,
                  run_at = now() + make_interval(secs => wait + floor(random() * wait * 0.2)::int) where id = j.id;
  return 'retry';
end $$;
revoke execute on function public.claim_jobs(text, int, int), public.run_job(uuid, text) from public, anon, authenticated;
grant execute on function public.claim_jobs(text, int, int), public.run_job(uuid, text) to service_role;

-- ---------- 2. Rate limits ----------
create table if not exists public.rate_limits (
  key          text not null,
  window_start timestamptz not null,
  hits         int not null default 0,
  primary key (key, window_start)
);
alter table public.rate_limits enable row level security;
revoke all on public.rate_limits from anon, authenticated;
grant all on public.rate_limits to service_role;

-- Counts one request. 0 = go on; otherwise the number of seconds to wait.
create or replace function public.rate_hit(p_key text, p_seconds int, p_max int) returns int
language plpgsql security definer set search_path = public as $$
declare start timestamptz := to_timestamp(floor(extract(epoch from now()) / p_seconds) * p_seconds); n int;
begin
  insert into rate_limits as r (key, window_start, hits) values (left(p_key, 200), start, 1)
    on conflict (key, window_start) do update set hits = r.hits + 1 returning hits into n;
  if n <= p_max then return 0; end if;
  return greatest(1, ceil(extract(epoch from start + make_interval(secs => p_seconds) - now()))::int);
end $$;
revoke execute on function public.rate_hit(text, int, int) from public, anon, authenticated;
grant execute on function public.rate_hit(text, int, int) to service_role;

-- ---------- 3. Idempotency keys ----------
create table if not exists public.idempotency_keys (
  person       text not null,
  key          text not null check (length(key) between 8 and 100),
  request_hash text not null,
  status       int,               -- null while the first request is still being carried out
  response     jsonb,
  created_at   timestamptz not null default now(),
  primary key (person, key)
);
create index if not exists idempotency_keys_age on public.idempotency_keys (created_at);
alter table public.idempotency_keys enable row level security;
revoke all on public.idempotency_keys from anon, authenticated;
grant all on public.idempotency_keys to service_role;

-- 'new' = carry it out; 'done' = here is the first answer again; 'busy' = the first one is still running;
-- 'mismatch' = the key was used for something else.
create or replace function public.idem_begin(p_person text, p_key text, p_hash text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r idempotency_keys;
begin
  delete from idempotency_keys where person = p_person and key = p_key
     and (created_at < now() - interval '24 hours' or (status is null and created_at < now() - interval '2 minutes'));
  insert into idempotency_keys (person, key, request_hash) values (p_person, p_key, p_hash) on conflict do nothing;
  if found then return jsonb_build_object('state', 'new'); end if;
  select * into r from idempotency_keys where person = p_person and key = p_key;
  if r.request_hash is distinct from p_hash then return jsonb_build_object('state', 'mismatch'); end if;
  if r.status is null then return jsonb_build_object('state', 'busy'); end if;
  return jsonb_build_object('state', 'done', 'status', r.status, 'response', r.response);
end $$;

-- Keeps the answer; with no status, forgets the key so the request can be tried again.
create or replace function public.idem_finish(p_person text, p_key text, p_status int default null, p_response jsonb default null) returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_status is null then delete from idempotency_keys where person = p_person and key = p_key;
  else update idempotency_keys set status = p_status, response = p_response where person = p_person and key = p_key; end if;
end $$;
revoke execute on function public.idem_begin(text, text, text), public.idem_finish(text, text, int, jsonb) from public, anon, authenticated;
grant execute on function public.idem_begin(text, text, text), public.idem_finish(text, text, int, jsonb) to service_role;

-- ---------- Cleaning (run by the worker) ----------
create or replace function public.api_cleanup() returns void
language sql security definer set search_path = public as $$
  delete from rate_limits where window_start < now() - interval '2 days';
  delete from idempotency_keys where created_at < now() - interval '24 hours';
  delete from jobs where status in ('done', 'failed') and finished_at < now() - interval '30 days';
$$;
revoke execute on function public.api_cleanup() from public, anon, authenticated;
grant execute on function public.api_cleanup() to service_role;

notify pgrst, 'reload schema';
