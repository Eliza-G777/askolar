-- =====================================================================
-- Supademy 1.1, fair play: a talk before a prize place, a child with an adult in the room, a polite objection, and no four-choice quiz for prizes.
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

insert into auth.users (email, raw_user_meta_data, raw_app_meta_data) select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'ft_', '')) || ' Surname'), '{"brana":true}'
  from unnest(array['ft_admin', 'ft_j1', 'ft_j2', 'ft_kid', 'ft_adult', 'ft_out']) n;
update profiles set role = 'admin', independent = true where username = 'ft_admin';
update profiles set role = 'teacher', independent = true where username in ('ft_j1', 'ft_j2');
update profiles set role = 'student', independent = true, age_band = 'under13' where username = 'ft_kid';
update profiles set role = 'student', independent = true, age_band = 'adult' where username in ('ft_adult', 'ft_out');
select sync_role_memberships(id) from profiles where username like 'ft\_%';
create or replace function pg_temp.unit(u text) returns uuid language sql security definer as $$ select e.id from public.competition_entries e join public.profiles p on p.id = e.user_id where p.username = u $$;
create or replace function pg_temp.tok(c uuid, u uuid) returns boolean language sql security definer as $$ select public.talk_ok(c, u) $$;
create or replace function pg_temp.uid(u text) returns uuid language sql security definer as $$ select id from public.profiles where username = u $$;

