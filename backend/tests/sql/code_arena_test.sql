-- =====================================================================
-- Supademy 1.1, the code arena: practice, a round with hidden tests, the final check, and what nobody may see.
-- It makes its own people and takes everything out again.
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

insert into auth.users (email, raw_user_meta_data, raw_app_meta_data) select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'ca_', '')) || ' Surname'), '{"brana":true}'
  from unnest(array['ca_admin', 'ca_judge', 'ca_one', 'ca_two', 'ca_out']) n;
update profiles set role = 'admin', independent = true where username = 'ca_admin';
update profiles set role = 'teacher', independent = true where username = 'ca_judge';
update profiles set role = 'student', independent = true where username in ('ca_one', 'ca_two', 'ca_out');
select sync_role_memberships(id) from profiles where username like 'ca\_%';
insert into arena_problems (id, level, topic, title) values ('t-sum', 1, 'first', 'Add two numbers');
insert into arena_hidden_tests (problem_id, kind, n, input, output) values ('t-sum', 'check', 1, E'1\n2', '3'), ('t-sum', 'check', 2, E'5\n5', E'10\n'), ('t-sum', 'final', 1, E'0\n0', '0');

-- ---------- a visitor ----------
set role anon; select pg_temp.login(null);
select pg_temp.ok($$ select count(*) = 1 from arena_problems where id = 't-sum' $$, 'a visitor sees the practice problems');
select pg_temp.hidden($$ select * from arena_hidden_tests $$, 'a visitor reads the hidden tests');
select pg_temp.hidden($$ select * from arena_submissions $$, 'a visitor reads programs');
select pg_temp.no($$ select arena_inputs('t-sum') $$, 'permission', 'a visitor asks for the inputs');

-- ---------- practice ----------
set role authenticated; select pg_temp.login('ca_one');
select pg_temp.hidden($$ select * from arena_hidden_tests $$, 'somebody who takes part reads the hidden tests');
select pg_temp.ok($$ select arena_inputs('t-sum') = array[E'1\n2', E'5\n5'] $$, 'the inputs of the check tests come without answers, and without the final ones');
select pg_temp.no($$ insert into arena_submissions (problem_id, user_id, lang, code, passed, total, accepted) select 't-sum', auth.uid(), 'python', 'x', 9, 9, true $$, 'permission', 'writing a result without the function');
select pg_temp.ok($$ select (r->>'passed')::int = 1 and (r->>'total')::int = 2 and not (r->>'accepted')::boolean from arena_send('t-sum', 'python', 'print(3)', array['3', '3'], '{"seconds": 61, "runs": 2, "evil": "x", "typed": -4}') r $$, 'it counts what is right');
select pg_temp.ok($$ select facts = '{"runs": 2, "seconds": 61}'::jsonb from arena_submissions where user_id = auth.uid() $$, 'only known facts are kept');
select pg_temp.hidden($$ select * from arena_solutions('t-sum') $$, 'solutions are read before the own one is right');
select pg_temp.ok($$ select (r->>'accepted')::boolean and (r->>'first')::boolean from arena_send('t-sum', 'javascript', 'console.log(1)', array[E'3  \n', '10']) r $$, 'spaces at the end of a line do not matter');
select pg_temp.ok($$ select not (r->>'first')::boolean from arena_send('t-sum', 'javascript', 'console.log(2)', array['3', '10']) r $$, 'the second right answer is not the first');
select pg_temp.ok($$ select (my_arena()->'t-sum'->>'solved')::boolean and (my_arena()->'t-sum'->>'tries')::int = 3 $$, 'the path knows what is solved');
select pg_temp.no($$ select arena_send('t-sum', 'cobol', 'x', array['3']) $$, 'Choose Python', 'another language');
select pg_temp.no($$ select arena_send('t-sum', 'python', repeat('x', 20001), array['3']) $$, 'too long', 'a very long program');
select pg_temp.no($$ select arena_share((select id from arena_submissions where not accepted limit 1)) $$, 'passed every test', 'showing a wrong program');
select arena_share((select id from arena_submissions where accepted order by created_at limit 1));
select pg_temp.login('ca_two');
select pg_temp.hidden($$ select * from arena_submissions $$, 'somebody else''s programs');
select pg_temp.hidden($$ select * from arena_solutions('t-sum') $$, 'shared solutions before solving');
select arena_send('t-sum', 'python', 'print(4)', array['3', '10']) is not null;
select pg_temp.ok($$ select count(*) = 1 and bool_and(name = 'One S.') and bool_and(not mine) from arena_solutions('t-sum') $$, 'after solving, one shared solution with a short name');
select pg_temp.ok($$ select arena_thank((select id from arena_solutions('t-sum'))) = 1 $$, 'saying that it helped');
select pg_temp.no($$ select arena_share((select id from arena_solutions('t-sum'))) $$, 'not your program', 'changing somebody else''s program');
do $$ begin for i in 1..19 loop perform arena_send('t-sum', 'python', 'print(' || i || ')', array['0', '0']); end loop; end $$;
select pg_temp.no($$ select arena_send('t-sum', 'python', 'print(5)', array['3', '10']) $$, 'Wait a few minutes', 'too many programs in a short time');

