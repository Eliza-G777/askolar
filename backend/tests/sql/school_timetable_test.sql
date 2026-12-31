-- The school's week: who writes it, clashes, and who reads whose. Runs after school_office_test.sql (same database).
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p uuid) returns void language sql as $$
  select set_config('request.jwt.claims', case when p is null then '{"role":"anon"}' else json_build_object('sub', p, 'role', 'authenticated')::text end, false) $$;
create or replace function pg_temp.says(q text, part text, label text) returns void language plpgsql as $$
begin begin execute q; exception when others then if sqlerrm like '%' || part || '%' then return; end if; raise exception 'TEST FAILED: % (it said: %)', label, sqlerrm; end; raise exception 'SECURITY TEST FAILED: % (it was allowed)', label; end $$;
create or replace function pg_temp.is_true(q text, label text) returns void language plpgsql as $$
declare v boolean; begin execute q into v; if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;

-- 1 admin, 2 and 3 teachers, 4 and 5 pupils of 9A and 9B, 6 the parent of 4, 7 a teacher of another school
insert into schools (id, slug, name, status) values ('0fd10000-0000-4000-8000-000000000001', 'week-school', 'Week School', 'active'), ('0fd10000-0000-4000-8000-000000000002', 'week-other', 'Week Other', 'active');
insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data) select ('0fd20000-0000-4000-8000-00000000000' || n)::uuid, u || '@test.local', jsonb_build_object('username', u, 'full_name', f), '{"brana":true}'
  from (values (1,'tt_admin','Admin One'),(2,'tt_two','Teacher Two'),(3,'tt_three','Teacher Three'),(4,'tt_abel','Pupil Four'),(5,'tt_beza','Pupil Five'),(6,'tt_parent','Parent Six'),(7,'tt_else','Else Seven')) x(n,u,f);
update profiles set role = 'teacher', school_id = '0fd10000-0000-4000-8000-000000000001' where username in ('tt_admin','tt_two','tt_three');
update profiles set role = 'student', school_id = '0fd10000-0000-4000-8000-000000000001' where username in ('tt_abel','tt_beza');
update profiles set role = 'parent', independent = true, school_id = null where username = 'tt_parent';
update profiles set role = 'teacher', school_id = '0fd10000-0000-4000-8000-000000000002' where username = 'tt_else';
insert into memberships (user_id, school_id, role, source, status) values ('0fd20000-0000-4000-8000-000000000001', '0fd10000-0000-4000-8000-000000000001', 'school_admin', 'manual', 'active');
insert into guardianships (guardian_id, student_id, status) values ('0fd20000-0000-4000-8000-000000000006', '0fd20000-0000-4000-8000-000000000004', 'active');
insert into school_sections (id, school_id, grade, name) values ('0fd40000-0000-4000-8000-000000000001', '0fd10000-0000-4000-8000-000000000001', '9', '9A'), ('0fd40000-0000-4000-8000-000000000002', '0fd10000-0000-4000-8000-000000000001', '9', '9B'), ('0fd40000-0000-4000-8000-000000000003', '0fd10000-0000-4000-8000-000000000002', '9', '9A');
insert into section_members (section_id, user_id) values ('0fd40000-0000-4000-8000-000000000001', '0fd20000-0000-4000-8000-000000000004'), ('0fd40000-0000-4000-8000-000000000002', '0fd20000-0000-4000-8000-000000000005');
insert into classes (id, name, subject_id, owner_id, school_id) values ('0fd50000-0000-4000-8000-000000000001', 'Physics 9', 'physics', '0fd20000-0000-4000-8000-000000000002', '0fd10000-0000-4000-8000-000000000001');
insert into class_members (class_id, user_id, role) values ('0fd50000-0000-4000-8000-000000000001', '0fd20000-0000-4000-8000-000000000004', 'student');
insert into school_events (school_id, title, kind, starts_on) values ('0fd10000-0000-4000-8000-000000000001', 'A holiday', 'holiday', current_date + 1);
create or replace function pg_temp.put(sec int, lessons text) returns int language sql as $$ select save_timetable('0fd10000-0000-4000-8000-000000000001', jsonb_build_array(jsonb_build_object('section_id', '0fd40000-0000-4000-8000-00000000000' || sec, 'lessons', lessons::jsonb))) $$;

