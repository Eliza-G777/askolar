-- =====================================================================
-- Askolar v3, phase 11: the community feed, on the clubs and groups that already exist. Safe to run again.
--
--  • People join a club: at once, by asking its leaders, or only when a leader adds them (join_rule).
--    A school's club is for people of that school. Groups with no school are for students and teachers.
--  • Members write posts and questions and comment; leaders also post announcements and events.
--  • Who reads: members read everything; others of the same school see announcements and events; a visitor sees
--    only the announcements and events a leader made public, never who wrote, joined, liked or commented.
--  • A child's name is shortened for people outside their school (display_name, as everywhere).
--  • Leaders, the school's teachers and the Askolar team can hide a post or comment (the author is told, and it is
--    written in the audit log). Reports about a club's post go to the club's own school.
--  • Phone numbers and email addresses are refused in posts and comments, to keep children safe.
-- Stories (blog_posts) and notices (news) stay as they are; the feed page shows them together with these posts.
-- =====================================================================

alter table public.communities add column if not exists join_rule text not null default 'ask';
do $$ begin
  alter table public.communities add constraint communities_join_rule check (join_rule in ('open', 'ask', 'closed'));
exception when duplicate_object then null; end $$;

-- ---------- What a person may do in a club: 0 nothing, 1 read announcements and events, 2 take part, 3 lead and moderate ----------
create or replace function public.community_access(p_community uuid) returns int
language sql stable security definer set search_path = public as $$
  select coalesce((
    select case
      when public.is_platform_admin() or public.staff_in(c.school_id) then 3
      when c.school_id is not null and c.school_id is distinct from me.school_id then 0   -- a school's club is for its own people
      when m.role = 'leader' then 3
      when m.role = 'member' then 2
      when c.school_id is not null and c.visibility in ('public', 'school') then 1
      when c.school_id is null and c.visibility = 'public' and me.role in ('student', 'teacher', 'educator') then 1
      else 0 end
    from communities c join profiles me on me.id = auth.uid() and me.role <> 'pending'
    left join community_members m on m.community_id = c.id and m.user_id = me.id
    where c.id = p_community), 0)
$$;

-- ---------- Members ----------
create or replace function public.may_join_community(p_community uuid, p_user uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from communities c, profiles p where c.id = p_community and p.id = p_user and (p.role = 'admin'
    or (c.school_id is not null and p.school_id = c.school_id and p.role in ('student', 'teacher'))
    or (c.school_id is null and p.role in ('student', 'teacher', 'educator'))))
$$;
create or replace function public.guard_community_member() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if not public.may_join_community(new.community_id, new.user_id) then raise exception 'This club is only for people of its school'; end if;
  return new;
end $$;
drop trigger if exists community_members_guard on public.community_members;
create trigger community_members_guard before insert on public.community_members for each row execute function public.guard_community_member();

create table if not exists public.community_requests (
  community_id uuid not null references public.communities on delete cascade,
  user_id      uuid not null references public.profiles on delete cascade,
  created_at   timestamptz not null default now(),
  primary key (community_id, user_id)
);
alter table public.community_requests enable row level security;
drop policy if exists "community requests read" on public.community_requests;
create policy "community requests read" on public.community_requests for select using (user_id = auth.uid() or public.community_access(community_id) = 3);
revoke all on public.community_requests from anon, authenticated;   -- changed only through the functions below
grant select on public.community_requests to authenticated;
grant all on public.community_requests to service_role;

-- Whoever makes a club leads it (school admins and the Askolar team make clubs: see "communities create")
create or replace function public.community_first_leader() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is not null and public.may_join_community(new.id, auth.uid()) then
    insert into community_members (community_id, user_id, role) values (new.id, auth.uid(), 'leader') on conflict do nothing;
  end if;
  return new;
end $$;
drop trigger if exists communities_first_leader on public.communities;
create trigger communities_first_leader after insert on public.communities for each row execute function public.community_first_leader();

