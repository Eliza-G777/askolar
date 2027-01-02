-- =====================================================================
-- Supademy 1.1, data challenges: data and questions, the open half scored at once, the hidden half deciding, five tries a day, answers that nobody reads.
-- It makes its own people and takes everything out again.
-- =====================================================================
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false) $$;
create or replace function pg_temp.no(q text, fragment text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then
    if position(lower(fragment) in lower(sqlerrm)) = 0 then raise exception 'TEST FAILED: % (refused, but with "%")', label, sqlerrm; end if; return; end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
create or replace function pg_temp.hidden(q text, label text) returns void language plpgsql as $$
declare n int;
begin begin execute 'select count(*) from (' || q || ') x' into n; exception when insufficient_privilege then return; end;
  if n > 0 then raise exception 'SECURITY TEST FAILED: %', label; end if; end $$;
create or replace function pg_temp.ok(q text, label text) returns void language plpgsql as $$
declare v boolean; begin execute q into v; if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;
create or replace function pg_temp.past(c uuid, back interval) returns void language sql security definer as $$
  select set_config('askolar.compete', '1', true); update public.competitions set starts_at = now() - back - interval '1 hour', ends_at = now() - back where id = c; select set_config('askolar.compete', '', true); $$;

insert into auth.users (email, raw_user_meta_data, raw_app_meta_data) select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'dc_', '')) || ' Surname'), '{"brana":true}'
  from unnest(array['dc_admin', 'dc_one', 'dc_two', 'dc_out']) n;
update profiles set role = 'admin', independent = true where username = 'dc_admin';
update profiles set role = 'student', independent = true, age_band = 'adult' where username in ('dc_one', 'dc_two', 'dc_out');
select sync_role_memberships(id) from profiles where username like 'dc\_%';

