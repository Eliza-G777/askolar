-- =====================================================================
-- Security tests for Askolar accounts: independent teachers, independent students, school requests.
-- Runs after foundation_test.sql (same database). Each refused check must stay refused.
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
create or replace function pg_temp.changes(q text, n int, label text) returns void language plpgsql as $$
declare got int;
begin
  execute 'with u as (' || q || ' returning 1) select count(*) from u' into got;
  if got <> n then raise exception 'SECURITY TEST FAILED: % (expected % rows changed, got %)', label, n, got; end if;
end $$;
create or replace function pg_temp.is_true(q text, label text) returns void language plpgsql as $$
declare v boolean;
begin
  execute q into v;
  if v is not true then raise exception 'TEST FAILED: %', label; end if;
end $$;

-- people: an independent teacher (Meron), an independent student (Kidus), and a second independent teacher (Yonas)
insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data) values
  ('a1111111-1111-4111-8111-111111111111', 'meron@test.local', '{"username":"meron","full_name":"Meron Tesfaye"}', '{"brana":true}'),
  ('a2222222-2222-4222-8222-222222222222', 'kidus@test.local', '{"username":"kidus","full_name":"Kidus Alemayehu"}', '{"brana":true}'),
  ('a3333333-3333-4333-8333-333333333333', 'yonas@test.local', '{"username":"yonas","full_name":"Yonas Girma"}', '{"brana":true}')
on conflict do nothing;
update public.profiles set role = 'educator', independent = true where id in ('a1111111-1111-4111-8111-111111111111', 'a3333333-3333-4333-8333-333333333333');
update public.profiles set role = 'student', independent = true where id = 'a2222222-2222-4222-8222-222222222222';
-- a school teacher's published exam, for the checks below
insert into exams (id, title, created_by, published) values ('e9999999-1111-4111-8111-111111111111', 'School exam', '22222222-2222-4222-8222-222222222222', true) on conflict do nothing;

select pg_temp.count_is($$ select 1 from memberships where user_id in ('a1111111-1111-4111-8111-111111111111','a2222222-2222-4222-8222-222222222222') $$, 0, 'independent people belong to no school');
select pg_temp.is_true($$ select exists (select 1 from memberships m join profiles p on p.id = m.user_id where p.username = 'abebe' and m.school_id = default_school()) $$, 'school students keep their school');

-- ---------- The independent teacher makes a class; it belongs to no school ----------
set role authenticated; select pg_temp.login('a1111111-1111-4111-8111-111111111111');
insert into classes (id, name) values ('c9999999-1111-4111-8111-111111111111', 'Physics with Meron');
select pg_temp.is_true($$ select school_id is null and owner_id = auth.uid() from classes where id = 'c9999999-1111-4111-8111-111111111111' $$, 'an independent teacher''s class is in no school');
select pg_temp.count_is($$ select 1 from class_members where class_id = 'c9999999-1111-4111-8111-111111111111' and role = 'teacher' $$, 1, 'the teacher is in their own class');
select pg_temp.count_is($$ select 1 from classes $$, 1, 'an independent teacher sees only their own class');
select pg_temp.count_is($$ select 1 from profiles where id <> auth.uid() $$, 0, 'an independent teacher sees nobody before students join');
select pg_temp.count_is($$ select 1 from lab_progress $$, 0, 'and no one''s lab progress');
select pg_temp.count_is($$ select 1 from attempts $$, 0, 'and no one''s exam attempts');
select pg_temp.is_true($$ select not is_staff() $$, 'an independent teacher is not school staff');
select pg_temp.changes($$ update profiles set role = 'admin' where id = auth.uid() $$, 0, 'an independent teacher makes themself admin');
select pg_temp.changes($$ update profiles set independent = false where id = auth.uid() $$, 0, 'an independent teacher joins a school by themself');
select pg_temp.is_true($$ select role = 'educator' and independent from profiles where id = auth.uid() $$, 'their account is unchanged');
select pg_temp.changes($$ update classes set name = 'x' where owner_id <> auth.uid() $$, 0, 'an independent teacher cannot rename school classes');
select pg_temp.refused($$ insert into class_members (class_id, user_id, role) values ('c1111111-1111-4111-8111-111111111111', '33333333-3333-4333-8333-333333333333', 'student') $$, 'an independent teacher adds a student to a school class');
select pg_temp.refused($$ insert into news (title) values ('Hello school') $$, 'an independent teacher posts a school notice');

-- builds an exam and a course of their own
select null from save_exam('{"title":"Forces quiz","published":true}', '[{"question":"F = ?","options":["ma","mv"],"answer":0,"points":2}]');
select pg_temp.is_true($$ select school_id is null from exams where created_by = auth.uid() $$, 'their exam is in no school');
select null from save_course('{"title":"Mechanics from home","published":true}', '[{"title":"Newton''s laws"}]', '[{"title":"Write it up","points":5}]');
select pg_temp.count_is($$ select 1 from courses where created_by = auth.uid() and school_id is null $$, 1, 'their course is in no school');
select pg_temp.refused($$ select save_exam('{"id":"e9999999-1111-4111-8111-111111111111","title":"taken"}', '[]') $$, 'an independent teacher edits a school teacher''s exam');
select pg_temp.refused($$ select save_course('{"id":"00000000-0000-4000-8000-000000000001","title":"taken"}', '[]', '[]') $$, 'an independent teacher edits a school course');
select pg_temp.changes($$ update exams set title = 'x' where created_by <> auth.uid() $$, 0, 'an independent teacher cannot touch other exams directly');

