-- =====================================================================
-- Supademy 1.1, arena, part 3: the project cup, "Build for Supademy" and giving back. New file, safe to run again. Nothing is deleted or weakened.
-- Needs 20270217120000 and 20270215120000 (privacy).
--
-- A work is pictures, words, a link and, if the maker wishes, one small web page. It is private until its maker shows it, and a child's work is shown
-- only when a linked parent has said yes. Code written by participants is never run inside our pages: it is stored as text, read only after two
-- people have checked and tested the work, and the website shows it in a closed frame from no address of ours.
-- Winning work is checked by two people who are not its maker, and only then published with the maker's name ("Made by Liya"; a child whose parent
-- has not agreed is shown as "A Supademy member").
-- =====================================================================

create table if not exists public.project_works (
  id             uuid primary key default gen_random_uuid(),
  competition_id uuid references public.competitions on delete cascade,     -- empty: "Build for Supademy", open all year
  user_id        uuid not null references public.profiles on delete cascade,
  title          text not null default '' check (length(title) <= 100),
  story          text not null default '' check (length(story) <= 3000),
  pictures       text[] not null default '{}' check (cardinality(pictures) <= 6),
  link           text not null default '' check (link = '' or link ~* '^https://[^[:space:]]{4,255}$'),
  code           text not null default '' check (length(code) <= 100000),
  consent_at     timestamptz,                                                 -- "it stays theirs, we may publish and improve it"
  parent_ok      boolean not null default false,                              -- a linked parent said yes (children only)
  shown          boolean not null default false,
  state          text not null default 'draft' check (state in ('draft', 'sent', 'winner')),
  made_by        text not null default '',
  published_at   timestamptz,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  unique (competition_id, user_id)
);
create unique index if not exists project_works_open_one on public.project_works (user_id) where competition_id is null;
create index if not exists project_works_comp on public.project_works (competition_id);
create table if not exists public.work_likes (
  work_id uuid not null references public.project_works on delete cascade,
  user_id uuid not null references public.profiles on delete cascade,
  primary key (work_id, user_id)
);
create index if not exists work_likes_user on public.work_likes (user_id);
create table if not exists public.work_checks (
  work_id    uuid not null references public.project_works on delete cascade,
  checker_id uuid not null references public.profiles on delete cascade,
  ok         boolean not null,
  tested     boolean not null default false,
  note       text not null default '' check (length(note) <= 500),
  at         timestamptz not null default now(),
  primary key (work_id, checker_id)
);
create index if not exists work_checks_checker on public.work_checks (checker_id);
create table if not exists public.build_gives (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.profiles on delete cascade,
  kind        text not null check (kind in ('lab', 'puzzle', 'translation', 'lesson_lab', 'fault')),
  ref         text not null default '' check (length(ref) <= 300),
  note        text not null default '' check (length(note) <= 500),
  status      text not null default 'new' check (status in ('new', 'accepted', 'declined')),
  reviewed_by uuid references public.profiles on delete set null,
  at          timestamptz not null default now()
);
create index if not exists build_gives_user on public.build_gives (user_id, at desc);
create index if not exists build_gives_reviewed_by on public.build_gives (reviewed_by);
create index if not exists project_works_user on public.project_works (user_id);
alter table public.project_works enable row level security;
alter table public.work_likes enable row level security;
alter table public.work_checks enable row level security;
alter table public.build_gives enable row level security;
revoke all on public.project_works, public.work_likes, public.work_checks, public.build_gives from anon, authenticated;
grant all on public.project_works, public.work_likes, public.work_checks, public.build_gives to service_role;
-- a person reads their own work and what they gave; everything else goes through the functions below
drop policy if exists "my works" on public.project_works;
create policy "my works" on public.project_works for select to authenticated using (user_id = (select auth.uid()));
drop policy if exists "my gives" on public.build_gives;
create policy "my gives" on public.build_gives for select to authenticated using (user_id = (select auth.uid()));
grant select on public.project_works, public.build_gives to authenticated;

create or replace function public.work_may_judge(p_work uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from project_works w where w.id = p_work and w.competition_id is not null
    and (public.organizes_competition(w.competition_id) or public.is_competition_judge(w.competition_id)))
    or (exists (select 1 from project_works w where w.id = p_work and w.competition_id is null) and public.is_platform_admin())
