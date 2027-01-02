-- =====================================================================
-- Security tests for Askolar Tutors. Runs after schools_test.sql (same database).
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

-- a tutor (Mekdes), a tutor not yet checked (Bereket), a parent (Almaz 2); abebe is a school 1 student
insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data) values
  ('d1111111-1111-4111-8111-111111111111', 'mekdes@test.local', '{"username":"mekdes","full_name":"Mekdes Alemu"}', '{"brana":true}'),
  ('d2222222-2222-4222-8222-222222222222', 'bereket@test.local', '{"username":"bereket","full_name":"Bereket Haile"}', '{"brana":true}'),
  ('d3333333-3333-4333-8333-333333333333', 'parentx@test.local', '{"username":"parentx","full_name":"Tsehay Worku"}', '{"brana":true}')
on conflict do nothing;
update profiles set role = 'tutor', independent = true where id in ('d1111111-1111-4111-8111-111111111111','d2222222-2222-4222-8222-222222222222');
update profiles set role = 'parent', independent = true where id = 'd3333333-3333-4333-8333-333333333333';

-- ---------- A tutor writes a profile; only the Askolar team lists it ----------
set role authenticated; select pg_temp.login('d1111111-1111-4111-8111-111111111111');
insert into tutor_profiles (user_id, headline, status, id_checked) values (auth.uid(), 'Maths and physics, grades 9 to 12', 'approved', true);
select pg_temp.is_true($$ select status = 'draft' and not id_checked from tutor_profiles where user_id = auth.uid() $$, 'a new profile starts as a draft, unchecked');
select pg_temp.refused($$ update tutor_profiles set status = 'approved' where user_id = auth.uid() $$, 'a tutor approves themself');
update tutor_profiles set id_checked = true, reference_checked = true where user_id = auth.uid();
select pg_temp.is_true($$ select not id_checked and not reference_checked from tutor_profiles where user_id = auth.uid() $$, 'a tutor marks their own checks');
select pg_temp.refused($$ select submit_tutor_profile() $$, 'sending before accepting the agreement');
select null from accept_tutor_agreement();
select pg_temp.refused($$ select submit_tutor_profile() $$, 'sending a profile that is not finished');
update tutor_profiles set subjects = array['math','physics'], grades = array['Grade 11','Grade 12'], online = true, in_person = true, areas = 'Bahir Dar',
  bio = 'I studied physics at Bahir Dar University and have tutored for five years.' where user_id = auth.uid();
select pg_temp.refused($$ select submit_tutor_profile() $$, 'sending before the subject check, sample and safety question');
-- set up with the same bypass the recruit_* functions use (backend/tests/sql/tutor_recruit_test.sql and tutor_recruit_review_test.sql test that path itself);
-- set_config(..., true) is transaction-local, and each psql statement here is its own transaction, so the update must be in the same statement
do $$ begin
  perform set_config('askolar.tutor_ok', '1', true);
  update tutor_profiles set subject_check = '{"passed":true}'::jsonb, sample_kind = 'none', safety_answer = 'I would tell a trusted adult and the Supademy team right away.' where user_id = auth.uid();
end $$;
select submit_tutor_profile();
select pg_temp.is_true($$ select status = 'submitted' from tutor_profiles where user_id = auth.uid() $$, 'the profile is sent for checking');
select pg_temp.login('d2222222-2222-4222-8222-222222222222');
insert into tutor_profiles (user_id, headline, subjects, bio, online) values (auth.uid(), 'Chemistry help', array['chemistry'], 'Chemistry teacher with ten years in class and many happy students.', true);
select pg_temp.count_is($$ select 1 from tutor_profiles $$, 1, 'a tutor sees only their own unlisted profile');
select pg_temp.refused($$ insert into tutor_profiles (user_id) values ('d1111111-1111-4111-8111-111111111111') $$, 'a tutor writes someone else''s profile');
select pg_temp.login('33333333-3333-4333-8333-333333333333');
select pg_temp.refused($$ insert into tutor_profiles (user_id) values (auth.uid()) $$, 'a student makes a tutor profile');
reset role; set role anon; select pg_temp.login(null);
select pg_temp.is_true($$ select jsonb_array_length(tutor_directory()) = 0 $$, 'nobody sees a tutor before checking');

