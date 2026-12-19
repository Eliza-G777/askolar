-- =====================================================================
-- Lecture Hall: units, timed lecture release, courses for some sections, private notes, questions and answers,
-- announcements, and saving a course only by its own teachers. Runs after live_test.sql (same database).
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

-- People: school 1 has teacher (22…), another teacher (55…), students abebe (33…) and sara (44…).
-- A second school with its own teacher and student.
insert into schools (id, slug, name, status) values ('1ec00000-0000-4000-8000-000000000002', 'lecture-school-b', 'Lecture School B', 'active') on conflict do nothing;
insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data) values
  ('1ec11111-1111-4111-8111-111111111111', 'ltb@test.local', '{"username":"ltb","full_name":"Lecture Teacher B"}', '{"brana":true}'),
  ('1ec22222-2222-4222-8222-222222222222', 'lsb@test.local', '{"username":"lsb","full_name":"Lecture Student B"}', '{"brana":true}')
on conflict do nothing;
update profiles set role = 'teacher', school_id = '1ec00000-0000-4000-8000-000000000002' where id = '1ec11111-1111-4111-8111-111111111111';
update profiles set role = 'student', school_id = '1ec00000-0000-4000-8000-000000000002' where id = '1ec22222-2222-4222-8222-222222222222';
update profiles set full_name = 'Abebe Kebede' where id = '33333333-3333-4333-8333-333333333333';
-- a section 9L with only sara in it
insert into school_sections (id, school_id, grade, name) values ('1ec5ec00-0000-4000-8000-000000000001', default_school(), 'Grade 9', '9L') on conflict do nothing;
delete from section_members where user_id = '44444444-4444-4444-8444-444444444444';
insert into section_members (section_id, user_id) values ('1ec5ec00-0000-4000-8000-000000000001', '44444444-4444-4444-8444-444444444444');
insert into school_terms (id, school_id, name, starts_on, ends_on) values ('1ec7e000-0000-4000-8000-000000000001', default_school(), 'Lecture term', current_date - 10, current_date + 80) on conflict do nothing;

-- ---------- The teacher builds a lecture course ----------
set role authenticated;
select pg_temp.login('22222222-2222-4222-8222-222222222222');
select null from save_course_v2(
  '{"id":"1ecc0000-0000-4000-8000-000000000001","title":"Mechanics","code":"phys 101","subject_id":"physics","published":true,"instructor_id":"22222222-2222-4222-8222-222222222222",
    "term_id":"1ec7e000-0000-4000-8000-000000000001","meets":"Mon and Wed, 10:00-11:30, Room 4","syllabus":{"objectives":"Describe motion","grading":"Exams 60%, labs 40%"}}',
  '[{"id":"1ecd0000-0000-4000-8000-000000000001","title":"Week 1: Motion"},{"id":"1ecd0000-0000-4000-8000-000000000002","title":"Week 2: Forces"}]',
  '[{"id":"1ec10000-0000-4000-8000-000000000001","title":"Speed and velocity","kind":"lecture","unit_id":"1ecd0000-0000-4000-8000-000000000001","slides_url":"https://example.org/slides","takeaways":"v = d/t"},
    {"id":"1ec10000-0000-4000-8000-000000000002","title":"Newton''s laws","kind":"lecture","unit_id":"1ecd0000-0000-4000-8000-000000000002","release_at":"2099-01-01T08:00:00Z","scheduled_at":"2099-01-01T08:00:00Z"}]',
  '[]', null);
select pg_temp.is_true($$ select code = 'PHYS 101' and meets <> '' and syllabus->>'grading' like 'Exams%' from courses where id = '1ecc0000-0000-4000-8000-000000000001' $$, 'the course keeps its code, times and syllabus');
select pg_temp.count_is($$ select 1 from course_units where course_id = '1ecc0000-0000-4000-8000-000000000001' $$, 2, 'two units');
select pg_temp.count_is($$ select 1 from lessons where course_id = '1ecc0000-0000-4000-8000-000000000001' $$, 2, 'the teacher sees both lectures, even the one not released yet');
select pg_temp.refused($$ select save_course_v2('{"id":"1ecc0000-0000-4000-8000-000000000002","title":"Bad","instructor_id":"1ec11111-1111-4111-8111-111111111111"}', null, '[]', '[]') $$, 'another school''s teacher as instructor');
select pg_temp.refused($$ update lessons set slides_url = 'javascript:alert(1)' where id = '1ec10000-0000-4000-8000-000000000001' $$, 'slides that are not an https link');

