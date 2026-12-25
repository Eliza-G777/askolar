-- =====================================================================
-- BranaSpace migration 2: the shared foundation (Phase 1)
--
-- Adds the pieces every BranaSpace product builds on:
--   schools and memberships (Dangila General Secondary School is school 1),
--   guardians, communities (the Brana STEM Club is community 1),
--   in-app notifications, user reports for moderation, an append-only audit log,
--   product switches, and privacy-aware public names for children.
--
-- It only adds tables, columns, functions and rules. No existing row is removed,
-- and every existing account keeps its role. Safe to run again.
-- =====================================================================

-- ---------- Fixed ids of the first school and the first community ----------
create or replace function public.default_school() returns uuid
language sql immutable as $$ select 'a0000000-0000-4000-8000-000000000001'::uuid $$;
create or replace function public.default_community() returns uuid
language sql immutable as $$ select 'b0000000-0000-4000-8000-000000000001'::uuid $$;

-- Keeps updated_at current on tables that have it
create or replace function public.touch_updated_at() returns trigger
language plpgsql as $$ begin new.updated_at := now(); return new; end $$;

-- ---------- Roles: parent and tutor (used by Brana Tutors from Phase 3) ----------
alter table public.profiles drop constraint if exists profiles_role_check;
alter table public.profiles add constraint profiles_role_check
  check (role in ('student','teacher','admin','pending','parent','tutor'));

-- Age band, set by the school or a guardian. Empty = unknown: students are then treated as children.
alter table public.profiles add column if not exists age_band text;
do $$ begin
  alter table public.profiles add constraint profiles_age_band check (age_band is null or age_band in ('under13','13to17','adult'));
exception when duplicate_object then null; end $$;

