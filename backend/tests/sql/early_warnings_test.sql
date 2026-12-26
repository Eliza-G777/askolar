-- Early warnings: the three signals and their edges, and who may ask. A teacher gets their own students only, a
-- school's admins their school; students, parents, visitors and other schools get nothing. Everything is rolled back.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '{"role":"anon"}' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false); select null::void;
$$;
create or replace function pg_temp.yes(v boolean, label text) returns void language plpgsql as $$
begin if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;
create or replace function pg_temp.refused(q text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then return; end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
create or replace function pg_temp.uid(u text) returns uuid language sql security definer as $$ select id from public.profiles where username = u $$;
-- one student's row in an answer (null when they are not listed), and the names listed
create or replace function pg_temp.row_of(w jsonb, u text) returns jsonb language sql as $$
  select x from jsonb_array_elements(w -> 'students') x where x ->> 'user_id' = pg_temp.uid(u)::text
$$;
create or replace function pg_temp.listed(w jsonb) returns text language sql security definer as $$
  select coalesce(string_agg(p.username, ',' order by p.username), '') from jsonb_array_elements(w -> 'students') x join public.profiles p on p.id::text = x ->> 'user_id'
$$;

begin;
insert into schools (id, slug, name, status) values
  ('e0000000-0000-4000-8000-00000000000a', 'ew-school-a', 'EW School A', 'active'),
  ('e0000000-0000-4000-8000-00000000000b', 'ew-school-b', 'EW School B', 'active');
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', 'EW ' || upper(substr(n, 4))), '{"brana":true}'
from unnest(array['ew_admin_a', 'ew_t1', 'ew_t2', 'ew_tb', 'ew_admin_b', 'ew_edu', 'ew_parent', 'ew_team',
  'ew_s1', 'ew_s2', 'ew_s3', 'ew_s4', 'ew_s5', 'ew_s6', 'ew_s7', 'ew_s8', 'ew_sb']) n;
set session_replication_role = replica;
update profiles set role = 'teacher', school_id = 'e0000000-0000-4000-8000-00000000000a' where username in ('ew_admin_a', 'ew_t1', 'ew_t2');
update profiles set role = 'teacher', school_id = 'e0000000-0000-4000-8000-00000000000b' where username in ('ew_tb', 'ew_admin_b');
update profiles set role = 'educator', independent = true, school_id = null where username = 'ew_edu';
update profiles set role = 'parent', independent = true, school_id = null where username = 'ew_parent';
update profiles set role = 'admin', school_id = null where username = 'ew_team';
update profiles set role = 'student', school_id = 'e0000000-0000-4000-8000-00000000000a', grade = 'Grade 9', created_at = now() - interval '300 days'
  where username in ('ew_s1', 'ew_s2', 'ew_s3', 'ew_s4', 'ew_s5', 'ew_s6', 'ew_s7', 'ew_s8');
update profiles set role = 'student', school_id = 'e0000000-0000-4000-8000-00000000000b', created_at = now() - interval '300 days' where username = 'ew_sb';
update profiles set created_at = now() - interval '1 day' where username = 'ew_s8';   -- joined yesterday: older work is not theirs to miss
insert into memberships (user_id, school_id, role, source, status) values
  (pg_temp.uid('ew_admin_a'), 'e0000000-0000-4000-8000-00000000000a', 'school_admin', 'manual', 'active'),
  (pg_temp.uid('ew_admin_b'), 'e0000000-0000-4000-8000-00000000000b', 'school_admin', 'manual', 'active'),
  (pg_temp.uid('ew_s2'), 'e0000000-0000-4000-8000-00000000000a', 'school_admin', 'manual', 'active');   -- a stray one: still a student
insert into guardianships (guardian_id, student_id, relation, status) values (pg_temp.uid('ew_parent'), pg_temp.uid('ew_s1'), 'parent', 'active');

-- sections: X (homeroom t2) has s4 and s5; Y has the rest
insert into school_sections (id, school_id, grade, name, homeroom_teacher) values
  ('e5000000-0000-4000-8000-000000000001', 'e0000000-0000-4000-8000-00000000000a', 'Grade 9', '9X', pg_temp.uid('ew_t2')),
  ('e5000000-0000-4000-8000-000000000002', 'e0000000-0000-4000-8000-00000000000a', 'Grade 9', '9Y', null);
insert into section_members (section_id, user_id)
select case when u in ('ew_s4', 'ew_s5') then 'e5000000-0000-4000-8000-000000000001'::uuid else 'e5000000-0000-4000-8000-000000000002'::uuid end, pg_temp.uid(u)
from unnest(array['ew_s1', 'ew_s2', 'ew_s3', 'ew_s4', 'ew_s5', 'ew_s6', 'ew_s7', 'ew_s8']) u;

-- attendance: n days ago, one letter a day (p present, l late, a absent, e excused)
create temp table days on commit drop as select * from (values
  ('ew_s1', 1, 'p'), ('ew_s1', 2, 'p'), ('ew_s1', 3, 'p'), ('ew_s1', 4, 'a'), ('ew_s1', 5, 'a'),                             -- 3 of 5 = 60%
  ('ew_s2', 1, 'p'), ('ew_s2', 2, 'p'), ('ew_s2', 3, 'p'), ('ew_s2', 4, 'p'), ('ew_s2', 5, 'p'), ('ew_s2', 6, 'p'), ('ew_s2', 7, 'p'), ('ew_s2', 8, 'l'), ('ew_s2', 9, 'a'), ('ew_s2', 10, 'e'),  -- 8 of 10 = 80%: not low
  ('ew_s3', 1, 'p'), ('ew_s3', 2, 'p'), ('ew_s3', 3, 'p'), ('ew_s3', 4, 'e'), ('ew_s3', 5, 'e'),                             -- an excused day is not attended: 60%
  ('ew_s5', 1, 'p'), ('ew_s5', 2, 'p'), ('ew_s5', 3, 'p'), ('ew_s5', 4, 'p'), ('ew_s5', 5, 'p'), ('ew_s5', 30, 'a'), ('ew_s5', 31, 'a'), ('ew_s5', 32, 'a'),  -- absences older than the window
  ('ew_s6', 1, 'a'), ('ew_s6', 2, 'a'), ('ew_s6', 3, 'a'), ('ew_s6', 4, 'a'),                                                -- only 4 days: too few to say
  ('ew_s7', 1, 'a'), ('ew_s7', 2, 'a'), ('ew_s7', 3, 'a'), ('ew_s7', 4, 'a'), ('ew_s7', 5, 'a')) t(u, ago, mark);
insert into attendance (section_id, user_id, day, status)
select m.section_id, m.user_id, current_date - d.ago, case d.mark when 'p' then 'present' when 'l' then 'late' when 'a' then 'absent' else 'excused' end
from days d join section_members m on m.user_id = pg_temp.uid(d.u);

-- classes: C1 of t1 (s1 s2 s3 s6), C3 of t2 (s4 s5), and the independent teacher's (s7)
insert into classes (id, name, code, owner_id, school_id) values
  ('ec000000-0000-4000-8000-000000000001', 'EW C1', 'EWC1AA', pg_temp.uid('ew_t1'), 'e0000000-0000-4000-8000-00000000000a'),
  ('ec000000-0000-4000-8000-000000000003', 'EW C3', 'EWC3AA', pg_temp.uid('ew_t2'), 'e0000000-0000-4000-8000-00000000000a'),
  ('ec000000-0000-4000-8000-000000000009', 'EW private', 'EWC9AA', pg_temp.uid('ew_edu'), null);
insert into class_members (class_id, user_id, role)
select c::uuid, pg_temp.uid(u), 'student' from (values ('ec000000-0000-4000-8000-000000000001', 'ew_s1'), ('ec000000-0000-4000-8000-000000000001', 'ew_s2'),
  ('ec000000-0000-4000-8000-000000000001', 'ew_s3'), ('ec000000-0000-4000-8000-000000000001', 'ew_s6'), ('ec000000-0000-4000-8000-000000000003', 'ew_s4'),
  ('ec000000-0000-4000-8000-000000000003', 'ew_s5'), ('ec000000-0000-4000-8000-000000000009', 'ew_s7')) t(c, u);

-- hand-ins: course K of school A (two past, one due today, one later, one unpublished, one very old), and the independent teacher's own course E
insert into courses (id, title, school_id, created_by, published) values
  ('e1000000-0000-4000-8000-000000000001', 'EW Course K', 'e0000000-0000-4000-8000-00000000000a', pg_temp.uid('ew_t1'), true),
  ('e1000000-0000-4000-8000-000000000002', 'EW Course M', 'e0000000-0000-4000-8000-00000000000a', pg_temp.uid('ew_t1'), true),
  ('e1000000-0000-4000-8000-000000000003', 'EW Course E', null, pg_temp.uid('ew_edu'), true);
insert into assignments (id, course_id, title, due_date, points, published) values
  ('a1000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', 'Past one', current_date - 10, 10, true),
  ('a1000000-0000-4000-8000-000000000002', 'e1000000-0000-4000-8000-000000000001', 'Past two', current_date - 3, 10, true),
  ('a1000000-0000-4000-8000-000000000003', 'e1000000-0000-4000-8000-000000000001', 'Due today', current_date, 10, true),
  ('a1000000-0000-4000-8000-000000000004', 'e1000000-0000-4000-8000-000000000001', 'Due later', current_date + 5, 10, true),
  ('a1000000-0000-4000-8000-000000000005', 'e1000000-0000-4000-8000-000000000001', 'Not published', current_date - 5, 10, false),
  ('a1000000-0000-4000-8000-000000000006', 'e1000000-0000-4000-8000-000000000001', 'Last year', current_date - 200, 10, true),
  ('a1000000-0000-4000-8000-000000000011', 'e1000000-0000-4000-8000-000000000002', 'Marked A', null, 10, true),
  ('a1000000-0000-4000-8000-000000000012', 'e1000000-0000-4000-8000-000000000002', 'Marked B', null, 10, true),
  ('a1000000-0000-4000-8000-000000000013', 'e1000000-0000-4000-8000-000000000002', 'Marked C', null, 10, true),
  ('a1000000-0000-4000-8000-000000000021', 'e1000000-0000-4000-8000-000000000003', 'Private one', current_date - 6, 10, true),
  ('a1000000-0000-4000-8000-000000000022', 'e1000000-0000-4000-8000-000000000003', 'Private two', current_date - 4, 10, true);
insert into lessons (id, course_id, position, title) values ('1e000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000003', 1, 'Private lesson');
insert into lesson_progress (user_id, lesson_id, course_id) values (pg_temp.uid('ew_s7'), '1e000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000003');
insert into submissions (assignment_id, user_id, answer, submitted_at)
select a::uuid, pg_temp.uid(u), 'x', now() - interval '2 days' from (values ('a1000000-0000-4000-8000-000000000001', 'ew_s2'),
  ('a1000000-0000-4000-8000-000000000001', 'ew_s3'), ('a1000000-0000-4000-8000-000000000002', 'ew_s3'), ('a1000000-0000-4000-8000-000000000001', 'ew_s5'),
  ('a1000000-0000-4000-8000-000000000002', 'ew_s5'), ('a1000000-0000-4000-8000-000000000001', 'ew_s6'), ('a1000000-0000-4000-8000-000000000002', 'ew_s6')) t(a, u);
-- s6: three marked hand-ins at 40% (10, 8 and 6 days ago)
insert into submissions (assignment_id, user_id, answer, submitted_at, grade, graded_at)
select a::uuid, pg_temp.uid('ew_s6'), 'x', now() - interval '12 days', 4, now() - (d || ' days')::interval
from (values ('a1000000-0000-4000-8000-000000000011', 10), ('a1000000-0000-4000-8000-000000000012', 8), ('a1000000-0000-4000-8000-000000000013', 6)) t(a, d);
-- ... after two exams at 90% (the best try counts: a later bad try of the first one changes nothing)
insert into exams (id, title, school_id, created_by) values
  ('ee000000-0000-4000-8000-000000000001', 'EW exam 1', 'e0000000-0000-4000-8000-00000000000a', pg_temp.uid('ew_t1')),
  ('ee000000-0000-4000-8000-000000000002', 'EW exam 2', 'e0000000-0000-4000-8000-00000000000a', pg_temp.uid('ew_t1'));
insert into attempts (exam_id, user_id, percent, submitted_at) values
  ('ee000000-0000-4000-8000-000000000001', pg_temp.uid('ew_s6'), 90, now() - interval '60 days'),
  ('ee000000-0000-4000-8000-000000000002', pg_temp.uid('ew_s6'), 90, now() - interval '50 days'),
  ('ee000000-0000-4000-8000-000000000001', pg_temp.uid('ew_s6'), 30, now() - interval '2 days');

-- gradebook: s4 falls 80 to 60, s5 falls 80 to 66 (14 points: not clearly), s1 falls exactly 15 with only two earlier
-- marks, s2 has too few marks (and an unpublished zero), s3's good marks are too old to compare with
create temp table marks on commit drop as select * from (values
  ('ew_s4', 'ec000000-0000-4000-8000-000000000003', 60, 80), ('ew_s4', 'ec000000-0000-4000-8000-000000000003', 50, 80), ('ew_s4', 'ec000000-0000-4000-8000-000000000003', 40, 80),
  ('ew_s4', 'ec000000-0000-4000-8000-000000000003', 30, 60), ('ew_s4', 'ec000000-0000-4000-8000-000000000003', 20, 60), ('ew_s4', 'ec000000-0000-4000-8000-000000000003', 10, 60),
  ('ew_s5', 'ec000000-0000-4000-8000-000000000003', 60, 80), ('ew_s5', 'ec000000-0000-4000-8000-000000000003', 50, 80), ('ew_s5', 'ec000000-0000-4000-8000-000000000003', 40, 80),
  ('ew_s5', 'ec000000-0000-4000-8000-000000000003', 30, 66), ('ew_s5', 'ec000000-0000-4000-8000-000000000003', 20, 66), ('ew_s5', 'ec000000-0000-4000-8000-000000000003', 10, 66),
  ('ew_s1', 'ec000000-0000-4000-8000-000000000001', 50, 90), ('ew_s1', 'ec000000-0000-4000-8000-000000000001', 40, 90),
  ('ew_s1', 'ec000000-0000-4000-8000-000000000001', 30, 75), ('ew_s1', 'ec000000-0000-4000-8000-000000000001', 20, 75), ('ew_s1', 'ec000000-0000-4000-8000-000000000001', 10, 75),
  ('ew_s2', 'ec000000-0000-4000-8000-000000000001', 40, 90), ('ew_s2', 'ec000000-0000-4000-8000-000000000001', 30, 40), ('ew_s2', 'ec000000-0000-4000-8000-000000000001', 20, 40), ('ew_s2', 'ec000000-0000-4000-8000-000000000001', 10, 40),
  ('ew_s3', 'ec000000-0000-4000-8000-000000000001', 200, 90), ('ew_s3', 'ec000000-0000-4000-8000-000000000001', 190, 90), ('ew_s3', 'ec000000-0000-4000-8000-000000000001', 180, 90),
  ('ew_s3', 'ec000000-0000-4000-8000-000000000001', 20, 50), ('ew_s3', 'ec000000-0000-4000-8000-000000000001', 10, 50)) t(u, class_id, ago, score);
create temp table marked on commit drop as select gen_random_uuid() as id, m.* from marks m;
insert into assessments (id, class_id, title, max_points, due_on, published) select id, class_id::uuid, 'Test', 100, current_date - ago, true from marked;
insert into assessment_scores (assessment_id, user_id, score) select id, pg_temp.uid(u), score from marked;
insert into assessments (id, class_id, title, max_points, due_on, published) values ('a5000000-0000-4000-8000-0000000000ff', 'ec000000-0000-4000-8000-000000000001', 'Draft', 100, current_date - 1, false);
insert into assessment_scores (assessment_id, user_id, score) values ('a5000000-0000-4000-8000-0000000000ff', pg_temp.uid('ew_s2'), 0);
set session_replication_role = origin;

-- ---------- Who may not ask ----------
set role anon;
select pg_temp.login(null);
select pg_temp.refused($q$select early_warnings()$q$, 'a visitor asks');
select pg_temp.refused($q$select early_warnings('e0000000-0000-4000-8000-00000000000a')$q$, 'a visitor asks about a school');
set role authenticated;
select pg_temp.login('ew_s1');
select pg_temp.refused($q$select early_warnings()$q$, 'a student asks');
select pg_temp.refused($q$select early_warnings('e0000000-0000-4000-8000-00000000000a')$q$, 'a student asks about their school');
select pg_temp.login('ew_s2');
select pg_temp.refused($q$select early_warnings('e0000000-0000-4000-8000-00000000000a')$q$, 'a student with a stray admin membership asks');
select pg_temp.login('ew_parent');
select pg_temp.refused($q$select early_warnings()$q$, 'a parent asks');
select pg_temp.refused($q$select early_warnings('e0000000-0000-4000-8000-00000000000a')$q$, 'a parent asks about the school');
select pg_temp.login('ew_t1');
select pg_temp.refused($q$select early_warnings('e0000000-0000-4000-8000-00000000000a')$q$, 'a teacher who is not an admin asks for the whole school');
select pg_temp.login('ew_admin_b');
select pg_temp.refused($q$select early_warnings('e0000000-0000-4000-8000-00000000000a')$q$, 'another school''s admin asks');
select pg_temp.login('ew_tb');
select pg_temp.refused($q$select early_warnings('e0000000-0000-4000-8000-00000000000a')$q$, 'another school''s teacher asks');
select pg_temp.login('ew_edu');
select pg_temp.refused($q$select early_warnings('e0000000-0000-4000-8000-00000000000a')$q$, 'an independent teacher asks about a school');

-- ---------- The school: every signal and its edges ----------
select pg_temp.login('ew_admin_a');
select null from set_config('ew.school', early_warnings('e0000000-0000-4000-8000-00000000000a')::text, false);
select pg_temp.yes((current_setting('ew.school')::jsonb ->> 'checked')::int = 8, 'all eight students of the school are checked');
select pg_temp.yes(pg_temp.listed(current_setting('ew.school')::jsonb) = 'ew_s1,ew_s3,ew_s4,ew_s6,ew_s7', 'who is listed: ' || pg_temp.listed(current_setting('ew.school')::jsonb));
select pg_temp.yes(current_setting('ew.school')::jsonb -> 'students' -> 0 ->> 'full_name' = 'EW S1', 'the one with the most signals comes first');
select pg_temp.yes(pg_temp.row_of(current_setting('ew.school')::jsonb, 'ew_s1') -> 'attendance' = '{"percent": 60, "there": 3, "marked": 5}'::jsonb, 's1 attendance');
select pg_temp.yes(pg_temp.row_of(current_setting('ew.school')::jsonb, 'ew_s1') -> 'missing' = '{"count": 2, "titles": ["Past two", "Past one"]}'::jsonb, 's1 missing work: not today, later, unpublished or last year');
select pg_temp.yes(pg_temp.row_of(current_setting('ew.school')::jsonb, 'ew_s1') -> 'marks' = '{"recent": 75, "before": 90}'::jsonb, 's1 falls by exactly 15 points');
select pg_temp.yes(pg_temp.row_of(current_setting('ew.school')::jsonb, 'ew_s1') ->> 'section' = '9Y' and pg_temp.row_of(current_setting('ew.school')::jsonb, 'ew_s1') ->> 'grade' = 'Grade 9', 'section and grade');
select pg_temp.yes(pg_temp.row_of(current_setting('ew.school')::jsonb, 'ew_s3') -> 'attendance' ->> 'percent' = '60', 'an excused day counts as not attended');
select pg_temp.yes(pg_temp.row_of(current_setting('ew.school')::jsonb, 'ew_s3') -> 'missing' = 'null'::jsonb and pg_temp.row_of(current_setting('ew.school')::jsonb, 'ew_s3') -> 'marks' = 'null'::jsonb, 's3: nothing else, old marks do not count');
select pg_temp.yes(pg_temp.row_of(current_setting('ew.school')::jsonb, 'ew_s4') -> 'marks' = '{"recent": 60, "before": 80}'::jsonb, 's4 marks fall');
select pg_temp.yes(pg_temp.row_of(current_setting('ew.school')::jsonb, 'ew_s4') -> 'missing' ->> 'count' = '2', 's4 missing work');
select pg_temp.yes(pg_temp.row_of(current_setting('ew.school')::jsonb, 'ew_s6') -> 'marks' = '{"recent": 40, "before": 90}'::jsonb, 'exams (best try) and marked hand-ins count as marks');
select pg_temp.yes(pg_temp.row_of(current_setting('ew.school')::jsonb, 'ew_s6') -> 'attendance' = 'null'::jsonb, 'four days are too few for attendance');
select pg_temp.yes(position('Private' in current_setting('ew.school')) = 0, 'work of a course outside the school is not the school''s');

-- ---------- A teacher: their own students only ----------
select pg_temp.login('ew_t1');
select null from set_config('ew.t1', early_warnings()::text, false);
select pg_temp.yes((current_setting('ew.t1')::jsonb ->> 'checked')::int = 4 and pg_temp.listed(current_setting('ew.t1')::jsonb) = 'ew_s1,ew_s3,ew_s6', 'a teacher sees their classes: ' || pg_temp.listed(current_setting('ew.t1')::jsonb));
select pg_temp.login('ew_t2');
select null from set_config('ew.t2', early_warnings()::text, false);
select pg_temp.yes((current_setting('ew.t2')::jsonb ->> 'checked')::int = 2 and pg_temp.listed(current_setting('ew.t2')::jsonb) = 'ew_s4', 'a homeroom teacher sees their section: ' || pg_temp.listed(current_setting('ew.t2')::jsonb));
select pg_temp.login('ew_admin_a');
select pg_temp.yes(early_warnings()::jsonb ->> 'checked' = '0', 'an admin who teaches no one has no students of their own');
select pg_temp.login('ew_tb');
select pg_temp.yes(early_warnings() = '{"checked": 0, "students": []}'::jsonb, 'another school''s teacher sees nobody of this school');
select pg_temp.login('ew_admin_b');
select pg_temp.yes(early_warnings('e0000000-0000-4000-8000-00000000000b') = '{"checked": 1, "students": []}'::jsonb, 'the other school sees its own only');

-- an independent teacher: their class's student, their own course's work; never the school's attendance or work
select pg_temp.login('ew_edu');
select null from set_config('ew.edu', early_warnings()::text, false);
select pg_temp.yes((current_setting('ew.edu')::jsonb ->> 'checked')::int = 1 and pg_temp.listed(current_setting('ew.edu')::jsonb) = 'ew_s7', 'the independent teacher sees their student');
select pg_temp.yes(pg_temp.row_of(current_setting('ew.edu')::jsonb, 'ew_s7') -> 'attendance' = 'null'::jsonb and pg_temp.row_of(current_setting('ew.edu')::jsonb, 'ew_s7') -> 'section' = 'null'::jsonb, 'no school attendance or section for them');
select pg_temp.yes(pg_temp.row_of(current_setting('ew.edu')::jsonb, 'ew_s7') -> 'missing' = '{"count": 2, "titles": ["Private two", "Private one"]}'::jsonb, 'only their own course''s work');

-- the Askolar team may open a school's list, as every other school screen
select pg_temp.login('ew_team');
select pg_temp.yes((early_warnings('e0000000-0000-4000-8000-00000000000a') ->> 'checked')::int = 8, 'the team can look at a school');
rollback;
select 'early warnings tests passed';
