-- =====================================================================
-- Askolar 3.2, stage 2: the Competition Arena. Runs after the other tests (same database).
-- One story: a three-round cup with three schools and people without a school, from the public page to
-- certificates; then teams, judging fairness, prizes for people under 18, and what a visitor may see.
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
-- refused, and for the reason named (so a typo in the test cannot pass for a refusal)
create or replace function pg_temp.refused_with(q text, fragment text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then
    if position(lower(fragment) in lower(sqlerrm)) = 0 then raise exception 'TEST FAILED: % (refused, but with "%")', label, sqlerrm; end if;
    return;
  end;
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
create or replace function pg_temp.yes(v text, label text) returns void language plpgsql as $$
begin if v is distinct from 'true' then raise exception 'TEST FAILED: %', label; end if; end $$;
create or replace function pg_temp.cid(t text) returns uuid language sql security definer as $$ select id from public.competitions where title = t $$;
create or replace function pg_temp.eid(c uuid, u text) returns uuid language sql security definer as $$
  select e.id from public.competition_entries e join public.profiles p on p.id = e.user_id where e.competition_id = c and p.username = u $$;
create or replace function pg_temp.team(n text) returns public.competition_teams language sql security definer as $$ select * from public.competition_teams where name = n $$;
create or replace function pg_temp.members(n text) returns setof public.competition_entries language sql security definer as $$ select e.* from public.competition_entries e join public.competition_teams t on t.id = e.team_id where t.name = n $$;
create or replace function pg_temp.tid(n text) returns uuid language sql security definer as $$ select id from public.competition_teams where name = n $$;
create or replace function pg_temp.code(n text) returns text language sql security definer as $$ select code from public.competition_teams where name = n $$;
create or replace function pg_temp.uid(u text) returns uuid language sql security definer as $$ select id from public.profiles where username = u $$;
-- the first k questions (in the organizer's order) answered right (the right answer is always 1), the rest wrong
create or replace function pg_temp.answers(c uuid, k int) returns jsonb language sql security definer as $$
  select jsonb_object_agg(q.id::text, case when q.position <= k then '1' else '0' end) from public.competition_questions q where q.competition_id = c $$;
create or replace function pg_temp.rubric(c uuid, f numeric) returns jsonb language sql security definer as $$
  select jsonb_object_agg(k.id::text, round(k.points * f, 1)) from public.competition_criteria k where k.competition_id = c $$;
create or replace function pg_temp.age() returns void language sql security definer as $$ update public.competition_attempts set at = at - interval '1 minute' $$;
create or replace function pg_temp.play(t text, k int) returns void language plpgsql as $$
declare c uuid := pg_temp.cid(t);
begin perform public.start_competition(c); perform public.submit_competition(c, pg_temp.answers(c, k)); end $$;

-- ---------- People ----------
insert into schools (id, slug, name) values ('f0a00000-0000-4000-8000-000000000001', 'ar-a', 'Arena School A'), ('f0b00000-0000-4000-8000-000000000001', 'ar-b', 'Arena School B'), ('f0c00000-0000-4000-8000-000000000001', 'ar-c', 'Arena School C');
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'ar_', '')) || ' Surname'), '{"brana":true}'
from unnest(array['ar_admin', 'ar_ahead', 'ar_ateach', 'ar_bhead', 'ar_cteach', 'ar_dteach', 'ar_a1', 'ar_a2', 'ar_a3', 'ar_a4', 'ar_b1', 'ar_b2', 'ar_b3', 'ar_c1',
  'ar_i1', 'ar_i2', 'ar_i3', 'ar_i4', 'ar_i5', 'ar_adult', 'ar_parent']) n;
update profiles set role = 'admin', independent = true where username = 'ar_admin';
update profiles set role = 'teacher', school_id = 'f0a00000-0000-4000-8000-000000000001' where username in ('ar_ahead', 'ar_ateach');
update profiles set role = 'teacher', school_id = 'f0b00000-0000-4000-8000-000000000001' where username = 'ar_bhead';
update profiles set role = 'teacher', school_id = 'f0c00000-0000-4000-8000-000000000001' where username = 'ar_cteach';
update profiles set role = 'teacher', independent = true where username = 'ar_dteach';
update profiles set role = 'student', school_id = 'f0a00000-0000-4000-8000-000000000001' where username in ('ar_a1', 'ar_a2', 'ar_a3', 'ar_a4');
update profiles set role = 'student', school_id = 'f0b00000-0000-4000-8000-000000000001' where username in ('ar_b1', 'ar_b2', 'ar_b3');
update profiles set role = 'student', school_id = 'f0c00000-0000-4000-8000-000000000001' where username = 'ar_c1';
update profiles set role = 'student', independent = true where username in ('ar_i1', 'ar_i2', 'ar_i3', 'ar_i4', 'ar_i5', 'ar_adult');
update profiles set age_band = 'adult' where username = 'ar_adult';
update profiles set role = 'parent', independent = true where username = 'ar_parent';
select sync_role_memberships(id) from profiles where username like 'ar\_%';
insert into memberships (user_id, school_id, role) select id, school_id, 'school_admin' from profiles where username in ('ar_ahead', 'ar_bhead');
insert into guardianships (guardian_id, student_id, relation, status) select g.id, s.id, 'parent', 'active' from profiles g, profiles s where g.username = 'ar_parent' and s.username = 'ar_i2';
-- a group open to students and teachers (no school), and a club of school B led by a student
insert into communities (id, slug, name, kind, school_id, visibility) values ('f1000000-0000-4000-8000-000000000001', 'ar-group', 'Arena Group', 'group', null, 'public'), ('f1000000-0000-4000-8000-000000000002', 'ar-club-b', 'Arena Club B', 'club', 'f0b00000-0000-4000-8000-000000000001', 'public');
insert into community_members (community_id, user_id, role) select 'f1000000-0000-4000-8000-000000000001', id, case when username = 'ar_cteach' then 'leader' else 'member' end from profiles where username in ('ar_a2', 'ar_cteach', 'ar_dteach', 'ar_i3', 'ar_i4', 'ar_i5');
insert into community_members (community_id, user_id, role) select 'f1000000-0000-4000-8000-000000000002', id, case when username = 'ar_b1' then 'leader' else 'member' end from profiles where username in ('ar_b1', 'ar_b2', 'ar_b3');

set role authenticated;