-- the older save_course keeps units and lecture fields
select null from save_course('{"id":"1ecc0000-0000-4000-8000-000000000001","title":"Mechanics","subject_id":"physics","published":true}',
  '[{"id":"1ec10000-0000-4000-8000-000000000001","title":"Speed and velocity"},{"id":"1ec10000-0000-4000-8000-000000000002","title":"Newton''s laws"}]', '[]');
select pg_temp.is_true($$ select unit_id is not null and kind = 'lecture' and slides_url <> '' from lessons where id = '1ec10000-0000-4000-8000-000000000001' $$, 'save_course leaves the lecture fields as they were');
select pg_temp.is_true($$ select code = 'PHYS 101' from courses where id = '1ecc0000-0000-4000-8000-000000000001' $$, 'and the course code');

-- ---------- Students ----------
select pg_temp.login('33333333-3333-4333-8333-333333333333');   -- abebe, school 1
select pg_temp.count_is($$ select 1 from lessons where course_id = '1ecc0000-0000-4000-8000-000000000001' $$, 1, 'a student sees only the released lecture');
select pg_temp.is_true($$ select not lesson_open('1ec10000-0000-4000-8000-000000000002') $$, 'the future lecture is closed');
select pg_temp.is_true($$ select count(*) = 2 and count(*) filter (where open) = 1 from course_outline('1ecc0000-0000-4000-8000-000000000001') $$, 'the outline lists both lectures, one of them locked');
select pg_temp.count_is($$ select 1 from lecture_timetable('2098-12-31', '2099-01-02') where lesson_id = '1ec10000-0000-4000-8000-000000000002' and not open $$, 1, 'the timetable shows the coming lecture, locked');
select pg_temp.count_is($$ select 1 from lecture_timetable('2098-01-01', '2099-12-31') $$, 0, 'the timetable refuses very long ranges');
select pg_temp.refused($$ insert into lesson_progress (user_id, lesson_id, course_id) values (auth.uid(), '1ec10000-0000-4000-8000-000000000002', '1ecc0000-0000-4000-8000-000000000001') $$, 'finishing a lecture before it opens');
insert into lesson_progress (user_id, lesson_id, course_id) values (auth.uid(), '1ec10000-0000-4000-8000-000000000001', '1ecc0000-0000-4000-8000-000000000001');
select pg_temp.count_is($$ select 1 from course_units where course_id = '1ecc0000-0000-4000-8000-000000000001' $$, 2, 'students see the units');
select pg_temp.is_true($$ select count(*) = 1 from course_teacher_names('1ecc0000-0000-4000-8000-000000000001') $$, 'students see the instructor''s name');
select pg_temp.refused($$ select save_course_v2('{"id":"1ecc0000-0000-4000-8000-000000000001","title":"Hacked"}', null, '[]', '[]') $$, 'a student saves the course');
select pg_temp.refused($$ insert into course_units (course_id, title) values ('1ecc0000-0000-4000-8000-000000000001', 'Mine') $$, 'a student adds a unit');

-- private notes
insert into lecture_notes (lesson_id, body) values ('1ec10000-0000-4000-8000-000000000001', 'speed has no direction');
select pg_temp.refused($$ insert into lecture_notes (lesson_id, body) values ('1ec10000-0000-4000-8000-000000000002', 'early') $$, 'notes on a lecture that is not open');

-- questions
insert into lecture_questions (id, lesson_id, course_id, body, answer, pinned) values
  ('1ecf0000-0000-4000-8000-000000000001', '1ec10000-0000-4000-8000-000000000001', '1ecc0000-0000-4000-8000-000000000002', 'Is speed a vector?', 'I answer myself', true);
