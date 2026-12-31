-- Offices, departments, a pause, the school picture, and results with a code. Runs after school_admin_test.sql (same database).
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p uuid) returns void language sql as $$
  select set_config('request.jwt.claims', case when p is null then '{"role":"anon"}' else json_build_object('sub', p, 'role', 'authenticated')::text end, false) $$;
create or replace function pg_temp.refused(q text, label text) returns void language plpgsql as $$
begin begin execute q; exception when others then return; end; raise exception 'SECURITY TEST FAILED: % (it was allowed)', label; end $$;
create or replace function pg_temp.says(q text, part text, label text) returns void language plpgsql as $$
begin begin execute q; exception when others then if sqlerrm like '%' || part || '%' then return; end if; raise exception 'TEST FAILED: % (it said: %)', label, sqlerrm; end; raise exception 'SECURITY TEST FAILED: % (it was allowed)', label; end $$;
create or replace function pg_temp.is_true(q text, label text) returns void language plpgsql as $$
declare v boolean; begin execute q into v; if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;

-- its own school: an admin, a principal, a head of department, a teacher, two pupils and one parent; and a teacher of another school
insert into schools (id, slug, name, status) values ('0ff10000-0000-4000-8000-000000000001', 'office-school', 'Office School', 'active'), ('0ff10000-0000-4000-8000-000000000002', 'office-other', 'Other School', 'active');
insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data) select ('0ff20000-0000-4000-8000-00000000000' || n)::uuid, u || '@test.local', jsonb_build_object('username', u, 'full_name', f), '{"brana":true}'
  from (values (1,'of_admin','Admin One'),(2,'of_principal','Principal Two'),(3,'of_head','Head Three'),(4,'of_teacher','Teacher Four'),(5,'of_abel','Abel Tesfaye Kebede'),(6,'of_beza','Beza Alemu'),(7,'of_parent','Parent Seven'),(8,'of_else','Else Eight')) x(n,u,f);
update profiles set role = 'teacher', school_id = '0ff10000-0000-4000-8000-000000000001' where username in ('of_admin','of_principal','of_head','of_teacher');
update profiles set role = 'student', school_id = '0ff10000-0000-4000-8000-000000000001' where username in ('of_abel','of_beza');
update profiles set role = 'parent', independent = true, school_id = null where username = 'of_parent';
update profiles set role = 'teacher', school_id = '0ff10000-0000-4000-8000-000000000002' where username = 'of_else';
insert into memberships (user_id, school_id, role, source, status) values ('0ff20000-0000-4000-8000-000000000001', '0ff10000-0000-4000-8000-000000000001', 'school_admin', 'manual', 'active');
insert into school_terms (id, school_id, name, starts_on, ends_on, is_current) values ('0ff30000-0000-4000-8000-000000000001', '0ff10000-0000-4000-8000-000000000001', 'Term 1', current_date - 30, current_date + 60, true);
insert into school_sections (id, school_id, grade, name, homeroom_teacher) values ('0ff40000-0000-4000-8000-000000000001', '0ff10000-0000-4000-8000-000000000001', '9', '9A', '0ff20000-0000-4000-8000-000000000004'), ('0ff40000-0000-4000-8000-000000000002', '0ff10000-0000-4000-8000-000000000001', '9', '9B', null);
insert into section_members (section_id, user_id) values ('0ff40000-0000-4000-8000-000000000001', '0ff20000-0000-4000-8000-000000000005'), ('0ff40000-0000-4000-8000-000000000002', '0ff20000-0000-4000-8000-000000000006');
insert into classes (id, name, subject_id, owner_id, school_id) values ('0ff50000-0000-4000-8000-000000000001', 'Physics 9', 'physics', '0ff20000-0000-4000-8000-000000000004', '0ff10000-0000-4000-8000-000000000001');
insert into class_members (class_id, user_id, role) values ('0ff50000-0000-4000-8000-000000000001', '0ff20000-0000-4000-8000-000000000005', 'student'), ('0ff50000-0000-4000-8000-000000000001', '0ff20000-0000-4000-8000-000000000006', 'student') on conflict do nothing;
insert into assessments (id, class_id, term_id, title, max_points, weight) values ('0ff60000-0000-4000-8000-000000000001', '0ff50000-0000-4000-8000-000000000001', '0ff30000-0000-4000-8000-000000000001', 'Test', 20, 10);
insert into assessment_scores (assessment_id, user_id, score) values ('0ff60000-0000-4000-8000-000000000001', '0ff20000-0000-4000-8000-000000000005', 15);
insert into attendance (section_id, user_id, day, status) values ('0ff40000-0000-4000-8000-000000000001', '0ff20000-0000-4000-8000-000000000005', current_date, 'present');
create temp table keep (k text primary key, v text); grant all on keep to authenticated, anon;

