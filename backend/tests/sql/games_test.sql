-- =====================================================================
-- Supademy 1.1, games: the daily five saved once a day, a class round started by the teacher, points from pupils of the class only, a board with a total and no names,
-- a weekly cup inside the school and a cup of schools.  It makes its own people and takes everything out again.
-- =====================================================================
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false) $$;
create or replace function pg_temp.no(q text, fragment text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then
    if position(lower(fragment) in lower(sqlerrm)) = 0 then raise exception 'TEST FAILED: % (refused, but with "%")', label, sqlerrm; end if; return; end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
create or replace function pg_temp.hidden(q text, label text) returns void language plpgsql as $$
declare n int;
begin begin execute 'select count(*) from (' || q || ') x' into n; exception when insufficient_privilege then return; end;
  if n > 0 then raise exception 'SECURITY TEST FAILED: %', label; end if; end $$;
create or replace function pg_temp.ok(q text, label text) returns void language plpgsql as $$
declare v boolean; begin execute q into v; if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;
create or replace function pg_temp.past(c uuid, back interval) returns void language sql security definer as $$
  select set_config('askolar.compete', '1', true); update public.competitions set starts_at = now() - back - interval '1 hour', ends_at = now() - back where id = c; select set_config('askolar.compete', '', true); $$;

insert into auth.users (email, raw_user_meta_data, raw_app_meta_data) select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'gm_', '')) || ' Surname'), '{"brana":true}'
  from unnest(array['gm_teacher', 'gm_s1', 'gm_s2', 'gm_s3', 'gm_s4', 'gm_s5', 'gm_out', 'gm_other']) n;
update profiles set role = 'teacher', independent = true where username in ('gm_teacher', 'gm_other');
update profiles set role = 'student', independent = true, age_band = 'under13' where username like 'gm\_s_' or username = 'gm_out';
select sync_role_memberships(id) from profiles where username like 'gm\_%';
create or replace function pg_temp.uid(u text) returns uuid language sql security definer as $$ select id from public.profiles where username = u $$;
create or replace function pg_temp.code() returns text language sql security definer as $$ select code from public.class_rounds order by starts_at desc limit 1 $$;
create or replace function pg_temp.rounds() returns bigint language sql security definer as $$ select count(*) from public.class_rounds $$;
create or replace function pg_temp.age(c text) returns void language sql security definer as $$ update public.class_rounds set starts_at = starts_at - interval '2 minutes', ends_at = ends_at - interval '2 minutes' where code = c $$;

insert into schools (id, slug, name) values ('9a000000-0000-4000-8000-000000000001', 'gm-school', 'Game school');
insert into classes (id, name, owner_id, school_id) values ('9c000000-0000-4000-8000-000000000001', 'Grade 7B', pg_temp.uid('gm_teacher'), '9a000000-0000-4000-8000-000000000001'),
  ('9c000000-0000-4000-8000-000000000002', 'Grade 7C', pg_temp.uid('gm_other'), '9a000000-0000-4000-8000-000000000001');
insert into class_members (class_id, user_id, role) select '9c000000-0000-4000-8000-000000000001', pg_temp.uid(u), case when u = 'gm_teacher' then 'teacher' else 'student' end from unnest(array['gm_teacher', 'gm_s1', 'gm_s2', 'gm_s3', 'gm_s4', 'gm_s5']) u
  on conflict do nothing;

-- the daily five
set role authenticated; select pg_temp.login(null);
select pg_temp.no($$ select save_game_day(current_date, 3) $$, 'Log in', 'a visitor saves a daily five');
select pg_temp.login('gm_s1');
select pg_temp.no($$ select save_game_day(current_date, 6) $$, 'five rounds', 'six right out of five');
select pg_temp.no($$ select save_game_day(current_date, 3, 7) $$, 'five rounds', 'a daily seven');
select pg_temp.no($$ select save_game_day(current_date - 30, 3) $$, 'too far', 'a day a month ago');
select pg_temp.no($$ select save_game_day(current_date + 5, 3) $$, 'too far', 'a day next week');
select save_game_day(current_date, 3); select save_game_day(current_date, 5);
select pg_temp.ok($$ select count(*) = 1 and max(score) = 3 from game_days $$, 'the first result of the day counts, and a person reads only their own');
select save_game_day(current_date - 3, 4);
select pg_temp.login('gm_s2'); select pg_temp.ok($$ select count(*) = 0 from game_days $$, 'another pupil reads nothing of it');
select pg_temp.no($$ insert into game_days (user_id, day, score) select auth.uid(), current_date, 5 $$, 'permission', 'writing a result without the function');

