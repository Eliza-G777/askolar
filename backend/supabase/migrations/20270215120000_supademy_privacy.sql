-- =====================================================================
-- Supademy 1.1: the privacy centre. Run after 20270210120000_supademy_school_timetable.sql. Safe to run again. Never deletes data.
--  • Everybody chooses: how their name is shown to others, who may write to them, whether they have a public page, and
--    whether the AI helper may be used.
--  • A child starts with the most private choice of each. A child is somebody whose age band says so, or a student whose
--    age nobody has told us (is_minor). Grown-ups start with what they have today.
--  • A linked parent can make the choices for a child and lock them. The lock ends when the child is an adult, or when no
--    parent is linked any more.
--  • The person themselves, their school's staff, their own teachers and their linked parents always see the full name.
--  • Every board and list asks display_name, display_name_for or board_name. privacy_of(person) gives the four answers.
-- =====================================================================

create table if not exists public.privacy_choices (
  user_id    uuid primary key references public.profiles on delete cascade,
  board      text check (board in ('full', 'short', 'nick', 'hidden')),
  nick       text not null default '' check (length(nick) <= 24),
  write      text check (write in ('all', 'classes', 'teachers', 'nobody')),
  profile    text check (profile in ('off', 'school', 'on')),
  ai         boolean,
  locked_by  uuid references public.profiles on delete set null,
  locked_at  timestamptz,
  updated_by uuid references public.profiles on delete set null,
  updated_at timestamptz not null default now()
);
create index if not exists privacy_choices_locked_by on public.privacy_choices (locked_by);
create index if not exists privacy_choices_updated_by on public.privacy_choices (updated_by);
alter table public.privacy_choices enable row level security;
-- no policies: everything goes through the functions below
revoke all on public.privacy_choices from public, anon, authenticated;
grant all on public.privacy_choices to service_role;

-- ---------- The four answers ----------
-- An empty choice is the most private one for a child, and what it was before for a grown-up. A choice only grown-ups
-- may make does not count for a child.
create or replace function public.privacy_of(p_person uuid) returns table (board text, write text, profile text, ai boolean)
language sql stable security definer set search_path = public as $$
  select
    case when k.child then case when c.board = 'short' or (c.board = 'nick' and c.nick <> '') then c.board else 'hidden' end
         when c.board = 'nick' and c.nick = '' then 'hidden' else coalesce(c.board, 'full') end,
    case when k.child then case when c.write in ('classes', 'teachers') then c.write else 'nobody' end else coalesce(c.write, 'all') end,
    case when exists (select 1 from cv_profiles v where v.user_id = p.id and v.is_public) then 'on' when c.profile = 'school' then 'school' else 'off' end,
    coalesce(c.ai, not k.child)
  from profiles p left join privacy_choices c on c.user_id = p.id cross join lateral (select public.is_minor(p.id) as child) k
  where p.id = p_person
$$;

-- ---------- Names ----------
-- What stands in place of a hidden name: always the same for one person, and tells nothing about them
create or replace function public.hidden_name(p_user uuid) returns text
language sql stable security definer set search_path = public as $$
  select case when p.role in ('student', 'pending') then 'Student ' else 'Member ' end || (1000 + (('x' || substr(md5(p.id::text), 1, 7))::bit(28)::int % 9000))::text
  from profiles p where p.id = p_user
$$;
create or replace function public.short_name(p_user uuid) returns text
language sql stable security definer set search_path = public as $$
  select trim(split_part(trim(p.full_name), ' ', 1) || case when split_part(trim(p.full_name), ' ', 2) <> '' then ' ' || left(split_part(trim(p.full_name), ' ', 2), 1) || '.' else '' end)
  from profiles p where p.id = p_user
$$;
-- The name somebody chose for people who do not look after them
create or replace function public.chosen_name(p_user uuid) returns text
language sql stable security definer set search_path = public as $$
  select case v.board when 'full' then p.full_name when 'short' then public.short_name(p.id)
    when 'nick' then (select c.nick from privacy_choices c where c.user_id = p.id) else public.hidden_name(p.id) end
  from profiles p cross join lateral public.privacy_of(p.id) v where p.id = p_user