-- ---------- offices and departments: only the school's admins give them ----------
set role authenticated; select pg_temp.login('0ff20000-0000-4000-8000-000000000001');
insert into keep select 'dep', save_department('0ff10000-0000-4000-8000-000000000001', null, 'Science', '0ff20000-0000-4000-8000-000000000003');
select pg_temp.refused($$ select save_department('0ff10000-0000-4000-8000-000000000001', null, 'science', null) $$, 'two departments with one name');
select pg_temp.refused($$ select save_department('0ff10000-0000-4000-8000-000000000001', null, 'Maths', '0ff20000-0000-4000-8000-000000000008') $$, 'another school''s teacher as head');
select pg_temp.refused($$ select save_department('0ff10000-0000-4000-8000-000000000002', null, 'Maths', null) $$, 'a department in another school');
select save_school_staff('0ff20000-0000-4000-8000-000000000002', 'principal', '', null, false);
select save_school_staff('0ff20000-0000-4000-8000-000000000004', 'teacher', 'Physics', (select v::uuid from keep where k = 'dep'), true);
select pg_temp.refused($$ select save_school_staff('0ff20000-0000-4000-8000-000000000005', 'principal', '', null, false) $$, 'a pupil as principal');
select pg_temp.refused($$ select save_school_staff('0ff20000-0000-4000-8000-000000000008', 'principal', '', null, false) $$, 'another school''s teacher');
select pg_temp.refused($$ select save_school_staff('0ff20000-0000-4000-8000-000000000002', 'king', '', null, false) $$, 'an office that does not exist');
select pg_temp.refused($$ insert into school_staff (school_id, user_id, office) values ('0ff10000-0000-4000-8000-000000000001', '0ff20000-0000-4000-8000-000000000003', 'principal') $$, 'writing to the staff table directly');
select pg_temp.is_true($$ select (o->>'students')::int = 2 and jsonb_array_length(o->'staff') = 4 and jsonb_array_length(o->'sections') = 2 and o->'classes'->0->>'average' = '75.0' and o->'classes'->0->>'entered' = '1' and o->'classes'->0->>'expected' = '2' from (select school_office('0ff10000-0000-4000-8000-000000000001') o) x $$, 'the picture of the school');

