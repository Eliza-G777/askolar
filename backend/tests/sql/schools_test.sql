-- =====================================================================
-- Security tests for Askolar schools: each school is a private space.
-- Runs after accounts_test.sql (same database). Each refused check must stay refused.
-- School 1 is Dangila (default_school()); the test creates school 2 from a school request.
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

-- people of the new school: the principal (b1), a teacher (b2), a student (b3), a teacher asking to join (b4)
insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data) values
  ('b1111111-1111-4111-8111-111111111111', 'principal2@test.local', '{"username":"principal2","full_name":"Ato Getachew"}', '{"brana":true}'),
  ('b2222222-2222-4222-8222-222222222222', 'teacherb@test.local',   '{"username":"teacherb","full_name":"Hana Bekele"}',     '{"brana":true}'),
  ('b3333333-3333-4333-8333-333333333333', 'studentb@test.local',   '{"username":"studentb","full_name":"Dawit Mulu"}',      '{"brana":true}'),
  ('b4444444-4444-4444-8444-444444444444', 'teacherb2@test.local',  '{"username":"teacherb2","full_name":"Selam Tadesse"}',  '{"brana":true}')
on conflict do nothing;
update profiles set role = 'pending' where id in ('b1111111-1111-4111-8111-111111111111','b2222222-2222-4222-8222-222222222222','b3333333-3333-4333-8333-333333333333','b4444444-4444-4444-8444-444444444444');
insert into school_requests (id, user_id, school_name, city, region, contact_name, email)
values ('f1111111-1111-4111-8111-111111111111', 'b1111111-1111-4111-8111-111111111111', 'Bahir Dar Academy', 'Bahir Dar', 'Amhara', 'Ato Getachew', 'office@example.org');

select pg_temp.is_true($$ select school_id = default_school() from profiles where username = 'abebe' $$, 'existing students stay in school 1');
select pg_temp.is_true($$ select school_id = default_school() from profiles where username = 'teacher' $$, 'existing teachers stay in school 1');
select pg_temp.count_is($$ select 1 from school_secrets where school_id = default_school() $$, 1, 'school 1 has a teacher code');

-- ---------- Only the platform admin turns a request into a school ----------
set role authenticated; select pg_temp.login('b1111111-1111-4111-8111-111111111111');
select pg_temp.refused($$ select approve_school_request('f1111111-1111-4111-8111-111111111111', 'bahir-dar-academy') $$, 'the person who asked approves their own school');
select pg_temp.login('22222222-2222-4222-8222-222222222222');
select pg_temp.refused($$ select approve_school_request('f1111111-1111-4111-8111-111111111111', 'bahir-dar-academy') $$, 'a teacher approves a school');
select pg_temp.login('11111111-1111-4111-8111-111111111111');
select pg_temp.refused($$ select approve_school_request('f1111111-1111-4111-8111-111111111111', 'dangila-gss') $$, 'a new school takes another school''s address');
select pg_temp.refused($$ select approve_school_request('f1111111-1111-4111-8111-111111111111', 'Bad Address!') $$, 'an address with spaces and capitals');
select null from approve_school_request('f1111111-1111-4111-8111-111111111111', 'bahir-dar-academy');
reset role;
select id as sid from schools where slug = 'bahir-dar-academy' \gset
select pg_temp.is_true($$ select role = 'teacher' and school_id = (select id from schools where slug = 'bahir-dar-academy') from profiles where id = 'b1111111-1111-4111-8111-111111111111' $$, 'the principal becomes a teacher of the new school');
select pg_temp.count_is($$ select 1 from memberships m join schools s on s.id = m.school_id where s.slug = 'bahir-dar-academy' and m.user_id = 'b1111111-1111-4111-8111-111111111111' and m.role = 'school_admin' $$, 1, 'and its school admin');
select pg_temp.count_is($$ select 1 from school_secrets s join schools x on x.id = s.school_id where x.slug = 'bahir-dar-academy' $$, 1, 'the new school gets a teacher code');
select pg_temp.is_true($$ select status = 'approved' and school_id is not null from school_requests where id = 'f1111111-1111-4111-8111-111111111111' $$, 'the request is marked approved');
select pg_temp.count_is($$ select 1 from notifications where user_id = 'b1111111-1111-4111-8111-111111111111' and kind = 'school.ready' $$, 1, 'the principal is told');
select teacher_code as bcode from school_secrets where school_id = :'sid' \gset
select teacher_code as acode from school_secrets where school_id = default_school() \gset