$$;
-- The same for a board everybody reads: there a full name is always shortened
create or replace function public.board_name(p_user uuid) returns text
language sql stable security definer set search_path = public as $$
  select case when v.board in ('full', 'short') then public.short_name(p_user) else public.chosen_name(p_user) end from public.privacy_of(p_user) v
$$;
-- A tutor and a family who have asked for, or agreed on, lessons. To each other they are never only a number.
create or replace function public.share_lessons(p_a uuid, p_b uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from tutor_requests r where r.status in ('requested', 'accepted', 'completed') and ((r.tutor_id = p_a and r.requester_id = p_b) or (r.tutor_id = p_b and r.requester_id = p_a)))
    or exists (select 1 from course_members m join courses c on c.id = m.course_id
               where m.status in ('requested', 'invited', 'active') and ((c.tutor_id = p_a and m.user_id = p_b) or (c.tutor_id = p_b and m.user_id = p_a)))
$$;

-- How one person is shown to the person who is asking now
create or replace function public.display_name(p_user uuid) returns text
language sql stable security definer set search_path = public as $$
  select case
    when p.id = auth.uid() or public.staff_sees_user(p.id) or public.is_platform_admin() or public.is_guardian_of(p.id) or public.teaches_student(p.id)
      or exists (select 1 from memberships a join memberships b on a.school_id = b.school_id
                 where a.user_id = auth.uid() and a.role in ('teacher', 'school_admin') and b.user_id = p.id and a.status = 'active' and b.status = 'active') then p.full_name
    when v.board in ('nick', 'hidden') and public.share_lessons(p.id, auth.uid()) then public.short_name(p.id)
    else public.chosen_name(p.id) end
  from profiles p cross join lateral public.privacy_of(p.id) v where p.id = p_user
$$;
-- How one person is shown to another, for notices and lists made for somebody else
create or replace function public.display_name_for(p_user uuid, p_viewer uuid) returns text
language sql stable security definer set search_path = public as $$
  select case
    when p.id = p_viewer or v.role = 'admin' and (v.school_id is null or v.school_id = p.school_id) or (v.role = 'teacher' and v.school_id is not null and v.school_id = p.school_id)
      or exists (select 1 from guardianships g where g.guardian_id = p_viewer and g.student_id = p.id and g.status = 'active')
      or exists (select 1 from class_members m join classes c on c.id = m.class_id where m.user_id = p.id and m.role = 'student' and c.owner_id = p_viewer) then p.full_name
    when x.board in ('nick', 'hidden') and public.share_lessons(p.id, p_viewer) then public.short_name(p.id)
    else public.chosen_name(p.id) end
  from profiles p cross join lateral public.privacy_of(p.id) x left join profiles v on v.id = p_viewer where p.id = p_user
$$;
-- Whose saved project it is: teachers and parents see the full name, and a grown-up is shown as they chose
create or replace function public.project_owner(p_user uuid) returns text
language sql stable security definer set search_path = public as $$
  select case when p.id = auth.uid() or staff_sees_user(p.id) or is_guardian_of(p.id) then p.full_name
    when p.role not in ('student','pending') and not is_minor(p.id) then public.chosen_name(p.id) else public.board_name(p.id) end
  from profiles p where p.id = p_user
$$;
-- The name kept beside a block, and the name in a live lesson: a student is never more than first name and initial
create or replace function public.block_name(p_user uuid) returns text
language sql stable security definer set search_path = public as $$
  select case when p.role in ('student', 'pending') then public.board_name(p.id) else public.chosen_name(p.id) end from profiles p where p.id = p_user
$$;
create or replace function public.classroom_name(p_user uuid) returns text
language sql stable security definer set search_path = public as $$
  select case when p.role in ('teacher', 'admin', 'educator', 'tutor') then coalesce(nullif(trim(p.full_name), ''), p.username)
    else coalesce(nullif(trim(public.board_name(p.id)), ''), 'Student') end
  from profiles p where p.id = p_user
