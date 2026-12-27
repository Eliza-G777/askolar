-- The four project studios: the new biology lab is there, the others have their new names, and an admin's own words are kept.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.yes(v boolean, label text) returns void language plpgsql as $$
begin if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;
begin;
select pg_temp.yes((select kind = 'builtin' and subject_id = 'biology' and branch = 'Investigations' and published from public.labs where id = 'bio-studio'), 'the investigation studio is a biology lab');
select pg_temp.yes((select title like 'Electronics bench%' and blurb like '%oscilloscope%' from public.labs where id = 'circuit-studio'), 'the circuit studio has its new name');
select pg_temp.yes((select title like 'Engineering design studio%' and blurb like '%strength check%' from public.labs where id = 'cad-studio'), 'the design studio has its new name');
select pg_temp.yes((select title like 'Synthesis studio%' and blurb like '%limiting reagent%' from public.labs where id = 'molecule-studio'), 'the chemistry studio has its new name');
update public.labs set title = 'Our bench', blurb = 'Ours' where id = 'circuit-studio';
update public.labs set title = 'Our field work', published = false, position = 9 where id = 'bio-studio';
\ir ../../supabase/migrations/20270129120000_askolar_project_studios.sql
select pg_temp.yes((select title = 'Our bench' and blurb = 'Ours' from public.labs where id = 'circuit-studio'), 'an admin''s own words are kept');
select pg_temp.yes((select title = 'Our field work' and not published and position = 9 from public.labs where id = 'bio-studio'), 'a hidden, renamed studio stays as it is');
-- a student's investigation is kept as a project of that lab
select null from set_config('request.jwt.claims', json_build_object('sub', (select id from public.profiles where role = 'student' limit 1), 'role', 'authenticated')::text, true);
set local role authenticated;
insert into public.projects (user_id, kind, title, lab_id, data) values (auth.uid(), 'lab', 'My investigation', 'bio-studio', '{"sys":"enzyme"}');
select pg_temp.yes((select count(*) = 1 from public.projects where lab_id = 'bio-studio' and user_id = auth.uid()), 'a student can save an investigation');
rollback;
select 'project studios: ok';
