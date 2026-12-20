-- =====================================================================
-- Demo (pilot) schools: the demo mark, loading them twice, who sees their courses, and removing them.
-- Runs after lecture_hall_test.sql (same database), from the repository's folder.
-- =====================================================================
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p uuid) returns void language sql as $$
  select set_config('request.jwt.claims', case when p is null then '' else json_build_object('sub', p, 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.login_as(p text) returns void language sql security definer as $$
  select pg_temp.login((select id from public.profiles where username = p))
$$;
create or replace function pg_temp.refused(q text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then return; end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
create or replace function pg_temp.is_true(q text, label text) returns void language plpgsql as $$
declare v boolean;
begin
  execute q into v;
  if v is not true then raise exception 'TEST FAILED: %', label; end if;
end $$;
-- everything that is not a demo, to compare before and after
create or replace function pg_temp.real_rows() returns text language sql security definer set search_path = public as $$
  select concat_ws('/', (select md5(string_agg(to_jsonb(s)::text, '' order by s.id)) from schools s where not is_demo),
    (select md5(string_agg(to_jsonb(p)::text, '' order by p.id)) from profiles p where not is_demo),
    (select md5(string_agg(to_jsonb(c)::text, '' order by c.id)) from courses c where not exists (select 1 from schools s where s.id = c.school_id and s.is_demo)),
    (select count(*) from news), (select count(*) from auth.users))
$$;
create temp table before_pilot as select pg_temp.real_rows() as v;

-- ---------- Nobody outside the Askolar team can set the mark ----------
insert into schools (id, slug, name) values ('de700000-0000-4000-8000-000000000001', 'pilot-real', 'A Real School');
insert into auth.users (id, email, raw_user_meta_data, raw_app_meta_data) values ('de711111-1111-4111-8111-111111111111', 'realadmin@test.local', '{"username":"realadmin","full_name":"Real Admin"}', '{"brana":true}');
update profiles set role = 'teacher', school_id = 'de700000-0000-4000-8000-000000000001' where username = 'realadmin';
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data) values ('realpupil@test.local', '{"username":"realpupil","full_name":"Real Pupil"}', '{"brana":true}');
update profiles set role = 'student', school_id = 'de700000-0000-4000-8000-000000000001' where username = 'realpupil';
insert into memberships (user_id, school_id, role) values ('de711111-1111-4111-8111-111111111111', 'de700000-0000-4000-8000-000000000001', 'school_admin');
select pg_temp.login_as('realadmin');
set role authenticated;
update schools set tagline = 'Still real' where slug = 'pilot-real';
select pg_temp.is_true($$select tagline = 'Still real' from schools where slug = 'pilot-real'$$, 'a school admin can still change their school');
select pg_temp.refused($$update schools set is_demo = true where slug = 'pilot-real'$$, 'a school admin marks a real school as a demo');
update profiles set grade = 'Grade 9' where username = 'realpupil';
select pg_temp.is_true($$select grade = 'Grade 9' from profiles where username = 'realpupil'$$, 'a teacher can still change their student');
select pg_temp.refused($$update profiles set is_demo = true where username = 'realpupil'$$, 'a teacher marks a student as a demo');
update profiles set is_demo = true where id = auth.uid();   -- row security: a teacher changes no rows here
select pg_temp.is_true($$select not is_demo from profiles where id = auth.uid()$$, 'nobody marks their own account as a demo');
reset role;
update schools set tagline = '' where slug = 'pilot-real';
update before_pilot set v = pg_temp.real_rows();

-- ---------- Loading without accounts: the courses are there, with no people ----------
select null from set_config('request.jwt.claims', '', false);
\i supabase/demo/load_demo_schools.sql
select pg_temp.is_true($$select count(*) = 2 and bool_and(is_demo and name like '%Demo%' and not teacher_requests) from schools where slug like 'demo-%'$$, 'two labelled demo schools');
select pg_temp.is_true($$select count(*) = 4 and bool_and(instructor_id is null) from courses c join schools s on s.id = c.school_id where s.is_demo$$, 'four courses, no teachers yet');

-- ---------- With accounts, as tools/pilot/accounts.mjs makes them. A look-alike without the server's mark is ignored ----------
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select split_part(r, ':', 1) || '@test.local', jsonb_build_object('username', split_part(r, ':', 1), 'full_name', 'New'), jsonb_build_object('brana', true, 'askolar_demo', split_part(r, ':', 2))
from unnest(array['demo.almaz:tana/almaz', 'demo.bekele:tana/bekele', 'demo.liya:tana/liya', 'demo.ruth:tana/ruth', 'demo.yared:tana/yared', 'demo.selamawit:addis/selam', 'demo.bethel:addis/bethel']) r;
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data) values ('fake@test.local', '{"username":"demo.dawit","full_name":"Not a demo","askolar_demo":"addis/dawit"}', '{"brana":true}');
\i supabase/demo/load_demo_schools.sql
create temp table once as select (select md5(string_agg(to_jsonb(l)::text, '' order by l.id)) from lessons l) l, (select md5(string_agg(to_jsonb(c)::text, '' order by c.id)) from courses c) c,
  (select count(*) from course_announcements) a, (select count(*) from section_members) m, (select count(*) from notifications) n, (select count(*) from memberships) ms, (select count(*) from school_events) e;
\i supabase/demo/load_demo_schools.sql
select pg_temp.is_true($$select l = (select md5(string_agg(to_jsonb(x)::text, '' order by x.id)) from lessons x) and c = (select md5(string_agg(to_jsonb(x)::text, '' order by x.id)) from courses x)
  and a = (select count(*) from course_announcements) and m = (select count(*) from section_members) and n = (select count(*) from notifications) and ms = (select count(*) from memberships) and e = (select count(*) from school_events) from once$$, 'loading again changes nothing');
select pg_temp.is_true($$select count(*) = 7 and bool_and(full_name like '%Demo-%') from profiles where is_demo$$, 'seven labelled demo people');
select pg_temp.is_true($$select not is_demo and school_id is null and role = 'student' and full_name = 'Not a demo' from profiles where username = 'demo.dawit'$$, 'a look-alike account is left alone');
select pg_temp.is_true($$select bool_and(a.author_id is not null) from course_announcements a join courses c on c.id = a.course_id where c.code in ('PHYS 111', 'MATH 101', 'BIOL 102')$$, 'teachers sign their announcements');
select pg_temp.is_true($$select bool_and(syllabus ?& array['objectives', 'grading', 'textbook', 'office_hours', 'policies']) from courses c join schools s on s.id = c.school_id where s.is_demo$$, 'every syllabus is complete');

-- ---------- Who sees what ----------
create or replace function pg_temp.codes() returns text language sql as $$ select coalesce(string_agg(code, ',' order by code), '') from public.courses where code in ('PHYS 111', 'MATH 101', 'BIOL 102', 'CODE 100') $$;
set role authenticated;
select pg_temp.login_as('demo.liya');
select pg_temp.is_true($$select pg_temp.codes() = 'PHYS 111'$$, 'a student of 11A sees only the course of 11A');
select pg_temp.is_true($$select count(*) > 0 and bool_and(release_at is null or release_at <= now()) from lessons$$, 'a student reads no lecture before its time');
select pg_temp.is_true($$select count(*) = 5 and count(*) filter (where not open) >= 1 from course_outline((select id from courses where code = 'PHYS 111'))$$, 'the outline lists coming lectures as closed');
select pg_temp.refused($$update courses set title = 'x' where code = 'PHYS 111'; select 1/(select count(*) from courses where title = 'x')$$, 'a demo student changes a course');
select pg_temp.login_as('demo.ruth');
select pg_temp.is_true($$select pg_temp.codes() = ''$$, 'a student of 11B does not see the course of 11A');
select pg_temp.login_as('demo.almaz');
select pg_temp.is_true($$select pg_temp.codes() = 'MATH 101,PHYS 111'$$, 'a demo teacher sees their own school''s courses only');
select pg_temp.is_true($$select count(*) = 5 and bool_and(is_demo) from profiles$$, 'a demo teacher sees only people of the demo school');
select pg_temp.login_as('demo.selamawit');
select pg_temp.is_true($$select pg_temp.codes() = 'BIOL 102,CODE 100'$$, 'the other demo school sees its own courses only');
select pg_temp.login('22222222-2222-4222-8222-222222222222');
select pg_temp.is_true($$select pg_temp.codes() = ''$$, 'a real teacher sees no demo course');
select pg_temp.is_true($$select count(*) = 0 from profiles where is_demo$$, 'a real teacher sees no demo person');
select pg_temp.login('11111111-1111-4111-8111-111111111111');
select pg_temp.is_true($$select pg_temp.codes() = 'BIOL 102,CODE 100,MATH 101,PHYS 111'$$, 'the Askolar team can review every demo course');
select pg_temp.is_true($$select (platform_stats()->>'demo_schools')::int = 2 and (platform_stats()->>'schools')::int = (select count(*) from schools where status = 'active' and not is_demo)$$, 'the team''s numbers leave the demos out');
reset role;
select pg_temp.login(null);
select pg_temp.is_true($$select count(*) = 2 from communities c join schools s on s.id = c.school_id where s.is_demo and c.slug like 'demo-%'$$, 'each demo school has a labelled club');
select pg_temp.is_true($$select count(*) = 3 and bool_and((p.kind = 'question') = not p.is_public) from community_posts p join communities c on c.id = p.community_id where c.slug = 'demo-tana-science-club'$$, 'with posts signed by the demo accounts');
select pg_temp.is_true($$select bool_and(p.is_demo) from community_members m join communities c on c.id = m.community_id join schools s on s.id = c.school_id and s.is_demo join profiles p on p.id = m.user_id$$, 'and only demo people in it');
set role anon;
select pg_temp.is_true($$select count(*) = 2 from schools where is_demo$$, 'visitors see that the schools are demos');
select pg_temp.is_true($$select count(*) = 0 from courses$$, 'visitors read no courses');
reset role;

-- ---------- Removing: a real person in a demo school stops it; then everything goes and nothing real does ----------
select pg_temp.is_true($$select split_part(pg_temp.real_rows(), '/', 1) = split_part((select v from before_pilot), '/', 1) and split_part(pg_temp.real_rows(), '/', 3) = split_part((select v from before_pilot), '/', 3)$$, 'real schools and courses did not change');
delete from auth.users where email = 'fake@test.local';
\i supabase/demo/remove_demo_schools.sql
select pg_temp.is_true($$select pg_temp.real_rows() = (select v from before_pilot)$$, 'removing the demo leaves everything real as it was');
select pg_temp.is_true($$select count(*) = 0 from courses where code in ('PHYS 111', 'MATH 101', 'BIOL 102', 'CODE 100')$$, 'no demo course is left behind');
delete from auth.users where email in ('realadmin@test.local', 'realpupil@test.local');
delete from schools where slug = 'pilot-real';
select 'Pilot schools tests passed';
