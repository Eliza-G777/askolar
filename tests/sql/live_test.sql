-- Live updates: the right tables are sent by Realtime, and answer keys and secrets never are.
do $$
declare n int;
begin
  select count(*) into n from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public';
  if n <> 26 then raise exception 'live: expected 26 tables in supabase_realtime, found %', n; end if;
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and tablename = 'notifications') then raise exception 'live: notifications missing'; end if;
  if exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and tablename in
    ('assignment_keys', 'challenge_keys', 'competition_keys', 'school_secrets', 'family_codes', 'audit_log', 'ai_usage', 'app_settings', 'profiles', 'lecture_notes'))
  then raise exception 'live: a secret table is published'; end if;
  -- every published table still has row-level security on
  if exists (select 1 from pg_publication_tables p join pg_class c on c.relname = p.tablename join pg_namespace s on s.oid = c.relnamespace and s.nspname = 'public'
             where p.pubname = 'supabase_realtime' and not c.relrowsecurity) then raise exception 'live: a published table has no row-level security'; end if;
end $$;
select 'live updates: ok';
