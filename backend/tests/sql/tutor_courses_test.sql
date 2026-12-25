-- =====================================================================
-- Security tests for tutor courses (phase 13): who owns, runs, sees and joins a tutor's course.
-- Runs after competitions_test.sql (same database); makes its own people and removes them.
-- =====================================================================
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create temp table who (name text primary key, id uuid);
grant select on who to authenticated, anon;
insert into who values ('tutor', '7c000000-0000-4000-8000-000000000001'), ('tutor2', '7c000000-0000-4000-8000-000000000002'), ('stu', '7c000000-0000-4000-8000-000000000003'),
  ('stu2', '7c000000-0000-4000-8000-000000000004'), ('mum', '7c000000-0000-4000-8000-000000000005'), ('teach', '7c000000-0000-4000-8000-000000000006'), ('admin', '7c000000-0000-4000-8000-000000000007'),
  ('edu', '7c000000-0000-4000-8000-000000000008'), ('mum2', '7c000000-0000-4000-8000-000000000009');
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

insert into schools (id, slug, name, status) values ('7c5c0000-0000-4000-8000-000000000001', 'tutor-course-school', 'Tutor Course School', 'active');
insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data)
  select id, 'tc_' || name || '@test.local', json_build_object('username', 'tc_' || name, 'full_name', initcap(name) || ' Bekele')::jsonb, '{"brana":true}'::jsonb from who;
update profiles set role = 'tutor', independent = true, school_id = null where id in (select id from who where name in ('tutor', 'tutor2'));
update profiles set role = 'student', school_id = '7c5c0000-0000-4000-8000-000000000001', grade = 'Grade 9' where id in (select id from who where name in ('stu', 'stu2'));
update profiles set role = 'parent', independent = true, school_id = null where id in (select id from who where name in ('mum', 'mum2'));
update profiles set role = 'teacher', school_id = '7c5c0000-0000-4000-8000-000000000001' where id = (select id from who where name = 'teach');
update profiles set role = 'educator', independent = true, school_id = null where id = (select id from who where name = 'edu');
update profiles set role = 'admin', school_id = null where id = (select id from who where name = 'admin');
insert into guardianships (guardian_id, student_id, status) values ((select id from who where name = 'mum'), (select id from who where name = 'stu'), 'active');
insert into tutor_profiles (user_id, headline, bio, subjects, status, id_checked, reference_checked, agreed_at, listed)
  select id, 'Maths', 'x', array['math'], 'approved', true, true, now(), true from who where name = 'tutor';
insert into tutor_profiles (user_id, headline) select id, 'Not checked yet' from who where name = 'tutor2';
\set C1 '7cc00000-0000-4000-8000-000000000001'
\set C2 '7cc00000-0000-4000-8000-000000000002'

-- ---------- A tutor makes a course; ownership is the database's ----------
set role authenticated;
select pg_temp.login('tutor');
select null from save_course_v2(
  '{"id":"7cc00000-0000-4000-8000-000000000001","title":"Fractions from zero","subject_id":"math","published":true,"syllabus":{"objectives":"Add and compare fractions"}}',
  '[{"id":"7cd00000-0000-4000-8000-000000000001","title":"Week 1: Parts of a whole"}]',
  '[{"id":"7c100000-0000-4000-8000-000000000001","title":"What is a fraction?","kind":"lecture","body":"SECRET NOTES","unit_id":"7cd00000-0000-4000-8000-000000000001","scheduled_at":"2099-03-01T08:00:00Z"},
    {"id":"7c100000-0000-4000-8000-000000000002","title":"Comparing","body":"LATER NOTES","release_at":"2099-01-01T08:00:00Z"}]',
  '[{"id":"7ca00000-0000-4000-8000-000000000001","title":"Ten fractions","points":10}]', null);
select pg_temp.is_true($$ select tutor_id = auth.uid() and created_by = auth.uid() and instructor_id = auth.uid() and school_id is null from courses where id = '7cc00000-0000-4000-8000-000000000001' $$, 'the tutor owns the course');
select pg_temp.is_true($$ select published and jsonb_array_length(my_tutor_courses()) = 1 from courses where id = '7cc00000-0000-4000-8000-000000000001' $$, 'a listed tutor can publish');
select pg_temp.refused($$ update lessons set room = 'My house' where id = '7c100000-0000-4000-8000-000000000001' $$, 'a tutor course with a place to meet');
update courses set tutor_id = (select id from who where name = 'tutor2'), created_by = (select id from who where name = 'tutor2'), school_id = '7c5c0000-0000-4000-8000-000000000001' where id = '7cc00000-0000-4000-8000-000000000001';
select pg_temp.is_true($$ select tutor_id = auth.uid() and created_by = auth.uid() and school_id is null from courses where id = '7cc00000-0000-4000-8000-000000000001' $$, 'a course cannot be given to another tutor or a school');