-- ---------- a round ----------
select pg_temp.login('ca_admin');
insert into competitions (id, title, kind, starts_at, ends_at, status, visibility, ai_rule) values ('ca000000-0000-4000-8000-000000000001', 'Code round', 'code', now() - interval '1 hour', now() + interval '1 day', 'draft', 'public', 'say');
select pg_temp.no($$ update competitions set status = 'published' where id = 'ca000000-0000-4000-8000-000000000001' $$, 'at least one problem', 'opening a code round without problems');
insert into arena_problems (id, competition_id, level, position, points, title, body) values ('r-double', 'ca000000-0000-4000-8000-000000000001', 1, 1, 100, 'Double it', '{"story": "secret until it starts"}'), ('r-half', 'ca000000-0000-4000-8000-000000000001', 2, 2, 200, 'Half of it', '{}');
insert into arena_hidden_tests (problem_id, kind, n, input, output) values ('r-double', 'check', 1, '2', '4'), ('r-double', 'check', 2, '3', '6'), ('r-double', 'final', 1, '50', '100'), ('r-double', 'final', 2, '0', '0'), ('r-half', 'check', 1, '2', '1'), ('r-half', 'final', 1, '8', '4');
update competitions set status = 'published' where id = 'ca000000-0000-4000-8000-000000000001';
select add_competition_judge('ca000000-0000-4000-8000-000000000001', 'ca_judge');
select pg_temp.login('ca_one');
select pg_temp.hidden($$ select * from arena_problems where competition_id is not null $$, 'the problems of a round before entering');
select pg_temp.hidden($$ select * from arena_round('ca000000-0000-4000-8000-000000000001') $$, 'the same through the function');
select pg_temp.no($$ select arena_send('r-double', 'python', 'x', array['4', '6']) $$, 'Join the competition', 'sending without entering');
select enter_competition('ca000000-0000-4000-8000-000000000001') is not null;
select pg_temp.hidden($$ select * from arena_problems where competition_id is not null $$, 'the problems before the start');
select start_competition('ca000000-0000-4000-8000-000000000001') is not null;
select pg_temp.ok($$ select count(*) = 2 from arena_round('ca000000-0000-4000-8000-000000000001') $$, 'after the start they are open');
select pg_temp.no($$ select submit_competition('ca000000-0000-4000-8000-000000000001', '{}', 'https://example.org/x') $$, 'on the website', 'an older app hands in a link');
select pg_temp.ok($$ select (r->>'score')::numeric = 50 from arena_send('r-double', 'python', 'print(4)', array['4', '4']) r $$, 'half of the tests is half of the points');
select pg_temp.ok($$ select (r->>'score')::numeric = 100 from arena_send('r-double', 'python', 'print(2*int(input()))', array['4', '6'], '{"runs": 3}', 'I asked an AI how to read a number') r $$, 'the best program counts');
select pg_temp.ok($$ select (r->>'score')::numeric = 100 from arena_send('r-double', 'python', 'print(9)', array['9', '9']) r $$, 'a worse one later changes nothing');
select pg_temp.ok($$ select status = 'submitted' and score = 100 and max_score = 300 from competition_entries where user_id = auth.uid() and competition_id = 'ca000000-0000-4000-8000-000000000001' $$, 'the entry has the score');
select pg_temp.no($$ select * from arena_final_queue('ca000000-0000-4000-8000-000000000001') $$, 'organizers and judges', 'somebody who takes part opens the final check');
select pg_temp.no($$ select arena_final_inputs('r-double') $$, 'organizers and judges', 'and its inputs');
select pg_temp.login('ca_two'); select enter_competition('ca000000-0000-4000-8000-000000000001') is not null, start_competition('ca000000-0000-4000-8000-000000000001') is not null;
reset role; update arena_submissions set created_at = created_at - interval '1 hour' where problem_id = 't-sum'; set role authenticated; select pg_temp.login('ca_two');
select pg_temp.ok($$ select (r->>'score')::numeric = 100 from arena_send('r-double', 'javascript', 'cheat', array['4', '6']) r $$, 'a program that only knows the check tests looks right at first');
select pg_temp.hidden($$ select * from arena_solutions('r-double') $$, 'solutions of a running round');
select pg_temp.login('ca_judge');
select pg_temp.hidden($$ select * from arena_hidden_tests $$, 'a judge reads the right answers');
select pg_temp.no($$ select * from arena_final_queue('ca000000-0000-4000-8000-000000000001') $$, 'when the round is over', 'the final check before the end');
select pg_temp.login('ca_admin');
select pg_temp.no($$ update arena_problems set points = 5 where id = 'r-half' $$, 'Someone has started', 'changing a problem during the round');
select pg_temp.no($$ update arena_hidden_tests set output = '5' where problem_id = 'r-half' $$, 'Someone has started', 'changing a test during the round');
reset role; select pg_temp.past('ca000000-0000-4000-8000-000000000001', interval '1 hour'); set role authenticated;

