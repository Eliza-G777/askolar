-- The nerve and muscle lab: listed for everyone, open to visitors, and running the migration again changes nothing an admin has edited.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.yes(v boolean, label text) returns void language plpgsql as $$
begin if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;

begin;
select pg_temp.yes((select kind = 'builtin' and subject_id = 'biology' and branch = 'Human body' from public.labs where id = 'nerve-muscle'), 'the lab is listed under Human body');
update public.labs set title = 'Our nerve lab', published = false where id = 'nerve-muscle';
\ir ../../supabase/migrations/20270122120000_askolar_nerve_lab.sql
select pg_temp.yes((select title = 'Our nerve lab' and not published from public.labs where id = 'nerve-muscle'), 'an admin''s own title, and hiding it, are kept');
update public.labs set published = true where id = 'nerve-muscle';
set local role anon;
select set_config('request.jwt.claims', '{"role":"anon"}', true);
select pg_temp.yes((select count(*) = 1 from public.labs where id = 'nerve-muscle'), 'visitors see the lab');
rollback;
select 'nerve lab: all passed';