-- ---------- Schools ----------
create table if not exists public.schools (
  id          uuid primary key default gen_random_uuid(),
  slug        text not null unique check (slug ~ '^[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$'),
  name        text not null check (length(trim(name)) between 2 and 120),
  name_am     text not null default '' check (length(name_am) <= 120),
  city        text not null default '' check (length(city) <= 80),
  region      text not null default '' check (length(region) <= 80),
  about       text not null default '' check (length(about) <= 4000),
  logo        text not null default '' check (length(logo) <= 300000 and (logo = '' or logo ~ '^https://' or logo ~ '^data:image/(png|jpeg|webp);base64,')),
  status      text not null default 'active' check (status in ('pending','active','suspended')),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
drop trigger if exists schools_touch on public.schools;
create trigger schools_touch before update on public.schools for each row execute function public.touch_updated_at();

insert into public.schools (id, slug, name, name_am, city, region, about) values
  (public.default_school(), 'dangila-gss', 'Dangila General Secondary School', 'ዳንግላ አጠቃላይ ሁለተኛ ደረጃ ትምህርት ቤት',
   'Dangila', 'Amhara', 'The first school on BranaSpace and home of the Brana STEM Club.')
on conflict (id) do nothing;

-- ---------- Memberships: one row per role a person holds (platform-wide or in one school) ----------
create table if not exists public.memberships (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.profiles on delete cascade,
  school_id   uuid references public.schools on delete cascade,
  role        text not null check (role in ('platform_admin','tutor','parent','school_admin','teacher','student')),
  status      text not null default 'active' check (status in ('pending','active','suspended','ended')),
  source      text not null default 'manual' check (source in ('manual','role')),  -- 'role' rows follow profiles.role automatically
  created_by  uuid references public.profiles on delete set null default auth.uid(),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  constraint memberships_scope check ((school_id is null) = (role in ('platform_admin','tutor','parent')))
);
create unique index if not exists memberships_one on public.memberships (user_id, coalesce(school_id, '00000000-0000-0000-0000-000000000000'::uuid), role);
create index if not exists memberships_school on public.memberships (school_id, role) where status = 'active';
drop trigger if exists memberships_touch on public.memberships;
create trigger memberships_touch before update on public.memberships for each row execute function public.touch_updated_at();

-- Keep each person's memberships in step with profiles.role, so existing code and rules keep working
create or replace function public.sync_role_memberships(p_user uuid) returns void
language plpgsql security definer set search_path = public as $$
declare r text;
begin
  select role into r from profiles where id = p_user;
  delete from memberships where user_id = p_user and source = 'role';
  if r is null or r = 'pending' then return; end if;
  insert into memberships (user_id, school_id, role, source, created_by)
  select p_user, x.school_id, x.role, 'role', null
  from (values
    ('admin',   null::uuid,               'platform_admin'),
    ('admin',   public.default_school(),  'school_admin'),
    ('teacher', public.default_school(),  'teacher'),
    ('student', public.default_school(),  'student'),
    ('parent',  null::uuid,               'parent'),
    ('tutor',   null::uuid,               'tutor')
  ) as x(profile_role, school_id, role)
  where x.profile_role = r
  on conflict do nothing;   -- a manual membership with the same role is kept as it is
end $$;
revoke execute on function public.sync_role_memberships(uuid) from public, anon, authenticated;

create or replace function public.profiles_role_sync() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' or new.role is distinct from old.role then perform public.sync_role_memberships(new.id); end if;
  return new;
end $$;
drop trigger if exists profiles_role_sync on public.profiles;
create trigger profiles_role_sync after insert or update of role on public.profiles
  for each row execute function public.profiles_role_sync();

-- Everyone who already has an account gets their memberships now
do $$ declare p record; begin
  for p in select id from public.profiles loop perform public.sync_role_memberships(p.id); end loop;
end $$;

-- ---------- Guardians (parents link to a student's account; the linking steps arrive with Brana Tutors) ----------
create table if not exists public.guardianships (
  id           uuid primary key default gen_random_uuid(),
  guardian_id  uuid not null references public.profiles on delete cascade,
  student_id   uuid not null references public.profiles on delete cascade,
  relation     text not null default 'parent' check (relation in ('parent','guardian','other')),
  status       text not null default 'pending' check (status in ('pending','active','revoked')),
  approved_by  uuid references public.profiles on delete set null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  unique (guardian_id, student_id),
  check (guardian_id <> student_id)
);
create index if not exists guardianships_student on public.guardianships (student_id) where status = 'active';
drop trigger if exists guardianships_touch on public.guardianships;
create trigger guardianships_touch before update on public.guardianships for each row execute function public.touch_updated_at();

-- ---------- Communities (clubs and groups; the Brana STEM Club is community 1) ----------
create table if not exists public.communities (
  id          uuid primary key default gen_random_uuid(),
  slug        text not null unique check (slug ~ '^[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$'),
  name        text not null check (length(trim(name)) between 2 and 120),
  name_am     text not null default '' check (length(name_am) <= 120),
  kind        text not null default 'club' check (kind in ('club','group')),
  school_id   uuid references public.schools on delete cascade,
  description text not null default '' check (length(description) <= 2000),
  visibility  text not null default 'public' check (visibility in ('public','school','members')),
  status      text not null default 'active' check (status in ('active','archived')),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
drop trigger if exists communities_touch on public.communities;
create trigger communities_touch before update on public.communities for each row execute function public.touch_updated_at();
create table if not exists public.community_members (
  community_id uuid not null references public.communities on delete cascade,
  user_id      uuid not null references public.profiles on delete cascade,
  role         text not null default 'member' check (role in ('leader','member')),
  joined_at    timestamptz not null default now(),
  primary key (community_id, user_id)
);
create index if not exists community_members_user on public.community_members (user_id);

insert into public.communities (id, slug, name, name_am, kind, school_id, description, visibility) values
  (public.default_community(), 'brana-stem-club', 'Brana STEM Club', 'ብራና STEM ክበብ', 'club', public.default_school(),
   'The STEM Club of Dangila General Secondary School. We learn science, technology, engineering and mathematics by doing.', 'public')
on conflict (id) do nothing;
-- the site's admins lead the club
insert into public.community_members (community_id, user_id, role)
select public.default_community(), id, 'leader' from public.profiles where role = 'admin'
on conflict do nothing;

-- ---------- Access helpers used by every rule below (and by later phases) ----------
create or replace function public.is_platform_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and (
    coalesce((select role = 'admin' from profiles where id = auth.uid()), false)
    or exists (select 1 from memberships where user_id = auth.uid() and role = 'platform_admin' and status = 'active'))
$$;
create or replace function public.has_school_role(p_school uuid, p_roles text[]) returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and p_school is not null and (public.is_platform_admin() or exists (
    select 1 from memberships where user_id = auth.uid() and school_id = p_school and status = 'active' and role = any(p_roles)))
$$;
create or replace function public.my_school_ids() returns setof uuid
language sql stable security definer set search_path = public as $$
  select school_id from memberships where user_id = auth.uid() and status = 'active' and school_id is not null
$$;
create or replace function public.is_guardian_of(p_student uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from guardianships where guardian_id = auth.uid() and student_id = p_student and status = 'active')
$$;
create or replace function public.is_community_leader(p_community uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select public.is_platform_admin() or exists (select 1 from community_members where community_id = p_community and user_id = auth.uid() and role = 'leader')
$$;
create or replace function public.is_community_member(p_community uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from community_members where community_id = p_community and user_id = auth.uid())
$$;
-- A child until the school or a guardian says otherwise. Staff, parents and tutors are adults.
create or replace function public.is_minor(p_user uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select case when age_band is not null then age_band <> 'adult' else role in ('student','pending') end
                   from profiles where id = p_user), true)
$$;
-- The name other people see. A child's full name is shown only to themselves, their school, their guardians
-- and staff; everyone else (visitors, other schools) sees the first name and an initial, e.g. "Abebe K."
create or replace function public.display_name(p_user uuid) returns text
language sql stable security definer set search_path = public as $$
  select case
    when p.id = auth.uid() or public.is_staff() or public.is_platform_admin() or not public.is_minor(p.id)
      or public.is_guardian_of(p.id)
      or exists (select 1 from memberships a join memberships b on a.school_id = b.school_id
                 where a.user_id = auth.uid() and b.user_id = p.id and a.status = 'active' and b.status = 'active')
    then p.full_name
    else trim(split_part(trim(p.full_name), ' ', 1) ||
         case when split_part(trim(p.full_name), ' ', 2) <> '' then ' ' || left(split_part(trim(p.full_name), ' ', 2), 1) || '.' else '' end)
  end
  from profiles p where p.id = p_user
$$;

-- ---------- Schools, memberships, guardians and communities: who may see and change what ----------
alter table public.schools           enable row level security;
alter table public.memberships       enable row level security;
alter table public.guardianships     enable row level security;
alter table public.communities       enable row level security;
alter table public.community_members enable row level security;

drop policy if exists "schools read" on public.schools;
create policy "schools read" on public.schools for select
  using (status = 'active' or public.has_school_role(id, array['school_admin']));
drop policy if exists "schools admin update" on public.schools;
create policy "schools admin update" on public.schools for update
  using (public.has_school_role(id, array['school_admin'])) with check (public.has_school_role(id, array['school_admin']));
drop policy if exists "schools platform insert" on public.schools;
create policy "schools platform insert" on public.schools for insert with check (public.is_platform_admin());
drop policy if exists "schools platform delete" on public.schools;
create policy "schools platform delete" on public.schools for delete using (public.is_platform_admin());
-- only a platform admin can change a school's status or address (slug)
create or replace function public.guard_school() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if (new.status is distinct from old.status or new.slug is distinct from old.slug)
     and not public.is_platform_admin() and coalesce(auth.jwt()->>'role', '') <> 'service_role' then
    raise exception 'Only a platform admin can change a school''s status or address';
  end if;
  return new;
end $$;
drop trigger if exists schools_guard on public.schools;
create trigger schools_guard before update on public.schools for each row execute function public.guard_school();

drop policy if exists "memberships read" on public.memberships;
create policy "memberships read" on public.memberships for select
  using (user_id = auth.uid() or public.has_school_role(school_id, array['school_admin']) or public.is_platform_admin());
drop policy if exists "memberships platform" on public.memberships;
create policy "memberships platform" on public.memberships for all
  using (public.is_platform_admin()) with check (public.is_platform_admin());

drop policy if exists "guardianships read" on public.guardianships;
create policy "guardianships read" on public.guardianships for select
  using (guardian_id = auth.uid() or student_id = auth.uid() or public.is_platform_admin()
         or exists (select 1 from memberships m where m.user_id = guardianships.student_id and m.status = 'active'
                    and public.has_school_role(m.school_id, array['school_admin'])));
drop policy if exists "guardianships platform" on public.guardianships;
create policy "guardianships platform" on public.guardianships for all
  using (public.is_platform_admin()) with check (public.is_platform_admin());

drop policy if exists "communities read" on public.communities;
create policy "communities read" on public.communities for select
  using ((status = 'active' and visibility = 'public')
         or (visibility = 'school' and school_id in (select public.my_school_ids()))
         or public.is_community_member(id) or public.has_school_role(school_id, array['school_admin']) or public.is_platform_admin());
drop policy if exists "communities leader update" on public.communities;
create policy "communities leader update" on public.communities for update
  using (public.is_community_leader(id)) with check (public.is_community_leader(id));
drop policy if exists "communities create" on public.communities;
create policy "communities create" on public.communities for insert
  with check (public.is_platform_admin() or public.has_school_role(school_id, array['school_admin']));
drop policy if exists "communities delete" on public.communities;
create policy "communities delete" on public.communities for delete
  using (public.is_platform_admin() or public.has_school_role(school_id, array['school_admin']));

drop policy if exists "community members read" on public.community_members;
create policy "community members read" on public.community_members for select
  using (user_id = auth.uid() or public.is_community_leader(community_id)
         or exists (select 1 from communities c where c.id = community_id and public.has_school_role(c.school_id, array['school_admin','teacher'])));
drop policy if exists "community members leaders" on public.community_members;
create policy "community members leaders" on public.community_members for all
  using (public.is_community_leader(community_id)) with check (public.is_community_leader(community_id));

-- ---------- School-owned content gets a school (everything that exists today belongs to school 1) ----------
alter table public.classes    add column if not exists school_id uuid references public.schools on delete set null default public.default_school();
alter table public.courses    add column if not exists school_id uuid references public.schools on delete set null default public.default_school();
alter table public.exams      add column if not exists school_id uuid references public.schools on delete set null default public.default_school();
alter table public.news       add column if not exists school_id uuid references public.schools on delete set null default public.default_school();
alter table public.challenges add column if not exists school_id uuid references public.schools on delete set null default public.default_school();
update public.classes    set school_id = public.default_school() where school_id is null;
update public.courses    set school_id = public.default_school() where school_id is null;
update public.exams      set school_id = public.default_school() where school_id is null;
update public.news       set school_id = public.default_school() where school_id is null;
update public.challenges set school_id = public.default_school() where school_id is null;
create index if not exists classes_school    on public.classes (school_id);
create index if not exists courses_school    on public.courses (school_id);
create index if not exists exams_school      on public.exams (school_id);
create index if not exists news_school       on public.news (school_id);
create index if not exists challenges_school on public.challenges (school_id);

-- ---------- Audit log: who did what and when. Rows can be added, never changed or deleted. ----------
create table if not exists public.audit_log (
  id          bigint generated by default as identity primary key,
  at          timestamptz not null default now(),
  actor_id    uuid,
  actor_name  text not null default '',
  action      text not null check (action ~ '^[a-z_.]{2,60}$'),
  target_type text not null default '' check (length(target_type) <= 40),
  target_id   text not null default '' check (length(target_id) <= 80),
  school_id   uuid,
  details     jsonb not null default '{}'
);
create index if not exists audit_log_at on public.audit_log (at desc);
create index if not exists audit_log_target on public.audit_log (target_type, target_id);
create index if not exists audit_log_school on public.audit_log (school_id, at desc);
create or replace function public.audit_log_append_only() returns trigger
language plpgsql as $$ begin raise exception 'The audit log cannot be changed or deleted'; end $$;
drop trigger if exists audit_log_no_change on public.audit_log;
create trigger audit_log_no_change before update or delete on public.audit_log for each row execute function public.audit_log_append_only();
drop trigger if exists audit_log_no_truncate on public.audit_log;
create trigger audit_log_no_truncate before truncate on public.audit_log for each statement execute function public.audit_log_append_only();
alter table public.audit_log enable row level security;
drop policy if exists "audit read" on public.audit_log;
create policy "audit read" on public.audit_log for select
  using (public.is_platform_admin() or public.has_school_role(school_id, array['school_admin']));
revoke insert, update, delete, truncate on public.audit_log from anon, authenticated;

-- Database functions write to the log through this; the browser cannot call it
create or replace function public.audit(p_action text, p_target_type text default '', p_target_id text default '',
                                        p_details jsonb default '{}', p_school uuid default null) returns void
language sql security definer set search_path = public as $$
  insert into audit_log (actor_id, actor_name, action, target_type, target_id, details, school_id)
  values (auth.uid(),
          coalesce((select username from profiles where id = auth.uid()), case when coalesce(auth.jwt()->>'role', '') = 'service_role' then 'server' else '' end),
          p_action, coalesce(p_target_type, ''), coalesce(p_target_id, ''), coalesce(p_details, '{}'), p_school)
$$;
revoke execute on function public.audit(text, text, text, jsonb, uuid) from public, anon, authenticated;

-- Role and age changes made in the app (the server logs its own changes with the caller's name)
create or replace function public.audit_profile_change() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then return new; end if;
  if new.role is distinct from old.role then
    perform public.audit('user.role', 'profile', new.id::text, jsonb_build_object('username', new.username, 'from', old.role, 'to', new.role), public.default_school());
  end if;
  if new.age_band is distinct from old.age_band then
    perform public.audit('user.age_band', 'profile', new.id::text, jsonb_build_object('username', new.username, 'from', old.age_band, 'to', new.age_band), public.default_school());
  end if;
  return new;
end $$;
drop trigger if exists profiles_audit on public.profiles;
create trigger profiles_audit after update of role, age_band on public.profiles
  for each row execute function public.audit_profile_change();

-- Settings changes (only the setting's name is logged, never a secret value such as the teacher code)
create or replace function public.audit_settings_change() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then return coalesce(new, old); end if;
  perform public.audit('settings.' || lower(tg_op), 'setting', coalesce(new.key, old.key),
    case when coalesce(new.key, old.key) = 'products' and tg_op <> 'DELETE' then jsonb_build_object('value', new.value) else '{}'::jsonb end, null);
  return coalesce(new, old);
end $$;
drop trigger if exists app_settings_audit on public.app_settings;
create trigger app_settings_audit after insert or update or delete on public.app_settings
  for each row execute function public.audit_settings_change();

-- School, community and manual membership changes
create or replace function public.audit_row_change() returns trigger
language plpgsql security definer set search_path = public as $$
declare r jsonb := to_jsonb(coalesce(new, old)); sid uuid;
begin
  if auth.uid() is null then return coalesce(new, old); end if;
  if tg_table_name = 'memberships' and r->>'source' = 'role' then return coalesce(new, old); end if;
  sid := case when tg_table_name = 'schools' then (r->>'id')::uuid else nullif(r->>'school_id', '')::uuid end;
  perform public.audit(left(tg_table_name, 40) || '.' || lower(tg_op), tg_table_name,
    coalesce(r->>'id', r->>'community_id', ''),
    jsonb_strip_nulls(jsonb_build_object('name', r->>'name', 'role', r->>'role', 'status', r->>'status', 'user_id', r->>'user_id')), sid);
  return coalesce(new, old);
end $$;
drop trigger if exists schools_audit on public.schools;
create trigger schools_audit after insert or update or delete on public.schools for each row execute function public.audit_row_change();
drop trigger if exists communities_audit on public.communities;
create trigger communities_audit after insert or update or delete on public.communities for each row execute function public.audit_row_change();
drop trigger if exists memberships_audit on public.memberships;
create trigger memberships_audit after insert or update or delete on public.memberships for each row execute function public.audit_row_change();

-- Moderation: someone removed another person's post or comment
create or replace function public.audit_content_removed() returns trigger
language plpgsql security definer set search_path = public as $$
declare owner uuid := coalesce((to_jsonb(old)->>'user_id')::uuid, (to_jsonb(old)->>'author_id')::uuid);
begin
  if auth.uid() is not null and owner is distinct from auth.uid() then
    perform public.audit('content.removed', tg_table_name, old.id::text,
      jsonb_build_object('owner', owner, 'title', left(coalesce(to_jsonb(old)->>'title', to_jsonb(old)->>'body', ''), 120)), public.default_school());
  end if;
  return old;
end $$;
drop trigger if exists blog_posts_removed on public.blog_posts;
create trigger blog_posts_removed after delete on public.blog_posts for each row execute function public.audit_content_removed();
drop trigger if exists blog_comments_removed on public.blog_comments;
create trigger blog_comments_removed after delete on public.blog_comments for each row execute function public.audit_content_removed();
drop trigger if exists post_comments_removed on public.post_comments;
create trigger post_comments_removed after delete on public.post_comments for each row execute function public.audit_content_removed();

-- ---------- Notifications (the bell in the header) ----------
create table if not exists public.notifications (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.profiles on delete cascade,
  kind        text not null check (kind ~ '^[a-z_.]{2,40}$'),
  title       text not null check (length(title) between 1 and 200),
  body        text not null default '' check (length(body) <= 1000),
  link        text not null default '' check (link = '' or link ~ '^#[A-Za-z0-9/_.-]{1,200}$'),   -- in-app links only
  read_at     timestamptz,
  created_at  timestamptz not null default now()
);
create index if not exists notifications_user on public.notifications (user_id, created_at desc);
alter table public.notifications enable row level security;
drop policy if exists "notifications own" on public.notifications;
create policy "notifications own" on public.notifications for select using (user_id = auth.uid());
drop policy if exists "notifications delete own" on public.notifications;
create policy "notifications delete own" on public.notifications for delete using (user_id = auth.uid());
revoke insert, update on public.notifications from anon, authenticated;

-- Database functions and the server create notifications through this; the browser cannot
create or replace function public.notify(p_user uuid, p_kind text, p_title text, p_body text default '', p_link text default '') returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_user is null then return; end if;
  insert into notifications (user_id, kind, title, body, link)
  values (p_user, p_kind, left(p_title, 200), left(coalesce(p_body, ''), 1000), coalesce(p_link, ''));
  -- keep the list short: read notifications older than 60 days are cleared
  delete from notifications where user_id = p_user and read_at is not null and read_at < now() - interval '60 days';
end $$;
revoke execute on function public.notify(uuid, text, text, text, text) from public, anon, authenticated;

create or replace function public.mark_notifications_read(p_ids uuid[] default null) returns int
language sql security definer set search_path = public as $$
  with u as (update notifications set read_at = now()
             where user_id = auth.uid() and read_at is null and (p_ids is null or id = any(p_ids)) returning 1)
  select count(*)::int from u
$$;

-- What creates a notification today
create or replace function public.notify_assignment_marked() returns trigger
language plpgsql security definer set search_path = public as $$
declare t text;
begin
  if new.grade is not null and new.grade is distinct from old.grade then
    select title into t from assignments where id = new.assignment_id;
    perform public.notify(new.user_id, 'assignment.marked', 'Your assignment was marked', coalesce(t, ''), '#assignment-' || new.assignment_id);
  end if;
  return new;
end $$;
drop trigger if exists submissions_notify on public.submissions;
create trigger submissions_notify after update of grade on public.submissions for each row execute function public.notify_assignment_marked();

create or replace function public.notify_class_post() returns trigger
language plpgsql security definer set search_path = public as $$
declare c classes;
begin
  select * into c from classes where id = new.class_id;
  insert into notifications (user_id, kind, title, body, link)
  select m.user_id, 'class.post', left('New in ' || coalesce(c.name, 'your class'), 200),
         left(coalesce(nullif(new.title, ''), regexp_replace(new.body, '\s+', ' ', 'g')), 1000), '#class-' || new.class_id
  from class_members m where m.class_id = new.class_id and m.role = 'student' and m.user_id is distinct from new.author_id;
  return new;
end $$;
drop trigger if exists class_posts_notify on public.class_posts;
create trigger class_posts_notify after insert on public.class_posts for each row execute function public.notify_class_post();

create or replace function public.notify_challenge_marked() returns trigger
language plpgsql security definer set search_path = public as $$
declare t text; cid uuid;
begin
  if new.passed is not null and (new.passed is distinct from old.passed or new.score is distinct from old.score) then
    select title, class_id into t, cid from challenges where id = new.challenge_id;
    perform public.notify(new.user_id, 'challenge.marked', case when new.passed then 'Challenge passed' else 'Challenge marked' end, coalesce(t, ''), '#class-' || cid);
  end if;
  return new;
end $$;
drop trigger if exists challenge_submissions_notify on public.challenge_submissions;
create trigger challenge_submissions_notify after update of passed, score on public.challenge_submissions
  for each row execute function public.notify_challenge_marked();

create or replace function public.notify_account_approved() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if old.role = 'pending' and new.role = 'teacher' then
    perform public.notify(new.id, 'account.approved', 'Your teacher account is ready', 'You can now create classes, courses and exams.', '#dashboard');
  end if;
  return new;
end $$;
drop trigger if exists profiles_notify on public.profiles;
create trigger profiles_notify after update of role on public.profiles for each row execute function public.notify_account_approved();

-- ---------- User reports (the "Report" button) and the moderation queue ----------
create table if not exists public.reports (
  id           uuid primary key default gen_random_uuid(),
  reporter_id  uuid references public.profiles on delete set null default auth.uid(),
  target_type  text not null check (target_type in ('blog_post','blog_comment','class_post','post_comment','profile','lab_report','project','other')),
  target_id    text not null check (length(target_id) between 1 and 80),
  target_label text not null default '' check (length(target_label) <= 200),
  target_link  text not null default '' check (target_link = '' or target_link ~ '^#[A-Za-z0-9/_.-]{1,200}$'),
  school_id    uuid references public.schools on delete set null default public.default_school(),
  reason       text not null check (reason in ('unsafe','bullying','inappropriate','spam','privacy','other')),
  details      text not null default '' check (length(details) <= 2000),
  status       text not null default 'open' check (status in ('open','reviewing','resolved','dismissed')),
  resolution   text not null default '' check (length(resolution) <= 2000),
  handled_by   uuid references public.profiles on delete set null,
  handled_at   timestamptz,
  created_at   timestamptz not null default now()
);
create index if not exists reports_queue on public.reports (school_id, status, created_at desc);
create index if not exists reports_reporter on public.reports (reporter_id, created_at desc);
alter table public.reports enable row level security;
drop policy if exists "reports add" on public.reports;
create policy "reports add" on public.reports for insert
  with check (auth.uid() is not null and reporter_id = auth.uid() and status = 'open' and resolution = '' and handled_by is null and handled_at is null);
drop policy if exists "reports read" on public.reports;
create policy "reports read" on public.reports for select
  using (reporter_id = auth.uid() or public.has_school_role(school_id, array['school_admin','teacher']) or public.is_platform_admin());
revoke update, delete on public.reports from anon, authenticated;

-- No more than 10 reports an hour from one person (stops flooding the queue)
create or replace function public.reports_rate_limit() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if (select count(*) from reports where reporter_id = new.reporter_id and created_at > now() - interval '1 hour') >= 10 then
    raise exception 'You have sent many reports in the last hour. Please wait a little, or tell a teacher in person.';
  end if;
  return new;
end $$;
drop trigger if exists reports_limit on public.reports;
create trigger reports_limit before insert on public.reports for each row execute function public.reports_rate_limit();

-- Teachers and admins close a report; the decision is logged
create or replace function public.resolve_report(p_id uuid, p_status text, p_resolution text default '') returns void
language plpgsql security definer set search_path = public as $$
declare r reports;
begin
  select * into r from reports where id = p_id;
  if r.id is null then raise exception 'Report not found'; end if;
  if not (public.has_school_role(r.school_id, array['school_admin','teacher']) or public.is_platform_admin()) then
    raise exception 'Only teachers and admins can handle reports';
  end if;
  if p_status not in ('reviewing','resolved','dismissed') then raise exception 'Unknown status'; end if;
  update reports set status = p_status, resolution = left(coalesce(p_resolution, ''), 2000), handled_by = auth.uid(), handled_at = now() where id = p_id;
  perform public.audit('report.' || p_status, 'report', p_id::text,
    jsonb_build_object('target_type', r.target_type, 'target_id', r.target_id, 'reason', r.reason), r.school_id);
  if r.reporter_id is not null and p_status in ('resolved','dismissed') then
    perform public.notify(r.reporter_id, 'report.closed', 'Thank you for your report',
      case when p_status = 'resolved' then 'A teacher looked at it and took action.' else 'A teacher looked at it and decided no action was needed.' end, '');
  end if;
end $$;

-- ---------- Age band: set by an admin, or by a teacher for a student ----------
create or replace function public.set_age_band(p_user uuid, p_band text) returns void
language plpgsql security definer set search_path = public as $$
declare target profiles;
begin
  select * into target from profiles where id = p_user;
  if target.id is null then raise exception 'User not found'; end if;
  if p_band is not null and p_band not in ('under13','13to17','adult') then raise exception 'Unknown age band'; end if;
  if not (public.is_platform_admin() or (public.is_staff() and target.role in ('student','pending'))) then
    raise exception 'Only teachers and admins can set a student''s age band';
  end if;
  update profiles set age_band = p_band where id = p_user;
end $$;

-- ---------- Product switches: each product is on, preview (its page only, marked "coming") or off ----------
insert into public.app_settings (key, value) values
  ('products', '{"studio":"on","tutors":"preview","projects":"on","academy":"on","challenges":"on","community":"on"}')
on conflict (key) do nothing;
drop policy if exists "settings read" on public.app_settings;
create policy "settings read" on public.app_settings for select
  using (key in ('about', 'brand', 'products') or (auth.uid() is not null and (key <> 'teacher_code' or public.is_admin())));
create or replace function public.guard_products_setting() returns trigger
language plpgsql as $$
declare k text; v text;
begin
  if new.key <> 'products' then return new; end if;
  if jsonb_typeof(new.value) <> 'object' then raise exception 'Product switches must be a list of products'; end if;
  for k, v in select key, value #>> '{}' from jsonb_each(new.value) loop
    if k not in ('studio','tutors','projects','academy','challenges','community') then raise exception 'Unknown product: %', k; end if;
    if v not in ('on','preview','off') then raise exception 'A product can only be on, preview or off'; end if;
  end loop;
  return new;
end $$;
drop trigger if exists app_settings_products on public.app_settings;
create trigger app_settings_products before insert or update on public.app_settings for each row execute function public.guard_products_setting();

-- ---------- The platform's new name (only if the admin kept the old default name) ----------
update public.app_settings
   set value = value || '{"name":"BranaSpace","name_am":"ብራና ስፔስ","tagline":"One Space. Many Ways to Learn.","tagline_am":"አንድ ቦታ። ብዙ የመማሪያ መንገዶች።","branaspace_v1":true}'::jsonb
 where key = 'brand' and not (value ? 'branaspace_v1') and coalesce(value->>'name', '') in ('', 'Brana STEM');

-- ---------- Public pages show children's names safely ----------
create or replace function public.blog_list(p_username text default null) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(x order by x->>'created_at' desc), '[]'::jsonb) from (
    select jsonb_build_object('id', b.id, 'title', b.title, 'excerpt', left(regexp_replace(b.body, '\s+', ' ', 'g'), 220), 'cover', b.cover, 'tags', to_jsonb(b.tags),
      'published', b.published, 'created_at', b.created_at, 'user_id', b.user_id, 'author_username', p.username, 'author_name', public.display_name(p.id),
      'likes', (select count(*) from blog_likes l where l.post_id = b.id), 'comments', (select count(*) from blog_comments c where c.post_id = b.id)) as x
    from blog_posts b join profiles p on p.id = b.user_id
    where (b.published or b.user_id = auth.uid() or is_staff()) and (p_username is null or p.username = lower(trim(p_username)))
    order by b.created_at desc limit 200) s
$$;
create or replace function public.blog_get(p_id uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', b.id, 'title', b.title, 'body', b.body, 'cover', b.cover, 'tags', to_jsonb(b.tags), 'published', b.published,
    'created_at', b.created_at, 'updated_at', b.updated_at, 'user_id', b.user_id, 'author_username', p.username, 'author_name', public.display_name(p.id),
    'author_photo', coalesce((select cv.photo from cv_profiles cv where cv.user_id = p.id and cv.is_public and (not public.is_minor(p.id) or public.display_name(p.id) = p.full_name)), ''),
    'likes', (select count(*) from blog_likes l where l.post_id = b.id),
    'liked', exists (select 1 from blog_likes l where l.post_id = b.id and l.user_id = auth.uid()),
    'comments', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'body', c.body, 'created_at', c.created_at, 'user_id', c.user_id, 'author_name', public.display_name(q.id), 'author_username', q.username) order by c.created_at)
      from blog_comments c join profiles q on q.id = c.user_id where c.post_id = b.id), '[]'::jsonb))
  from blog_posts b join profiles p on p.id = b.user_id
  where b.id = p_id and (b.published or b.user_id = auth.uid() or is_staff())
