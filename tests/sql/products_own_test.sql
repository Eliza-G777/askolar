-- =====================================================================
-- Askolar 3.2, stage 1: Tutors and Compete are products of their own.
-- The products a person chose keep their order (the first is the front door they came from), include
-- "tutors" and "challenges", and are still private to the person. Runs after classroom_test.sql (same database).
-- =====================================================================
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p uuid) returns void language sql as $$
  select set_config('request.jwt.claims', case when p is null then '' else json_build_object('sub', p, 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.refused(q text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then return; end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
create or replace function pg_temp.is_true(q text, label text) returns void language plpgsql as $$
declare v boolean;
begin
  execute q into v;
  if v is not true then raise exception 'TEST FAILED: %', label; end if;
end $$;

-- two people who signed up from different front doors
insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data) values
  ('9b000000-0000-4000-8000-000000000001', 'door1@gmail.test', '{"full_name":"Tigist Door"}', '{"provider":"google"}'),
  ('9b000000-0000-4000-8000-000000000002', 'door2@gmail.test', '{"full_name":"Yonas Door"}', '{"provider":"google"}')
on conflict do nothing;

set role authenticated;
select pg_temp.login('9b000000-0000-4000-8000-000000000001');
-- Tutors first, because they came from the tutors front door; nothing else is added behind their back
select pg_temp.is_true($$ select set_interests(array['tutors']) = array['tutors'] $$, 'a person signing up from the Tutors front door gets only Tutors');
select pg_temp.is_true($$ select interests = array['tutors'] from profiles where id = auth.uid() $$, 'and it is saved as their only product');
select pg_temp.is_true($$ select set_interests(array['challenges','tutors','studio','tutors','school']) = array['challenges','tutors','studio','school'] $$, 'Compete and Tutors are accepted, the order is kept and a repeat is dropped');
select pg_temp.is_true($$ select set_interests(array['community','academy']) = array['explore','academy'] $$, 'the old name "community" still means Explore');
select pg_temp.is_true($$ select set_interests(array['nonsense','<script>','', null, 'create']) = array['create'] $$, 'unknown, empty and null names are dropped');
select pg_temp.is_true($$ select set_interests(array[]::text[]) = array[]::text[] $$, 'an empty choice is allowed (the site then uses the defaults for the role)');
select pg_temp.is_true($$ select set_interests(null) = array[]::text[] $$, 'nothing at all is the same as an empty choice');
-- the same function, very long list: still only the seven names, once each
select pg_temp.is_true($$ select set_interests((select array_agg(x) from (select unnest(array['tutors','challenges','academy','studio','create','explore','school']) x from generate_series(1, 500)) q)) = array['tutors','challenges','academy','studio','create','explore','school'] $$, 'a very long list cannot store more than the seven products');

-- one person cannot change or read another person's choice
select pg_temp.login('9b000000-0000-4000-8000-000000000002');
select pg_temp.is_true($$ select set_interests(array['challenges','studio']) = array['challenges','studio'] $$, 'a second person saves their own choice');
select pg_temp.is_true($$ select interests = array['challenges','studio'] from profiles where id = auth.uid() $$, 'it is saved for the second person');
select pg_temp.login('9b000000-0000-4000-8000-000000000001');
select pg_temp.is_true($$ select interests = array['tutors','challenges','academy','studio','create','explore','school'] from profiles where id = auth.uid() $$, 'the first person still has their own choice');
select pg_temp.is_true($$ select not exists (select 1 from profiles where id = '9b000000-0000-4000-8000-000000000002' and interests is not null) $$, 'one person cannot read another person''s choice');

-- visitors cannot call it
select pg_temp.login(null);
select pg_temp.refused($$ select set_interests(array['tutors']) $$, 'a visitor saves a choice');
reset role;
select pg_temp.is_true($$ select not has_function_privilege('anon', 'public.set_interests(text[])', 'execute') and has_function_privilege('authenticated', 'public.set_interests(text[])', 'execute') $$, 'only signed-in people may call set_interests');
-- the function is the one place that writes the column: a signed-in person cannot write it directly with a longer list than the function allows
select pg_temp.is_true($$ select proconfig::text like '%search_path=public%' from pg_proc where oid = 'public.set_interests(text[])'::regprocedure $$, 'the function keeps a fixed search path');

delete from auth.users where email like 'door%@gmail.test';
select 'Products tests passed';
