-- Askolar 3.4 (Phase 1, part f): search_all() finds only what the person asking could already see, and nothing else.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.expect(q text, want text, label text) returns void language plpgsql as $$
declare got text;
begin
  execute q into got;
  if got is distinct from want then raise exception 'TEST FAILED: % (wanted [%], got [%])', label, want, got; end if;
end $$;
grant execute on function pg_temp.expect(text, text, text) to anon, authenticated;

insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', 'Person ' || n), '{"brana":true}'
from unnest(array['sr_tutor', 'sr_tutor2', 'sr_tutor3', 'sr_stu', 'sr_stu_in', 'sr_teach']) n;
update profiles set role = 'tutor' where username in ('sr_tutor', 'sr_tutor2', 'sr_tutor3');
update profiles set role = 'teacher' where username = 'sr_teach';
update profiles set full_name = 'Searchable Sofia' where username = 'sr_tutor';

insert into schools (slug, name, city, region, status) values
  ('sr-open', 'Searchable Academy', 'Bahir Dar', 'Amhara', 'active'),
  ('sr-pending', 'Searchable Pending School', 'Bahir Dar', 'Amhara', 'pending');
update profiles set school_id = (select id from schools where slug = 'sr-open') where username in ('sr_stu_in', 'sr_teach');

-- tutors: one approved and listed, one approved but hidden by the tutor, one not yet approved
insert into tutor_profiles (user_id, headline, bio, subjects, status, id_checked, reference_checked, agreed_at, listed)
  select id, 'Searchable maths coach', 'x', array['mathematics'], 'approved', true, true, now(), true from profiles where username = 'sr_tutor';
insert into tutor_profiles (user_id, headline, bio, subjects, status, id_checked, reference_checked, agreed_at, listed)
  select id, 'Searchable hidden tutor', 'x', array['physics'], 'approved', true, true, now(), false from profiles where username = 'sr_tutor2';
insert into tutor_profiles (user_id, headline) select id, 'Searchable draft tutor' from profiles where username = 'sr_tutor3';
-- tutor courses: one published by the listed tutor, one still a draft, one by the hidden tutor
insert into courses (title, published, tutor_id, created_by, instructor_id)
  select 'Searchable algebra course', true, id, id, id from profiles where username = 'sr_tutor';
insert into courses (title, published, tutor_id, created_by, instructor_id)
  select 'Searchable unpublished course', false, id, id, id from profiles where username = 'sr_tutor';
insert into courses (title, published, tutor_id, created_by, instructor_id)
  select 'Searchable hidden tutor course', true, id, id, id from profiles where username = 'sr_tutor2';

-- competitions: public and published, a public draft, and one for a single school
insert into competitions (title, kind, visibility, status, starts_at, ends_at, created_by)
  select 'Searchable cup', 'quiz', 'public', 'published', now() - interval '1 hour', now() + interval '1 day', id from profiles where username = 'sr_teach';
insert into competitions (title, kind, visibility, status, starts_at, ends_at, created_by)
  select 'Searchable draft cup', 'quiz', 'public', 'draft', now() + interval '3 days', now() + interval '4 days', id from profiles where username = 'sr_teach';
insert into competitions (title, kind, visibility, school_id, status, starts_at, ends_at, created_by)
  select 'Searchable school cup', 'quiz', 'school', (select id from schools where slug = 'sr-open'), 'published', now() - interval '1 hour', now() + interval '1 day', id from profiles where username = 'sr_teach';

-- books: one published, one not
insert into library_books (id, country, kind, subject, grade, title, url, published) values
  ('sr-book', 'ET', 'textbook', 'chemistry', '9', 'Searchable chemistry guide', 'https://example.org/sr-book', true),
  ('sr-book-hidden', 'ET', 'guide', 'chemistry', '9', 'Searchable secret book', 'https://example.org/sr-hidden', false);