-- A person who leaves a school also leaves its clubs
create or replace function public.leave_school_communities() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if old.school_id is not null and new.school_id is distinct from old.school_id and new.role <> 'admin' then
    delete from community_members m using communities c where c.id = m.community_id and m.user_id = new.id and c.school_id = old.school_id;
    delete from community_requests r using communities c where c.id = r.community_id and r.user_id = new.id and c.school_id = old.school_id;
  end if;
  return new;
end $$;
drop trigger if exists profiles_leave_communities on public.profiles;
create trigger profiles_leave_communities after update of school_id on public.profiles for each row execute function public.leave_school_communities();

create or replace function public.join_community(p_community uuid) returns text
language plpgsql security definer set search_path = public as $$
declare c communities;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into c from communities where id = p_community and status = 'active';
  if c.id is null or c.visibility = 'members' or not public.may_join_community(p_community, auth.uid()) then raise exception 'This club is only for people of its school'; end if;
  if public.is_community_member(p_community) then return 'member'; end if;
  if c.join_rule = 'open' then
    insert into community_members (community_id, user_id) values (p_community, auth.uid()) on conflict do nothing;
    delete from community_requests where community_id = p_community and user_id = auth.uid();
    return 'member';
  elsif c.join_rule = 'ask' then
    insert into community_requests (community_id, user_id) values (p_community, auth.uid()) on conflict do nothing;
    if found then
      perform notify(m.user_id, 'community.request', 'Someone asked to join ' || left(c.name, 120), display_name(auth.uid()), '#community/' || c.slug)
        from community_members m where m.community_id = c.id and m.role = 'leader';
    end if;
    return 'asked';
  end if;
  raise exception 'Only the club''s leaders can add people';
end $$;

