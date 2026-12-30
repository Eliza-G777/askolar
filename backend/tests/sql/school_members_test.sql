-- People without a school are in no school, also after the first migrations have run again.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data) values ('sm_a@test.local', '{"username":"sm_a","full_name":"Person A"}', '{"brana":true}');
do $$ declare a uuid := (select id from public.profiles where username = 'sm_a'); own int; begin
  if (select school_id from public.profiles where id = a) is not null then raise exception 'TEST SETUP: this person should have no school'; end if;
  select count(*) into own from public.memberships m join public.profiles p on p.id = m.user_id where m.source = 'role' and m.school_id = p.school_id;
  if own = 0 then raise exception 'TEST SETUP: nobody has a school'; end if;
  -- what the first migration does when it runs again
  insert into public.memberships (user_id, school_id, role, source) values (a, public.default_school(), 'student', 'role');
end $$;
\i supabase/migrations/20270206120000_supademy_school_members.sql
do $$ declare a uuid := (select id from public.profiles where username = 'sm_a'); begin
  if exists (select 1 from public.memberships where user_id = a) then raise exception 'TEST FAILED: a person without a school is a member of one'; end if;
  if not exists (select 1 from public.memberships m join public.profiles p on p.id = m.user_id where p.username = 'sara' and m.school_id = p.school_id) then raise exception 'TEST FAILED: a pupil lost their own school'; end if;
  if not exists (select 1 from public.memberships where source = 'manual' and school_id is not null) then raise exception 'TEST FAILED: a membership given by hand was lost'; end if;
end $$;
delete from public.profiles where username = 'sm_a'; delete from auth.users where email = 'sm_a@test.local';
select null from set_config('request.jwt.claims', '', false);
select 'school members ok' as result;
