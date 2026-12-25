-- Askolar, Plan C Phase 5: the job queue, the rate limits and the idempotency keys the API server uses.
-- Everything is inside a transaction that is rolled back.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '{"role":"anon"}' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false), null::void
$$;
create or replace function pg_temp.yes(v boolean, label text) returns void language plpgsql as $$
begin if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;
create or replace function pg_temp.refused(q text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then return; end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;

begin;
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', 'Person ' || n), '{"brana":true}'
from unnest(array['q_admin', 'q_teach', 'q_s1', 'q_s2']) n;
insert into schools (slug, name, status, listed) values ('q-school', 'Queue School', 'active', true);
update profiles set school_id = (select id from schools where slug = 'q-school'),
       role = case username when 'q_admin' then 'teacher' when 'q_teach' then 'teacher' else 'student' end
 where username in ('q_admin', 'q_teach', 'q_s1', 'q_s2');
insert into memberships (user_id, school_id, role, status)
select p.id, p.school_id, 'school_admin', 'active' from profiles p where p.username = 'q_admin'
on conflict do nothing;
insert into school_terms (id, school_id, name, starts_on, ends_on)
select '9e000000-0000-4000-8000-000000000001', id, 'Q term', current_date - 30, current_date + 30 from schools where slug = 'q-school';

-- ---------- who may queue ----------
select pg_temp.login('q_teach'); set role authenticated;
select pg_temp.refused($$ select enqueue_report_cards('9e000000-0000-4000-8000-000000000001') $$, 'a teacher queues report cards');
select pg_temp.refused($$ select count(*) from jobs $$, 'a signed-in person reads the queue');
select pg_temp.refused($$ select add_job('report_cards_publish', '{}', 'x') $$, 'a person adds any job');
select pg_temp.refused($$ select * from claim_jobs('me') $$, 'a person claims jobs');
select pg_temp.refused($$ select run_job(gen_random_uuid(), 'me') $$, 'a person runs a job');
select pg_temp.refused($$ select rate_hit('k', 60, 1) $$, 'a person counts rate limits');
select pg_temp.refused($$ select idem_begin('p', 'abcdefgh', 'h') $$, 'a person writes idempotency keys');
select pg_temp.refused($$ select api_cleanup() $$, 'a person cleans');
reset role;

select pg_temp.login('q_admin'); set role authenticated;
do $$
declare a uuid; b uuid;
begin
  a := enqueue_report_cards('9e000000-0000-4000-8000-000000000001');
  b := enqueue_report_cards('9e000000-0000-4000-8000-000000000001');
  perform pg_temp.yes(a = b, 'asking twice gives the same job');
  perform pg_temp.yes(job_status(a)->>'status' = 'queued', 'the person sees their job');
end $$;
reset role;
select pg_temp.login('q_teach'); set role authenticated;
do $$ begin perform pg_temp.yes(job_status((select gen_random_uuid())) is null, 'no such job'); end $$;
reset role;

-- another person sees nothing of it
create temp table q_job as select id from jobs where kind = 'report_cards_publish';
grant select on q_job to authenticated;
select pg_temp.login('q_teach'); set role authenticated;
do $$ begin perform pg_temp.yes(job_status((select id from q_job)) is null, 'only the person who asked sees a job'); end $$;
reset role;

-- ---------- the worker ----------
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
set role service_role;
do $$
declare j jobs; n int;
begin
  select * into j from claim_jobs('w1', 5, 60);
  perform pg_temp.yes(j.id is not null and j.attempts = 1 and j.status = 'running', 'the worker claims the job');
  select count(*) into n from claim_jobs('w2', 5, 60);
  perform pg_temp.yes(n = 0, 'a claimed job is not given twice');
  perform pg_temp.yes(run_job(j.id, 'w2') = 'gone', 'another worker cannot finish it');
  perform pg_temp.yes(run_job(j.id, 'w1') = 'done', 'the job is done');
  select (result->>'count')::int into n from jobs where id = j.id;
  perform pg_temp.yes(n = 2, 'both students have a report card');
  perform pg_temp.yes((select count(*) from report_cards where term_id = '9e000000-0000-4000-8000-000000000001' and published) = 2, 'and they are published');
  perform pg_temp.yes(coalesce(current_setting('request.jwt.claims', true), '') like '%service_role%', 'the worker is itself again afterwards');
end $$;
reset role;

-- a requester who has lost the right: refused by the rule, not tried again
select pg_temp.login('q_admin'); set role authenticated;
select null from enqueue_report_cards('9e000000-0000-4000-8000-000000000001', null, false);
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
update memberships set status = 'ended' where role = 'school_admin' and user_id = (select id from profiles where username = 'q_admin');
set role service_role;
do $$
declare j jobs;
begin
  select * into j from claim_jobs('w1');
  perform pg_temp.yes(run_job(j.id, 'w1') = 'failed', 'a job is refused when the right is gone');
  perform pg_temp.yes((select count(*) from report_cards where term_id = '9e000000-0000-4000-8000-000000000001' and published) = 2, 'and nothing changed');
end $$;
reset role;

-- another failure is tried again later, then given up
insert into jobs (kind, payload, requested_by, max_attempts)
select 'report_cards_publish', '{"term":"not-a-uuid"}', id, 2 from profiles where username = 'q_admin';
set role service_role;
do $$
declare j jobs;
begin
  select * into j from claim_jobs('w1');
  perform pg_temp.yes(run_job(j.id, 'w1') = 'retry', 'a failure is tried again');
  perform pg_temp.yes((select run_at > now() + interval '30 seconds' and status = 'queued' from jobs where id = j.id), 'after a wait');
  update jobs set run_at = now() where id = j.id;
  select * into j from claim_jobs('w1');
  perform pg_temp.yes(run_job(j.id, 'w1') = 'dead', 'and given up after the last try');
  -- a worker that disappears
  update jobs set status = 'running', attempts = 1, locked_by = 'lost', locked_until = now() - interval '1 second' where id = j.id;
  select * into j from claim_jobs('w3');
  perform pg_temp.yes(j.attempts = 2 and j.locked_by = 'w3', 'an expired lease is claimed again');
end $$;

-- ---------- rate limits ----------
do $$
declare w int;
begin
  perform pg_temp.yes(rate_hit('t:a', 3600, 2) = 0 and rate_hit('t:a', 3600, 2) = 0, 'two are allowed');
  w := rate_hit('t:a', 3600, 2);
  perform pg_temp.yes(w between 1 and 3600, 'the third waits');
  perform pg_temp.yes(rate_hit('t:b', 3600, 2) = 0, 'another person is not held back');
end $$;

-- ---------- idempotency ----------
do $$
declare r jsonb;
begin
  perform pg_temp.yes(idem_begin('p1', 'key-0001', 'h1')->>'state' = 'new', 'first time');
  perform pg_temp.yes(idem_begin('p1', 'key-0001', 'h1')->>'state' = 'busy', 'sent again while running');
  perform pg_temp.yes(idem_begin('p1', 'key-0001', 'h2')->>'state' = 'mismatch', 'the same key for something else');
  perform idem_finish('p1', 'key-0001', 201, '{"ok":true}');
  r := idem_begin('p1', 'key-0001', 'h1');
  perform pg_temp.yes(r->>'state' = 'done' and (r->>'status')::int = 201 and (r->'response'->>'ok')::boolean, 'the first answer again');
  perform pg_temp.yes(idem_begin('p2', 'key-0001', 'h1')->>'state' = 'new', 'keys belong to one person');
  perform idem_finish('p2', 'key-0001');
  perform pg_temp.yes(idem_begin('p2', 'key-0001', 'h1')->>'state' = 'new', 'a forgotten key can be used again');
  perform api_cleanup();
end $$;
reset role;
rollback;
select 'api queue tests passed';
