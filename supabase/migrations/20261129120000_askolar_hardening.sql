-- Askolar: small security hardening suggested by the Supabase database checker. Safe to run again.
-- 1. Trigger functions are only meant to run as triggers: nobody needs to call them through the API.
--    (Postgres checks EXECUTE when a trigger is created, not when it fires, so the triggers keep working.)
revoke execute on function
  public.handle_new_user(), public.protect_role(), public.guard_submission(), public.class_code_default(), public.class_owner_member(),
  public.profiles_role_sync(), public.guard_school(), public.audit_profile_change(), public.audit_settings_change(), public.audit_row_change(),
  public.audit_content_removed(), public.notify_assignment_marked(), public.notify_class_post(), public.notify_challenge_marked(),
  public.notify_account_approved(), public.reports_rate_limit(), public.audit_log_append_only(), public.guard_products_setting(),
  public.touch_updated_at()
from public, anon, authenticated;
-- 2. Fixed search paths for the small helper functions
alter function public.default_school() set search_path = public;
alter function public.default_community() set search_path = public;
alter function public.touch_updated_at() set search_path = public;
alter function public.audit_log_append_only() set search_path = public;
alter function public.guard_products_setting() set search_path = public;
notify pgrst, 'reload schema';