-- ---------- 1. Templates: a quiz contest, a lab challenge, a hackathon, or the three-round cup ----------
select pg_temp.login('ar_ateach');
select pg_temp.refused_with($$select competition_from_template('quiz', 'Public by a teacher', 'f0a00000-0000-4000-8000-000000000001', 'public')$$, 'school admins', 'a teacher cannot start a public competition');
select pg_temp.is_true($$select competition_from_template('quiz', 'Arena school quiz', 'f0a00000-0000-4000-8000-000000000001', 'school') is not null$$, 'a teacher starts a quiz for their own school');
select pg_temp.login('ar_a1');
select pg_temp.refused($$select competition_from_template('quiz', 'A student quiz', null, 'public')$$, 'a student cannot start a competition');
select pg_temp.login('ar_admin');
select competition_from_template('cup', 'Arena cup', null, 'public');
select pg_temp.is_true($$select (select count(*) from competitions where title like 'Arena cup · %') = 3 and (select count(*) from competition_criteria where competition_id = pg_temp.cid('Arena cup · Final')) = 4$$, 'the cup is three rounds and the final has a rubric');
select pg_temp.is_true($$select (select kind from competitions where title = 'Arena cup · Qualifier') = 'quiz' and (select kind from competitions where title = 'Arena cup · Lab challenge') = 'lab' and (select previous_id from competitions where title = 'Arena cup · Final') = pg_temp.cid('Arena cup · Lab challenge')$$, 'quiz, then lab, then project, each linked to the one before');
select pg_temp.is_true($$select status = 'draft' from competitions where title = 'Arena cup · Qualifier'$$, 'a template starts as a draft');
select pg_temp.refused_with($$select open_competition_round(pg_temp.cid('Arena cup · Qualifier'))$$, 'at least one question', 'a quiz without questions cannot open');
select pg_temp.refused_with($$select open_competition_round(pg_temp.cid('Arena cup · Lab challenge'))$$, 'set the target', 'a lab challenge without a target cannot open');
select pg_temp.refused($$select competition_from_template('cup', 'Arena bad', null, 'public', null, 4, 2)$$, 'a team cannot be smaller than the minimum');

-- the rounds, the questions, the prizes and the sponsors
update competitions set starts_at = now() - interval '1 hour', ends_at = now() + interval '1 day', minutes = 20 where id = pg_temp.cid('Arena cup · Qualifier');
insert into competition_questions (competition_id, position, prompt, options, points) select pg_temp.cid('Arena cup · Qualifier'), n, 'Question ' || n, array['a', 'b', 'c'], 1 from generate_series(1, 8) n;
insert into competition_keys (question_id, correct) select id, 1 from competition_questions where competition_id = pg_temp.cid('Arena cup · Qualifier');
insert into competition_prizes (competition_id, place, title, details) values
  (pg_temp.cid('Arena cup · Qualifier'), 1, 'Gold trophy', 'A trophy and a lab kit'), (pg_temp.cid('Arena cup · Qualifier'), 2, 'Silver medal', ''), (pg_temp.cid('Arena cup · Qualifier'), 3, 'Bronze medal', ''), (pg_temp.cid('Arena cup · Qualifier'), 4, 'Special mention', '');
insert into competition_sponsors (competition_id, name, url) values (pg_temp.cid('Arena cup · Qualifier'), 'Askolar Labs', 'https://example.org/askolar-labs');
select pg_temp.refused($$insert into competition_sponsors (competition_id, name, url) values (pg_temp.cid('Arena cup · Qualifier'), 'Plain web', 'http://example.org')$$, 'a sponsor link must be https');
select pg_temp.refused_with($$insert into competition_prizes (competition_id, place, title) values (pg_temp.cid('Arena cup · Final'), 1, 'On a later round')$$, 'first round', 'prizes belong to the first round');
select pg_temp.refused($$insert into competition_prizes (competition_id, place, title) values (pg_temp.cid('Arena cup · Qualifier'), 1, 'Again')$$, 'two prizes for one place');
update competitions set banner_url = 'https://example.org/banner.png', eligibility = 'Students from Grade 7 to 12 in any school, and students without one' where id = pg_temp.cid('Arena cup · Qualifier');
select pg_temp.refused($$update competitions set banner_url = 'javascript:alert(1)' where id = pg_temp.cid('Arena cup · Qualifier')$$, 'a banner must be an https link');
-- this round is written as one made before the rule that rounds with prizes are never four-choice quizzes
create or replace function pg_temp.backdate(c uuid) returns void language sql security definer as $$ select set_config('askolar.compete', '1', true); update public.competitions set created_at = timestamptz '2026-12-20' where id = c; select set_config('askolar.compete', '', true) $$;
select pg_temp.backdate(pg_temp.cid('Arena cup · Qualifier'));
select open_competition_round(pg_temp.cid('Arena cup · Qualifier'));
select pg_temp.is_true($$select status = 'published' from competitions where title = 'Arena cup · Qualifier'$$, 'the organizer opens the first round');

-- ---------- 2. The public page: a visitor sees public fields only ----------
select pg_temp.login(null); set role anon;
select pg_temp.is_true($$select competition_public(pg_temp.cid('Arena cup · Qualifier')) ->> 'title' = 'Arena cup · Qualifier'$$, 'a visitor opens the competition page');
select pg_temp.is_true($$select jsonb_array_length(competition_public(pg_temp.cid('Arena cup · Qualifier')) -> 'prizes') = 4 and jsonb_array_length(competition_public(pg_temp.cid('Arena cup · Qualifier')) -> 'sponsors') = 1 and jsonb_array_length(competition_public(pg_temp.cid('Arena cup · Qualifier')) -> 'rounds') = 1$$, 'the prizes and the sponsors are listed before anyone enters, and rounds that are still drafts stay hidden');
select pg_temp.is_true($$select not (competition_public(pg_temp.cid('Arena cup · Qualifier')) ?| array['created_by', 'questions', 'keys', 'entries', 'lab_target'])$$, 'no private field is on the public page');
select pg_temp.is_true($$select competition_public(pg_temp.cid('Arena cup · Final')) is null$$, 'a draft round is not public');
select pg_temp.is_true($$select competition_public(pg_temp.cid('Arena school quiz')) is null$$, 'a competition for one school is not public');
select pg_temp.is_true($$select count(*) = 0 from competition_entries$$, 'a visitor sees none of entries');
select pg_temp.is_true($$select count(*) = 0 from competition_keys$$, 'a visitor sees none of the answers');
select pg_temp.refused($$select * from competition_lab_keys$$, 'a visitor reads lab targets');
select pg_temp.refused($$select enter_competition(pg_temp.cid('Arena cup · Qualifier'))$$, 'a visitor enters without an account');
select pg_temp.refused($$select competition_awards_for(pg_temp.cid('Arena cup · Qualifier'))$$, 'a visitor lists awards');
select pg_temp.refused($$select competition_my_questions(pg_temp.cid('Arena cup · Qualifier'))$$, 'a visitor opens the questions');
select pg_temp.is_true($$select jsonb_typeof(competition_past_winners(5)) = 'array' and jsonb_typeof(competition_wins('f0a00000-0000-4000-8000-000000000001', null)) = 'array'$$, 'a visitor sees past winners and a school''s wins');
set role authenticated;

