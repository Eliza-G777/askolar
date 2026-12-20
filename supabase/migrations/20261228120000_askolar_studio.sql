-- =====================================================================
-- Askolar 3.2, stage 3: Tutor Studio. Run after 20261227120000_askolar_arena.sql. Safe to run again. Never deletes data.
--  • Recordings and files: a private Storage bucket "studio-files" (video, audio, PDF; 300 MB at most each). The database decides who may
--    read a file: the owner; for a class recording only that course's teacher, students and linked parents, and only for 30 days; for a lesson
--    recorded alone only people who may open the lesson once the tutor publishes it (or anyone, if the lesson is the free preview);
--    a tutor's video introduction once the tutor is listed.
--  • A clean-up function (purge_expired_files) deletes expired class recordings; it is scheduled with pg_cron when that is switched on.
--  • The whiteboard of a class is saved to the lecture when class ends; only people who may be in the class read it.
--  • Realtime: the channel "class:<lecture id>" can be joined only by people who may be in that class while it is live, and only the host sends.
--  • Library: lessons can hold labs, exams, other lectures and courses (only if the owner shared them) and files.
--  • Tutor front door: a free preview lesson, and the introduction video.
-- =====================================================================

alter table public.lessons add column if not exists free_preview boolean not null default false;
create unique index if not exists lessons_one_free_preview on public.lessons (course_id) where free_preview;
alter table public.courses add column if not exists shared_for_reuse boolean not null default false;

-- ---------- Files ----------
create table if not exists public.studio_files (
  id          uuid primary key default gen_random_uuid(),
  owner_id    uuid not null references public.profiles on delete cascade default auth.uid(),
  kind        text not null check (kind in ('class', 'solo', 'intro', 'video', 'pdf')),
  lesson_id   uuid references public.lessons on delete cascade,
  title       text not null default '' check (length(title) <= 120),
  path        text not null unique check (path ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}\.(webm|mp4|pdf)$'),
  mime        text not null check (mime in ('video/webm', 'video/mp4', 'audio/webm', 'application/pdf')),
  size_bytes  bigint not null check (size_bytes between 1 and 314572800),
  seconds     int check (seconds is null or seconds between 0 and 14400),
  trim_start  int not null default 0 check (trim_start >= 0),
  trim_end    int check (trim_end is null or trim_end > trim_start),
  published   boolean not null default false,
  expires_at  timestamptz,
  created_at  timestamptz not null default now(),
  check (kind <> 'class' or (lesson_id is not null and not published and expires_at is not null)),
  check (kind in ('class') or expires_at is null)
);
create index if not exists studio_files_owner on public.studio_files (owner_id, created_at desc);
create index if not exists studio_files_lesson on public.studio_files (lesson_id) where lesson_id is not null;
create index if not exists studio_files_expiry on public.studio_files (expires_at) where expires_at is not null;
alter table public.studio_files enable row level security;
drop policy if exists "studio files owner" on public.studio_files;
create policy "studio files owner" on public.studio_files for select to authenticated using (owner_id = auth.uid() or public.is_platform_admin());
-- every change goes through the functions below
revoke insert, update, delete on public.studio_files from anon, authenticated;
grant select on public.studio_files to authenticated;
revoke all on public.studio_files from anon;

alter table public.tutor_profiles add column if not exists intro_file uuid references public.studio_files on delete set null;

-- ---------- Who may use the studio, and who may read a file ----------
create or replace function public.studio_role() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiles p where p.id = auth.uid() and p.role in ('tutor', 'teacher', 'educator', 'admin'))
$$;

create or replace function public.can_view_file(p_path text) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare f studio_files; l lessons; c courses;
begin
  select * into f from studio_files where path = p_path;
  if f.id is null then return false; end if;
  if auth.uid() is not null and (f.owner_id = auth.uid() or public.is_platform_admin()) then return true; end if;
  if f.kind = 'intro' then return f.published and public.tutor_is_open(f.owner_id); end if;
  if f.lesson_id is null then return false; end if;
  select * into l from lessons where id = f.lesson_id;
  select * into c from courses where id = l.course_id;
  if f.kind = 'class' then
    return f.expires_at > now() and auth.uid() is not null and public.classroom_role(l.course_id) is not null;
  end if;
  if not f.published then return false; end if;
  -- the free preview of an open tutor's published course is public; everything else needs the right to open the lecture
  if l.free_preview and c.published and c.tutor_id is not null and public.tutor_is_open(c.tutor_id) then return true; end if;
  return auth.uid() is not null and public.lesson_open(l.id);
