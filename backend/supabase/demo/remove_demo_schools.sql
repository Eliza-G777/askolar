-- =====================================================================
-- Askolar demo schools: DELETES every demo school, everything in it, and the demo accounts. It cannot be undone
-- (but backend/supabase/demo/load_demo_schools.sql puts the demo back). Run by hand only; see backend/supabase/demo/README.md.
-- Only rows marked is_demo are removed. If a real person is in a demo school, it stops and changes nothing.
-- =====================================================================
begin;
do $$
declare ids uuid[]; t text;
begin
  select coalesce(array_agg(id), '{}') into ids from schools where is_demo;
  if exists (select 1 from profiles where school_id = any(ids) and not is_demo) then
    raise exception 'An account that is not a demo belongs to a demo school. Move it first. Nothing was changed.';
  end if;
  -- the school's own content goes first: a course left without a school would be open to everyone
  foreach t in array array['courses', 'classes', 'exams', 'challenges', 'news', 'competitions', 'communities'] loop
    execute format('delete from public.%I where school_id = any($1)', t) using ids;
  end loop;
  delete from auth.users u using profiles p where p.id = u.id and p.is_demo and u.raw_app_meta_data ? 'askolar_demo' and p.role <> 'admin';
  delete from schools where id = any(ids);
end $$;
select (select count(*) from schools where is_demo) as demo_schools_left, (select count(*) from profiles where is_demo) as demo_people_left;
commit;