-- ---------- The Askolar team checks the ID and a reference, then lists the tutor ----------
reset role;
select pg_temp.count_is($$ select 1 from notifications where kind = 'tutor.submitted' $$, 1, 'the Askolar team is told a profile is waiting');
set role authenticated; select pg_temp.login('11111111-1111-4111-8111-111111111111');
select pg_temp.refused($$ update tutor_profiles set status = 'approved' where user_id = 'd1111111-1111-4111-8111-111111111111' $$, 'approving before the ID and reference checks');
update tutor_profiles set id_checked = true, reference_checked = true, status = 'approved', review_note = 'Welcome!' where user_id = 'd1111111-1111-4111-8111-111111111111';
reset role;
select pg_temp.count_is($$ select 1 from notifications where user_id = 'd1111111-1111-4111-8111-111111111111' and kind = 'tutor.approved' $$, 1, 'the tutor is told');
set role anon; select pg_temp.login(null);
select pg_temp.is_true($$ select jsonb_array_length(tutor_directory()) = 1 $$, 'visitors see the listed tutor');
select pg_temp.is_true($$ select (tutor_page('mekdes')->>'full_name') = 'Mekdes Alemu' and (tutor_page('mekdes')->>'verified')::boolean $$, 'a tutor''s page shows their name and that they are checked');
select pg_temp.is_true($$ select not (tutor_page('mekdes') ? 'id_checked') and not (tutor_page('mekdes') ? 'review_note') $$, 'but not the team''s private notes');
select pg_temp.is_true($$ select tutor_page('bereket') is null $$, 'an unchecked tutor has no public page');
select pg_temp.refused($$ select request_tutor('d1111111-1111-4111-8111-111111111111', 'Maths', 'online', '', '', '', '', '', true) $$, 'a visitor asks for a session');

-- ---------- Students ask for online sessions; parents may ask for in-person ----------
reset role; set role authenticated; select pg_temp.login('33333333-3333-4333-8333-333333333333');
select pg_temp.refused($$ select request_tutor('d1111111-1111-4111-8111-111111111111', 'Maths', 'in_person', 'Piassa', '', '', '', '', true) $$, 'a student asks for an in-person session');
select pg_temp.refused($$ select request_tutor('d1111111-1111-4111-8111-111111111111', 'Maths', 'online', '', '', '', '', '', false) $$, 'asking without accepting the safety rules');
select pg_temp.refused($$ select request_tutor('d2222222-2222-4222-8222-222222222222', 'Chemistry', 'online', '', '', '', '', '', true) $$, 'asking an unchecked tutor');
select pg_temp.refused($$ insert into tutor_requests (tutor_id, requester_id, subject, mode, agreed_at) values ('d1111111-1111-4111-8111-111111111111', auth.uid(), 'Maths', 'online', now()) $$, 'writing a request directly');
select request_tutor('d1111111-1111-4111-8111-111111111111', 'Maths', 'online', 'my home address', 'Saturday mornings', 'Help with calculus', 'Abebe', 'Grade 11', true) as req1 \gset
select pg_temp.is_true(format($$ select area = '' from tutor_requests where id = %L $$, :'req1'), 'an online request keeps no place at all');
-- abebe is a child, so this waits for a parent (the whole rule is checked in tutor_parent_ok_test.sql)
select pg_temp.is_true(format($$ select status = 'waiting_parent' from tutor_requests where id = %L $$, :'req1'), 'a child''s request waits for a parent');
select pg_temp.refused($$ select request_tutor('d1111111-1111-4111-8111-111111111111', 'Physics', 'online', '', '', '', '', '', true) $$, 'a second open request to the same tutor');
select pg_temp.login('d3333333-3333-4333-8333-333333333333');
select request_tutor('d1111111-1111-4111-8111-111111111111', 'Physics', 'in_person', 'Bahir Dar, Kebele 4', 'Weekday evenings', '', 'Lidya', 'Grade 9', true) as req2 \gset
select pg_temp.count_is($$ select 1 from tutor_requests $$, 1, 'a parent sees only their own requests');
select pg_temp.login('d2222222-2222-4222-8222-222222222222');
select pg_temp.count_is($$ select 1 from tutor_requests $$, 0, 'another tutor sees none of them');
select pg_temp.login('d1111111-1111-4111-8111-111111111111');
select pg_temp.count_is($$ select 1 from tutor_requests $$, 1, 'the tutor does not see a child''s request before a parent says yes');
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data) values
  ('d4444444-4444-4444-8444-444444444444', 'abebesmum@test.local', '{"username":"abebesmum","full_name":"Almaz Kebede"}', '{"brana":true}')