-- a challenge in their class, with its answer key
insert into challenges (id, class_id, title, kind, points) values ('d9999999-1111-4111-8111-111111111111', 'c9999999-1111-4111-8111-111111111111', 'Find g', 'number', 10);
insert into challenge_keys (challenge_id, answer, tolerance) values ('d9999999-1111-4111-8111-111111111111', 9.8, 0.2);
select pg_temp.refused($$ insert into challenges (class_id, title) values ('c1111111-1111-4111-8111-111111111111', 'sneaky') $$, 'an independent teacher sets a challenge in a school class');

-- ---------- The independent student joins with the class code ----------
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
select code as meron_code from classes where id = 'c9999999-1111-4111-8111-111111111111' \gset
set role authenticated; select pg_temp.login('a2222222-2222-4222-8222-222222222222');
select null from join_class(:'meron_code');
select null from track_lab('pendulum-energy', 'physics', 'builtin', 60, 5);
select null from submit_challenge('d9999999-1111-4111-8111-111111111111', '9.7');
select pg_temp.count_is($$ select 1 from classes $$, 1, 'the independent student sees the class they joined');
select pg_temp.count_is($$ select 1 from challenge_keys $$, 0, 'students never see answer keys');

-- ---------- Now the teacher sees that student, and only that student ----------
select pg_temp.login('a1111111-1111-4111-8111-111111111111');
select pg_temp.count_is($$ select 1 from profiles where id <> auth.uid() $$, 1, 'the teacher sees the one student who joined');
select pg_temp.count_is($$ select 1 from lab_progress $$, 1, 'and that student''s lab progress');
select pg_temp.count_is($$ select 1 from challenge_submissions $$, 1, 'and the submission to their challenge');
select pg_temp.is_true($$ select (select full_name from profiles where username = 'kidus') = 'Kidus Alemayehu' $$, 'the teacher sees their student''s full name');
select pg_temp.count_is($$ select 1 from class_people('c9999999-1111-4111-8111-111111111111') where username <> '' $$, 2, 'the teacher sees usernames in their class');
select pg_temp.count_is($$ select 1 from class_leaderboard('c9999999-1111-4111-8111-111111111111') $$, 1, 'the teacher sees their class leaderboard');
select null from mark_submission((select id from challenge_submissions limit 1), 10, true, 'Well done');
select pg_temp.is_true($$ select passed from challenge_submissions limit 1 $$, 'the teacher marks a submission in their class');
select pg_temp.count_is($$ select 1 from profiles where username in ('abebe','sara','teacher') $$, 0, 'the teacher still sees no school students or staff');

-- ---------- A second independent teacher sees nothing of the first one's class ----------
select pg_temp.login('a3333333-3333-4333-8333-333333333333');
select pg_temp.count_is($$ select 1 from classes $$, 0, 'another independent teacher sees no one else''s class');
select pg_temp.count_is($$ select 1 from profiles where id <> auth.uid() $$, 0, 'nor their students');
select pg_temp.count_is($$ select 1 from challenge_submissions $$, 0, 'nor their submissions');
select pg_temp.refused($$ select mark_submission((select id from challenge_submissions limit 1), 0, false, '') $$, 'another independent teacher marks a submission');
select pg_temp.refused($$ select reset_class_code('c9999999-1111-4111-8111-111111111111') $$, 'another independent teacher resets the class code');
select pg_temp.changes($$ delete from class_members where class_id = 'c9999999-1111-4111-8111-111111111111' $$, 0, 'another independent teacher removes students');

-- ---------- A school student does not see the independent student's full name ----------
select pg_temp.login('33333333-3333-4333-8333-333333333333');
select pg_temp.is_true($$ select display_name('a2222222-2222-4222-8222-222222222222') = 'Kidus A.' $$, 'other learners see an independent student''s first name and initial');

-- ---------- School requests ----------
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data) values
  ('a4444444-4444-4444-8444-444444444444', 'principal@test.local', '{"username":"principal","full_name":"Hirut Bekele"}', '{"brana":true}')
on conflict do nothing;
insert into school_requests (user_id, school_name, city, contact_name, phone) values ('a4444444-4444-4444-8444-444444444444', 'Bahir Dar Academy', 'Bahir Dar', 'Hirut Bekele', '0911000000');
set role authenticated; select pg_temp.login('a4444444-4444-4444-8444-444444444444');
select pg_temp.count_is($$ select 1 from school_requests $$, 1, 'the person who asked sees their school request');
select pg_temp.refused($$ insert into school_requests (school_name) values ('Fake school') $$, 'a request made directly, not through sign-up');
select pg_temp.changes($$ update school_requests set status = 'approved' $$, 0, 'the requester approves their own school');
select pg_temp.login('a1111111-1111-4111-8111-111111111111');
select pg_temp.count_is($$ select 1 from school_requests $$, 0, 'others do not see school requests');
select pg_temp.login('11111111-1111-4111-8111-111111111111');
select pg_temp.count_is($$ select 1 from school_requests $$, 1, 'the platform admin sees school requests');
update school_requests set status = 'contacted';
select pg_temp.is_true($$ select handled_by = auth.uid() and handled_at is not null from school_requests $$, 'handling a request records who and when');
reset role;
select pg_temp.count_is($$ select 1 from audit_log where action = 'school_request.contacted' $$, 1, 'the change is in the audit log');

-- clean up, so the second run of the migrations starts from the same rows
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
delete from school_requests;
delete from classes where id = 'c9999999-1111-4111-8111-111111111111';
delete from exams where school_id is null or id = 'e9999999-1111-4111-8111-111111111111';
delete from courses where school_id is null;
delete from auth.users where id in ('a1111111-1111-4111-8111-111111111111','a2222222-2222-4222-8222-222222222222','a3333333-3333-4333-8333-333333333333','a4444444-4444-4444-8444-444444444444');
select 'Accounts tests passed';