set role authenticated; select pg_temp.login('0fd20000-0000-4000-8000-000000000001');
select pg_temp.says($$ select pg_temp.put(1, '[]') $$, 'days and times', 'lessons before the days are set');
select pg_temp.says($$ select save_school_day('0fd10000-0000-4000-8000-000000000001', array[9], '[{"from":"08:30","to":"09:15"}]') $$, 'at least one day', 'a day that does not exist');
select pg_temp.says($$ select save_school_day('0fd10000-0000-4000-8000-000000000001', array[1], '[{"from":"08:30","to":"09:15"},{"from":"09:00","to":"09:45"}]') $$, 'follow each other', 'lessons on top of each other');
select pg_temp.says($$ select save_school_day('0fd10000-0000-4000-8000-000000000001', array[1], '[{"from":"8.30","to":"later"}]') $$, 'follow each other', 'times that are not times');
select save_school_day('0fd10000-0000-4000-8000-000000000001', array[5,1,2,2], '[{"from":"08:30","to":"09:15"},{"from":"09:15","to":"10:00"},{"from":"10:20","to":"11:05"}]');
select pg_temp.is_true($$ select pg_temp.put(1, '[{"day":1,"period":1,"subject":"Physics","teacher_id":"0fd20000-0000-4000-8000-000000000002","room":"Lab"},{"day":1,"period":2,"subject":"Maths","teacher_id":"0fd20000-0000-4000-8000-000000000003"}]') = 2 $$, 'a week is saved');
select pg_temp.says($$ select pg_temp.put(2, '[{"day":1,"period":1,"subject":"Physics","teacher_id":"0fd20000-0000-4000-8000-000000000002"}]') $$, 'two sections', 'a teacher in two sections');
select pg_temp.says($$ select pg_temp.put(2, '[{"day":1,"period":1,"subject":"Art","room":"lab"}]') $$, 'used twice', 'a room used twice');
select pg_temp.says($$ select pg_temp.put(2, '[{"day":3,"period":1,"subject":"Art"}]') $$, 'outside', 'a day the school is closed');
select pg_temp.says($$ select pg_temp.put(2, '[{"day":1,"period":4,"subject":"Art"}]') $$, 'outside', 'a lesson after the last one');
select pg_temp.says($$ select pg_temp.put(2, '[{"day":1,"period":1,"subject":"Art","teacher_id":"0fd20000-0000-4000-8000-000000000007"}]') $$, 'teacher of this school', 'another school''s teacher');
select pg_temp.says($$ select pg_temp.put(3, '[]') $$, 'another school', 'another school''s section');
select pg_temp.is_true($$ select pg_temp.put(2, '[{"day":1,"period":3,"subject":"Physics","teacher_id":"0fd20000-0000-4000-8000-000000000002","room":"Lab"}]') = 1 $$, 'the same teacher and room at another time');
select pg_temp.says($$ select save_school_day('0fd10000-0000-4000-8000-000000000001', array[1,2,5], '[{"from":"08:30","to":"09:15"}]') $$, 'Move them first', 'removing a time that has lessons');
select save_timetable_needs('0fd40000-0000-4000-8000-000000000001', '[{"subject":"Physics","teacher_id":"0fd20000-0000-4000-8000-000000000002","per_week":3}]');
select pg_temp.says($$ select save_timetable_needs('0fd40000-0000-4000-8000-000000000003', '[]') $$, 'Only the school', 'the needs of another school');
select pg_temp.is_true($$ select jsonb_array_length(x->'lessons') = 3 and x->'days' = '[1,2,5]' and x->'needs'->0->>'per_week' = '3' and jsonb_array_length(x->'teachers') = 3 from (select school_timetable('0fd10000-0000-4000-8000-000000000001') x) y $$, 'the admin''s picture');

