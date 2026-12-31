-- Marks go up the school: hand in, check, remind, and the department's report. Runs after school_office_test.sql (same database).
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p uuid) returns void language sql as $$
  select set_config('request.jwt.claims', case when p is null then '{"role":"anon"}' else json_build_object('sub', p, 'role', 'authenticated')::text end, false) $$;
create or replace function pg_temp.says(q text, part text, label text) returns void language plpgsql as $$
begin begin execute q; exception when others then if sqlerrm like '%' || part || '%' then return; end if; raise exception 'TEST FAILED: % (it said: %)', label, sqlerrm; end; raise exception 'SECURITY TEST FAILED: % (it was allowed)', label; end $$;
create or replace function pg_temp.is_true(q text, label text) returns void language plpgsql as $$
declare v boolean; begin execute q into v; if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;

-- 1 director, 2 head of Science, 3 teacher in Science, 4 homeroom teacher of 9A without a department, 5 pupil, 6 teacher of another school, 7 a teacher with no part in this
insert into schools (id, slug, name, status) values ('0fe10000-0000-4000-8000-000000000001', 'reports-school', 'Reports School', 'active'), ('0fe10000-0000-4000-8000-000000000002', 'reports-other', 'Reports Other', 'active');
insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data) select ('0fe20000-0000-4000-8000-00000000000' || n)::uuid, u || '@test.local', jsonb_build_object('username', u, 'full_name', f), '{"brana":true}'
  from (values (1,'rp_director','Director One'),(2,'rp_head','Head Two'),(3,'rp_teacher','Teacher Three'),(4,'rp_home','Home Four'),(5,'rp_pupil','Pupil Five'),(6,'rp_else','Else Six'),(7,'rp_other','Other Seven')) x(n,u,f);
update profiles set role = 'teacher', school_id = '0fe10000-0000-4000-8000-000000000001' where username in ('rp_director','rp_head','rp_teacher','rp_home','rp_other');
update profiles set role = 'student', school_id = '0fe10000-0000-4000-8000-000000000001' where username = 'rp_pupil';
update profiles set role = 'teacher', school_id = '0fe10000-0000-4000-8000-000000000002' where username = 'rp_else';
insert into school_terms (id, school_id, name, starts_on, ends_on, is_current) values ('0fe30000-0000-4000-8000-000000000001', '0fe10000-0000-4000-8000-000000000001', 'Term 1', current_date - 30, current_date + 60, true),
  ('0fe30000-0000-4000-8000-000000000002', '0fe10000-0000-4000-8000-000000000002', 'Term 1', current_date - 30, current_date + 60, true);
insert into school_departments (id, school_id, name, head_id) values ('0fe70000-0000-4000-8000-000000000001', '0fe10000-0000-4000-8000-000000000001', 'Science', '0fe20000-0000-4000-8000-000000000002');
insert into school_staff (school_id, user_id, office, department_id) values ('0fe10000-0000-4000-8000-000000000001', '0fe20000-0000-4000-8000-000000000001', 'director', null),
  ('0fe10000-0000-4000-8000-000000000001', '0fe20000-0000-4000-8000-000000000002', 'teacher', '0fe70000-0000-4000-8000-000000000001'), ('0fe10000-0000-4000-8000-000000000001', '0fe20000-0000-4000-8000-000000000003', 'teacher', '0fe70000-0000-4000-8000-000000000001');
insert into school_sections (id, school_id, grade, name, homeroom_teacher) values ('0fe40000-0000-4000-8000-000000000001', '0fe10000-0000-4000-8000-000000000001', '9', '9A', '0fe20000-0000-4000-8000-000000000004');
insert into section_members (section_id, user_id) values ('0fe40000-0000-4000-8000-000000000001', '0fe20000-0000-4000-8000-000000000005');
insert into classes (id, name, subject_id, owner_id, school_id) values ('0fe50000-0000-4000-8000-000000000001', 'Physics 9', 'physics', '0fe20000-0000-4000-8000-000000000003', '0fe10000-0000-4000-8000-000000000001'),
  ('0fe50000-0000-4000-8000-000000000002', 'Chemistry 9', 'chemistry', '0fe20000-0000-4000-8000-000000000002', '0fe10000-0000-4000-8000-000000000001'), ('0fe50000-0000-4000-8000-000000000003', 'Maths 9', 'math', '0fe20000-0000-4000-8000-000000000004', '0fe10000-0000-4000-8000-000000000001');
