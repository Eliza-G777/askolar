-- =====================================================================
-- The Askolar team (platform admins) belongs to no school. Safe to run again.
--
-- A platform admin manages every school from Administration, so their account names no school:
-- they are not listed among any school's people, and no school is "their" school.
-- (A school's own admins are teachers of that school with the school_admin role; that does not change.)
-- =====================================================================

create or replace function public.platform_admin_no_school() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.role = 'admin' then new.school_id := null; end if;
  return new;
end $$;
-- runs before the other checks on profiles (triggers run in name order)
drop trigger if exists profiles_admin_no_school on public.profiles;
create trigger profiles_admin_no_school before insert or update of role, school_id on public.profiles
  for each row execute function public.platform_admin_no_school();
revoke execute on function public.platform_admin_no_school() from public, anon, authenticated;

-- one time: platform admins leave the school they were put in when Askolar had one school
-- (profiles_role_sync then removes their school memberships)
update public.profiles set school_id = null where role = 'admin' and school_id is not null;
-- and their memberships match (only the platform role)
do $$ begin perform public.sync_role_memberships(p.id) from public.profiles p where p.role = 'admin'; end $$;
