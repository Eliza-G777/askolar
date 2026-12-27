-- A tutor's YouTube on their own page: only YouTube addresses and ids fit, only the tutor changes them, and who reads a profile has not changed.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '{"role":"anon"}' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.refuses(q text) returns boolean language plpgsql as $$ begin execute q; return false; exception when check_violation then return true; end $$;
begin;
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', initcap(replace(n, 'tv_', '')) || ' Bekele'), '{"brana":true}' from unnest(array['tv_tutor', 'tv_draft', 'tv_other', 'tv_pupil']) n;
update profiles set role = 'tutor' where username in ('tv_tutor', 'tv_draft', 'tv_other');
update profiles set role = 'student' where username = 'tv_pupil';
insert into tutor_profiles (user_id, headline, bio, subjects, status, id_checked, reference_checked, agreed_at, listed)
  select id, 'Maths', 'A tutor with ten years in class and many happy students.', array['math'], 'approved', true, true, now(), true from profiles where username = 'tv_tutor';
insert into tutor_profiles (user_id, headline) select id, 'Draft' from profiles where username = 'tv_draft';

set local role authenticated;
select pg_temp.login('tv_tutor');
update tutor_profiles set channel_url = 'https://www.youtube.com/@sara.maths', videos = '[{"id":"WUvTyaaNkzM","title":"Limits"},{"id":"9vKqVkMQHKk","title":""}]' where user_id = auth.uid();
do $$ declare me text := ' where user_id = auth.uid()'; begin
  assert (select status = 'approved' and listed and jsonb_array_length(videos) = 2 from tutor_profiles where user_id = auth.uid()), 'a listed tutor adds videos and stays listed';
  assert pg_temp.refuses('update tutor_profiles set channel_url = ''https://evil.example/@sara''' || me), 'another website is not a channel';
  assert pg_temp.refuses('update tutor_profiles set channel_url = ''javascript:alert(1)''' || me), 'nor is a script';
  assert pg_temp.refuses('update tutor_profiles set channel_url = ''https://www.youtube.com/@a"onclick=x''' || me), 'nor an address with quotes';
  assert pg_temp.refuses('update tutor_profiles set videos = ''[{"id":"short"}]''' || me), 'a video needs an id of the right shape';
  assert pg_temp.refuses('update tutor_profiles set videos = ''[{"id":"WUvTyaaNkzM","title":"x","url":"https://evil.example"}]''' || me), 'nothing else travels with a video';
  assert pg_temp.refuses('update tutor_profiles set videos = ''{"id":"WUvTyaaNkzM"}''' || me), 'it is a list';
  assert pg_temp.refuses('update tutor_profiles set videos = ''["WUvTyaaNkzM"]''' || me), 'of videos, not of words';
  assert pg_temp.refuses('update tutor_profiles set videos = (select jsonb_agg(jsonb_build_object(''id'', ''WUvTyaaNkz'' || n)) from generate_series(1, 7) n)' || me), 'of six at most';
  assert pg_temp.refuses('update tutor_profiles set videos = jsonb_build_array(jsonb_build_object(''id'', ''WUvTyaaNkzM'', ''title'', repeat(''x'', 161)))' || me), 'with titles of a sensible length';
end $$;
select pg_temp.login('tv_other');
do $$ declare n int; begin
  update tutor_profiles set videos = '[]', channel_url = '' where headline = 'Maths'; get diagnostics n = row_count; assert n = 0, 'another tutor changes nothing';
end $$;
select pg_temp.login('tv_pupil');
do $$ begin
  assert (select count(*) from tutor_profiles where headline = 'Maths' and videos->0->>'title' = 'Limits') = 1, 'a student sees the videos of a listed tutor';
  assert not exists (select 1 from tutor_profiles where headline = 'Draft'), 'and still nothing of a tutor who is not listed';
end $$;
rollback;
select 'tutor videos: all passed';