insert into class_members (class_id, user_id, role) select ('0fe50000-0000-4000-8000-00000000000' || n)::uuid, '0fe20000-0000-4000-8000-000000000005', 'student' from generate_series(1, 3) n on conflict do nothing;
insert into assessments (id, class_id, term_id, title, kind, max_points, weight) values ('0fe60000-0000-4000-8000-000000000001', '0fe50000-0000-4000-8000-000000000001', '0fe30000-0000-4000-8000-000000000001', 'Quiz 1', 'quiz', 10, 10),
  ('0fe60000-0000-4000-8000-000000000002', '0fe50000-0000-4000-8000-000000000001', '0fe30000-0000-4000-8000-000000000001', 'Final exam', 'exam', 100, 40), ('0fe60000-0000-4000-8000-000000000003', '0fe50000-0000-4000-8000-000000000002', '0fe30000-0000-4000-8000-000000000001', 'Test 1', 'test', 20, 20);
insert into assessment_scores (assessment_id, user_id, score) values ('0fe60000-0000-4000-8000-000000000001', '0fe20000-0000-4000-8000-000000000005', 8);
create or replace function pg_temp.r(d uuid default null) returns jsonb language sql as $$ select school_reports('0fe10000-0000-4000-8000-000000000001', null, d) $$;
create or replace function pg_temp.told(u int, t text) returns boolean language sql security definer as $$ select exists (select 1 from public.notifications where user_id = ('0fe20000-0000-4000-8000-00000000000' || u)::uuid and title = t) $$;

set role authenticated; select pg_temp.login('0fe20000-0000-4000-8000-000000000003');
select pg_temp.is_true($$ select jsonb_array_length(x->'mine') = 1 and x->'mine'->0->'kinds'->'quiz'->>'entered' = '1' and x->'mine'->0->'kinds'->'exam'->>'entered' = '0' and x->'mine'->0->>'expected' = '2' and x->'mine'->0->>'status' = 'open'
  and x->'homeroom' = '[]' and x->'heads' = '[]' and not x ? 'departments' and not x ? 'others' from (select pg_temp.r() x) y $$, 'a teacher sees only their own classes, by kind');
select pg_temp.says($$ select * from mark_reports $$, 'permission denied', 'reading the reports'' table');
select pg_temp.says($$ insert into mark_reports (class_id, term_id, status) values ('0fe50000-0000-4000-8000-000000000001', '0fe30000-0000-4000-8000-000000000001', 'approved') $$, 'permission denied', 'approving by writing to the table');
select pg_temp.says($$ select report_rows(array['0fe50000-0000-4000-8000-000000000002']::uuid[], '0fe30000-0000-4000-8000-000000000001') $$, 'permission denied', 'the inner function');
select pg_temp.says($$ select pg_temp.r('0fe70000-0000-4000-8000-000000000001') $$, 'Only the head', 'a teacher opens the department');
select pg_temp.says($$ select hand_in_marks('0fe50000-0000-4000-8000-000000000002', '0fe30000-0000-4000-8000-000000000001') $$, 'Only the teacher', 'handing in a colleague''s class');
select pg_temp.says($$ select hand_in_marks('0fe50000-0000-4000-8000-000000000001', '0fe30000-0000-4000-8000-000000000002') $$, 'another school', 'a term of another school');
select hand_in_marks('0fe50000-0000-4000-8000-000000000001', '0fe30000-0000-4000-8000-000000000001', 'The final exam is on Friday');
select pg_temp.says($$ select review_marks('0fe50000-0000-4000-8000-000000000001', '0fe30000-0000-4000-8000-000000000001', true) $$, 'Only the head', 'approving your own marks');
select pg_temp.says($$ select remind_marks('0fe50000-0000-4000-8000-000000000002', '0fe30000-0000-4000-8000-000000000001') $$, 'Only the homeroom', 'a teacher reminds the head');
select pg_temp.says($$ select send_department_report('0fe70000-0000-4000-8000-000000000001', '0fe30000-0000-4000-8000-000000000001') $$, 'Only the head', 'a teacher sends the department''s report');
select pg_temp.is_true($$ select pg_temp.told(2, 'Marks to check') and pg_temp.told(4, 'Marks handed in for your section') and not pg_temp.told(1, 'Marks to check') and not pg_temp.told(7, 'Marks to check') $$, 'the head and the homeroom teacher are told, nobody else');