-- ---------- 3. Entering: for yourself, for a club, or for your school ----------
select pg_temp.login('ar_bhead');
select set_school_competing('f0b00000-0000-4000-8000-000000000001', false);
select pg_temp.login('ar_b2');
select pg_temp.refused_with($$select set_school_competing('f0b00000-0000-4000-8000-000000000001', true)$$, 'admins', 'a student cannot change the school''s setting');
select pg_temp.login('ar_b1');
select pg_temp.refused_with($$select enter_competition(pg_temp.cid('Arena cup · Qualifier'), 'school')$$, 'not allowed', 'a school that does not allow it cannot be entered for');
select pg_temp.refused_with($$select enter_competition(pg_temp.cid('Arena cup · Qualifier'), 'club', 'f1000000-0000-4000-8000-000000000002')$$, 'not allowed', 'nor can its club');
select pg_temp.login('ar_bhead'); select set_school_competing('f0b00000-0000-4000-8000-000000000001', true);
select pg_temp.login('ar_b1'); select enter_competition(pg_temp.cid('Arena cup · Qualifier'), 'school');
select pg_temp.is_true($$select school_id = 'f0b00000-0000-4000-8000-000000000001' from competition_entries where user_id = pg_temp.uid('ar_b1') and competition_id = pg_temp.cid('Arena cup · Qualifier')$$, 'a student enters for the school');
select pg_temp.login('ar_a1'); select enter_competition(pg_temp.cid('Arena cup · Qualifier'), 'school');
select pg_temp.login('ar_a3'); select join_competition(pg_temp.cid('Arena cup · Qualifier'), true);
select pg_temp.is_true($$select school_id is not null from competition_entries where user_id = pg_temp.uid('ar_a3') and competition_id = pg_temp.cid('Arena cup · Qualifier')$$, 'the older call still enters for the school');
select pg_temp.login('ar_c1'); select enter_competition(pg_temp.cid('Arena cup · Qualifier'), 'school');
select pg_temp.login('ar_a2');
select pg_temp.refused_with($$select enter_competition(pg_temp.cid('Arena cup · Qualifier'), 'club', 'f1000000-0000-4000-8000-000000000002')$$, 'join the club', 'someone outside the club cannot enter for it');
select enter_competition(pg_temp.cid('Arena cup · Qualifier'), 'club', 'f1000000-0000-4000-8000-000000000001');
select pg_temp.is_true($$select community_id is not null and school_id is null from competition_entries where user_id = pg_temp.uid('ar_a2') and competition_id = pg_temp.cid('Arena cup · Qualifier')$$, 'a club entry counts for the club only');
select pg_temp.is_true($$select count(*) = 1 from my_competition_clubs() where name = 'Arena Group'$$, 'a student sees the clubs they can compete for');
select pg_temp.login('ar_i1');
select pg_temp.refused_with($$select enter_competition(pg_temp.cid('Arena cup · Qualifier'), 'school')$$, 'not in a school', 'a person without a school cannot enter for one');
select pg_temp.refused($$select enter_competition(pg_temp.cid('Arena cup · Qualifier'), 'planet')$$, 'an unknown side');
select enter_competition(pg_temp.cid('Arena cup · Qualifier'), 'self');
select pg_temp.is_true($$select enter_competition(pg_temp.cid('Arena cup · Qualifier')) = pg_temp.eid(pg_temp.cid('Arena cup · Qualifier'), 'ar_i1')$$, 'entering twice gives the same entry');
select pg_temp.is_true($$select (select count(*) from competition_entries where competition_id = pg_temp.cid('Arena cup · Qualifier') and user_id = pg_temp.uid('ar_i1')) = 1$$, 'one entry for each person');
select pg_temp.login('ar_i2'); select enter_competition(pg_temp.cid('Arena cup · Qualifier'));
select pg_temp.login('ar_adult'); select enter_competition(pg_temp.cid('Arena cup · Qualifier'));
select pg_temp.login('ar_admin');
select pg_temp.refused_with($$select enter_competition(pg_temp.cid('Arena cup · Qualifier'))$$, 'you run this', 'an organizer cannot compete');

-- ---------- 4. Fair play: a different order for everyone, one clock, limits ----------
select pg_temp.login('ar_a1');
select pg_temp.is_true($$select count(*) = 0 from competition_my_questions(pg_temp.cid('Arena cup · Qualifier'))$$, 'no questions before the clock starts');
select start_competition(pg_temp.cid('Arena cup · Qualifier'));
select pg_temp.is_true($$select count(*) = 8 from competition_my_questions(pg_temp.cid('Arena cup · Qualifier'))$$, 'the questions open once the clock starts');
select (select string_agg(id::text, ',' order by position) from competition_my_questions(pg_temp.cid('Arena cup · Qualifier'))) as ord \gset a1_
select pg_temp.is_true($$select (select string_agg(id::text, ',' order by position) from competition_my_questions(pg_temp.cid('Arena cup · Qualifier'))) = (select string_agg(id::text, ',' order by position) from competition_my_questions(pg_temp.cid('Arena cup · Qualifier')))$$, 'a person always sees the same order');
select pg_temp.login('ar_a2'); select start_competition(pg_temp.cid('Arena cup · Qualifier'));
select (select string_agg(id::text, ',' order by position) from competition_my_questions(pg_temp.cid('Arena cup · Qualifier'))) as ord \gset a2_
select (:'a1_ord' <> :'a2_ord')::text as differ \gset
select pg_temp.yes(:'differ', 'questions come in a different order for each entrant');
select pg_temp.is_true($$select count(*) = 0 from competition_keys$$, 'an entrant cannot read the answers');
select pg_temp.login('ar_a1'); select submit_competition(pg_temp.cid('Arena cup · Qualifier'), pg_temp.answers(pg_temp.cid('Arena cup · Qualifier'), 8));
select pg_temp.login('ar_a2'); select submit_competition(pg_temp.cid('Arena cup · Qualifier'), pg_temp.answers(pg_temp.cid('Arena cup · Qualifier'), 4));
select pg_temp.login('ar_i2'); select pg_temp.play('Arena cup · Qualifier', 7);
select pg_temp.login('ar_adult'); select pg_temp.play('Arena cup · Qualifier', 6);
select pg_temp.login('ar_i1'); select pg_temp.play('Arena cup · Qualifier', 5);
select pg_temp.login('ar_b1'); select pg_temp.play('Arena cup · Qualifier', 3);
select pg_temp.login('ar_c1'); select pg_temp.play('Arena cup · Qualifier', 2);
select pg_temp.login('ar_a3'); select pg_temp.play('Arena cup · Qualifier', 1);
select pg_temp.login('ar_a1');
select pg_temp.is_true($$select score = 8 and max_score = 8 from competition_entries where user_id = pg_temp.uid('ar_a1') and competition_id = pg_temp.cid('Arena cup · Qualifier')$$, 'the database marks the quiz');
select pg_temp.rows_are($$update competition_entries set score = 100 where user_id = auth.uid()$$, 0, 'an entrant writes their own score');
select pg_temp.refused($$insert into competition_awards (competition_id, prize_title, place, user_id, route) values (pg_temp.cid('Arena cup · Qualifier'), 'Mine', 1, auth.uid(), 'self')$$, 'an entrant writes an award');
select pg_temp.refused($$insert into competition_attempts (competition_id, user_id, kind) values (pg_temp.cid('Arena cup · Qualifier'), auth.uid(), 'start')$$, 'an entrant writes an attempt');