select pg_temp.is_true($$ select answer = '' and not pinned and course_id = '1ecc0000-0000-4000-8000-000000000001' from lecture_questions where id = '1ecf0000-0000-4000-8000-000000000001' $$, 'a student cannot answer or pin, and the course comes from the lecture');
select pg_temp.refused($$ insert into lecture_questions (lesson_id, course_id, body) values ('1ec10000-0000-4000-8000-000000000002', '1ecc0000-0000-4000-8000-000000000001', 'too early') $$, 'asking under a lecture that is not open');

select pg_temp.login('44444444-4444-4444-8444-444444444444');   -- sara, school 1
select pg_temp.count_is($$ select 1 from lecture_notes $$, 0, 'notes are private');
select pg_temp.is_true($$ select author_name = 'Abebe K.' and not mine from lecture_qa('1ec10000-0000-4000-8000-000000000001') $$, 'students see a first name and initial');
insert into lecture_question_votes (question_id) values ('1ecf0000-0000-4000-8000-000000000001');
select pg_temp.is_true($$ select votes = 1 and voted from lecture_qa('1ec10000-0000-4000-8000-000000000001') $$, 'I have this question too');
select pg_temp.count_is($$ select 1 from lecture_questions where id = '1ecf0000-0000-4000-8000-000000000001' and body = 'x' $$, 0, 'setup');
update lecture_questions set body = 'changed by sara' where id = '1ecf0000-0000-4000-8000-000000000001';
select pg_temp.is_true($$ select body = 'Is speed a vector?' from lecture_questions where id = '1ecf0000-0000-4000-8000-000000000001' $$, 'a student cannot change someone else''s question');

select pg_temp.login('1ec22222-2222-4222-8222-222222222222');   -- a student of the other school
select pg_temp.count_is($$ select 1 from courses where id = '1ecc0000-0000-4000-8000-000000000001' $$, 0, 'another school''s student does not see the course');
select pg_temp.count_is($$ select 1 from lecture_qa('1ec10000-0000-4000-8000-000000000001') $$, 0, 'nor its questions');
select pg_temp.count_is($$ select 1 from course_teacher_names('1ecc0000-0000-4000-8000-000000000001') $$, 0, 'nor its teachers');
select pg_temp.count_is($$ select 1 from course_outline('1ecc0000-0000-4000-8000-000000000001') $$, 0, 'nor its outline');
select pg_temp.count_is($$ select 1 from lecture_timetable('2098-12-31', '2099-01-02') $$, 0, 'nor its timetable');
select pg_temp.refused($$ insert into lecture_questions (lesson_id, course_id, body) values ('1ec10000-0000-4000-8000-000000000001', '1ecc0000-0000-4000-8000-000000000001', 'hi') $$, 'another school''s student asks');

-- ---------- Another school's teacher cannot change the course (the old save_course allowed it) ----------
select pg_temp.login('1ec11111-1111-4111-8111-111111111111');
select pg_temp.refused($$ select save_course('{"id":"1ecc0000-0000-4000-8000-000000000001","title":"Taken over"}', '[]', '[]') $$, 'another school''s teacher saves the course');
select null from save_course_v2('{"id":"1ecc0000-0000-4000-8000-0000000000b1","title":"School B course","published":true}', null,
  '[{"id":"1ecb0000-0000-4000-8000-000000000001","title":"B lesson"}]', '[]');
select pg_temp.refused($$ select save_course_v2('{"id":"1ecc0000-0000-4000-8000-0000000000b1","title":"School B course"}', null, '[{"id":"1ec10000-0000-4000-8000-000000000001","title":"Stolen"}]', '[]') $$, 'moving a lesson in from another course');
select pg_temp.refused($$ select save_course_v2('{"id":"1ecc0000-0000-4000-8000-0000000000b1","title":"School B course"}', '[{"id":"1ecd0000-0000-4000-8000-000000000001","title":"Stolen unit"}]', '[]', '[]') $$, 'taking a unit from another course');
select pg_temp.refused($$ select save_course_v2('{"id":"1ecc0000-0000-4000-8000-0000000000b1","title":"School B course"}', null, '[]', '[]', '["1ec5ec00-0000-4000-8000-000000000001"]') $$, 'another school''s section');

