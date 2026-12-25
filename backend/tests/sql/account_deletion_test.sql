-- Asking for an account to be deleted: the person sees and takes back their own request, only the Askolar team sees the others,
-- nobody writes the table directly, and nothing personal stays once the account is gone. Everything is rolled back.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '{"role":"anon"}' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false); select null::void;
$$;
create or replace function pg_temp.yes(v boolean, label text) returns void language plpgsql as $$
begin if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;
create or replace function pg_temp.refused(q text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then return; end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
create or replace function pg_temp.uid(u text) returns uuid language sql security definer as $$ select id from public.profiles where username = u $$;
create or replace function pg_temp.told(u text) returns bigint language sql security definer as $$
  select count(*) from public.notifications n join public.profiles p on p.id = n.user_id where p.username = u and n.kind = 'account.deletion'
$$;

begin;
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'ad_', '')) || ' Alemu'), '{"brana":true}'
from unnest(array['ad_student', 'ad_other', 'ad_team', 'ad_child']) n;
set session_replication_role = replica;
update profiles set role = 'admin' where username = 'ad_team';
update profiles set role = 'student', independent = true, age_band = 'adult' where username in ('ad_student', 'ad_other');
update profiles set role = 'student', independent = true, age_band = '13to17' where username = 'ad_child';
set session_replication_role = origin;

set role anon;
select pg_temp.login(null);
select pg_temp.refused($q$select request_account_deletion('')$q$, 'a visitor cannot ask');
select pg_temp.refused($q$select my_deletion_request()$q$, 'a visitor cannot read a request');
select pg_temp.refused($q$select * from deletion_requests$q$, 'a visitor cannot read the table');

set role authenticated;
select pg_temp.login('ad_student');
select pg_temp.yes(my_deletion_request() is null, 'nothing is asked for to begin with');
select pg_temp.refused($q$select request_account_deletion(repeat('x', 501))$q$, 'a very long note is refused');
select pg_temp.yes((request_account_deletion('  moving away  ') ->> 'status') = 'open', 'asking opens a request');
select pg_temp.yes(my_deletion_request() ->> 'note' = 'moving away', 'the person sees their own request');
select pg_temp.yes((request_account_deletion('again') ->> 'id') = (my_deletion_request() ->> 'id'), 'asking twice keeps the one request');
select pg_temp.yes(pg_temp.told('ad_team') = 1, 'the team is told once');
select pg_temp.refused($q$insert into deletion_requests (user_id) values (auth.uid())$q$, 'nobody writes the table directly');
select pg_temp.refused($q$update deletion_requests set status = 'done' where user_id = auth.uid()$q$, 'nobody changes the table directly');
select pg_temp.refused($q$select deletion_request_list()$q$, 'only the team sees the list');
select pg_temp.refused($q$select close_deletion_request((my_deletion_request() ->> 'id')::uuid)$q$, 'only the team closes a request');

select pg_temp.login('ad_other');
select pg_temp.yes(my_deletion_request() is null and (select count(*) from deletion_requests) = 0, 'another person sees nothing of it');

select pg_temp.login('ad_student');
select null from cancel_account_deletion();
select pg_temp.yes(my_deletion_request() is null, 'taking it back closes it');
select null from request_account_deletion('');
select pg_temp.yes(pg_temp.told('ad_team') = 1, 'asking again the same day does not send the team a second notice');

select pg_temp.login('ad_team');
select pg_temp.yes(jsonb_array_length(deletion_request_list()) = 1 and deletion_request_list() -> 0 ->> 'username' = 'ad_student', 'the team sees who asked');
select pg_temp.yes(deletion_request_list() -> 0 ->> 'child' = 'false', 'the list says this one is an adult');
select null from close_deletion_request((deletion_request_list() -> 0 ->> 'id')::uuid);
select pg_temp.yes(deletion_request_list() = '[]'::jsonb, 'a handled request leaves the list');
select pg_temp.refused($q$select close_deletion_request((select id from deletion_requests where status = 'done' limit 1))$q$, 'a closed request cannot be closed again');

-- the account goes: its request stays as a record with nobody's name on it
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
delete from auth.users where email = 'ad_student@test.local';
select pg_temp.yes((select count(*) from deletion_requests where user_id is null and note = '') = 2, 'nothing personal is left behind');

-- also when the account is removed before anyone marks the request done
set role authenticated;
select pg_temp.login('ad_child');
select null from request_account_deletion('a private word');
select pg_temp.login('ad_team');
select pg_temp.yes(deletion_request_list() -> 0 ->> 'child' = 'true', 'the list says when a child asked');
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
delete from auth.users where email = 'ad_child@test.local';
select pg_temp.yes((select count(*) from deletion_requests where status = 'open' and user_id is null and note = '') = 1, 'the note goes with the account, also on an open request');
set role authenticated;
select pg_temp.login('ad_team');
select null from close_deletion_request((deletion_request_list() -> 0 ->> 'id')::uuid);
rollback;
select 'account deletion tests passed';