end $$;

-- Storage: a private bucket, and rules that ask the database
do $$ begin
  if to_regclass('storage.buckets') is not null then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
    values ('studio-files', 'studio-files', false, 314572800, array['video/webm', 'video/mp4', 'audio/webm', 'application/pdf'])
    on conflict (id) do update set public = false, file_size_limit = 314572800, allowed_mime_types = excluded.allowed_mime_types;
  end if;
  if to_regclass('storage.objects') is not null then
    drop policy if exists "studio files read" on storage.objects;
    create policy "studio files read" on storage.objects for select to anon, authenticated using (bucket_id = 'studio-files' and public.can_view_file(name));
    drop policy if exists "studio files upload" on storage.objects;
    create policy "studio files upload" on storage.objects for insert to authenticated
      with check (bucket_id = 'studio-files' and (storage.foldername(name))[1] = auth.uid()::text and public.studio_role());
    drop policy if exists "studio files change" on storage.objects;
    create policy "studio files change" on storage.objects for update to authenticated
      using (bucket_id = 'studio-files' and (storage.foldername(name))[1] = auth.uid()::text) with check (bucket_id = 'studio-files' and (storage.foldername(name))[1] = auth.uid()::text);
    drop policy if exists "studio files remove" on storage.objects;
    create policy "studio files remove" on storage.objects for delete to authenticated using (bucket_id = 'studio-files' and (storage.foldername(name))[1] = auth.uid()::text);
  end if;
end $$;

-- ---------- Registering, publishing, attaching, deleting ----------
create or replace function public.register_file(p_kind text, p_path text, p_mime text, p_size bigint, p_seconds int default null, p_title text default '',
  p_lesson uuid default null, p_trim_start int default 0, p_trim_end int default null) returns uuid
language plpgsql security definer set search_path = public as $$
declare id uuid; exp timestamptz;
begin
  if auth.uid() is null or not public.studio_role() then raise exception 'Only tutors and teachers can use the studio'; end if;
  if split_part(coalesce(p_path, ''), '/', 1) <> auth.uid()::text then raise exception 'Files are kept in your own folder'; end if;
  if p_kind in ('class', 'solo', 'video', 'pdf') and p_lesson is not null and not public.staff_of_course(public.lesson_course(p_lesson)) then
    raise exception 'You can only add files to your own lectures'; end if;
  if p_kind = 'class' and p_lesson is null then raise exception 'A class recording belongs to a lecture'; end if;
  if p_kind = 'intro' and not public.is_tutor() then raise exception 'Only tutors have an introduction video'; end if;
  if p_kind = 'intro' and p_lesson is not null then raise exception 'An introduction video is not part of a lecture'; end if;
  if p_kind = 'pdf' and p_mime <> 'application/pdf' then raise exception 'That is not a PDF'; end if;
  if p_kind <> 'pdf' and p_mime = 'application/pdf' then raise exception 'That is a PDF, not a video'; end if;
  exp := case when p_kind = 'class' then now() + interval '30 days' end;
  insert into studio_files (owner_id, kind, lesson_id, title, path, mime, size_bytes, seconds, trim_start, trim_end, expires_at)
  values (auth.uid(), p_kind, p_lesson, left(coalesce(p_title, ''), 120), p_path, p_mime, p_size, p_seconds, greatest(0, coalesce(p_trim_start, 0)), p_trim_end, exp) returning studio_files.id into id;
  perform audit('studio.file', 'studio_file', id::text, jsonb_build_object('kind', p_kind), null);
  return id;
end $$;

create or replace function public.set_file_published(p_id uuid, p_published boolean) returns void
language plpgsql security definer set search_path = public as $$
declare f studio_files;
begin
  select * into f from studio_files where id = p_id and owner_id = auth.uid();
  if f.id is null then raise exception 'File not found'; end if;
  if f.kind = 'class' and p_published then raise exception 'A class recording stays with the class and is deleted after 30 days. Record the lesson alone to publish it.'; end if;
  update studio_files set published = coalesce(p_published, false) where id = f.id;
end $$;

create or replace function public.attach_file_to_lesson(p_id uuid, p_lesson uuid) returns void
language plpgsql security definer set search_path = public as $$
declare f studio_files;
begin
  select * into f from studio_files where id = p_id and owner_id = auth.uid();
  if f.id is null then raise exception 'File not found'; end if;
  if f.kind in ('class', 'intro') then raise exception 'This file cannot be moved to another lecture'; end if;
  if p_lesson is not null and not public.staff_of_course(public.lesson_course(p_lesson)) then raise exception 'You can only add files to your own lectures'; end if;
  update studio_files set lesson_id = p_lesson where id = f.id;
