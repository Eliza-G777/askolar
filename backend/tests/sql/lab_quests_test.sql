-- =====================================================================
-- Supademy 1.1, lab quests: numbers of one's own, readings, tries, and what nobody may see.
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

insert into auth.users (email, raw_user_meta_data, raw_app_meta_data) select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'lq_', '')) || ' Surname'), '{"brana":true}'
  from unnest(array['lq_admin', 'lq_one', 'lq_two', 'lq_out']) n;
update profiles set role = 'admin', independent = true where username = 'lq_admin';
update profiles set role = 'student', independent = true where username in ('lq_one', 'lq_two', 'lq_out');
select sync_role_memberships(id) from profiles where username like 'lq\_%';

set role authenticated; select pg_temp.login('lq_admin');
insert into competitions (id, title, kind, lab_id, lab_tries, starts_at, ends_at, status, visibility) values ('1a000000-0000-4000-8000-000000000001', 'Lab quest', 'quest', 'pendulum-energy', 3, now() - interval '1 hour', now() + interval '1 day', 'draft', 'public');
select pg_temp.no($$ update competitions set status = 'published' where id = '1a000000-0000-4000-8000-000000000001' $$, 'make its versions', 'opening a quest without versions');
insert into quest_versions (competition_id, n, given, answer, tolerance) select '1a000000-0000-4000-8000-000000000001', i, jsonb_build_object('goal', 100 + i), i, 0.1 from generate_series(1, 12) i;
update competitions set status = 'published' where id = '1a000000-0000-4000-8000-000000000001';

-- ---------- a visitor and a stranger ----------
set role anon; select pg_temp.login(null);
select pg_temp.hidden($$ select * from quest_versions $$, 'a visitor reads the answers');
select pg_temp.hidden($$ select * from quest_answers $$, 'a visitor reads what was sent');
select pg_temp.no($$ select my_quest('1a000000-0000-4000-8000-000000000001') $$, 'permission', 'a visitor asks for a version');
set role authenticated; select pg_temp.login('lq_out');
select pg_temp.hidden($$ select * from quest_versions $$, 'a stranger reads the answers');
select pg_temp.hidden($$ select * from quest_given $$, 'a stranger reads who has which version');
select pg_temp.no($$ select my_quest('1a000000-0000-4000-8000-000000000001') $$, 'Join the competition', 'a version without entering');
select pg_temp.no($$ insert into quest_versions values ('1a000000-0000-4000-8000-000000000001', 99, '{}', 1, 1) $$, 'policy', 'a stranger adds a version');

