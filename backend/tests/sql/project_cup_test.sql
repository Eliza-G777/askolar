-- =====================================================================
-- Supademy 1.1, the project cup: private until shown, a child's work only with a parent, two checks before a win, code that nobody else runs.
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

insert into auth.users (email, raw_user_meta_data, raw_app_meta_data) select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'pc_', '')) || ' Surname'), '{"brana":true}'
  from unnest(array['pc_admin', 'pc_judge', 'pc_judge2', 'pc_kid', 'pc_adult', 'pc_parent', 'pc_out']) n;
update profiles set role = 'admin', independent = true where username = 'pc_admin';
update profiles set role = 'teacher', independent = true where username in ('pc_judge', 'pc_judge2');
update profiles set role = 'student', independent = true, age_band = 'under13' where username = 'pc_kid';
update profiles set role = 'student', independent = true, age_band = 'adult' where username in ('pc_adult', 'pc_out');
update profiles set role = 'parent', independent = true where username = 'pc_parent';
select sync_role_memberships(id) from profiles where username like 'pc\_%';
insert into guardianships (guardian_id, student_id, status) select p.id, k.id, 'active' from profiles p, profiles k where p.username = 'pc_parent' and k.username = 'pc_kid';

create or replace function pg_temp.wid(t text) returns uuid language sql security definer as $$ select id from public.project_works where title = t $$;
create or replace function pg_temp.gid() returns uuid language sql security definer as $$ select id from public.build_gives limit 1 $$;
set role authenticated; select pg_temp.login('pc_admin');
insert into competitions (id, title, kind, starts_at, ends_at, status, visibility) values ('1b000000-0000-4000-8000-000000000001', 'Project cup', 'project', now() - interval '1 hour', now() + interval '1 day', 'published', 'public');
select add_competition_judge('1b000000-0000-4000-8000-000000000001', 'pc_judge'); select add_competition_judge('1b000000-0000-4000-8000-000000000001', 'pc_judge2');
set role anon; select pg_temp.login(null);
select pg_temp.hidden($$ select * from project_works $$, 'a visitor reads works');
select pg_temp.hidden($$ select * from work_checks $$, 'a visitor reads checks');
select pg_temp.no($$ select save_work('1b000000-0000-4000-8000-000000000001', 'x', 'y', '{}', '', '', true) $$, 'permission', 'a visitor saves a work');
set role authenticated; select pg_temp.login('pc_adult');
select pg_temp.no($$ select save_work('1b000000-0000-4000-8000-000000000001', 'Water filter', 'We made it.', '{}', '', '', false) $$, 'Join the competition', 'a work without entering');
select enter_competition('1b000000-0000-4000-8000-000000000001') is not null;
select pg_temp.no($$ select save_work('1b000000-0000-4000-8000-000000000001', 'Water filter', 'We made it.', array['http://x.org/a.png'], '', '', false) $$, 'https', 'a picture over http');
select pg_temp.no($$ select save_work('1b000000-0000-4000-8000-000000000001', 'W', 'x', '{}', '', '', false) $$, 'title', 'no title');
select pg_temp.ok($$ select (save_work('1b000000-0000-4000-8000-000000000001', 'Water filter', 'Short.', array['https://example.org/a.png'], '', '<h1>hi</h1>', false)->>'state') = 'draft' $$, 'a draft saves');
select pg_temp.no($$ select save_work('1b000000-0000-4000-8000-000000000001', 'Water filter', 'Short.', '{}', '', '', true, true) $$, 'few sentences', 'sending without a story');
select pg_temp.no($$ select save_work('1b000000-0000-4000-8000-000000000001', 'Water filter', 'We made a filter from sand, gravel and charcoal.', '{}', '', '', false, true) $$, 'sentence', 'sending without the sentence ticked');
select pg_temp.no($$ select show_work((select id from project_works where user_id = auth.uid()), true) $$, 'Send your work first', 'showing a draft');
select pg_temp.ok($$ select (save_work('1b000000-0000-4000-8000-000000000001', 'Water filter', 'We made a filter from sand, gravel and charcoal.', array['https://example.org/a.png'], 'https://example.org/filter', '<h1>hi</h1>', true, true)->>'state') = 'sent' $$, 'sending');
select pg_temp.ok($$ select status = 'submitted' and link like 'https://%#work/%' from competition_entries where user_id = auth.uid() and competition_id = '1b000000-0000-4000-8000-000000000001' $$, 'the entry has the address of the work');
set role anon; select pg_temp.login(null);
select pg_temp.no($$ select get_work(pg_temp.wid('Water filter')) $$, 'not found', 'a visitor reads a work that is not shown') ;
select pg_temp.ok($$ select count(*) = 0 from round_works('1b000000-0000-4000-8000-000000000001') $$, 'the public list of the round is empty');
set role authenticated; select pg_temp.login('pc_adult');
select show_work((select id from project_works where user_id = auth.uid()), true);
set role anon; select pg_temp.login(null);
select pg_temp.ok($$ select count(*) = 1 and bool_and(made_by = 'Adult Surname') from round_works('1b000000-0000-4000-8000-000000000001') $$, 'now everybody sees it, with the maker''s name');
select pg_temp.ok($$ select not (get_work(pg_temp.wid('Water filter'))::text like '%<h1>%') and (get_work(pg_temp.wid('Water filter'))->>'has_code')::boolean $$, 'the page says there is code but never carries it');
select pg_temp.no($$ select get_work_code(pg_temp.wid('Water filter')) $$, 'not found', 'a visitor reads the code before the win');
select pg_temp.no($$ select like_work(pg_temp.wid('Water filter'), true) $$, 'permission', 'a visitor likes');
set role authenticated; select pg_temp.login('pc_out');
select pg_temp.ok($$ select like_work(pg_temp.wid('Water filter'), true) = 1 $$, 'somebody likes it');
select pg_temp.ok($$ select like_work(pg_temp.wid('Water filter'), true) = 1 $$, 'twice is still one');
select pg_temp.no($$ select * from work_queue('1b000000-0000-4000-8000-000000000001') $$, 'organizers and judges', 'a stranger opens the judges'' list');
select pg_temp.no($$ select get_work_code(pg_temp.wid('Water filter')) $$, 'not found', 'a stranger reads the code');
select pg_temp.login('pc_adult');
select pg_temp.no($$ select like_work(pg_temp.wid('Water filter'), true) $$, 'own work', 'liking one''s own work');
select pg_temp.ok($$ select get_work_code(pg_temp.wid('Water filter')) = '<h1>hi</h1>' $$, 'the maker reads their code');