$$;
-- A username can hold somebody's name. It goes out only to people who may see the page it leads to, and never for a hidden name.
create or replace function public.sees_page(p_user uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(p_user = auth.uid() or staff_sees_user(p_user) or is_guardian_of(p_user) or v.profile = 'on'
    or (v.profile = 'school' and exists (select 1 from profiles me join profiles p on p.school_id = me.school_id where me.id = auth.uid() and p.id = p_user)), false)
  from public.privacy_of(p_user) v
$$;
create or replace function public.page_username(p_user uuid) returns text
language sql stable security definer set search_path = public as $$
  select case when p.id = auth.uid() or staff_sees_user(p.id) or is_guardian_of(p.id) or (v.board in ('full', 'short') and (public.sees_page(p.id) or not public.is_minor(p.id))) then p.username else '' end
  from profiles p cross join lateral public.privacy_of(p.id) v where p.id = p_user
$$;

-- ---------- Who may write to somebody ----------
-- A linked parent always may, and a tutor and a family may write about the lessons they agreed on. Somebody who was blocked never may.
create or replace function public.may_write_to(p_to uuid, p_from uuid default auth.uid()) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select case
      when p_from is null then false
      when p_from = p.id then true
      when exists (select 1 from person_blocks b where b.user_id = p.id and b.blocked_id = p_from) then false
      when exists (select 1 from guardianships g where g.status = 'active' and ((g.guardian_id = p_from and g.student_id = p.id) or (g.guardian_id = p.id and g.student_id = p_from))) then true
      when public.share_lessons(p.id, p_from) then true
      when v.write = 'all' then true
      when v.write = 'nobody' then false
      when exists (select 1 from profiles f where f.id = p_from and f.role in ('teacher', 'admin') and f.school_id is not null and f.school_id = p.school_id) then true
      when exists (select 1 from class_members m join classes c on c.id = m.class_id where m.user_id = p.id and c.owner_id = p_from) then true
      when v.write = 'classes' then exists (select 1 from class_members a join class_members b on b.class_id = a.class_id where a.user_id = p.id and b.user_id = p_from)
      else false end
    from profiles p cross join lateral public.privacy_of(p.id) v where p.id = p_to), false)
$$;
-- A comment on somebody's blog is written to them
create or replace function public.may_comment_blog(p_post uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select public.may_write_to(b.user_id, auth.uid()) from blog_posts b where b.id = p_post), false)
$$;
drop policy if exists "blogc may write" on public.blog_comments;
create policy "blogc may write" on public.blog_comments as restrictive for insert with check (public.may_comment_blog(post_id));

-- ---------- Choosing ----------
create or replace function public.privacy_locked(p_person uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from privacy_choices c where c.user_id = p_person and c.locked_by is not null) and public.is_minor(p_person)
    and exists (select 1 from guardianships g where g.student_id = p_person and g.status = 'active' and not public.is_minor(g.guardian_id))
