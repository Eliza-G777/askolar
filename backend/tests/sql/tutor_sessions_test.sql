-- Askolar, decision D7: a tutor's sessions. Only on an accepted request; seen and changed only by the people of it.
-- Everything is inside a transaction that is rolled back.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '{"role":"anon"}' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.yes(v boolean, label text) returns void language plpgsql as $$
begin if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;
create or replace function pg_temp.refused(q text, fragment text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then
    if fragment <> '' and position(lower(fragment) in lower(sqlerrm)) = 0 then raise exception 'TEST FAILED: % (refused, but with "%")', label, sqlerrm; end if;
    return;
  end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
create or replace function pg_temp.uid(u text) returns uuid language sql security definer as $$ select id from public.profiles where username = u $$;
-- (named by tutor: everything here happens in one transaction, so the request times are all the same)
create or replace function pg_temp.req(child text, tutor text default 'tp_tutor') returns uuid language sql security definer as $$
  select r.id from public.tutor_requests r join public.profiles p on p.id = r.requester_id join public.profiles t on t.id = r.tutor_id
   where p.username = child and t.username = tutor
$$;
create or replace function pg_temp.seen(child text) returns bigint language sql as $$
  select count(*) from public.tutor_requests where requester_id = pg_temp.uid(child)
$$;

begin;
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'tp_', '')) || ' Bekele'), '{"brana":true}'
from unnest(array['tp_tutor', 'tp_tutor2', 'tp_child', 'tp_lonely', 'tp_grown', 'tp_parent', 'tp_other']) n;
set session_replication_role = replica;
update profiles set role = 'tutor' where username in ('tp_tutor', 'tp_tutor2');
update profiles set role = 'student', age_band = null where username in ('tp_child', 'tp_lonely');
update profiles set role = 'student', age_band = 'adult' where username = 'tp_grown';
update profiles set role = 'parent' where username in ('tp_parent', 'tp_other');
insert into tutor_profiles (user_id, headline, bio, subjects, grades, online, in_person, status, listed, id_checked, reference_checked)
select id, 'Maths', 'A test tutor who teaches maths to grades 9 to 12 every week.', array['math'], array['9'], true, true, 'approved', true, true, true
  from profiles where username in ('tp_tutor', 'tp_tutor2');
insert into guardianships (guardian_id, student_id, relation, status) values (pg_temp.uid('tp_parent'), pg_temp.uid('tp_child'), 'parent', 'active');
set session_replication_role = origin;

-- ---------- only on an accepted request ----------
select pg_temp.login('tp_child'); set role authenticated;
select request_tutor(pg_temp.uid('tp_tutor'), 'Maths', 'online', '', '', 'Private words', 'Child', '9', true);
reset role;
select pg_temp.login('tp_tutor'); set role authenticated;
select pg_temp.refused('select schedule_session(pg_temp.req(''tp_child''), now() + interval ''1 day'', 60, 20000)', 'not found', 'no session while the parent has not said yes');
reset role;
select pg_temp.login('tp_parent'); set role authenticated;
select answer_child_tutor_request(pg_temp.req('tp_child'), true);
reset role;
select pg_temp.login('tp_tutor'); set role authenticated;
select pg_temp.refused('select schedule_session(pg_temp.req(''tp_child''), now() + interval ''1 day'', 60, 20000)', 'accept', 'no session before the tutor accepts');
select set_tutor_request(pg_temp.req('tp_child'), 'accepted');
select pg_temp.refused('select schedule_session(pg_temp.req(''tp_child''), now() - interval ''1 hour'', 60, 0)', 'time', 'not in the past');
select pg_temp.refused('select schedule_session(pg_temp.req(''tp_child''), now() + interval ''1 day'', 5, 0)', '15 minutes', 'not five minutes');
select pg_temp.refused('select schedule_session(pg_temp.req(''tp_child''), now() + interval ''1 day'', 60, -1)', 'fee', 'no negative fee');
select schedule_session(pg_temp.req('tp_child'), now() + interval '1 day', 60, 20000, 'Fractions');
select pg_temp.refused('select schedule_session(pg_temp.req(''tp_child''), now() + interval ''1 day 30 minutes'', 60, 0)', 'already', 'two sessions at once');
select schedule_session(pg_temp.req('tp_child'), now() + interval '2 days', 45, 15000);
select pg_temp.refused('insert into tutor_sessions (request_id, starts_at, minutes) values (pg_temp.req(''tp_child''), now(), 60)', '', 'no direct writes');
select pg_temp.refused('update tutor_sessions set fee_minor = 1', '', 'the fee cannot be edited');
select pg_temp.yes(jsonb_array_length(my_sessions()) = 2 and (my_sessions()->0->>'as_tutor')::boolean, 'the tutor sees their timetable');
select pg_temp.yes(my_sessions()->0->>'with' = 'Child B.', 'a child is shown to the tutor by a short name');
reset role;

