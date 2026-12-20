-- =====================================================================
-- Competitions, phase 12: teams, rounds, results and certificates; and what entrants must never be able to do.
-- Runs after community_test.sql (same database).
-- =====================================================================
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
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
  if got <> n then raise exception 'TEST FAILED: % (expected % rows, got %)', label, n, got; end if;
end $$;
create or replace function pg_temp.is_true(q text, label text) returns void language plpgsql as $$
declare v boolean;
begin
  execute q into v;
  if v is not true then raise exception 'TEST FAILED: %', label; end if;
end $$;


insert into schools (id, slug, name) values ('e0a00000-0000-4000-8000-000000000001', 'comp-a', 'Comp School A'), ('e0b00000-0000-4000-8000-000000000001', 'comp-b', 'Comp School B');
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'k_', '')) || ' Surname'), '{"brana":true}' from unnest(array['k_head', 'k_ann', 'k_ben', 'k_cal', 'k_dee', 'k_eve', 'k_bhead', 'k_admin']) n;
update profiles set role = 'admin' where username = 'k_admin';
update profiles set role = 'teacher', school_id = 'e0a00000-0000-4000-8000-000000000001' where username = 'k_head';
update profiles set role = 'teacher', school_id = 'e0b00000-0000-4000-8000-000000000001' where username = 'k_bhead';
update profiles set role = 'student', school_id = 'e0a00000-0000-4000-8000-000000000001' where username in ('k_ann', 'k_ben', 'k_cal');
update profiles set role = 'student', school_id = 'e0b00000-0000-4000-8000-000000000001' where username in ('k_dee', 'k_eve');
insert into memberships (user_id, school_id, role) select id, school_id, 'school_admin' from profiles where username in ('k_head', 'k_bhead');
create or replace function pg_temp.code(p text) returns text language sql security definer as $$ select code from public.competition_teams where name = p order by created_at limit 1 $$;

-- Round 1 is a quiz for teams of two; round 2 is a project
set role authenticated;
select pg_temp.login('k_head');
insert into competitions (id, title, kind, visibility, school_id, status, team_max, minutes, starts_at, ends_at, created_by, results_at, certs_at) values
  ('e1000000-0000-4000-8000-000000000001', 'Team cup', 'quiz', 'public', 'e0a00000-0000-4000-8000-000000000001', 'published', 2, 20, now() - interval '1 hour', now() + interval '1 day', auth.uid(), now(), now());
select pg_temp.is_true($$select results_at is null and certs_at is null from competitions where id = 'e1000000-0000-4000-8000-000000000001'$$, 'nobody makes a competition that is already decided');
insert into competitions (id, title, kind, visibility, school_id, status, starts_at, ends_at, created_by, previous_id) values
  ('e1000000-0000-4000-8000-000000000002', 'Team cup final', 'project', 'school', 'e0a00000-0000-4000-8000-000000000001', 'published', now() + interval '2 days', now() + interval '5 days', auth.uid(), 'e1000000-0000-4000-8000-000000000001');
select pg_temp.is_true($$select team_max = 2 and visibility = 'public' from competitions where id = 'e1000000-0000-4000-8000-000000000002'$$, 'a round is for the same people and teams');
select pg_temp.refused($$insert into competitions (title, visibility, school_id, starts_at, ends_at, created_by, previous_id) values ('Second final', 'public', 'e0a00000-0000-4000-8000-000000000001', now() + interval '2 days', now() + interval '5 days', auth.uid(), 'e1000000-0000-4000-8000-000000000001')$$, 'two next rounds');
select pg_temp.refused($$update competitions set ends_at = now() + interval '3 days' where id = 'e1000000-0000-4000-8000-000000000001'$$, 'a round that ends after the next one starts');
insert into competition_questions (id, competition_id, position, prompt, options, points) values
  ('e2000000-0000-4000-8000-000000000001', 'e1000000-0000-4000-8000-000000000001', 1, '2+2', array['3', '4'], 2), ('e2000000-0000-4000-8000-000000000002', 'e1000000-0000-4000-8000-000000000001', 2, '3+3', array['6', '7'], 1);
