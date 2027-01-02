-- =====================================================================
-- Supademy 1.1, prizes and ranks: a money prize is hidden until it is in place, feedback on a certificate, extra prizes, seasons and ranks.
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

insert into auth.users (email, raw_user_meta_data, raw_app_meta_data) select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'pr_', '')) || ' Surname'), '{"brana":true}'
  from unnest(array['pr_admin', 'pr_a', 'pr_k', 'pr_out']) n;
update profiles set role = 'admin', independent = true where username = 'pr_admin';
update profiles set role = 'student', independent = true, age_band = 'adult' where username in ('pr_a', 'pr_out');
update profiles set role = 'student', independent = true, age_band = 'under13' where username = 'pr_k';
select sync_role_memberships(id) from profiles where username like 'pr\_%';
create or replace function pg_temp.uid(u text) returns uuid language sql security definer as $$ select id from public.profiles where username = u $$;

set role authenticated; select pg_temp.login('pr_admin');
insert into competitions (id, title, kind, starts_at, ends_at, status, visibility) values ('1d000000-0000-4000-8000-000000000001', 'Prize round', 'project', now() - interval '1 hour', now() + interval '1 day', 'published', 'public');
insert into competition_prizes (competition_id, place, title) values ('1d000000-0000-4000-8000-000000000001', 1, 'Cash'), ('1d000000-0000-4000-8000-000000000001', 2, 'Lessons');
select pg_temp.login('pr_a'); select enter_competition('1d000000-0000-4000-8000-000000000001') is not null;
select pg_temp.login('pr_k'); select enter_competition('1d000000-0000-4000-8000-000000000001') is not null;

-- a money prize is not shown until the money is in place
select pg_temp.login('pr_admin');
select set_prize_gift('1d000000-0000-4000-8000-000000000001', 1, 'money', false); select set_prize_gift('1d000000-0000-4000-8000-000000000001', 2, 'lessons', false);
select pg_temp.ok($$ select count(*) = 2 from competition_prizes where competition_id = '1d000000-0000-4000-8000-000000000001' $$, 'the organizer sees both prizes');
select pg_temp.login('pr_a');
select pg_temp.ok($$ select count(*) = 1 and bool_and(title = 'Lessons') from competition_prizes where competition_id = '1d000000-0000-4000-8000-000000000001' $$, 'a participant does not see a money prize that is not in place');
select pg_temp.no($$ select set_prize_gift('1d000000-0000-4000-8000-000000000001', 1, 'money', true) $$, 'organizers', 'a participant says the money is in place');
select pg_temp.login('pr_admin'); select pg_temp.no($$ select set_prize_gift('1d000000-0000-4000-8000-000000000001', 1, 'cheque', true) $$, 'what kind', 'a kind that does not exist');
select pg_temp.no($$ select set_prize_gift('1d000000-0000-4000-8000-000000000001', 5, 'money', true) $$, 'no prize', 'a place without a prize');
select set_prize_gift('1d000000-0000-4000-8000-000000000001', 1, 'money', true);
select pg_temp.login('pr_a'); select pg_temp.ok($$ select count(*) = 2 from competition_prizes where competition_id = '1d000000-0000-4000-8000-000000000001' $$, 'it shows when the money is in place');
select pg_temp.login('pr_out'); select pg_temp.hidden($$ select * from prize_gifts $$, 'a stranger reads the gifts table');
select pg_temp.ok($$ select count(*) = 0 from prize_gifts_of('1d000000-0000-4000-8000-000000000001') $$, 'a stranger reads no gifts');

