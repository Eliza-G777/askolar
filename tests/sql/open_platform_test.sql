-- =====================================================================
-- Interests, finishing a Google account, and open competitions.
-- Runs after platform_admin_test.sql (same database).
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

-- three people sign themselves up with Google
insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data) values
  ('9a000000-0000-4000-8000-000000000001', 'g1@gmail.test', '{"full_name":"Hana Girma"}', '{"provider":"google"}'),
  ('9a000000-0000-4000-8000-000000000002', 'g2@gmail.test', '{"full_name":"Yonas Bekele"}', '{"provider":"google"}'),
  ('9a000000-0000-4000-8000-000000000003', 'g3@gmail.test', '{"full_name":"Meron Tadesse"}', '{"provider":"google"}'),
  ('9a000000-0000-4000-8000-000000000004', 'g4@gmail.test', '{"full_name":"Dawit Ali"}', '{"provider":"google"}')
on conflict do nothing;
select pg_temp.count_is($$ select 1 from profiles where id::text like '9a000000%' and role = 'pending' and via = 'google' $$, 4, 'Google accounts start as pending');

set role authenticated;
-- ---------- products a person chose ----------
select pg_temp.login('33333333-3333-4333-8333-333333333333');
-- Askolar 3.2 (20261226120000_askolar_products_own.sql): Compete ("challenges") is a product of its own and the order is kept; this used to be folded into "explore" and sorted
select pg_temp.is_true($$ select set_interests(array['studio','challenges','nonsense','studio','create']) = array['studio','challenges','create'] $$, 'interests keep known products only, once, in the order given');
select pg_temp.is_true($$ select interests = array['studio','challenges','create'] from profiles where id = auth.uid() $$, 'interests are saved');
select pg_temp.login(null);
select pg_temp.refused($$ select set_interests(array['studio']) $$, 'a visitor saves interests');

-- ---------- finishing a Google account ----------
select pg_temp.login('9a000000-0000-4000-8000-000000000001');
select pg_temp.refused($$ select choose_account('student', 'WRONG1') $$, 'a wrong class code');
select pg_temp.is_true($$ select choose_account('student', 'phy9a1', '', '{"grade":"Grade 9"}') = 'student' $$, 'a class code makes a student');
select pg_temp.count_is($$ select 1 from class_members where user_id = auth.uid() $$, 1, 'the new student is in the class');
select pg_temp.is_true($$ select choose_account('parent') = 'student' $$, 'a finished account cannot choose again');
select pg_temp.login('9a000000-0000-4000-8000-000000000002');
select pg_temp.is_true($$ select choose_account('parent') = 'parent' $$, 'a Google account becomes a parent');
select pg_temp.login('9a000000-0000-4000-8000-000000000003');
select pg_temp.refused($$ select choose_account('teacher', 'NOTIT', (select slug from schools where id = default_school())) $$, 'a wrong teacher code');
select pg_temp.refused($$ select choose_account('teacher', '', 'no-such-school') $$, 'a school that does not exist');
select pg_temp.is_true($$ select choose_account('teacher', '', (select slug from schools where id = default_school())) = 'pending' $$, 'a teacher without the code asks to join');
select pg_temp.is_true($$ select role = 'pending' and school_id = default_school() and via = '' from profiles where id = auth.uid() $$, 'the teacher now waits for the school');
select pg_temp.is_true($$ select choose_account('parent') = 'pending' $$, 'a teacher waiting for the school cannot switch');
select pg_temp.login('9a000000-0000-4000-8000-000000000004');
select pg_temp.refused($$ select choose_account('admin') $$, 'nobody chooses admin');
select pg_temp.refused($$ select choose_account('school', '', '', '{"name":"X"}') $$, 'a school request without a name');
select pg_temp.is_true($$ select choose_account('school', '', '', '{"name":"Bahir Dar Academy","phone":"0911"}') = 'pending' $$, 'a school request');
select pg_temp.refused($$ select choose_account('parent') $$, 'cannot choose again while a school request waits');
select pg_temp.login('33333333-3333-4333-8333-333333333333');
select pg_temp.is_true($$ select choose_account('teacher', '', 'x') = 'student' $$, 'a finished student cannot become a teacher');