insert into competition_keys values ('e2000000-0000-4000-8000-000000000001', 1), ('e2000000-0000-4000-8000-000000000002', 0);
select pg_temp.refused($$select create_competition_team('e1000000-0000-4000-8000-000000000001', 'Organizers')$$, 'an organizer competes in their own competition');
select pg_temp.login('k_bhead');
select pg_temp.refused($$insert into competitions (title, visibility, school_id, starts_at, ends_at, created_by, previous_id) values ('Hijack', 'public', 'e0b00000-0000-4000-8000-000000000001', now() + interval '9 days', now() + interval '10 days', auth.uid(), 'e1000000-0000-4000-8000-000000000002')$$, 'another school adds a round');

-- ---------- Teams ----------
select pg_temp.login('k_ann');
select pg_temp.refused($$select join_competition('e1000000-0000-4000-8000-000000000001')$$, 'joining a team competition alone');
select pg_temp.refused($$select create_competition_team('e1000000-0000-4000-8000-000000000001', 'call 0911223344')$$, 'a phone number as a team name');
select null from (select create_competition_team('e1000000-0000-4000-8000-000000000001', ' The  Atoms ', true)) x;
select pg_temp.is_true($$select name = 'The Atoms' and length(code) = 8 from competition_teams$$, 'a student makes a team and sees its code');
select pg_temp.refused($$select create_competition_team('e1000000-0000-4000-8000-000000000001', 'Second')$$, 'two teams for one person');
select pg_temp.refused($$insert into competition_teams (competition_id, name, code) values ('e1000000-0000-4000-8000-000000000001', 'x1', 'AAAAAAAA')$$, 'a team made around the rules');
select pg_temp.login('k_dee');
select pg_temp.rows_are($$select * from competition_teams$$, 0, 'others do not see a team or its code');
select pg_temp.refused($$select create_competition_team('e1000000-0000-4000-8000-000000000001', 'the atoms')$$, 'the same team name');
select pg_temp.refused(format('select join_competition_team(%L)', pg_temp.code('The Atoms')), 'joining the team of another school');
select null from (select create_competition_team('e1000000-0000-4000-8000-000000000001', 'Cells')) x;
select pg_temp.login('k_ben');
select pg_temp.refused($$select join_competition_team('WRONG123')$$, 'a wrong code');
select pg_temp.is_true(format('select join_competition_team(%L) = ''e1000000-0000-4000-8000-000000000001''', lower(pg_temp.code('The Atoms'))), 'joining with the code');
select pg_temp.is_true($$select jsonb_array_length(my_competition_team('e1000000-0000-4000-8000-000000000001')->'members') = 2$$, 'the team sees its members');
select pg_temp.login('k_cal');
select pg_temp.refused(format('select join_competition_team(%L)', pg_temp.code('The Atoms')), 'a full team');
select null from (select create_competition_team('e1000000-0000-4000-8000-000000000001', 'Solo')) x;
-- (Askolar 3.2: a team that competes for a school is confirmed by a teacher of that school before it starts)
select pg_temp.login('k_head');
select confirm_competition_team((select id from competition_teams where name = 'The Atoms'));