-- clubs: a public one, one for a school only, one for members only, one archived
insert into communities (slug, name, kind, school_id, visibility, status) values
  ('sr-club-public', 'Searchable robotics club', 'club', null, 'public', 'active'),
  ('sr-club-school', 'Searchable school club', 'club', (select id from schools where slug = 'sr-open'), 'school', 'active'),
  ('sr-club-members', 'Searchable members club', 'club', null, 'members', 'active'),
  ('sr-club-old', 'Searchable archived club', 'club', null, 'public', 'archived');

-- something with a % and an _ in its name, to prove they are plain characters
insert into communities (slug, name, kind, school_id, visibility, status) values ('sr-club-pct', 'Searchable 100% club', 'club', null, 'public', 'active');

-- a visitor finds only the public things, never a hidden, draft, pending, archived or members-only one
reset role; select pg_temp.login(null); set role anon;
select pg_temp.expect($$select string_agg(kind || ':' || title, ' | ' order by kind, title) from public.search_all('searchable', null, 30)$$,
  'book:Searchable chemistry guide | club:Searchable 100% club | club:Searchable robotics club | competition:Searchable cup | school:Searchable Academy | tutor:Searchable Sofia | tutor_course:Searchable algebra course',
  'a visitor finds exactly the public things');
select pg_temp.expect($$select count(*)::text from public.search_all('searchable', null, 30) where title ~* '(hidden|draft|pending|secret|archived|members|unpublished|school cup|school club)'$$, '0', 'nothing hidden shows to a visitor');

-- every row has a link that is a page of the website, and the six columns only
select pg_temp.expect($$select count(*)::text from public.search_all('searchable', null, 30) where link !~ '^#[A-Za-z0-9/_.-]{1,200}$'$$, '0', 'every link is one of the website''s own pages');
select pg_temp.expect($$select count(*)::text from (select 1 from public.search_all('searchable') limit 1) x$$, '1', 'the kinds and limit have defaults');