-- the homeroom teacher sees where the section stands, not the notes, and reminds who is late, once a day
select pg_temp.login('0fe20000-0000-4000-8000-000000000004');
select pg_temp.is_true($$ select jsonb_array_length(x->'homeroom'->0->'classes') = 3 and x->'homeroom'->0->'classes'->2->>'status' = 'submitted' and not x->'homeroom'->0->'classes'->2 ? 'note' and x::text not like '%Friday%' from (select pg_temp.r() x) y $$, 'the homeroom teacher sees the section');
select remind_marks('0fe50000-0000-4000-8000-000000000002', '0fe30000-0000-4000-8000-000000000001');
select pg_temp.says($$ select remind_marks('0fe50000-0000-4000-8000-000000000002', '0fe30000-0000-4000-8000-000000000001') $$, 'already reminded', 'a second reminder on the same day');
select pg_temp.says($$ select remind_marks('0fe50000-0000-4000-8000-000000000001', '0fe30000-0000-4000-8000-000000000001') $$, 'already handed in', 'a reminder after the marks are in');
select pg_temp.says($$ select review_marks('0fe50000-0000-4000-8000-000000000001', '0fe30000-0000-4000-8000-000000000001', true) $$, 'Only the head', 'a homeroom teacher approves');
select pg_temp.says($$ select hand_in_marks('0fe50000-0000-4000-8000-000000000003', '0fe30000-0000-4000-8000-000000000001') $$, 'at least one', 'handing in a class without any test');

-- the head checks the department, but not the head's own class
select pg_temp.login('0fe20000-0000-4000-8000-000000000002');
select pg_temp.is_true($$ select jsonb_array_length(x->'heads'->0->'classes') = 2 and x::text like '%Friday%' and not x ? 'departments' and pg_temp.told(2, 'Please hand in the marks') from (select pg_temp.r() x) y $$, 'the head sees the department');
select pg_temp.says($$ select review_marks('0fe50000-0000-4000-8000-000000000001', '0fe30000-0000-4000-8000-000000000001', false, ' ') $$, 'Write what', 'sending back without a reason');
select review_marks('0fe50000-0000-4000-8000-000000000001', '0fe30000-0000-4000-8000-000000000001', false, 'Add the final exam');
select pg_temp.says($$ select review_marks('0fe50000-0000-4000-8000-000000000001', '0fe30000-0000-4000-8000-000000000001', true) $$, 'not handed in', 'approving marks that went back');
select hand_in_marks('0fe50000-0000-4000-8000-000000000002', '0fe30000-0000-4000-8000-000000000001');
select pg_temp.says($$ select review_marks('0fe50000-0000-4000-8000-000000000002', '0fe30000-0000-4000-8000-000000000001', true) $$, 'Only the head', 'a head approves their own class');
select pg_temp.login('0fe20000-0000-4000-8000-000000000003');
select pg_temp.is_true($$ select x->'mine'->0->>'status' = 'returned' and x->'mine'->0->>'review_note' = 'Add the final exam' and pg_temp.told(3, 'Your marks came back') from (select pg_temp.r() x) y $$, 'the teacher reads why');
insert into assessment_scores (assessment_id, user_id, score) values ('0fe60000-0000-4000-8000-000000000002', '0fe20000-0000-4000-8000-000000000005', 90);
select hand_in_marks('0fe50000-0000-4000-8000-000000000001', '0fe30000-0000-4000-8000-000000000001');
select pg_temp.login('0fe20000-0000-4000-8000-000000000002');
select review_marks('0fe50000-0000-4000-8000-000000000001', '0fe30000-0000-4000-8000-000000000001', true);
select send_department_report('0fe70000-0000-4000-8000-000000000001', '0fe30000-0000-4000-8000-000000000001', 'All in, one exam was late');
select pg_temp.says($$ select read_department_report('0fe70000-0000-4000-8000-000000000001', '0fe30000-0000-4000-8000-000000000001') $$, 'leaders', 'a head marks the report as read');
-- marks are not locked, but a change after handing in shows
select pg_temp.login('0fe20000-0000-4000-8000-000000000003');
select pg_temp.is_true($$ select x->'mine'->0->>'status' = 'approved' and x->'mine'->0->>'changed' = 'false' and x->'mine'->0->>'average' = '88.0' from (select pg_temp.r() x) y $$, 'approved');
select pg_sleep(0.02); update assessment_scores set score = 95 where assessment_id = '0fe60000-0000-4000-8000-000000000002';
select pg_temp.is_true($$ select pg_temp.r()->'mine'->0->>'changed' = 'true' $$, 'a change after handing in shows');

