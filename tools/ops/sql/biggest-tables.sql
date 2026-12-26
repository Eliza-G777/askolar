-- Biggest tables, with the size of the whole database on the first line. It only reads.
-- Supabase -> SQL Editor -> paste all of this -> Run.
-- The Free plan allows 500 MB; Pro includes 8 GB and charges for each GB above it.
-- "about_rows" is an estimate the database keeps; empty means it has not counted yet.
select table_name, total_size, rows_size, index_size, about_rows
  from (
    select 'THE WHOLE DATABASE' as table_name, pg_size_pretty(pg_database_size(current_database())) as total_size,
           null::text as rows_size, null::text as index_size, null::bigint as about_rows, pg_database_size(current_database()) as bytes
    union all
    (select n.nspname || '.' || c.relname, pg_size_pretty(pg_total_relation_size(c.oid)), pg_size_pretty(pg_table_size(c.oid)),
            pg_size_pretty(pg_indexes_size(c.oid)), case when c.reltuples >= 0 then c.reltuples::bigint end,
            pg_total_relation_size(c.oid)
       from pg_class c join pg_namespace n on n.oid = c.relnamespace
      where c.relkind in ('r', 'm') and n.nspname <> 'information_schema' and n.nspname not like 'pg\_%'
      order by pg_total_relation_size(c.oid) desc
      limit 20)
  ) sizes
 order by bytes desc;