-- ---------- competitions: who may host ----------
select pg_temp.login('33333333-3333-4333-8333-333333333333');
select pg_temp.refused($$ insert into competitions (title, created_by, status) values ('Student cup', auth.uid(), 'published') $$, 'a student hosts a competition');
select pg_temp.login('55555555-5555-4555-8555-555555555555');   -- a teacher of school 1, not an admin
select pg_temp.refused($$ insert into competitions (title, created_by, visibility, school_id, status) values ('Public from a teacher', auth.uid(), 'public', default_school(), 'published') $$, 'a teacher who is not an admin hosts a public one');
insert into competitions (id, title, subject, created_by, visibility, school_id, status, starts_at, ends_at)
  values ('c0000000-0000-4000-8000-000000000002', 'School history quiz', 'History', auth.uid(), 'school', default_school(), 'published', now() - interval '1 hour', now() + interval '1 day');
select pg_temp.login('11111111-1111-4111-8111-111111111111');
insert into competitions (id, title, subject, kind, created_by, visibility, status, minutes, starts_at, ends_at)
  values ('c0000000-0000-4000-8000-000000000001', 'Ethiopia maths cup', 'Mathematics', 'quiz', auth.uid(), 'public', 'published', 20, now() - interval '1 hour', now() + interval '3 days'),
         ('c0000000-0000-4000-8000-000000000003', 'Build a water filter', 'Engineering', 'project', auth.uid(), 'public', 'published', null, now() - interval '1 hour', now() + interval '3 days'),
         ('c0000000-0000-4000-8000-000000000004', 'Secret draft', 'Art', 'quiz', auth.uid(), 'public', 'draft', null, now(), now() + interval '3 days');
insert into competition_questions (id, competition_id, position, prompt, options, points) values
  ('c1000000-0000-4000-8000-000000000001', 'c0000000-0000-4000-8000-000000000001', 1, '2 + 2', array['3','4'], 2),
  ('c1000000-0000-4000-8000-000000000002', 'c0000000-0000-4000-8000-000000000001', 2, '3 × 3', array['6','9','12'], 3);
insert into competition_keys values ('c1000000-0000-4000-8000-000000000001', 1), ('c1000000-0000-4000-8000-000000000002', 1);

-- ---------- what visitors and other schools see ----------
select pg_temp.login(null); set role anon;
select pg_temp.count_is($$ select 1 from competition_list() $$, 2, 'visitors see the two open public competitions');
select pg_temp.count_is($$ select 1 from competitions where id = 'c0000000-0000-4000-8000-000000000004' $$, 0, 'visitors do not see drafts');
select pg_temp.count_is($$ select 1 from competition_questions $$, 0, 'visitors do not see questions');
select pg_temp.refused($$ select join_competition('c0000000-0000-4000-8000-000000000001') $$, 'a visitor joins without an account');
set role authenticated;
select pg_temp.login('5c222222-2222-4222-8222-222222222222');
select pg_temp.count_is($$ select 1 from competition_list() where id = 'c0000000-0000-4000-8000-000000000002' $$, 0, 'another school does not see a school-only competition');
select pg_temp.refused($$ select join_competition('c0000000-0000-4000-8000-000000000002') $$, 'another school joins a school-only competition');
select pg_temp.login('44444444-4444-4444-8444-444444444444');
select pg_temp.count_is($$ select 1 from competition_list() where id = 'c0000000-0000-4000-8000-000000000002' $$, 1, 'the school''s own students see it');