-- class rounds
select pg_temp.login('gm_s1');
select pg_temp.no($$ select * from start_class_round('9c000000-0000-4000-8000-000000000001') $$, 'teacher of the class', 'a pupil starts a round');
select pg_temp.login('gm_other'); select pg_temp.no($$ select * from start_class_round('9c000000-0000-4000-8000-000000000001') $$, 'teacher of the class', 'a teacher of another class starts a round');
select pg_temp.login('gm_teacher');
select pg_temp.ok($$ select length(code) = 6 and code ~ '^[A-Z0-9]+$' from start_class_round('9c000000-0000-4000-8000-000000000001') $$, 'the teacher starts a round and gets a code for the board');
select pg_temp.no($$ select * from start_class_round('9c000000-0000-4000-8000-000000000001') $$, 'Wait a minute', 'two rounds at once');
select pg_temp.login('gm_out');
select pg_temp.no($$ select send_class_score(pg_temp.code(), 60) $$, 'pupils of the class', 'a pupil of no class sends points');
select pg_temp.ok($$ select count(*) = 0 from class_round_board(pg_temp.code()) $$, 'and reads no board');
select pg_temp.login('gm_s1');
select pg_temp.no($$ select send_class_score('NOPE12', 60) $$, 'not a round', 'a wrong code');
select pg_temp.no($$ select send_class_score(pg_temp.code(), 101) $$, '0 to 100', 'too many points');
select pg_temp.no($$ select send_class_score(pg_temp.code(), -1) $$, '0 to 100', 'negative points');
select send_class_score(lower(pg_temp.code()), 80); select send_class_score(pg_temp.code(), 100);
select pg_temp.ok($$ select players = 1 and total = 80 and open from class_round_board(pg_temp.code()) $$, 'points count once: the first is kept');
select pg_temp.login('gm_s2'); select send_class_score(pg_temp.code(), 40);
select pg_temp.login('gm_s3'); select send_class_score(pg_temp.code(), 60);
select pg_temp.login('gm_s4'); select send_class_score(pg_temp.code(), 20);
select pg_temp.hidden($$ select * from class_round_scores $$, 'a pupil reads the points of others');
select pg_temp.ok($$ select players = 4 and total = 200 and class_name = 'Grade 7B' and pg_temp.rounds() = 1 from class_round_board(pg_temp.code()) $$, 'the board shows the class total and the number of players');
select pg_temp.ok($$ select (select count(*) from information_schema.columns where table_name = 'class_round_board' ) >= 0 and pg_get_function_result('public.class_round_board(text)'::regprocedure) not like '%user%' and pg_get_function_result('public.class_round_board(text)'::regprocedure) not like '%min%' $$, 'the board has no column for a person or for the lowest');
select pg_temp.login('gm_s5'); select send_class_score(pg_temp.code(), 100);
select pg_temp.login('gm_teacher'); select pg_temp.ok($$ select players = 5 and total = 300 from class_round_board(pg_temp.code()) $$, 'the teacher reads the same board');
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
select pg_temp.age(pg_temp.code()); update class_rounds set ends_at = now() - interval '5 minutes' where true;
set role authenticated; select pg_temp.login('gm_s1');
select pg_temp.no($$ select send_class_score(pg_temp.code(), 10) $$, 'over', 'points after the round has closed');

-- the cups
select pg_temp.ok($$ select count(*) = 1 and bool_and(class_name = 'Grade 7B' and average = 60 and rounds = 1 and place = 1) from class_cup() $$, 'the weekly cup shows the class with the average of its pupils');
select pg_temp.login('gm_out'); select pg_temp.ok($$ select count(*) = 0 from class_cup() $$, 'somebody outside the school does not read the class cup');
select pg_temp.login(null); select pg_temp.no($$ select * from class_cup() $$, 'Log in first', 'a visitor reads the class cup');
select pg_temp.ok($$ select count(*) = 0 from school_cup() $$, 'a school needs two classes with rounds before it is on the cup of schools');
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
insert into class_rounds (class_id, code, started_by) values ('9c000000-0000-4000-8000-000000000002', 'CUP222', pg_temp.uid('gm_other'));
insert into class_round_scores (round_id, user_id, points) select (select id from class_rounds where code = 'CUP222'), pg_temp.uid(u), 90 from unnest(array['gm_s1', 'gm_s2', 'gm_s3', 'gm_s4', 'gm_s5']) u;
insert into class_members (class_id, user_id, role) select '9c000000-0000-4000-8000-000000000002', pg_temp.uid(u), 'student' from unnest(array['gm_s1', 'gm_s2', 'gm_s3', 'gm_s4', 'gm_s5']) u on conflict do nothing;
set role anon; select pg_temp.login(null);
select pg_temp.ok($$ select count(*) = 1 and bool_and(school_name = 'Game school' and classes = 2 and average = 75) from school_cup() $$, 'the cup of schools shows the school only, for everybody');

-- ranks: a finished daily five is five points
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
select pg_temp.ok($$ select season_points(pg_temp.uid('gm_s1')) = 5 * (1 + (current_date - 3 >= season_start())::int) $$, 'each daily five of this season is five points');

-- ---------- clean up ----------
delete from class_rounds; delete from game_days where user_id in (select id from profiles where username like 'gm\_%');
delete from class_members where class_id in ('9c000000-0000-4000-8000-000000000001', '9c000000-0000-4000-8000-000000000002');
delete from classes where id in ('9c000000-0000-4000-8000-000000000001', '9c000000-0000-4000-8000-000000000002');
delete from schools where id = '9a000000-0000-4000-8000-000000000001';
delete from profiles where username like 'gm\_%'; delete from auth.users where email like 'gm\_%';
select 'GAMES TESTS PASSED';