$$;
-- may this work be seen by anybody? its maker chose to show it, said the sentence, and (for a child) a parent agreed
create or replace function public.work_public_ok(w public.project_works) returns boolean
language sql stable security definer set search_path = public as $$
  select w.shown and w.consent_at is not null and w.state in ('sent', 'winner') and (w.parent_ok or not public.is_minor(w.user_id))
$$;
create or replace function public.work_maker_name(w public.project_works) returns text
language sql stable security definer set search_path = public as $$
  select case when w.parent_ok or not public.is_minor(w.user_id)
      then coalesce(nullif(case when public.is_minor(w.user_id) then split_part(trim(p.full_name), ' ', 1) else trim(p.full_name) end, ''), 'A Supademy member')
      else 'A Supademy member' end from profiles p where p.id = w.user_id
$$;

-- the maker writes; the judge's table keeps working, because a sent work gives its entry the address of the work as its link
create or replace function public.save_work(p_comp uuid, p_title text, p_story text, p_pictures text[], p_link text, p_code text, p_consent boolean, p_send boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare w project_works; c competitions; e competition_entries; pics text[]; x text; st text;
begin
  if auth.uid() is null then raise exception 'Log in first'; end if;
  if p_comp is not null then
    select * into c from competitions where id = p_comp;
    select * into e from competition_entries where competition_id = p_comp and user_id = auth.uid();
    if c.id is null or c.kind <> 'project' then raise exception 'This is not a project competition'; end if;
    if e.id is null then raise exception 'Join the competition first'; end if;
    if now() < c.starts_at then raise exception 'The competition has not started yet'; end if;
    if now() > c.ends_at + interval '2 minutes' or c.status <> 'published' or c.results_at is not null then raise exception 'The competition has finished'; end if;
  end if;
  select * into w from project_works where user_id = auth.uid() and competition_id is not distinct from p_comp;
  if w.state = 'winner' then raise exception 'This work has been published, so it no longer changes'; end if;
  pics := array(select trim(v) from unnest(coalesce(p_pictures, '{}')) v where trim(v) <> '');
  if cardinality(pics) > 6 then raise exception 'At most 6 pictures'; end if;
  foreach x in array pics loop if x !~* '^https://[^[:space:]]{4,255}$' and x !~ '^[a-z0-9_-]+/[A-Za-z0-9._/-]{3,200}$' then raise exception 'A picture must be a link that starts with https://, or a file you sent'; end if; end loop;
  if length(trim(coalesce(p_title, ''))) < 2 then raise exception 'Give your work a title'; end if;
  if p_send and length(trim(coalesce(p_story, ''))) < 20 then raise exception 'Tell what you made and how, in a few sentences'; end if;
  if p_send and not coalesce(p_consent, false) then raise exception 'Tick the sentence at the end first'; end if;
  st := case when p_send or w.state = 'sent' then 'sent' else 'draft' end;
  if w.id is null then
    insert into project_works (competition_id, user_id, title, story, pictures, link, code, consent_at, state)
      values (p_comp, auth.uid(), left(trim(p_title), 100), left(trim(coalesce(p_story, '')), 3000), pics, trim(coalesce(p_link, '')), coalesce(p_code, ''), case when coalesce(p_consent, false) then now() end, st) returning * into w;
  else
    update project_works set title = left(trim(p_title), 100), story = left(trim(coalesce(p_story, '')), 3000), pictures = pics, link = trim(coalesce(p_link, '')), code = coalesce(p_code, ''),
      consent_at = case when coalesce(p_consent, false) then coalesce(consent_at, now()) end, state = st, updated_at = now() where id = w.id returning * into w;
  end if;
  if p_comp is not null and p_send then
    perform set_config('askolar.arena', '1', true);
    update competition_entries set link = 'https://supademy.com/#work/' || w.id::text, note = left(trim(coalesce(p_story, '')), 2000), status = case when status = 'joined' then 'submitted' else status end,
      submitted_at = coalesce(submitted_at, now()) where id = e.id;
    perform set_config('askolar.arena', '', true);
  end if;
  return jsonb_build_object('id', w.id, 'state', w.state);
end $$;

-- show it to everybody, or take it back
create or replace function public.show_work(p_work uuid, p_on boolean) returns jsonb
language plpgsql security definer set search_path = public as $$
declare w project_works;
begin
  select * into w from project_works where id = p_work and user_id = auth.uid();
  if w.id is null then raise exception 'This is not your work'; end if;
  if p_on and (w.state = 'draft' or w.consent_at is null) then raise exception 'Send your work first, with the sentence ticked'; end if;
  if p_on and public.is_minor(auth.uid()) and not w.parent_ok then raise exception 'A parent must say yes before a child''s work is shown to everybody'; end if;
  if not p_on and w.state = 'winner' then raise exception 'This work has been published as a winner. Ask the organizers to take it down'; end if;
  update project_works set shown = coalesce(p_on, false), updated_at = now() where id = p_work;
  return jsonb_build_object('shown', coalesce(p_on, false));
end $$;
-- a linked parent says yes (or takes it back) for a child's work
create or replace function public.parent_ok_work(p_work uuid, p_ok boolean) returns void
language plpgsql security definer set search_path = public as $$
declare w project_works;
begin
  select * into w from project_works where id = p_work;
  if w.id is null or not public.is_guardian_of(w.user_id) then raise exception 'Only a linked parent can do this'; end if;
  update project_works set parent_ok = coalesce(p_ok, false), shown = case when coalesce(p_ok, false) then shown else false end, updated_at = now() where id = p_work;
end $$;
-- the works of a child who is linked to me, so that I can read them first
create or replace function public.children_works() returns table (id uuid, user_id uuid, title text, story text, pictures text[], link text, state text, shown boolean, parent_ok boolean, competition_id uuid)
language sql stable security definer set search_path = public as $$
  select w.id, w.user_id, w.title, w.story, w.pictures, w.link, w.state, w.shown, w.parent_ok, w.competition_id from project_works w
   where w.state <> 'draft' and public.is_guardian_of(w.user_id) order by w.updated_at desc limit 50
$$;

-- one work: to everybody if it may be public, to its maker and to the judges always. The code is never part of it.
create or replace function public.get_work(p_work uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare w project_works; mine boolean; judge boolean; n int;
begin
  select * into w from project_works where id = p_work;
  if w.id is null then raise exception 'This work was not found'; end if;
  mine := coalesce(w.user_id = auth.uid(), false); judge := auth.uid() is not null and public.work_may_judge(p_work);
  if not (mine or judge or public.work_public_ok(w)) then raise exception 'This work was not found'; end if;
  select count(*) into n from work_likes where work_id = p_work;
  return jsonb_build_object('id', w.id, 'competition_id', w.competition_id, 'title', w.title, 'story', w.story, 'pictures', to_jsonb(w.pictures), 'link', w.link, 'has_code', w.code <> '',
    'state', w.state, 'shown', w.shown, 'parent_ok', w.parent_ok, 'consent', w.consent_at is not null, 'likes', n, 'liked', exists (select 1 from work_likes where work_id = p_work and user_id = auth.uid()),
    'made_by', case when w.state = 'winner' then w.made_by else public.work_maker_name(w) end, 'mine', mine, 'judge', judge,
    'checks', case when judge then (select count(*) from work_checks where work_id = p_work and ok and tested) end,
    'gives', (select count(*) from build_gives g where g.user_id = w.user_id and g.status = 'accepted'));
end $$;
-- the code of a work: its maker, the judges, and everybody once it has been published as a winner
create or replace function public.get_work_code(p_work uuid) returns text
language plpgsql stable security definer set search_path = public as $$
declare w project_works;
begin
  select * into w from project_works where id = p_work;
  if w.id is null or not (w.state = 'winner' or coalesce(w.user_id = auth.uid(), false) or (auth.uid() is not null and public.work_may_judge(p_work))) then raise exception 'This work was not found'; end if;
  return w.code;
end $$;
-- what may be seen of a round: works that are shown, with maker names as above
create or replace function public.round_works(p_comp uuid) returns table (id uuid, title text, pictures text[], made_by text, likes bigint, state text, liked boolean)
language sql stable security definer set search_path = public as $$
  select w.id, w.title, w.pictures, case when w.state = 'winner' then w.made_by else public.work_maker_name(w) end, (select count(*) from work_likes l where l.work_id = w.id), w.state,
         exists (select 1 from work_likes l where l.work_id = w.id and l.user_id = auth.uid())
    from project_works w where w.competition_id is not distinct from p_comp and public.work_public_ok(w) order by w.state = 'winner' desc, 5 desc, w.published_at desc nulls last, w.updated_at desc limit 200
$$;
create or replace function public.like_work(p_work uuid, p_on boolean) returns bigint
language plpgsql security definer set search_path = public as $$
declare w project_works;
begin
  if auth.uid() is null then raise exception 'Log in to say that you like a work'; end if;
  select * into w from project_works where id = p_work;
  if w.id is null or not public.work_public_ok(w) then raise exception 'This work was not found'; end if;
  if w.user_id = auth.uid() then raise exception 'You cannot like your own work'; end if;
  if coalesce(p_on, true) then insert into work_likes (work_id, user_id) values (p_work, auth.uid()) on conflict do nothing; else delete from work_likes where work_id = p_work and user_id = auth.uid(); end if;
  return (select count(*) from work_likes where work_id = p_work);
end $$;

-- the judges: every work of a round, with how it was checked. No names: a reference.
create or replace function public.work_queue(p_comp uuid) returns table (id uuid, ref text, title text, story text, pictures text[], link text, has_code boolean, consent boolean, state text, ok_checks bigint, my_check boolean, my_tested boolean, mine boolean)
language plpgsql stable security definer set search_path = public as $$
begin
  perform public.arena_may_judge(p_comp);
  return query select w.id, 'W-' || upper(left(md5(w.id::text), 5)), w.title, w.story, w.pictures, w.link, w.code <> '', w.consent_at is not null, w.state,
      (select count(*) from work_checks k where k.work_id = w.id and k.ok and k.tested), (select k.ok from work_checks k where k.work_id = w.id and k.checker_id = auth.uid()),
      (select k.tested from work_checks k where k.work_id = w.id and k.checker_id = auth.uid()), w.user_id = auth.uid()
    from project_works w where w.competition_id = p_comp and w.state <> 'draft' order by w.updated_at;
end $$;
create or replace function public.work_queue_code(p_work uuid) returns text
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.work_may_judge(p_work) then raise exception 'Only the organizers and judges can read this'; end if;
  return (select code from project_works where id = p_work);
end $$;
create or replace function public.check_work(p_work uuid, p_ok boolean, p_tested boolean, p_note text default '') returns jsonb
language plpgsql security definer set search_path = public as $$
declare w project_works;
begin
  select * into w from project_works where id = p_work;
  if w.id is null or not public.work_may_judge(p_work) then raise exception 'Only the organizers and judges can check a work'; end if;
  if w.user_id = auth.uid() then raise exception 'Nobody checks their own work'; end if;
  if w.state = 'draft' then raise exception 'This work has not been sent'; end if;
  insert into work_checks (work_id, checker_id, ok, tested, note) values (p_work, auth.uid(), coalesce(p_ok, false), coalesce(p_tested, false), left(trim(coalesce(p_note, '')), 500))
  on conflict (work_id, checker_id) do update set ok = excluded.ok, tested = excluded.tested, note = excluded.note, at = now();
  return jsonb_build_object('ok_checks', (select count(*) from work_checks where work_id = p_work and ok and tested));
end $$;
-- publish as a winner: two different people have said it is fine and tested it, its maker said the sentence, and the name is fixed now
create or replace function public.publish_work(p_work uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare w project_works;
begin
  select * into w from project_works where id = p_work;
  if w.id is null or not (w.competition_id is not null and public.organizes_competition(w.competition_id)) and not (w.competition_id is null and public.is_platform_admin()) then raise exception 'Only the organizers can publish a work'; end if;
  if w.consent_at is null then raise exception 'Its maker has not ticked the sentence'; end if;
  if w.state = 'winner' then return jsonb_build_object('state', 'winner'); end if;
  if (select count(*) from work_checks where work_id = p_work and ok and tested and checker_id <> w.user_id) < 2 then raise exception 'Two people must check and test it first'; end if;
  if exists (select 1 from work_checks where work_id = p_work and not ok) then raise exception 'Somebody found a problem. Read the notes first'; end if;
  update project_works set state = 'winner', shown = (parent_ok or not public.is_minor(user_id)), made_by = public.work_maker_name(w), published_at = now() where id = p_work;
  perform public.notify(w.user_id, 'work.published', 'Your work is published', w.title, '#work/' || p_work::text);
  return jsonb_build_object('state', 'winner');
end $$;
-- take a published work down (a mistake, a request from its maker or a parent)
create or replace function public.unpublish_work(p_work uuid) returns void
language plpgsql security definer set search_path = public as $$
declare w project_works;
begin
  select * into w from project_works where id = p_work;
  if w.id is null or not ((w.competition_id is not null and public.organizes_competition(w.competition_id)) or public.is_platform_admin() or w.user_id = auth.uid()) then raise exception 'Only the organizers and its maker can take a work down'; end if;
  update project_works set state = 'sent', shown = false, published_at = null, made_by = '' where id = p_work;
end $$;

-- giving back
create or replace function public.give_back(p_kind text, p_ref text, p_note text) returns uuid
language plpgsql security definer set search_path = public as $$
declare id uuid;
begin
  if auth.uid() is null then raise exception 'Log in first'; end if;
  if p_kind not in ('lab', 'puzzle', 'translation', 'lesson_lab', 'fault') then raise exception 'Choose what you gave back'; end if;
  if length(trim(coalesce(p_note, ''))) < 10 then raise exception 'Say in a sentence what you did'; end if;
  if (select count(*) from build_gives where user_id = auth.uid() and at > now() - interval '1 day') >= 10 then raise exception 'That is enough for today. Come back tomorrow'; end if;
  insert into build_gives (user_id, kind, ref, note) values (auth.uid(), p_kind, left(trim(coalesce(p_ref, '')), 300), left(trim(p_note), 500)) returning build_gives.id into id;
  return id;
end $$;
create or replace function public.review_give(p_id uuid, p_ok boolean) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_platform_admin() then raise exception 'Only the Supademy team can do this'; end if;
  update build_gives set status = case when p_ok then 'accepted' else 'declined' end, reviewed_by = auth.uid() where id = p_id;
end $$;
create or replace function public.gives_to_review() returns table (id uuid, kind text, ref text, note text, at timestamptz, who text)
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_platform_admin() then raise exception 'Only the Supademy team can do this'; end if;
  return query select g.id, g.kind, g.ref, g.note, g.at, public.board_name(g.user_id) from build_gives g where g.status = 'new' order by g.at limit 200;
end $$;

revoke all on function public.work_may_judge(uuid), public.work_public_ok(public.project_works), public.work_maker_name(public.project_works), public.save_work(uuid, text, text, text[], text, text, boolean, boolean),
  public.show_work(uuid, boolean), public.parent_ok_work(uuid, boolean), public.children_works(), public.get_work(uuid), public.get_work_code(uuid), public.round_works(uuid), public.like_work(uuid, boolean),
  public.work_queue(uuid), public.work_queue_code(uuid), public.check_work(uuid, boolean, boolean, text), public.publish_work(uuid), public.unpublish_work(uuid), public.give_back(text, text, text),
  public.review_give(uuid, boolean), public.gives_to_review() from public, anon, authenticated;
grant execute on function public.get_work(uuid), public.get_work_code(uuid), public.round_works(uuid) to anon, authenticated, service_role;
grant execute on function public.save_work(uuid, text, text, text[], text, text, boolean, boolean), public.show_work(uuid, boolean), public.parent_ok_work(uuid, boolean), public.children_works(), public.like_work(uuid, boolean),
  public.work_queue(uuid), public.work_queue_code(uuid), public.check_work(uuid, boolean, boolean, text), public.publish_work(uuid), public.unpublish_work(uuid), public.give_back(text, text, text),
  public.review_give(uuid, boolean), public.gives_to_review() to authenticated, service_role;
notify pgrst, 'reload schema';
