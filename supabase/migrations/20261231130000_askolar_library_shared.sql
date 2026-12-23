-- Askolar 3.2: teachers can share a book with everyone (a link or a PDF). Nothing shows to others until an Askolar admin approves it.
-- Rerunnable; changes no existing row. Needs 20261231120000_askolar_library_books.sql first.
alter table public.library_books add column if not exists added_by uuid references public.profiles(id) on delete set null;
alter table public.library_books add column if not exists status text not null default 'approved';
alter table public.library_books add column if not exists file_path text not null default '';
alter table public.library_books add column if not exists review_note text not null default '';
alter table public.library_books add column if not exists created_day date not null default current_date;
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'library_books_status_check') then
    alter table public.library_books add constraint library_books_status_check check (status in ('pending', 'approved', 'rejected'));
    alter table public.library_books add constraint library_books_file_check check (length(file_path) <= 300 and length(review_note) <= 300);
  end if;
end $$;
create index if not exists fk_library_books_added_by on public.library_books (added_by);
-- the file is the link: a shared book has either one or the other
alter table public.library_books alter column url drop not null;
alter table public.library_books drop constraint if exists library_books_url_check;
alter table public.library_books add constraint library_books_url_check check (url is null or (url ~ '^https://[^[:space:]]+$' and length(url) <= 500));
alter table public.library_books drop constraint if exists library_books_has_target;
alter table public.library_books add constraint library_books_has_target check (url is not null or file_path <> '');

-- who may share: teachers, independent teachers, tutors and the Askolar team (never students or parents)
create or replace function public.library_can_share() returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.profiles where id = auth.uid() and role in ('teacher', 'educator', 'tutor', 'admin')) $$;

-- the rows people may see: published and approved ones, their own, and everything for an Askolar admin
drop policy if exists "library read" on public.library_books;
create policy "library read" on public.library_books for select
  using ((published and status = 'approved') or added_by = (select auth.uid()) or public.is_admin());

-- sharing goes through this function (the table itself stays admin-write)
create or replace function public.library_submit(p_title text, p_kind text, p_subject text, p_grade text, p_url text, p_file_path text, p_note text, p_rights boolean)
returns text language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); who text; nm text; nid text; mine int; url_ text := nullif(trim(coalesce(p_url, '')), ''); fp text := trim(coalesce(p_file_path, ''));
begin
  if me is null or not public.library_can_share() then raise exception 'Only teachers and tutors can share a book'; end if;
  if p_rights is not true then raise exception 'Confirm that you may share this book'; end if;
  if length(trim(coalesce(p_title, ''))) not between 3 and 200 then raise exception 'Give the book a title (3 to 200 letters)'; end if;
  if p_kind not in ('textbook', 'teacher_guide', 'exam', 'guide') then raise exception 'Choose what kind of book it is'; end if;
  if coalesce(p_subject, '') !~ '^[a-z-]{2,30}$' then raise exception 'Choose a subject'; end if;
  if length(coalesce(p_grade, '')) not between 1 and 12 then raise exception 'Choose a grade'; end if;
  if (url_ is null) = (fp = '') then raise exception 'Give either a link or a PDF file, not both'; end if;
  if url_ is not null and (url_ !~ '^https://[^[:space:]]+$' or length(url_) > 500) then raise exception 'The link must start with https://'; end if;
  if fp <> '' and (fp !~ '^[0-9a-f-]{36}/[A-Za-z0-9._-]{1,120}\.pdf$' or split_part(fp, '/', 1) <> me::text) then raise exception 'The file must be a PDF uploaded to your own folder'; end if;
  select count(*) into mine from public.library_books where added_by = me and created_day = current_date;
  if mine >= 10 then raise exception 'You can share up to 10 books a day. Try again tomorrow'; end if;
  select role, split_part(coalesce(nullif(full_name, ''), username), ' ', 1) into who, nm from public.profiles where id = me;
  nid := 'u-' || replace(gen_random_uuid()::text, '-', '');
  insert into public.library_books (id, country, kind, subject, grade, title, lang, source, url, how, note, position, published, added_by, status, file_path)
  values (nid, 'ET', p_kind, p_subject, left(trim(p_grade), 12), left(trim(p_title), 200), 'en', 'Shared by ' || left(nm, 40), url_, case when fp <> '' then 'file' else 'portal' end,
          left(trim(coalesce(p_note, '')), 300), 1000, who = 'admin', me, case when who = 'admin' then 'approved' else 'pending' end, fp);   -- not published until approved, so even the first migration's simpler rule hides it
  return nid;
end $$;

-- an Askolar admin approves or turns down a shared book
create or replace function public.library_review(p_id text, p_approve boolean, p_note text default '') returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'Only the Askolar team can review shared books'; end if;
  update public.library_books set published = p_approve, status = case when p_approve then 'approved' else 'rejected' end, review_note = left(coalesce(p_note, ''), 300) where id = p_id and added_by is not null;
  if not found then raise exception 'That shared book does not exist'; end if;
end $$;

-- the person who shared a book can take it back
create or replace function public.library_unshare(p_id text) returns void language plpgsql security definer set search_path = public as $$
declare fp text;
begin
  select file_path into fp from public.library_books where id = p_id and added_by = auth.uid();
  if not found then raise exception 'That is not your book'; end if;
  delete from public.library_books where id = p_id;
  if fp <> '' and to_regclass('storage.objects') is not null then execute 'delete from storage.objects where bucket_id = $1 and name = $2' using 'library-files', fp; end if;
end $$;

revoke execute on function public.library_submit(text, text, text, text, text, text, text, boolean), public.library_review(text, boolean, text), public.library_unshare(text) from public, anon;
grant execute on function public.library_submit(text, text, text, text, text, text, text, boolean), public.library_review(text, boolean, text), public.library_unshare(text) to authenticated;
grant execute on function public.library_can_share() to anon, authenticated;

-- the PDF files: private bucket, 20 MB, PDF only. A file can be opened by anyone only while its book is approved.
do $$ begin
  if to_regclass('storage.buckets') is not null then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values ('library-files', 'library-files', false, 20971520, array['application/pdf'])
    on conflict (id) do update set public = false, file_size_limit = 20971520, allowed_mime_types = array['application/pdf'];
  end if;
  if to_regclass('storage.objects') is not null then
    drop policy if exists "library files read" on storage.objects;
    create policy "library files read" on storage.objects for select to anon, authenticated using (bucket_id = 'library-files' and exists (
      select 1 from public.library_books b where b.file_path = name and ((b.published and b.status = 'approved') or b.added_by = auth.uid() or public.is_admin())));
    drop policy if exists "library files upload" on storage.objects;
    create policy "library files upload" on storage.objects for insert to authenticated
      with check (bucket_id = 'library-files' and (storage.foldername(name))[1] = auth.uid()::text and public.library_can_share());
    drop policy if exists "library files remove" on storage.objects;
    create policy "library files remove" on storage.objects for delete to authenticated using (bucket_id = 'library-files' and ((storage.foldername(name))[1] = auth.uid()::text or public.is_admin()));
  end if;
end $$;
notify pgrst, 'reload schema';
