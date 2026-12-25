-- Askolar: one read for a person's school work.
--
-- The student home and Learn asked for every class and then every published course one at a time: eleven requests for
-- one class and one course, seven more for each further course, and again for the badge on the bottom bar. This returns
-- the same rows in one call.
--
-- SECURITY INVOKER: every table is read with the caller's own row rules, so it shows nothing they could not already read.
-- Safe to run again. A website or app that finds it missing asks the old way.

create or replace function public.my_school_work() returns jsonb
language sql stable security invoker set search_path = public as $$
  with cls as (select c.* from classes c),
       posts as (select p.* from class_posts p where p.class_id in (select id from cls)),
       crs as (select c.* from courses c where c.published),
       -- courses whose lessons are counted: the published ones, and any a class has set as work
       counted as (select id from crs
                   union
                   select case when p.ref_id ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then p.ref_id::uuid end
                   from posts p where p.kind = 'course')
  select jsonb_build_object(
    'classes', coalesce((select jsonb_agg(to_jsonb(c) order by c.created_at desc) from cls c), '[]'::jsonb),
    'posts', coalesce((select jsonb_agg(to_jsonb(p) order by p.created_at desc) from posts p), '[]'::jsonb),
    'courses', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'title', c.title, 'position', c.position) order by c.position) from crs c), '[]'::jsonb),
    -- course by course, so each is found through its index rather than by reading every school's rows
    'assignments', coalesce((select jsonb_agg(to_jsonb(a) order by a.position) from crs c cross join lateral
                             (select * from assignments where course_id = c.id) a), '[]'::jsonb),
    'lessons', coalesce((select jsonb_object_agg(c.id, x.n) from counted c cross join lateral
                         (select count(*) as n from lessons where course_id = c.id) x where x.n > 0), '{}'::jsonb))
$$;

revoke all on function public.my_school_work() from public, anon;
grant execute on function public.my_school_work() to authenticated;