-- ---------- The teacher answers, announces, and limits the course to section 9L ----------
select pg_temp.login('22222222-2222-4222-8222-222222222222');
update lecture_questions set answer = 'No: speed has no direction; velocity does.', pinned = true where id = '1ecf0000-0000-4000-8000-000000000001';
select pg_temp.is_true($$ select q.answered_by = auth.uid() and q.answered_at is not null and a.author_name = 'Abebe Kebede' from lecture_questions q, lecture_qa(q.lesson_id) a where q.id = '1ecf0000-0000-4000-8000-000000000001' and a.id = q.id $$, 'the teacher answers and sees the full name');
reset role;
select pg_temp.count_is($$ select 1 from notifications where user_id = '33333333-3333-4333-8333-333333333333' and kind = 'lecture.answer' $$, 1, 'the student hears that the question was answered');
set role authenticated; select pg_temp.login('22222222-2222-4222-8222-222222222222');
insert into course_announcements (course_id, title, body) values ('1ecc0000-0000-4000-8000-000000000001', 'Quiz on Monday', 'Bring a calculator.');
reset role;
select pg_temp.count_is($$ select 1 from notifications where kind = 'course.announcement' and user_id in ('33333333-3333-4333-8333-333333333333', '44444444-4444-4444-8444-444444444444') $$, 2, 'both students of the school hear the announcement');
select pg_temp.count_is($$ select 1 from notifications where kind = 'course.announcement' and user_id = '1ec22222-2222-4222-8222-222222222222' $$, 0, 'the other school does not');
set role authenticated; select pg_temp.login('22222222-2222-4222-8222-222222222222');
select null from save_course_v2('{"id":"1ecc0000-0000-4000-8000-000000000001","title":"Mechanics","subject_id":"physics","published":true}', null,
  '[{"id":"1ec10000-0000-4000-8000-000000000001","title":"Speed and velocity"},{"id":"1ec10000-0000-4000-8000-000000000002","title":"Newton''s laws"}]', '[]',
  '["1ec5ec00-0000-4000-8000-000000000001"]');
select pg_temp.login('33333333-3333-4333-8333-333333333333');   -- abebe is not in 9L
select pg_temp.count_is($$ select 1 from courses where id = '1ecc0000-0000-4000-8000-000000000001' $$, 0, 'a course for section 9L is hidden from students outside it');
select pg_temp.count_is($$ select 1 from course_announcements where course_id = '1ecc0000-0000-4000-8000-000000000001' $$, 0, 'and its announcements');
select pg_temp.login('44444444-4444-4444-8444-444444444444');   -- sara is in 9L
select pg_temp.count_is($$ select 1 from courses where id = '1ecc0000-0000-4000-8000-000000000001' $$, 1, 'a student of 9L sees it');
select pg_temp.login('55555555-5555-4555-8555-555555555555');   -- another teacher of the school
select pg_temp.count_is($$ select 1 from courses where id = '1ecc0000-0000-4000-8000-000000000001' $$, 1, 'the school''s other teachers see it');

-- ---------- Clean up ----------
reset role;
delete from courses where id in ('1ecc0000-0000-4000-8000-000000000001', '1ecc0000-0000-4000-8000-0000000000b1');
delete from notifications where kind in ('course.announcement', 'lecture.answer');
delete from section_members where section_id = '1ec5ec00-0000-4000-8000-000000000001';
delete from school_sections where id = '1ec5ec00-0000-4000-8000-000000000001';
delete from school_terms where id = '1ec7e000-0000-4000-8000-000000000001';
delete from auth.users where id in ('1ec11111-1111-4111-8111-111111111111', '1ec22222-2222-4222-8222-222222222222');
delete from profiles where id in ('1ec11111-1111-4111-8111-111111111111', '1ec22222-2222-4222-8222-222222222222');
delete from schools where id = '1ec00000-0000-4000-8000-000000000002';
select 'Lecture hall tests passed';