-- a limit on opening quizzes: five in ten minutes
select pg_temp.login('ar_admin');
insert into competitions (title, kind, visibility, status, starts_at, ends_at, created_by) select 'Arena rl' || n, 'quiz', 'public', 'published', now() - interval '1 hour', now() + interval '1 day', auth.uid() from generate_series(1, 6) n;
select pg_temp.login('ar_i3');
select enter_competition(id) from competitions where title like 'Arena rl%';
select start_competition(id) from competitions where title in ('Arena rl1', 'Arena rl2', 'Arena rl3', 'Arena rl4', 'Arena rl5');
select pg_temp.refused_with($$select start_competition(pg_temp.cid('Arena rl6'))$$, 'wait a few minutes', 'opening many quizzes quickly is limited');

-- ---------- 5. The boards: people, clubs and schools; a child is a first name and an initial ----------
select pg_temp.login(null); set role anon;
select pg_temp.is_true($$select competition_boards(pg_temp.cid('Arena cup · Qualifier')) -> 'people' -> 0 ->> 'name' = 'A1 S.'$$, 'a child is shown as first name and initial');
select pg_temp.is_true($$select competition_public(pg_temp.cid('Arena cup · Qualifier'))::text not like '%Surname%'$$, 'no child''s full name is on the public page');
select pg_temp.is_true($$select competition_boards(pg_temp.cid('Arena cup · Qualifier')) -> 'schools' -> 0 ->> 'name' = 'Arena School A' and (competition_boards(pg_temp.cid('Arena cup · Qualifier')) -> 'schools' -> 0 ->> 'points')::numeric = 9$$, 'the school board counts the best scores, with the school''s full name');
select pg_temp.is_true($$select jsonb_array_length(competition_boards(pg_temp.cid('Arena cup · Qualifier')) -> 'schools') = 3 and competition_boards(pg_temp.cid('Arena cup · Qualifier')) -> 'clubs' -> 0 ->> 'name' = 'Arena Group'$$, 'three schools and one club are on the boards');
select pg_temp.is_true($$select (competition_boards(pg_temp.cid('Arena cup · Qualifier')) -> 'people' -> 2 ->> 'school') is null$$, 'people without a school have none');
set role authenticated;

-- ---------- 6. Round 1 ends: results, then the best go on by rank ----------
select pg_temp.login('ar_admin');
update competitions set ends_at = now() - interval '1 minute' where id = pg_temp.cid('Arena cup · Qualifier');
select pg_temp.is_true($$select (publish_competition(pg_temp.cid('Arena cup · Qualifier')) ->> 'last_round') = 'false' and (publish_competition(pg_temp.cid('Arena cup · Qualifier')) ->> 'certificates') = '0'$$, 'publishing a round that is not the last gives results only');
select pg_temp.is_true($$select results_at is not null from competitions where title = 'Arena cup · Qualifier'$$, 'the results of round one are out');
-- round two: the lab challenge
update competitions set lab_id = 'physics-pendulum', lab_goal = 'Make the pendulum swing once every 2 seconds.', lab_unit = 's', starts_at = now() - interval '30 seconds', ends_at = now() + interval '2 days', minutes = 30 where id = pg_temp.cid('Arena cup · Lab challenge');
insert into competition_lab_keys (competition_id, target, tolerance) values (pg_temp.cid('Arena cup · Lab challenge'), 2.0, 0.1);
select open_competition_round(pg_temp.cid('Arena cup · Lab challenge'));
select pg_temp.is_true($$select not (competition_public(pg_temp.cid('Arena cup · Lab challenge')) -> 'lab' ? 'target') and (competition_public(pg_temp.cid('Arena cup · Lab challenge')) -> 'lab' ->> 'goal') like 'Make the pendulum%'$$, 'the public page names the goal but never the target');
select pg_temp.is_true($$select advance_competition(pg_temp.cid('Arena cup · Qualifier'), 5) = 5$$, 'the top five go on by rank');
select pg_temp.is_true($$select count(*) = 0 from competition_entries where competition_id = pg_temp.cid('Arena cup · Lab challenge') and user_id in (pg_temp.uid('ar_b1'), pg_temp.uid('ar_c1'), pg_temp.uid('ar_a3'))$$, 'the others stay behind');
select pg_temp.is_true($$select school_id is not null from competition_entries where competition_id = pg_temp.cid('Arena cup · Lab challenge') and user_id = pg_temp.uid('ar_a1')$$, 'a school entry stays a school entry');
select pg_temp.is_true($$select community_id is not null from competition_entries where competition_id = pg_temp.cid('Arena cup · Lab challenge') and user_id = pg_temp.uid('ar_a2')$$, 'and a club entry stays a club entry');
select pg_temp.refused_with($$select enter_competition(pg_temp.cid('Arena cup · Lab challenge'))$$, 'round before', 'nobody enters a later round directly');