end $$;

create or replace function public.delete_file(p_id uuid) returns void
language plpgsql security definer set search_path = public as $$
declare f studio_files;
begin
  select * into f from studio_files where id = p_id and owner_id = auth.uid();
  if f.id is null then raise exception 'File not found'; end if;
  if to_regclass('storage.objects') is not null then execute 'delete from storage.objects where bucket_id = $1 and name = $2' using 'studio-files', f.path; end if;
  delete from studio_files where id = f.id;
end $$;

create or replace function public.set_tutor_intro(p_id uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_tutor() then raise exception 'Only tutors have a profile'; end if;
  if p_id is not null and not exists (select 1 from studio_files where id = p_id and owner_id = auth.uid() and kind = 'intro') then raise exception 'That is not your introduction video'; end if;
  update tutor_profiles set intro_file = p_id where user_id = auth.uid();
  if p_id is not null then update studio_files set published = true where id = p_id; end if;
end $$;

create or replace function public.set_free_preview(p_lesson uuid, p_on boolean) returns void
language plpgsql security definer set search_path = public as $$
declare cid uuid := public.lesson_course(p_lesson);
begin
  if cid is null or not public.staff_of_course(cid) then raise exception 'Lecture not found'; end if;
  if p_on then update lessons set free_preview = false where course_id = cid and free_preview and id <> p_lesson; end if;
  update lessons set free_preview = coalesce(p_on, false) where id = p_lesson;
end $$;

-- the files of one lecture that I may read
create or replace function public.lesson_files(p_lesson uuid)
returns table (id uuid, kind text, title text, path text, mime text, seconds int, trim_start int, trim_end int, size_bytes bigint, published boolean, expires_at timestamptz, mine boolean)
language sql stable security definer set search_path = public as $$
  select f.id, f.kind, f.title, f.path, f.mime, f.seconds, f.trim_start, f.trim_end, f.size_bytes, f.published, f.expires_at, f.owner_id = auth.uid()
  from studio_files f where f.lesson_id = p_lesson and public.can_view_file(f.path) order by f.created_at
$$;
create or replace function public.my_files()
returns table (id uuid, kind text, title text, path text, mime text, seconds int, trim_start int, trim_end int, size_bytes bigint, published boolean, expires_at timestamptz, lesson_id uuid, lesson text, created_at timestamptz)
language sql stable security definer set search_path = public as $$
  select f.id, f.kind, f.title, f.path, f.mime, f.seconds, f.trim_start, f.trim_end, f.size_bytes, f.published, f.expires_at, f.lesson_id, l.title, f.created_at
  from studio_files f left join lessons l on l.id = f.lesson_id where f.owner_id = auth.uid() order by f.created_at desc
$$;

-- clean-up: class recordings are deleted after 30 days (run by pg_cron, or by hand as the service role)
create or replace function public.purge_expired_files() returns int
language plpgsql security definer set search_path = public as $$
declare n int := 0; r record;
begin
  for r in select id, path from studio_files where expires_at is not null and expires_at < now() loop
    if to_regclass('storage.objects') is not null then execute 'delete from storage.objects where bucket_id = $1 and name = $2' using 'studio-files', r.path; end if;
    delete from studio_files where id = r.id; n := n + 1;
  end loop;
  return n;
end $$;
do $$ begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.unschedule(jobid) from cron.job where jobname = 'askolar-purge-recordings';
    perform cron.schedule('askolar-purge-recordings', '17 3 * * *', 'select public.purge_expired_files()');
  end if;
exception when others then raise notice 'pg_cron is not set up here, run purge_expired_files() by hand or from a schedule: %', sqlerrm;
end $$;

-- ---------- The whiteboard of a class ----------
create table if not exists public.lesson_boards (
  lesson_id uuid not null references public.lessons on delete cascade,
  session   timestamptz not null,
  data      jsonb not null check (jsonb_typeof(data) = 'array' and length(data::text) <= 400000),
  saved_by  uuid references public.profiles on delete set null,
  saved_at  timestamptz not null default now(),
  primary key (lesson_id, session)
);
alter table public.lesson_boards enable row level security;
revoke all on public.lesson_boards from anon, authenticated;     -- only the functions below touch it

create or replace function public.save_board(p_lesson uuid, p_data jsonb) returns void
language plpgsql security definer set search_path = public as $$
declare cid uuid := public.lesson_course(p_lesson); s timestamptz;
begin
  if cid is null or not public.staff_of_course(cid) then raise exception 'Lecture not found'; end if;
  if jsonb_typeof(p_data) <> 'array' then raise exception 'That is not a whiteboard'; end if;
  if length(p_data::text) > 400000 then raise exception 'The whiteboard is too big to save. Clear it and start again.'; end if;
  select started_at into s from lesson_rooms where lesson_id = p_lesson;
  insert into lesson_boards (lesson_id, session, data, saved_by) values (p_lesson, coalesce(s, now()), p_data, auth.uid())
  on conflict (lesson_id, session) do update set data = excluded.data, saved_by = excluded.saved_by, saved_at = now();
end $$;
create or replace function public.lesson_board(p_lesson uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select b.data from lesson_boards b where b.lesson_id = p_lesson and public.classroom_role(public.lesson_course(p_lesson)) is not null
  order by b.session desc limit 1
$$;

-- ---------- Realtime: the channel of one class ----------
create or replace function public.class_channel_role(p_topic text) returns text
language plpgsql stable security definer set search_path = public as $$
declare lid uuid; r text; live boolean;
begin
  if auth.uid() is null or p_topic !~ '^class:[0-9a-f-]{36}$' then return null; end if;
  lid := substr(p_topic, 7)::uuid;
  r := public.classroom_role(public.lesson_course(lid));
  if r is null then return null; end if;
  select exists (select 1 from lesson_rooms x where x.lesson_id = lid and x.ended_at is null and x.started_at > now() - interval '4 hours') into live;
  if r = 'host' then return r; end if;          -- the host may open the channel before starting
  return case when live then r end;
end $$;
do $$ begin
  if to_regclass('realtime.messages') is not null then
    execute 'alter table realtime.messages enable row level security';
    execute 'drop policy if exists "class channel read" on realtime.messages';
    execute $p$create policy "class channel read" on realtime.messages for select to authenticated using (public.class_channel_role((select realtime.topic())) is not null)$p$;
    execute 'drop policy if exists "class channel send" on realtime.messages';
    execute $p$create policy "class channel send" on realtime.messages for insert to authenticated with check (public.class_channel_role((select realtime.topic())) = 'host')$p$;
  end if;
end $$;

-- ---------- Library: what a lecture holds ----------
create table if not exists public.lesson_items (
  id        uuid primary key default gen_random_uuid(),
  lesson_id uuid not null references public.lessons on delete cascade,
  kind      text not null check (kind in ('lab', 'exam', 'lecture', 'course', 'file')),
  ref       text not null check (length(ref) between 1 and 80),
  title     text not null default '' check (length(title) <= 160),
  position  int not null default 0,
  created_at timestamptz not null default now(),
  unique (lesson_id, kind, ref)
);
create index if not exists lesson_items_lesson on public.lesson_items (lesson_id, position);
alter table public.lesson_items enable row level security;
drop policy if exists "lesson items read" on public.lesson_items;
create policy "lesson items read" on public.lesson_items for select to authenticated using (public.lesson_open(lesson_id));
drop policy if exists "lesson items write" on public.lesson_items;
create policy "lesson items write" on public.lesson_items for all to authenticated
  using (public.staff_of_course(public.lesson_course(lesson_id))) with check (public.staff_of_course(public.lesson_course(lesson_id)));
grant select, insert, update, delete on public.lesson_items to authenticated;
revoke all on public.lesson_items from anon;

-- what may be put in: a lab by its id; an exam the person can see; a file of their own; a course or lecture they teach, or one its owner shared
create or replace function public.guard_lesson_item() returns trigger
language plpgsql security definer set search_path = public as $$
declare cid uuid; ok boolean := false;
begin
  if new.kind = 'lab' then ok := new.ref ~ '^[a-z0-9][a-z0-9-]{1,60}$';
  elsif new.kind = 'file' then ok := new.ref ~ '^[0-9a-f-]{36}$' and exists (select 1 from studio_files f where f.id = new.ref::uuid and f.owner_id = auth.uid());
  elsif new.kind = 'exam' then ok := new.ref ~ '^[0-9a-f-]{36}$' and exists (select 1 from exams e where e.id = new.ref::uuid and (e.created_by = auth.uid() or public.is_platform_admin()));
  elsif new.kind in ('course', 'lecture') then
    cid := case when new.ref !~ '^[0-9a-f-]{36}$' then null when new.kind = 'course' then new.ref::uuid else public.lesson_course(new.ref::uuid) end;
    ok := cid is not null and (public.staff_of_course(cid) or exists (select 1 from courses c where c.id = cid and c.published and c.shared_for_reuse));
  end if;
  if not ok then raise exception 'You can only add your own things, or things whose owner shared them'; end if;
  return new;
end $$;
drop trigger if exists lesson_items_guard on public.lesson_items;
create trigger lesson_items_guard before insert or update on public.lesson_items for each row execute function public.guard_lesson_item();

-- search what I may reuse: my own courses and lectures, and published courses their owners shared
create or replace function public.library_search(p_q text default '') returns jsonb
language sql stable security definer set search_path = public as $$
  with q as (select '%' || lower(trim(coalesce(p_q, ''))) || '%' as t)
  select jsonb_build_object(
    'courses', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'title', c.title, 'mine', public.staff_of_course(c.id), 'owner', p.full_name) order by c.title)
      from courses c left join profiles p on p.id = coalesce(c.tutor_id, c.created_by), q
      where lower(c.title) like q.t and (public.staff_of_course(c.id) or (c.published and c.shared_for_reuse))), '[]'::jsonb),
    'lectures', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'title', l.title, 'course', c.title, 'mine', public.staff_of_course(c.id)) order by c.title, l.position)
      from lessons l join courses c on c.id = l.course_id, q
      where lower(l.title) like q.t and (public.staff_of_course(c.id) or (c.published and c.shared_for_reuse)) limit 40), '[]'::jsonb),
    'exams', coalesce((select jsonb_agg(jsonb_build_object('id', e.id, 'title', e.title) order by e.title) from exams e, q
      where lower(e.title) like q.t and (e.created_by = auth.uid() or public.is_platform_admin())), '[]'::jsonb))
  where auth.uid() is not null and public.studio_role()
