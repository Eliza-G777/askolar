-- Askolar 3.4: the PDF of a listed library book, a link or a stored file. Only an Askolar admin sets it; everyone who sees the book sees it.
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
select n || '@test.local', jsonb_build_object('username', n, 'full_name', 'Person ' || n), '{"brana":true}' from unnest(array['br_teach', 'br_stu', 'br_admin']) n;
update profiles set role = 'teacher' where username = 'br_teach';
update profiles set role = 'admin' where username = 'br_admin';

select pg_temp.login('br_admin'); set role authenticated;
select pg_temp.refused_with($q$select public.library_set_pdf('et-physics-g9-student', 'https://example.org/p9.pdf', '', false)$q$, 'confirm', 'a link without confirming the rights');
select pg_temp.refused_with($q$select public.library_set_pdf('et-physics-g9-student', 'http://example.org/p9.pdf', '', true)$q$, 'https', 'an http link');
select pg_temp.refused_with($q$select public.library_set_pdf('et-physics-g9-student', 'https://example.org/a b.pdf', '', true)$q$, 'https', 'a link with a space');
select pg_temp.refused_with($q$select public.library_set_pdf('no-such-book', 'https://example.org/p9.pdf', '', true)$q$, 'not in the library', 'a book that does not exist');
select public.library_set_pdf('et-physics-g9-student', ' https://example.org/p9.pdf ', '', true);

-- a stored file takes the place of the link, and the other way round; the replaced file is named so it can be removed
do $$ declare me text := (select auth.uid())::text; got text; begin
  got := public.library_set_pdf('et-physics-g9-student', '', me || '/one.pdf', true);
  if got <> '' or (select read_url || '|' || file_path from public.library_books where id = 'et-physics-g9-student') <> '|' || me || '/one.pdf' then raise exception 'TEST FAILED: the file did not take the place of the link'; end if;
  got := public.library_set_pdf('et-physics-g9-student', '', me || '/two.pdf', true);
  if got <> me || '/one.pdf' then raise exception 'TEST FAILED: the replaced file is not named (%)', got; end if;
  got := public.library_set_pdf('et-physics-g9-student', '', me || '/two.pdf', true);
  if got <> '' then raise exception 'TEST FAILED: a file still in use was named for removal'; end if;
  got := public.library_set_pdf('et-physics-g9-student', 'https://example.org/p9.pdf', '', true);
  if got <> me || '/two.pdf' then raise exception 'TEST FAILED: a link did not take the place of the file'; end if;
end $$;
select pg_temp.refused_with($q$select public.library_set_pdf('et-physics-g9-student', 'https://example.org/p9.pdf', (select auth.uid())::text || '/one.pdf', true)$q$, 'not both', 'a link and a file together');
select pg_temp.refused_with($q$select public.library_set_pdf('et-physics-g9-student', '', gen_random_uuid()::text || '/one.pdf', true)$q$, 'your own folder', 'a file from another person''s folder');
select pg_temp.refused_with($q$select public.library_set_pdf('et-physics-g9-student', '', (select auth.uid())::text || '/one.pdf', false)$q$, 'confirm', 'a file without confirming the rights');

reset role; select pg_temp.login('br_teach'); set role authenticated;
select pg_temp.refused_with($q$select public.library_set_pdf('et-physics-g9-student', 'https://example.org/other.pdf', '', true)$q$, 'only the askolar team', 'a teacher setting the PDF of a book');
do $$ declare n int; begin
  update public.library_books set read_url = 'https://example.org/other.pdf' where id = 'et-physics-g9-student'; get diagnostics n = row_count;
  if n <> 0 then raise exception 'SECURITY TEST FAILED: a teacher changed the PDF address directly'; end if;
end $$;
reset role; select pg_temp.login('br_stu'); set role authenticated;
select pg_temp.refused_with($q$select public.library_set_pdf('et-physics-g9-student', '', '', true)$q$, 'only the askolar team', 'a student clearing the PDF of a book');
reset role; select pg_temp.login(null); set role anon;
do $$ begin
  if (select read_url from public.library_books where id = 'et-physics-g9-student') <> 'https://example.org/p9.pdf' then raise exception 'TEST FAILED: a visitor does not get the PDF address'; end if;
  begin perform public.library_set_pdf('et-physics-g9-student', '', '', true); raise exception 'SECURITY TEST FAILED: a visitor cleared the PDF'; exception when insufficient_privilege then null; end;
end $$;
reset role; select pg_temp.login('br_admin'); set role authenticated;
select public.library_set_pdf('et-physics-g9-student', '', '', false);
do $$ begin if (select read_url from public.library_books where id = 'et-physics-g9-student') <> '' then raise exception 'TEST FAILED: the PDF address was not cleared'; end if; end $$;
-- a book a teacher shared keeps its own link
reset role; select pg_temp.login('br_teach'); set role authenticated;
create temp table br_ids as select public.library_submit('My own notes', 'guide', 'physics', '9', 'https://example.org/notes', '', '', true) as id;
grant select on br_ids to public;
reset role; select pg_temp.login('br_admin'); set role authenticated;
do $$ begin
  begin perform public.library_set_pdf((select id from br_ids), 'https://example.org/p9.pdf', '', true); exception when others then if position('not in the library' in sqlerrm) = 0 then raise; end if; return; end;
  raise exception 'TEST FAILED: the PDF of a shared book was changed';
end $$;
-- a stored file that no book uses any more can be removed by the team, and an unused one by the person who uploaded it; nobody else sees either
reset role; insert into storage.objects (bucket_id, name) select 'library-files', id || '/old.pdf' from public.profiles where username in ('br_admin', 'br_teach');
select pg_temp.login('br_stu'); set role authenticated;
do $$ begin if exists (select 1 from storage.objects where bucket_id = 'library-files' and name like '%/old.pdf') then raise exception 'SECURITY TEST FAILED: a student sees a file no book uses'; end if; end $$;
reset role; select pg_temp.login('br_teach'); set role authenticated;
do $$ declare n int; begin delete from storage.objects where bucket_id = 'library-files' and name like '%/old.pdf'; get diagnostics n = row_count; if n <> 1 then raise exception 'TEST FAILED: a teacher removed % unused files, not just their own', n; end if; end $$;
reset role; select pg_temp.login('br_admin'); set role authenticated;
do $$ declare n int; begin delete from storage.objects where bucket_id = 'library-files' and name like '%/old.pdf'; get diagnostics n = row_count; if n <> 1 then raise exception 'TEST FAILED: the team cannot remove a file no book uses (% removed)', n; end if; end $$;
reset role;
delete from public.library_books where id in (select id from br_ids);
-- clean up: the people made for this test
delete from auth.users where email like 'br\_%@test.local';
select 'Book reader tests passed';
