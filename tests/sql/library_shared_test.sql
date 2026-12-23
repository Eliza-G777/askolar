-- Askolar 3.2: teachers share books. Only teachers and tutors may; nothing shows to others until an admin approves; files are private until then.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.refused_with(q text, fragment text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then
    if position(lower(fragment) in lower(sqlerrm)) = 0 then raise exception 'TEST FAILED: % (refused, but with "%")', label, sqlerrm; end if;
    return;
  end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', 'Person ' || n), '{"brana":true}' from unnest(array['lb_teach', 'lb_teach2', 'lb_stu', 'lb_admin']) n;
update profiles set role = 'teacher' where username in ('lb_teach', 'lb_teach2');
update profiles set role = 'admin' where username = 'lb_admin';
select pg_temp.login('lb_teach');
create temp table ids (k text, v text);
grant all on ids to public;
set role authenticated;
-- a teacher shares a link and a PDF
insert into ids select 'link', public.library_submit('My physics notes', 'guide', 'physics', '10', 'https://example.org/notes', '', 'Short notes', true);
insert into ids select 'file', public.library_submit('Chemistry revision', 'guide', 'chemistry', '11', null, (select id from public.profiles where username = 'lb_teach') || '/rev.pdf', '', true);
do $$ begin
  if (select count(*) from public.library_books where added_by is not null and status = 'pending' and published = false) <> 2 then raise exception 'TEST FAILED: shared books are not waiting for review'; end if;
end $$;
-- the rules of sharing
select pg_temp.refused_with($q$select public.library_submit('No rights', 'guide', 'physics', '10', 'https://example.org/x', '', '', false)$q$, 'confirm', 'sharing without confirming the rights');
select pg_temp.refused_with($q$select public.library_submit('Plain link', 'guide', 'physics', '10', 'http://example.org/x', '', '', true)$q$, 'https', 'an http link');
select pg_temp.refused_with($q$select public.library_submit('Both', 'guide', 'physics', '10', 'https://example.org/x', 'a/b.pdf', '', true)$q$, 'either', 'a link and a file together');
select pg_temp.refused_with($q$select public.library_submit('Nothing', 'guide', 'physics', '10', '', '', '', true)$q$, 'either', 'neither a link nor a file');
select pg_temp.refused_with($q$select public.library_submit('Other folder', 'guide', 'physics', '10', null, '11111111-1111-1111-1111-111111111111/x.pdf', '', true)$q$, 'own folder', 'a file in someone else''s folder');
select pg_temp.refused_with($q$select public.library_submit('Not a pdf', 'guide', 'physics', '10', null, (select id::text from public.profiles where username = 'lb_teach') || '/x.exe', '', true)$q$, 'pdf', 'a file that is not a PDF');
select pg_temp.refused_with($q$select public.library_submit('Bad kind', 'pirate', 'physics', '10', 'https://example.org/x', '', '', true)$q$, 'kind', 'a made-up kind');

do $$ declare n int; begin
  update public.library_books set status = 'approved', published = true where id in (select v from ids); get diagnostics n = row_count;
  if n <> 0 then raise exception 'SECURITY TEST FAILED: a teacher approved their own book'; end if;
end $$;
-- only the sharer (and an admin) sees a waiting book
do $$ begin if (select count(*) from public.library_books where added_by is not null) <> 2 then raise exception 'TEST FAILED: a teacher cannot see their own waiting books'; end if; end $$;
reset role; select pg_temp.login('lb_teach2'); set role authenticated;
do $$ begin if exists (select 1 from public.library_books where added_by is not null) then raise exception 'SECURITY TEST FAILED: another teacher sees a waiting book'; end if; end $$;
reset role; select pg_temp.login(null); set role anon;
do $$ begin
  if exists (select 1 from public.library_books where added_by is not null) then raise exception 'SECURITY TEST FAILED: a visitor sees a waiting book'; end if;
  begin perform public.library_submit('Visitor', 'guide', 'physics', '10', 'https://example.org/x', '', '', true); raise exception 'SECURITY TEST FAILED: a visitor shared a book';
  exception when insufficient_privilege then null; end;
end $$;
reset role; select pg_temp.login('lb_stu'); set role authenticated;
select pg_temp.refused_with($q$select public.library_submit('Student', 'guide', 'physics', '10', 'https://example.org/x', '', '', true)$q$, 'only teachers', 'a student sharing');
select pg_temp.refused_with($q$select public.library_review((select v from ids where k = 'link'), true, '')$q$, 'askolar team', 'a student reviewing');
reset role; select pg_temp.login('lb_teach'); set role authenticated;
select pg_temp.refused_with($q$select public.library_review((select v from ids where k = 'link'), true, '')$q$, 'askolar team', 'a teacher approving their own book');
-- the admin reviews
reset role; select pg_temp.login('lb_admin'); set role authenticated;
do $$ begin if (select count(*) from public.library_books where status = 'pending') <> 2 then raise exception 'TEST FAILED: the admin does not see the waiting books'; end if; end $$;
select public.library_review((select v from ids where k = 'link'), true, 'Thanks');
select public.library_review((select v from ids where k = 'file'), false, 'Please link the official copy');
reset role; select pg_temp.login(null); set role anon;
do $$ begin
  if not exists (select 1 from public.library_books where title = 'My physics notes') then raise exception 'TEST FAILED: an approved book is not public'; end if;
  if exists (select 1 from public.library_books where title = 'Chemistry revision') then raise exception 'SECURITY TEST FAILED: a rejected book is public'; end if;
end $$;
-- the sharer takes a book back
reset role; select pg_temp.login('lb_teach2'); set role authenticated;
select pg_temp.refused_with($q$select public.library_unshare((select v from ids where k = 'link'))$q$, 'not your', 'taking back someone else''s book');
reset role; select pg_temp.login('lb_teach'); set role authenticated;
select public.library_unshare((select v from ids where k = 'link'));
do $$ begin if exists (select 1 from public.library_books where title = 'My physics notes') then raise exception 'TEST FAILED: the book was not taken back'; end if; end $$;
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
-- storage: the file is private while waiting, and only teachers upload to their own folder
do $$ declare t uuid := (select id from public.profiles where username = 'lb_teach'); begin
  insert into public.library_books (id, country, kind, subject, grade, title, url, file_path, added_by, status, published) values ('u-test-file', 'ET', 'guide', 'physics', '9', 'File book', null, t || '/f.pdf', t, 'pending', false);
  insert into storage.objects (bucket_id, name, owner) values ('library-files', t || '/f.pdf', t);
end $$;
set role anon;
do $$ begin if exists (select 1 from storage.objects where bucket_id = 'library-files') then raise exception 'SECURITY TEST FAILED: a visitor can open a waiting file'; end if; end $$;
reset role; select pg_temp.login('lb_teach2'); set role authenticated;
do $$ begin if exists (select 1 from storage.objects where bucket_id = 'library-files') then raise exception 'SECURITY TEST FAILED: another teacher can open a waiting file'; end if; end $$;
reset role; select pg_temp.login('lb_teach'); set role authenticated;
do $$ begin if not exists (select 1 from storage.objects where bucket_id = 'library-files') then raise exception 'TEST FAILED: the sharer cannot open their own file'; end if; end $$;
select pg_temp.refused_with($q$insert into storage.objects (bucket_id, name, owner) values ('library-files', '11111111-1111-1111-1111-111111111111/x.pdf', null)$q$, 'row-level', 'uploading into someone else''s folder');
reset role; select pg_temp.login('lb_stu'); set role authenticated;
select pg_temp.refused_with($q$insert into storage.objects (bucket_id, name, owner) values ('library-files', (select id::text from public.profiles where username = 'lb_stu') || '/x.pdf', null)$q$, 'row-level', 'a student uploading');
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
update public.library_books set status = 'approved', published = true where id = 'u-test-file';
set role anon;
do $$ begin if not exists (select 1 from storage.objects where bucket_id = 'library-files') then raise exception 'TEST FAILED: an approved file is not open to visitors'; end if; end $$;
reset role;
-- running the migration again keeps everything
\i supabase/migrations/20261231130000_askolar_library_shared.sql
delete from storage.objects where bucket_id = 'library-files'; delete from public.library_books where added_by is not null;
-- clean up: the people made for this test
delete from auth.users where email like 'lb\_%@test.local';
select 'library sharing tests passed';
