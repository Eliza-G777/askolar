-- =====================================================================
-- Askolar: two small indexes for two numbers the site and the app ask for all the time. New file, safe to run again.
-- No data and no rule changes.
--  * The bell's unread count reads only unread rows of notifications, a table that only grows.
--  * The teacher's "Marking" badge counts only unmarked submissions, a thin slice of all the work ever handed in.
-- A partial index holds just that slice, so it stays small while the table grows.
-- Production note: creating an index briefly blocks writes to that table. Run it at a quiet time.
-- =====================================================================
create index if not exists notifications_unread on public.notifications (user_id) where read_at is null;
create index if not exists submissions_ungraded on public.submissions (assignment_id) where grade is null;
