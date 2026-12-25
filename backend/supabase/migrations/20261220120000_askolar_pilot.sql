-- =====================================================================
-- Askolar v3, phase 10: pilot schools. Safe to run again.
--
--  • A school or an account can be marked as a demo (is_demo), and the site labels it everywhere.
--  • Only the Askolar team, or the server, can set or remove the mark. A real school can never be turned into
--    a demo by its own admins, and a demo can never pass as a real school.
--  • This file adds no demo data. The demo schools are in supabase/demo/ and are loaded by hand only.
-- =====================================================================

alter table public.schools  add column if not exists is_demo boolean not null default false;
alter table public.profiles add column if not exists is_demo boolean not null default false;
create index if not exists schools_demo  on public.schools (id)  where is_demo;
create index if not exists profiles_demo on public.profiles (id) where is_demo;

-- Security invoker on purpose: current_user is the caller for a direct change from the browser
-- (the same way protect_independent works).
create or replace function public.guard_demo_mark() returns trigger
language plpgsql security invoker set search_path = public as $$
begin
  if current_user in ('authenticated', 'anon') and not public.is_platform_admin()
     and new.is_demo is distinct from (case when tg_op = 'INSERT' then false else old.is_demo end) then
    raise exception 'Only the Askolar team can mark a demo';
  end if;
  return new;
end $$;
revoke execute on function public.guard_demo_mark() from public, anon, authenticated;
drop trigger if exists schools_demo_guard on public.schools;
create trigger schools_demo_guard before insert or update on public.schools
  for each row execute function public.guard_demo_mark();
drop trigger if exists profiles_demo_guard on public.profiles;
create trigger profiles_demo_guard before insert or update on public.profiles
  for each row execute function public.guard_demo_mark();

-- ---------- The Askolar team's numbers count real schools and people only ----------
create or replace function public.platform_stats() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not is_platform_admin() then raise exception 'Admins only'; end if;
  return jsonb_build_object(
    'users', (select jsonb_object_agg(role, n) from (select role, count(*) n from profiles where not is_demo group by role) x),
    'schools', (select count(*) from schools where status = 'active' and not is_demo),
    'demo_schools', (select count(*) from schools where is_demo),
    'school_requests', (select count(*) from school_requests where status = 'new'),
    'tutors_listed', (select count(*) from tutor_profiles where status = 'approved'),
    'tutors_waiting', (select count(*) from tutor_profiles where status = 'submitted'),
    'reports_open', (select count(*) from reports where status = 'open'),
    'pending', (select count(*) from profiles where role = 'pending'),
    'active_week', (select count(distinct l.user_id) from lab_progress l join profiles p on p.id = l.user_id where l.last_at > now() - interval '7 days' and not p.is_demo),
    'labs_completed', (select count(*) from lab_progress l join profiles p on p.id = l.user_id where l.completed and not p.is_demo),
    'classes', (select count(*) from classes c where not c.archived and not exists (select 1 from schools s where s.id = c.school_id and s.is_demo)),
    'tutor_requests', (select count(*) from tutor_requests where created_at > now() - interval '30 days'));
end $$;

notify pgrst, 'reload schema';
