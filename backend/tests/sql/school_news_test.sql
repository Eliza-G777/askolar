-- Askolar 3.4: a school's notice tells its students and their linked parents once each, in their own language; nobody else is
-- told. A parent reads their children's schools' notices and public calendar in one call.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
$$;
insert into schools (id, slug, name) values ('5c400000-0000-4000-8000-000000000001', 'sn-a', 'Notice School A'), ('5c400000-0000-4000-8000-000000000002', 'sn-b', 'Notice School B');
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', 'Person ' || n), '{"brana":true}'
from unnest(array['sn_kid1', 'sn_kid2', 'sn_kidb', 'sn_mum', 'sn_dad', 'sn_quiet', 'sn_pending', 'sn_young', 'sn_other', 'sn_teach']) n;
update profiles set role = 'student', school_id = '5c400000-0000-4000-8000-000000000001' where username in ('sn_kid1', 'sn_kid2');
update profiles set role = 'student', school_id = '5c400000-0000-4000-8000-000000000002' where username = 'sn_kidb';
update profiles set role = 'parent' where username in ('sn_mum', 'sn_dad', 'sn_quiet', 'sn_pending', 'sn_young', 'sn_other');
update profiles set role = 'teacher', school_id = '5c400000-0000-4000-8000-000000000001' where username = 'sn_teach';
update profiles set full_name = 'Abel Tesfaye' where username = 'sn_kid1';
update profiles set full_name = 'Beti Tesfaye' where username = 'sn_kid2';
update profiles set lang = 'am' where username = 'sn_dad';
update profiles set age_band = '13to17' where username = 'sn_young';
insert into guardianships (guardian_id, student_id, relation, status)
select g.id, k.id, 'parent', case g.username when 'sn_pending' then 'pending' else 'active' end
from (values ('sn_mum', 'sn_kid1'), ('sn_mum', 'sn_kid2'), ('sn_dad', 'sn_kid1'), ('sn_quiet', 'sn_kid1'),
             ('sn_pending', 'sn_kid1'), ('sn_young', 'sn_kid2'), ('sn_other', 'sn_kidb')) v(g, k)
join profiles g on g.username = v.g join profiles k on k.username = v.k;
insert into notification_prefs (user_id, grp, in_app, push) select id, 'school', false, false from profiles where username = 'sn_quiet';
insert into school_events (school_id, title, kind, starts_on, public) values
  ('5c400000-0000-4000-8000-000000000001', 'Parents day', 'meeting', current_date + 3, true),
  ('5c400000-0000-4000-8000-000000000001', 'Staff only', 'meeting', current_date + 4, false),
  ('5c400000-0000-4000-8000-000000000001', 'Last week', 'event', current_date - 7, true),
  ('5c400000-0000-4000-8000-000000000002', 'B day', 'event', current_date + 3, true);
delete from notifications where user_id in (select id from profiles where username like 'sn\_%');

-- a teacher of school A posts a notice (the school is filled in by the table's default)
select pg_temp.login('sn_teach'); set role authenticated;
insert into news (title, body) values ('Sports day on Friday', 'Bring water.');
reset role;

do $$
declare who text; n notifications; got text;
begin
  select string_agg(p.username, ',' order by p.username) into got
  from notifications x join profiles p on p.id = x.user_id where p.username like 'sn\_%' and x.kind = 'school.news';
  if got is distinct from 'sn_dad,sn_kid1,sn_kid2,sn_mum' then
    raise exception 'SECURITY TEST FAILED: the notice reached %', coalesce(got, 'nobody'); end if;
  select x.* into n from notifications x where x.user_id = (select id from profiles where username = 'sn_kid1') and x.kind = 'school.news';
  if n.title <> 'New notice from Notice School A' or n.body <> 'Sports day on Friday' or n.link <> '#my/school/notices' then
    raise exception 'TEST FAILED: the student got "%" / "%" %', n.title, n.body, n.link; end if;
  select x.* into n from notifications x where x.user_id = (select id from profiles where username = 'sn_mum') and x.kind = 'school.news';
  if n.link <> '#my/family/school' then raise exception 'TEST FAILED: the parent link was %', n.link; end if;
  if public.notification_group('school.news') <> 'school' then raise exception 'TEST FAILED: the School switch does not cover it'; end if;
end $$;

-- the parent who reads Amharic sees it in Amharic
select pg_temp.login('sn_dad'); set role authenticated;
do $$ declare t text; begin
  select title into t from public.my_notifications(10);
  if t <> 'ከNotice School A አዲስ ማስታወቂያ' then raise exception 'TEST FAILED: the Amharic title was "%"', t; end if;
end $$;
reset role;

-- Askolar's own news tells nobody, and editing a school notice tells nobody again
insert into news (title, school_id) values ('Askolar is new', null);
update news set body = 'Bring water and a hat.' where title = 'Sports day on Friday';
do $$ begin
  if (select count(*) from notifications x join profiles p on p.id = x.user_id where p.username like 'sn\_%' and x.kind = 'school.news') <> 4 then
    raise exception 'TEST FAILED: an edit or an Askolar-wide item notified'; end if;
end $$;

-- the parent's School screen: both children's school once, that school's notices, and only public events still to come
select pg_temp.login('sn_mum'); set role authenticated;
do $$
declare f jsonb := public.family_school();
begin
  if jsonb_array_length(f->'schools') <> 1 or f->'schools'->0->>'children' <> 'Abel, Beti' then
    raise exception 'TEST FAILED: schools were %', f->'schools'; end if;
  if (select count(*) from jsonb_array_elements(f->'notices') e where e->>'title' = 'Sports day on Friday') <> 1
     or (select count(*) from jsonb_array_elements(f->'notices') e where e->>'title' = 'Askolar is new') <> 0 then
    raise exception 'TEST FAILED: notices were %', f->'notices'; end if;
  if (select string_agg(e->>'title', ',') from jsonb_array_elements(f->'events') e) is distinct from 'Parents day' then
    raise exception 'SECURITY TEST FAILED: events were %', f->'events'; end if;
end $$;
reset role;

-- a pending link shows nothing, and a visitor cannot call it at all
select pg_temp.login('sn_pending'); set role authenticated;
do $$ declare f jsonb := public.family_school(); begin
  if f->'schools' <> '[]'::jsonb or f->'notices' <> '[]'::jsonb or f->'events' <> '[]'::jsonb then
    raise exception 'SECURITY TEST FAILED: an unconfirmed parent got %', f; end if;
end $$;
reset role;
select pg_temp.login(null); set role anon;
do $$ begin
  begin
    perform public.family_school();
    raise exception 'SECURITY TEST FAILED: a visitor called family_school';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;

delete from news where title in ('Sports day on Friday', 'Askolar is new');
delete from auth.users where email like 'sn\_%@test.local';
delete from schools where slug in ('sn-a', 'sn-b');
select 'school news tests passed';