-- ---------- a child ----------
select pg_temp.login('pc_kid'); select enter_competition('1b000000-0000-4000-8000-000000000001') is not null;
select save_work('1b000000-0000-4000-8000-000000000001', 'Solar lamp', 'I built a lamp with a small panel and a jar.', array['https://example.org/l.png'], '', '', true, true) is not null;
select pg_temp.no($$ select show_work((select id from project_works where user_id = auth.uid()), true) $$, 'parent must say yes', 'a child shows a work without a parent');
select pg_temp.login('pc_out'); select pg_temp.no($$ select parent_ok_work(pg_temp.wid('Solar lamp'), true) $$, 'linked parent', 'a stranger says yes for a child');
select pg_temp.login('pc_parent');
select pg_temp.ok($$ select count(*) = 1 from children_works() $$, 'the parent sees the child''s work first');
select parent_ok_work(pg_temp.wid('Solar lamp'), true);
select pg_temp.login('pc_kid'); select show_work((select id from project_works where user_id = auth.uid()), true);
set role anon; select pg_temp.login(null);
select pg_temp.ok($$ select count(*) = 2 and bool_or(made_by = 'Kid') and not bool_or(made_by like '%Surname%' and title = 'Solar lamp') from round_works('1b000000-0000-4000-8000-000000000001') $$, 'a child is shown by first name only');
select pg_temp.hidden($$ select * from project_works $$, 'a visitor reads the table');