on conflict do nothing;
update profiles set role = 'parent', independent = true where id = 'd4444444-4444-4444-8444-444444444444';
insert into guardianships (guardian_id, student_id, relation, status) values ('d4444444-4444-4444-8444-444444444444', '33333333-3333-4333-8333-333333333333', 'parent', 'active') on conflict do nothing;
set role authenticated; select pg_temp.login('d4444444-4444-4444-8444-444444444444');
select answer_child_tutor_request(:'req1', true);
select pg_temp.login('d1111111-1111-4111-8111-111111111111');
select pg_temp.count_is($$ select 1 from tutor_requests $$, 2, 'the tutor sees requests made to them');
select pg_temp.is_true($$ select (select name from tutor_request_people(array['33333333-3333-4333-8333-333333333333'::uuid])) = 'Abebe K.' $$, 'the tutor sees a child''s name shortened');
select pg_temp.count_is($$ select 1 from tutor_request_people(array['22222222-2222-4222-8222-222222222222'::uuid]) $$, 0, 'and nobody outside their requests');

-- ---------- Messages only after the tutor accepts, and only between the two ----------
select pg_temp.refused(format($$ insert into tutor_messages (request_id, body) values (%L, 'Hello') $$, :'req1'), 'writing before the tutor accepts');
select set_tutor_request(:'req1', 'accepted', 'See you online on Saturday.');
select pg_temp.login('33333333-3333-4333-8333-333333333333');
select pg_temp.refused(format($$ select set_tutor_request(%L, 'completed') $$, :'req1'), 'the student marks the sessions finished');
insert into tutor_messages (request_id, body) values (:'req1', 'Thank you! Which video app?');
select pg_temp.login('d2222222-2222-4222-8222-222222222222');
select pg_temp.count_is($$ select 1 from tutor_messages $$, 0, 'another tutor reads the messages');
select pg_temp.refused(format($$ insert into tutor_messages (request_id, body) values (%L, 'Hi') $$, :'req1'), 'another tutor writes into the conversation');
select pg_temp.login('d1111111-1111-4111-8111-111111111111');
select pg_temp.count_is($$ select 1 from tutor_messages $$, 1, 'the tutor reads the message');
select set_tutor_request(:'req2', 'declined', 'Sorry, my evenings are full.');
select set_tutor_request(:'req1', 'completed');

-- ---------- Reviews after finished sessions ----------
select pg_temp.login('d3333333-3333-4333-8333-333333333333');
select pg_temp.refused(format($$ insert into tutor_reviews (request_id, tutor_id, stars) values (%L, 'd1111111-1111-4111-8111-111111111111', 1) $$, :'req2'), 'reviewing a declined request');
select pg_temp.refused(format($$ insert into tutor_reviews (request_id, tutor_id, stars) values (%L, 'd1111111-1111-4111-8111-111111111111', 1) $$, :'req1'), 'reviewing someone else''s sessions');
select pg_temp.login('33333333-3333-4333-8333-333333333333');
insert into tutor_reviews (request_id, tutor_id, stars, comment) values (:'req1', 'd1111111-1111-4111-8111-111111111111', 5, 'Very clear and patient.');
reset role; set role anon; select pg_temp.login(null);
select pg_temp.is_true($$ select (tutor_page('mekdes')->'review_list'->0->>'author') = 'Abebe K.' and (tutor_page('mekdes')->>'stars')::numeric = 5 $$, 'reviews show with a child''s name shortened');

-- ---------- The tutor can hide their profile; the team can read conversations ----------
reset role; set role authenticated; select pg_temp.login('d1111111-1111-4111-8111-111111111111');
update tutor_profiles set listed = false where user_id = auth.uid();
reset role; set role anon; select pg_temp.login(null);
select pg_temp.is_true($$ select jsonb_array_length(tutor_directory()) = 0 $$, 'a hidden profile leaves the list');
reset role; set role authenticated; select pg_temp.login('11111111-1111-4111-8111-111111111111');
select pg_temp.count_is($$ select 1 from tutor_messages $$, 1, 'the Askolar team can read conversations for safety');

-- clean up
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
delete from auth.users where id in ('d1111111-1111-4111-8111-111111111111','d2222222-2222-4222-8222-222222222222','d3333333-3333-4333-8333-333333333333','d4444444-4444-4444-8444-444444444444');
delete from notifications where kind like 'tutor.%';
select 'Tutors tests passed';