-- ---------- 7. The lab challenge: a number checked against the target, a few tries ----------
select pg_temp.login('ar_a1');
select pg_temp.refused_with($$select submit_lab_result(pg_temp.cid('Arena cup · Lab challenge'), 2.0)$$, 'open the challenge', 'the challenge is opened first');
select pg_temp.is_true($$select count(*) = 0 from competition_lab_keys$$, 'an entrant cannot read the target');
select pg_temp.refused_with($$select submit_competition(pg_temp.cid('Arena cup · Lab challenge'), '{}')$$, 'lab challenge page', 'a lab challenge is not handed in like a quiz');
select start_competition(pg_temp.cid('Arena cup · Lab challenge'));
select pg_temp.is_true($$select (submit_lab_result(pg_temp.cid('Arena cup · Lab challenge'), 2.05) ->> 'hit') = 'true'$$, 'a result inside the tolerance is a hit');
select pg_temp.refused_with($$select submit_lab_result(pg_temp.cid('Arena cup · Lab challenge'), 2.1)$$, 'a few seconds', 'tries cannot come in a rush');
select pg_temp.age();
select pg_temp.is_true($$select (submit_lab_result(pg_temp.cid('Arena cup · Lab challenge'), 2.6) ->> 'score')::numeric = 0 and (select score from competition_entries where competition_id = pg_temp.cid('Arena cup · Lab challenge') and user_id = auth.uid()) = 100$$, 'a bad try does not lower the best one');
select pg_temp.age();
select submit_lab_result(pg_temp.cid('Arena cup · Lab challenge'), 2.3);
select pg_temp.age();
select pg_temp.refused_with($$select submit_lab_result(pg_temp.cid('Arena cup · Lab challenge'), 2.0)$$, 'all 3 tries', 'the tries run out');
select pg_temp.login('ar_i2'); select start_competition(pg_temp.cid('Arena cup · Lab challenge')); select submit_lab_result(pg_temp.cid('Arena cup · Lab challenge'), 2.2);
select pg_temp.is_true($$select score = 75 from competition_entries where competition_id = pg_temp.cid('Arena cup · Lab challenge') and user_id = auth.uid()$$, 'marks fall away from the target');
select pg_temp.login('ar_adult'); select start_competition(pg_temp.cid('Arena cup · Lab challenge')); select submit_lab_result(pg_temp.cid('Arena cup · Lab challenge'), 2.1);
select pg_temp.login('ar_i1'); select start_competition(pg_temp.cid('Arena cup · Lab challenge')); select submit_lab_result(pg_temp.cid('Arena cup · Lab challenge'), 1.5);
select pg_temp.login('ar_a2'); select start_competition(pg_temp.cid('Arena cup · Lab challenge')); select submit_lab_result(pg_temp.cid('Arena cup · Lab challenge'), 2.4);

-- ---------- 8. Round two ends; the organizer picks who goes to the final ----------
select pg_temp.login('ar_admin');
update competitions set ends_at = now() - interval '1 second' where id = pg_temp.cid('Arena cup · Lab challenge');
select publish_competition(pg_temp.cid('Arena cup · Lab challenge'));
update competitions set starts_at = now(), ends_at = now() + interval '3 days' where id = pg_temp.cid('Arena cup · Final');
select open_competition_round(pg_temp.cid('Arena cup · Final'));
select pg_temp.is_true($$select advance_competition_pick(pg_temp.cid('Arena cup · Lab challenge'), array[pg_temp.eid(pg_temp.cid('Arena cup · Qualifier'), 'ar_b1')]) = 0$$, 'someone who was not in this round cannot be picked');
select pg_temp.is_true($$select advance_competition_pick(pg_temp.cid('Arena cup · Lab challenge'), array[pg_temp.eid(pg_temp.cid('Arena cup · Lab challenge'), 'ar_a1'), pg_temp.eid(pg_temp.cid('Arena cup · Lab challenge'), 'ar_i2'), pg_temp.eid(pg_temp.cid('Arena cup · Lab challenge'), 'ar_adult'), pg_temp.eid(pg_temp.cid('Arena cup · Lab challenge'), 'ar_i1')]) = 4$$, 'the organizer picks four for the final');
select pg_temp.is_true($$select count(*) = 0 from competition_entries where competition_id = pg_temp.cid('Arena cup · Final') and user_id = pg_temp.uid('ar_a2')$$, 'the one who was not picked stays behind');
select pg_temp.login('ar_a2');
select pg_temp.refused($$select advance_competition_pick(pg_temp.cid('Arena cup · Lab challenge'), array[pg_temp.eid(pg_temp.cid('Arena cup · Lab challenge'), 'ar_a2')])$$, 'an entrant sends themselves on');