set role authenticated; select pg_temp.login('dc_admin');
insert into competitions (id, title, kind, starts_at, ends_at, status, visibility) values ('1e000000-0000-4000-8000-000000000001', 'Rain data', 'data', now() - interval '1 hour', now() + interval '1 day', 'draft', 'public');
select pg_temp.no($$ update competitions set status = 'published' where id = '1e000000-0000-4000-8000-000000000001' $$, 'at least two questions', 'opening without data and questions');
select pg_temp.no($$ select save_data_challenge('1e000000-0000-4000-8000-000000000001', '[{"name": "a.csv", "content": "x", "license": "CC0", "no_people": false}]', '[{"id":"q1","prompt":"Total rain on the three days?","kind":"number","half":"open","answer":"15","tolerance":0.5,"points":10},
 {"id":"q2","prompt":"Which day had the most rain?","kind":"number","half":"open","answer":"3","points":10},
 {"id":"q3","prompt":"How many dry days?","kind":"number","half":"hidden","answer":"1","points":10},
 {"id":"q4","prompt":"Name of the wettest day as a word?","kind":"text","half":"hidden","answer":"Day three","points":10}]') $$, 'real people', 'data that may hold real people');
select pg_temp.no($$ select save_data_challenge('1e000000-0000-4000-8000-000000000001', '[{"name": "a.csv", "content": "x", "license": "", "no_people": true}]', '[{"id":"q1","prompt":"Total rain on the three days?","kind":"number","half":"open","answer":"15","tolerance":0.5,"points":10},
 {"id":"q2","prompt":"Which day had the most rain?","kind":"number","half":"open","answer":"3","points":10},
 {"id":"q3","prompt":"How many dry days?","kind":"number","half":"hidden","answer":"1","points":10},
 {"id":"q4","prompt":"Name of the wettest day as a word?","kind":"text","half":"hidden","answer":"Day three","points":10}]') $$, 'licence', 'data without a licence');
select pg_temp.no($$ select save_data_challenge('1e000000-0000-4000-8000-000000000001', '[{"name": "rain.csv", "content": "day,mm\n1,3\n2,0\n3,12\n", "license": "CC BY 4.0, made by us", "source": "", "no_people": true}]', '[]') $$, 'four to forty', 'too few questions');
select save_data_challenge('1e000000-0000-4000-8000-000000000001', '[{"name": "rain.csv", "content": "day,mm\n1,3\n2,0\n3,12\n", "license": "CC BY 4.0, made by us", "source": "", "no_people": true}]', '[{"id":"q1","prompt":"Total rain on the three days?","kind":"number","half":"open","answer":"15","tolerance":0.5,"points":10},
 {"id":"q2","prompt":"Which day had the most rain?","kind":"number","half":"open","answer":"3","points":10},
 {"id":"q3","prompt":"How many dry days?","kind":"number","half":"hidden","answer":"1","points":10},
 {"id":"q4","prompt":"Name of the wettest day as a word?","kind":"text","half":"hidden","answer":"Day three","points":10}]', 'We summed the column and counted the zeros.');
update competitions set status = 'published' where id = '1e000000-0000-4000-8000-000000000001';
select pg_temp.ok($$ select jsonb_array_length(data_challenge_setup('1e000000-0000-4000-8000-000000000001')->'questions') = 4 and data_challenge_setup('1e000000-0000-4000-8000-000000000001')->>'method' like 'We summed%' $$, 'the organizer reads it all back');

-- a visitor and a stranger
set role anon; select pg_temp.login(null);
select pg_temp.hidden($$ select * from data_questions $$, 'a visitor reads the answers');
select pg_temp.no($$ select my_data('1e000000-0000-4000-8000-000000000001') $$, 'permission', 'a visitor asks for the data');
select pg_temp.ok($$ select data_method_of('1e000000-0000-4000-8000-000000000001') is null $$, 'a visitor does not read the method before the results');
set role authenticated; select pg_temp.login('dc_out');
select pg_temp.hidden($$ select * from data_questions $$, 'a stranger reads the answers');
select pg_temp.hidden($$ select * from data_files $$, 'a stranger reads the data without entering');
select pg_temp.no($$ select my_data('1e000000-0000-4000-8000-000000000001') $$, 'Join the competition', 'data without entering');
select pg_temp.no($$ select save_data_challenge('1e000000-0000-4000-8000-000000000001', '[{"name": "rain.csv", "content": "day,mm\n1,3\n2,0\n3,12\n", "license": "CC BY 4.0, made by us", "source": "", "no_people": true}]', '[{"id":"q1","prompt":"Total rain on the three days?","kind":"number","half":"open","answer":"15","tolerance":0.5,"points":10},
 {"id":"q2","prompt":"Which day had the most rain?","kind":"number","half":"open","answer":"3","points":10},
 {"id":"q3","prompt":"How many dry days?","kind":"number","half":"hidden","answer":"1","points":10},
 {"id":"q4","prompt":"Name of the wettest day as a word?","kind":"text","half":"hidden","answer":"Day three","points":10}]') $$, 'organizers', 'a stranger changes the challenge');
select pg_temp.ok($$ select data_challenge_setup('1e000000-0000-4000-8000-000000000001') is null $$, 'a stranger reads no setup');

-- two people
select pg_temp.login('dc_one'); select enter_competition('1e000000-0000-4000-8000-000000000001') is not null;
select pg_temp.no($$ select my_data('1e000000-0000-4000-8000-000000000001') $$, 'Open the challenge', 'data before the challenge is opened');
select start_competition('1e000000-0000-4000-8000-000000000001') is not null;
select pg_temp.ok($$ select jsonb_array_length(my_data('1e000000-0000-4000-8000-000000000001')->'files') = 1 and jsonb_array_length(my_data('1e000000-0000-4000-8000-000000000001')->'questions') = 4 and my_data('1e000000-0000-4000-8000-000000000001')::text not like '%answer%' and my_data('1e000000-0000-4000-8000-000000000001')::text not like '%hidden%' $$, 'a person reads the data and the questions, not the answers or the halves');
select pg_temp.hidden($$ select * from data_questions $$, 'somebody who takes part reads the answers');
select pg_temp.no($$ select send_data('1e000000-0000-4000-8000-000000000001', '[1, 2]') $$, 'list of question', 'answers that are no list');
select pg_temp.ok($$ select (r->>'open_score')::numeric = 100 and (r->>'open_right')::int = 2 and (r->>'tries_left')::int = 4 and r::text not like '%hidden%' from send_data('1e000000-0000-4000-8000-000000000001', '{"q1": "15.2", "q2": 3, "q3": 9, "q4": "nope"}') r $$, 'the open half is scored at once, the hidden half is not shown');
select pg_temp.ok($$ select score = 0 and max_score = 100 from competition_entries where user_id = auth.uid() and competition_id = '1e000000-0000-4000-8000-000000000001' $$, 'but the hidden half decides: a wrong hidden half gives zero');
select pg_temp.no($$ select send_data('1e000000-0000-4000-8000-000000000001', '{"q1": 1}') $$, 'Wait a few seconds', 'sending at once');
reset role; update data_tries set at = at - interval '1 minute'; set role authenticated; select pg_temp.login('dc_one');
select pg_temp.ok($$ select (r->>'open_score')::numeric = 50 from send_data('1e000000-0000-4000-8000-000000000001', '{"q1": 15, "q2": 1, "q3": 1, "q4": " DAY   three "}') r $$, 'a worse open score');
select pg_temp.ok($$ select score = 0 from competition_entries where user_id = auth.uid() and competition_id = '1e000000-0000-4000-8000-000000000001' $$, 'the result is the hidden half of the try that did best on the open half');
reset role; update data_tries set at = at - interval '1 minute'; set role authenticated; select pg_temp.login('dc_one');
select pg_temp.ok($$ select (r->>'open_score')::numeric = 100 from send_data('1e000000-0000-4000-8000-000000000001', '{"q1": 14.6, "q2": 3, "q3": 1, "q4": "day three"}') r $$, 'a better try');
select pg_temp.ok($$ select score = 100 from competition_entries where user_id = auth.uid() and competition_id = '1e000000-0000-4000-8000-000000000001' $$, 'now the hidden half counts in full');
reset role; update data_tries set at = at - interval '1 minute'; set role authenticated; select pg_temp.login('dc_one');
select send_data('1e000000-0000-4000-8000-000000000001', '{"q1": 1}') is not null;
reset role; update data_tries set at = at - interval '1 minute'; set role authenticated; select pg_temp.login('dc_one');
select send_data('1e000000-0000-4000-8000-000000000001', '{"q1": 2}') is not null;
reset role; update data_tries set at = at - interval '1 minute'; set role authenticated; select pg_temp.login('dc_one');
select pg_temp.no($$ select send_data('1e000000-0000-4000-8000-000000000001', '{"q1": 3}') $$, 'five tries', 'a sixth try in a day');
select pg_temp.ok($$ select (my_data('1e000000-0000-4000-8000-000000000001')->>'tries_left')::int = 0 $$, 'no tries are left');
select pg_temp.no($$ insert into data_tries (competition_id, unit, user_id, answers, open_score, hidden_score) select '1e000000-0000-4000-8000-000000000001', gen_random_uuid(), auth.uid(), '{}', 100, 100 $$, 'permission', 'writing a score without the function');
select pg_temp.login('dc_two'); select pg_temp.hidden($$ select * from data_tries $$, 'somebody else''s tries');
select pg_temp.login('dc_admin'); select pg_temp.ok($$ select count(*) = 5 from data_tries $$, 'the organizer reads all tries');
select pg_temp.no($$ update data_questions set answer = '16' where id = 'q1' $$, 'no longer change', 'changing the answers after someone has started');

-- after the results
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
select set_config('askolar.compete', '1', false); update competitions set results_at = now() where id = '1e000000-0000-4000-8000-000000000001'; select set_config('askolar.compete', '', false);
set role authenticated; select pg_temp.login('dc_out');
select pg_temp.ok($$ select data_method_of('1e000000-0000-4000-8000-000000000001') like 'We summed%' $$, 'everybody reads the method after the results');
select pg_temp.no($$ select send_data('1e000000-0000-4000-8000-000000000001', '{}') $$, 'Join the competition', 'a stranger sends after the results');

-- ---------- clean up ----------
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
delete from competitions where id = '1e000000-0000-4000-8000-000000000001';
do $$ begin if exists (select 1 from data_tries) or exists (select 1 from data_files) or exists (select 1 from data_questions) or exists (select 1 from data_methods) then raise exception 'TEST FAILED: what belongs to a round goes with it'; end if; end $$;
delete from profiles where username like 'dc\_%'; delete from auth.users where email like 'dc\_%';
select 'DATA CHALLENGE TESTS PASSED';
