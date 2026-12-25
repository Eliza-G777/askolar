-- =====================================================================
-- One activity, many steps: quiz keys are hidden, marking happens in the database, students cannot fake it.
-- Runs after open_platform_test.sql (same database).
-- =====================================================================
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p uuid) returns void language sql as $$
  select set_config('request.jwt.claims', case when p is null then '' else json_build_object('sub', p, 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.refused(q text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then return; end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
create or replace function pg_temp.count_is(q text, n int, label text) returns void language plpgsql as $$
declare got int;
begin
  execute 'with x as (' || q || ') select count(*) from x' into got;
  if got <> n then raise exception 'TEST FAILED: % (expected %, got %)', label, n, got; end if;
end $$;
create or replace function pg_temp.is_true(q text, label text) returns void language plpgsql as $$
declare v boolean;
begin
  execute q into v;
  if v is not true then raise exception 'TEST FAILED: %', label; end if;
end $$;

-- the course teacher turns the worksheet into a three-step activity: a lab, a quiz of two questions, a short reading
set role authenticated;
select pg_temp.login('22222222-2222-4222-8222-222222222222');
update assignments set steps = '[{"kind":"lab","lab_id":"ohms-law"},{"kind":"quiz","questions":[{"q":"V = ?","options":["IR","I/R"]},{"q":"Unit of R","options":["volt","ohm"]}]},{"kind":"read","title":"Why it matters","body":"…"}]'
  where id = 'e1111111-1111-4111-8111-111111111111';
insert into assignment_keys values ('e1111111-1111-4111-8111-111111111111', '{"1":[0,1]}') on conflict (assignment_id) do update set answers = excluded.answers;
select pg_temp.count_is($$ select 1 from assignment_keys $$, 1, 'the teacher reads the key');

-- a student
select pg_temp.login('44444444-4444-4444-8444-444444444444');
select pg_temp.count_is($$ select 1 from assignment_keys $$, 0, 'students never read the answer key');
select pg_temp.refused($$ insert into assignment_keys values ('e1111111-1111-4111-8111-111111111111', '{}') $$, 'a student writes a key');
select pg_temp.is_true($$ select (submit_activity('e1111111-1111-4111-8111-111111111111', 'I measured it', '{"1":[0,0]}', '{"2":true}')->>'score')::int = 1 $$, 'the quiz is marked by the database');
select pg_temp.is_true($$ select auto_score = 1 and auto_max = 2 and (steps_done->>'2')::boolean and not (steps_done->>'0')::boolean from submissions where user_id = auth.uid() and assignment_id = 'e1111111-1111-4111-8111-111111111111' $$, 'the lab step needs a real visit; the reading counts');
update submissions set auto_score = 2, steps_done = '{"0":true}' where user_id = auth.uid() and assignment_id = 'e1111111-1111-4111-8111-111111111111';
select pg_temp.is_true($$ select auto_score = 1 and not (steps_done->>'0')::boolean from submissions where user_id = auth.uid() and assignment_id = 'e1111111-1111-4111-8111-111111111111' $$, 'a student cannot change the automatic mark');
reset role; insert into lab_progress (user_id, lab_id, subject_id) values ('44444444-4444-4444-8444-444444444444', 'ohms-law', 'physics') on conflict do nothing; set role authenticated;
select pg_temp.is_true($$ select (submit_activity('e1111111-1111-4111-8111-111111111111', 'Again', '{"1":[0,1]}')->'done'->>'0')::boolean $$, 'opening the lab completes its step');

-- the teacher confirms the mark; after that the student cannot hand in again
select pg_temp.login('22222222-2222-4222-8222-222222222222');
update submissions set grade = 10 where assignment_id = 'e1111111-1111-4111-8111-111111111111' and user_id = '44444444-4444-4444-8444-444444444444';
select pg_temp.login('44444444-4444-4444-8444-444444444444');
select pg_temp.refused($$ select submit_activity('e1111111-1111-4111-8111-111111111111', 'late', '{}') $$, 'handing in after marking');
reset role;
select 'Activity tests passed';
