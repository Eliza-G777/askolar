-- Supademy 1.1: the clean-up of files nobody uses. It names only my own, only old ones, and only those that nothing points at.
-- Everything is inside a transaction that is rolled back.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '{"role":"anon"}' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.yes(v boolean, label text) returns void language plpgsql as $$
begin if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;
create or replace function pg_temp.uid(u text) returns uuid language sql security definer as $$ select id from public.profiles where username = u $$;
begin;
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', 'Person ' || n), '{"brana":true}' from unnest(array['up_teach', 'up_other', 'up_kid']) n;
update profiles set role = 'teacher' where username in ('up_teach', 'up_other');
insert into storage.objects (bucket_id, name, created_at)
select b, pg_temp.uid(u) || '/' || f, now() - make_interval(days => d) from (values
  ('studio-files', 'up_teach', '11111111-1111-4111-8111-111111111111.mp4', 20), ('studio-files', 'up_teach', '22222222-2222-4222-8222-222222222222.mp4', 20),
  ('studio-files', 'up_teach', '33333333-3333-4333-8333-333333333333.mp4', 2), ('library-files', 'up_teach', 'old.pdf', 20), ('library-files', 'up_teach', 'used.pdf', 20),
  ('studio-files', 'up_other', '44444444-4444-4444-8444-444444444444.mp4', 20), ('hand-ins', 'up_kid', 'a/old.jpg', 20), ('hand-ins', 'up_kid', 'a/used.jpg', 20)) v(b, u, f, d);
insert into studio_files (owner_id, kind, title, path, mime, size_bytes) values (pg_temp.uid('up_teach'), 'video', 'Used', pg_temp.uid('up_teach') || '/22222222-2222-4222-8222-222222222222.mp4', 'video/mp4', 10);
insert into library_books (id, country, kind, subject, grade, title, lang, source, how, added_by, status, file_path)
  values ('u-uptest', 'ET', 'guide', 'physics', '9', 'Used book', 'en', 'Shared', 'file', pg_temp.uid('up_teach'), 'pending', pg_temp.uid('up_teach') || '/used.pdf');

select pg_temp.login('up_teach'); set role authenticated;
do $$ begin
  perform pg_temp.yes((select array_agg(split_part(name, '/', 2) order by name) from public.unused_uploads()) = array['11111111-1111-4111-8111-111111111111.mp4', 'old.pdf'], 'my old files that nothing uses, and no others');
  perform pg_temp.yes(exists (select 1 from storage.objects where name like '%11111111-1111-4111-8111-111111111111.mp4'), 'I can see my own unused file, so Storage can remove it');
  perform pg_temp.yes(not exists (select 1 from storage.objects where name like '%44444444-4444-4444-8444-444444444444.mp4'), 'and nobody else''s');
end $$;
with d as (delete from storage.objects where bucket_id = 'studio-files' and name like '%.mp4' returning 1) select pg_temp.yes((select count(*) from d) = 3, 'only files in my own folder can be removed');
reset role; select pg_temp.login('up_kid'); set role authenticated;
do $$ begin perform pg_temp.yes((select count(*) from public.unused_uploads()) = 2, 'a student is told about their own photos only'); end $$;
reset role; select pg_temp.login(null); set role anon;
do $$ begin
  begin perform public.unused_uploads(); exception when insufficient_privilege then return; end;
  raise exception 'SECURITY TEST FAILED: a visitor may not ask';
end $$;
reset role;
rollback;
select 'uploads_test passed';