-- ---------- two checks, then the win ----------
set role authenticated; select pg_temp.login('pc_judge');
select pg_temp.ok($$ select count(*) = 2 and bool_and(ref like 'W-%') from work_queue('1b000000-0000-4000-8000-000000000001') $$, 'a judge sees the works with references');
select pg_temp.ok($$ select work_queue_code(pg_temp.wid('Water filter')) = '<h1>hi</h1>' $$, 'and reads the code');
select pg_temp.hidden($$ select * from work_checks where checker_id <> auth.uid() $$, 'a judge reads the checks of others');
select pg_temp.ok($$ select (check_work(pg_temp.wid('Water filter'), true, true, 'Works')->>'ok_checks')::int = 1 $$, 'the first check');
select pg_temp.login('pc_admin');
select pg_temp.no($$ select publish_work(pg_temp.wid('Water filter')) $$, 'Two people', 'one check is not enough');
select pg_temp.login('pc_judge'); select pg_temp.no($$ select publish_work(pg_temp.wid('Water filter')) $$, 'Only the organizers', 'a judge publishes');
select pg_temp.login('pc_judge2');
select pg_temp.ok($$ select (check_work(pg_temp.wid('Water filter'), true, false, 'Looks fine')->>'ok_checks')::int = 1 $$, 'a check without testing does not count');
select check_work(pg_temp.wid('Water filter'), true, true, 'Tested on two phones');
select pg_temp.login('pc_adult'); select pg_temp.no($$ select check_work(pg_temp.wid('Water filter'), true, true) $$, 'organizers and judges', 'the maker checks their own work');
select pg_temp.login('pc_admin');
select pg_temp.ok($$ select (publish_work(pg_temp.wid('Water filter'))->>'state') = 'winner' $$, 'two checks and the win');
select pg_temp.no($$ select save_work('1b000000-0000-4000-8000-000000000001', 'Other title', 'We made a filter from sand, gravel and charcoal.', '{}', '', '', true, true) $$, 'Join the competition', 'the admin is no entrant') ;
select pg_temp.login('pc_adult'); select pg_temp.no($$ select save_work('1b000000-0000-4000-8000-000000000001', 'Other title', 'We made a filter from sand, gravel and charcoal.', '{}', '', '', true, true) $$, 'no longer changes', 'changing a published work');
set role anon; select pg_temp.login(null);
select pg_temp.ok($$ select get_work_code(pg_temp.wid('Water filter')) = '<h1>hi</h1>' $$, 'after the win everybody may read the code, to see it in a closed frame');
select pg_temp.no($$ select get_work_code(pg_temp.wid('Solar lamp')) $$, 'not found', 'but not the code of others');

-- ---------- giving back ----------
set role authenticated; select pg_temp.login('pc_kid');
select pg_temp.no($$ select give_back('spam', '', 'I did something nice') $$, 'Choose', 'a wrong kind');
select pg_temp.no($$ select give_back('lab', '', 'ok') $$, 'sentence', 'no words');
select give_back('translation', 'https://example.org/x', 'I translated the words of the pendulum lab into Oromo.') is not null;
select pg_temp.no($$ select review_give(pg_temp.gid(), true) $$, 'team', 'the child accepts their own gift');
select pg_temp.no($$ select * from gives_to_review() $$, 'team', 'a child reads the list to review');
select pg_temp.login('pc_admin');
select pg_temp.ok($$ select count(*) = 1 and bool_and(who <> 'Kid Surname') from gives_to_review() $$, 'the team sees what waits, by board name');
select review_give(pg_temp.gid(), true);
select pg_temp.login('pc_kid'); select pg_temp.ok($$ select count(*) = 1 and bool_and(status = 'accepted') from build_gives where user_id = auth.uid() $$, 'the child sees it accepted');
select pg_temp.ok($$ select (get_work(pg_temp.wid('Solar lamp'))->>'gives')::int = 1 $$, 'and it shows on their work');
select pg_temp.login('pc_out'); select pg_temp.hidden($$ select * from build_gives $$, 'somebody reads the gifts of others');

-- ---------- clean up ----------
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
delete from competitions where id = '1b000000-0000-4000-8000-000000000001';
do $$ begin if exists (select 1 from project_works where competition_id is not null) then raise exception 'TEST FAILED: the works of a round go with it'; end if; end $$;
delete from build_gives where user_id in (select id from profiles where username like 'pc\_%');
delete from profiles where username like 'pc\_%'; delete from auth.users where email like 'pc\_%';
select 'PROJECT CUP TESTS PASSED';