select pg_temp.login('tutor2');
select pg_temp.refused($$ insert into courses (id, title, published) values ('7cc00000-0000-4000-8000-000000000002', 'Too early', true) $$, 'an unchecked tutor publishes');
insert into courses (id, title) values ('7cc00000-0000-4000-8000-000000000002', 'A draft');
select pg_temp.refused($$ update courses set published = true where id = '7cc00000-0000-4000-8000-000000000002' $$, 'an unchecked tutor publishes a draft');
select pg_temp.is_true($$ select count(*) = 0 from courses where id = '7cc00000-0000-4000-8000-000000000001' $$, 'another tutor cannot see the course');
select pg_temp.rows_are($$ update lessons set title = 'x' where course_id = '7cc00000-0000-4000-8000-000000000001' $$, 0, 'another tutor cannot change it');
select pg_temp.refused($$ select save_course_v2('{"id":"7cc00000-0000-4000-8000-000000000001","title":"Taken"}', null, '[]', '[]') $$, 'another tutor saves over it');
select pg_temp.is_true($$ select tutor_course_people('7cc00000-0000-4000-8000-000000000001') is null $$, 'another tutor cannot list its students');

-- a teacher or an independent teacher cannot make a course look like a tutor's
select pg_temp.login('edu');
insert into courses (id, title, published, tutor_id) values ('7cc00000-0000-4000-8000-000000000003', 'Open course', true, (select id from who where name = 'tutor'));
select pg_temp.is_true($$ select tutor_id is null from courses where id = '7cc00000-0000-4000-8000-000000000003' $$, 'only a tutor makes tutor courses');
insert into assignments (id, course_id, title) values ('7ca00000-0000-4000-8000-000000000003', '7cc00000-0000-4000-8000-000000000003', 'Open work');

-- ---------- Nobody opens it without a place ----------
select pg_temp.login('stu');
select pg_temp.is_true($$ select not exists (select 1 from courses where id = '7cc00000-0000-4000-8000-000000000001') and not course_visible('7cc00000-0000-4000-8000-000000000001') $$, 'a student without a place cannot open the course');
select pg_temp.is_true($$ select not exists (select 1 from lessons where course_id = '7cc00000-0000-4000-8000-000000000001') and not exists (select 1 from course_outline('7cc00000-0000-4000-8000-000000000001')) and not exists (select 1 from assignments where course_id = '7cc00000-0000-4000-8000-000000000001') $$, 'nor its lectures or assignments');
select pg_temp.refused($$ insert into submissions (assignment_id, answer) values ('7ca00000-0000-4000-8000-000000000001', 'x') $$, 'handing in work without a place');
select pg_temp.refused($$ insert into course_members (course_id, user_id, status) values ('7cc00000-0000-4000-8000-000000000001', auth.uid(), 'active') $$, 'a student gives themself a place');
select pg_temp.is_true($$ select exists (select 1 from courses where id = '7cc00000-0000-4000-8000-000000000003') $$, 'an independent teacher''s course is open as before');
select pg_temp.login('teach');
select pg_temp.is_true($$ select not exists (select 1 from courses where id = '7cc00000-0000-4000-8000-000000000001') $$, 'nor can a school''s teacher');
reset role; set role anon; select pg_temp.login(null);
select pg_temp.is_true($$ select jsonb_array_length(tutor_courses('tc_tutor')) = 1 and tutor_courses('tc_tutor')->0->>'title' = 'Fractions from zero' $$, 'visitors see what the course is');
select pg_temp.is_true($$ select tutor_course_page('7cc00000-0000-4000-8000-000000000001')::text not like '%NOTES%' and tutor_course_page('7cc00000-0000-4000-8000-000000000001')::text like '%What is a fraction?%' $$, 'titles, not the content');
select pg_temp.is_true($$ select tutor_course_page('7cc00000-0000-4000-8000-000000000002') is null and tutor_course_page('7cc00000-0000-4000-8000-000000000003') is null $$, 'a draft or another kind of course has no public page');
select pg_temp.refused($$ select ask_tutor_course('7cc00000-0000-4000-8000-000000000001', true) $$, 'a visitor asks for a place');
select pg_temp.refused($$ select 1 from course_members $$, 'a visitor reads who is in a course');

