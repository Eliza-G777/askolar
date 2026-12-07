-- =====================================================================
-- The Askolar team (platform admins) belongs to no school, and still manages every school.
-- Runs after school_admin_test.sql (same database). elizabeth (1111…) is the platform admin.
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
create or replace function pg_temp.count_is(q text, n int, label text) returns void language plpgsql as $$
declare got int;
begin
  execute 'with x as (' || q || ') select count(*) from x' into got;
  if got <> n then raise exception 'TEST FAILED: % (expected %, got %)', label, n, got; end if;
end $$;
create or replace function pg_temp.changes(q text, n int, label text) returns void language plpgsql as $$
declare got int;
begin
  execute 'with u as (' || q || ' returning 1) select count(*) from u' into got;
  if got <> n then raise exception 'SECURITY TEST FAILED: % (expected % rows changed, got %)', label, n, got; end if;
end $$;
create or replace function pg_temp.is_true(q text, label text) returns void language plpgsql as $$
declare v boolean;
begin
  execute q into v;
  if v is not true then raise exception 'TEST FAILED: %', label; end if;
end $$;


-- the platform admin has no school and no school memberships
select pg_temp.is_true($$ select school_id is null from profiles where id = '11111111-1111-4111-8111-111111111111' $$, 'the platform admin names no school');
select pg_temp.count_is($$ select 1 from memberships where user_id = '11111111-1111-4111-8111-111111111111' and school_id is not null $$, 0, 'the platform admin has no school memberships');
select pg_temp.count_is($$ select 1 from memberships where user_id = '11111111-1111-4111-8111-111111111111' and role = 'platform_admin' $$, 1, 'the platform admin keeps the platform role');

-- and still manages every school
set role authenticated; select pg_temp.login('11111111-1111-4111-8111-111111111111');
select pg_temp.is_true($$ select public.school_admin_of(id) and public.staff_in(id) from schools where slug = 'dangila-gss' $$, 'the platform admin manages school 1');
select pg_temp.is_true($$ select public.my_school() is null $$, 'no school is the platform admin''s own');
select pg_temp.is_true($$ select count(*) > 0 from profiles where school_id is not null $$, 'the platform admin sees the people of every school');
-- cannot be put back into a school
select pg_temp.changes($$ update profiles set school_id = (select id from schools where slug = 'dangila-gss') where id = '11111111-1111-4111-8111-111111111111' $$, 1, 'the update runs');
select pg_temp.is_true($$ select school_id is null from profiles where id = '11111111-1111-4111-8111-111111111111' $$, 'a platform admin stays without a school');

-- someone made a platform admin leaves their school; a teacher can't do it to themself
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
update profiles set role = 'admin' where id = '55555555-5555-4555-8555-555555555555';
select pg_temp.is_true($$ select school_id is null from profiles where id = '55555555-5555-4555-8555-555555555555' $$, 'a new platform admin leaves their school');
update profiles set role = 'teacher', school_id = (select id from schools where slug = 'dangila-gss') where id = '55555555-5555-4555-8555-555555555555';
select pg_temp.is_true($$ select school_id is not null from profiles where id = '55555555-5555-4555-8555-555555555555' $$, 'a teacher can be put back in a school');
select pg_temp.login('22222222-2222-4222-8222-222222222222');
set role authenticated;
do $$ begin update profiles set school_id = null where id = auth.uid(); exception when others then null; end $$;
select pg_temp.is_true($$ select school_id is not null from profiles where id = '22222222-2222-4222-8222-222222222222' $$, 'a teacher cannot leave their school by themself');
reset role;
select 'Platform admin tests passed';