$$;
create or replace function public.public_cv(p_username text) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when cv.is_public or p.id = auth.uid() or is_staff() then jsonb_build_object(
    'username', p.username, 'full_name', public.display_name(p.id), 'grade', p.grade, 'role', p.role, 'member_since', p.created_at,
    'headline', cv.headline, 'bio', cv.bio,
    'photo', case when not public.is_minor(p.id) or public.display_name(p.id) = p.full_name then cv.photo else '' end,
    'skills', to_jsonb(cv.skills), 'interests', cv.interests,
    'links', cv.links, 'is_public', cv.is_public, 'profession', cv.profession, 'linkedin', cv.linkedin,
    'labs_completed', (select count(*) from lab_progress lp where lp.user_id = p.id and lp.completed),
    'exams_passed', (select count(distinct a.exam_id) from attempts a where a.user_id = p.id and a.passed),
    'certificates', coalesce((select jsonb_agg(jsonb_build_object('code', c.code, 'level', c.level, 'subject_id', c.subject_id, 'issued_at', c.issued_at) order by c.issued_at desc) from certificates c where c.user_id = p.id), '[]'::jsonb),
    'projects', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'kind', x.kind, 'title', x.title, 'notes', x.notes, 'updated_at', x.updated_at) order by x.updated_at desc) from projects x where x.user_id = p.id and (x.is_public or p.id = auth.uid() or is_staff())), '[]'::jsonb),
    'badges', coalesce((select jsonb_agg(jsonb_build_object('name', bd.name, 'awarded_at', bd.awarded_at) order by bd.awarded_at desc) from badges bd where bd.user_id = p.id), '[]'::jsonb),
    'reports', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'title', r.title, 'lab_id', r.lab_id, 'updated_at', r.updated_at) order by r.updated_at desc) from lab_reports r where r.user_id = p.id and (r.shared or p.id = auth.uid())), '[]'::jsonb),
    'blog', (select count(*) from blog_posts bp where bp.user_id = p.id and bp.published)
  ) end
  from profiles p join cv_profiles cv on cv.user_id = p.id
  where p.username = lower(trim(p_username))
