-- =====================================================================
-- Askolar 3.4: blocking a person. Run after 20270125120000_askolar_tutor_videos.sql. Safe to run again. Never deletes data.
--  • Anyone logged in can block the writer of a club post, a club reply or a comment in a class. From then on they do not see what that
--    person writes in clubs and under class posts, and get no notification about it. The other person is not told.
--  • What still shows: announcements and events by the school's staff, so that nobody misses a notice; and, for people who look after a
--    club or a class, everything in it, because they must be able to act on it. They hide the post or remove the person instead.
--  • The apps never get the other person's id: a block has an id of its own, and a short name (a student is first name and initial).
-- =====================================================================

create table if not exists public.person_blocks (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references public.profiles on delete cascade default auth.uid(),
  blocked_id uuid not null references public.profiles on delete cascade,
  created_at timestamptz not null default now(),
  unique (user_id, blocked_id),
  check (user_id <> blocked_id)
);
create index if not exists person_blocks_blocked on public.person_blocks (blocked_id);
alter table public.person_blocks enable row level security;
-- no policies: everything goes through the functions below
revoke all on public.person_blocks from public, anon, authenticated;
grant all on public.person_blocks to service_role;

-- Did the person who asks block this one? Tells only about oneself.
create or replace function public.i_blocked(p_user uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from person_blocks b where b.user_id = auth.uid() and b.blocked_id = p_user)
$$;

-- The name kept beside a block. A student is always first name and initial, also inside one school: a class shows no more than that.
create or replace function public.block_name(p_user uuid) returns text
language sql stable security definer set search_path = public as $$
  select case when p.role in ('student', 'pending') then split_part(trim(p.full_name), ' ', 1) || case when position(' ' in trim(p.full_name)) > 0 then ' ' || left(split_part(trim(p.full_name), ' ', 2), 1) || '.' else '' end
    else p.full_name end from profiles p where p.id = p_user
$$;
revoke all on function public.block_name(uuid) from public, anon, authenticated;

create or replace function public.block_author(p_type text, p_id uuid) returns text
language plpgsql security definer set search_path = public as $$
declare who uuid; may int; cls uuid;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  if p_type = 'community_post' then
    select p.author_id, public.community_post_access(p.id) into who, may from community_posts p where p.id = p_id;
  elsif p_type = 'community_comment' then
    -- a reply shows only to people who may read the whole thread, and a hidden one only to its leaders
    select x.author_id, case when public.community_post_access(x.post_id) < 2 or (x.hidden and public.community_post_access(x.post_id) < 3) then 0 else public.community_post_access(x.post_id) end
      into who, may from community_comments x where x.id = p_id;
  elsif p_type = 'post_comment' then
    select x.author_id, p.class_id into who, cls from post_comments x join class_posts p on p.id = x.post_id where x.id = p_id;
    may := case when public.staff_of_class(cls) then 3 when public.is_class_member(cls) then 2 else 0 end;
  else raise exception 'Nobody can be blocked from here'; end if;
  if who is null or coalesce(may, 0) = 0 then raise exception 'That post no longer exists'; end if;
  if who = auth.uid() then raise exception 'You cannot block yourself'; end if;
  if may = 3 then raise exception 'You look after this group. Hide what was written or remove the person instead'; end if;
  if (select count(*) from person_blocks where user_id = auth.uid()) >= 500 then raise exception 'You have blocked too many people. Unblock somebody first'; end if;
  insert into person_blocks (user_id, blocked_id) values (auth.uid(), who) on conflict (user_id, blocked_id) do nothing;
  return public.block_name(who);
end $$;

create or replace function public.my_blocks() returns table (id uuid, name text, since timestamptz)
language sql stable security definer set search_path = public as $$
  select b.id, public.block_name(b.blocked_id), b.created_at from person_blocks b where b.user_id = auth.uid() order by b.created_at desc limit 500
$$;
create or replace function public.unblock_person(p_id uuid) returns void
language sql security definer set search_path = public as $$
  delete from person_blocks where id = p_id and user_id = auth.uid()
$$;

revoke execute on function public.i_blocked(uuid), public.block_author(text, uuid), public.my_blocks(), public.unblock_person(uuid) from public, anon;
grant execute on function public.i_blocked(uuid), public.block_author(text, uuid), public.my_blocks(), public.unblock_person(uuid) to authenticated, service_role;

-- ---------- The feed and the replies, as in 20261221120000_askolar_community.sql, without what a blocked person wrote ----------
create or replace function public.community_feed(p_community uuid default null, p_kinds text[] default null, p_post uuid default null, p_before timestamptz default null, p_limit int default 30)
returns table (id uuid, community_id uuid, club text, slug text, kind text, title text, body text, starts_at timestamptz, ends_at timestamptz, place text, is_public boolean, pinned boolean, locked boolean,
  hidden boolean, created_at timestamptz, edited_at timestamptz, author text, author_staff boolean, mine boolean, likes int, liked boolean, comments int, access int)
