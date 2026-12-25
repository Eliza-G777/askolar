-- =====================================================================
-- Security tests for school administration: terms, sections, attendance, gradebook, report cards,
-- family links and the school calendar. Runs after tutors_test.sql (same database).
-- School 1 (Dangila): elizabeth (admin), teacher, abebe and sara (students in PHY9A1), parent1 (a parent).
-- School 2 is made here with one teacher (tb) and one student (sb).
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

insert into schools (id, slug, name, status) values ('5c000000-0000-4000-8000-000000000002', 'test-school-b', 'Test School B', 'active') on conflict do nothing;
insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data) values
  ('5c111111-1111-4111-8111-111111111111', 'tb@test.local', '{"username":"tb","full_name":"Teacher B"}', '{"brana":true}'),
  ('5c222222-2222-4222-8222-222222222222', 'sb@test.local', '{"username":"sb","full_name":"Student B"}', '{"brana":true}'),
  ('5c333333-3333-4333-8333-333333333333', 'parent2@test.local', '{"username":"parent2","full_name":"Second Parent"}', '{"brana":true}')
on conflict do nothing;
update profiles set role = 'teacher', school_id = '5c000000-0000-4000-8000-000000000002' where id = '5c111111-1111-4111-8111-111111111111';
update profiles set role = 'student', school_id = '5c000000-0000-4000-8000-000000000002' where id = '5c222222-2222-4222-8222-222222222222';
update profiles set role = 'parent', independent = true where id = '5c333333-3333-4333-8333-333333333333';

-- ---------- Terms and sections: the school's admins ----------
set role authenticated; select pg_temp.login('11111111-1111-4111-8111-111111111111');
insert into school_terms (id, school_id, name, starts_on, ends_on, is_current) values
  ('7e000000-0000-4000-8000-000000000001', default_school(), 'Term 1', current_date - 120, current_date - 30, true),
  ('7e000000-0000-4000-8000-000000000002', default_school(), 'Term 2', current_date - 29, current_date + 60, true);
select pg_temp.count_is($$ select 1 from school_terms where is_current $$, 1, 'only one term is current');
insert into school_sections (id, school_id, grade, name, homeroom_teacher) values ('5ec00000-0000-4000-8000-000000000001', default_school(), 'Grade 9', '9A', '22222222-2222-4222-8222-222222222222');
select pg_temp.refused($$ insert into school_sections (school_id, name, homeroom_teacher) values (default_school(), '9B', '5c111111-1111-4111-8111-111111111111') $$, 'another school''s teacher as homeroom teacher');
insert into section_members (section_id, user_id) values ('5ec00000-0000-4000-8000-000000000001', '33333333-3333-4333-8333-333333333333'), ('5ec00000-0000-4000-8000-000000000001', '44444444-4444-4444-8444-444444444444');
select pg_temp.refused($$ insert into section_members (section_id, user_id) values ('5ec00000-0000-4000-8000-000000000001', '5c222222-2222-4222-8222-222222222222') $$, 'another school''s student in a section');
select pg_temp.refused($$ insert into section_members (section_id, user_id) values ('5ec00000-0000-4000-8000-000000000001', '22222222-2222-4222-8222-222222222222') $$, 'a teacher as a section''s student');
select pg_temp.login('55555555-5555-4555-8555-555555555555');   -- a teacher of school 1 who is not one of its admins
select pg_temp.refused($$ insert into school_terms (school_id, name, starts_on, ends_on) values (default_school(), 'Mine', current_date, current_date) $$, 'a teacher who is not an admin adds a term');
select pg_temp.refused($$ insert into school_sections (school_id, name) values (default_school(), '9C') $$, 'a teacher who is not an admin adds a section');
select pg_temp.count_is($$ select 1 from section_members $$, 2, 'a teacher sees the school''s sections');
select pg_temp.login('5c111111-1111-4111-8111-111111111111');
select pg_temp.count_is($$ select 1 from school_sections $$, 0, 'another school sees none of them');
select pg_temp.count_is($$ select 1 from school_terms $$, 0, 'or its terms');
select pg_temp.refused($$ insert into school_terms (school_id, name, starts_on, ends_on) values (default_school(), 'Hack', current_date, current_date) $$, 'another school adds a term');

