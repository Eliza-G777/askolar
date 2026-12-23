-- Askolar 3.2: the book library. Everyone reads the published links; only an Askolar admin changes them; links must be https.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
do $$ begin
  if (select count(*) from public.library_books) < 40 then raise exception 'TEST FAILED: the library has too few books'; end if;
  if exists (select 1 from public.library_books where url !~ '^https://') then raise exception 'TEST FAILED: a book link is not https'; end if;
  if not exists (select 1 from public.library_books where kind = 'textbook' and subject = 'physics' and grade = '11' and country = 'ET') then raise exception 'TEST FAILED: Ethiopian Grade 11 physics is missing'; end if;
  if not exists (select 1 from public.library_books where kind = 'exam' and country = 'ET') then raise exception 'TEST FAILED: the national exam entry is missing'; end if;
  -- the table refuses bad rows
  begin insert into public.library_books (id, country, kind, subject, grade, title, url) values ('t-bad', 'ET', 'guide', 'physics', '9', 'x', 'http://insecure.example'); raise exception 'TEST FAILED: an http link was accepted';
  exception when check_violation then null; end;
  begin insert into public.library_books (id, country, kind, subject, grade, title, url) values ('t-bad2', 'ET', 'pirate', 'physics', '9', 'x', 'https://a.example/x'); raise exception 'TEST FAILED: a bad kind was accepted';
  exception when check_violation then null; end;
  insert into public.library_books (id, country, kind, subject, grade, title, url, published) values ('t-hidden', 'ET', 'guide', 'physics', '9', 'Hidden', 'https://a.example/h', false);
end $$;
-- a visitor reads the published books, not the hidden one, and cannot write
set role anon;
do $$ declare n int; begin
  select count(*) into n from public.library_books; if n < 40 then raise exception 'TEST FAILED: visitors cannot read the library'; end if;
  if exists (select 1 from public.library_books where id = 't-hidden') then raise exception 'TEST FAILED: visitors see an unpublished book'; end if;
  begin insert into public.library_books (id, country, kind, subject, grade, title, url) values ('t-anon', 'ET', 'guide', 'physics', '9', 'x', 'https://a.example/x'); raise exception 'TEST FAILED: a visitor added a book';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
-- a signed-in person who is not an admin cannot add, change or delete
select set_config('request.jwt.claims', json_build_object('sub', gen_random_uuid(), 'role', 'authenticated')::text, false);
set role authenticated;
do $$ declare n int; begin
  if exists (select 1 from public.library_books where id = 't-hidden') then raise exception 'TEST FAILED: a non-admin sees an unpublished book'; end if;
  begin insert into public.library_books (id, country, kind, subject, grade, title, url) values ('t-user', 'ET', 'guide', 'physics', '9', 'x', 'https://a.example/x'); raise exception 'TEST FAILED: a non-admin added a book';
  exception when insufficient_privilege then null; end;
  update public.library_books set title = 'changed' where id = 'et-framework'; get diagnostics n = row_count; if n <> 0 then raise exception 'TEST FAILED: a non-admin changed a book'; end if;
  delete from public.library_books where id = 'et-framework'; get diagnostics n = row_count; if n <> 0 then raise exception 'TEST FAILED: a non-admin deleted a book'; end if;
end $$;
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
-- running the migration again keeps one copy of each book
\i supabase/migrations/20261231120000_askolar_library_books.sql
do $$ begin
  if (select count(*) from public.library_books where id like 'et-%') <> (select count(distinct id) from public.library_books where id like 'et-%') then raise exception 'TEST FAILED: duplicate books'; end if;
  if (select title from public.library_books where id = 'et-framework') = 'changed' then raise exception 'TEST FAILED: the refresh did not restore the row'; end if;
end $$;
delete from public.library_books where id = 't-hidden';
select 'library tests passed';
