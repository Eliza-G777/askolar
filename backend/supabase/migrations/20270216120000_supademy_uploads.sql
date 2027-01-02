-- Supademy 1.1: files that arrived and were never used.
-- A file now goes up the moment it is chosen, before the lesson, book or answer it belongs to is saved. Some are never saved. Once a week the
-- website asks for this person's own files that nothing uses and that are older than eight days, and removes them through the Storage API (the
-- database may not delete stored files itself). Nothing is deleted here. Safe to run again.
create or replace function public.unused_uploads() returns table (bucket text, name text)
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null or to_regclass('storage.objects') is null then return; end if;
  return query
    select o.bucket_id::text, o.name::text from storage.objects o
    where o.bucket_id in ('studio-files', 'library-files', 'hand-ins') and split_part(o.name, '/', 1) = auth.uid()::text and o.created_at < now() - interval '8 days'
      and not exists (select 1 from studio_files f where o.bucket_id = 'studio-files' and f.path = o.name)
      and not exists (select 1 from library_books b where o.bucket_id = 'library-files' and b.file_path = o.name)
      and not exists (select 1 from submissions s where o.bucket_id = 'hand-ins' and s.user_id = auth.uid() and o.name = any (s.files))
    limit 200;
end $$;
revoke execute on function public.unused_uploads() from public, anon;
grant execute on function public.unused_uploads() to authenticated;

-- Storage removes only a file the person can also see, and a studio file that was never registered was hidden from everyone.
do $$ begin
  if to_regclass('storage.objects') is null then return; end if;
  drop policy if exists "studio files own" on storage.objects;
  create policy "studio files own" on storage.objects for select to authenticated using (bucket_id = 'studio-files' and (storage.foldername(name))[1] = auth.uid()::text);
end $$;
notify pgrst, 'reload schema';
