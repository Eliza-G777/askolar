-- Askolar 3.4: the PDF address of a library book. Only an Askolar admin sets it; everyone who sees the book sees it.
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
select pg_temp.refused_with($q$select public.library_set_reader('et-physics-g9-student', 'https://example.org/p9.pdf', false)$q$, 'confirm', 'a link without confirming the rights');
select pg_temp.refused_with($q$select public.library_set_reader('et-physics-g9-student', 'http://example.org/p9.pdf', true)$q$, 'https', 'an http link');
select pg_temp.refused_with($q$select public.library_set_reader('et-physics-g9-student', 'https://example.org/a b.pdf', true)$q$, 'https', 'a link with a space');
select pg_temp.refused_with($q$select public.library_set_reader('no-such-book', 'https://example.org/p9.pdf', true)$q$, 'not in the library', 'a book that does not exist');
select public.library_set_reader('et-physics-g9-student', ' https://example.org/p9.pdf ', true);

reset role; select pg_temp.login('br_teach'); set role authenticated;
select pg_temp.refused_with($q$select public.library_set_reader('et-physics-g9-student', 'https://example.org/other.pdf', true)$q$, 'only the askolar team', 'a teacher setting the PDF of a book');
do $$ declare n int; begin
  update public.library_books set read_url = 'https://example.org/other.pdf' where id = 'et-physics-g9-student'; get diagnostics n = row_count;
  if n <> 0 then raise exception 'SECURITY TEST FAILED: a teacher changed the PDF address directly'; end if;
end $$;
reset role; select pg_temp.login('br_stu'); set role authenticated;
select pg_temp.refused_with($q$select public.library_set_reader('et-physics-g9-student', '', true)$q$, 'only the askolar team', 'a student clearing the PDF of a book');
reset role; select pg_temp.login(null); set role anon;
do $$ begin
  if (select read_url from public.library_books where id = 'et-physics-g9-student') <> 'https://example.org/p9.pdf' then raise exception 'TEST FAILED: a visitor does not get the PDF address'; end if;
  begin perform public.library_set_reader('et-physics-g9-student', '', true); raise exception 'SECURITY TEST FAILED: a visitor cleared the PDF'; exception when insufficient_privilege then null; end;
end $$;
reset role; select pg_temp.login('br_admin'); set role authenticated;
select public.library_set_reader('et-physics-g9-student', '', false);
do $$ begin if (select read_url from public.library_books where id = 'et-physics-g9-student') <> '' then raise exception 'TEST FAILED: the PDF address was not cleared'; end if; end $$;
reset role;
-- clean up: the people made for this test
delete from auth.users where email like 'br\_%@test.local';
select 'Book reader tests passed';
