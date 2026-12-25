-- Askolar live updates (no manual refresh).
-- Lets Supabase Realtime tell signed-in browsers when rows in these tables are added or changed, so the page they
-- are looking at can redraw itself (assets/js/live.js).
--
-- Safety:
--  * Realtime checks every changed row against the table's row-level security for each listener, exactly like a
--    normal read, so nobody is sent a row they could not already select. No policy is changed here.
--  * Answer keys (assignment_keys, challenge_keys, competition_keys), school_secrets, family_codes, audit_log,
--    ai_usage, app_settings and profiles are NOT added.
--  * Nothing is dropped or rewritten; running this again does nothing. On a database without Supabase Realtime
--    (no supabase_realtime publication) it only prints a notice.
do $$
declare
  t text;
  pub record;
begin
  select * into pub from pg_publication where pubname = 'supabase_realtime';
  if not found then
    raise notice 'Askolar live updates: no supabase_realtime publication on this database, skipped';
    return;
  end if;
  if pub.puballtables then
    raise notice 'Askolar live updates: supabase_realtime already covers every table';
    return;
  end if;
  foreach t in array array['notifications', 'class_posts', 'post_comments', 'assignments', 'submissions', 'attendance',
    'assessment_scores', 'report_cards', 'attempts', 'exams', 'competitions', 'competition_entries', 'tutor_requests',
    'tutor_messages', 'school_events', 'school_requests', 'memberships', 'class_members', 'news', 'lab_reports',
    'projects', 'certificates']
  loop
    if to_regclass('public.' || t) is not null and not exists (
      select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t
    ) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;