-- ---------- The clock, the questions, handing in ----------
select pg_temp.login('k_ann');
select pg_temp.rows_are($$select * from competition_questions where competition_id = 'e1000000-0000-4000-8000-000000000001'$$, 0, 'no questions before the clock starts');
select pg_temp.refused($$select submit_competition('e1000000-0000-4000-8000-000000000001', '{}')$$, 'handing in a quiz that was not opened');
select pg_temp.login('k_ben');
select pg_temp.refused($$select start_competition('e1000000-0000-4000-8000-000000000001')$$, 'a member who is not the captain opens the questions');
select pg_temp.login('k_ann');
select null from (select start_competition('e1000000-0000-4000-8000-000000000001')) x;
select pg_temp.login('k_ben');
select pg_temp.rows_are($$select * from competition_questions where competition_id = 'e1000000-0000-4000-8000-000000000001'$$, 2, 'the whole team reads the open questions');
select pg_temp.rows_are($$select * from competition_keys$$, 0, 'but never the answers');
select pg_temp.rows_are($$delete from competition_entries where user_id = auth.uid()$$, 0, 'leaving after starting, to get a new clock');
select pg_temp.refused($$select leave_competition('e1000000-0000-4000-8000-000000000001')$$, 'leaving after starting');
select pg_temp.refused($$select submit_competition('e1000000-0000-4000-8000-000000000001', '{}')$$, 'a member hands in for the captain');
select pg_temp.login('k_head');
select pg_temp.refused($$update competition_questions set prompt = 'New' where id = 'e2000000-0000-4000-8000-000000000001'$$, 'changing a question after a start');
select pg_temp.refused($$update competition_keys set correct = 0 where question_id = 'e2000000-0000-4000-8000-000000000001'$$, 'changing an answer after a start');
select pg_temp.refused($$update competitions set minutes = 60 where id = 'e1000000-0000-4000-8000-000000000001'$$, 'changing the time limit after a start');
select pg_temp.refused($$update competitions set team_max = 5 where id = 'e1000000-0000-4000-8000-000000000001'$$, 'changing the team size after people joined');
select pg_temp.refused($$update competitions set status = 'draft' where id = 'e1000000-0000-4000-8000-000000000001'$$, 'hiding a competition people joined');
select pg_temp.refused($$select finish_competition('e1000000-0000-4000-8000-000000000001')$$, 'results while people can still hand in');
select pg_temp.login('k_ann');
select pg_temp.is_true($$select (submit_competition('e1000000-0000-4000-8000-000000000001', '{"e2000000-0000-4000-8000-000000000001":"1","e2000000-0000-4000-8000-000000000002":"0"}')->>'score')::int = 3$$, 'the captain hands in');
select pg_temp.login('k_dee');
select null from (select start_competition('e1000000-0000-4000-8000-000000000001')) x;
select null from (select submit_competition('e1000000-0000-4000-8000-000000000001', '{"e2000000-0000-4000-8000-000000000001":"1"}')) x;
select pg_temp.login('k_cal');
select null from (select start_competition('e1000000-0000-4000-8000-000000000001')) x;
select null from (select submit_competition('e1000000-0000-4000-8000-000000000001', '{"e2000000-0000-4000-8000-000000000002":"0"}')) x;
select pg_temp.login('k_ben');
select pg_temp.is_true($$select score = 3 and status = 'submitted' from competition_entries where user_id = auth.uid()$$, 'every member carries the team''s result');
select pg_temp.is_true($$select count(*) = 3 and bool_or(rank = 1 and name = 'The Atoms' and is_me) from competition_board('e1000000-0000-4000-8000-000000000001')$$, 'a team is one line on the board');
select pg_temp.is_true($$select count(*) = 1 and bool_and(entrants = 1 and points = 3) from competition_school_board('e1000000-0000-4000-8000-000000000001')$$, 'and counts once for its school');
select pg_temp.login(null); set role anon;
select pg_temp.is_true($$select count(*) = 3 and bool_and(name !~ 'Surname' and not is_me) from competition_board('e1000000-0000-4000-8000-000000000001')$$, 'visitors see team names and no full names');
select pg_temp.refused($$select * from competition_teams$$, 'visitors read teams');
set role authenticated;