$$;
create or replace function public.public_report(p_id uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select to_jsonb(r) || jsonb_build_object('author_name', public.display_name(p.id), 'author_username', p.username)
  from lab_reports r join profiles p on p.id = r.user_id
  where r.id = p_id and (r.shared or r.user_id = auth.uid() or is_staff())
$$;

-- ---------- Access for the website (row-level security above still decides what each person sees) ----------
grant select, insert, update, delete on public.schools, public.memberships, public.guardianships, public.communities,
  public.community_members, public.reports to anon, authenticated, service_role;
grant select, delete on public.notifications to anon, authenticated;
grant select on public.audit_log to anon, authenticated;
grant all on public.notifications, public.audit_log to service_role;
revoke insert, update on public.notifications from anon, authenticated;
revoke insert, update, delete, truncate on public.audit_log from anon, authenticated;
revoke update, delete on public.reports from anon, authenticated;
grant execute on function public.is_platform_admin(), public.has_school_role(uuid, text[]), public.my_school_ids(), public.is_guardian_of(uuid),
  public.is_community_leader(uuid), public.is_community_member(uuid), public.is_minor(uuid), public.display_name(uuid),
  public.mark_notifications_read(uuid[]), public.resolve_report(uuid, text, text), public.set_age_band(uuid, text),
  public.default_school(), public.default_community() to anon, authenticated, service_role;
revoke execute on function public.notify(uuid, text, text, text, text), public.audit(text, text, text, jsonb, uuid),
  public.sync_role_memberships(uuid) from public, anon, authenticated;
grant execute on function public.notify(uuid, text, text, text, text), public.audit(text, text, text, jsonb, uuid),
  public.sync_role_memberships(uuid) to service_role;
notify pgrst, 'reload schema';
