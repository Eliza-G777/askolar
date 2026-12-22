-- =====================================================================
-- Askolar 3.2, stage 4 (part 2): faster rules and indexes. New file, safe to run again. No data is changed or removed and no
-- rule gets weaker: every rule keeps the same meaning.
--  1. Row-level rules that call auth.uid() now call (select auth.uid()), so Postgres works it out once per query and not
--     once per row. (select auth.uid()) is the same value for the whole query, so who may see what does not change.
--     Only the USING / WITH CHECK text changes; the command, the roles and the name of every rule stay as they are.
--  2. Every foreign key in the public schema that has no index starting with its columns gets one (joins and deletes of
--     the parent row no longer scan the whole table).
-- Production note: creating an index briefly blocks writes to that table. The tables are small today; run it at a quiet time.
-- =====================================================================
do $$
declare p record; q text; w text; changed int := 0;
  marker constant text := '@@WRAPPED_UID@@';
begin
  for p in select schemaname, tablename, policyname, qual, with_check from pg_policies
           where schemaname = 'public' and (coalesce(qual, '') like '%auth.uid()%' or coalesce(with_check, '') like '%auth.uid()%') loop
    q := p.qual; w := p.with_check;
    if q is not null then
      q := replace(replace(replace(q, '( SELECT auth.uid() AS uid)', marker), 'auth.uid()', '( SELECT auth.uid() AS uid)'), marker, '( SELECT auth.uid() AS uid)');
    end if;
    if w is not null then
      w := replace(replace(replace(w, '( SELECT auth.uid() AS uid)', marker), 'auth.uid()', '( SELECT auth.uid() AS uid)'), marker, '( SELECT auth.uid() AS uid)');
    end if;
    if q is not distinct from p.qual and w is not distinct from p.with_check then continue; end if;
    execute format('alter policy %I on %I.%I%s%s', p.policyname, p.schemaname, p.tablename,
      case when q is not null then ' using (' || q || ')' else '' end,
      case when w is not null then ' with check (' || w || ')' else '' end);
    changed := changed + 1;
  end loop;
  raise notice 'Askolar hardening: % rules now use (select auth.uid())', changed;
end $$;

do $$
declare f record; made int := 0;
begin
  for f in
    select c.conrelid::regclass as tbl, c.conname, c.conkey, c.conrelid,
           (select string_agg(quote_ident(a.attname), ', ' order by k.ord) from unnest(c.conkey) with ordinality k(attnum, ord) join pg_attribute a on a.attrelid = c.conrelid and a.attnum = k.attnum) as cols,
           (select string_agg(a.attname, '_' order by k.ord) from unnest(c.conkey) with ordinality k(attnum, ord) join pg_attribute a on a.attrelid = c.conrelid and a.attnum = k.attnum) as nm
    from pg_constraint c join pg_class t on t.oid = c.conrelid join pg_namespace n on n.oid = t.relnamespace
    where c.contype = 'f' and n.nspname = 'public' and t.relkind = 'r'
      and not exists (select 1 from pg_index i where i.indrelid = c.conrelid and i.indisvalid and i.indpred is null
                      and (string_to_array(i.indkey::text, ' ')::int2[])[1:cardinality(c.conkey)] = c.conkey)
  loop
    execute format('create index if not exists %I on %s (%s)', left('fk_' || (select relname from pg_class where oid = f.conrelid) || '_' || f.nm, 63), f.tbl, f.cols);
    made := made + 1;
  end loop;
  raise notice 'Askolar hardening: % foreign-key indexes added', made;
end $$;
notify pgrst, 'reload schema';