-- ---------- Attendance ----------
select pg_temp.refused($$ select save_attendance('5ec00000-0000-4000-8000-000000000001', current_date, '[{"user_id":"33333333-3333-4333-8333-333333333333","status":"absent"}]') $$, 'another school takes attendance');
select pg_temp.login('22222222-2222-4222-8222-222222222222');
select pg_temp.is_true($$ select save_attendance('5ec00000-0000-4000-8000-000000000001', current_date, '[{"user_id":"33333333-3333-4333-8333-333333333333","status":"absent","note":"sick"},{"user_id":"44444444-4444-4444-8444-444444444444","status":"present"},{"user_id":"5c222222-2222-4222-8222-222222222222","status":"absent"}]') = 2 $$, 'a teacher takes attendance (only the section''s students count)');
select pg_temp.refused($$ select save_attendance('5ec00000-0000-4000-8000-000000000001', current_date + 1, '[]') $$, 'attendance for a day in the future');
select pg_temp.refused($$ insert into attendance (section_id, user_id, day, status) values ('5ec00000-0000-4000-8000-000000000001', '33333333-3333-4333-8333-333333333333', current_date - 1, 'present') $$, 'writing attendance directly');
select pg_temp.login('33333333-3333-4333-8333-333333333333');
select pg_temp.count_is($$ select 1 from attendance $$, 1, 'a student sees only their own attendance');

-- ---------- Gradebook ----------
select pg_temp.refused($$ insert into assessments (class_id, title) values ('c1111111-1111-4111-8111-111111111111', 'Fake test') $$, 'a student adds an assessment');
select pg_temp.login('22222222-2222-4222-8222-222222222222');
insert into assessments (id, class_id, term_id, title, kind, max_points, weight) values
  ('a5000000-0000-4000-8000-000000000001', 'c1111111-1111-4111-8111-111111111111', '7e000000-0000-4000-8000-000000000002', 'Motion test', 'test', 50, 40),
  ('a5000000-0000-4000-8000-000000000002', 'c1111111-1111-4111-8111-111111111111', '7e000000-0000-4000-8000-000000000002', 'Lab write-up', 'lab', 10, 20);
insert into assessments (id, class_id, title, published) values ('a5000000-0000-4000-8000-000000000003', 'c1111111-1111-4111-8111-111111111111', 'Draft quiz', false);
insert into assessment_scores (assessment_id, user_id, score) values ('a5000000-0000-4000-8000-000000000001', '33333333-3333-4333-8333-333333333333', 40),
  ('a5000000-0000-4000-8000-000000000002', '33333333-3333-4333-8333-333333333333', 10), ('a5000000-0000-4000-8000-000000000003', '33333333-3333-4333-8333-333333333333', 2);
select pg_temp.refused($$ insert into assessment_scores (assessment_id, user_id, score) values ('a5000000-0000-4000-8000-000000000001', '44444444-4444-4444-8444-444444444444', 60) $$, 'a score above the maximum');
select pg_temp.refused($$ insert into assessment_scores (assessment_id, user_id, score) values ('a5000000-0000-4000-8000-000000000001', '5c222222-2222-4222-8222-222222222222', 30) $$, 'a score for someone not in the class');
select pg_temp.refused($$ insert into assessments (class_id, term_id, title) values ('c1111111-1111-4111-8111-111111111111', '7e000000-0000-4000-8000-000000000099', 'Bad term') $$, 'an assessment with an unknown term');
select pg_temp.login('5c111111-1111-4111-8111-111111111111');
select pg_temp.count_is($$ select 1 from assessments $$, 0, 'another school''s teacher sees the gradebook');
select pg_temp.refused($$ insert into assessment_scores (assessment_id, user_id, score) values ('a5000000-0000-4000-8000-000000000001', '33333333-3333-4333-8333-333333333333', 0) $$, 'another school''s teacher changes a score');
select pg_temp.login('33333333-3333-4333-8333-333333333333');
select pg_temp.count_is($$ select 1 from assessment_scores $$, 2, 'a student sees their scores, not unpublished ones');
select pg_temp.changes($$ update assessment_scores set score = 50 where user_id = auth.uid() $$, 0, 'a student changes their score');
select pg_temp.is_true($$ select class_percent('c1111111-1111-4111-8111-111111111111', auth.uid(), '7e000000-0000-4000-8000-000000000002') = 86.7 $$, 'the weighted percentage is right (40/50 × 40 + 10/10 × 20)');
select pg_temp.login('44444444-4444-4444-8444-444444444444');
select pg_temp.count_is($$ select 1 from assessment_scores $$, 0, 'another student sees none of those scores');