-- ---------- The school admin customizes their own school only ----------
set role authenticated; select pg_temp.login('b1111111-1111-4111-8111-111111111111');
select pg_temp.changes($$ update schools set tagline = 'Learning by doing', color = '#0f766e' where slug = 'bahir-dar-academy' $$, 1, 'a school admin edits their school');
select pg_temp.changes($$ update schools set tagline = 'Hacked' where id = default_school() $$, 0, 'a school admin edits another school');
select pg_temp.refused($$ update schools set slug = 'bda' where slug = 'bahir-dar-academy' $$, 'a school admin changes the school''s address');
select pg_temp.refused($$ update schools set status = 'suspended' where slug = 'bahir-dar-academy' $$, 'a school admin changes the school''s status');
select pg_temp.refused($$ update schools set color = 'red' where slug = 'bahir-dar-academy' $$, 'a colour that is not a hex colour');
insert into school_pages (school_id, slug, title, body, published) values (:'sid', 'admissions', 'Admissions', 'How to join.', true), (:'sid', 'staff-only', 'Draft', 'Not yet.', false);
select pg_temp.refused($$ insert into school_pages (school_id, slug, title) values (default_school(), 'evil', 'Evil') $$, 'a school admin adds a page to another school');
select pg_temp.refused($$ insert into school_pages (school_id, slug, title) values (my_school(), 'news', 'News') $$, 'a page uses a reserved address');
select pg_temp.count_is($$ select 1 from school_secrets $$, 1, 'a school admin sees only their own school''s teacher code');
select pg_temp.refused($$ select reset_teacher_code(default_school()) $$, 'a school admin resets another school''s teacher code');
select pg_temp.is_true($$ select reset_teacher_code(my_school()) ~ '^T[A-Z0-9]{7}$' $$, 'a school admin makes a new teacher code');
select pg_temp.count_is($$ select 1 from profiles where school_id = default_school() $$, 0, 'a school admin sees nobody from another school');
select pg_temp.count_is($$ select 1 from lab_progress $$, 0, 'and no one else''s lab progress');
select pg_temp.count_is($$ select 1 from classes $$, 0, 'and no other school''s classes');
insert into classes (id, name, code) values ('cb000000-1111-4111-8111-111111111111', 'Grade 10 Physics B', 'BDA10P');
select pg_temp.is_true($$ select school_id = my_school() from classes where id = 'cb000000-1111-4111-8111-111111111111' $$, 'a new class belongs to the teacher''s school');
select pg_temp.refused($$ insert into classes (name, school_id) values ('Sneaky', default_school()) $$, 'a teacher adds a class to another school');
reset role;
select teacher_code as bcode from school_secrets where school_id = :'sid' \gset

-- ---------- Joining with a code puts people in the right school ----------
set role authenticated; select pg_temp.login('b2222222-2222-4222-8222-222222222222');
select pg_temp.is_true(format($$ select finish_signup(%L) = 'teacher' $$, :'bcode'), 'the school teacher code makes a teacher');
select pg_temp.is_true($$ select school_id = (select id from schools where slug = 'bahir-dar-academy') from profiles where id = auth.uid() $$, 'in that school');
select pg_temp.login('b3333333-3333-4333-8333-333333333333');
select pg_temp.is_true($$ select finish_signup('BDA10P') = 'student' $$, 'a class code makes a student');
select pg_temp.is_true($$ select school_id = (select id from schools where slug = 'bahir-dar-academy') and not independent from profiles where id = auth.uid() $$, 'in the class''s school');
select pg_temp.refused($$ select join_class('PHY9A1') $$, 'a student joins another school''s class');
select pg_temp.changes($$ update profiles set school_id = default_school() where id = auth.uid() $$, 0, 'a student moves themself to another school');
select pg_temp.count_is($$ select 1 from school_secrets $$, 0, 'a student cannot see teacher codes');

