-- No school may take the address of a page of the site: supademy.com/about/, /books/, /parents/, /how-it-works/ and, later, /contact/.
-- The list is 20270117140000's with six more names; it is also in packages/contracts/rules.json, and tools/gen-db-contract.py --check
-- fails if they differ. Schools that already exist keep their address. Safe to run again.
create or replace function public.reserved_school_names() returns text[]
language sql immutable set search_path = public as $$
  select array['www', 'app', 'api', 'admin', 'mail', 'email', 'smtp', 'imap', 'pop', 'ftp', 'cdn', 'static', 'assets', 'img', 'images', 'media', 'files', 'content', 'share', 'docs', 'help', 'support', 'blog', 'news', 'status', 'staging', 'test', 'tests', 'dev', 'demo', 'askolar', 'login', 'signin', 'signup', 'join', 'account', 'accounts', 'auth', 'root', 'system', 'secure', 'pay', 'payments', 'billing', 'team', 'school', 'schools', 'mobile', 'web', 'ns1', 'ns2', 'home', 'library', 'tutors', 'compete', 'learn', 'labs', 'explore', 'privacy', 'terms', 'about', 'books', 'contact', 'parents', 'how-it-works', 'supademy']::text[]
$$;
revoke execute on function public.reserved_school_names() from public, anon;
grant execute on function public.reserved_school_names() to authenticated, service_role;
notify pgrst, 'reload schema';