-- the principal sees the whole school and changes nothing; a head sees only the department; a teacher and an outsider see neither
select pg_temp.login('0ff20000-0000-4000-8000-000000000002');
select pg_temp.is_true($$ select school_office('0ff10000-0000-4000-8000-000000000001') ? 'sections' $$, 'the principal sees the school');
select pg_temp.refused($$ select save_school_staff('0ff20000-0000-4000-8000-000000000004', 'director', '', null, false) $$, 'a principal who is not an admin gives an office');
select pg_temp.refused($$ select pause_school_staff('0ff20000-0000-4000-8000-000000000004', true) $$, 'a principal who is not an admin pauses somebody');
select pg_temp.refused($$ select publish_report_cards('0ff30000-0000-4000-8000-000000000001') $$, 'a principal who is not an admin publishes');
select pg_temp.login('0ff20000-0000-4000-8000-000000000003');
select pg_temp.refused($$ select school_office('0ff10000-0000-4000-8000-000000000001') $$, 'a head sees the whole school');
select pg_temp.is_true($$ select jsonb_array_length(o->'staff') = 1 and not o ? 'sections' and not o ? 'students' from (select school_office('0ff10000-0000-4000-8000-000000000001', (select v::uuid from keep where k = 'dep')) o) x $$, 'a head sees the department');
select pg_temp.login('0ff20000-0000-4000-8000-000000000004');
select pg_temp.refused($$ select school_office('0ff10000-0000-4000-8000-000000000001') $$, 'a teacher sees the leaders'' picture');
select pg_temp.refused($$ select school_office('0ff10000-0000-4000-8000-000000000001', (select v::uuid from keep where k = 'dep')) $$, 'a teacher sees the head''s picture');
select pg_temp.is_true($$ select count(*) = 2 from school_staff $$, 'colleagues see who holds which office');
select pg_temp.login('0ff20000-0000-4000-8000-000000000008');
select pg_temp.refused($$ select school_office('0ff10000-0000-4000-8000-000000000001') $$, 'another school''s teacher');
select pg_temp.is_true($$ select not exists (select 1 from school_staff) and not exists (select 1 from school_departments) $$, 'another school''s staff are not visible');
select pg_temp.login('0ff20000-0000-4000-8000-000000000005');
select pg_temp.is_true($$ select not exists (select 1 from school_staff) $$, 'pupils do not read the staff list');
select pg_temp.is_true($$ select s->>'name' = '9A' and s->>'homeroom' = 'Teacher Four' and s->>'today' = 'present' and s->'classes'->0->>'percent' = '75.0' from (select my_section() s) x $$, 'a pupil''s own section');
select pg_temp.login('0ff20000-0000-4000-8000-000000000007');
select pg_temp.is_true($$ select my_section() is null $$, 'a parent has no section');

-- ---------- results with a code ----------
select pg_temp.login('0ff20000-0000-4000-8000-000000000004');   -- the homeroom teacher of 9A, not of 9B
insert into keep select 'code', make_result_codes('0ff30000-0000-4000-8000-000000000001', '0ff40000-0000-4000-8000-000000000001')->0->>'code';
select pg_temp.refused($$ select make_result_codes('0ff30000-0000-4000-8000-000000000001', '0ff40000-0000-4000-8000-000000000002') $$, 'codes for a section that is not theirs');
select pg_temp.refused($$ select * from result_codes $$, 'reading the codes'' table');
select pg_temp.login('0ff20000-0000-4000-8000-000000000003');
select pg_temp.refused($$ select make_result_codes('0ff30000-0000-4000-8000-000000000001', '0ff40000-0000-4000-8000-000000000001') $$, 'codes by a teacher who is not the homeroom teacher');
select pg_temp.is_true($$ select result_code_state('0ff30000-0000-4000-8000-000000000001', '0ff40000-0000-4000-8000-000000000001') is null $$, 'the state of codes that are not theirs');
set role anon; select pg_temp.login(null);
select pg_temp.says($$ select check_result((select v from keep where k = 'code')) $$, 'not published yet', 'results before they are published');
select pg_temp.says($$ select check_result('AAAA-BBBB-CCCC') $$, 'not right', 'a wrong code');
select pg_temp.says($$ select check_result(null) $$, 'not right', 'no code');
select pg_temp.refused($$ select make_result_codes('0ff30000-0000-4000-8000-000000000001', '0ff40000-0000-4000-8000-000000000001') $$, 'a visitor makes codes');
set role authenticated; select pg_temp.login('0ff20000-0000-4000-8000-000000000001');
select null from publish_report_cards('0ff30000-0000-4000-8000-000000000001');
set role anon; select pg_temp.login(null);
select pg_temp.is_true($$ select r->'student'->>'name' = 'Abel T.' and r->'subjects'->0->>'percent' = '75.0' and r::text not like '%Kebede%' and r::text not like '%Tesfaye%' and r::text not like '%0ff2%' from (select check_result(' ' || lower((select v from keep where k = 'code')) || ' ') r) x $$, 'the code opens the results, typed in any way, without the full name or an account number');
reset role; select pg_temp.is_true($$ select length(code_hash) = 64 and opened_at is not null from result_codes where user_id = '0ff20000-0000-4000-8000-000000000005' $$, 'only a fingerprint of the code is kept');
set role authenticated; select pg_temp.login('0ff20000-0000-4000-8000-000000000004');
insert into keep select 'code2', make_result_codes('0ff30000-0000-4000-8000-000000000001', '0ff40000-0000-4000-8000-000000000001', '0ff20000-0000-4000-8000-000000000005')->0->>'code';
set role anon; select pg_temp.login(null);
select pg_temp.says($$ select check_result((select v from keep where k = 'code')) $$, 'not right', 'the old code after a new one');
select pg_temp.is_true($$ select check_result((select v from keep where k = 'code2')) is not null $$, 'the new code');
reset role; update result_codes set expires_at = now() - interval '1 minute' where user_id = '0ff20000-0000-4000-8000-000000000005';
set role anon; select pg_temp.says($$ select check_result((select v from keep where k = 'code2')) $$, 'not right', 'a code past its last day');
reset role; update result_codes set expires_at = now() + interval '1 day' where user_id = '0ff20000-0000-4000-8000-000000000005';
set role authenticated; select pg_temp.login('0ff20000-0000-4000-8000-000000000004');
select pg_temp.is_true($$ select cancel_result_codes('0ff30000-0000-4000-8000-000000000001', '0ff40000-0000-4000-8000-000000000001') = 1 $$, 'cancelling codes');
set role anon; select pg_temp.says($$ select check_result((select v from keep where k = 'code2')) $$, 'not right', 'a cancelled code');