select pg_temp.login('0fd20000-0000-4000-8000-000000000002');
select pg_temp.says($$ select pg_temp.put(1, '[]') $$, 'Only the school', 'a teacher changes the timetable');
select pg_temp.says($$ select save_school_day('0fd10000-0000-4000-8000-000000000001', array[1], '[{"from":"08:30","to":"09:15"}]') $$, 'Only the school', 'a teacher changes the times');
select pg_temp.says($$ select * from timetable_lessons $$, 'permission denied', 'reading the table');
select pg_temp.is_true($$ select jsonb_array_length(x->'lessons') = 3 and x->'needs' = 'null' from (select school_timetable('0fd10000-0000-4000-8000-000000000001') x) y $$, 'staff read the whole timetable');
select pg_temp.is_true($$ select jsonb_array_length(x->'lessons') = 2 and x->'lessons'->0->>'with' = '9A' and x->'lessons'->0->>'class_id' = '0fd50000-0000-4000-8000-000000000001' and x->'lessons'->1->>'class_id' is null and x->'holidays'->0->>'title' = 'A holiday' from (select my_timetable() x) y $$, 'a teacher''s own week');
select pg_temp.says($$ select my_timetable('0fd20000-0000-4000-8000-000000000004') $$, 'linked parent', 'a teacher asks as a parent');
select pg_temp.login('0fd20000-0000-4000-8000-000000000004');
select pg_temp.is_true($$ select x->>'section' = '9A' and jsonb_array_length(x->'lessons') = 2 and x->'lessons'->0->>'with' = 'Teacher Two' and x->'lessons'->0->>'class_id' is not null from (select my_timetable() x) y $$, 'a pupil''s own week');
select pg_temp.says($$ select school_timetable('0fd10000-0000-4000-8000-000000000001') $$, 'Only the staff', 'a pupil reads the whole school');
select pg_temp.says($$ select my_timetable('0fd20000-0000-4000-8000-000000000005') $$, 'linked parent', 'a pupil reads a classmate''s week');
select pg_temp.login('0fd20000-0000-4000-8000-000000000006');
select pg_temp.is_true($$ select x->>'section' = '9A' and jsonb_array_length(x->'lessons') = 2 and x->'lessons'->0->>'class_id' is null from (select my_timetable('0fd20000-0000-4000-8000-000000000004') x) y $$, 'a parent reads the child''s week');
select pg_temp.says($$ select my_timetable('0fd20000-0000-4000-8000-000000000005') $$, 'linked parent', 'a parent reads another child''s week');
select pg_temp.is_true($$ select my_timetable() is null $$, 'a parent has no week of their own');
select pg_temp.login('0fd20000-0000-4000-8000-000000000007');
select pg_temp.says($$ select school_timetable('0fd10000-0000-4000-8000-000000000001') $$, 'Only the staff', 'another school''s teacher');
set role anon; select pg_temp.login(null);
select pg_temp.says($$ select my_timetable() $$, 'permission denied', 'a visitor');

-- who leaves the school leaves its timetable, the lesson stays
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
update profiles set school_id = '0fd10000-0000-4000-8000-000000000002' where username = 'tt_two';
select pg_temp.is_true($$ select count(*) = 2 and count(teacher_id) = 0 from timetable_lessons where subject = 'Physics' and school_id = '0fd10000-0000-4000-8000-000000000001' $$, 'lessons stay without the teacher who left');
delete from classes where id::text like '0fd50000-%'; delete from schools where id::text like '0fd10000-%'; delete from auth.users where id::text like '0fd20000-%';
select pg_temp.is_true($$ select not exists (select 1 from timetable_lessons) and not exists (select 1 from timetable_needs) and not exists (select 1 from school_days) and not exists (select 1 from profiles where username like 'tt\_%') $$, 'nothing is left behind');
\echo 'school timetable: all checks passed'