-- extra prizes
select pg_temp.login('pr_admin'); select pg_temp.ok($$ select count(*) = 2 from round_people('1d000000-0000-4000-8000-000000000001') $$, 'the organizer lists the people of the round');
select pg_temp.login('pr_a'); select pg_temp.ok($$ select count(*) = 0 from round_people('1d000000-0000-4000-8000-000000000001') $$, 'a participant does not');
select pg_temp.login('pr_out');
select pg_temp.no($$ select give_extra_prize('1d000000-0000-4000-8000-000000000001', 'explanation', pg_temp.uid('pr_a'), null, 'x') $$, 'organizers', 'a stranger gives an extra prize');
select pg_temp.login('pr_admin');
select pg_temp.no($$ select give_extra_prize('1d000000-0000-4000-8000-000000000001', 'explanation', pg_temp.uid('pr_out'), null, 'x') $$, 'did not take part', 'an extra prize for somebody who did not take part');
select pg_temp.no($$ select give_extra_prize('1d000000-0000-4000-8000-000000000001', 'first_school', null, null, 'x') $$, 'Choose a school', 'first school without a school');
select pg_temp.no($$ select give_extra_prize('1d000000-0000-4000-8000-000000000001', 'best', pg_temp.uid('pr_a'), null, 'x') $$, 'four extra', 'a kind that does not exist');
select give_extra_prize('1d000000-0000-4000-8000-000000000001', 'explanation', pg_temp.uid('pr_a'), null, 'Explained the filter so well');
select give_extra_prize('1d000000-0000-4000-8000-000000000001', 'explanation', pg_temp.uid('pr_k'), null, 'Better still');
select pg_temp.ok($$ select count(*) = 1 from round_extras('1d000000-0000-4000-8000-000000000001') $$, 'the organizer sees the extra prize (one a kind)');
select pg_temp.login('pr_out'); select pg_temp.ok($$ select count(*) = 0 from round_extras('1d000000-0000-4000-8000-000000000001') $$, 'the public sees none before the results');
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
select set_config('askolar.compete', '1', false); update competitions set results_at = now() where id = '1d000000-0000-4000-8000-000000000001'; select set_config('askolar.compete', '', false);
set role authenticated; select pg_temp.login('pr_out');
select pg_temp.ok($$ select count(*) = 1 and bool_and(who not like '%Surname%') from round_extras('1d000000-0000-4000-8000-000000000001') $$, 'after the results everybody sees it, and a child''s full name is never shown');

-- feedback on a certificate
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
insert into certificates (user_id, subject_id, level, code, competition_id, title) values (pg_temp.uid('pr_a'), 'competition:' || '1d000000-0000-4000-8000-000000000001', 1, 'ASK-COMP-PRTEST01', '1d000000-0000-4000-8000-000000000001', 'Prize round');
select pg_temp.ok($$ select feedback like E'%\n%' and length(feedback) < 600 from certificates where code = 'ASK-COMP-PRTEST01' $$, 'a certificate has two lines of feedback');
select pg_temp.ok($$ select count(*) = 0 from badges where competition_id = '1d000000-0000-4000-8000-000000000001' $$, 'a small round gives no best-tenth badge');

-- ranks
select pg_temp.ok($$ select rank_name(0) = 'bronze' and rank_name(49) = 'bronze' and rank_name(50) = 'silver' and rank_name(150) = 'gold' and rank_name(400) = 'platinum' and rank_name(900) = 'master' $$, 'the ranks start where they should');
set role authenticated; select pg_temp.login('pr_a');
select pg_temp.ok($$ select rank = 'bronze' and next_rank = 'silver' and points = 25 and to_next = 25 from my_rank() $$, 'a finished competition gives 25 points and bronze');
select pg_temp.ok($$ select count(*) = 1 and bool_and(who = 'You') from season_board('me') $$, 'the default view is only me');
select pg_temp.ok($$ select count(*) >= 1 from season_board('class') $$, 'the class view works');
select pg_temp.ok($$ select count(*) >= 1 from season_board('top') $$, 'the top view works');
select pg_temp.no($$ select * from season_board('everybody') $$, 'Choose', 'a view that does not exist');
select pg_temp.login(null); select pg_temp.no($$ select * from my_rank() $$, 'Log in', 'my rank without a log-in');
select pg_temp.no($$ select * from season_board('top') $$, 'Log in', 'the board without a log-in');

-- ---------- clean up ----------
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
delete from badges where competition_id = '1d000000-0000-4000-8000-000000000001'; delete from certificates where code = 'ASK-COMP-PRTEST01';
delete from competitions where id = '1d000000-0000-4000-8000-000000000001';
do $$ begin if exists (select 1 from competition_extras) or exists (select 1 from prize_gifts where competition_id = '1d000000-0000-4000-8000-000000000001') then raise exception 'TEST FAILED: the extras and gifts of a round go with it'; end if; end $$;
delete from profiles where username like 'pr\_%'; delete from auth.users where email like 'pr\_%';
select 'PRIZES AND RANKS TESTS PASSED';
