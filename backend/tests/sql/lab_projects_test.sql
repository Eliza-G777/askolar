-- A project in any lab: it remembers its lab, only the owner's own choice lists it for their school, and a child's full name stays with their teachers.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '{"role":"anon"}' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.titles(p_lab text) returns text[] language sql as $$ select coalesce(array_agg(x->>'title' order by x->>'title'), '{}') from jsonb_array_elements(lab_projects(p_lab)) x $$;
begin;
insert into schools (id, slug, name) values ('5c500000-0000-4000-8000-000000000001', 'lp-a', 'Project School A'), ('5c500000-0000-4000-8000-000000000002', 'lp-b', 'Project School B');
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'lp_', '')) || ' Bekele'), '{"brana":true}'
from unnest(array['lp_abel', 'lp_hana', 'lp_other', 'lp_alone', 'lp_teach', 'lp_teachb', 'lp_mum']) n;
update profiles set role = 'student', school_id = '5c500000-0000-4000-8000-000000000001' where username in ('lp_abel', 'lp_hana');
update profiles set role = 'student', school_id = '5c500000-0000-4000-8000-000000000002' where username = 'lp_other';
update profiles set role = 'student', school_id = null where username = 'lp_alone';
update profiles set role = 'teacher', school_id = '5c500000-0000-4000-8000-000000000001' where username = 'lp_teach';
update profiles set role = 'teacher', school_id = '5c500000-0000-4000-8000-000000000002' where username = 'lp_teachb';
update profiles set role = 'parent', school_id = '5c500000-0000-4000-8000-000000000001' where username = 'lp_mum';

set local role authenticated;
select pg_temp.login('lp_abel');
insert into projects (id, kind, title, lab_id, listed, is_public) values
  ('5d000000-0000-4000-8000-000000000001', 'lab', 'One-second clock', 'pendulum-energy', true, false),
  ('5d000000-0000-4000-8000-000000000002', 'lab', 'Draft clock', 'pendulum-energy', false, false),
  ('5d000000-0000-4000-8000-000000000003', 'lab', 'Linked clock', 'pendulum-energy', false, true),
  ('5d000000-0000-4000-8000-000000000004', 'other', 'Loose', null, true, false);
insert into projects (id, kind, title) values ('5d000000-0000-4000-8000-000000000005', 'circuit', 'Old circuit');
do $$ begin
  assert (select lab_id from projects where title = 'Old circuit') = 'circuit-studio', 'a studio project belongs to its studio, even when an older app does not say so';
  assert (select not listed from projects where title = 'Loose'), 'a project without a lab cannot be listed';
  assert pg_temp.titles('pendulum-energy') = '{"Draft clock","Linked clock","One-second clock"}', 'the owner sees all of theirs on the lab';
  assert (select bool_and((x->>'mine')::boolean) from jsonb_array_elements(lab_projects('pendulum-energy')) x), 'marked as theirs';
end $$;

select pg_temp.login('lp_hana');
do $$ begin
  assert pg_temp.titles('pendulum-energy') = '{"One-second clock"}', 'a schoolmate sees only what was listed: not a draft, and not one shared by link alone';
  assert lab_projects('pendulum-energy')->0->>'owner' = 'Abel B.', 'with first name and initial';
  assert pg_temp.titles('ohms-law') = '{}', 'other labs stay empty';
  assert public_project('5d000000-0000-4000-8000-000000000001')->>'owner' = 'Abel B.', 'and can open it';
  assert public_project('5d000000-0000-4000-8000-000000000002') is null, 'a draft stays closed';
  assert (select count(*) from projects) = 0, 'the table itself shows a student only their own';
  begin perform unlist_project('5d000000-0000-4000-8000-000000000001'); assert false, 'a schoolmate cannot take it off the list'; exception when raise_exception then null; end;
  begin perform project_owner(auth.uid()); assert false, 'the name helper is not callable'; exception when insufficient_privilege then null; end;
end $$;

select pg_temp.login('lp_other');
do $$ begin assert pg_temp.titles('pendulum-energy') = '{}' and public_project('5d000000-0000-4000-8000-000000000001') is null, 'another school sees nothing'; end $$;
select pg_temp.login('lp_alone');
do $$ begin assert pg_temp.titles('pendulum-energy') = '{}' and public_project('5d000000-0000-4000-8000-000000000001') is null, 'nor does someone without a school'; end $$;
select pg_temp.login('lp_mum');
do $$ begin assert pg_temp.titles('pendulum-energy') = '{}' and public_project('5d000000-0000-4000-8000-000000000001') is null, 'nor another family''s parent'; end $$;
select pg_temp.login('lp_teachb');
do $$ begin
  assert pg_temp.titles('pendulum-energy') = '{}' and public_project('5d000000-0000-4000-8000-000000000002') is null, 'nor another school''s teacher';
  begin perform unlist_project('5d000000-0000-4000-8000-000000000001'); assert false, 'who cannot unlist it either'; exception when raise_exception then null; end;
end $$;

set local role anon;
select pg_temp.login(null);
do $$ begin
  assert public_project('5d000000-0000-4000-8000-000000000003')->>'owner' = 'Abel B.', 'a visitor with the link sees first name and initial, not the full name';
  assert public_project('5d000000-0000-4000-8000-000000000001') is null, 'listed for a school is not public';
  begin perform lab_projects('pendulum-energy'); assert false, 'visitors get no list'; exception when insufficient_privilege then null; end;
end $$;

set local role authenticated;
select pg_temp.login('lp_teach');
do $$ begin
  assert pg_temp.titles('pendulum-energy') = '{"Draft clock","Linked clock","One-second clock"}', 'their own teacher sees the drafts too';
  assert lab_projects('pendulum-energy')->0->>'owner' = 'Abel Bekele', 'with the full name';
  assert (public_project('5d000000-0000-4000-8000-000000000001')->>'can_unlist')::boolean, 'and may take it off the list';
  perform unlist_project('5d000000-0000-4000-8000-000000000001');
end $$;
select pg_temp.login('lp_hana');
do $$ begin assert pg_temp.titles('pendulum-energy') = '{}', 'then schoolmates no longer see it'; end $$;
rollback;
select 'lab projects: all passed';