$$;
-- Only the person and a linked parent who is a grown-up
create or replace function public.keeps_privacy_of(p_person uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(auth.uid() is not null and (p_person = auth.uid() or (public.is_guardian_of(p_person) and not public.is_minor(auth.uid()) and public.is_minor(p_person))), false)
$$;
create or replace function public.my_privacy(p_person uuid default null) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('person', p.id, 'name', p.full_name, 'board', v.board, 'nick', coalesce(c.nick, ''), 'write', v.write, 'profile', v.profile, 'ai', v.ai,
    'child', public.is_minor(p.id), 'teaches', p.role in ('teacher', 'admin', 'educator', 'tutor'), 'locked', public.privacy_locked(p.id), 'mine', p.id = auth.uid(),
    'can_change', p.id <> auth.uid() or not public.privacy_locked(p.id),
    -- what the three kinds of people would be shown
    'seen', jsonb_build_object(
      'classmate', jsonb_build_object('name', public.chosen_name(p.id), 'page', v.profile in ('on', 'school'), 'write', v.write in ('all', 'classes')),
      'teacher', jsonb_build_object('name', p.full_name, 'page', true, 'write', v.write <> 'nobody'),
      'stranger', jsonb_build_object('name', public.chosen_name(p.id), 'page', v.profile = 'on', 'write', v.write = 'all')))
  from profiles p left join privacy_choices c on c.user_id = p.id cross join lateral public.privacy_of(p.id) v
  where p.id = coalesce(p_person, auth.uid()) and public.keeps_privacy_of(p.id)
$$;

-- p_choices holds only what changes: board, nick, write, profile, ai. p_lock: a parent locks or unlocks.
create or replace function public.set_privacy(p_choices jsonb, p_person uuid default null, p_lock boolean default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare who uuid := coalesce(p_person, auth.uid()); p profiles; child boolean; nickname text; k text; self boolean;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  if not public.keeps_privacy_of(who) then raise exception 'You cannot change these choices'; end if;
  self := who = auth.uid();
  if self and public.privacy_locked(who) then raise exception 'Your parent chose this'; end if;
  if self and p_lock is not null then raise exception 'Only a parent can lock these choices'; end if;
  if p_choices is null or jsonb_typeof(p_choices) <> 'object' then raise exception 'Nothing to save'; end if;
  for k in select jsonb_object_keys(p_choices) loop
    if k not in ('board', 'nick', 'write', 'profile', 'ai') then raise exception 'Unknown choice'; end if;
  end loop;
  if (p_choices ? 'board' and not coalesce(p_choices->>'board' in ('full', 'short', 'nick', 'hidden'), false))
    or (p_choices ? 'write' and not coalesce(p_choices->>'write' in ('all', 'classes', 'teachers', 'nobody'), false))
    or (p_choices ? 'profile' and not coalesce(p_choices->>'profile' in ('off', 'school', 'on'), false))
    or (p_choices ? 'ai' and jsonb_typeof(p_choices->'ai') <> 'boolean') then raise exception 'Unknown choice'; end if;
  select * into p from profiles where id = who;
  child := public.is_minor(who);
  if child and (p_choices->>'board' = 'full' or p_choices->>'write' = 'all') then raise exception 'That choice is for grown-ups'; end if;
  if p.role in ('teacher', 'admin', 'educator', 'tutor') and p_choices->>'board' in ('nick', 'hidden') then raise exception 'Students and parents must know who teaches them, so your name stays visible'; end if;
  if p_choices ? 'nick' then
    nickname := regexp_replace(trim(coalesce(p_choices->>'nick', '')), '\s+', ' ', 'g');
    if nickname <> '' then
      if length(nickname) not between 2 and 24 then raise exception 'A nickname has 2 to 24 letters'; end if;
      if nickname ~ '[<>@/\\:"{}\[\]|[:cntrl:]]' or nickname ~ '\d{5,}' or nickname ~* '(www|http|\.com|\.org|\.net)' then raise exception 'A nickname cannot hold a link, an address or a phone number'; end if;
      if lower(nickname) ~ '(supademy|admin|moderator|teacher|support)' then raise exception 'Choose another nickname: this one looks like somebody from the team'; end if;
    end if;
  end if;
  if p_choices->>'board' = 'nick' and coalesce(nullif(nickname, ''), (select c.nick from privacy_choices c where c.user_id = who), '') = '' then raise exception 'Write a nickname first'; end if;

  insert into privacy_choices (user_id) values (who) on conflict (user_id) do nothing;
  update privacy_choices c set
    board = case when p_choices ? 'board' then p_choices->>'board' else c.board end,
    nick = case when p_choices ? 'nick' then nickname else c.nick end,
    write = case when p_choices ? 'write' then p_choices->>'write' else c.write end,
    profile = case when p_choices ? 'profile' then p_choices->>'profile' else c.profile end,
    ai = case when p_choices ? 'ai' then (p_choices->>'ai')::boolean else c.ai end,
    locked_by = case when p_lock then auth.uid() when p_lock = false then null else c.locked_by end,
    locked_at = case when p_lock then now() when p_lock = false then null else c.locked_at end,
    updated_by = auth.uid(), updated_at = now()
  where c.user_id = who;
  if p_choices ? 'profile' then
    perform set_config('supademy.privacy', 'on', true);
    insert into cv_profiles (user_id, is_public) values (who, p_choices->>'profile' = 'on')
      on conflict (user_id) do update set is_public = excluded.is_public where cv_profiles.is_public is distinct from excluded.is_public;
    perform set_config('supademy.privacy', '', true);
  end if;
  -- the boards that are kept ready are made again with the new name
  if p_choices ? 'board' or p_choices ? 'nick' then
    delete from competition_board_cache b using competition_entries e where e.user_id = who and b.competition_id = e.competition_id;
  end if;
  -- one notice for a round of choices, not one for each press
  if not self and not exists (select 1 from notifications n where n.user_id = who and n.kind = 'privacy' and n.created_at > now() - interval '1 hour') then
    perform notify(who, 'privacy', 'Your parent changed your privacy choices', '', '#privacy');
  end if;
  return public.my_privacy(who);
end $$;

-- The profile page has its own "public" switch. It follows the lock as well.
create or replace function public.guard_page_lock() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.is_public and (tg_op = 'INSERT' or not old.is_public) and coalesce(current_setting('supademy.privacy', true), '') <> 'on'
    and new.user_id = auth.uid() and public.privacy_locked(new.user_id) then raise exception 'Your parent chose this'; end if;
  return new;
end $$;
drop trigger if exists cv_page_lock on public.cv_profiles;
create trigger cv_page_lock before insert or update of is_public on public.cv_profiles for each row execute function public.guard_page_lock();

-- A nickname that is not fit to be read: the school's staff (or the Supademy team) take it away. The name is then hidden.
create or replace function public.remove_nickname(p_user uuid) returns void
language plpgsql security definer set search_path = public as $$
declare was text;
begin
  if auth.uid() is null or auth.uid() = p_user or not (public.staff_sees_user(p_user) or public.is_platform_admin()) then raise exception 'Only the school''s staff can do this'; end if;
  select nick into was from privacy_choices where user_id = p_user and nick <> '';
  if was is null then return; end if;
  update privacy_choices set nick = '', board = case when board = 'nick' then 'hidden' else board end, updated_by = auth.uid(), updated_at = now() where user_id = p_user;
  delete from competition_board_cache b using competition_entries e where e.user_id = p_user and b.competition_id = e.competition_id;
  perform audit('privacy.nickname', 'user', p_user::text, jsonb_build_object('was', was), (select school_id from profiles where id = p_user));
end $$;

-- ---------- Every board and list takes its names from here ----------
-- Small, exact edits of the functions as they are now. Each is checked: a text that is not found stops the file.
create or replace function public._privacy_patch(p_fn regprocedure, p_pairs text[]) returns void
language plpgsql as $$
-- line ends are made the same first: a function that was pasted from Windows can hold others
declare def text := replace(pg_get_functiondef(p_fn), chr(13), ''); i int; was text := def;
begin
  p_pairs := string_to_array(replace(array_to_string(p_pairs, chr(1)), chr(13), ''), chr(1));
  for i in 1 .. array_length(p_pairs, 1) / 2 loop
    if position(p_pairs[2*i] in def) > 0 then continue; end if;   -- already done
    if position(p_pairs[2*i-1] in def) = 0 then raise exception 'Cannot change %: text not found: %', p_fn, p_pairs[2*i-1]; end if;
    def := replace(def, p_pairs[2*i-1], p_pairs[2*i]);
  end loop;
  if def <> was then execute def; end if;
end $$;
-- competitions
select public._privacy_patch('public.competition_board(uuid)', array[
  'split_part(trim(p.full_name), '' '', 1) || case when position('' '' in trim(p.full_name)) > 0 then '' '' || left(split_part(trim(p.full_name), '' '', 2), 1) || ''.'' else '''' end', 'public.board_name(p.id)']);
select public._privacy_patch('public.competition_winners(uuid)', array['public.arena_short_name(p.full_name)', 'public.board_name(p.id)']);
select public._privacy_patch('public.competition_board_data(uuid)', array['public.arena_short_name(p.full_name)', 'public.board_name(p.id)',
  'public.arena_short_name((select p.full_name from profiles p where p.id = u.user_id))', 'public.board_name(u.user_id)']);
-- the organizer of a competition need not be somebody's teacher: the lists of entries and results show the name as it was chosen.
-- Only the list of prizes (competition_awards_for) keeps the real name, because a prize has to reach its winner.
select public._privacy_patch('public.competition_entries_for(uuid)', array['p.full_name, p.username,', 'public.display_name(p.id), public.page_username(p.id),']);
select public._privacy_patch('public.competition_results_for(uuid)', array['select u.place, p.full_name, p.username,', 'select u.place, public.display_name(p.id), public.page_username(p.id),', 'u.place nulls last, p.full_name', 'u.place nulls last, 2']);
-- classes
select public._privacy_patch('public.class_people(uuid)', array['select m.user_id, p.full_name,', 'select m.user_id, public.display_name(m.user_id),', 'order by m.role desc, p.full_name', 'order by m.role desc, 2']);
select public._privacy_patch('public.class_leaderboard(uuid)', array['select m.user_id, p.full_name from class_members m', 'select m.user_id, public.display_name(m.user_id) as full_name from class_members m']);
select public._privacy_patch('public.lecture_qa(uuid)', array[
  'else split_part(coalesce(nullif(trim(a.full_name), ''''), a.username), '' '', 1)
                   || coalesce('' '' || nullif(left(split_part(trim(a.full_name), '' '', 2), 1), '''') || ''.'', '''') end', 'else coalesce(nullif(public.board_name(a.id), ''''), ''Student'') end']);
-- what a person published
select public._privacy_patch('public.blog_list(text)', array['''author_username'', p.username', '''author_username'', public.page_username(p.id)']);
select public._privacy_patch('public.blog_get(uuid)', array['''author_username'', p.username', '''author_username'', public.page_username(p.id)', '''author_username'', q.username', '''author_username'', public.page_username(q.id)',
  'and (not public.is_minor(p.id) or public.display_name(p.id) = p.full_name)', 'and public.display_name(p.id) = p.full_name',
  '''liked'', exists', '''can_comment'', public.may_write_to(p.id, auth.uid()), ''liked'', exists']);
select public._privacy_patch('public.public_report(uuid)', array['''author_username'', p.username', '''author_username'', public.page_username(p.id)']);
select public._privacy_patch('public.public_project(uuid)', array['''username'', p.username', '''username'', public.page_username(p.id)']);
-- the public page: also for the school only, without a photo or a certificate's code beside a name that is not the full one
select public._privacy_patch('public.public_cv(text)', array['case when cv.is_public or p.id = auth.uid() or staff_sees_user(p.id) then', 'case when public.sees_page(p.id) then',
  'case when not public.is_minor(p.id) or public.display_name(p.id) = p.full_name then cv.photo', 'case when public.display_name(p.id) = p.full_name then cv.photo',
  'jsonb_build_object(''code'', c.code,', 'jsonb_build_object(''code'', case when public.display_name(p.id) = p.full_name then c.code end,',
  '''is_public'', cv.is_public,', '''is_public'', cv.is_public, ''for_school'', (select v.profile = ''school'' from public.privacy_of(p.id) v),']);
-- somebody asks to join a club: its leaders see the name as that person chose it
select public._privacy_patch('public.join_community(uuid)', array['display_name(auth.uid())', 'public.display_name_for(auth.uid(), m.user_id)']);
-- "Download my data" holds the choices too
select public._privacy_patch('public.my_data()', array['''school_and_classes'', jsonb_build_object(', '''privacy'', public.my_privacy(me.id) - ''seen'' - ''person'', ''school_and_classes'', jsonb_build_object(']);
drop function public._privacy_patch(regprocedure, text[]);

-- boards kept from before hold the names as they were
delete from public.competition_board_cache;

revoke execute on function public.privacy_of(uuid), public.hidden_name(uuid), public.short_name(uuid), public.chosen_name(uuid), public.board_name(uuid), public.share_lessons(uuid, uuid),
  public.display_name_for(uuid, uuid), public.project_owner(uuid), public.block_name(uuid), public.classroom_name(uuid), public.sees_page(uuid), public.page_username(uuid), public.may_write_to(uuid, uuid),
  public.privacy_locked(uuid), public.keeps_privacy_of(uuid), public.guard_page_lock(), public.my_privacy(uuid), public.set_privacy(jsonb, uuid, boolean), public.remove_nickname(uuid), public.may_comment_blog(uuid)
  from public, anon, authenticated;
grant execute on function public.privacy_of(uuid), public.may_write_to(uuid, uuid), public.board_name(uuid), public.display_name_for(uuid, uuid) to service_role;
grant execute on function public.my_privacy(uuid), public.set_privacy(jsonb, uuid, boolean), public.remove_nickname(uuid) to authenticated, service_role;
grant execute on function public.may_comment_blog(uuid) to anon, authenticated, service_role;

notify pgrst, 'reload schema';
