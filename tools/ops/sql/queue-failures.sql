-- What went wrong in the queue: the last 50 failed jobs and phone notifications, newest first. It only reads.
-- Supabase -> SQL Editor -> paste all of this -> Run. No rows = nothing has failed.
--   dead   = gave up after all its tries: fix the cause, then press the button that started it again
--   failed = refused by a rule (for example the person is not allowed): trying again will not help
--   queued / pending with an error = it will be tried again by itself
-- Needs the migrations 20270101120000 (push) and 20270111120000 (queue).
select 'job: ' || kind as what, status, attempts, left(last_error, 200) as error, created_at, finished_at, id::text as id
  from public.jobs
 where status in ('failed', 'dead') or (status = 'queued' and last_error is not null)
union all
select 'phone notification', status, attempts, left(error, 200), created_at, sent_at, id::text
  from public.push_outbox
 where status = 'failed' or (status = 'pending' and error is not null)
 order by created_at desc
 limit 50;