set role authenticated; select pg_temp.login('ft_admin');
insert into competitions (id, title, kind, starts_at, ends_at, status, visibility, talk_rule) values ('1c000000-0000-4000-8000-000000000001', 'Talk round', 'project', now() - interval '1 hour', now() + interval '1 day', 'published', 'public', true);
select add_competition_judge('1c000000-0000-4000-8000-000000000001', 'ft_j1'); select add_competition_judge('1c000000-0000-4000-8000-000000000001', 'ft_j2');
select pg_temp.login('ft_adult'); select enter_competition('1c000000-0000-4000-8000-000000000001') is not null;
select pg_temp.login('ft_kid'); select enter_competition('1c000000-0000-4000-8000-000000000001') is not null;
select pg_temp.login('ft_out');
select pg_temp.no($$ select plan_talk('1c000000-0000-4000-8000-000000000001', pg_temp.unit('ft_adult'), now(), pg_temp.uid('ft_j1'), pg_temp.uid('ft_j2')) $$, 'organizers', 'a stranger plans a talk');
select pg_temp.hidden($$ select * from competition_talks $$, 'a stranger reads the talks');
select pg_temp.hidden($$ select * from round_talks('1c000000-0000-4000-8000-000000000001') $$, 'a stranger reads the list of talks');
select pg_temp.login('ft_j1');
select pg_temp.no($$ select plan_talk('1c000000-0000-4000-8000-000000000001', pg_temp.unit('ft_adult'), now(), pg_temp.uid('ft_j1'), pg_temp.uid('ft_j2')) $$, 'organizers', 'a judge plans a talk');
select pg_temp.login('ft_admin');
select pg_temp.no($$ select plan_talk('1c000000-0000-4000-8000-000000000001', pg_temp.unit('ft_adult'), now(), pg_temp.uid('ft_j1'), pg_temp.uid('ft_j1')) $$, 'Two different', 'one judge twice');
select pg_temp.no($$ select plan_talk('1c000000-0000-4000-8000-000000000001', pg_temp.unit('ft_adult'), now(), pg_temp.uid('ft_j1'), pg_temp.uid('ft_out')) $$, 'Both must', 'a second judge who is not a judge');
select pg_temp.ok($$ select plan_talk('1c000000-0000-4000-8000-000000000001', pg_temp.unit('ft_adult'), now() + interval '1 hour', pg_temp.uid('ft_j1'), pg_temp.uid('ft_j2')) is not null $$, 'two judges plan a talk');
select plan_talk('1c000000-0000-4000-8000-000000000001', pg_temp.unit('ft_kid'), now() + interval '2 hours', pg_temp.uid('ft_j1'), pg_temp.uid('ft_j2')) is not null;
select pg_temp.login('ft_j1');
select pg_temp.ok($$ select count(*) = 2 from round_talks('1c000000-0000-4000-8000-000000000001') $$, 'a judge sees the talks');
select pg_temp.no($$ select record_talk((select id from round_talks('1c000000-0000-4000-8000-000000000001') where who like 'Kid%'), '', 'pass') $$, 'parent or teacher', 'a child''s talk without an adult');
select pg_temp.no($$ select record_talk((select id from round_talks('1c000000-0000-4000-8000-000000000001') where who like 'Kid%'), 'Mr Bekele, teacher', 'great') $$, 'pass', 'a result that is not one');
select record_talk((select id from round_talks('1c000000-0000-4000-8000-000000000001') where who like 'Kid%'), 'Mr Bekele, teacher', 'again', 'Could not explain the second part');
select record_talk((select id from round_talks('1c000000-0000-4000-8000-000000000001') where who like 'Adult%'), '', 'pass');
select pg_temp.login('ft_admin');
select pg_temp.no($$ select record_talk((select id from round_talks('1c000000-0000-4000-8000-000000000001') limit 1), '', 'pass') $$, 'two judges', 'an organizer who was not in the talk writes it down');
-- the prize wait for the talk
select pg_temp.login('ft_kid');
select pg_temp.ok($$ select count(*) = 1 and bool_and(child) and bool_and(result = 'again') from round_talks('1c000000-0000-4000-8000-000000000001') $$, 'the child sees only their own talk');
select pg_temp.no($$ select object_talk((select id from round_talks('1c000000-0000-4000-8000-000000000001')), 'no') $$, 'few words', 'an objection without a reason');
select pg_temp.login('ft_out'); select pg_temp.hidden($$ select * from round_talks('1c000000-0000-4000-8000-000000000001') $$, 'a stranger reads the talks after it');
select pg_temp.login('ft_kid');
select object_talk((select id from round_talks('1c000000-0000-4000-8000-000000000001')), 'I had a cold and could not think, please let me try again.');
select pg_temp.ok($$ select status = 'objected' from round_talks('1c000000-0000-4000-8000-000000000001') $$, 'the objection is kept');
select pg_temp.login('ft_j1'); select pg_temp.no($$ select resolve_talk((select id from round_talks('1c000000-0000-4000-8000-000000000001') where who like 'Kid%'), 'pass') $$, 'organizers', 'a judge decides about the objection');
select pg_temp.login('ft_admin'); select resolve_talk((select id from round_talks('1c000000-0000-4000-8000-000000000001') where who like 'Kid%'), 'again', 'We will hold it again on Friday');
select pg_temp.ok($$ select status = 'planned' and result is null from round_talks('1c000000-0000-4000-8000-000000000001') where who like 'Kid%' $$, 'held again');
select pg_temp.ok($$ select pg_temp.tok('1c000000-0000-4000-8000-000000000001', pg_temp.unit('ft_adult')) and not pg_temp.tok('1c000000-0000-4000-8000-000000000001', pg_temp.unit('ft_kid')) $$, 'one has passed, one has not');
select pg_temp.ok($$ select count(*) >= 0 from talks_needed('1c000000-0000-4000-8000-000000000001') $$, 'the judges read who still needs a talk');
-- a prize for somebody without a talk is refused, for somebody with one it is given
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
insert into competition_prizes (competition_id, place, title) values ('1c000000-0000-4000-8000-000000000001', 1, 'First');
do $$ begin begin insert into competition_awards (competition_id, prize_id, prize_title, place, user_id, route) select '1c000000-0000-4000-8000-000000000001', (select id from competition_prizes where competition_id = '1c000000-0000-4000-8000-000000000001'), 'First', 1, pg_temp.uid('ft_kid'), 'self'; raise exception 'SECURITY TEST FAILED: a prize without a talk'; exception when others then if sqlerrm not like '%needs a talk%' then raise; end if; end; end $$;
insert into competition_awards (competition_id, prize_id, prize_title, place, user_id, route) select '1c000000-0000-4000-8000-000000000001', (select id from competition_prizes where competition_id = '1c000000-0000-4000-8000-000000000001'), 'First', 1, pg_temp.uid('ft_adult'), 'self';
-- a quiz with a prize
set role authenticated; select pg_temp.login('ft_admin');
insert into competitions (id, title, kind, starts_at, ends_at, status, visibility) values ('1c000000-0000-4000-8000-000000000002', 'Quiz cup', 'quiz', now() + interval '1 day', now() + interval '2 days', 'draft', 'public');
insert into competition_prizes (competition_id, place, title) values ('1c000000-0000-4000-8000-000000000002', 1, 'First');
select pg_temp.no($$ update competitions set status = 'published' where id = '1c000000-0000-4000-8000-000000000002' $$, 'four-choice', 'a prize round that is a quiz');

-- ---------- clean up ----------
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
delete from competitions where id in ('1c000000-0000-4000-8000-000000000001', '1c000000-0000-4000-8000-000000000002');
do $$ begin if exists (select 1 from competition_talks) then raise exception 'TEST FAILED: the talks of a round go with it'; end if; end $$;
delete from profiles where username like 'ft\_%'; delete from auth.users where email like 'ft\_%';
select 'FAIR PLAY TESTS PASSED';