-- ---------- a pause ----------
set role authenticated; select pg_temp.login('0ff20000-0000-4000-8000-000000000001');
select pg_temp.refused($$ select pause_school_staff('0ff20000-0000-4000-8000-000000000001', true) $$, 'pausing yourself');
select pg_temp.refused($$ select pause_school_staff('0ff20000-0000-4000-8000-000000000005', true) $$, 'pausing a pupil');
select pg_temp.refused($$ select pause_school_staff('0ff20000-0000-4000-8000-000000000008', true) $$, 'pausing another school''s teacher');
select pause_school_staff('0ff20000-0000-4000-8000-000000000002', true);
select pg_temp.is_true($$ select (school_office('0ff10000-0000-4000-8000-000000000001')->>'waiting')::int = 0 $$, 'a paused person is not counted as somebody new who waits');
select pg_temp.login('0ff20000-0000-4000-8000-000000000002');
select pg_temp.refused($$ select school_office('0ff10000-0000-4000-8000-000000000001') $$, 'a paused principal sees the school');
select pg_temp.is_true($$ select not staff_in('0ff10000-0000-4000-8000-000000000001') $$, 'a paused person is not staff');
select pg_temp.login('0ff20000-0000-4000-8000-000000000001');
select pause_school_staff('0ff20000-0000-4000-8000-000000000002', false);
select pg_temp.login('0ff20000-0000-4000-8000-000000000002');
select pg_temp.is_true($$ select school_office('0ff10000-0000-4000-8000-000000000001') ? 'sections' $$, 'the office is back after the pause');
select pg_temp.login('0ff20000-0000-4000-8000-000000000001');
select pause_school_staff('0ff20000-0000-4000-8000-000000000002', true); select set_school_member('0ff20000-0000-4000-8000-000000000002', 'approve');
select pg_temp.is_true($$ select status = 'active' from school_staff where user_id = '0ff20000-0000-4000-8000-000000000002' $$, 'approving a paused person ends the pause');
-- somebody who leaves and joins again has no office any more
select set_school_member('0ff20000-0000-4000-8000-000000000002', 'remove'); select set_school_member('0ff20000-0000-4000-8000-000000000003', 'remove');
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
update profiles set role = 'teacher', school_id = '0ff10000-0000-4000-8000-000000000001' where username in ('of_principal','of_head');
select pg_temp.is_true($$ select not exists (select 1 from school_staff where user_id = '0ff20000-0000-4000-8000-000000000002') and (select head_id is null from school_departments where name = 'Science') $$, 'an office ends when the person leaves the school');

delete from classes where id = '0ff50000-0000-4000-8000-000000000001'; delete from report_cards where school_id = '0ff10000-0000-4000-8000-000000000001'; delete from profiles where username like 'of\_%'; delete from auth.users where email like 'of\_%@test.local'; delete from schools where slug in ('office-school','office-other');
select null from set_config('request.jwt.claims', '', false);
select 'school office ok' as result;
