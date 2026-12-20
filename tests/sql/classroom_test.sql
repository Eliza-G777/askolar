-- =====================================================================
-- Security tests for the live classroom (phase 15): who may start, who may join, and when.
-- Runs after payments_test.sql (same database); makes its own people and removes them.
-- =====================================================================
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create temp table who (name text primary key, id uuid);
grant select on who to authenticated, anon;
insert into who values ('tutor', '7e000000-0000-4000-8000-000000000001'), ('tutor2', '7e000000-0000-4000-8000-000000000002'), ('stu', '7e000000-0000-4000-8000-000000000003'),
  ('stu2', '7e000000-0000-4000-8000-000000000004'), ('stu3', '7e000000-0000-4000-8000-000000000005'), ('mum', '7e000000-0000-4000-8000-000000000006'),
  ('mum2', '7e000000-0000-4000-8000-000000000007'), ('admin', '7e000000-0000-4000-8000-000000000008'), ('other', '7e000000-0000-4000-8000-000000000009');
create or replace function pg_temp.login(p text) returns void language sql as $$
  select set_config('request.jwt.claims', case when p is null then '' else json_build_object('sub', (select id from who where name = p), 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.refused(q text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then return; end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
create or replace function pg_temp.rows_are(q text, n int, label text) returns void language plpgsql as $$
declare got int;
begin
  execute q; get diagnostics got = row_count;
  if got <> n then raise exception 'TEST FAILED: % (expected %, got %)', label, n, got; end if;
end $$;
create or replace function pg_temp.is_true(q text, label text) returns void language plpgsql as $$
declare v boolean;
begin
  execute q into v;
  if v is not true then raise exception 'TEST FAILED: %', label; end if;
end $$;
create or replace function pg_temp.told(p text, k text, n int, label text) returns void language plpgsql security definer as $$
declare got int;
begin
  select count(*) into got from public.notifications where user_id = (select id from who where name = p) and kind = k;
  if got <> n then raise exception 'TEST FAILED: % (expected % messages, got %)', label, n, got; end if;
end $$;
-- the server, after asking the payment provider itself
create or replace function pg_temp.server(q text) returns text language plpgsql as $$
declare v text; keep text := current_setting('request.jwt.claims', true);
begin
  reset role; perform set_config('request.jwt.claims', '{"role":"service_role"}', false);
  execute q into v;
  set role authenticated; perform set_config('request.jwt.claims', keep, false);
  return v;
end $$;


insert into schools (id, slug, name, status) values ('7e5c0000-0000-4000-8000-000000000001', 'classroom-school', 'Classroom School', 'active');
insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
  select id, 'room_' || name || '@test.local', json_build_object('username', 'room_' || name, 'full_name', initcap(name) || ' Bekele')::jsonb, '{"brana":true}'::jsonb from who;
update profiles set role = 'tutor', independent = true, school_id = null where id in (select id from who where name in ('tutor', 'tutor2'));
update profiles set role = 'student', school_id = '7e5c0000-0000-4000-8000-000000000001', grade = 'Grade 9' where id in (select id from who where name in ('stu', 'stu2', 'stu3', 'other'));
update profiles set role = 'parent', independent = true, school_id = null where id in (select id from who where name in ('mum', 'mum2'));
update profiles set role = 'admin', school_id = null where id = (select id from who where name = 'admin');
insert into guardianships (guardian_id, student_id, status) values ((select id from who where name = 'mum'), (select id from who where name = 'stu'), 'active'),
  ((select id from who where name = 'mum2'), (select id from who where name = 'stu2'), 'active');
insert into tutor_profiles (user_id, headline, bio, subjects, status, id_checked, reference_checked, agreed_at, listed)
  select id, 'Physics', 'x', array['physics'], 'approved', true, true, now(), true from who where name = 'tutor';
insert into tutor_profiles (user_id, headline) select id, 'Not checked yet' from who where name = 'tutor2';
\set C1 '7ec00000-0000-4000-8000-000000000001'
\set L1 '7e100000-0000-4000-8000-000000000001'
\set L2 '7e100000-0000-4000-8000-000000000002'

-- ---------- A tutor's course with a fee, two students, one of whom has not paid ----------
set role authenticated;
select pg_temp.login('tutor');
select null from save_course_v2('{"id":"7ec00000-0000-4000-8000-000000000001","title":"Room Physics","subject_id":"physics","published":true}', '[]',
  '[{"id":"7e100000-0000-4000-8000-000000000001","title":"Live motion","kind":"lecture"},{"id":"7e100000-0000-4000-8000-000000000002","title":"Second class","kind":"lecture"}]', '[]', null);
select null from set_course_price(:'C1', 10000, 'Pay the tutor');
select pg_temp.login('stu'); select null from (select ask_tutor_course(:'C1', true)) x;
select pg_temp.login('stu2'); select null from (select ask_tutor_course(:'C1', true)) x;
select pg_temp.login('tutor');
select null from (select set_course_place(:'C1', (select id from who where name = 'stu'), 'active')) x;
select null from (select set_course_place(:'C1', (select id from who where name = 'stu2'), 'active')) x;
select null from waive_course_fee(:'C1', (select id from who where name = 'stu'));      -- stu is in; stu2 has not paid

-- ---------- Nothing is live yet ----------
select pg_temp.login('stu');
select pg_temp.is_true($$ select (classroom_state('7e100000-0000-4000-8000-000000000001')->>'role') = 'student' and not (classroom_state('7e100000-0000-4000-8000-000000000001')->>'live')::boolean $$, 'a student sees the class is not live');
select pg_temp.refused($$ select join_classroom('7e100000-0000-4000-8000-000000000001') $$, 'joining a class that has not started');
select pg_temp.refused($$ select start_classroom('7e100000-0000-4000-8000-000000000001') $$, 'a student starts the class');
select pg_temp.refused($$ select end_classroom('7e100000-0000-4000-8000-000000000001') $$, 'a student ends the class');
select pg_temp.refused($$ select 1 from lesson_rooms $$, 'a student reads the rooms');
select pg_temp.login('mum'); select pg_temp.refused($$ select start_classroom('7e100000-0000-4000-8000-000000000001') $$, 'a parent starts the class');
select pg_temp.login('tutor2'); select pg_temp.refused($$ select start_classroom('7e100000-0000-4000-8000-000000000001') $$, 'another tutor starts it');
select pg_temp.is_true($$ select classroom_state('7e100000-0000-4000-8000-000000000001') is null $$, 'and learns nothing of it');
select pg_temp.login('other'); select pg_temp.is_true($$ select classroom_state('7e100000-0000-4000-8000-000000000001') is null and jsonb_array_length(my_live_classes()) = 0 $$, 'a stranger learns nothing of it');

-- ---------- The tutor starts the class ----------
select pg_temp.login('tutor');
create temp table rooms (n text primary key, room text);
grant select on rooms to authenticated;
insert into rooms select 'first', start_classroom('7e100000-0000-4000-8000-000000000001')->>'room';
select pg_temp.is_true($$ select room like 'askolar-%' and length(room) >= 40 from rooms where n = 'first' $$, 'the room name is long and random');
select pg_temp.is_true($$ select start_classroom('7e100000-0000-4000-8000-000000000001')->>'room' = (select room from rooms where n = 'first') $$, 'starting again carries on in the same room');
select pg_temp.told('stu', 'classroom.started', 1, 'the student with a place is told once');
select pg_temp.told('stu2', 'classroom.started', 0, 'a student who has not paid is not told');
select pg_temp.is_true($$ select (classroom_state('7e100000-0000-4000-8000-000000000001')->>'live')::boolean and classroom_state('7e100000-0000-4000-8000-000000000001')->>'role' = 'host' $$, 'the host sees it is live');

-- ---------- Who may join ----------
select pg_temp.login('stu');
select pg_temp.is_true($$ select join_classroom('7e100000-0000-4000-8000-000000000001')->>'room' = (select room from rooms where n = 'first') and join_classroom('7e100000-0000-4000-8000-000000000001')->>'role' = 'student' $$, 'a student with a place joins');
select pg_temp.is_true($$ select join_classroom('7e100000-0000-4000-8000-000000000001')->>'name' = 'Stu B.' $$, 'with a short name, not their full name');
select pg_temp.is_true($$ select jsonb_array_length(my_live_classes()) = 1 $$, 'and sees the class that is live');
select pg_temp.refused($$ select join_classroom('7e100000-0000-4000-8000-000000000002') $$, 'joining a class that is not the one live');
select pg_temp.login('stu2');
select pg_temp.refused($$ select join_classroom('7e100000-0000-4000-8000-000000000001') $$, 'a student with an unpaid fee joins');
select pg_temp.is_true($$ select classroom_state('7e100000-0000-4000-8000-000000000001') is null and jsonb_array_length(my_live_classes()) = 0 $$, 'and is not shown the room');
select pg_temp.login('stu3'); select pg_temp.refused($$ select join_classroom('7e100000-0000-4000-8000-000000000001') $$, 'a student with no place joins');
select pg_temp.login('other'); select pg_temp.refused($$ select join_classroom('7e100000-0000-4000-8000-000000000001') $$, 'a stranger joins');
select pg_temp.login('tutor2'); select pg_temp.refused($$ select join_classroom('7e100000-0000-4000-8000-000000000001') $$, 'another tutor joins');
select pg_temp.login('mum');
select pg_temp.is_true($$ select join_classroom('7e100000-0000-4000-8000-000000000001')->>'role' = 'observer' $$, 'a linked parent of a student with a place watches');
select pg_temp.login('mum2'); select pg_temp.refused($$ select join_classroom('7e100000-0000-4000-8000-000000000001') $$, 'a parent of a child whose fee is unpaid does not');
reset role; set role anon; select pg_temp.login(null);
select pg_temp.refused($$ select join_classroom('7e100000-0000-4000-8000-000000000001') $$, 'a visitor joins');
select pg_temp.refused($$ select 1 from lesson_rooms $$, 'a visitor reads the rooms');
select pg_temp.refused($$ select my_live_classes() $$, 'a visitor lists classes');
reset role; set role authenticated;

-- ---------- Attendance ----------
select pg_temp.login('tutor');
select pg_temp.is_true($$ select jsonb_array_length(classroom_people('7e100000-0000-4000-8000-000000000001')) = 3 $$, 'the host sees the host, the student and the observer');
select pg_temp.is_true($$ select (classroom_state('7e100000-0000-4000-8000-000000000001')->>'here')::int = 3 $$, 'and how many came');
select pg_temp.login('stu');
select pg_temp.is_true($$ select classroom_people('7e100000-0000-4000-8000-000000000001') is null $$, 'a student does not get the list');
select pg_temp.is_true($$ select count(*) = 1 from classroom_visits $$, 'a student sees only their own visit');
select pg_temp.login('mum'); select pg_temp.is_true($$ select count(*) = 2 from classroom_visits $$, 'a parent sees their child''s and their own');
select pg_temp.login('stu2'); select pg_temp.is_true($$ select count(*) = 0 from classroom_visits $$, 'a classmate sees none');

-- ---------- Ending: the old room is dead ----------
select pg_temp.login('stu'); select pg_temp.refused($$ select end_classroom('7e100000-0000-4000-8000-000000000001') $$, 'a student ends it');
select pg_temp.login('tutor'); select null from end_classroom(:'L1');
select pg_temp.login('stu');
select pg_temp.refused($$ select join_classroom('7e100000-0000-4000-8000-000000000001') $$, 'joining after the class ended');
select pg_temp.is_true($$ select jsonb_array_length(my_live_classes()) = 0 $$, 'nothing is live');
select pg_temp.login('tutor');
insert into rooms select 'second', start_classroom('7e100000-0000-4000-8000-000000000001')->>'room';
select pg_temp.is_true($$ select (select room from rooms where n = 'second') <> (select room from rooms where n = 'first') $$, 'a new class has a new room, so an old link is useless');
select pg_temp.told('stu', 'classroom.started', 2, 'the student is told again');

-- a class ends by itself
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
update lesson_rooms set started_at = now() - interval '5 hours' where lesson_id = :'L1';
set role authenticated; select pg_temp.login('stu');
select pg_temp.refused($$ select join_classroom('7e100000-0000-4000-8000-000000000001') $$, 'joining a class that ran over 4 hours');
select pg_temp.login('tutor');
select pg_temp.is_true($$ select start_classroom('7e100000-0000-4000-8000-000000000001')->>'room' <> (select room from rooms where n = 'second') $$, 'the host can start again');

-- ---------- The fee and the tutor's standing are the room's door ----------
select pg_temp.login('stu'); select pg_temp.is_true($$ select join_classroom('7e100000-0000-4000-8000-000000000001') is not null $$, 'a student with a place is in');
select pg_temp.login('tutor');
select null from (select refund_payment((select id from payments where user_id = (select id from who where name = 'stu') and status = 'paid'), 'Left')) x;
select pg_temp.login('stu'); select pg_temp.refused($$ select join_classroom('7e100000-0000-4000-8000-000000000001') $$, 'a refund shuts the room');
select pg_temp.login('mum'); select pg_temp.refused($$ select join_classroom('7e100000-0000-4000-8000-000000000001') $$, 'and the parent''s window');
select pg_temp.login('tutor'); select null from waive_course_fee(:'C1', (select id from who where name = 'stu'));
select pg_temp.login('admin'); update tutor_profiles set status = 'suspended' where user_id = (select id from who where name = 'tutor');
select pg_temp.login('stu'); select pg_temp.refused($$ select join_classroom('7e100000-0000-4000-8000-000000000001') $$, 'a paused tutor''s class is closed to students');
select pg_temp.login('tutor'); select pg_temp.refused($$ select start_classroom('7e100000-0000-4000-8000-000000000002') $$, 'a paused tutor starts a class');
select pg_temp.login('admin'); update tutor_profiles set status = 'approved' where user_id = (select id from who where name = 'tutor');
select pg_temp.login('tutor'); update courses set published = false where id = '7ec00000-0000-4000-8000-000000000001';
select pg_temp.refused($$ select start_classroom('7e100000-0000-4000-8000-000000000002') $$, 'starting a class in a draft course');
update courses set published = true where id = '7ec00000-0000-4000-8000-000000000001';

-- ---------- Tidy ----------
select pg_temp.rows_are($$ delete from courses where id = '7ec00000-0000-4000-8000-000000000001' $$, 1, 'the tutor deletes the course');
reset role; select pg_temp.login(null);
select pg_temp.is_true($$ select not exists (select 1 from lesson_rooms) and not exists (select 1 from classroom_visits where lesson_id in ('7e100000-0000-4000-8000-000000000001')) $$, 'a deleted course takes its rooms and visits with it');
select pg_temp.is_true($$ select count(*) >= 2 from audit_log where action like 'classroom.%' $$, 'classes starting and ending are written down');
select pg_temp.is_true($$ select count(*) = 0 from notifications where kind like 'classroom.%' and link !~ '^#[A-Za-z0-9/_.-]{1,200}$' $$, 'every message links to a real page');
delete from payments where course_title = 'Room Physics';
delete from auth.users where email like 'room\_%@test.local';
delete from schools where slug = 'classroom-school';
select 'Classroom tests passed';
