-- The unread bell and the unmarked-work badge read a thin slice of a big table: the partial indexes exist and are used.
-- Everything is inside a transaction that is rolled back.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
begin;
-- enough read and marked rows that the planner has a real choice
insert into notifications (user_id, kind, title, read_at)
  select (select id from profiles order by created_at limit 1), 'test', 'Old news ' || n, case when n % 500 = 0 then null else now() end
  from generate_series(1, 5000) n;
analyze notifications;
analyze submissions;
do $$
declare plan text; line text;
begin
  if not exists (select 1 from pg_indexes where schemaname = 'public' and indexname = 'notifications_unread' and indexdef like '%WHERE (read_at IS NULL)')
    then raise exception 'TEST FAILED: notifications_unread is missing or not partial'; end if;
  if not exists (select 1 from pg_indexes where schemaname = 'public' and indexname = 'submissions_ungraded' and indexdef like '%WHERE (grade IS NULL)')
    then raise exception 'TEST FAILED: submissions_ungraded is missing or not partial'; end if;
  set local enable_seqscan = off;
  plan := '';
  for line in execute format('explain select count(*) from public.notifications where user_id = %L and read_at is null', (select id from public.profiles order by created_at limit 1))
    loop plan := plan || line || E'\n'; end loop;
  if position('notifications_unread' in plan) = 0 then raise exception 'TEST FAILED: the unread count does not use its index:%', E'\n' || plan; end if;
  plan := '';
  for line in execute 'explain select count(*) from public.submissions where grade is null' loop plan := plan || line || E'\n'; end loop;
  if position('submissions_ungraded' in plan) = 0 then raise exception 'TEST FAILED: the marking count does not use its index:%', E'\n' || plan; end if;
end $$;
rollback;
select 'speed indexes: ok';