-- ---------- Asking for a place ----------
reset role; set role authenticated; select pg_temp.login('stu');
select pg_temp.refused($$ select ask_tutor_course('7cc00000-0000-4000-8000-000000000001', false) $$, 'asking without the safety rules');
select pg_temp.refused($$ select ask_tutor_course('7cc00000-0000-4000-8000-000000000002', true) $$, 'asking for a draft course');
select pg_temp.refused($$ select ask_tutor_course('7cc00000-0000-4000-8000-000000000001', true, '', (select id from who where name = 'stu2')) $$, 'asking for another student');
select pg_temp.is_true($$ select ask_tutor_course('7cc00000-0000-4000-8000-000000000001', true, 'I find fractions hard') = 'requested' $$, 'a student asks');
select pg_temp.refused($$ select ask_tutor_course('7cc00000-0000-4000-8000-000000000001', true) $$, 'asking twice');
select pg_temp.refused($$ select set_course_place('7cc00000-0000-4000-8000-000000000001', auth.uid(), 'active') $$, 'a student accepts themself');
select pg_temp.is_true($$ select not course_visible('7cc00000-0000-4000-8000-000000000001') $$, 'asking does not open the course');
select pg_temp.told('tutor', 'tutor.course.request', 1, 'the tutor is told');
select pg_temp.told('mum', 'tutor.course.guardian', 1, 'a linked parent is told');
select pg_temp.login('teach'); select pg_temp.refused($$ select ask_tutor_course('7cc00000-0000-4000-8000-000000000001', true) $$, 'a teacher takes a student place');
select pg_temp.login('mum2'); select pg_temp.refused($$ select ask_tutor_course('7cc00000-0000-4000-8000-000000000001', true, '', (select id from who where name = 'stu')) $$, 'a parent asks for a child that is not linked');
select pg_temp.is_true($$ select count(*) = 0 from course_members $$, 'and cannot see the place');
select pg_temp.login('tutor2'); select pg_temp.refused($$ select set_course_place('7cc00000-0000-4000-8000-000000000001', (select id from who where name = 'stu'), 'active') $$, 'another tutor accepts the student');

select pg_temp.login('tutor');
select pg_temp.is_true($$ select tutor_course_people('7cc00000-0000-4000-8000-000000000001')->0->>'name' = 'Stu B.' $$, 'the tutor sees a child''s short name');
select null from (select set_course_place('7cc00000-0000-4000-8000-000000000001', (select id from who where name = 'stu'), 'active')) x;
select pg_temp.is_true($$ select not exists (select 1 from profiles where id = (select id from who where name = 'stu')) $$, 'a place does not open the student''s profile to the tutor');

