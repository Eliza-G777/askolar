-- Askolar 3.4: the book reader. An Askolar admin gives a library book the address of its PDF, and it opens in the reader (#read/<book>).
-- The PDF stays with its publisher: only the address is kept. Rerunnable; changes no existing row.
-- Needs 20261231130000_askolar_library_shared.sql first.
alter table public.library_books add column if not exists read_url text not null default '';
alter table public.library_books drop constraint if exists library_books_read_url_check;
alter table public.library_books add constraint library_books_read_url_check check (read_url = '' or (read_url ~ '^https://[^[:space:]]+$' and length(read_url) <= 500));

create or replace function public.library_set_reader(p_id text, p_url text, p_rights boolean) returns void
language plpgsql security definer set search_path = public as $$
declare link text := trim(coalesce(p_url, ''));
begin
  if not public.is_admin() then raise exception 'Only the Askolar team can set the PDF of a book'; end if;
  if link <> '' and p_rights is not true then raise exception 'Confirm that Askolar may show this PDF'; end if;
  if link <> '' and (link !~ '^https://[^[:space:]]+$' or length(link) > 500) then raise exception 'The link must start with https://'; end if;
  update public.library_books set read_url = link where id = p_id;
  if not found then raise exception 'That book is not in the library'; end if;
end $$;
revoke execute on function public.library_set_reader(text, text, boolean) from public, anon;
grant execute on function public.library_set_reader(text, text, boolean) to authenticated;
notify pgrst, 'reload schema';