-- ---------- Results and the next round ----------
select pg_temp.login('k_ann');
select pg_temp.refused($$select finish_competition('e1000000-0000-4000-8000-000000000001')$$, 'an entrant publishes the results');
select pg_temp.refused($$select create_competition_team('e1000000-0000-4000-8000-000000000002', 'Shortcut')$$, 'joining the final directly');
select pg_temp.login('k_head');
select pg_temp.refused($$select advance_competition('e1000000-0000-4000-8000-000000000001', 2)$$, 'sending people on before the results');
update competitions set status = 'closed' where id = 'e1000000-0000-4000-8000-000000000001';
select null from (select finish_competition('e1000000-0000-4000-8000-000000000001')) x;
select pg_temp.refused($$update competitions set status = 'published' where id = 'e1000000-0000-4000-8000-000000000001'$$, 'opening a decided competition again');
select pg_temp.refused($$select issue_competition_certificates('e1000000-0000-4000-8000-000000000001')$$, 'certificates before the last round');
select pg_temp.is_true($$select advance_competition('e1000000-0000-4000-8000-000000000001', 2) = 2$$, 'the two best teams go on');
select pg_temp.is_true($$select advance_competition('e1000000-0000-4000-8000-000000000001', 2) = 0$$, 'sending them twice changes nothing');
select pg_temp.rows_are($$select * from competition_entries where competition_id = 'e1000000-0000-4000-8000-000000000002' and score is null and status = 'joined'$$, 3, 'their members are in the final, starting from zero');
select pg_temp.login('k_cal');
select pg_temp.is_true($$select count(*) = 2 and bool_and(mine = (round = 1)) from competition_rounds('e1000000-0000-4000-8000-000000000002')$$, 'everyone sees the rounds');

-- ---------- The final: judged projects ----------
reset role; select pg_temp.login(null); select null from set_config('askolar.compete', '1', false);
update competitions set starts_at = now() - interval '2 hours' where id = 'e1000000-0000-4000-8000-000000000002'; select null from set_config('askolar.compete', '', false);
set role authenticated;
select pg_temp.login('k_ben');
select pg_temp.refused($$select submit_competition('e1000000-0000-4000-8000-000000000002', '{}', 'https://example.org/a')$$, 'a member hands in the team''s project');
select pg_temp.login('k_ann');
select null from (select submit_competition('e1000000-0000-4000-8000-000000000002', '{}', 'https://example.org/a')) x;
select pg_temp.login('k_dee');
select null from (select submit_competition('e1000000-0000-4000-8000-000000000002', '{}', 'https://example.org/d')) x;
select pg_temp.login('k_head');
update competitions set status = 'closed' where id = 'e1000000-0000-4000-8000-000000000002';
select pg_temp.refused($$select finish_competition('e1000000-0000-4000-8000-000000000002')$$, 'results before everything is judged');
select pg_temp.refused($$select judge_competition_entry((select e.id from competition_entries e join profiles p on p.id = e.user_id where p.username = 'k_ben' and e.competition_id = 'e1000000-0000-4000-8000-000000000002'), 70, 'Good')$$, 'judging an entry of your own school in a public competition (Askolar 3.2)');
select pg_temp.login('k_admin');
select null from (select judge_competition_entry((select e.id from competition_entries e join profiles p on p.id = e.user_id where p.username = 'k_ben' and e.competition_id = 'e1000000-0000-4000-8000-000000000002'), 70, 'Good')) x;
select null from (select judge_competition_entry(id, 90, 'Better') from competition_entries_for('e1000000-0000-4000-8000-000000000002') where username = 'k_dee') x;
select null from (select finish_competition('e1000000-0000-4000-8000-000000000002')) x;
select pg_temp.refused($$select judge_competition_entry((select id from competition_entries where competition_id = 'e1000000-0000-4000-8000-000000000002' limit 1), 100)$$, 'changing marks after the results');
select pg_temp.rows_are($$delete from competition_entries where competition_id = 'e1000000-0000-4000-8000-000000000002'$$, 0, 'removing an entry after the results');