-- ---------- Report cards ----------
select pg_temp.login('55555555-5555-4555-8555-555555555555');
insert into report_cards (school_id, term_id, user_id, homeroom_comment) values (default_school(), '7e000000-0000-4000-8000-000000000002', '33333333-3333-4333-8333-333333333333', 'Works hard and asks good questions.');
select pg_temp.refused($$ update report_cards set published = true where user_id = '33333333-3333-4333-8333-333333333333' $$, 'a teacher publishes a report card');
select pg_temp.refused($$ update report_cards set principal_comment = 'Great' where user_id = '33333333-3333-4333-8333-333333333333' $$, 'a teacher writes the principal''s comment');
select pg_temp.refused($$ select publish_report_cards('7e000000-0000-4000-8000-000000000002') $$, 'a teacher publishes the term');
select pg_temp.login('33333333-3333-4333-8333-333333333333');
select pg_temp.is_true($$ select report_card(auth.uid(), '7e000000-0000-4000-8000-000000000002') is null $$, 'a student cannot see a report card before it is published');
select pg_temp.login('11111111-1111-4111-8111-111111111111');
select pg_temp.is_true($$ select publish_report_cards('7e000000-0000-4000-8000-000000000002', '5ec00000-0000-4000-8000-000000000001') = 2 $$, 'the school admin publishes a section''s report cards');
select pg_temp.login('33333333-3333-4333-8333-333333333333');
select pg_temp.is_true($$ select (report_card(auth.uid(), '7e000000-0000-4000-8000-000000000002')->'subjects'->0->>'percent')::numeric = 86.7
  and (report_card(auth.uid(), '7e000000-0000-4000-8000-000000000002')->'attendance'->>'absent')::int = 1
  and (report_card(auth.uid(), '7e000000-0000-4000-8000-000000000002')->>'homeroom_comment') like 'Works hard%' $$, 'the published report card has the grades, attendance and comment');
select pg_temp.is_true($$ select report_card('44444444-4444-4444-8444-444444444444', '7e000000-0000-4000-8000-000000000002') is null $$, 'a student cannot see another student''s report card');
select pg_temp.login('5c111111-1111-4111-8111-111111111111');
select pg_temp.is_true($$ select report_card('33333333-3333-4333-8333-333333333333', '7e000000-0000-4000-8000-000000000002') is null $$, 'another school cannot see it');

-- ---------- Families (sara; parent2 links to her) ----------
select pg_temp.refused($$ select make_family_code('44444444-4444-4444-8444-444444444444') $$, 'another school''s teacher makes a family code');
select pg_temp.login('44444444-4444-4444-8444-444444444444');
select make_family_code() as fcode \gset
select pg_temp.refused($$ select make_family_code('33333333-3333-4333-8333-333333333333') $$, 'a student makes a code for another student');
select pg_temp.refused(format($$ select use_family_code(%L) $$, :'fcode'), 'a student uses a family code');
select pg_temp.login('5c333333-3333-4333-8333-333333333333');
select pg_temp.refused($$ select child_overview('44444444-4444-4444-8444-444444444444') $$, 'a parent sees a child before linking');
select pg_temp.is_true(format($$ select (use_family_code(%L)->>'full_name') is not null $$, :'fcode'), 'a parent links with the code');
select pg_temp.is_true($$ select (child_overview('44444444-4444-4444-8444-444444444444')->'attendance'->>'present')::int = 1
  and jsonb_array_length(child_overview('44444444-4444-4444-8444-444444444444')->'report_cards') = 1 $$, 'the parent sees attendance and the report card');