-- ---------- the family ----------
select pg_temp.login('tp_child'); set role authenticated;
select pg_temp.yes(jsonb_array_length(my_sessions()) = 2 and my_sessions()->0->>'fee_minor' = '20000', 'the learner sees them with the fee');
select pg_temp.yes((select count(*) = 2 from notifications where kind = 'session.scheduled'), 'and is told of each');
select pg_temp.refused('select schedule_session(pg_temp.req(''tp_child''), now() + interval ''3 days'', 60, 0)', 'not found', 'only the tutor sets sessions');
reset role;
select pg_temp.login('tp_parent'); set role authenticated;
select pg_temp.yes(jsonb_array_length(my_sessions()) = 2 and my_sessions()->0->>'child' like 'Child%', 'the parent sees their child''s sessions');
select pg_temp.yes((select count(*) = 2 from notifications where kind = 'session.scheduled'), 'and is told too');
reset role;
select pg_temp.login('tp_other'); set role authenticated;
select pg_temp.yes(my_sessions() = '[]'::jsonb and (select count(*) from tutor_sessions) = 0, 'another family sees nothing');
reset role;
select pg_temp.login('tp_tutor2'); set role authenticated;
select pg_temp.yes(my_sessions() = '[]'::jsonb and (select count(*) from tutor_sessions) = 0, 'nor does another tutor');
reset role;

-- ids for people who cannot read the rows
create temp table ts as select id, minutes from tutor_sessions;
grant select on ts to authenticated, anon;
select pg_temp.login('tp_other'); set role authenticated;
select pg_temp.refused('select set_session((select id from ts where minutes = 60), ''cancelled'')', 'not found', 'a stranger cannot cancel');
reset role;
select pg_temp.login(null); set role anon;
select pg_temp.refused('select my_sessions()', '', 'signed out: nothing');
reset role;

select pg_temp.login('tp_parent'); set role authenticated;
select pg_temp.refused('select set_session((select id from ts where minutes = 45), ''done'')', 'not possible', 'a parent does not mark it done');
select set_session((select id from ts where minutes = 45), 'cancelled');
reset role;
select pg_temp.login('tp_tutor'); set role authenticated;
select pg_temp.yes((select count(*) = 1 from notifications where kind = 'session.cancelled'), 'the tutor is told of the cancellation');
select pg_temp.refused('select set_session((select id from ts where minutes = 45), ''done'')', 'not possible', 'a cancelled session stays cancelled');
select pg_temp.refused('select set_session((select id from ts where minutes = 60), ''done'')', 'not started', 'not done before it starts');
reset role;
update tutor_sessions set starts_at = now() - interval '2 hours' where minutes = 60;
select pg_temp.login('tp_tutor'); set role authenticated;
select set_session((select id from ts where minutes = 60), 'done');
select pg_temp.yes((select status = 'done' from tutor_sessions where minutes = 60), 'the tutor marks it done');
-- a request that ends cancels what is still to come
select schedule_session(pg_temp.req('tp_child'), now() + interval '5 days', 90, 0);
select set_tutor_request(pg_temp.req('tp_child'), 'completed');
select pg_temp.yes((select status = 'cancelled' from tutor_sessions where minutes = 90) and (select status = 'done' from tutor_sessions where minutes = 60), 'ending the request cancels coming sessions only');
reset role;
rollback;
select 'tutor session tests passed';