language sql stable security definer set search_path = public as $$
  with c as materialized (select k.id, k.name, k.slug, public.community_access(k.id) a from communities k
      where k.status = 'active' and (k.id = p_community or (p_community is null and (p_post is not null or k.school_id = public.my_school() or public.is_community_member(k.id)))))
  select p.id, c.id, c.name, c.slug, p.kind, p.title, p.body, p.starts_at, p.ends_at, p.place, p.is_public, p.pinned, p.locked, p.hidden, p.created_at, p.edited_at,
    display_name(p.author_id), coalesce(u.role in ('teacher', 'admin', 'educator'), false), p.author_id = auth.uid(),
    (select count(*)::int from community_likes l where l.post_id = p.id), exists (select 1 from community_likes l where l.post_id = p.id and l.user_id = auth.uid()),
    case when c.a >= 2 then (select count(*)::int from community_comments x where x.post_id = p.id and not x.hidden
      and (c.a = 3 or not exists (select 1 from person_blocks b where b.user_id = auth.uid() and b.blocked_id = x.author_id))) else 0 end, c.a
  from community_posts p join c on c.id = p.community_id and c.a > 0 left join profiles u on u.id = p.author_id
  where auth.uid() is not null and (p_kinds is null or p.kind = any(p_kinds)) and (p_post is null or p.id = p_post) and (p_before is null or p.created_at < p_before)
    and (c.a >= 2 or p.kind in ('announcement', 'event')) and (not p.hidden or c.a = 3 or p.author_id = auth.uid())
    and (c.a = 3 or (p.kind in ('announcement', 'event') and u.role in ('teacher', 'admin', 'educator'))
      or not exists (select 1 from person_blocks b where b.user_id = auth.uid() and b.blocked_id = p.author_id))
  order by (p_community is not null and p.pinned) desc, p.created_at desc limit least(greatest(coalesce(p_limit, 30), 1), 100)
$$;
create or replace function public.community_thread(p_post uuid)
returns table (id uuid, body text, created_at timestamptz, hidden boolean, author text, author_staff boolean, mine boolean)
language sql stable security definer set search_path = public as $$
  select x.id, x.body, x.created_at, x.hidden, display_name(x.author_id), coalesce(u.role in ('teacher', 'admin', 'educator'), false), x.author_id = auth.uid()
  from community_comments x left join profiles u on u.id = x.author_id
  where x.post_id = p_post and public.community_post_access(p_post) >= 2 and (not x.hidden or x.author_id = auth.uid() or public.community_post_access(p_post) = 3)
    and (public.community_post_access(p_post) = 3 or not exists (select 1 from person_blocks b where b.user_id = auth.uid() and b.blocked_id = x.author_id))
  order by x.created_at limit 500
$$;

-- Comments under a class post: the same rule as in 20261203120000_askolar_schools.sql, and not what a blocked person wrote
drop policy if exists "comments read" on public.post_comments;
create policy "comments read" on public.post_comments for select
  using (exists (select 1 from class_posts p where p.id = post_id and (public.staff_of_class(p.class_id) or (public.is_class_member(p.class_id) and not public.i_blocked(post_comments.author_id)))));

-- ---------- No notification about what a blocked person wrote ----------
create or replace function public.notify_community_post() returns trigger
language plpgsql security definer set search_path = public as $$
declare c communities; staff boolean;
begin
  if new.kind not in ('announcement', 'event') or auth.uid() is null then return new; end if;
  select * into c from communities where id = new.community_id;
  staff := coalesce((select u.role in ('teacher', 'admin', 'educator') from profiles u where u.id = new.author_id), false);
  insert into notifications (user_id, kind, title, body, link)
  select m.user_id, 'community.' || new.kind, left(c.name || ': ' || coalesce(nullif(new.title, ''), new.kind), 200), left(regexp_replace(new.body, '\s+', ' ', 'g'), 1000), '#community/' || c.slug || '/' || new.id
  from community_members m where m.community_id = new.community_id and m.user_id is distinct from new.author_id
    and (staff or not exists (select 1 from person_blocks b where b.user_id = m.user_id and b.blocked_id = new.author_id)) limit 5000;
  return new;
end $$;
create or replace function public.notify_community_comment() returns trigger
language plpgsql security definer set search_path = public as $$
declare p community_posts; c communities;
begin
  if auth.uid() is null then return new; end if;
  select * into p from community_posts where id = new.post_id;
  select * into c from communities where id = p.community_id;
  if p.author_id is distinct from new.author_id and not exists (select 1 from person_blocks b where b.user_id = p.author_id and b.blocked_id = new.author_id) then
    perform notify(p.author_id, 'community.comment', 'New reply in ' || left(c.name, 150), left(new.body, 140), '#community/' || c.slug || '/' || p.id);
  end if;
  return new;
end $$;

notify pgrst, 'reload schema';