-- ---------- With a place ----------
select pg_temp.login('stu');
select pg_temp.told('stu', 'tutor.course.accepted', 1, 'the student is told');
select pg_temp.is_true($$ select count(*) = 1 from lessons where course_id = '7cc00000-0000-4000-8000-000000000001' $$, 'the student reads the open lecture');
select pg_temp.is_true($$ select count(*) = 2 from course_outline('7cc00000-0000-4000-8000-000000000001') $$, 'and sees that another one comes');
select pg_temp.is_true($$ select count(*) = 1 from lecture_timetable('2099-02-25', '2099-03-05') where course_id = '7cc00000-0000-4000-8000-000000000001' $$, 'the lecture is in the timetable');
select pg_temp.is_true($$ select full_name = 'Tutor Bekele' from course_teacher_names('7cc00000-0000-4000-8000-000000000001') $$, 'the tutor''s name is shown');
insert into lesson_progress (user_id, lesson_id, course_id) values (auth.uid(), '7c100000-0000-4000-8000-000000000001', '7cc00000-0000-4000-8000-000000000001');
insert into lecture_notes (lesson_id, body) values ('7c100000-0000-4000-8000-000000000001', 'my private note');
insert into submissions (assignment_id, answer) values ('7ca00000-0000-4000-8000-000000000001', 'half, third');
select pg_temp.rows_are($$ update courses set title = 'Hacked' where id = '7cc00000-0000-4000-8000-000000000001' $$, 0, 'a student cannot change the course');
select pg_temp.is_true($$ select count(*) = 1 from course_members $$, 'a student sees only their own place');
select pg_temp.login('tutor');
select pg_temp.is_true($$ select count(*) = 0 from lecture_notes $$, 'the tutor cannot read private notes');
select pg_temp.rows_are($$ update submissions set grade = 8, feedback = 'Good' where assignment_id = '7ca00000-0000-4000-8000-000000000001' $$, 1, 'the tutor marks the work');
select pg_temp.is_true($$ select grade = 8 and graded_by = auth.uid() from submissions where assignment_id = '7ca00000-0000-4000-8000-000000000001' $$, 'and the mark is kept');
select pg_temp.is_true($$ select (tutor_course_people('7cc00000-0000-4000-8000-000000000001')->0->>'done')::int = 1 $$, 'the tutor sees progress');
insert into course_announcements (course_id, title) values ('7cc00000-0000-4000-8000-000000000001', 'See you on Monday');
select pg_temp.told('stu', 'course.announcement', 1, 'students with a place get announcements');
select pg_temp.told('stu2', 'course.announcement', 0, 'nobody else does');
-- an independent teacher's marks are kept too
select pg_temp.login('stu'); insert into submissions (assignment_id, answer, grade) values ('7ca00000-0000-4000-8000-000000000003', 'done', 10);
select pg_temp.is_true($$ select grade is null from submissions where assignment_id = '7ca00000-0000-4000-8000-000000000003' $$, 'a student cannot mark themself');
select pg_temp.login('edu'); update submissions set grade = 7 where assignment_id = '7ca00000-0000-4000-8000-000000000003';
select pg_temp.is_true($$ select grade = 7 from submissions where assignment_id = '7ca00000-0000-4000-8000-000000000003' $$, 'an independent teacher''s mark is kept');

-- ---------- A parent sees and can end the place ----------
select pg_temp.login('mum');
select pg_temp.is_true($$ select jsonb_array_length(my_course_places()) = 1 and my_course_places()->0->>'status' = 'active' and my_course_places()->0->>'student' = 'Stu Bekele' $$, 'a linked parent sees the place');
select null from (select set_course_place('7cc00000-0000-4000-8000-000000000001', (select id from who where name = 'stu'), 'stopped')) x;
select pg_temp.login('stu');
select pg_temp.is_true($$ select not course_visible('7cc00000-0000-4000-8000-000000000001') and not exists (select 1 from lessons where course_id = '7cc00000-0000-4000-8000-000000000001') $$, 'the course closes for the child');
select pg_temp.refused($$ select ask_tutor_course('7cc00000-0000-4000-8000-000000000001', true) $$, 'the child asks again after a parent ended it');
select pg_temp.login('mum');
select pg_temp.is_true($$ select ask_tutor_course('7cc00000-0000-4000-8000-000000000001', true, '', (select id from who where name = 'stu')) = 'requested' $$, 'the parent asks again');
select pg_temp.login('tutor');
select null from (select set_course_place('7cc00000-0000-4000-8000-000000000001', (select id from who where name = 'stu'), 'active')) x;