-- ---------- 9. The final: judged with a rubric; nobody judges their own school or club ----------
select pg_temp.login('ar_a1'); select submit_competition(pg_temp.cid('Arena cup · Final'), '{}', 'https://example.org/a1', 'A1 project');
select pg_temp.login('ar_i2'); select submit_competition(pg_temp.cid('Arena cup · Final'), '{}', 'https://example.org/i2', '');
select pg_temp.login('ar_adult'); select submit_competition(pg_temp.cid('Arena cup · Final'), '{}', 'https://example.org/adult', '');
select pg_temp.login('ar_i1'); select submit_competition(pg_temp.cid('Arena cup · Final'), '{}', 'https://example.org/i1', '');
select pg_temp.login('ar_admin');
select pg_temp.refused_with($$select add_competition_judge(pg_temp.cid('Arena cup · Final'), 'ar_a1')$$, 'teachers', 'a student cannot judge');
select add_competition_judge(pg_temp.cid('Arena cup · Final'), 'ar_cteach');
select add_competition_judge(pg_temp.cid('Arena cup · Final'), 'ar_ateach');
select pg_temp.is_true($$select count(*) = 2 from competition_judges_for(pg_temp.cid('Arena cup · Final'))$$, 'the organizer sees the judges');
select pg_temp.login('ar_a2');
select pg_temp.is_true($$select count(*) = 0 from competition_judge_queue(pg_temp.cid('Arena cup · Final'))$$, 'an entrant sees no judging queue');
select pg_temp.login('ar_ateach');
select pg_temp.is_true($$select count(*) = 4 and count(*) filter (where blocked is not null) = 1 from competition_judge_queue(pg_temp.cid('Arena cup · Final'))$$, 'a judge sees every entry and which one is their own school''s');
select pg_temp.is_true($$select pg_get_function_result('public.competition_judge_queue(uuid)'::regprocedure) not ilike '%name%' and pg_get_function_result('public.competition_judge_queue(uuid)'::regprocedure) not ilike '%school%' and pg_get_function_result('public.competition_judge_queue(uuid)'::regprocedure) not ilike '%user%'$$, 'the judge''s list has no names, no schools and no accounts');
select pg_temp.refused_with($$select judge_competition_rubric(pg_temp.eid(pg_temp.cid('Arena cup · Final'), 'ar_a1'), pg_temp.rubric(pg_temp.cid('Arena cup · Final'), 1))$$, 'own school', 'nobody judges their own school');
select pg_temp.refused_with($$select judge_competition_entry(pg_temp.eid(pg_temp.cid('Arena cup · Final'), 'ar_i2'), 50)$$, 'rubric', 'a round with a rubric is judged with it');
select pg_temp.refused_with($$select judge_competition_rubric(pg_temp.eid(pg_temp.cid('Arena cup · Final'), 'ar_i2'), '{}')$$, 'every part', 'every part of the rubric needs marks');
select pg_temp.refused_with($$select judge_competition_rubric(pg_temp.eid(pg_temp.cid('Arena cup · Final'), 'ar_i2'), pg_temp.rubric(pg_temp.cid('Arena cup · Final'), 1.5))$$, 'out of', 'marks above the points are refused');
select judge_competition_rubric(pg_temp.eid(pg_temp.cid('Arena cup · Final'), 'ar_i2'), pg_temp.rubric(pg_temp.cid('Arena cup · Final'), 0.7));
select pg_temp.login('ar_a1');
select pg_temp.refused($$select judge_competition_rubric(pg_temp.eid(pg_temp.cid('Arena cup · Final'), 'ar_i2'), pg_temp.rubric(pg_temp.cid('Arena cup · Final'), 1))$$, 'an entrant judges');
select pg_temp.login('ar_admin');
select judge_competition_rubric(pg_temp.eid(pg_temp.cid('Arena cup · Final'), 'ar_a1'), pg_temp.rubric(pg_temp.cid('Arena cup · Final'), 0.9));
select judge_competition_rubric(pg_temp.eid(pg_temp.cid('Arena cup · Final'), 'ar_i2'), pg_temp.rubric(pg_temp.cid('Arena cup · Final'), 0.9));
select judge_competition_rubric(pg_temp.eid(pg_temp.cid('Arena cup · Final'), 'ar_adult'), pg_temp.rubric(pg_temp.cid('Arena cup · Final'), 0.7));
select judge_competition_rubric(pg_temp.eid(pg_temp.cid('Arena cup · Final'), 'ar_i1'), pg_temp.rubric(pg_temp.cid('Arena cup · Final'), 0.6));
select pg_temp.is_true($$select score = 80 from competition_entries where competition_id = pg_temp.cid('Arena cup · Final') and user_id = pg_temp.uid('ar_i2')$$, 'two judges: the average counts');
select pg_temp.refused_with($$update competition_criteria set points = 50 where competition_id = pg_temp.cid('Arena cup · Final')$$, 'judging has started', 'the rubric is locked once marks exist');
select pg_temp.refused_with($$select publish_competition(pg_temp.cid('Arena cup · Final'))$$, 'still hand in', 'results wait until the round has ended');
update competitions set ends_at = now() where id = pg_temp.cid('Arena cup · Final');
select pg_temp.login('ar_ateach'); select pg_temp.refused($$select publish_competition(pg_temp.cid('Arena cup · Final'))$$, 'a judge publishes');
select pg_temp.login('ar_admin');

-- ---------- 10. Results, certificates, badges and prizes in one step ----------
select pg_temp.is_true($$select (publish_competition(pg_temp.cid('Arena cup · Final')) ->> 'certificates') = '8'$$, 'one step: results, eight certificates');
select pg_temp.is_true($$select (publish_competition(pg_temp.cid('Arena cup · Final')) ->> 'certificates') = '0' and issue_competition_certificates(pg_temp.cid('Arena cup · Final')) = 0$$, 'doing it again changes nothing');
select pg_temp.refused($$update competition_prizes set title = 'Fixed later' where competition_id = pg_temp.cid('Arena cup · Qualifier') and place = 1$$, 'a prize changes after the results');
reset role;
select pg_temp.is_true($$select count(*) = 8 from certificates where competition_id = pg_temp.cid('Arena cup · Final')$$, 'everyone who took part has a certificate');
select pg_temp.is_true($$select (select level from certificates where user_id = pg_temp.uid('ar_a1') and competition_id is not null) = 3 and (select place from certificates where user_id = pg_temp.uid('ar_a1') and competition_id is not null) = 1$$, 'the winner has a first-place certificate');
select pg_temp.is_true($$select (select level from certificates where user_id = pg_temp.uid('ar_i1') and competition_id is not null) = 2 and (select level from certificates where user_id = pg_temp.uid('ar_a2') and competition_id is not null) = 1 and (select level from certificates where user_id = pg_temp.uid('ar_c1') and competition_id is not null) = 1$$, 'a finalist, a round-two player and a round-one player each have the right level');
select pg_temp.is_true($$select (select count(*) from badges where competition_id = pg_temp.cid('Arena cup · Final')) = 4 and (select name from badges where user_id = pg_temp.uid('ar_a1') and competition_id is not null) like 'Winner: %'$$, 'badges go to the winners and the finalist');
select pg_temp.is_true($$select (verify_certificate((select code from certificates where user_id = pg_temp.uid('ar_a1') and competition_id is not null)) ->> 'valid') = 'true'$$, 'anyone can check a certificate''s code');
select pg_temp.is_true($$select (select route from competition_awards where place = 1) = 'school' and (select route from competition_awards where place = 2) = 'parent' and (select route from competition_awards where place = 3) = 'self' and (select route from competition_awards where place = 4) = 'hold'$$, 'a prize for someone under 18 goes through the school or a parent; only an adult gets it directly');
select pg_temp.is_true($$select (select guardian_id from competition_awards where place = 2) = pg_temp.uid('ar_parent') and (select school_id from competition_awards where place = 1) = 'f0a00000-0000-4000-8000-000000000001'$$, 'the route names the parent or the school');
set role authenticated;