-- ---------- taking part ----------
select pg_temp.login('33333333-3333-4333-8333-333333333333');
select pg_temp.count_is($$ select 1 from competition_questions where competition_id = 'c0000000-0000-4000-8000-000000000001' $$, 0, 'no questions before joining');
select null from (select join_competition('c0000000-0000-4000-8000-000000000001', true)) x;
select pg_temp.is_true($$ select school_id = default_school() from competition_entries where user_id = auth.uid() $$, 'the student competes for the school');
select null from (select start_competition('c0000000-0000-4000-8000-000000000001')) x;
select pg_temp.count_is($$ select 1 from competition_questions where competition_id = 'c0000000-0000-4000-8000-000000000001' $$, 2, 'questions after joining');
select pg_temp.count_is($$ select 1 from competition_keys $$, 0, 'entrants never see the answers');
select pg_temp.count_is($$ update competition_entries set score = 99 where user_id = auth.uid() returning 1 $$, 0, 'an entrant cannot change the score');
select pg_temp.is_true($$ select (submit_competition('c0000000-0000-4000-8000-000000000001', '{"c1000000-0000-4000-8000-000000000001":"1","c1000000-0000-4000-8000-000000000002":"0"}')->>'score')::numeric = 2 $$, 'the quiz is marked by the database');
select pg_temp.refused($$ select submit_competition('c0000000-0000-4000-8000-000000000001', '{}') $$, 'handing in twice');
select pg_temp.login('9a000000-0000-4000-8000-000000000002');   -- a parent with no school (signed up with Google): anyone with an account may enter
select null from (select join_competition('c0000000-0000-4000-8000-000000000001', true)) x;
select pg_temp.is_true($$ select school_id is null from competition_entries where user_id = auth.uid() $$, 'no school to compete for');
select null from (select start_competition('c0000000-0000-4000-8000-000000000001')) x;
select null from (select submit_competition('c0000000-0000-4000-8000-000000000001', '{"c1000000-0000-4000-8000-000000000001":"1","c1000000-0000-4000-8000-000000000002":"1"}')) x;
select pg_temp.login(null); set role anon;
select pg_temp.is_true($$ select name = 'Yonas B.' and score = 5 and rank = 1 from competition_board('c0000000-0000-4000-8000-000000000001') limit 1 $$, 'the board shows first name and initial, best first');
select pg_temp.count_is($$ select 1 from competition_school_board('c0000000-0000-4000-8000-000000000001') $$, 1, 'one school on the school board');
set role authenticated;

-- ---------- projects are judged ----------
select pg_temp.login('44444444-4444-4444-8444-444444444444');
select null from (select join_competition('c0000000-0000-4000-8000-000000000003')) x;
select pg_temp.refused($$ select submit_competition('c0000000-0000-4000-8000-000000000003', '{}', 'http://x') $$, 'a project without an https link');
select null from (select submit_competition('c0000000-0000-4000-8000-000000000003', '{}', 'https://example.org/filter', 'Sand and charcoal')) x;
select pg_temp.refused($$ select judge_competition_entry((select id from competition_entries where user_id = auth.uid() and competition_id = 'c0000000-0000-4000-8000-000000000003'), 100) $$, 'an entrant judges themselves');
select pg_temp.count_is($$ select 1 from competition_entries_for('c0000000-0000-4000-8000-000000000003') $$, 0, 'entrants do not list every entry');
select pg_temp.login('11111111-1111-4111-8111-111111111111');
select pg_temp.count_is($$ select 1 from competition_entries_for('c0000000-0000-4000-8000-000000000003') $$, 1, 'organizers list the entries');
select null from (select judge_competition_entry((select id from competition_entries where competition_id = 'c0000000-0000-4000-8000-000000000003' limit 1), 87, 'Clear water!')) x;
select pg_temp.is_true($$ select status = 'judged' and score = 87 from competition_entries where competition_id = 'c0000000-0000-4000-8000-000000000003' $$, 'the project is judged');
reset role;
select pg_temp.count_is($$ select 1 from notifications where user_id = '44444444-4444-4444-8444-444444444444' and kind = 'competition.judged' $$, 1, 'the entrant is told');
select 'Open platform tests passed';
