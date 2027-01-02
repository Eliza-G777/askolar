-- =====================================================================
-- Supademy 1.1, reports on shown solutions: only somebody who solved the problem may report, only organizers or staff decide, a taken-down solution stays down.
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

insert into auth.users (email, raw_user_meta_data, raw_app_meta_data) select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'ar_', '')) || ' Surname'), '{"brana":true}'
  from unnest(array['ar_admin', 'ar_a', 'ar_b', 'ar_c']) n;
update profiles set role = 'admin', independent = true where username = 'ar_admin';
update profiles set role = 'student', independent = true, age_band = 'adult' where username in ('ar_a', 'ar_b', 'ar_c');
select sync_role_memberships(id) from profiles where username like 'ar\_%';
create or replace function pg_temp.uid(u text) returns uuid language sql security definer as $$ select id from public.profiles where username = u $$;
create or replace function pg_temp.sub(u text) returns uuid language sql security definer as $$ select id from public.arena_submissions where problem_id = 'rp-x' and user_id = (select id from public.profiles where username = u) $$;
create or replace function pg_temp.st() returns text language sql security definer as $$ select (shared)::text || '/' || (taken_down)::text from public.arena_submissions where id = pg_temp.sub('ar_a') $$;
create or replace function pg_temp.told() returns bigint language sql security definer as $$ select count(*) from public.notifications where kind = 'arena.takedown' and user_id = pg_temp.uid('ar_a') $$;
create or replace function pg_temp.rep() returns uuid language sql security definer as $$ select id from public.arena_reports limit 1 $$;

insert into arena_problems (id, level, topic, title) values ('rp-x', 1, 'first', 'Report test');
insert into arena_submissions (problem_id, user_id, lang, code, passed, total, accepted, shared)
  select 'rp-x', pg_temp.uid(u), 'python', 'print(1)', 3, 3, u <> 'ar_c', u = 'ar_a' from unnest(array['ar_a', 'ar_b', 'ar_c']) u;

set role authenticated; select pg_temp.login('ar_c');
select pg_temp.no($$ select report_solution(pg_temp.sub('ar_a'), 'copied from a book') $$, 'solved the problem', 'somebody who did not solve it reports');
select pg_temp.login('ar_a');
select pg_temp.no($$ select report_solution(pg_temp.sub('ar_a'), 'my own') $$, 'your own', 'a person reports their own solution');
select pg_temp.login('ar_b');
select pg_temp.no($$ select report_solution(pg_temp.sub('ar_b'), 'not shown') $$, 'not shown', 'a solution that is not shown');
select pg_temp.no($$ select report_solution(pg_temp.sub('ar_a'), 'x') $$, 'few words', 'a report without a reason');
select report_solution(pg_temp.sub('ar_a'), 'It has rude words in a comment');
select report_solution(pg_temp.sub('ar_a'), 'It has rude words in a comment');
select pg_temp.hidden($$ select * from arena_reports $$, 'a reader reads the reports table');
select pg_temp.ok($$ select count(*) = 0 from reports_to_review() $$, 'a reader does not see reports to review');
select pg_temp.no($$ select decide_report(pg_temp.rep(), true) $$, 'organizers or the staff', 'a reader decides');
select pg_temp.no($$ select take_down_solution(pg_temp.sub('ar_a')) $$, 'organizers or the staff', 'a reader takes a solution down');
select pg_temp.login('ar_a'); select pg_temp.ok($$ select count(*) = 0 from reports_to_review() $$, 'the author does not see reports');
select pg_temp.login('ar_admin');
select pg_temp.ok($$ select count(*) = 1 and bool_and(code = 'print(1)') from reports_to_review() $$, 'the staff see one open report with the code');
select decide_report(pg_temp.rep(), false);
select pg_temp.ok($$ select count(*) = 0 from reports_to_review() $$, 'a decided report is closed');
select pg_temp.ok($$ select pg_temp.st() = 'true/false' $$, 'kept: still shown');
select take_down_solution(pg_temp.sub('ar_a'));
select pg_temp.ok($$ select pg_temp.st() = 'false/true' $$, 'taken down: no longer shown');
select pg_temp.ok($$ select pg_temp.told() = 1 $$, 'the author is told');
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
update arena_submissions set shared = true where id = pg_temp.sub('ar_a');
do $$ begin if exists (select 1 from arena_submissions where problem_id = 'rp-x' and shared) then raise exception 'TEST FAILED: a taken-down solution was shown again'; end if; end $$;
set role authenticated; select pg_temp.login('ar_b');
select pg_temp.no($$ select report_solution(pg_temp.sub('ar_a'), 'again') $$, 'not shown', 'a taken-down solution is reported again');

-- ---------- clean up ----------
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
delete from arena_problems where id = 'rp-x';
do $$ begin if exists (select 1 from arena_reports) then raise exception 'TEST FAILED: the reports go with the problem'; end if; end $$;
delete from notifications where user_id in (select id from profiles where username like 'ar\_%');
delete from profiles where username like 'ar\_%'; delete from auth.users where email like 'ar\_%';
select 'ARENA REPORTS TESTS PASSED';