-- ---------- Inviting ----------
select pg_temp.refused($$ select invite_tutor_course('7cc00000-0000-4000-8000-000000000001', gen_random_uuid()) $$, 'inviting someone who never asked for sessions');
-- stu2 is 18 or older here, so the request goes straight to the tutor (a child's waits for a parent: tutor_parent_ok_test.sql)
reset role; select pg_temp.login(null); update profiles set age_band = 'adult' where id = (select id from who where name = 'stu2'); set role authenticated;
select pg_temp.login('stu2');
select null from (select request_tutor((select id from who where name = 'tutor'), 'Maths', 'online', '', '', '', '', '', true)) x;
select pg_temp.login('tutor');
select pg_temp.refused($$ select invite_tutor_course('7cc00000-0000-4000-8000-000000000001', (select id from tutor_requests where tutor_id = auth.uid())) $$, 'inviting before accepting the request');
select null from (select set_tutor_request((select id from tutor_requests where tutor_id = auth.uid()), 'accepted')) x;
select pg_temp.is_true($$ select invite_tutor_course('7cc00000-0000-4000-8000-000000000001', (select id from tutor_requests where tutor_id = auth.uid())) = 'invited' $$, 'the tutor invites a student');
select pg_temp.refused($$ select set_course_place('7cc00000-0000-4000-8000-000000000001', (select id from who where name = 'stu2'), 'active') $$, 'the tutor accepts for the student');
select pg_temp.login('stu2');
select pg_temp.is_true($$ select not course_visible('7cc00000-0000-4000-8000-000000000001') $$, 'an invitation does not open the course');
select pg_temp.refused($$ select ask_tutor_course('7cc00000-0000-4000-8000-000000000001', false) $$, 'saying yes without the safety rules');
select pg_temp.is_true($$ select ask_tutor_course('7cc00000-0000-4000-8000-000000000001', true) = 'active' $$, 'the student says yes');
select pg_temp.is_true($$ select course_visible('7cc00000-0000-4000-8000-000000000001') $$, 'and is in');
select pg_temp.login('tutor');
select null from (select set_course_place('7cc00000-0000-4000-8000-000000000001', (select id from who where name = 'stu2'), 'removed')) x;
select pg_temp.login('stu2');
select pg_temp.is_true($$ select not course_visible('7cc00000-0000-4000-8000-000000000001') $$, 'the tutor ended the place');
select pg_temp.refused($$ select ask_tutor_course('7cc00000-0000-4000-8000-000000000001', true) $$, 'asking again after the tutor ended it');
select pg_temp.refused($$ insert into submissions (assignment_id, answer) values ('7ca00000-0000-4000-8000-000000000001', 'x') $$, 'handing in work after the place ended');

-- ---------- Pausing the tutor closes everything at once ----------
select pg_temp.login('admin');
update tutor_profiles set status = 'suspended' where user_id = (select id from who where name = 'tutor');
select pg_temp.is_true($$ select exists (select 1 from courses where id = '7cc00000-0000-4000-8000-000000000001') $$, 'the Askolar team can open the course');
select pg_temp.login('stu');
select pg_temp.is_true($$ select not course_visible('7cc00000-0000-4000-8000-000000000001') and not (my_course_places()->0->>'open')::boolean $$, 'a paused tutor''s course is closed to students');
select pg_temp.login('tutor');
select pg_temp.is_true($$ select not exists (select 1 from courses where tutor_id = auth.uid()) and jsonb_array_length(my_tutor_courses()) = 0 and not exists (select 1 from course_members) $$, 'and to the tutor');
select pg_temp.refused($$ insert into course_announcements (course_id, title) values ('7cc00000-0000-4000-8000-000000000001', 'Hi') $$, 'a paused tutor writes to students');
select pg_temp.refused($$ select save_course_v2('{"title":"Another"}', null, '[]', '[]') $$, 'a paused tutor makes a course');
select pg_temp.refused($$ select invite_tutor_course('7cc00000-0000-4000-8000-000000000001', (select id from tutor_requests where tutor_id = auth.uid())) $$, 'a paused tutor invites');
reset role; set role anon; select pg_temp.login(null);
select pg_temp.is_true($$ select jsonb_array_length(tutor_courses('tc_tutor')) = 0 and tutor_course_page('7cc00000-0000-4000-8000-000000000001') is null $$, 'and from the public pages');
reset role; set role authenticated; select pg_temp.login('admin');
update tutor_profiles set status = 'approved' where user_id = (select id from who where name = 'tutor');
select pg_temp.login('stu'); select pg_temp.is_true($$ select course_visible('7cc00000-0000-4000-8000-000000000001') $$, 'listing the tutor again opens it again');

-- ---------- Deleting ----------
select pg_temp.rows_are($$ delete from courses where id = '7cc00000-0000-4000-8000-000000000001' $$, 0, 'a student cannot delete the course');
select pg_temp.login('tutor');
select pg_temp.rows_are($$ delete from courses where id = '7cc00000-0000-4000-8000-000000000001' $$, 1, 'the tutor deletes the course');
select pg_temp.told('stu', 'tutor.course.closed', 1, 'its students are told');
reset role; select pg_temp.login(null);
select pg_temp.is_true($$ select count(*) >= 4 from audit_log where action like 'tutor.course.%' $$, 'publishing, ending and deleting are written down');
delete from auth.users where email = 'tc_tutor2@test.local';
select pg_temp.is_true($$ select not exists (select 1 from courses where id = '7cc00000-0000-4000-8000-000000000002') $$, 'a deleted tutor''s courses go with the account, and never become open to everyone');
delete from courses where id = '7cc00000-0000-4000-8000-000000000003';
delete from auth.users where email like 'tc\_%@test.local';
delete from schools where slug = 'tutor-course-school';
select 'Tutor course tests passed';