create or replace function public.leave_community(p_community uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  if exists (select 1 from community_members where community_id = p_community and user_id = auth.uid() and role = 'leader')
     and not exists (select 1 from community_members where community_id = p_community and user_id <> auth.uid() and role = 'leader') then
    raise exception 'A club needs a leader. Make someone else a leader first.';
  end if;
  delete from community_members where community_id = p_community and user_id = auth.uid();
  delete from community_requests where community_id = p_community and user_id = auth.uid();
end $$;

-- Leaders: accept or decline a request, remove a member, make or unmake a leader
create or replace function public.set_community_member(p_community uuid, p_user uuid, p_action text) returns void
language plpgsql security definer set search_path = public as $$
declare c communities;
begin
  if public.community_access(p_community) < 3 then raise exception 'Only the club''s leaders can do this'; end if;
  select * into c from communities where id = p_community;
  if p_action in ('accept', 'decline') then
    delete from community_requests where community_id = p_community and user_id = p_user;
    if not found then raise exception 'That request is no longer open'; end if;
    if p_action = 'accept' then
      insert into community_members (community_id, user_id) values (p_community, p_user) on conflict do nothing;
      perform notify(p_user, 'community.joined', 'You are now a member of ' || left(c.name, 150), '', '#community/' || c.slug);
    end if;
  elsif p_action in ('leader', 'member', 'remove') then
    if not exists (select 1 from community_members where community_id = p_community and user_id = p_user) then raise exception 'That person is not a member'; end if;
    if p_action <> 'leader' and exists (select 1 from community_members where community_id = p_community and user_id = p_user and role = 'leader')
       and not exists (select 1 from community_members where community_id = p_community and user_id <> p_user and role = 'leader') then
      raise exception 'A club needs a leader. Make someone else a leader first.';
    end if;
    if p_action = 'remove' then delete from community_members where community_id = p_community and user_id = p_user;
    else update community_members set role = p_action where community_id = p_community and user_id = p_user; end if;
  else raise exception 'Unknown action'; end if;
  perform audit('community.' || p_action, 'community', p_community::text, jsonb_build_object('user_id', p_user, 'name', c.name), c.school_id);
end $$;

-- The people of a club, for its leaders only (everyone else sees a number)
create or replace function public.community_people(p_community uuid)
returns table (user_id uuid, name text, grade text, account text, role text, asked boolean, since timestamptz)
language sql stable security definer set search_path = public as $$
  select p.id, display_name(p.id), p.grade, p.role, m.role, false, m.joined_at from community_members m join profiles p on p.id = m.user_id
   where m.community_id = p_community and public.community_access(p_community) = 3
  union all
  select p.id, display_name(p.id), p.grade, p.role, '', true, r.created_at from community_requests r join profiles p on p.id = r.user_id
   where r.community_id = p_community and public.community_access(p_community) = 3
  order by 6 desc, 5, 2
$$;

-- A school's admins already make and delete its clubs; they can edit them too. Nobody moves a club to another school.
drop policy if exists "communities school admin update" on public.communities;
create policy "communities school admin update" on public.communities for update to authenticated
  using (public.has_school_role(school_id, array['school_admin'])) with check (public.has_school_role(school_id, array['school_admin']));
create or replace function public.guard_community_school() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is not null and not public.is_platform_admin() then new.school_id := old.school_id; end if;
  return new;
end $$;
drop trigger if exists communities_school_guard on public.communities;
create trigger communities_school_guard before update on public.communities for each row execute function public.guard_community_school();

-- What the club's page and the list need to know about me and the club
create or replace function public.community_status(p_ids uuid[] default null)
returns table (id uuid, members int, access int, role text, asked boolean, can_join boolean)
language sql stable security definer set search_path = public as $$
  select c.id, (select count(*)::int from community_members m where m.community_id = c.id), public.community_access(c.id),
    (select m.role from community_members m where m.community_id = c.id and m.user_id = auth.uid()),
    exists (select 1 from community_requests r where r.community_id = c.id and r.user_id = auth.uid()),
    auth.uid() is not null and c.join_rule <> 'closed' and c.visibility <> 'members' and public.may_join_community(c.id, auth.uid())
  from communities c where c.status = 'active' and (p_ids is null or c.id = any(p_ids)) and (c.visibility = 'public' or public.community_access(c.id) > 0)
$$;

-- ---------- Posts, comments and likes ----------
create table if not exists public.community_posts (
  id           uuid primary key default gen_random_uuid(),
  community_id uuid not null references public.communities on delete cascade,
  author_id    uuid references public.profiles on delete cascade default auth.uid(),
  kind         text not null default 'post' check (kind in ('post', 'question', 'announcement', 'event')),
  title        text not null default '' check (length(title) <= 140),
  body         text not null default '' check (length(body) <= 5000),
  starts_at    timestamptz,
  ends_at      timestamptz,
  place        text not null default '' check (length(place) <= 120),
  is_public    boolean not null default false,          -- announcements and events only: visitors may read it
  pinned       boolean not null default false,
  locked       boolean not null default false,          -- no more comments
  hidden       boolean not null default false,
  created_at   timestamptz not null default now(),
  edited_at    timestamptz,
  constraint community_posts_text check (length(trim(title)) + length(trim(body)) > 0),
  constraint community_posts_event check ((kind = 'event') = (starts_at is not null) and (ends_at is null or ends_at >= starts_at)),
  constraint community_posts_public check (not is_public or kind in ('announcement', 'event'))
);
create index if not exists community_posts_list on public.community_posts (community_id, created_at desc);
create index if not exists community_posts_events on public.community_posts (starts_at) where kind = 'event';
create table if not exists public.community_comments (
  id         uuid primary key default gen_random_uuid(),
  post_id    uuid not null references public.community_posts on delete cascade,
  author_id  uuid references public.profiles on delete cascade default auth.uid(),
  body       text not null check (length(trim(body)) between 1 and 2000),
  hidden     boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists community_comments_post on public.community_comments (post_id, created_at);
create table if not exists public.community_likes (       -- for an event it means "I am going"
  post_id    uuid not null references public.community_posts on delete cascade,
  user_id    uuid not null references public.profiles on delete cascade default auth.uid(),
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);

-- Ethiopian phone numbers and email addresses
create or replace function public.has_contact_details(p text) returns boolean
language sql immutable as $$
  select coalesce(p, '') ~* '[a-z0-9._%+-]+@[a-z0-9-]+\.[a-z]{2,}' or coalesce(p, '') ~ '(\+?251|(^|[^0-9.])0)[ .-]?[79]([ .-]?[0-9]){8}([^0-9]|$)'
$$;

create or replace function public.guard_community_post() returns trigger
language plpgsql security definer set search_path = public as $$
declare a int := public.community_access(new.community_id);
begin
  if auth.uid() is null then return new; end if;   -- the server (for example the demo loader)
  if tg_op = 'INSERT' then
    if has_contact_details(new.title || ' ' || new.body || ' ' || new.place) then raise exception 'Please do not share phone numbers or email addresses here'; end if;
    new.author_id := auth.uid(); new.created_at := now(); new.edited_at := null; new.hidden := false; new.locked := false;
    if a < 2 then raise exception 'Join the club to post in it'; end if;
    if a < 3 and new.kind in ('announcement', 'event') then raise exception 'Only the club''s leaders can post announcements and events'; end if;
    if a < 3 then new.pinned := false; new.is_public := false; end if;
    if (select count(*) from community_posts where author_id = auth.uid() and created_at > now() - interval '1 hour') >= 20 then
      raise exception 'You have posted many times in the last hour. Please wait a little.';
    end if;
    return new;
  end if;
  new.id := old.id; new.community_id := old.community_id; new.author_id := old.author_id; new.created_at := old.created_at; new.kind := old.kind; new.edited_at := old.edited_at;
  if coalesce(current_setting('askolar.moderate', true), '') <> '1' then new.hidden := old.hidden; end if;   -- only through moderate_community, which records it
  if a < 3 then new.pinned := old.pinned; new.locked := old.locked; new.is_public := old.is_public; end if;
  if old.author_id is distinct from auth.uid() then   -- a leader may pin, lock and publish, but not rewrite someone's words
    new.title := old.title; new.body := old.body; new.starts_at := old.starts_at; new.ends_at := old.ends_at; new.place := old.place;
  elsif (new.title, new.body, new.place) is distinct from (old.title, old.body, old.place) then
    if has_contact_details(new.title || ' ' || new.body || ' ' || new.place) then raise exception 'Please do not share phone numbers or email addresses here'; end if;
    new.edited_at := now();
  end if;
  return new;
end $$;
drop trigger if exists community_posts_guard on public.community_posts;
create trigger community_posts_guard before insert or update on public.community_posts for each row execute function public.guard_community_post();

create or replace function public.guard_community_comment() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then return new; end if;
  if has_contact_details(new.body) then raise exception 'Please do not share phone numbers or email addresses here'; end if;
  new.author_id := auth.uid(); new.created_at := now(); new.hidden := false;
  if (select count(*) from community_comments where author_id = auth.uid() and created_at > now() - interval '1 hour') >= 60 then
    raise exception 'You have commented many times in the last hour. Please wait a little.';
  end if;
  return new;
end $$;
drop trigger if exists community_comments_guard on public.community_comments;
create trigger community_comments_guard before insert on public.community_comments for each row execute function public.guard_community_comment();

-- What this person may do with one post: 0 nothing, 1 read it, 2 read the replies and answer, 3 moderate
create or replace function public.community_post_access(p_post uuid) returns int
language sql stable security definer set search_path = public as $$
  select coalesce((select case when x.a = 3 then 3 when p.hidden then case when p.author_id = auth.uid() and x.a > 0 then 1 else 0 end
      when x.a = 2 then 2 when x.a = 1 and p.kind in ('announcement', 'event') then 1 else 0 end
    from community_posts p, lateral (select public.community_access(p.community_id) a) x where p.id = p_post), 0)
$$;

alter table public.community_posts    enable row level security;
alter table public.community_comments enable row level security;
alter table public.community_likes    enable row level security;
drop policy if exists "community posts read" on public.community_posts;
create policy "community posts read" on public.community_posts for select to authenticated
  using (public.community_access(community_id) = 3 or (not hidden and public.community_access(community_id) = 2)
    or (not hidden and kind in ('announcement', 'event') and public.community_access(community_id) = 1) or (author_id = auth.uid() and public.community_access(community_id) > 0));
drop policy if exists "community posts add" on public.community_posts;
create policy "community posts add" on public.community_posts for insert to authenticated
  with check (author_id = auth.uid() and public.community_access(community_id) >= 2 and exists (select 1 from communities c where c.id = community_id and c.status = 'active'));
drop policy if exists "community posts change" on public.community_posts;
create policy "community posts change" on public.community_posts for update to authenticated
  using ((author_id = auth.uid() and not hidden and public.community_access(community_id) >= 2) or public.community_access(community_id) = 3)
  with check ((author_id = auth.uid() and public.community_access(community_id) >= 2) or public.community_access(community_id) = 3);
drop policy if exists "community posts remove" on public.community_posts;
create policy "community posts remove" on public.community_posts for delete to authenticated using (author_id = auth.uid() or public.community_access(community_id) = 3);

drop policy if exists "community comments read" on public.community_comments;
create policy "community comments read" on public.community_comments for select to authenticated
  using (public.community_post_access(post_id) = 3 or (public.community_post_access(post_id) = 2 and (not hidden or author_id = auth.uid())));
drop policy if exists "community comments add" on public.community_comments;
create policy "community comments add" on public.community_comments for insert to authenticated
  with check (author_id = auth.uid() and public.community_post_access(post_id) >= 2
    and exists (select 1 from community_posts p join communities c on c.id = p.community_id where p.id = post_id and not p.hidden and c.status = 'active' and (not p.locked or public.community_access(c.id) = 3)));
drop policy if exists "community comments remove" on public.community_comments;
create policy "community comments remove" on public.community_comments for delete to authenticated using (author_id = auth.uid() or public.community_post_access(post_id) = 3);

drop policy if exists "community likes own" on public.community_likes;
create policy "community likes own" on public.community_likes for select to authenticated using (user_id = auth.uid());
drop policy if exists "community likes add" on public.community_likes;
create policy "community likes add" on public.community_likes for insert to authenticated with check (user_id = auth.uid() and public.community_post_access(post_id) >= 1);
drop policy if exists "community likes remove" on public.community_likes;
create policy "community likes remove" on public.community_likes for delete to authenticated using (user_id = auth.uid());

revoke all on public.community_posts, public.community_comments, public.community_likes from anon, authenticated;
grant select, insert, update, delete on public.community_posts to authenticated;
grant select, insert, delete on public.community_comments, public.community_likes to authenticated;
grant all on public.community_posts, public.community_comments, public.community_likes to service_role;

-- ---------- Reading the feed ----------
-- Without p_community: my school's clubs and the clubs I am in. The database decides what each person gets.
create or replace function public.community_feed(p_community uuid default null, p_kinds text[] default null, p_post uuid default null, p_before timestamptz default null, p_limit int default 30)
returns table (id uuid, community_id uuid, club text, slug text, kind text, title text, body text, starts_at timestamptz, ends_at timestamptz, place text, is_public boolean, pinned boolean, locked boolean,
  hidden boolean, created_at timestamptz, edited_at timestamptz, author text, author_staff boolean, mine boolean, likes int, liked boolean, comments int, access int)
language sql stable security definer set search_path = public as $$
  with c as materialized (select k.id, k.name, k.slug, public.community_access(k.id) a from communities k
      where k.status = 'active' and (k.id = p_community or (p_community is null and (p_post is not null or k.school_id = public.my_school() or public.is_community_member(k.id)))))
  select p.id, c.id, c.name, c.slug, p.kind, p.title, p.body, p.starts_at, p.ends_at, p.place, p.is_public, p.pinned, p.locked, p.hidden, p.created_at, p.edited_at,
    display_name(p.author_id), coalesce(u.role in ('teacher', 'admin', 'educator'), false), p.author_id = auth.uid(),
    (select count(*)::int from community_likes l where l.post_id = p.id), exists (select 1 from community_likes l where l.post_id = p.id and l.user_id = auth.uid()),
    case when c.a >= 2 then (select count(*)::int from community_comments x where x.post_id = p.id and not x.hidden) else 0 end, c.a
  from community_posts p join c on c.id = p.community_id and c.a > 0 left join profiles u on u.id = p.author_id
  where auth.uid() is not null and (p_kinds is null or p.kind = any(p_kinds)) and (p_post is null or p.id = p_post) and (p_before is null or p.created_at < p_before)
    and (c.a >= 2 or p.kind in ('announcement', 'event')) and (not p.hidden or c.a = 3 or p.author_id = auth.uid())
  order by (p_community is not null and p.pinned) desc, p.created_at desc limit least(greatest(coalesce(p_limit, 30), 1), 100)
$$;
create or replace function public.community_thread(p_post uuid)
returns table (id uuid, body text, created_at timestamptz, hidden boolean, author text, author_staff boolean, mine boolean)
language sql stable security definer set search_path = public as $$
  select x.id, x.body, x.created_at, x.hidden, display_name(x.author_id), coalesce(u.role in ('teacher', 'admin', 'educator'), false), x.author_id = auth.uid()
  from community_comments x left join profiles u on u.id = x.author_id
  where x.post_id = p_post and public.community_post_access(p_post) >= 2 and (not x.hidden or x.author_id = auth.uid() or public.community_post_access(p_post) = 3)
  order by x.created_at limit 500
$$;
-- For anyone, logged in or not: what a public club chose to show. No names, no numbers of people.
create or replace function public.community_public(p_community uuid)
returns table (id uuid, kind text, title text, body text, starts_at timestamptz, ends_at timestamptz, place text, created_at timestamptz)
language sql stable security definer set search_path = public as $$
  select p.id, p.kind, p.title, p.body, p.starts_at, p.ends_at, p.place, p.created_at from community_posts p join communities c on c.id = p.community_id
  where c.id = p_community and c.status = 'active' and c.visibility = 'public' and p.is_public and not p.hidden
  order by p.created_at desc limit 20
$$;

-- ---------- Moderation ----------
create or replace function public.moderate_community(p_type text, p_id uuid, p_hidden boolean, p_reason text default '') returns void
language plpgsql security definer set search_path = public as $$
declare p community_posts; x community_comments; c communities; who uuid;
begin
  if p_type = 'community_comment' then select * into x from community_comments where id = p_id; end if;
  select * into p from community_posts where id = case p_type when 'community_comment' then x.post_id when 'community_post' then p_id end;
  if p.id is null or public.community_access(p.community_id) < 3 then raise exception 'Only the club''s leaders and the school''s teachers can do this'; end if;
  select * into c from communities where id = p.community_id;
  who := case p_type when 'community_comment' then x.author_id else p.author_id end;
  if p_type = 'community_comment' then update community_comments set hidden = p_hidden where id = p_id;
  else
    perform set_config('askolar.moderate', '1', true);
    update community_posts set hidden = p_hidden where id = p_id;
    perform set_config('askolar.moderate', '', true);
  end if;
  perform audit(case when p_hidden then 'community.hide' else 'community.show' end, p_type, p_id::text, jsonb_build_object('owner', who, 'reason', left(coalesce(p_reason, ''), 300)), c.school_id);
  if p_hidden and who is distinct from auth.uid() then
    perform notify(who, 'community.hidden', 'Something you wrote in ' || left(c.name, 120) || ' was hidden', left(coalesce(nullif(trim(p_reason), ''), 'Talk to a club leader or a teacher if you have a question.'), 500), '#community/' || c.slug);
  end if;
end $$;

alter table public.reports drop constraint if exists reports_target_type_check;
alter table public.reports add constraint reports_target_type_check
  check (target_type in ('blog_post','blog_comment','class_post','post_comment','profile','lab_report','project','tutor_profile','tutor_message','tutor_request','community_post','community_comment','other'));
-- A report about a club goes to the club's school, wherever the person who reports is; and only about something they can see
create or replace function public.route_community_report() returns trigger
language plpgsql security definer set search_path = public as $$
declare pid uuid;
begin
  if new.target_type not in ('community_post', 'community_comment') then return new; end if;
  begin pid := new.target_id::uuid; exception when others then raise exception 'That post no longer exists'; end;
  if new.target_type = 'community_comment' then select post_id into pid from community_comments where id = pid; end if;
  if pid is null or public.community_post_access(pid) = 0 then raise exception 'That post no longer exists'; end if;
  select c.school_id, '#community/' || c.slug || '/' || p.id into new.school_id, new.target_link from community_posts p join communities c on c.id = p.community_id where p.id = pid;
  return new;
end $$;
drop trigger if exists reports_community on public.reports;
create trigger reports_community before insert on public.reports for each row execute function public.route_community_report();

-- ---------- Notifications ----------
create or replace function public.notify_community_post() returns trigger
language plpgsql security definer set search_path = public as $$
declare c communities;
begin
  if new.kind not in ('announcement', 'event') or auth.uid() is null then return new; end if;
  select * into c from communities where id = new.community_id;
  insert into notifications (user_id, kind, title, body, link)
  select m.user_id, 'community.' || new.kind, left(c.name || ': ' || coalesce(nullif(new.title, ''), new.kind), 200), left(regexp_replace(new.body, '\s+', ' ', 'g'), 1000), '#community/' || c.slug || '/' || new.id
  from community_members m where m.community_id = new.community_id and m.user_id is distinct from new.author_id limit 5000;
  return new;
end $$;
drop trigger if exists community_posts_notify on public.community_posts;
create trigger community_posts_notify after insert on public.community_posts for each row execute function public.notify_community_post();
create or replace function public.notify_community_comment() returns trigger
language plpgsql security definer set search_path = public as $$
declare p community_posts; c communities;
begin
  if auth.uid() is null then return new; end if;
  select * into p from community_posts where id = new.post_id;
  select * into c from communities where id = p.community_id;
  if p.author_id is distinct from new.author_id then
    perform notify(p.author_id, 'community.comment', 'New reply in ' || left(c.name, 150), left(new.body, 140), '#community/' || c.slug || '/' || p.id);
  end if;
  return new;
end $$;
drop trigger if exists community_comments_notify on public.community_comments;
create trigger community_comments_notify after insert on public.community_comments for each row execute function public.notify_community_comment();

-- ---------- Permissions ----------
revoke execute on function public.join_community(uuid), public.leave_community(uuid), public.set_community_member(uuid, uuid, text), public.community_people(uuid),
  public.community_feed(uuid, text[], uuid, timestamptz, int), public.community_thread(uuid), public.moderate_community(text, uuid, boolean, text) from public, anon;
grant execute on function public.join_community(uuid), public.leave_community(uuid), public.set_community_member(uuid, uuid, text), public.community_people(uuid),
  public.community_feed(uuid, text[], uuid, timestamptz, int), public.community_thread(uuid), public.moderate_community(text, uuid, boolean, text) to authenticated, service_role;
grant execute on function public.community_status(uuid[]), public.community_public(uuid), public.community_access(uuid), public.community_post_access(uuid) to anon, authenticated, service_role;
revoke execute on function public.may_join_community(uuid, uuid), public.guard_community_school(), public.guard_community_member(), public.community_first_leader(), public.leave_school_communities(), public.guard_community_post(),
  public.guard_community_comment(), public.route_community_report(), public.notify_community_post(), public.notify_community_comment() from public, anon, authenticated;

-- ---------- Live updates (see 20261216120000_askolar_live.sql) ----------
do $$
declare t text; pub record;
begin
  select * into pub from pg_publication where pubname = 'supabase_realtime';
  if not found or pub.puballtables then return; end if;
  foreach t in array array['community_posts', 'community_comments'] loop
    if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;
notify pgrst, 'reload schema';