-- ---------- the final check ----------
select pg_temp.login('ca_judge'); select pg_temp.ok($$ select programs = 2 and unchecked = 2 from my_final_checks() where id = 'ca000000-0000-4000-8000-000000000001' $$, 'a judge sees what waits for the final check');
select pg_temp.ok($$ select (competition_extra('ca000000-0000-4000-8000-000000000001')->>'judge')::boolean $$, 'the page knows who judges');
select pg_temp.login('ca_one'); select pg_temp.hidden($$ select * from my_final_checks() $$, 'the list of final checks for somebody who takes part');
select pg_temp.login('ca_one'); select pg_temp.no($$ select arena_send('r-double', 'python', 'print(1)', array['4', '6']) $$, 'has finished', 'sending after the end');
select pg_temp.login('ca_admin'); select pg_temp.no($$ select publish_competition('ca000000-0000-4000-8000-000000000001') $$, 'final check first', 'results before the final check');
select pg_temp.login('ca_judge');
select pg_temp.ok($$ select count(*) = 2 and bool_and(ref like 'E-%') from arena_final_queue('ca000000-0000-4000-8000-000000000001') $$, 'the judge gets the best program of each person');
select pg_temp.hidden($$ select * from arena_submissions $$, 'a judge reads who wrote which program');
select pg_temp.ok($$ select arena_final_inputs('r-double') = array['2', '3', '50', '0'] $$, 'the inputs, check tests first');
select pg_temp.no($$ select arena_final_save((select submission from arena_final_queue('ca000000-0000-4000-8000-000000000001') limit 1), array['4']) $$, 'every test', 'a half final check');
select arena_final_save(submission, case when code = 'cheat' then array['4', '6', '6', '6'] else array['4', '6', '100', '0'] end) is not null from arena_final_queue('ca000000-0000-4000-8000-000000000001');
select pg_temp.login('ca_admin'); select pg_temp.ok($$ select (publish_competition('ca000000-0000-4000-8000-000000000001')->>'results')::boolean $$, 'now the results can go out');
select pg_temp.ok($$ select (select score from competition_entries e join profiles p on p.id = e.user_id where p.username = 'ca_one' and e.competition_id = 'ca000000-0000-4000-8000-000000000001') = 100
  and (select score from competition_entries e join profiles p on p.id = e.user_id where p.username = 'ca_two' and e.competition_id = 'ca000000-0000-4000-8000-000000000001') = 50 $$, 'the final check decides');
select pg_temp.login('ca_judge'); select pg_temp.no($$ select arena_final_save((select submission from arena_final_queue('ca000000-0000-4000-8000-000000000001') limit 1), array['1', '1', '1', '1']) $$, 'results are published', 'changing a score after the results');
set role anon; select pg_temp.login(null);
select pg_temp.ok($$ select competition_extra('ca000000-0000-4000-8000-000000000001') = '{"ai_rule": "say", "problems": 2, "points": 300, "judge": false}'::jsonb $$, 'the public page knows the rule about AI');

-- ---------- clean up ----------
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
delete from competitions where id = 'ca000000-0000-4000-8000-000000000001'; delete from arena_problems where id = 't-sum';
do $$ begin if exists (select 1 from arena_submissions) or exists (select 1 from arena_hidden_tests) then raise exception 'TEST FAILED: the rows of a round go with it'; end if; end $$;
delete from profiles where username like 'ca\_%'; delete from auth.users where email like 'ca\_%';
select 'CODE ARENA TESTS PASSED';
