-- Slowest queries: the 20 kinds of query that have taken the most database time. It only reads.
-- Supabase -> SQL Editor -> paste all of this -> Run.
-- Worth a look: average_ms above 200, or a query called millions of times.
-- To list the slowest single answers instead, change "order by total_exec_time" to "order by mean_exec_time".
-- "relation does not exist" means the statistics are off: Database -> Extensions -> switch on pg_stat_statements.
select round((total_exec_time / 1000)::numeric, 1)            as total_seconds,
       calls,
       round(mean_exec_time::numeric, 1)                       as average_ms,
       round(max_exec_time::numeric, 1)                        as worst_ms,
       rows                                                    as rows_returned,
       left(regexp_replace(query, '\s+', ' ', 'g'), 300)       as query
  from extensions.pg_stat_statements
 where dbid = (select oid from pg_database where datname = current_database())
 order by total_exec_time desc
 limit 20;