-- ---------- two people ----------
select pg_temp.login('lq_one');
select enter_competition('1a000000-0000-4000-8000-000000000001') is not null;
select pg_temp.no($$ select my_quest('1a000000-0000-4000-8000-000000000001') $$, 'Open the challenge', 'a version before the start');
select start_competition('1a000000-0000-4000-8000-000000000001') is not null;
select pg_temp.ok($$ select my_quest('1a000000-0000-4000-8000-000000000001')->'given' = my_quest('1a000000-0000-4000-8000-000000000001')->'given' and not my_quest('1a000000-0000-4000-8000-000000000001')::text like '%answer%' and not my_quest('1a000000-0000-4000-8000-000000000001')::text like '%tolerance%' $$, 'the version stays the same and comes without its answer');
select pg_temp.hidden($$ select * from quest_versions $$, 'somebody who takes part reads the answers');
select pg_temp.hidden($$ select * from quest_given $$, 'or who has which version');
select pg_temp.no($$ select submit_competition('1a000000-0000-4000-8000-000000000001', '{}', 'https://example.org/x') $$, 'on the website', 'an older app hands in a link');
select pg_temp.no($$ select send_quest('1a000000-0000-4000-8000-000000000001', 5, '[[1, 2], [2, 3]]', 'I measured three lengths and drew a line between the two nearest ones.') $$, 'three readings', 'two readings');
select pg_temp.no($$ select send_quest('1a000000-0000-4000-8000-000000000001', 5, '[[1, 2], [1, 2], [1, 2]]', 'I measured three lengths and drew a line between the two nearest ones.') $$, 'three readings', 'three times the same reading');
select pg_temp.no($$ select send_quest('1a000000-0000-4000-8000-000000000001', 5, '["a", 7, {"x": 1}]', 'I measured three lengths and drew a line between the two nearest ones.') $$, 'three readings', 'things that are no readings');
select pg_temp.no($$ select send_quest('1a000000-0000-4000-8000-000000000001', 5, '[[0.5, 1.4], [1, 2.0], [1.5, 2.5]]', 'I guessed') $$, 'two sentences', 'no explanation');
select pg_temp.no($$ select send_quest('1a000000-0000-4000-8000-000000000001', 'NaN', '[[0.5, 1.4], [1, 2.0], [1.5, 2.5]]', 'I measured three lengths and drew a line between the two nearest ones.') $$, 'as a number', 'an answer that is no number');
select pg_temp.no($$ insert into quest_answers (competition_id, unit, user_id, value, score) select '1a000000-0000-4000-8000-000000000001', gen_random_uuid(), auth.uid(), 1, 100 $$, 'permission', 'writing a score without the function');
select pg_temp.ok($$ select (r->>'score')::numeric = 0 and not (r->>'hit')::boolean and (r->>'tries_left')::int = 2 from send_quest('1a000000-0000-4000-8000-000000000001', 9999, '[[0.5, 1.4], [1, 2.0], [1.5, 2.5]]', 'I measured three lengths and drew a line between the two nearest ones.', '{"seconds": 90, "evil": 1}') r $$, 'far away gives nothing');
select pg_temp.no($$ select send_quest('1a000000-0000-4000-8000-000000000001', 5, '[[0.5, 1.4], [1, 2.0], [1.5, 2.5]]', 'I measured three lengths and drew a line between the two nearest ones.') $$, 'Wait a few seconds', 'guessing quickly');
reset role; update quest_answers set at = at - interval '1 minute'; 
create or replace function pg_temp.mine(p text) returns numeric language sql security definer as $$ select v.answer from quest_given g join quest_versions v using (competition_id, n) join competition_entries e on e.id = g.unit join profiles p2 on p2.id = e.user_id where p2.username = p $$;
set role authenticated; select pg_temp.login('lq_one');
select pg_temp.ok($$ select (r->>'score')::numeric = 75 from send_quest('1a000000-0000-4000-8000-000000000001', pg_temp.mine('lq_one') + 0.2, '[[0.5, 1.4], [1, 2.0], [1.5, 2.5]]', 'I measured three lengths and drew a line between the two nearest ones.') r $$, 'a little outside gives a part');
reset role; update quest_answers set at = at - interval '1 minute'; set role authenticated; select pg_temp.login('lq_one');
select pg_temp.ok($$ select (r->>'score')::numeric = 100 and (r->>'hit')::boolean and (r->>'tries_left')::int = 0 from send_quest('1a000000-0000-4000-8000-000000000001', pg_temp.mine('lq_one') - 0.1, '[[0.5, 1.4], [1, 2.0], [1.5, 2.5]]', 'I measured three lengths and drew a line between the two nearest ones.') r $$, 'inside is right');
select pg_temp.no($$ select send_quest('1a000000-0000-4000-8000-000000000001', 5, '[[0.5, 1.4], [1, 2.0], [1.5, 2.5]]', 'I measured three lengths and drew a line between the two nearest ones.') $$, 'used all 3 tries', 'a fourth try');
select pg_temp.ok($$ select score = 100 and max_score = 100 and status = 'submitted' from competition_entries where user_id = auth.uid() and competition_id = '1a000000-0000-4000-8000-000000000001' $$, 'the entry has the best score');
select pg_temp.ok($$ select bool_and(facts = '{"seconds": 90}' or facts = '{}') from quest_answers $$, 'only known facts are kept');
select pg_temp.login('lq_two');
select pg_temp.hidden($$ select * from quest_answers $$, 'somebody else''s answers');
select enter_competition('1a000000-0000-4000-8000-000000000001') is not null, start_competition('1a000000-0000-4000-8000-000000000001') is not null, my_quest('1a000000-0000-4000-8000-000000000001') is not null;
select pg_temp.ok($$ select pg_temp.mine('lq_one') <> pg_temp.mine('lq_two') $$, 'two people get different numbers');
select pg_temp.no($$ select * from quest_work('1a000000-0000-4000-8000-000000000001') $$, 'organizers and judges', 'somebody who takes part reads all the work');
select pg_temp.login('lq_admin');
select pg_temp.no($$ update quest_versions set answer = 1 where competition_id = '1a000000-0000-4000-8000-000000000001' $$, 'Someone has started', 'changing an answer during the round');
reset role; select pg_temp.past('1a000000-0000-4000-8000-000000000001', interval '1 hour'); set role authenticated;
select pg_temp.login('lq_two'); select pg_temp.no($$ select send_quest('1a000000-0000-4000-8000-000000000001', 5, '[[0.5, 1.4], [1, 2.0], [1.5, 2.5]]', 'I measured three lengths and drew a line between the two nearest ones.') $$, 'has finished', 'sending after the end');
select pg_temp.login('lq_admin');
select pg_temp.ok($$ select count(*) = 1 and bool_and(ref like 'E-%' and tries = 3 and score = 100) from quest_work('1a000000-0000-4000-8000-000000000001') $$, 'the organizer sees the best work without names');

-- ---------- clean up ----------
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
delete from competitions where id = '1a000000-0000-4000-8000-000000000001';
do $$ begin if exists (select 1 from quest_answers) or exists (select 1 from quest_given) or exists (select 1 from quest_versions) then raise exception 'TEST FAILED: the rows of a quest go with it'; end if; end $$;
delete from profiles where username like 'lq\_%'; delete from auth.users where email like 'lq\_%';
select 'LAB QUEST TESTS PASSED';
