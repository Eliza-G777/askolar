-- The two labs added in December 2026: listed for everyone, open to visitors, and running the migration again changes nothing an admin has edited.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.yes(v boolean, label text) returns void language plpgsql as $$
begin if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;

begin;
select pg_temp.yes((select count(*) = 2 from public.labs where id in ('calculus-steps', 'breathing-lab') and kind = 'builtin'), 'both labs are listed');
select pg_temp.yes((select branch = 'Calculus' and subject_id = 'math' from public.labs where id = 'calculus-steps'), 'the calculus lab is under Calculus');
select pg_temp.yes((select branch = 'Human body' and subject_id = 'biology' from public.labs where id = 'breathing-lab'), 'the breathing lab is under Human body');
-- an admin renames one: running the file again keeps their words
update public.labs set title = 'Our breathing lab' where id = 'breathing-lab';
\ir ../../supabase/migrations/20270119120000_askolar_two_labs.sql
select pg_temp.yes((select title = 'Our breathing lab' from public.labs where id = 'breathing-lab'), 'an admin''s own title is kept');
-- a visitor who is not signed in can see them
set local role anon;
select set_config('request.jwt.claims', '{"role":"anon"}', true);
select pg_temp.yes((select count(*) = 2 from public.labs where id in ('calculus-steps', 'breathing-lab')), 'visitors see both labs');
rollback;
select 'two labs: all passed';
