-- Askolar 3.4: the library desk. An Askolar admin gives a listed book its PDF: a link, or a file kept in the site's own storage.
-- Replaces library_set_reader (20270121120000), which knew only links. Rerunnable; changes no existing row of the library. One rule on stored
-- files is added: their uploader and the Askolar team also see a file that no book uses, so that it can be removed.
-- Needs 20261231130000_askolar_library_shared.sql and 20270121120000_askolar_book_reader.sql first.
drop function if exists public.library_set_reader(text, text, boolean);

-- p_url or p_file_path, never both; neither takes the PDF away. Returns the file it replaced ('' for none): the caller removes that one
-- through the Storage API, because the database may not delete stored files itself.
create or replace function public.library_set_pdf(p_id text, p_url text, p_file_path text, p_rights boolean) returns text
language plpgsql security definer set search_path = public as $$
declare link text := trim(coalesce(p_url, '')); fp text := trim(coalesce(p_file_path, '')); old text;
begin
  if not public.is_admin() then raise exception 'Only the Askolar team can set the PDF of a book'; end if;
  if (link <> '' or fp <> '') and p_rights is not true then raise exception 'Confirm that Askolar may show this PDF'; end if;
  if link <> '' and fp <> '' then raise exception 'Give either a link or a PDF file, not both'; end if;
  if link <> '' and (link !~ '^https://[^[:space:]]+$' or length(link) > 500) then raise exception 'The link must start with https://'; end if;
  if fp <> '' and (fp !~ '^[0-9a-f-]{36}/[A-Za-z0-9._-]{1,120}\.pdf$' or split_part(fp, '/', 1) <> auth.uid()::text) then raise exception 'The file must be a PDF uploaded to your own folder'; end if;
  -- a book a teacher shared has its own link or file, and its own rules
  select file_path into old from public.library_books where id = p_id and added_by is null for update;
  if not found then raise exception 'That book is not in the library'; end if;
  update public.library_books set read_url = link, file_path = fp where id = p_id;
  return case when old <> fp then old else '' end;
end $$;
revoke execute on function public.library_set_pdf(text, text, text, boolean) from public, anon;
grant execute on function public.library_set_pdf(text, text, text, boolean) to authenticated;

-- a whole textbook is larger than a teacher's notes: 50 MB, the most Supabase's free plan takes for one file
do $$ begin
  if to_regclass('storage.buckets') is null then return; end if;
  update storage.buckets set file_size_limit = 52428800 where id = 'library-files';
  -- Storage removes only a file the person can also see. A replaced file, or one whose book was not saved, belongs to no book, so the older rule
  -- ("library files read") hides it from everyone and it would stay for good. Its uploader and the Askolar team may see it, to remove it.
  drop policy if exists "library files unused" on storage.objects;
  create policy "library files unused" on storage.objects for select to authenticated
    using (bucket_id = 'library-files' and ((storage.foldername(name))[1] = auth.uid()::text or public.is_admin()));
end $$;
notify pgrst, 'reload schema';