-- who sees the prizes: the winner, the parent, the school admin; the organizer hands them over
select pg_temp.login('ar_parent');
select pg_temp.is_true($$select count(*) = 1 and bool_and(route = 'parent') and bool_and(for_name = 'I2 S.') from my_competition_awards()$$, 'a parent sees their child''s prize');
select pg_temp.login('ar_ahead');
select pg_temp.is_true($$select count(*) = 1 and bool_and(route = 'school') from my_competition_awards()$$, 'the school''s admin sees the prize that goes through the school');
select pg_temp.login('ar_a3'); select pg_temp.is_true($$select count(*) = 0 from my_competition_awards()$$, 'someone else sees none');
select pg_temp.is_true($$select count(*) = 0 from competition_awards_for(pg_temp.cid('Arena cup · Final')) $$, 'a student sees no award list');
select pg_temp.is_true($$select count(*) = 0 from competition_results_for(pg_temp.cid('Arena cup · Final'))$$, 'a student exports nothing');
select pg_temp.login('ar_admin');
select pg_temp.is_true($$select count(*) = 4 from competition_awards_for(pg_temp.cid('Arena cup · Final'))$$, 'the organizer lists the prizes');
select pg_temp.is_true($$select count(*) >= 4 and bool_or(prize = 'Gold trophy') from competition_results_for(pg_temp.cid('Arena cup · Final'))$$, 'the organizer exports the results');
select mark_competition_award(id) from competition_awards_for(pg_temp.cid('Arena cup · Final')) where place = 3;
select pg_temp.is_true($$select status = 'handed_over' from competition_awards_for(pg_temp.cid('Arena cup · Final')) where place = 3$$, 'a prize is marked handed over');
select pg_temp.login('ar_a1'); select pg_temp.refused($$select mark_competition_award(id) from competition_awards$$, 'a student marks a prize handed over');

-- the public sees the winners and each school's wins, with first names and initials
select pg_temp.login(null); set role anon;
select pg_temp.is_true($$select competition_public(pg_temp.cid('Arena cup · Final')) -> 'winners' -> 0 ->> 'name' = 'A1 S.' and jsonb_array_length(competition_public(pg_temp.cid('Arena cup · Final')) -> 'winners') = 3$$, 'the public page shows the winners');
select pg_temp.is_true($$select competition_past_winners(5)::text like '%Arena cup · Final%' and competition_past_winners(5)::text not like '%Surname%'$$, 'past winners are listed without full names');
select pg_temp.is_true($$select jsonb_array_length(competition_wins('f0a00000-0000-4000-8000-000000000001', null)) >= 2 and competition_wins('f0a00000-0000-4000-8000-000000000001', null)::text like '%Arena School A%'$$, '"Our wins" for a school');
select pg_temp.is_true($$select jsonb_array_length(competition_wins('f0c00000-0000-4000-8000-000000000001', null)) = 0$$, 'a school that did not place has none');
set role authenticated;

-- ---------- 11. Teams of three to five, a coach, and the school or club confirms ----------
select pg_temp.login('ar_admin');
select competition_from_template('hackathon', 'Arena hack', null, 'public');
update competitions set starts_at = now() - interval '1 hour', ends_at = now() + interval '5 days' where id = pg_temp.cid('Arena hack');
select pg_temp.is_true($$select team_min = 3 and team_max = 5 from competitions where id = pg_temp.cid('Arena hack')$$, 'a hackathon is for teams of three to five');
select open_competition_round(pg_temp.cid('Arena hack'));
select pg_temp.refused($$update competitions set team_min = 9 where id = pg_temp.cid('Arena hack')$$, 'a team minimum above the maximum');
select pg_temp.login('ar_a1'); select make_competition_team(pg_temp.cid('Arena hack'), 'Falcons', 'school');
select pg_temp.login('ar_a2'); select join_competition_team(pg_temp.code('Falcons'));
select pg_temp.login('ar_b1'); select pg_temp.refused_with($$select join_competition_team(pg_temp.code('Falcons'))$$, 'only people of that school', 'only the school''s own students join its team');
select pg_temp.login('ar_ateach');
select pg_temp.refused_with($$select confirm_competition_team(pg_temp.tid('Falcons'))$$, 'at least 3', 'a team that is too small is not confirmed');
select pg_temp.login('ar_a3'); select join_competition_team(pg_temp.code('Falcons'));
select pg_temp.login('ar_a1');
select pg_temp.refused_with($$select submit_competition(pg_temp.cid('Arena hack'), '{}', 'https://example.org/falcons')$$, 'confirm the team', 'a school team cannot hand in before it is confirmed');
select pg_temp.login('ar_a2'); select pg_temp.refused_with($$select confirm_competition_team(pg_temp.tid('Falcons'))$$, 'only a teacher', 'a team member cannot confirm their own team');
select pg_temp.login('ar_bhead'); select pg_temp.refused_with($$select confirm_competition_team(pg_temp.tid('Falcons'))$$, 'only a teacher', 'a teacher of another school cannot confirm it');
select pg_temp.login('ar_ateach');
select pg_temp.is_true($$select count(*) = 1 from competition_teams_to_confirm() where team = 'Falcons' and not confirmed$$, 'the teacher sees the team waiting');
select confirm_competition_team(pg_temp.tid('Falcons'));
select pg_temp.is_true($$select (pg_temp.team('Falcons')).confirmed_at is not null and (pg_temp.team('Falcons')).coach_id = pg_temp.uid('ar_ateach')$$, 'the teacher confirms and coaches');
select pg_temp.login('ar_a4'); select join_competition_team(pg_temp.code('Falcons'));
select pg_temp.is_true($$select (pg_temp.team('Falcons')).confirmed_at is null$$, 'a new member means the team is confirmed again');
select pg_temp.login('ar_ahead');
select pg_temp.refused_with($$select confirm_competition_team(pg_temp.tid('Falcons'), pg_temp.uid('ar_bhead'))$$, 'coach must be a teacher of the team', 'the coach is from the team''s own school');
select confirm_competition_team(pg_temp.tid('Falcons'), pg_temp.uid('ar_ateach'));
select pg_temp.login('ar_a1'); select submit_competition(pg_temp.cid('Arena hack'), '{}', 'https://example.org/falcons', 'Our water filter');
select pg_temp.is_true($$select count(*) = 4 and bool_and(status = 'submitted') from pg_temp.members('Falcons')$$, 'the captain hands in once for the whole team');
-- people without a school make their own team: nobody needs to confirm it, but it needs three
select pg_temp.login('ar_i1'); select make_competition_team(pg_temp.cid('Arena hack'), 'Free Birds', 'self');
select pg_temp.refused_with($$select submit_competition(pg_temp.cid('Arena hack'), '{}', 'https://example.org/birds')$$, 'at least 3', 'a team that is too small cannot hand in');
select pg_temp.login('ar_i2'); select join_competition_team(pg_temp.code('Free Birds'));
select pg_temp.login('ar_adult'); select join_competition_team(pg_temp.code('Free Birds'));
select pg_temp.login('ar_i1'); select submit_competition(pg_temp.cid('Arena hack'), '{}', 'https://example.org/birds', 'Solar charger');
-- a club's team: the club's leader confirms and names a teacher of the club's school as coach
select pg_temp.login('ar_b2'); select make_competition_team(pg_temp.cid('Arena hack'), 'Club Crew', 'club', 'f1000000-0000-4000-8000-000000000002');
select pg_temp.login('ar_b1'); select join_competition_team(pg_temp.code('Club Crew'));
select pg_temp.login('ar_b3'); select join_competition_team(pg_temp.code('Club Crew'));
select pg_temp.login('ar_i4'); select pg_temp.refused_with($$select join_competition_team(pg_temp.code('Club Crew'))$$, 'members of that club', 'only the club''s members join its team');
select pg_temp.login('ar_b2'); select pg_temp.refused_with($$select confirm_competition_team(pg_temp.tid('Club Crew'), pg_temp.uid('ar_bhead'))$$, 'only a teacher', 'a club member who does not lead cannot confirm');
select pg_temp.login('ar_b1');
select pg_temp.refused_with($$select confirm_competition_team(pg_temp.tid('Club Crew'))$$, 'choose the teacher', 'a student leader must name a teacher coach');
select pg_temp.refused_with($$select confirm_competition_team(pg_temp.tid('Club Crew'), pg_temp.uid('ar_ateach'))$$, 'coach must be a teacher of the team', 'the coach must be from the club''s school');
select confirm_competition_team(pg_temp.tid('Club Crew'), pg_temp.uid('ar_bhead'));
select pg_temp.login('ar_b2'); select submit_competition(pg_temp.cid('Arena hack'), '{}', 'https://example.org/club', '');
-- a group's team
select pg_temp.login('ar_i3'); select make_competition_team(pg_temp.cid('Arena hack'), 'Group Team', 'club', 'f1000000-0000-4000-8000-000000000001');
select pg_temp.login('ar_i4'); select join_competition_team(pg_temp.code('Group Team'));
select pg_temp.login('ar_i5'); select join_competition_team(pg_temp.code('Group Team'));
select pg_temp.login('ar_cteach'); select confirm_competition_team(pg_temp.tid('Group Team'));
select pg_temp.login('ar_i3'); select submit_competition(pg_temp.cid('Arena hack'), '{}', 'https://example.org/group', '');
select pg_temp.login('ar_admin');
select pg_temp.is_true($$select (select count(*) from competition_teams where competition_id = pg_temp.cid('Arena hack')) = 4$$, 'four teams');

