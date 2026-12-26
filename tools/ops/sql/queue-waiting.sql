-- The queue of slow work (report cards, certificates) and of phone notifications: what is waiting now. It only reads.
-- Supabase -> SQL Editor -> paste all of this -> Run.
-- Healthy: nothing "waiting now" for more than 5 minutes, and nothing "stuck".
-- Jobs stay at 0 until the API functions are deployed; notifications stay at 0 until push is switched on.
-- Needs the migrations 20270101120000 (push) and 20270111120000 (queue).
select 'jobs waiting now' as what, count(*) as how_many, date_trunc('second', now() - min(run_at)) as oldest
  from public.jobs where status = 'queued' and run_at <= now()
union all
select 'jobs that failed once and will be tried again', count(*), null
  from public.jobs where status = 'queued' and run_at > now()
union all
select 'jobs running', count(*), date_trunc('second', now() - min(created_at))
  from public.jobs where status = 'running' and locked_until >= now()
union all
select 'jobs stuck (the worker stopped)', count(*), date_trunc('second', now() - min(locked_until))
  from public.jobs where status = 'running' and locked_until < now()
union all
select 'phone notifications waiting to be sent', count(*), date_trunc('second', now() - min(created_at))
  from public.push_outbox where status = 'pending';
