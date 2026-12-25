-- Askolar: hand in photos of paper work.
--
-- A hand-in may carry up to four photos, kept in a private bucket. A photo can be opened by the student, by whoever may
-- already see that hand-in (the course's teachers or tutor), and by the student's linked parent. Nobody else.
-- Once the work is marked, its photos cannot be changed or removed. Safe to run again.

alter table public.submissions add column if not exists files text[] not null default '{}';

-- each path is <student>/<assignment>/<name>.jpg|png|webp, so a hand-in can only point at its own photos
create or replace function public.guard_submission_files() returns trigger
language plpgsql security definer set search_path = public as $$
declare f text;
begin
  -- marking must not change what the student handed in
  if tg_op = 'UPDATE' and auth.uid() is distinct from old.user_id and auth.uid() is not null then new.files := old.files; end if;
  new.files := coalesce(new.files, '{}');
  if tg_op = 'INSERT' or new.files is distinct from old.files then
    if cardinality(new.files) > 4 then raise exception 'At most four photos'; end if;
    foreach f in array new.files loop
      if f is null or f !~ ('^' || new.user_id || '/' || new.assignment_id || '/[A-Za-z0-9_-]{1,60}\.(jpg|jpeg|png|webp)$') then
        raise exception 'That photo does not belong to this hand-in';
      end if;
    end loop;
  end if;
  return new;
end $$;
-- after submissions_guard (triggers run in name order)
drop trigger if exists submissions_guard_files on public.submissions;
create trigger submissions_guard_files before insert or update on public.submissions
  for each row execute function public.guard_submission_files();

-- a photo that is part of marked work stays
create or replace function public.hand_in_locked(p_name text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from submissions s where s.user_id = auth.uid() and s.grade is not null and p_name = any (s.files))
$$;

-- whether this person may add one more photo at this path
create or replace function public.hand_in_upload_ok(p_name text) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare parts text[] := string_to_array(p_name, '/'); a uuid;
begin
  if auth.uid() is null or cardinality(parts) <> 3 or parts[1] <> auth.uid()::text then return false; end if;
  if parts[2] !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then return false; end if;
  a := parts[2]::uuid;
  if not exists (select 1 from assignments x where x.id = a and x.published and public.course_visible(x.course_id)) then return false; end if;
  if not public.can_hand_in(a) then return false; end if;
  if exists (select 1 from submissions s where s.user_id = auth.uid() and s.assignment_id = a and s.grade is not null) then return false; end if;
  -- four on a hand-in; a few spares for retakes, not a place to keep files
  if to_regclass('storage.objects') is null then return true; end if;
  return (select count(*) from storage.objects o where o.bucket_id = 'hand-ins' and o.name like parts[1] || '/' || parts[2] || '/%') < 12;
end $$;

revoke execute on function public.hand_in_locked(text), public.hand_in_upload_ok(text) from public, anon;
grant execute on function public.hand_in_locked(text), public.hand_in_upload_ok(text) to authenticated;

do $$ begin
  if to_regclass('storage.buckets') is not null then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
    values ('hand-ins', 'hand-ins', false, 5242880, array['image/jpeg', 'image/png', 'image/webp'])
    on conflict (id) do update set public = false, file_size_limit = 5242880, allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp'];
  end if;
  if to_regclass('storage.objects') is not null then
    -- the read of public.submissions inside this runs with the reader's own row rules
    drop policy if exists "hand-ins read" on storage.objects;
    create policy "hand-ins read" on storage.objects for select to authenticated using (bucket_id = 'hand-ins' and (
      (storage.foldername(name))[1] = auth.uid()::text
      or exists (select 1 from public.submissions s where objects.name = any (s.files))
      or exists (select 1 from public.guardianships g where g.guardian_id = auth.uid() and g.status = 'active'
                 and g.student_id::text = (storage.foldername(objects.name))[1])));
    drop policy if exists "hand-ins upload" on storage.objects;
    create policy "hand-ins upload" on storage.objects for insert to authenticated
      with check (bucket_id = 'hand-ins' and public.hand_in_upload_ok(name));
    drop policy if exists "hand-ins remove" on storage.objects;
    create policy "hand-ins remove" on storage.objects for delete to authenticated
      using (bucket_id = 'hand-ins' and (storage.foldername(name))[1] = auth.uid()::text and not public.hand_in_locked(name));
    -- no update rule: a photo cannot be replaced, only added or (until marked) removed
  end if;
end $$;
notify pgrst, 'reload schema';