-- ---------- Certificates ----------
select pg_temp.login('k_dee');
select pg_temp.refused($$select issue_competition_certificates('e1000000-0000-4000-8000-000000000002')$$, 'an entrant gives certificates');
select pg_temp.refused($$insert into certificates (user_id, subject_id, level, code) values (auth.uid(), 'competition:x', 3, 'FAKE')$$, 'an entrant writes their own certificate');
select pg_temp.login('k_head');
select pg_temp.is_true($$select issue_competition_certificates('e1000000-0000-4000-8000-000000000002') = 4$$, 'one certificate for each person who handed in');
select pg_temp.is_true($$select issue_competition_certificates('e1000000-0000-4000-8000-000000000002') = 0$$, 'only once');
select pg_temp.refused($$insert into competitions (title, visibility, school_id, starts_at, ends_at, created_by, previous_id) values ('Extra', 'public', 'e0a00000-0000-4000-8000-000000000001', now() + interval '9 days', now() + interval '10 days', auth.uid(), 'e1000000-0000-4000-8000-000000000002')$$, 'a round after the certificates');
select pg_temp.login('k_dee');
select pg_temp.is_true($$select level = 3 and place = 1 and team = 'Cells' and title = 'Team cup' from certificates$$, 'the winner''s certificate, and nobody else''s');
select pg_temp.login('k_cal');
select pg_temp.is_true($$select level = 1 and place is null from certificates$$, 'taking part in the first round');
reset role;
create temp table code_is as select code from certificates c join profiles p on p.id = c.user_id where p.username = 'k_ben'; grant select on code_is to anon;
select pg_temp.login(null); set role anon;
select pg_temp.is_true($$select (verify_certificate(code)->>'valid')::boolean and verify_certificate(code)->>'title' = 'Team cup' and verify_certificate(code)->>'place' = '2' from code_is$$, 'anyone can check the code');
reset role;
select pg_temp.is_true($$select count(distinct action) = 5 from audit_log where action like 'competition.%' and school_id = 'e0a00000-0000-4000-8000-000000000001'$$, 'confirming a team, judging, results, sending on and certificates are written down');
select pg_temp.is_true($$select bool_and(link ~ '^#[A-Za-z0-9/_.-]{1,200}$') and count(distinct kind) >= 5 from notifications where kind like 'competition.%' and user_id in (select id from profiles where username like 'k\_%')$$, 'people are told');

-- ---------- Leaving gives the team a new captain; deleting keeps the certificates ----------
set role authenticated;
select pg_temp.login('k_head');
insert into competitions (id, title, kind, visibility, school_id, status, team_max, starts_at, ends_at, created_by) values
  ('e1000000-0000-4000-8000-000000000003', 'School teams', 'project', 'school', 'e0a00000-0000-4000-8000-000000000001', 'published', 3, now() - interval '1 hour', now() + interval '1 day', auth.uid());
select pg_temp.login('k_ann'); select null from (select create_competition_team('e1000000-0000-4000-8000-000000000003', 'Waves')) x;
select pg_temp.login('k_ben'); select null from (select join_competition_team(pg_temp.code('Waves'))) x;
select pg_temp.login('k_dee'); select pg_temp.refused(format('select join_competition_team(%L)', pg_temp.code('Waves')), 'another school joins a school competition with a code');
select pg_temp.login('k_ann'); select null from (select leave_competition('e1000000-0000-4000-8000-000000000003')) x;
select pg_temp.login('k_ben'); select pg_temp.is_true($$select (my_competition_team('e1000000-0000-4000-8000-000000000003')->>'captain')::boolean$$, 'the team has a new captain');
select null from (select leave_competition('e1000000-0000-4000-8000-000000000003')) x;
reset role;
select pg_temp.is_true($$select count(*) = 0 from competition_teams where name = 'Waves'$$, 'an empty team is gone');
set role authenticated; select pg_temp.login('k_head');
select pg_temp.rows_are($$delete from competitions where id = 'e1000000-0000-4000-8000-000000000001'$$, 1, 'deleting the competition');
reset role; select pg_temp.login(null);
select pg_temp.is_true($$select count(*) = 4 and bool_and(competition_id is null and title = 'Team cup') from certificates where subject_id like 'competition:%'$$, 'the certificates stay');
delete from auth.users where email = 'k_head@test.local';
select pg_temp.is_true($$select created_by is null from competitions where id = 'e1000000-0000-4000-8000-000000000003'$$, 'a deleted organizer leaves no broken link');
delete from schools where slug in ('comp-a', 'comp-b');
delete from auth.users where email like 'k\_%@test.local';
select 'Competition tests passed';
