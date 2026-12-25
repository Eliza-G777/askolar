-- Askolar, Plan C Phase 4: my_school_work() gives a person in one call the rows the many reads gave them, and nothing
-- more. Everything is inside a transaction that is rolled back.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '{"role":"anon"}' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
$$;
create or replace function pg_temp.yes(v boolean, label text) returns void language plpgsql as $$
begin if v is not true then raise exception 'TEST FAILED: %', label; end if; end $$;
create or replace function pg_temp.refused(q text, label text) returns void language plpgsql as $$
begin
  begin execute q; exception when others then return; end;
  raise exception 'SECURITY TEST FAILED: % (it was allowed)', label;
end $$;
-- the ids in one list of the answer, sorted, to compare with a direct read made by the same person
create or replace function pg_temp.ids(w jsonb, k text) returns uuid[] language sql immutable as $$
  select coalesce(array_agg((x->>'id')::uuid order by x->>'id'), '{}') from jsonb_array_elements(w->k) x
$$;

begin;
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', 'Person ' || n), '{"brana":true}'
from unnest(array['sw_teach', 'sw_s1', 'sw_other']) n;
insert into schools (slug, name, status, listed) values ('sw-school', 'SW School', 'active', true), ('sw-far', 'SW Far', 'active', true);
update profiles set school_id = (select id from schools where slug = 'sw-school'), role = case when username = 'sw_teach' then 'teacher' else role end
 where username in ('sw_teach', 'sw_s1');
update profiles set school_id = (select id from schools where slug = 'sw-far') where username = 'sw_other';

insert into courses (title, published, position, school_id, created_by)
select t, p, n, (select id from schools where slug = s), (select id from profiles where username = 'sw_teach')
from (values ('SW Maths', true, 901, 'sw-school'), ('SW Draft', false, 902, 'sw-school'), ('SW Far course', true, 903, 'sw-far')) v(t, p, n, s);
insert into lessons (course_id, position, title, release_at)
select id, 1, 'SW one', null from courses where title = 'SW Maths'
union all select id, 2, 'SW two', now() - interval '1 day' from courses where title = 'SW Maths'
union all select id, 3, 'SW later', now() + interval '7 days' from courses where title = 'SW Maths'
union all select id, 1, 'SW draft lesson', null from courses where title = 'SW Draft';
insert into assignments (course_id, title, published)
select id, 'SW essay', true from courses where title = 'SW Maths'
union all select id, 'SW unpublished', false from courses where title = 'SW Maths'
union all select id, 'SW far essay', true from courses where title = 'SW Far course';

insert into classes (name, school_id, owner_id) select 'SW 11A', (select id from schools where slug = 'sw-school'), id from profiles where username = 'sw_teach';
insert into class_members (class_id, user_id, role)
select c.id, p.id, 'student' from classes c, profiles p where c.name = 'SW 11A' and p.username = 'sw_s1';
insert into class_posts (class_id, author_id, kind, title, ref_id, created_at)
select c.id, c.owner_id, k, t, r, now() - make_interval(mins => m)
from classes c, (values ('course', 'SW take the course', (select id::text from courses where title = 'SW Maths'), 3),
                        ('course', 'SW take the draft', (select id::text from courses where title = 'SW Draft'), 2),
                        ('lab', 'SW pendulum', 'pendulum', 1),
                        ('announcement', 'SW hello', '', 0)) v(k, t, r, m)
where c.name = 'SW 11A';

-- runs as the caller: no extra rights
do $$ begin
  perform pg_temp.yes((select not prosecdef from pg_proc where oid = 'public.my_school_work()'::regprocedure), 'my_school_work reads with the caller''s rights');
end $$;

select pg_temp.login('sw_s1'); set role authenticated;
do $$
declare w jsonb := public.my_school_work(); maths uuid; draft uuid;
begin
  select id into maths from courses where title = 'SW Maths';
  perform pg_temp.yes(pg_temp.ids(w, 'classes') = (select coalesce(array_agg(id order by id::text), '{}') from classes), 'the same classes as a direct read');
  perform pg_temp.yes(pg_temp.ids(w, 'posts') = (select coalesce(array_agg(p.id order by p.id::text), '{}') from class_posts p where p.class_id in (select id from classes)), 'the same class posts');
  perform pg_temp.yes(pg_temp.ids(w, 'courses') = (select coalesce(array_agg(id order by id::text), '{}') from courses where published), 'the same published courses');
  perform pg_temp.yes(pg_temp.ids(w, 'assignments') = (select coalesce(array_agg(a.id order by a.id::text), '{}') from assignments a
    where a.course_id in (select id from courses where published)), 'the same assignments');
  perform pg_temp.yes(w->'posts'->0->>'title' = 'SW hello' and w->'posts'->3->>'title' = 'SW take the course', 'newest post first');
  perform pg_temp.yes(exists (select 1 from jsonb_array_elements(w->'courses') x where x->>'title' = 'SW Maths')
    and not exists (select 1 from jsonb_array_elements(w->'courses') x where x->>'title' in ('SW Draft', 'SW Far course')), 'only their own school''s published course');
  perform pg_temp.yes(exists (select 1 from jsonb_array_elements(w->'assignments') x where x->>'title' = 'SW essay')
    and not exists (select 1 from jsonb_array_elements(w->'assignments') x where x->>'title' in ('SW unpublished', 'SW far essay')), 'no unpublished or other-school assignment');
  perform pg_temp.yes((w->'lessons'->>maths::text)::int = 2, 'two lessons: the one not yet released is not counted');
  perform pg_temp.yes(not exists (select 1 from jsonb_object_keys(w->'lessons') k where k not in (select id::text from courses)), 'no lesson count for a course they cannot see');
end $$;

reset role; select pg_temp.login('sw_other'); set role authenticated;
do $$
declare w jsonb := public.my_school_work();
begin
  perform pg_temp.yes(not exists (select 1 from jsonb_array_elements(w->'classes') x where x->>'name' = 'SW 11A'), 'another school sees no SW class');
  perform pg_temp.yes(not exists (select 1 from jsonb_array_elements(w->'posts') x where x->>'title' like 'SW %'), 'and none of its posts');
  perform pg_temp.yes(not exists (select 1 from jsonb_array_elements(w->'courses') x where x->>'title' in ('SW Maths', 'SW Draft')), 'and none of its courses');
end $$;

reset role; select pg_temp.login(null); set role anon;
select pg_temp.refused('select public.my_school_work()', 'a visitor calls my_school_work');

reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
rollback;
\echo 'school work tests passed'