-- judging: nobody judges their own school, club or team
select pg_temp.login('ar_admin');
select add_competition_judge(pg_temp.cid('Arena hack'), 'ar_bhead');
select add_competition_judge(pg_temp.cid('Arena hack'), 'ar_dteach');
select pg_temp.refused_with($$select add_competition_judge(pg_temp.cid('Arena hack'), 'ar_i1')$$, 'teachers', 'a student cannot be added as a judge');
select pg_temp.login('ar_dteach');
select pg_temp.is_true($$select count(*) filter (where blocked like '%own club%') = 1 and count(*) = 4 from competition_judge_queue(pg_temp.cid('Arena hack'))$$, 'a member of the group cannot judge the group''s team');
select pg_temp.refused_with($$select judge_competition_rubric((select entry from competition_judge_queue(pg_temp.cid('Arena hack')) where blocked is not null), pg_temp.rubric(pg_temp.cid('Arena hack'), 1))$$, 'own club', 'the club conflict is refused');
select pg_temp.login('ar_bhead');
select pg_temp.is_true($$select count(*) filter (where blocked like '%own school%') = 1 from competition_judge_queue(pg_temp.cid('Arena hack'))$$, 'a teacher of school B cannot judge the club team of B''s students');
select pg_temp.login('ar_cteach');
select pg_temp.refused_with($$select judge_competition_rubric(pg_temp.eid(pg_temp.cid('Arena hack'), 'ar_i3'), pg_temp.rubric(pg_temp.cid('Arena hack'), 1))$$, 'only the organizers and judges', 'a teacher who is not a judge cannot judge');
select pg_temp.login('ar_admin');
select judge_competition_rubric(pg_temp.eid(pg_temp.cid('Arena hack'), 'ar_a1'), pg_temp.rubric(pg_temp.cid('Arena hack'), 0.8));
select pg_temp.is_true($$select count(*) = 4 and bool_and(score = 80 and status = 'judged') from pg_temp.members('Falcons')$$, 'every member of a team has the team''s marks');
select pg_temp.login(null); set role anon;
select pg_temp.is_true($$select jsonb_array_length(competition_boards(pg_temp.cid('Arena hack')) -> 'teams') = 1 and competition_boards(pg_temp.cid('Arena hack')) -> 'teams' -> 0 ->> 'name' = 'Falcons' and competition_boards(pg_temp.cid('Arena hack')) -> 'teams' -> 0 ->> 'school' = 'Arena School A'$$, 'the team board shows the team and its school');
select pg_temp.is_true($$select jsonb_array_length(competition_boards(pg_temp.cid('Arena hack')) -> 'people') = 0$$, 'members of a team are not listed one by one');
set role authenticated;

-- ---------- 12. Opening, closing, and the old rules still hold ----------
select pg_temp.login('ar_admin');
select close_competition_round(pg_temp.cid('Arena rl1'));
select pg_temp.is_true($$select status = 'closed' from competitions where title = 'Arena rl1'$$, 'the organizer closes a round');
select pg_temp.login('ar_i3');
select pg_temp.refused($$select submit_competition(pg_temp.cid('Arena rl1'), '{}')$$, 'a closed round takes nothing');
select pg_temp.login('ar_ateach');
select pg_temp.refused($$select close_competition_round(pg_temp.cid('Arena rl2'))$$, 'a teacher closes someone else''s round');
select pg_temp.login('ar_a1');
select pg_temp.refused($$select open_competition_round(pg_temp.cid('Arena school quiz'))$$, 'a student opens a round');

reset role;
-- tidy up: the test people, schools and competitions go, so the migrations can be run again and change nothing
delete from competitions where created_by in (select id from profiles where username like 'ar\_%');
delete from communities where slug like 'ar-%';
delete from schools where slug in ('ar-a', 'ar-b', 'ar-c');
delete from auth.users where email like 'ar\_%@test.local';
select 'Arena tests passed';
