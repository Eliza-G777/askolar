-- Supademy: favourite tutors. A person's own list, never someone else's; a favourite tutor in Find a tutor
-- sorts first. Everything is inside a transaction that is rolled back.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '{"role":"anon"}' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.yes(v boolean, label text) returns void language plpgsql as $$
begin if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;
create or replace function pg_temp.refused(q text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then return; end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
create or replace function pg_temp.uid(u text) returns uuid language sql security definer as $$ select id from public.profiles where username = u $$;

begin;
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', 'Person ' || n), '{"brana":true}'
from unnest(array['tf_family', 'tf_other', 'tf_tutor1', 'tf_tutor2']) n;
update profiles set role = 'tutor' where username in ('tf_tutor1', 'tf_tutor2');
insert into tutor_profiles (user_id, status) values (pg_temp.uid('tf_tutor1'), 'draft'), (pg_temp.uid('tf_tutor2'), 'draft');

select pg_temp.login('tf_family'); set role authenticated;
select pg_temp.refused($$ select set_favourite_tutor('00000000-0000-4000-8000-000000000000', true) $$, 'a tutor that does not exist');
select null from set_favourite_tutor(pg_temp.uid('tf_tutor1'), true);
select null from set_favourite_tutor(pg_temp.uid('tf_tutor2'), true);
select pg_temp.yes((select array_length(my_favourite_tutors(), 1) = 2), 'both favourites are kept');
select null from set_favourite_tutor(pg_temp.uid('tf_tutor1'), false);
select pg_temp.yes((select my_favourite_tutors() = array[pg_temp.uid('tf_tutor2')]), 'removing one leaves the other');
select pg_temp.refused($$ insert into tutor_favourites (user_id, tutor_id) values (pg_temp.uid('tf_other'), pg_temp.uid('tf_tutor1')) $$, 'writing a favourite for someone else');

select pg_temp.login('tf_other'); set role authenticated;
select pg_temp.yes((select coalesce(array_length(my_favourite_tutors(), 1), 0) = 0), 'a different person starts with no favourites');
select pg_temp.yes((select not exists(select 1 from tutor_favourites where user_id <> auth.uid())), 'reading someone else''s favourites returns nothing');

select pg_temp.login(null); set role anon;
select pg_temp.refused($$ select set_favourite_tutor(pg_temp.uid('tf_tutor1'), true) $$, 'a visitor who is not logged in');
rollback;
select 'favourites tests passed';
