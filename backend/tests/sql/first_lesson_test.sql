-- Supademy: first lesson. A tutor's trial offer shows on their card; the very first request between a family
-- and a tutor is marked first_lesson; once it is finished, the family is asked once "Go on with this tutor?".
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '{"role":"anon"}' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.yes(v boolean, label text) returns void language plpgsql as $$
begin if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;
create or replace function pg_temp.refused(q text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then return; end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
create or replace function pg_temp.uid(u text) returns uuid language sql security definer as $$ select id from public.profiles where username = u $$;
-- everything in this test happens inside one transaction, so now() is the same for every row; break the tie
-- with ctid (physical insertion order), since the newest row of a pair is always the one still waiting for
-- an answer, or the most recently written one
create or replace function pg_temp.req(child text, tutor text) returns uuid language sql security definer as $$
  select r.id from public.tutor_requests r join public.profiles p on p.id = r.requester_id join public.profiles t on t.id = r.tutor_id
   where p.username = child and t.username = tutor order by r.created_at desc, r.ctid desc limit 1
$$;

begin;
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'fl_', ''))), '{"brana":true}'
from unnest(array['fl_tutor', 'fl_child', 'fl_parent', 'fl_other']) n;
set session_replication_role = replica;
update profiles set role = 'tutor' where username = 'fl_tutor';
update profiles set role = 'student', age_band = null where username = 'fl_child';
update profiles set role = 'parent' where username in ('fl_parent', 'fl_other');
insert into tutor_profiles (user_id, headline, bio, subjects, grades, online, in_person, status, listed, id_checked, reference_checked, trial_offer)
  values (pg_temp.uid('fl_tutor'), 'Maths', 'A test tutor who teaches maths to grades 9 to 12 every week.', array['math'], array['9'], true, true, 'approved', true, true, true, 'First 20 minutes free');
insert into guardianships (guardian_id, student_id, relation, status) values (pg_temp.uid('fl_parent'), pg_temp.uid('fl_child'), 'parent', 'active');
set session_replication_role = origin;

-- ---------- the trial offer shows on the card ----------
select pg_temp.yes((select (tutor_card(t))->>'trial_offer' = 'First 20 minutes free' from tutor_profiles t where t.user_id = pg_temp.uid('fl_tutor')), 'the trial offer is on the tutor''s card');

-- ---------- the first request between this family and tutor is marked so ----------
select pg_temp.login('fl_child'); set role authenticated;
select request_tutor(pg_temp.uid('fl_tutor'), 'Maths', 'online', '', '', '', 'Child', '9', true);
reset role;
select pg_temp.login('fl_parent'); set role authenticated;
select answer_child_tutor_request(pg_temp.req('fl_child', 'fl_tutor'), true);
reset role;
select pg_temp.yes((select first_lesson from tutor_requests where id = pg_temp.req('fl_child', 'fl_tutor')), 'the first request between them is marked first_lesson');

-- ---------- nobody can answer before it is finished ----------
select pg_temp.login('fl_tutor'); set role authenticated;
select set_tutor_request(pg_temp.req('fl_child', 'fl_tutor'), 'accepted');
reset role;
select pg_temp.login('fl_child'); set role authenticated;
select pg_temp.refused($$ select set_continue_choice(pg_temp.req('fl_child', 'fl_tutor'), 'yes') $$, 'the question cannot be answered before the lesson is finished');
reset role;

-- ---------- once finished, the family can answer, once ----------
select pg_temp.login('fl_tutor'); set role authenticated;
select set_tutor_request(pg_temp.req('fl_child', 'fl_tutor'), 'completed');
reset role;
select pg_temp.login('fl_other'); set role authenticated;
select pg_temp.refused($$ select set_continue_choice(pg_temp.req('fl_child', 'fl_tutor'), 'yes') $$, 'a stranger cannot answer for this family');
reset role;
select pg_temp.login('fl_parent'); set role authenticated;
select set_continue_choice(pg_temp.req('fl_child', 'fl_tutor'), 'yes');
select pg_temp.yes((select continue_choice = 'yes' from tutor_requests where id = pg_temp.req('fl_child', 'fl_tutor')), 'the parent''s yes is saved');
select pg_temp.refused($$ select set_continue_choice(pg_temp.req('fl_child', 'fl_tutor'), 'no') $$, 'it cannot be answered a second time');
reset role;

-- ---------- a second request between the same two is not a first lesson ----------
select pg_temp.login('fl_child'); set role authenticated;
select request_tutor(pg_temp.uid('fl_tutor'), 'Maths', 'online', '', '', '', 'Child', '9', true);
reset role;
select pg_temp.login('fl_parent'); set role authenticated;
select answer_child_tutor_request(pg_temp.req('fl_child', 'fl_tutor'), true);
reset role;
select pg_temp.yes((select not first_lesson from tutor_requests where id = pg_temp.req('fl_child', 'fl_tutor')), 'a second request between the same two is not a first lesson');

rollback;
select 'first lesson: ok';