$$;

-- ---------- The tutor's front door ----------
create or replace function public.tutor_front(p_username text) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('username', p.username,
    'intro', (select f.path from studio_files f where f.id = t.intro_file and f.published),
    'intro_seconds', (select f.seconds from studio_files f where f.id = t.intro_file and f.published),
    'preview', coalesce((select jsonb_agg(jsonb_build_object('course_id', c.id, 'course', c.title, 'lesson_id', l.id, 'title', l.title, 'takeaways', l.takeaways,
        'files', coalesce((select jsonb_agg(jsonb_build_object('title', f.title, 'path', f.path, 'seconds', f.seconds, 'trim_start', f.trim_start, 'trim_end', f.trim_end)) from studio_files f where f.lesson_id = l.id and f.published and f.kind in ('solo', 'video')), '[]'::jsonb)))
      from courses c join lessons l on l.course_id = c.id and l.free_preview where c.tutor_id = p.id and c.published), '[]'::jsonb))
  from profiles p join tutor_profiles t on t.user_id = p.id where lower(p.username) = lower(coalesce(p_username, '')) and public.tutor_is_open(p.id)
$$;

-- ---------- Who may call what ----------
revoke execute on function public.studio_role(), public.can_view_file(text), public.register_file(text, text, text, bigint, int, text, uuid, int, int), public.set_file_published(uuid, boolean),
  public.attach_file_to_lesson(uuid, uuid), public.delete_file(uuid), public.set_tutor_intro(uuid), public.set_free_preview(uuid, boolean), public.lesson_files(uuid), public.my_files(),
  public.purge_expired_files(), public.save_board(uuid, jsonb), public.lesson_board(uuid), public.class_channel_role(text), public.library_search(text), public.tutor_front(text), public.guard_lesson_item()
  from public, anon, authenticated;
grant execute on function public.studio_role(), public.register_file(text, text, text, bigint, int, text, uuid, int, int), public.set_file_published(uuid, boolean),
  public.attach_file_to_lesson(uuid, uuid), public.delete_file(uuid), public.set_tutor_intro(uuid), public.set_free_preview(uuid, boolean), public.lesson_files(uuid), public.my_files(),
  public.save_board(uuid, jsonb), public.lesson_board(uuid), public.class_channel_role(text), public.library_search(text) to authenticated, service_role;
grant execute on function public.can_view_file(text), public.tutor_front(text) to anon, authenticated, service_role;     -- visitors may see a listed tutor's introduction and free preview
grant execute on function public.purge_expired_files() to service_role;