-- a student with no school sees the same; a student of the school also sees the school-only competition (the list's own rule), never the school-only club
reset role; select pg_temp.login('sr_stu'); set role authenticated;
select pg_temp.expect($$select count(*)::text from public.search_all('searchable', array['competition'], 30)$$, '1', 'a student of no school sees the public competition only');
reset role; select pg_temp.login('sr_stu_in'); set role authenticated;
select pg_temp.expect($$select string_agg(title, ' | ' order by title) from public.search_all('searchable', array['competition'], 30)$$, 'Searchable cup | Searchable school cup',
  'a school member also finds the school''s own competition, and never the draft');
select pg_temp.expect($$select count(*)::text from public.search_all('searchable', array['club'], 30) where title like '%school club%' or title like '%members club%'$$, '0',
  'a club limited to a school or its members never appears in a search');

-- a tutor does not find their own draft course or hidden profile through the search (the Tutors page does not list them either)
reset role; select pg_temp.login('sr_tutor2'); set role authenticated;
select pg_temp.expect($$select count(*)::text from public.search_all('searchable', array['tutor', 'tutor_course'], 30) where title ~* '(hidden|draft)'$$, '0', 'a hidden tutor is not in the search, even for themselves');

-- no person can be found: nothing here searches names of students, parents or teachers
reset role; select pg_temp.login('sr_teach'); set role authenticated;
select pg_temp.expect($$select count(*)::text from public.search_all('person sr_', null, 30)$$, '0', 'people are not searchable');
select pg_temp.expect($$select count(*)::text from public.search_all('sr_stu', null, 30)$$, '0', 'a username finds nothing');

-- the query: too short, too long, empty and null return nothing; % and _ are plain characters; case does not matter; the kinds filter works
reset role; select pg_temp.login(null); set role anon;
select pg_temp.expect($$select count(*)::text from public.search_all('s', null, 30)$$, '0', 'one character is too short');
select pg_temp.expect($$select count(*)::text from public.search_all('', null, 30)$$, '0', 'empty returns nothing');
select pg_temp.expect($$select count(*)::text from public.search_all(null, null, 30)$$, '0', 'null returns nothing');
select pg_temp.expect($$select count(*)::text from public.search_all(repeat('a', 61), null, 30)$$, '0', 'a very long query returns nothing');
select pg_temp.expect($$select count(*)::text from public.search_all('%%', null, 30)$$, '0', 'percent signs are not wildcards');
select pg_temp.expect($$select count(*)::text from public.search_all('__', null, 30)$$, '0', 'underscores are not wildcards');
select pg_temp.expect($$select title from public.search_all('100%', null, 30)$$, 'Searchable 100% club', 'a percent sign in a name can be found');
select pg_temp.expect($$select count(*)::text from public.search_all('SEARCHABLE   ROBOTICS', null, 30)$$, '1', 'case and extra spaces do not matter');
select pg_temp.expect($$select string_agg(distinct kind, ',') from public.search_all('searchable', array['school', 'book'], 30)$$, 'book,school', 'the kinds filter limits what is searched');
select pg_temp.expect($$select count(*)::text from public.search_all('searchable', array['nonsense'], 30)$$, '0', 'an unknown kind finds nothing');
select pg_temp.expect($$select count(*)::text from public.search_all('searchable', null, 3)$$, '3', 'the limit is respected');
select pg_temp.expect($$select count(*)::text from public.search_all('searchable', null, 0)$$, '1', 'a limit of 0 still returns one row, not an error');
select pg_temp.expect($$select count(*)::text from public.search_all('searchable', null, -5)$$, '1', 'a negative limit is the smallest limit');
-- a title match comes before a match in the description or subject
select pg_temp.expect($$select rank::text from public.search_all('chemistry', array['book'], 5) limit 1$$, '1', 'a title match ranks first');

-- the cap: 40 public clubs never give more than 30 rows
reset role; select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
insert into communities (slug, name, kind, school_id, visibility, status) select 'sr-bulk-' || n, 'Searchbulk ' || n, 'club', null, 'public', 'active' from generate_series(1, 40) n;
reset role; select pg_temp.login(null); set role anon;
select pg_temp.expect($$select count(*)::text from public.search_all('searchbulk', null, 1000)$$, '30', 'at most 30 rows come back, whatever limit is asked');

-- it runs with the caller's rules, takes only a query, the kinds and a limit, and a visitor may use it
reset role;
do $$ begin
  if (select prosecdef from pg_proc where proname = 'search_all' and pronamespace = 'public'::regnamespace) then raise exception 'SECURITY TEST FAILED: search_all must run with the caller''s rules'; end if;
  if (select pronargs from pg_proc where proname = 'search_all' and pronamespace = 'public'::regnamespace) <> 3 then raise exception 'TEST FAILED: search_all should take a query, kinds and a limit only'; end if;
  if (select count(*) from pg_proc where proname = 'search_all' and pronamespace = 'public'::regnamespace) <> 1 then raise exception 'TEST FAILED: there should be one search_all'; end if;
  if not has_function_privilege('anon', 'public.search_all(text, text[], int)', 'execute') then raise exception 'TEST FAILED: a visitor cannot search'; end if;
end $$;

-- running the migration again keeps it working
\i supabase/migrations/20270103120000_askolar_search.sql
reset role; select pg_temp.login(null); set role anon;
select pg_temp.expect($$select count(*)::text from public.search_all('searchable', null, 30)$$, '7', 'search changed after running the migration again');
reset role;

-- clean up
delete from public.communities where slug like 'sr-club-%' or slug like 'sr-bulk-%';
delete from public.library_books where id like 'sr-book%';
delete from public.competitions where title like 'Searchable%';
delete from public.courses where title like 'Searchable%';
delete from public.tutor_profiles where headline like 'Searchable%';
delete from public.schools where slug in ('sr-open', 'sr-pending');
delete from auth.users where email like 'sr\_%@test.local';
select 'Search tests passed' as result;