-- ---------- A teacher (not admin) of the new school ----------
select pg_temp.login('b2222222-2222-4222-8222-222222222222');
select pg_temp.changes($$ update schools set tagline = 'Mine now' where slug = 'bahir-dar-academy' $$, 0, 'a teacher who is not an admin edits the school');
select pg_temp.count_is($$ select 1 from school_secrets $$, 0, 'a teacher who is not an admin sees the teacher code');
select pg_temp.refused($$ select set_school_member('b3333333-3333-4333-8333-333333333333', 'remove') $$, 'a teacher who is not an admin removes a student');
select pg_temp.count_is($$ select 1 from profiles where id = 'b3333333-3333-4333-8333-333333333333' $$, 1, 'a teacher sees students of their own school');
select pg_temp.count_is($$ select 1 from profiles where username = 'abebe' $$, 0, 'but not students of another school');
select pg_temp.refused($$ update profiles set school_id = default_school() where id = 'b3333333-3333-4333-8333-333333333333' $$, 'a teacher moves a student to another school');
insert into courses (id, title, published) values ('cb000000-2222-4222-8222-222222222222', 'Mechanics (Bahir Dar)', true);
insert into exams (id, title, published) values ('eb000000-2222-4222-8222-222222222222', 'Mechanics quiz', true);
insert into exam_questions (exam_id, position, question, options, answer, points) values ('eb000000-2222-4222-8222-222222222222', 0, 'g on Earth?', '["9.8","1"]', 0, 1);

-- ---------- School 1 cannot see school 2, and the other way round ----------
select pg_temp.login('22222222-2222-4222-8222-222222222222');
select pg_temp.count_is($$ select 1 from profiles where username like '%b' or username like 'principal2' $$, 0, 'a school 1 teacher sees no school 2 people');
select pg_temp.count_is($$ select 1 from profiles where username = 'abebe' $$, 1, 'a school 1 teacher still sees their own students');
select pg_temp.count_is($$ select 1 from classes where id = 'cb000000-1111-4111-8111-111111111111' $$, 0, 'a school 1 teacher sees no school 2 class');
select pg_temp.changes($$ update classes set name = 'Mine' where id = 'cb000000-1111-4111-8111-111111111111' $$, 0, 'a school 1 teacher renames a school 2 class');
select pg_temp.count_is($$ select 1 from class_people('cb000000-1111-4111-8111-111111111111') $$, 0, 'a school 1 teacher lists a school 2 class');
select pg_temp.count_is($$ select 1 from courses where id = 'cb000000-2222-4222-8222-222222222222' $$, 0, 'a school 1 teacher sees a school 2 course');
select pg_temp.count_is($$ select 1 from exam_questions where exam_id = 'eb000000-2222-4222-8222-222222222222' $$, 0, 'a school 1 teacher sees a school 2 exam''s answers');
select pg_temp.refused($$ select set_school_member('b3333333-3333-4333-8333-333333333333', 'remove') $$, 'a school 1 teacher removes a school 2 student');
select pg_temp.refused($$ select save_exam('{"id":"eb000000-2222-4222-8222-222222222222","title":"Changed"}'::jsonb, '[]'::jsonb) $$, 'a school 1 teacher changes a school 2 exam');
select pg_temp.login('33333333-3333-4333-8333-333333333333');
select pg_temp.count_is($$ select 1 from courses where id = 'cb000000-2222-4222-8222-222222222222' $$, 0, 'a school 1 student sees a school 2 course');
select pg_temp.refused($$ select get_exam_paper('eb000000-2222-4222-8222-222222222222') $$, 'a school 1 student opens a school 2 exam');
select pg_temp.refused($$ select submit_exam('eb000000-2222-4222-8222-222222222222', '{}'::jsonb, now()) $$, 'a school 1 student sits a school 2 exam');
select pg_temp.login('b3333333-3333-4333-8333-333333333333');
select pg_temp.count_is($$ select 1 from courses where id = 'cb000000-2222-4222-8222-222222222222' $$, 1, 'a school 2 student sees their school''s course');
select pg_temp.is_true($$ select (get_exam_paper('eb000000-2222-4222-8222-222222222222')->'exam'->>'title') = 'Mechanics quiz' $$, 'and opens their school''s exam');