select pg_temp.is_true($$ select report_card('44444444-4444-4444-8444-444444444444', '7e000000-0000-4000-8000-000000000002') is not null $$, 'and can open the report card');
select pg_temp.refused($$ select child_overview('33333333-3333-4333-8333-333333333333') $$, 'but not another child');
select pg_temp.count_is($$ select 1 from assessment_scores $$, 0, 'and not the gradebook itself');
select pg_temp.login('66666666-6666-4666-8666-666666666666');
select pg_temp.refused(format($$ select use_family_code(%L) $$, :'fcode'), 'a used code works again');
select pg_temp.refused($$ select child_overview('44444444-4444-4444-8444-444444444444') $$, 'another parent sees the child');
select pg_temp.login('22222222-2222-4222-8222-222222222222');
select pg_temp.is_true($$ select make_family_code('44444444-4444-4444-8444-444444444444') ~ '^[A-Z0-9]{8}$' $$, 'the child''s teacher can make a family code too');
select pg_temp.login('44444444-4444-4444-8444-444444444444');
select pg_temp.is_true($$ select jsonb_array_length(my_family()->'parents') = 1 $$, 'the student sees the linked parent');
select null from unlink_family('5c333333-3333-4333-8333-333333333333', auth.uid());
select pg_temp.login('5c333333-3333-4333-8333-333333333333');
select pg_temp.refused($$ select child_overview('44444444-4444-4444-8444-444444444444') $$, 'after the student removes the link, the parent sees nothing');

-- ---------- Calendar ----------
select pg_temp.login('11111111-1111-4111-8111-111111111111');
insert into school_events (school_id, title, kind, starts_on, public) values (default_school(), 'Mid-term exams', 'exam', current_date + 10, true), (default_school(), 'Staff meeting', 'meeting', current_date + 3, false);
select pg_temp.login('55555555-5555-4555-8555-555555555555');
select pg_temp.refused($$ insert into school_events (school_id, title, starts_on) values (default_school(), 'Party', current_date) $$, 'a teacher who is not an admin adds an event');
select pg_temp.count_is($$ select 1 from school_events $$, 2, 'the school''s people see all its events');
reset role; set role anon; select pg_temp.login(null);
select pg_temp.count_is($$ select 1 from school_events $$, 1, 'visitors see only public events');
select pg_temp.refused($$ select platform_stats() $$, 'a visitor reads the platform numbers');
reset role; set role authenticated; select pg_temp.login('55555555-5555-4555-8555-555555555555');
select pg_temp.refused($$ select platform_stats() $$, 'a teacher reads the platform numbers');
select pg_temp.login('11111111-1111-4111-8111-111111111111');
select pg_temp.is_true($$ select (platform_stats()->>'schools')::int >= 1 $$, 'the Askolar team reads the platform numbers');

-- clean up
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
delete from school_events where school_id = default_school();
delete from report_cards; delete from assessments where class_id = 'c1111111-1111-4111-8111-111111111111';
delete from school_sections where school_id = default_school(); delete from school_terms where school_id = default_school();
delete from family_codes; delete from guardianships where student_id = '44444444-4444-4444-8444-444444444444';
delete from notifications where kind in ('report.published', 'family.linked');
delete from auth.users where id in ('5c111111-1111-4111-8111-111111111111','5c222222-2222-4222-8222-222222222222','5c333333-3333-4333-8333-333333333333');
delete from schools where id = '5c000000-0000-4000-8000-000000000002';
select 'School administration tests passed';
