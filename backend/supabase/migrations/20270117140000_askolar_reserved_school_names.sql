-- No school may take an address that Askolar itself needs: askolar.com/<name>, and <name>.<domain> once school subdomains are on.
-- The same list is in packages/contracts/rules.json; tools/gen-db-contract.py --check fails if they differ.
-- Schools that already exist keep their address: only a new school or a changed address is checked. Safe to run again.
create or replace function public.reserved_school_names() returns text[]
language sql immutable set search_path = public as $$
  select array['www', 'app', 'api', 'admin', 'mail', 'email', 'smtp', 'imap', 'pop', 'ftp', 'cdn', 'static', 'assets', 'img', 'images', 'media', 'files', 'content', 'share', 'docs', 'help', 'support', 'blog', 'news', 'status', 'staging', 'test', 'tests', 'dev', 'demo', 'askolar', 'login', 'signin', 'signup', 'join', 'account', 'accounts', 'auth', 'root', 'system', 'secure', 'pay', 'payments', 'billing', 'team', 'school', 'schools', 'mobile', 'web', 'ns1', 'ns2', 'home', 'library', 'tutors', 'compete', 'learn', 'labs', 'explore', 'privacy', 'terms']::text[]
$$;

create or replace function public.guard_school_name() returns trigger
language plpgsql set search_path = public as $$
begin
  if (tg_op = 'INSERT' or new.slug is distinct from old.slug) and new.slug = any(public.reserved_school_names()) then
    raise exception 'That address is kept for Askolar itself. Choose another.';
  end if;
  return new;
end $$;

drop trigger if exists schools_reserved_name on public.schools;
create trigger schools_reserved_name before insert or update of slug on public.schools
  for each row execute function public.guard_school_name();

revoke execute on function public.reserved_school_names(), public.guard_school_name() from public, anon;
grant execute on function public.reserved_school_names(), public.guard_school_name() to authenticated, service_role;
notify pgrst, 'reload schema';