-- ---------- Anyone can read a school's public site, nothing private ----------
reset role; set role anon; select pg_temp.login(null);
select pg_temp.count_is($$ select 1 from schools where slug = 'bahir-dar-academy' and tagline = 'Learning by doing' $$, 1, 'visitors see the school''s site');
select pg_temp.count_is($$ select 1 from school_pages p join schools s on s.id = p.school_id where s.slug = 'bahir-dar-academy' $$, 1, 'visitors see only published pages');
select pg_temp.refused($$ select 1 from school_secrets $$, 'visitors read teacher codes');
select pg_temp.is_true($$ select (school_stats((select id from schools where slug = 'bahir-dar-academy'))->>'students')::int = 1 $$, 'the site shows how many students (a number only)');
select pg_temp.refused($$ select set_school_member('b3333333-3333-4333-8333-333333333333', 'remove') $$, 'a visitor manages people');

-- ---------- The school admin approves teachers and manages admins ----------
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
update profiles set school_id = :'sid' where id = 'b4444444-4444-4444-8444-444444444444';   -- asked to join school 2 at sign-up
set role authenticated; select pg_temp.login('b1111111-1111-4111-8111-111111111111');
select pg_temp.count_is($$ select 1 from profiles where role = 'pending' $$, 1, 'the school admin sees who is waiting');
select set_school_member('b4444444-4444-4444-8444-444444444444', 'approve');
select pg_temp.is_true($$ select role = 'teacher' from profiles where id = 'b4444444-4444-4444-8444-444444444444' $$, 'approving makes a teacher');
select set_school_member('b4444444-4444-4444-8444-444444444444', 'admin');
select pg_temp.count_is($$ select 1 from memberships where user_id = 'b4444444-4444-4444-8444-444444444444' and role = 'school_admin' $$, 1, 'a teacher becomes a school admin');
select set_school_member('b4444444-4444-4444-8444-444444444444', 'unadmin');
select pg_temp.refused($$ select set_school_member('b1111111-1111-4111-8111-111111111111', 'unadmin') $$, 'the last admin stops being admin');
select pg_temp.refused($$ select set_school_member('b1111111-1111-4111-8111-111111111111', 'remove') $$, 'an admin removes themself');
select pg_temp.refused($$ select set_school_member('33333333-3333-4333-8333-333333333333', 'remove') $$, 'a school admin removes another school''s student');
select set_school_member('b3333333-3333-4333-8333-333333333333', 'remove');
select pg_temp.count_is($$ select 1 from class_members where user_id = 'b3333333-3333-4333-8333-333333333333' $$, 0, 'a removed student leaves the school''s classes');
reset role;
select pg_temp.is_true($$ select school_id is null and independent from profiles where id = 'b3333333-3333-4333-8333-333333333333' $$, 'a removed student becomes independent');
select pg_temp.count_is($$ select 1 from memberships where user_id = 'b3333333-3333-4333-8333-333333333333' $$, 0, 'and has no school membership');
select pg_temp.count_is($$ select 1 from audit_log where action like 'school.member.%' and school_id = (select id from schools where slug = 'bahir-dar-academy') $$, 4, 'school changes are in the school''s audit log');

-- ---------- The platform admin still sees every school ----------
set role authenticated; select pg_temp.login('11111111-1111-4111-8111-111111111111');
select pg_temp.count_is($$ select 1 from profiles where id in ('b1111111-1111-4111-8111-111111111111','33333333-3333-4333-8333-333333333333') $$, 2, 'the platform admin sees people of both schools');
select pg_temp.count_is($$ select 1 from school_secrets $$, 2, 'and both teacher codes');

-- clean up, so the second run of the migrations starts from the same rows
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
delete from exams where id = 'eb000000-2222-4222-8222-222222222222';
delete from courses where id = 'cb000000-2222-4222-8222-222222222222';
delete from classes where id = 'cb000000-1111-4111-8111-111111111111';
delete from school_requests where id = 'f1111111-1111-4111-8111-111111111111';
delete from auth.users where id in ('b1111111-1111-4111-8111-111111111111','b2222222-2222-4222-8222-222222222222','b3333333-3333-4333-8333-333333333333','b4444444-4444-4444-8444-444444444444');
delete from schools where slug = 'bahir-dar-academy';
select 'Schools tests passed';