-- the director sees the school, checks the head's own class and those without a head, and reads the report
select pg_temp.login('0fe20000-0000-4000-8000-000000000001');
select pg_temp.is_true($$ select x->>'total' = '3' and x->>'handed' = '2' and x->>'approved' = '1' and x->'departments'->0->'report'->>'note' like 'All in%' and x->'departments'->0->>'total' = '2' and x->'sections'->0->>'handed' = '2'
  and (select array_agg(o->>'name' order by o->>'name') from jsonb_array_elements(x->'others') o) = array['Chemistry 9','Maths 9'] from (select pg_temp.r() x) y $$, 'the director''s picture');
select pg_temp.is_true($$ select pg_temp.told(1, 'Marks to check') and pg_temp.told(1, 'A department sent its report') and jsonb_array_length(pg_temp.r('0fe70000-0000-4000-8000-000000000001')->'department'->'classes') = 2 $$, 'the director is told and opens the department');
select review_marks('0fe50000-0000-4000-8000-000000000002', '0fe30000-0000-4000-8000-000000000001', true);
select read_department_report('0fe70000-0000-4000-8000-000000000001', '0fe30000-0000-4000-8000-000000000001');
select pg_temp.is_true($$ select pg_temp.told(2, 'Your department''s report was read') $$, 'the head knows the report was read');

-- everybody else
select pg_temp.login('0fe20000-0000-4000-8000-000000000007');
select pg_temp.is_true($$ select x->'mine' = '[]' and x->'homeroom' = '[]' and x->'heads' = '[]' and not x ? 'others' from (select pg_temp.r() x) y $$, 'a colleague with no part sees nothing');
select pg_temp.login('0fe20000-0000-4000-8000-000000000006');
select pg_temp.says($$ select pg_temp.r() $$, 'Only the staff', 'another school''s teacher');
select pg_temp.says($$ select review_marks('0fe50000-0000-4000-8000-000000000002', '0fe30000-0000-4000-8000-000000000001', true) $$, 'Only the head', 'another school''s teacher approves');
select pg_temp.login('0fe20000-0000-4000-8000-000000000005');
select pg_temp.says($$ select pg_temp.r() $$, 'Only the staff', 'a pupil');
set role anon; select pg_temp.login(null);
select pg_temp.says($$ select pg_temp.r() $$, 'permission denied', 'a visitor');

reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
delete from classes where id::text like '0fe50000-%'; delete from schools where id::text like '0fe10000-%'; delete from auth.users where id::text like '0fe20000-%';
select pg_temp.is_true($$ select not exists (select 1 from classes where id::text like '0fe5%') and not exists (select 1 from profiles where username like 'rp\_%') and not exists (select 1 from mark_reports) and not exists (select 1 from department_reports) $$, 'nothing is left behind');
\echo 'school reports: all checks passed'
