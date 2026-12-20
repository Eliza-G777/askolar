-- =====================================================================
-- Askolar 3.2, stage 2: the Competition Arena. New file, safe to run again. Nothing is deleted or weakened.
--
--  • Public page: competition_public() gives a visitor only public fields (never the answers, the lab's target, the
--    entries or an account id). Boards show a child as "first name + initial"; schools, clubs and teams in full.
--  • Entering: for yourself, for a club you belong to, or for your school (a school can switch this off).
--  • Teams of 3 to 5 (the organizer sets the size). A school's teacher, or a club's leader, confirms a team and
--    names the teacher who coaches it. A school or club team cannot start until it is confirmed.
--  • Rounds: quiz qualifier (marked here), lab challenge (a number checked against the organizer's target),
--    project or hackathon final (judged with a rubric). Send people on by rank, or pick them.
--  • Fair play: questions come in a different order for every entrant; one entry per person; a limit on how fast
--    someone may open quizzes and send lab results; nobody judges their own school or club.
--  • Prizes and sponsors are listed before anyone enters. A winner under 18 gets the prize through their school or a
--    linked parent, never straight to a child. Certificates, profile badges and "Our wins" come with the results.
-- Production note: this file is applied by the owner, staging first.
-- =====================================================================

-- ---------- Small helpers ----------
create or replace function public.arena_short_name(p text) returns text
language sql immutable set search_path = public as $$
  select split_part(trim(coalesce(p, '')), ' ', 1) || case when position(' ' in trim(coalesce(p, ''))) > 0 then ' ' || left(split_part(trim(p), ' ', 2), 1) || '.' else '' end
$$;

-- ---------- Tables and columns ----------
alter table public.schools add column if not exists allow_competitions boolean not null default true;   -- may its students enter for the school?

alter table public.competitions add column if not exists banner_url  text not null default '';
alter table public.competitions add column if not exists eligibility text not null default '';           -- who can enter, in plain words
alter table public.competitions add column if not exists team_min    int  not null default 1;
alter table public.competitions add column if not exists lab_id      text not null default '';           -- the Askolar lab
alter table public.competitions add column if not exists lab_goal    text not null default '';
alter table public.competitions add column if not exists lab_unit    text not null default '';
alter table public.competitions add column if not exists lab_tries   int  not null default 3;
alter table public.competitions drop constraint if exists competitions_kind_check;
alter table public.competitions add constraint competitions_kind_check check (kind in ('quiz', 'project', 'lab'));
do $$ begin
  alter table public.competitions add constraint competitions_banner check (banner_url = '' or banner_url ~ '^https://[^\s]{4,255}$' or banner_url ~ '^/assets/[A-Za-z0-9_./-]{3,200}$');
exception when duplicate_object then null; end $$;
do $$ begin
  alter table public.competitions add constraint competitions_arena_text check (length(eligibility) <= 200 and length(lab_goal) <= 600 and length(lab_unit) <= 20 and length(lab_id) <= 60);
exception when duplicate_object then null; end $$;
do $$ begin
  alter table public.competitions add constraint competitions_team_min check (team_min between 1 and team_max);
exception when duplicate_object then null; end $$;
do $$ begin
  alter table public.competitions add constraint competitions_lab check (lab_tries between 1 and 10);
exception when duplicate_object then null; end $$;

alter table public.competition_entries add column if not exists community_id uuid references public.communities on delete set null;   -- competing for this club
do $$ begin
  alter table public.competition_entries add constraint competition_entries_one_side check (school_id is null or community_id is null);
exception when duplicate_object then null; end $$;
create index if not exists competition_entries_club on public.competition_entries (competition_id, community_id) where community_id is not null;

alter table public.competition_teams add column if not exists community_id uuid references public.communities on delete set null;
alter table public.competition_teams add column if not exists coach_id uuid references public.profiles on delete set null;
alter table public.competition_teams add column if not exists confirmed_at timestamptz;
alter table public.competition_teams add column if not exists confirmed_by uuid references public.profiles on delete set null;
do $$ begin
  alter table public.competition_teams add constraint competition_teams_one_side check (school_id is null or community_id is null);
exception when duplicate_object then null; end $$;

alter table public.badges add column if not exists competition_id uuid references public.competitions on delete set null;
alter table public.badges add column if not exists place int;
create unique index if not exists badges_one_per_competition on public.badges (user_id, competition_id) where competition_id is not null;

-- prizes and sponsors belong to a competition's first round and are listed for everyone
create table if not exists public.competition_prizes (
  id             uuid primary key default gen_random_uuid(),
  competition_id uuid not null references public.competitions on delete cascade,
  place          int not null check (place between 1 and 10),
  title          text not null check (length(trim(title)) between 2 and 120),
  details        text not null default '' check (length(details) <= 300),
  unique (competition_id, place)
);
create table if not exists public.competition_sponsors (
  id             uuid primary key default gen_random_uuid(),
  competition_id uuid not null references public.competitions on delete cascade,
  position       int not null default 0,
  name           text not null check (length(trim(name)) between 2 and 80),
  url            text not null default '' check (url = '' or url ~ '^https://[^\s]{4,255}$'),
  logo_url       text not null default '' check (logo_url = '' or logo_url ~ '^https://[^\s]{4,255}$')
);
create index if not exists competition_sponsors_c on public.competition_sponsors (competition_id, position);

-- the lab challenge's target is kept apart, like the quiz answers, so entrants can never read it
create table if not exists public.competition_lab_keys (
  competition_id uuid primary key references public.competitions on delete cascade,
  target         numeric not null,
  tolerance      numeric not null check (tolerance > 0)
);

-- the rubric a project round is judged by, and what each judge gave
create table if not exists public.competition_criteria (
  id             uuid primary key default gen_random_uuid(),
  competition_id uuid not null references public.competitions on delete cascade,
  position       int not null default 0,
  name           text not null check (length(trim(name)) between 2 and 80),
  details        text not null default '' check (length(details) <= 300),
  points         int not null default 10 check (points between 1 and 100)
);
create index if not exists competition_criteria_c on public.competition_criteria (competition_id, position);
create table if not exists public.competition_judges (
  competition_id uuid not null references public.competitions on delete cascade,
  user_id        uuid not null references public.profiles on delete cascade,
  added_by       uuid references public.profiles on delete set null,
  added_at       timestamptz not null default now(),
  primary key (competition_id, user_id)
);
create table if not exists public.competition_marks (
  entry_id     uuid not null references public.competition_entries on delete cascade,
  judge_id     uuid not null references public.profiles on delete cascade,
  criterion_id uuid not null references public.competition_criteria on delete cascade,
  points       numeric not null check (points >= 0),
  marked_at    timestamptz not null default now(),
  primary key (entry_id, judge_id, criterion_id)
);

-- every start of a quiz and every lab result, for the limits and for the organizers
create table if not exists public.competition_attempts (
  id             uuid primary key default gen_random_uuid(),
  competition_id uuid not null references public.competitions on delete cascade,
  user_id        uuid not null references public.profiles on delete cascade,
  kind           text not null check (kind in ('start', 'lab')),
  value          numeric,
  score          numeric,
  at             timestamptz not null default now()
);
create index if not exists competition_attempts_user on public.competition_attempts (user_id, kind, at desc);

-- prizes won; a winner under 18 never gets one directly
create table if not exists public.competition_awards (
  id             uuid primary key default gen_random_uuid(),
  competition_id uuid not null references public.competitions on delete cascade,
  prize_id       uuid references public.competition_prizes on delete set null,
  prize_title    text not null,
  place          int not null,
  user_id        uuid not null references public.profiles on delete cascade,   -- the person, or the team's captain
  team_id        uuid references public.competition_teams on delete set null,
  route          text not null check (route in ('self', 'school', 'parent', 'hold')),
  school_id      uuid references public.schools on delete set null,
  guardian_id    uuid references public.profiles on delete set null,
  status         text not null default 'to_hand_over' check (status in ('to_hand_over', 'handed_over')),
  handed_at      timestamptz,
  created_at     timestamptz not null default now(),
  unique (competition_id, prize_title, user_id)
);

-- ---------- Row-level security ----------
alter table public.competition_lab_keys enable row level security;
alter table public.competition_prizes   enable row level security;
alter table public.competition_sponsors enable row level security;
alter table public.competition_criteria enable row level security;
alter table public.competition_judges   enable row level security;
alter table public.competition_marks    enable row level security;
alter table public.competition_attempts enable row level security;
alter table public.competition_awards   enable row level security;

create or replace function public.competition_root(p_comp uuid) returns uuid
language sql stable security definer set search_path = public as $$
  with recursive up as (select c.id, c.previous_id, 0 n from competitions c where c.id = p_comp union all select c.id, c.previous_id, up.n + 1 from competitions c join up on c.id = up.previous_id where up.n < 50)
  select id from up where previous_id is null limit 1
$$;
create or replace function public.is_competition_judge(p_comp uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from competition_judges where competition_id = public.competition_root(p_comp) and user_id = auth.uid())
$$;

drop policy if exists "competition lab keys" on public.competition_lab_keys;
create policy "competition lab keys" on public.competition_lab_keys for all to authenticated using (public.organizes_competition(competition_id)) with check (public.organizes_competition(competition_id));
drop policy if exists "competition prizes read" on public.competition_prizes;
create policy "competition prizes read" on public.competition_prizes for select using (public.competition_visible(competition_id));
drop policy if exists "competition prizes write" on public.competition_prizes;
create policy "competition prizes write" on public.competition_prizes for all to authenticated using (public.organizes_competition(competition_id)) with check (public.organizes_competition(competition_id));
drop policy if exists "competition sponsors read" on public.competition_sponsors;
create policy "competition sponsors read" on public.competition_sponsors for select using (public.competition_visible(competition_id));
drop policy if exists "competition sponsors write" on public.competition_sponsors;
create policy "competition sponsors write" on public.competition_sponsors for all to authenticated using (public.organizes_competition(competition_id)) with check (public.organizes_competition(competition_id));
drop policy if exists "competition criteria read" on public.competition_criteria;
create policy "competition criteria read" on public.competition_criteria for select using (public.competition_visible(competition_id));
drop policy if exists "competition criteria write" on public.competition_criteria;
create policy "competition criteria write" on public.competition_criteria for all to authenticated using (public.organizes_competition(competition_id)) with check (public.organizes_competition(competition_id));
drop policy if exists "competition judges read" on public.competition_judges;
create policy "competition judges read" on public.competition_judges for select to authenticated using (user_id = auth.uid() or public.organizes_competition(competition_id));
drop policy if exists "competition marks read" on public.competition_marks;
create policy "competition marks read" on public.competition_marks for select to authenticated using (judge_id = auth.uid() or public.organizes_competition((select e.competition_id from competition_entries e where e.id = entry_id)));
drop policy if exists "competition attempts read" on public.competition_attempts;
create policy "competition attempts read" on public.competition_attempts for select to authenticated using (user_id = auth.uid() or public.organizes_competition(competition_id));
drop policy if exists "competition awards read" on public.competition_awards;
create policy "competition awards read" on public.competition_awards for select to authenticated using (user_id = auth.uid() or guardian_id = auth.uid() or public.organizes_competition(competition_id) or (school_id is not null and public.school_admin_of(school_id)));

revoke all on public.competition_lab_keys, public.competition_prizes, public.competition_sponsors, public.competition_criteria, public.competition_judges, public.competition_marks, public.competition_attempts, public.competition_awards from anon, authenticated;
grant select on public.competition_prizes, public.competition_sponsors, public.competition_criteria to anon, authenticated;
grant select, insert, update, delete on public.competition_lab_keys to authenticated;
grant insert, update, delete on public.competition_prizes, public.competition_sponsors, public.competition_criteria to authenticated;
grant select on public.competition_judges, public.competition_marks, public.competition_attempts, public.competition_awards to authenticated;   -- written only by the functions below
grant all on public.competition_lab_keys, public.competition_prizes, public.competition_sponsors, public.competition_criteria, public.competition_judges, public.competition_marks, public.competition_attempts, public.competition_awards to service_role;

-- prizes and sponsors live on the first round; prizes are frozen once the results are out; the rubric is frozen once anyone has marked
create or replace function public.guard_arena_rows() returns trigger
language plpgsql security definer set search_path = public as $$
declare cid uuid := case when tg_op = 'DELETE' then old.competition_id else new.competition_id end; c competitions;
begin
  select * into c from competitions where id = cid;
  if c.id is null then return case when tg_op = 'DELETE' then old else new end; end if;   -- the whole competition is being deleted
  if tg_table_name in ('competition_prizes', 'competition_sponsors') and c.previous_id is not null then raise exception 'Prizes and sponsors belong to the first round'; end if;
  if tg_table_name = 'competition_prizes' and c.results_at is not null then raise exception 'The results are published, so the prizes can no longer change'; end if;
  if tg_table_name = 'competition_lab_keys' and public.competition_begun(cid) then raise exception 'Someone has started, so the lab challenge can no longer change'; end if;
  if tg_table_name = 'competition_criteria' and exists (select 1 from competition_marks m join competition_entries e on e.id = m.entry_id where e.competition_id = cid) then raise exception 'Judging has started, so the rubric can no longer change'; end if;
  if tg_table_name = 'competition_criteria' and c.results_at is not null then raise exception 'The results are published, so the rubric can no longer change'; end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
drop trigger if exists competition_prizes_guard on public.competition_prizes;
create trigger competition_prizes_guard before insert or update or delete on public.competition_prizes for each row execute function public.guard_arena_rows();
drop trigger if exists competition_sponsors_guard on public.competition_sponsors;
create trigger competition_sponsors_guard before insert or update or delete on public.competition_sponsors for each row execute function public.guard_arena_rows();
drop trigger if exists competition_lab_keys_guard on public.competition_lab_keys;
create trigger competition_lab_keys_guard before insert or update or delete on public.competition_lab_keys for each row execute function public.guard_arena_rows();
drop trigger if exists competition_criteria_guard on public.competition_criteria;
create trigger competition_criteria_guard before insert or update or delete on public.competition_criteria for each row execute function public.guard_arena_rows();

-- ---------- The rules of a round, now with team size, labs and who may change what ----------
create or replace function public.guard_competition() returns trigger
language plpgsql security definer set search_path = public as $$
declare prev competitions;
begin
  if coalesce(current_setting('askolar.compete', true), '') = '1' then return new; end if;   -- the functions of this file and the one before
  if tg_op = 'INSERT' then new.results_at := null; new.certs_at := null;
  else
    new.results_at := old.results_at; new.certs_at := old.certs_at; new.created_at := old.created_at;
    if new.created_by is not null then new.created_by := old.created_by; end if;
    if old.results_at is not null and (new.status <> 'closed' or new.ends_at <> old.ends_at or new.starts_at <> old.starts_at) then raise exception 'The results are published, so the dates and status can no longer change'; end if;
    if (new.kind, new.team_max, new.team_min, new.previous_id) is distinct from (old.kind, old.team_max, old.team_min, old.previous_id) and exists (select 1 from competition_entries where competition_id = old.id) then
      raise exception 'People have joined, so the kind, teams and rounds can no longer change';
    end if;
    if (new.lab_id, new.lab_tries) is distinct from (old.lab_id, old.lab_tries) and public.competition_begun(old.id) then raise exception 'Someone has started, so the lab challenge can no longer change'; end if;
    if new.minutes is distinct from old.minutes and public.competition_begun(old.id) then raise exception 'Someone has started, so the time limit can no longer change'; end if;
    if new.status = 'draft' and old.status <> 'draft' and exists (select 1 from competition_entries where competition_id = old.id) then raise exception 'People have joined, so it cannot become a draft again'; end if;
  end if;
  if tg_op = 'UPDATE' and exists (select 1 from competitions where previous_id = new.id and starts_at < new.ends_at) then raise exception 'The next round starts before this one would end'; end if;
  if new.previous_id is not null and (tg_op = 'INSERT' or new.previous_id is distinct from old.previous_id) then
    select * into prev from competitions where id = new.previous_id;
    if prev.id is null or (auth.uid() is not null and not public.organizes_competition(prev.id)) then raise exception 'Only the organizers can add a round'; end if;
    if prev.certs_at is not null then raise exception 'The certificates are given, so this competition is over'; end if;
  elsif new.previous_id is not null then select * into prev from competitions where id = new.previous_id; end if;
  if prev.id is not null then
    if new.starts_at < least(prev.ends_at, coalesce(prev.results_at, prev.ends_at)) and (tg_op = 'INSERT' or new.starts_at <> old.starts_at or old.previous_id is null) then raise exception 'A round starts after the round before it ends'; end if;
    new.team_max := prev.team_max; new.team_min := prev.team_min; new.visibility := prev.visibility; new.school_id := prev.school_id; new.for_schools := prev.for_schools;   -- the same competition, so the same people
  end if;
  return new;
end $$;
create or replace function public.follow_first_round() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if (new.visibility, new.school_id, new.for_schools, new.team_max, new.team_min) is distinct from (old.visibility, old.school_id, old.for_schools, old.team_max, old.team_min) then
    update competitions set previous_id = new.id where previous_id = new.id;
  end if;
  return null;
end $$;

-- a judge cannot also be an entrant
create or replace function public.check_can_compete(c public.competitions) returns void
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null or not exists (select 1 from profiles where id = auth.uid()) then raise exception 'Log in or create an account to join'; end if;
  if c.id is null or c.status <> 'published' or not public.competition_visible(c.id) then raise exception 'This competition is not open'; end if;
  if c.ends_at <= now() then raise exception 'This competition has finished'; end if;
  if c.previous_id is not null then raise exception 'People reach this round from the round before'; end if;
  if public.organizes_competition(c.id) then raise exception 'You run this competition, so you cannot compete in it'; end if;
  if exists (select 1 from competition_judges j where j.user_id = auth.uid() and j.competition_id = c.id) then raise exception 'You are a judge of this competition, so you cannot compete in it'; end if;
end $$;

-- ---------- Competing for yourself, a club or a school ----------
-- the school or club an entry counts for, after the checks
create or replace function public.competition_side(c public.competitions, p_for text, p_club uuid, out sid uuid, out cid uuid)
language plpgsql stable security definer set search_path = public as $$
declare me profiles; cm communities;
begin
  p_for := coalesce(nullif(trim(p_for), ''), 'self');
  if p_for = 'self' then return; end if;
  if p_for not in ('school', 'club') then raise exception 'Choose to compete for yourself, your club or your school'; end if;
  if not c.for_schools then raise exception 'This competition is for people and teams only, not for schools or clubs'; end if;
  select * into me from profiles where id = auth.uid();
  if p_for = 'school' then
    if me.school_id is null then raise exception 'You are not in a school on Askolar'; end if;
    if not (select allow_competitions from schools where id = me.school_id) then raise exception 'Your school has not allowed competitions yet. Ask a teacher or your school admin.'; end if;
    sid := me.school_id; return;
  end if;
  select * into cm from communities where id = p_club and status = 'active';
  if cm.id is null or not exists (select 1 from community_members m where m.community_id = cm.id and m.user_id = auth.uid()) then raise exception 'Join the club first'; end if;
  if cm.school_id is not null and not (select allow_competitions from schools where id = cm.school_id) then raise exception 'The club''s school has not allowed competitions yet'; end if;
  cid := cm.id;
end $$;

create or replace function public.enter_competition(p_comp uuid, p_for text default 'self', p_club uuid default null) returns uuid
language plpgsql security definer set search_path = public as $$
declare c competitions; eid uuid; s record;
begin
  select * into c from competitions where id = p_comp;
  select id into eid from competition_entries where competition_id = p_comp and user_id = auth.uid();
  if eid is not null then return eid; end if;
  perform public.check_can_compete(c);
  if c.team_max > 1 then raise exception 'This competition is for teams: make a team, or join one with its code'; end if;
  select * into s from public.competition_side(c, p_for, p_club);
  insert into competition_entries (competition_id, user_id, school_id, community_id) values (c.id, auth.uid(), s.sid, s.cid)
  on conflict (competition_id, user_id) do nothing returning id into eid;
  if eid is null then select id into eid from competition_entries where competition_id = c.id and user_id = auth.uid(); end if;
  return eid;
end $$;

-- the old call: "for my school" is a yes or no, and a person with no school simply competes for themselves
create or replace function public.join_competition(p_comp uuid, p_for_school boolean default false) returns uuid
language sql security definer set search_path = public as $$
  select public.enter_competition(p_comp, case when p_for_school and (select school_id from profiles where id = auth.uid()) is not null then 'school' else 'self' end, null)
$$;

create or replace function public.make_competition_team(p_comp uuid, p_name text, p_for text default 'self', p_club uuid default null) returns uuid
language plpgsql security definer set search_path = public as $$
declare c competitions; tid uuid; s record; nm text := regexp_replace(trim(coalesce(p_name, '')), '\s+', ' ', 'g');
begin
  select * into c from competitions where id = p_comp;
  perform public.check_can_compete(c);
  if c.team_max < 2 then raise exception 'This competition is not for teams'; end if;
  if exists (select 1 from competition_entries where competition_id = c.id and user_id = auth.uid()) then raise exception 'You are already in this competition'; end if;
  if length(nm) not between 2 and 40 then raise exception 'Give the team a name of 2 to 40 letters'; end if;
  if public.has_contact_details(nm) then raise exception 'Please do not share phone numbers or email addresses here'; end if;
  select * into s from public.competition_side(c, p_for, p_club);
  begin
    insert into competition_teams (competition_id, name, code, captain_id, school_id, community_id) values (c.id, nm, public.new_team_code(), auth.uid(), s.sid, s.cid) returning id into tid;
  exception when unique_violation then raise exception 'Another team already has this name'; end;
  insert into competition_entries (competition_id, user_id, school_id, community_id, team_id) values (c.id, auth.uid(), s.sid, s.cid, tid);
  return tid;
end $$;
create or replace function public.create_competition_team(p_comp uuid, p_name text, p_for_school boolean default false) returns uuid
language sql security definer set search_path = public as $$
  select public.make_competition_team(p_comp, p_name, case when p_for_school and (select school_id from profiles where id = auth.uid()) is not null then 'school' else 'self' end, null)
$$;

-- joining a team: a school's team is for people of that school, a club's team for that club's members; joining un-confirms it
create or replace function public.join_competition_team(p_code text) returns uuid
language plpgsql security definer set search_path = public as $$
declare t competition_teams; c competitions;
begin
  if auth.uid() is null then raise exception 'Log in or create an account to join'; end if;
  select * into t from competition_teams where code = upper(regexp_replace(coalesce(p_code, ''), '[\s-]', '', 'g')) for update;
  if t.id is null then raise exception 'No team has this code'; end if;
  select * into c from competitions where id = t.competition_id;
  if exists (select 1 from competition_entries where team_id = t.id and user_id = auth.uid()) then return c.id; end if;
  perform public.check_can_compete(c);
  if exists (select 1 from competition_entries where competition_id = c.id and user_id = auth.uid()) then raise exception 'You are already in this competition'; end if;
  if exists (select 1 from competition_entries e where e.team_id = t.id and public.entry_begun(e)) then raise exception 'This team has already started'; end if;
  if (select count(*) from competition_entries where team_id = t.id) >= c.team_max then raise exception 'This team is full'; end if;
  if t.school_id is not null and t.school_id is distinct from (select school_id from profiles where id = auth.uid()) then raise exception 'This team competes for its school, so only people of that school can join it'; end if;
  if t.community_id is not null and not exists (select 1 from community_members m where m.community_id = t.community_id and m.user_id = auth.uid()) then raise exception 'This team competes for a club, so only the members of that club can join it'; end if;
  insert into competition_entries (competition_id, user_id, school_id, community_id, team_id) values (c.id, auth.uid(), t.school_id, t.community_id, t.id);
  if t.confirmed_at is not null then
    update competition_teams set confirmed_at = null, confirmed_by = null where id = t.id;
    if t.coach_id is not null then perform notify(t.coach_id, 'competition.team', 'Your team has a new member: confirm it again', t.name, '#my/challenges/entries/confirm'); end if;
  end if;
  if t.captain_id is distinct from auth.uid() then perform notify(t.captain_id, 'competition.team', public.display_name_for(auth.uid(), t.captain_id) || ' joined your team', t.name, '#competition/' || c.id); end if;
  return c.id;
end $$;

-- when somebody leaves, a confirmed team must be confirmed again
create or replace function public.tidy_competition_team() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if old.team_id is null then return null; end if;
  if not exists (select 1 from competition_entries where team_id = old.team_id) then delete from competition_teams where id = old.team_id;
  else update competition_teams t set confirmed_at = null, confirmed_by = null, captain_id = (select e.user_id from competition_entries e where e.team_id = t.id order by e.started_at, e.id limit 1)
    where t.id = old.team_id and (t.captain_id is null or t.captain_id = old.user_id);
    update competition_teams set confirmed_at = null, confirmed_by = null where id = old.team_id and confirmed_at is not null; end if;
  return null;
end $$;

-- may this person confirm this team? A teacher of its school, the leader of its club, or the Askolar team
create or replace function public.can_confirm_team(t public.competition_teams) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(public.is_platform_admin(), false)
    or (t.school_id is not null and public.staff_in(t.school_id))
    or (t.community_id is not null and exists (select 1 from community_members m where m.community_id = t.community_id and m.user_id = auth.uid() and m.role = 'leader'))
$$;

create or replace function public.confirm_competition_team(p_team uuid, p_coach uuid default null) returns void
language plpgsql security definer set search_path = public as $$
declare t competition_teams; c competitions; n int; coach uuid; cp profiles; home uuid;
begin
  select * into t from competition_teams where id = p_team for update;
  if t.id is null then raise exception 'This team does not exist'; end if;
  select * into c from competitions where id = t.competition_id;
  if t.school_id is null and t.community_id is null then raise exception 'This team competes for itself, so nobody needs to confirm it'; end if;
  if not public.can_confirm_team(t) then raise exception 'Only a teacher of the school, or the leader of the club, can confirm this team'; end if;
  if c.results_at is not null or c.ends_at <= now() then raise exception 'This competition has finished'; end if;
  if exists (select 1 from competition_entries e where e.team_id = t.id and public.entry_begun(e)) then raise exception 'This team has already started'; end if;
  select count(*) into n from competition_entries where team_id = t.id;
  if n < c.team_min then raise exception 'The team needs at least % people (it has %)', c.team_min, n; end if;
  home := coalesce(t.school_id, (select school_id from communities where id = t.community_id));
  coach := coalesce(p_coach, case when (select role from profiles where id = auth.uid()) in ('teacher', 'educator') then auth.uid() end, t.coach_id);
  if coach is null then raise exception 'Choose the teacher who coaches this team'; end if;
  select * into cp from profiles where id = coach;
  if cp.id is null or cp.role not in ('teacher', 'educator') or (home is not null and cp.school_id is distinct from home) then raise exception 'The coach must be a teacher of the team''s school'; end if;
  update competition_teams set coach_id = coach, confirmed_at = now(), confirmed_by = auth.uid() where id = t.id;
  perform notify(t.captain_id, 'competition.team', 'Your team is confirmed', t.name, '#competition/' || c.id);
  if coach <> auth.uid() then perform notify(coach, 'competition.team', 'You coach the team ' || t.name, c.title, '#competition/' || c.id); end if;
  perform audit('competition.team_confirm', 'competition_team', t.id::text, jsonb_build_object('team', t.name, 'competition', c.title, 'coach', coach), home);
end $$;

-- the teams waiting for this person's confirmation (a teacher of the school, or a leader of the club)
create or replace function public.competition_teams_to_confirm()
returns table (team_id uuid, competition_id uuid, competition text, team text, side text, for_name text, members text[], size int, team_min int, team_max int, confirmed boolean, coach text)
language sql stable security definer set search_path = public as $$
  select t.id, c.id, c.title, t.name, case when t.school_id is not null then 'school' else 'club' end, coalesce(s.name, cm.name),
    array(select public.display_name_for(e.user_id, auth.uid()) from competition_entries e where e.team_id = t.id order by e.started_at, e.id),
    (select count(*)::int from competition_entries e where e.team_id = t.id), c.team_min, c.team_max, t.confirmed_at is not null, (select p.full_name from profiles p where p.id = t.coach_id)
  from competition_teams t join competitions c on c.id = t.competition_id left join schools s on s.id = t.school_id left join communities cm on cm.id = t.community_id
  where auth.uid() is not null and (t.school_id is not null or t.community_id is not null) and c.results_at is null and public.can_confirm_team(t)
  order by t.confirmed_at is not null, t.created_at
$$;

-- my team: its code, who is in it, the coach, and whether it is confirmed
create or replace function public.my_competition_team(p_comp uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', t.id, 'name', t.name, 'code', t.code, 'school', s.name, 'club', cm.name, 'captain', t.captain_id = auth.uid(),
    'coach', (select p.full_name from profiles p where p.id = t.coach_id), 'confirmed', t.confirmed_at is not null,
    'needs_confirming', t.school_id is not null or t.community_id is not null, 'min', c.team_min, 'max', c.team_max,
    'members', (select jsonb_agg(jsonb_build_object('name', public.display_name(e.user_id), 'captain', e.user_id = t.captain_id, 'me', e.user_id = auth.uid()) order by e.user_id <> t.captain_id, e.started_at)
                from competition_entries e where e.team_id = t.id))
  from competition_teams t join competitions c on c.id = t.competition_id join competition_entries m on m.team_id = t.id and m.user_id = auth.uid()
    left join schools s on s.id = t.school_id left join communities cm on cm.id = t.community_id
  where t.competition_id = p_comp
$$;

-- the reason a team cannot start yet, or nothing
create or replace function public.team_problem(p_team uuid, p_comp uuid) returns text
language sql stable security definer set search_path = public as $$
  select case when p_team is null then null
    when (select count(*) from competition_entries where team_id = p_team) < c.team_min then 'Your team needs at least ' || c.team_min || ' people before it can start'
    when (t.school_id is not null or t.community_id is not null) and t.confirmed_at is null then 'A teacher of your school, or the leader of your club, has to confirm the team first'
  end
  from competitions c, competition_teams t where c.id = p_comp and t.id = p_team
$$;

-- schools decide whether their students may enter for them
create or replace function public.set_school_competing(p_school uuid, p_allow boolean) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.school_admin_of(p_school) then raise exception 'Only the school''s admins can change this'; end if;
  update schools set allow_competitions = coalesce(p_allow, true) where id = p_school;
  perform audit('school.competing', 'school', p_school::text, jsonb_build_object('allow', coalesce(p_allow, true)), p_school);
end $$;

-- the clubs I may compete for
create or replace function public.my_competition_clubs() returns table (id uuid, name text, school_name text, allowed boolean)
language sql stable security definer set search_path = public as $$
  select c.id, c.name, s.name, coalesce(s.allow_competitions, true)
  from community_members m join communities c on c.id = m.community_id and c.status = 'active' left join schools s on s.id = c.school_id
  where m.user_id = auth.uid() order by c.name
$$;

-- ---------- Fair play: questions in a different order for each entrant, and limits ----------
create or replace function public.competition_my_questions(p_comp uuid)
returns table (id uuid, "position" int, prompt text, options text[], points int)
language sql stable security definer set search_path = public as $$
  select q.id, (row_number() over (order by md5(coalesce(e.team_id, e.id)::text || q.id::text)))::int, q.prompt, q.options, q.points
  from competition_questions q join competitions c on c.id = q.competition_id
    join competition_entries e on e.competition_id = c.id and e.user_id = auth.uid()
  where q.competition_id = p_comp and c.status <> 'draft' and c.starts_at <= now() and public.entry_begun(e)
  order by 2
$$;

create or replace function public.start_competition(p_comp uuid) returns timestamptz
language plpgsql security definer set search_path = public as $$
declare e competition_entries; c competitions; ids uuid[]; why text;
begin
  select * into c from competitions where id = p_comp;
  select * into e from competition_entries where competition_id = p_comp and user_id = auth.uid() for update;
  if e.id is null then raise exception 'Join the competition first'; end if;
  if public.entry_begun(e) then return e.started_at; end if;
  if now() < c.starts_at then raise exception 'The competition has not started yet'; end if;
  if now() > c.ends_at or c.status <> 'published' then raise exception 'The competition has finished'; end if;
  why := public.team_problem(e.team_id, c.id);
  if why is not null then raise exception '%', why; end if;
  if (select count(*) from competition_attempts a where a.user_id = auth.uid() and a.kind = 'start' and a.at > now() - interval '10 minutes') >= 5 then
    raise exception 'You have opened a lot of quizzes in a short time. Wait a few minutes and try again.';
  end if;
  ids := public.my_entry_rows(p_comp);
  if e.team_id is not null then perform 1 from competition_teams where id = e.team_id for update; ids := public.my_entry_rows(p_comp); end if;
  update competition_entries set started_at = now(), answers = '{"_started":"1"}'::jsonb where id = any(ids);
  insert into competition_attempts (competition_id, user_id, kind) values (c.id, auth.uid(), 'start');
  return now();
end $$;

create or replace function public.submit_competition(p_comp uuid, p_answers jsonb default '{}', p_link text default '', p_note text default '') returns jsonb
language plpgsql security definer set search_path = public as $$
declare c competitions; e competition_entries; ids uuid[]; sc numeric := 0; mx numeric := 0; q record; lnk text := trim(coalesce(p_link, '')); why text;
begin
  select * into c from competitions where id = p_comp;
  select * into e from competition_entries where competition_id = p_comp and user_id = auth.uid();
  if c.id is null or e.id is null then raise exception 'Join the competition first'; end if;
  if c.kind = 'lab' then raise exception 'Send your result from the lab challenge page'; end if;
  ids := public.my_entry_rows(p_comp);
  perform 1 from competition_entries where id = any(ids) order by id for update;
  select * into e from competition_entries where id = e.id;
  if e.status <> 'joined' then raise exception 'You have already handed in'; end if;
  if now() < c.starts_at then raise exception 'The competition has not started yet'; end if;
  if now() > c.ends_at + interval '2 minutes' or c.status <> 'published' then raise exception 'The competition has finished'; end if;
  why := public.team_problem(e.team_id, c.id);
  if why is not null then raise exception '%', why; end if;
  if c.kind = 'quiz' then
    if not public.entry_begun(e) then raise exception 'Open the questions first'; end if;
    if c.minutes is not null and now() > e.started_at + make_interval(mins => c.minutes + 1) then raise exception 'Your time is up'; end if;
    for q in select qq.id, qq.points, k.correct from competition_questions qq join competition_keys k on k.question_id = qq.id where qq.competition_id = c.id loop
      mx := mx + q.points;
      if coalesce(p_answers->>q.id::text, '') ~ '^\d$' and (p_answers->>q.id::text)::int = q.correct then sc := sc + q.points; end if;
    end loop;
    update competition_entries set answers = coalesce(p_answers, '{}'), score = sc, max_score = mx, status = 'submitted', submitted_at = now() where id = any(ids);
    return jsonb_build_object('score', sc, 'max_score', mx,
      'rank', (select count(distinct coalesce(x.team_id, x.id)) + 1 from competition_entries x where x.competition_id = c.id and x.score > sc));
  end if;
  if lnk !~* '^https://[^\s]{4,}$' then raise exception 'Add a link to your project (it starts with https://)'; end if;
  update competition_entries set link = left(lnk, 300), note = left(coalesce(p_note, ''), 2000), status = 'submitted', submitted_at = now() where id = any(ids);
  return jsonb_build_object('submitted', true);
end $$;

-- ---------- The lab challenge: a number from an Askolar lab, checked against the organizer's target ----------
-- Full marks inside the tolerance; the marks fall to nothing at five times the tolerance. The best try counts.
create or replace function public.submit_lab_result(p_comp uuid, p_value numeric, p_note text default '') returns jsonb
language plpgsql security definer set search_path = public as $$
declare c competitions; e competition_entries; ids uuid[]; why text; n int; sc numeric; best numeric; miss numeric; k competition_lab_keys;
begin
  select * into c from competitions where id = p_comp;
  select * into e from competition_entries where competition_id = p_comp and user_id = auth.uid();
  if c.id is null or e.id is null then raise exception 'Join the competition first'; end if;
  if c.kind <> 'lab' then raise exception 'This is not a lab challenge'; end if;
  select * into k from competition_lab_keys where competition_id = c.id;
  if k.competition_id is null then raise exception 'The lab challenge is not ready yet'; end if;
  if p_value is null or p_value::text in ('NaN', 'Infinity', '-Infinity') then raise exception 'Type the number you got in the lab'; end if;
  ids := public.my_entry_rows(p_comp);
  perform 1 from competition_entries where id = any(ids) order by id for update;
  select * into e from competition_entries where id = e.id;
  if not public.entry_begun(e) then raise exception 'Open the challenge first'; end if;
  if now() < c.starts_at then raise exception 'The competition has not started yet'; end if;
  if now() > c.ends_at + interval '2 minutes' or c.status <> 'published' or c.results_at is not null then raise exception 'The competition has finished'; end if;
  if c.minutes is not null and now() > e.started_at + make_interval(mins => c.minutes + 1) then raise exception 'Your time is up'; end if;
  why := public.team_problem(e.team_id, c.id);
  if why is not null then raise exception '%', why; end if;
  select count(*) into n from competition_attempts where competition_id = c.id and user_id = auth.uid() and kind = 'lab';
  if n >= c.lab_tries then raise exception 'You have used all % tries', c.lab_tries; end if;
  if exists (select 1 from competition_attempts where competition_id = c.id and user_id = auth.uid() and kind = 'lab' and at > now() - interval '10 seconds') then raise exception 'Wait a few seconds between tries'; end if;
  miss := greatest(0, abs(p_value - k.target) - k.tolerance);
  sc := greatest(0, round(100 * (1 - miss / (4 * k.tolerance)), 1));
  insert into competition_attempts (competition_id, user_id, kind, value, score) values (c.id, auth.uid(), 'lab', p_value, sc);
  best := greatest(coalesce(e.score, 0), sc);
  update competition_entries set score = best, max_score = 100, status = 'submitted', submitted_at = coalesce(submitted_at, now()), note = left(coalesce(p_note, ''), 2000),
    answers = jsonb_build_object('_started', '1', 'tries', n + 1) where id = any(ids);
  return jsonb_build_object('score', sc, 'best', best, 'hit', abs(p_value - k.target) <= k.tolerance, 'tries_left', c.lab_tries - n - 1);
end $$;

-- ---------- Fair play: nobody judges their own school or club ----------
create or replace function public.judge_conflict(p_entry uuid) returns text
language plpgsql stable security definer set search_path = public as $$
declare e competition_entries; c competitions; me profiles;
begin
  select * into e from competition_entries where id = p_entry;
  select * into c from competitions where id = e.competition_id;
  if e.id is null or c.visibility = 'school' then return null; end if;   -- a school's own competition is judged by that school
  select * into me from profiles where id = auth.uid();
  if me.school_id is not null and exists (select 1 from competition_entries x join profiles p on p.id = x.user_id
       where (x.id = e.id or (e.team_id is not null and x.team_id = e.team_id)) and (x.school_id = me.school_id or p.school_id = me.school_id)) then
    return 'This entry is from your own school, so you cannot judge it';
  end if;
  if exists (select 1 from competition_entries x join community_members m on m.community_id = x.community_id and m.user_id = auth.uid()
       where (x.id = e.id or (e.team_id is not null and x.team_id = e.team_id))) then
    return 'This entry is from your own club, so you cannot judge it';
  end if;
  if exists (select 1 from competition_teams t where t.id = e.team_id and t.coach_id = auth.uid()) then return 'You coach this team, so you cannot judge it'; end if;
  return null;
end $$;

create or replace function public.judge_competition_entry(p_entry uuid, p_score numeric, p_feedback text default '') returns void
language plpgsql security definer set search_path = public as $$
declare e competition_entries; c competitions; m record; why text;
begin
  select * into e from competition_entries where id = p_entry;
  if e.id is null or not (public.organizes_competition(e.competition_id) or public.is_competition_judge(e.competition_id)) then raise exception 'Only the organizers and judges can judge'; end if;
  select * into c from competitions where id = e.competition_id;
  if c.kind <> 'project' then raise exception 'A quiz is marked by its answers'; end if;
  if exists (select 1 from competition_criteria where competition_id = c.id) then raise exception 'This round is judged with its rubric'; end if;
  if c.results_at is not null then raise exception 'The results are published, so the marks can no longer change'; end if;
  if e.status = 'joined' then raise exception 'This entry has not been handed in'; end if;
  if p_score is null or p_score < 0 or p_score > 100 then raise exception 'Give marks from 0 to 100'; end if;
  why := public.judge_conflict(e.id);
  if why is not null then raise exception '%', why; end if;
  for m in select * from competition_entries where id = e.id or (e.team_id is not null and team_id = e.team_id) loop
    update competition_entries set score = p_score, max_score = 100, feedback = left(coalesce(p_feedback, ''), 1000), status = 'judged' where id = m.id;
    perform notify(m.user_id, 'competition.judged', 'Your entry was judged', c.title, '#competition/' || c.id);
  end loop;
  perform audit('competition.judge', 'competition_entry', e.id::text, jsonb_build_object('competition', c.title, 'from', e.score, 'to', p_score), c.school_id);
end $$;

-- judging with the rubric: p_scores is {criterion id: points}; the entry's marks are the average of the judges' totals
create or replace function public.judge_competition_rubric(p_entry uuid, p_scores jsonb, p_feedback text default '') returns numeric
language plpgsql security definer set search_path = public as $$
declare e competition_entries; c competitions; k record; v numeric; why text; total numeric; mx numeric; res numeric; first_time boolean; m record;
begin
  select * into e from competition_entries where id = p_entry;
  if e.id is null or not (public.organizes_competition(e.competition_id) or public.is_competition_judge(e.competition_id)) then raise exception 'Only the organizers and judges can judge'; end if;
  select * into c from competitions where id = e.competition_id;
  if c.kind <> 'project' then raise exception 'Only projects are judged with a rubric'; end if;
  if c.results_at is not null then raise exception 'The results are published, so the marks can no longer change'; end if;
  if e.status = 'joined' then raise exception 'This entry has not been handed in'; end if;
  if not exists (select 1 from competition_criteria where competition_id = c.id) then raise exception 'Add the rubric first'; end if;
  why := public.judge_conflict(e.id);
  if why is not null then raise exception '%', why; end if;
  first_time := e.status <> 'judged';
  total := 0; mx := 0;
  for k in select * from competition_criteria where competition_id = c.id order by position, id loop
    if coalesce(p_scores->>k.id::text, '') !~ '^\d+(\.\d+)?$' then raise exception 'Give marks for every part of the rubric (%)', k.name; end if;
    v := (p_scores->>k.id::text)::numeric;
    if v > k.points then raise exception '% is out of % points', k.name, k.points; end if;
    insert into competition_marks (entry_id, judge_id, criterion_id, points) values (e.id, auth.uid(), k.id, v)
    on conflict (entry_id, judge_id, criterion_id) do update set points = excluded.points, marked_at = now();
    total := total + v; mx := mx + k.points;
  end loop;
  select round(avg(t.share), 1) into res from (select 100 * sum(mk.points) / mx as share from competition_marks mk where mk.entry_id = e.id group by mk.judge_id) t;
  for m in select * from competition_entries where id = e.id or (e.team_id is not null and team_id = e.team_id) loop
    update competition_entries set score = res, max_score = 100, feedback = left(coalesce(p_feedback, ''), 1000), status = 'judged' where id = m.id;
    if first_time then perform notify(m.user_id, 'competition.judged', 'Your entry was judged', c.title, '#competition/' || c.id); end if;
  end loop;
  perform audit('competition.judge', 'competition_entry', e.id::text, jsonb_build_object('competition', c.title, 'rubric', true, 'total', total, 'of', mx), c.school_id);
  return res;
end $$;

-- what a judge sees: no names and no schools, only a reference. Entries that would be a conflict are marked.
create or replace function public.competition_judge_queue(p_comp uuid)
returns table (entry uuid, ref text, status text, link text, note text, team boolean, my_total numeric, judges int, score numeric, blocked text)
language sql stable security definer set search_path = public as $$
  select r.id, 'E-' || upper(left(md5(coalesce(r.team_id, r.id)::text), 5)), r.status, r.link, r.note, r.team_id is not null,
    (select sum(m.points) from competition_marks m where m.entry_id = r.id and m.judge_id = auth.uid()),
    (select count(distinct m.judge_id)::int from competition_marks m where m.entry_id = r.id), r.score, public.judge_conflict(r.id)
  from (select distinct on (coalesce(e.team_id, e.id)) e.* from competition_entries e where e.competition_id = p_comp and e.status <> 'joined' order by coalesce(e.team_id, e.id), e.id) r
  join competitions c on c.id = p_comp
  where c.kind = 'project' and (public.organizes_competition(p_comp) or public.is_competition_judge(p_comp))
  order by r.submitted_at
$$;

create or replace function public.add_competition_judge(p_comp uuid, p_username text) returns void
language plpgsql security definer set search_path = public as $$
declare j profiles; c competitions;
begin
  if not public.organizes_competition(p_comp) then raise exception 'Only the organizers can add a judge'; end if;
  select * into c from competitions where id = p_comp;
  select * into j from profiles where lower(username) = lower(trim(coalesce(p_username, '')));
  if j.id is null or j.role not in ('teacher', 'educator', 'admin') then raise exception 'Judges are teachers or Askolar staff. Check the username.'; end if;
  if exists (select 1 from competition_entries e where e.user_id = j.id and public.competition_root(e.competition_id) = public.competition_root(p_comp)) then raise exception 'This person has entered the competition, so they cannot judge it'; end if;
  insert into competition_judges (competition_id, user_id, added_by) values (public.competition_root(p_comp), j.id, auth.uid()) on conflict do nothing;
  perform notify(j.id, 'competition.judge', 'You were asked to judge a competition', c.title, '#my/challenges/organize/' || c.id || '/entries');
  perform audit('competition.judge_add', 'competition', c.id::text, jsonb_build_object('title', c.title, 'judge', j.username), c.school_id);
end $$;
create or replace function public.remove_competition_judge(p_comp uuid, p_user uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.organizes_competition(p_comp) then raise exception 'Only the organizers can remove a judge'; end if;
  delete from competition_judges where competition_id = public.competition_root(p_comp) and user_id = p_user;
end $$;
create or replace function public.competition_judges_for(p_comp uuid) returns table (user_id uuid, full_name text, username text, school_name text)
language sql stable security definer set search_path = public as $$
  select p.id, p.full_name, p.username, s.name from competition_judges j join profiles p on p.id = j.user_id left join schools s on s.id = p.school_id
  where j.competition_id = public.competition_root(p_comp) and public.organizes_competition(p_comp) order by p.full_name
$$;
-- the competitions I judge (as a judge, not as an organizer)
create or replace function public.my_judging() returns table (id uuid, title text, ends_at timestamptz, results_at timestamptz)
language sql stable security definer set search_path = public as $$
  select c.id, c.title, c.ends_at, c.results_at from competitions c
  where c.kind = 'project' and public.competition_root(c.id) in (select j.competition_id from competition_judges j where j.user_id = auth.uid()) and c.status <> 'draft' order by c.ends_at desc
$$;

-- ---------- Boards: people, teams, clubs and schools ----------
create or replace function public.competition_unit_rows(p_comp uuid)
returns table (place int, unit uuid, team_id uuid, user_id uuid, school_id uuid, community_id uuid, score numeric, max_score numeric, submitted_at timestamptz)
language sql stable security definer set search_path = public as $$
  select u.place, u.unit, u.team_id, u.user_id, u.school_id, e.community_id, u.score, u.max_score, u.submitted_at
  from public.competition_units(p_comp) u left join competition_entries e on e.competition_id = p_comp and e.user_id = u.user_id
$$;

create or replace function public.competition_boards(p_comp uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare res jsonb;
begin
  if not public.competition_visible(p_comp) then return jsonb_build_object('people', '[]'::jsonb, 'teams', '[]'::jsonb, 'clubs', '[]'::jsonb, 'schools', '[]'::jsonb); end if;
  with u as (select * from public.competition_unit_rows(p_comp))
  select jsonb_build_object(
    'people', coalesce((select jsonb_agg(x order by (x->>'rank')::int, x->>'name') from (
        select jsonb_build_object('rank', u.place, 'name', public.arena_short_name(p.full_name), 'school', s.name, 'club', case when cm.visibility = 'public' then cm.name end, 'score', u.score, 'max_score', u.max_score, 'is_me', u.user_id = auth.uid()) x
        from u join profiles p on p.id = u.user_id left join schools s on s.id = u.school_id left join communities cm on cm.id = u.community_id where u.team_id is null order by u.place, u.submitted_at limit 50) t), '[]'::jsonb),
    'teams', coalesce((select jsonb_agg(x order by (x->>'rank')::int, x->>'name') from (
        select jsonb_build_object('rank', u.place, 'name', t.name, 'school', s.name, 'club', case when cm.visibility = 'public' then cm.name end, 'score', u.score, 'max_score', u.max_score, 'is_me', public.in_competition_team(t.id)) x
        from u join competition_teams t on t.id = u.team_id left join schools s on s.id = u.school_id left join communities cm on cm.id = u.community_id order by u.place, u.submitted_at limit 50) t2), '[]'::jsonb),
    'clubs', coalesce((select jsonb_agg(x order by (x->>'rank')::int) from (
        select jsonb_build_object('rank', (rank() over (order by r.points desc))::int, 'name', cm.name, 'slug', cm.slug, 'entrants', r.entrants, 'points', r.points) x
        from (select q.community_id, count(*)::int entrants, sum(q.score) filter (where q.n <= 5) points from (select u.community_id, u.score, row_number() over (partition by u.community_id order by u.score desc) n from u where u.community_id is not null) q group by q.community_id) r
        join communities cm on cm.id = r.community_id and cm.visibility = 'public' order by r.points desc limit 20) t3), '[]'::jsonb),
    'schools', coalesce((select jsonb_agg(x order by (x->>'rank')::int) from (
        select jsonb_build_object('rank', (rank() over (order by r.points desc))::int, 'name', s.name, 'slug', s.slug, 'entrants', r.entrants, 'points', r.points) x
        from (select q.school_id, count(*)::int entrants, sum(q.score) filter (where q.n <= 5) points from (select u.school_id, u.score, row_number() over (partition by u.school_id order by u.score desc) n from u where u.school_id is not null) q group by q.school_id) r
        join schools s on s.id = r.school_id order by r.points desc limit 20) t4), '[]'::jsonb)) into res;
  return res;
end $$;

-- the first three places of a competition whose results are out
create or replace function public.competition_winners(p_comp uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('place', u.place, 'kind', case when u.team_id is not null then 'team' else 'person' end,
      'name', case when u.team_id is not null then t.name else public.arena_short_name(p.full_name) end, 'school', s.name, 'club', case when cm.visibility = 'public' then cm.name end, 'score', u.score, 'max_score', u.max_score) order by u.place, u.submitted_at), '[]'::jsonb)
  from public.competition_unit_rows(p_comp) u join profiles p on p.id = u.user_id left join competition_teams t on t.id = u.team_id left join schools s on s.id = u.school_id left join communities cm on cm.id = u.community_id
  where u.place <= 3 and exists (select 1 from competitions c where c.id = p_comp and c.results_at is not null and public.competition_visible(c.id))
$$;

-- ---------- The public page: only public fields, for anyone ----------
create or replace function public.competition_public(p_comp uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare c competitions; s schools; root uuid;
begin
  select * into c from competitions where id = p_comp;
  if c.id is null or c.status = 'draft' or c.visibility <> 'public' then return null; end if;
  select * into s from schools where id = c.school_id;
  root := public.competition_root(c.id);
  return jsonb_build_object('id', c.id, 'root', root, 'title', c.title, 'subject', c.subject, 'kind', c.kind, 'summary', c.summary, 'rules', c.details, 'banner_url', c.banner_url, 'color', c.color,
    'eligibility', c.eligibility, 'starts_at', c.starts_at, 'ends_at', c.ends_at, 'minutes', c.minutes, 'status', c.status, 'results_at', c.results_at, 'certs_at', c.certs_at,
    'team_min', c.team_min, 'team_max', c.team_max, 'for_schools', c.for_schools, 'previous_id', c.previous_id, 'prize', c.prize, 'now', now(),
    'host', case when s.id is null then jsonb_build_object('name', 'Askolar') else jsonb_build_object('name', s.name, 'slug', s.slug) end,
    'lab', case when c.kind = 'lab' then jsonb_build_object('lab_id', c.lab_id, 'goal', c.lab_goal, 'unit', c.lab_unit, 'tries', c.lab_tries) end,   -- never the target
    'entrants', (select count(*) from competition_entries e where e.competition_id = c.id),
    'teams', (select count(*) from competition_teams t where t.competition_id = c.id),
    'schools', (select count(distinct e.school_id) from competition_entries e where e.competition_id = c.id),
    'clubs', (select count(distinct e.community_id) from competition_entries e where e.competition_id = c.id),
    'rounds', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'round', r.round, 'title', r.title, 'kind', r.kind, 'starts_at', r.starts_at, 'ends_at', r.ends_at, 'results_at', r.results_at) order by r.round) from public.competition_rounds(c.id) r), '[]'::jsonb),
    'prizes', coalesce((select jsonb_agg(jsonb_build_object('place', z.place, 'title', z.title, 'details', z.details) order by z.place) from competition_prizes z where z.competition_id = root), '[]'::jsonb),
    'sponsors', coalesce((select jsonb_agg(jsonb_build_object('name', z.name, 'url', z.url, 'logo_url', z.logo_url) order by z.position, z.name) from competition_sponsors z where z.competition_id = root), '[]'::jsonb),
    'rubric', coalesce((select jsonb_agg(jsonb_build_object('name', z.name, 'details', z.details, 'points', z.points) order by z.position, z.id) from competition_criteria z where z.competition_id = c.id), '[]'::jsonb),
    'boards', public.competition_boards(c.id),
    'winners', public.competition_winners(c.id));
end $$;

-- winners of earlier competitions (the last round of each, once its results are out)
create or replace function public.competition_past_winners(p_limit int default 12) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(x order by (x->>'results_at') desc), '[]'::jsonb) from (
    select jsonb_build_object('id', c.id, 'title', c.title, 'subject', c.subject, 'results_at', c.results_at, 'winners', public.competition_winners(c.id)) x
    from competitions c where c.visibility = 'public' and c.status <> 'draft' and c.results_at is not null and not exists (select 1 from competitions n where n.previous_id = c.id)
    order by c.results_at desc limit least(greatest(coalesce(p_limit, 12), 1), 30)) t
$$;

-- "Our wins" for a school or a club's page: top-three places in public competitions, and top-three school or club places
create or replace function public.competition_wins(p_school uuid default null, p_community uuid default null) returns jsonb
language sql stable security definer set search_path = public as $$
  with fin as (select c.id, c.title, c.subject, c.results_at from competitions c
               where c.visibility = 'public' and c.status <> 'draft' and c.results_at is not null and not exists (select 1 from competitions n where n.previous_id = c.id)),
  hit as (
    select f.id, f.title, f.subject, f.results_at, u.place, case when u.team_id is not null then 'team' else 'person' end as as_what,
      case when u.team_id is not null then (select t.name from competition_teams t where t.id = u.team_id) else public.arena_short_name((select p.full_name from profiles p where p.id = u.user_id)) end who
    from fin f cross join lateral public.competition_unit_rows(f.id) u
    where u.place <= 3 and ((p_school is not null and u.school_id = p_school) or (p_community is not null and u.community_id = p_community))
    union all
    select f.id, f.title, f.subject, f.results_at, (b->>'rank')::int, case when p_school is not null then 'school' else 'club' end, b->>'name'
    from fin f cross join lateral jsonb_array_elements(case when p_school is not null then public.competition_boards(f.id)->'schools' else public.competition_boards(f.id)->'clubs' end) b
    where (b->>'rank')::int <= 3 and ((p_school is not null and b->>'slug' = (select slug from schools where id = p_school)) or (p_community is not null and b->>'slug' = (select slug from communities where id = p_community))))
  select coalesce(jsonb_agg(jsonb_build_object('competition_id', r.id, 'title', r.title, 'subject', r.subject, 'date', r.results_at, 'place', r.place, 'as', r.as_what, 'who', r.who) order by r.results_at desc, r.place), '[]'::jsonb)
  from (select * from hit order by results_at desc, place limit 20) r
$$;

-- the old board functions keep working, now through the same rows
create or replace function public.competition_club_board(p_comp uuid)
returns table (rank int, club text, slug text, entrants int, points numeric)
language sql stable security definer set search_path = public as $$
  select (b->>'rank')::int, b->>'name', b->>'slug', (b->>'entrants')::int, (b->>'points')::numeric from jsonb_array_elements(public.competition_boards(p_comp)->'clubs') b
$$;

-- ---------- Sending people on: by rank (the old way) or by the organizer's choice ----------
create or replace function public.advance_one(p_from uuid, p_to uuid, p_unit uuid) returns boolean
language plpgsql security definer set search_path = public as $$
declare u record; nx competitions; tid uuid; got int;
begin
  select * into nx from competitions where id = p_to;
  select * into u from public.competition_units(p_from) where unit = p_unit;
  if u.unit is null then return false; end if;
  if u.team_id is not null then
    select t2.id into tid from competition_teams t1 join competition_teams t2 on t2.competition_id = nx.id and lower(trim(t2.name)) = lower(trim(t1.name)) where t1.id = u.team_id;
    if tid is null then insert into competition_teams (competition_id, name, code, captain_id, school_id, community_id, coach_id, confirmed_at, confirmed_by)
      select nx.id, name, public.new_team_code(), captain_id, school_id, community_id, coach_id, confirmed_at, confirmed_by from competition_teams where id = u.team_id returning id into tid; end if;
  end if;
  with added as (insert into competition_entries (competition_id, user_id, school_id, community_id, team_id) select nx.id, e.user_id, e.school_id, e.community_id, tid from competition_entries e
      where e.competition_id = p_from and (e.id = u.unit or (u.team_id is not null and e.team_id = u.team_id)) on conflict (competition_id, user_id) do nothing returning user_id),
    told as (insert into notifications (user_id, kind, title, body, link) select user_id, 'competition.advanced', 'You are in the next round!', nx.title, '#competition/' || nx.id from added)
  select count(*) into got from added;
  return got > 0;
end $$;

create or replace function public.advance_competition(p_comp uuid, p_top int) returns int
language plpgsql security definer set search_path = public as $$
declare c competitions; nx competitions; u record; n int := 0;
begin
  if not public.organizes_competition(p_comp) then raise exception 'Only the organizers can do this'; end if;
  select * into c from competitions where id = p_comp;
  select * into nx from competitions where previous_id = p_comp for update;
  if c.results_at is null then raise exception 'Publish the results of this round first'; end if;
  if nx.id is null then raise exception 'Make the next round first'; end if;
  if nx.status <> 'published' or nx.ends_at <= now() then raise exception 'The next round is not open. Publish it first.'; end if;
  if p_top is null or p_top < 1 then raise exception 'Choose how many go on'; end if;
  for u in select * from competition_units(p_comp) where place <= p_top loop
    if public.advance_one(p_comp, nx.id, u.unit) then n := n + 1; end if;
  end loop;
  perform audit('competition.advance', 'competition', p_comp::text, jsonb_build_object('title', c.title, 'to', nx.id, 'top', p_top, 'sent', n), c.school_id);
  return n;
end $$;

create or replace function public.advance_competition_pick(p_comp uuid, p_units uuid[]) returns int
language plpgsql security definer set search_path = public as $$
declare c competitions; nx competitions; x uuid; n int := 0;
begin
  if not public.organizes_competition(p_comp) then raise exception 'Only the organizers can do this'; end if;
  select * into c from competitions where id = p_comp;
  select * into nx from competitions where previous_id = p_comp for update;
  if c.results_at is null then raise exception 'Publish the results of this round first'; end if;
  if nx.id is null then raise exception 'Make the next round first'; end if;
  if nx.status <> 'published' or nx.ends_at <= now() then raise exception 'The next round is not open. Publish it first.'; end if;
  if coalesce(array_length(p_units, 1), 0) = 0 then raise exception 'Choose who goes on'; end if;
  foreach x in array p_units loop
    if public.advance_one(p_comp, nx.id, x) then n := n + 1; end if;
  end loop;
  perform audit('competition.advance', 'competition', p_comp::text, jsonb_build_object('title', c.title, 'to', nx.id, 'picked', coalesce(array_length(p_units, 1), 0), 'sent', n), c.school_id);
  return n;
end $$;

-- ---------- Opening and closing a round ----------
create or replace function public.open_competition_round(p_comp uuid) returns void
language plpgsql security definer set search_path = public as $$
declare c competitions;
begin
  if not public.organizes_competition(p_comp) then raise exception 'Only the organizers can do this'; end if;
  select * into c from competitions where id = p_comp for update;
  if c.status = 'published' then return; end if;
  if c.results_at is not null then raise exception 'The results are published, so this round stays closed'; end if;
  if c.kind = 'quiz' and not exists (select 1 from competition_questions where competition_id = c.id) then raise exception 'Add at least one question first'; end if;
  if c.kind = 'lab' and (c.lab_id = '' or trim(c.lab_goal) = '' or not exists (select 1 from competition_lab_keys where competition_id = c.id)) then raise exception 'Choose the lab, describe the goal and set the target first'; end if;
  if c.ends_at <= now() then raise exception 'The end date has already passed. Change the dates first.'; end if;
  update competitions set status = 'published' where id = c.id;
  perform audit('competition.open', 'competition', c.id::text, jsonb_build_object('title', c.title), c.school_id);
end $$;
create or replace function public.close_competition_round(p_comp uuid) returns void
language plpgsql security definer set search_path = public as $$
declare c competitions;
begin
  if not public.organizes_competition(p_comp) then raise exception 'Only the organizers can do this'; end if;
  select * into c from competitions where id = p_comp for update;
  if c.status <> 'published' then raise exception 'This round is not open'; end if;
  update competitions set status = 'closed' where id = c.id;
  perform audit('competition.close', 'competition', c.id::text, jsonb_build_object('title', c.title), c.school_id);
end $$;

-- ---------- Templates: quiz contest, lab challenge, hackathon, or the three-round cup ----------
create or replace function public.competition_from_template(p_template text, p_title text, p_school uuid default null, p_visibility text default 'public', p_starts timestamptz default null,
  p_team_min int default null, p_team_max int default null) returns uuid
language plpgsql security definer set search_path = public as $$
declare t text := lower(trim(coalesce(p_template, ''))); ttl text := left(trim(coalesce(p_title, '')), 100); st timestamptz := coalesce(p_starts, date_trunc('hour', now()) + interval '1 day');
  r1 uuid; r2 uuid; r3 uuid; tmin int := 1; tmax int := 1;
begin
  if auth.uid() is null then raise exception 'Log in first'; end if;
  if t not in ('quiz', 'lab', 'hackathon', 'cup') then raise exception 'Choose quiz contest, lab challenge, hackathon or cup'; end if;
  if length(ttl) < 3 then raise exception 'Give the competition a title (3 letters or more)'; end if;
  if p_visibility not in ('public', 'school') then raise exception 'Choose who can take part'; end if;
  if not public.may_host_competition(p_school, p_visibility) then raise exception 'Only school admins and the Askolar team can run a public competition. Teachers can run one for their own school.'; end if;
  if t = 'hackathon' then tmin := coalesce(p_team_min, 3); tmax := coalesce(p_team_max, 5); else tmin := coalesce(p_team_min, 1); tmax := coalesce(p_team_max, 1); end if;
  if tmin < 1 or tmax < tmin or tmax > 10 then raise exception 'Team sizes go from 1 to 10'; end if;
  if t in ('quiz', 'cup') then
    insert into competitions (title, subject, kind, summary, visibility, school_id, status, minutes, starts_at, ends_at, team_min, team_max, created_by)
    values (case when t = 'cup' then ttl || ' · Qualifier' else ttl end, '', 'quiz', 'Answer the questions before the time runs out.', p_visibility, p_school, 'draft', 20, st, st + interval '3 days', tmin, tmax, auth.uid()) returning id into r1;
  end if;
  if t in ('lab', 'cup') then
    insert into competitions (title, kind, summary, visibility, school_id, status, minutes, starts_at, ends_at, team_min, team_max, created_by, previous_id, lab_goal, lab_tries)
    values (case when t = 'cup' then ttl || ' · Lab challenge' else ttl end, 'lab', 'Reach the target result in an Askolar lab.', p_visibility, p_school, 'draft', 30, st + case when t = 'cup' then interval '5 days' else interval '0 days' end,
      st + case when t = 'cup' then interval '9 days' else interval '7 days' end, tmin, tmax, auth.uid(), case when t = 'cup' then r1 end, '', 3) returning id into r2;
  end if;
  if t in ('hackathon', 'cup') then
    insert into competitions (title, kind, summary, visibility, school_id, status, starts_at, ends_at, team_min, team_max, created_by, previous_id)
    values (case when t = 'cup' then ttl || ' · Final' else ttl end, 'project', 'Build something, share a link, and the judges mark it with the rubric.', p_visibility, p_school, 'draft',
      st + case when t = 'cup' then interval '11 days' else interval '0 days' end, st + case when t = 'cup' then interval '19 days' else interval '14 days' end, tmin, tmax, auth.uid(), case when t = 'cup' then r2 end) returning id into r3;
    insert into competition_criteria (competition_id, position, name, details, points) values
      (r3, 1, 'The idea', 'Is it useful, and is it new?', 30), (r3, 2, 'How well it works', 'Does it do what it says?', 30), (r3, 3, 'Explaining it', 'Is it clear to someone who has not seen it?', 20), (r3, 4, 'Teamwork', 'Did everyone have a part?', 20);
  end if;
  perform audit('competition.template', 'competition', coalesce(r1, r2, r3)::text, jsonb_build_object('title', ttl, 'template', t), p_school);
  return coalesce(r1, r2, r3);
end $$;

-- ---------- Prizes, awards, badges and certificates ----------
-- where a prize goes: an adult gets it; a child's goes through the school, or an active linked parent. Never straight to a child.
create or replace function public.arena_prize_route(p_user uuid, p_school uuid, out route text, out school uuid, out guardian uuid)
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_minor(p_user) then route := 'self'; return; end if;
  school := coalesce(p_school, (select school_id from profiles where id = p_user));
  if school is not null then route := 'school'; return; end if;
  select g.guardian_id into guardian from guardianships g where g.student_id = p_user and g.status = 'active' order by g.created_at limit 1;
  route := case when guardian is not null then 'parent' else 'hold' end;
end $$;

create or replace function public.issue_competition_certificates(p_comp uuid) returns int
language plpgsql security definer set search_path = public as $$
declare c competitions; n int; root uuid; pz record; wu record; rt record; aw int := 0;
begin
  if not public.organizes_competition(p_comp) then raise exception 'Only the organizers can do this'; end if;
  select * into c from competitions where id = p_comp for update;
  if exists (select 1 from competitions where previous_id = c.id) then raise exception 'Give the certificates from the last round'; end if;
  if c.results_at is null then raise exception 'Publish the results first'; end if;
  if c.certs_at is not null then return 0; end if;
  root := public.competition_root(c.id);
  with recursive up as (select x.id, x.previous_id, x.title, 1 back from competitions x where x.id = c.id union all select x.id, x.previous_id, x.title, up.back + 1 from competitions x join up on x.id = up.previous_id),
    info as (select (select up.id from up order by back desc limit 1) root, (select max(back) from up) rounds, (select up.title from up order by back desc limit 1) name),
    best as (select distinct on (e.user_id) e.user_id, up.back, u.place, t.name team
      from up join competition_entries e on e.competition_id = up.id and e.score is not null
      join lateral (select z.place from competition_units(up.id) z where z.unit = coalesce(e.team_id, e.id)) u on true
      left join competition_teams t on t.id = e.team_id order by e.user_id, up.back),
    made as (insert into certificates (user_id, subject_id, level, code, competition_id, title, place, team)
      select b.user_id, 'competition:' || i.root, case when b.back = 1 and b.place <= 3 then 3 when b.back = 1 and i.rounds > 1 then 2 else 1 end,
        'ASK-COMP-' || upper(substr(md5(gen_random_uuid()::text), 1, 10)), c.id, i.name, case when b.back = 1 and b.place <= 3 then b.place end, coalesce(b.team, '')
      from best b, info i where not exists (select 1 from certificates x where x.user_id = b.user_id and x.subject_id = 'competition:' || i.root)
      returning user_id, title, place, level),
    told as (insert into notifications (user_id, kind, title, body, link) select user_id, 'competition.certificate', 'You have a new certificate', title, '#certificates' from made),
    badged as (insert into badges (user_id, name, competition_id, place)
      select m.user_id, case when m.place = 1 then 'Winner' when m.place = 2 then 'Second place' when m.place = 3 then 'Third place' else 'Finalist' end || ': ' || left(m.title, 80), c.id, m.place
      from made m where m.place is not null or m.level = 2 on conflict (user_id, competition_id) where competition_id is not null do nothing returning 1)
  select count(*) into n from made;
  -- prizes: one award for each prize and each winning person or team, routed by age
  for pz in select * from competition_prizes where competition_id = root order by place loop
    for wu in select * from public.competition_unit_rows(c.id) where place = pz.place loop
      select * into rt from public.arena_prize_route(wu.user_id, wu.school_id);
      insert into competition_awards (competition_id, prize_id, prize_title, place, user_id, team_id, route, school_id, guardian_id)
      values (c.id, pz.id, pz.title, pz.place, wu.user_id, wu.team_id, rt.route, rt.school, rt.guardian) on conflict do nothing;
      aw := aw + 1;
      perform notify(wu.user_id, 'competition.prize', 'You won a prize: ' || pz.title, case rt.route when 'self' then 'The organizers will contact you.'
        when 'school' then 'Because you are under 18, your prize goes through your school.' when 'parent' then 'Because you are under 18, your prize goes through your parent.' else 'Because you are under 18, ask a parent to link their account so the prize can reach you.' end, '#my/challenges/entries');
      if rt.guardian is not null then perform notify(rt.guardian, 'competition.prize', 'Your child won a prize: ' || pz.title, c.title, '#my/challenges/entries'); end if;
    end loop;
  end loop;
  perform set_config('askolar.compete', '1', true);
  update competitions set certs_at = now() where id = c.id;
  perform set_config('askolar.compete', '', true);
  perform audit('competition.certificates', 'competition', c.id::text, jsonb_build_object('title', c.title, 'certificates', n, 'awards', aw), c.school_id);
  return n;
end $$;

-- results, certificates and prizes in one step (for a round that is not the last, only the results)
create or replace function public.publish_competition(p_comp uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c competitions; last_round boolean; n int := 0;
begin
  if not public.organizes_competition(p_comp) then raise exception 'Only the organizers can do this'; end if;
  perform public.finish_competition(p_comp);
  select * into c from competitions where id = p_comp;
  last_round := not exists (select 1 from competitions where previous_id = p_comp);
  if last_round and c.certs_at is null then n := public.issue_competition_certificates(p_comp); end if;
  return jsonb_build_object('results', true, 'last_round', last_round, 'certificates', n, 'awards', (select count(*) from competition_awards where competition_id = p_comp));
end $$;

create or replace function public.competition_awards_for(p_comp uuid)
returns table (id uuid, prize text, place int, winner text, team text, route text, school_name text, status text)
language sql stable security definer set search_path = public as $$
  select a.id, a.prize_title, a.place, p.full_name, t.name, a.route, s.name, a.status
  from competition_awards a join profiles p on p.id = a.user_id left join competition_teams t on t.id = a.team_id left join schools s on s.id = a.school_id
  where a.competition_id = p_comp and public.organizes_competition(p_comp) order by a.place, p.full_name
$$;
create or replace function public.mark_competition_award(p_award uuid, p_handed boolean default true) returns void
language plpgsql security definer set search_path = public as $$
declare a competition_awards;
begin
  select * into a from competition_awards where id = p_award;
  if a.id is null or not public.organizes_competition(a.competition_id) then raise exception 'Only the organizers can do this'; end if;
  update competition_awards set status = case when p_handed then 'handed_over' else 'to_hand_over' end, handed_at = case when p_handed then now() end where id = a.id;
  perform audit('competition.award', 'competition', a.competition_id::text, jsonb_build_object('prize', a.prize_title, 'route', a.route, 'handed', p_handed), null);
end $$;
-- prizes that are mine, my child's, or go through my school
create or replace function public.my_competition_awards()
returns table (id uuid, competition_id uuid, competition text, prize text, place int, route text, status text, for_name text)
language sql stable security definer set search_path = public as $$
  select a.id, a.competition_id, c.title, a.prize_title, a.place, a.route, a.status, case when a.user_id = auth.uid() then null else public.arena_short_name(p.full_name) end
  from competition_awards a join competitions c on c.id = a.competition_id join profiles p on p.id = a.user_id
  where a.user_id = auth.uid() or a.guardian_id = auth.uid() or (a.school_id is not null and public.school_admin_of(a.school_id)) order by a.created_at desc
$$;

-- everything an organizer exports: the results of one round
create or replace function public.competition_results_for(p_comp uuid)
returns table (place int, full_name text, username text, team text, school_name text, club_name text, status text, score numeric, max_score numeric, prize text, prize_route text, prize_status text)
language sql stable security definer set search_path = public as $$
  select u.place, p.full_name, p.username, t.name, s.name, cm.name, e.status, u.score, u.max_score, a.prize_title, a.route, a.status
  from competition_entries e join profiles p on p.id = e.user_id
    left join public.competition_unit_rows(p_comp) u on u.unit = coalesce(e.team_id, e.id)
    left join competition_teams t on t.id = e.team_id left join schools s on s.id = e.school_id left join communities cm on cm.id = e.community_id
    left join competition_awards a on a.competition_id = p_comp and (a.user_id = e.user_id or (e.team_id is not null and a.team_id = e.team_id))
  where e.competition_id = p_comp and public.organizes_competition(p_comp) order by u.place nulls last, p.full_name
$$;

-- ---------- Permissions ----------
revoke execute on function public.enter_competition(uuid, text, uuid), public.make_competition_team(uuid, text, text, uuid), public.confirm_competition_team(uuid, uuid),
  public.competition_teams_to_confirm(), public.set_school_competing(uuid, boolean), public.my_competition_clubs(), public.competition_my_questions(uuid),
  public.submit_lab_result(uuid, numeric, text), public.judge_competition_rubric(uuid, jsonb, text), public.competition_judge_queue(uuid), public.add_competition_judge(uuid, text),
  public.remove_competition_judge(uuid, uuid), public.competition_judges_for(uuid), public.my_judging(), public.advance_competition_pick(uuid, uuid[]),
  public.open_competition_round(uuid), public.close_competition_round(uuid), public.competition_from_template(text, text, uuid, text, timestamptz, int, int),
  public.publish_competition(uuid), public.competition_awards_for(uuid), public.mark_competition_award(uuid, boolean), public.my_competition_awards(), public.competition_results_for(uuid) from public, anon;
grant execute on function public.enter_competition(uuid, text, uuid), public.make_competition_team(uuid, text, text, uuid), public.confirm_competition_team(uuid, uuid),
  public.competition_teams_to_confirm(), public.set_school_competing(uuid, boolean), public.my_competition_clubs(), public.competition_my_questions(uuid),
  public.submit_lab_result(uuid, numeric, text), public.judge_competition_rubric(uuid, jsonb, text), public.competition_judge_queue(uuid), public.add_competition_judge(uuid, text),
  public.remove_competition_judge(uuid, uuid), public.competition_judges_for(uuid), public.my_judging(), public.advance_competition_pick(uuid, uuid[]),
  public.open_competition_round(uuid), public.close_competition_round(uuid), public.competition_from_template(text, text, uuid, text, timestamptz, int, int),
  public.publish_competition(uuid), public.competition_awards_for(uuid), public.mark_competition_award(uuid, boolean), public.my_competition_awards(), public.competition_results_for(uuid) to authenticated, service_role;
-- the public page and what it is built from: visitors may call these; each returns public fields only
grant execute on function public.competition_public(uuid), public.competition_boards(uuid), public.competition_past_winners(int), public.competition_wins(uuid, uuid),
  public.competition_club_board(uuid), public.competition_root(uuid) to anon, authenticated, service_role;
-- inside the database only
revoke execute on function public.arena_short_name(text), public.competition_side(public.competitions, text, uuid), public.can_confirm_team(public.competition_teams), public.team_problem(uuid, uuid),
  public.judge_conflict(uuid), public.is_competition_judge(uuid), public.competition_unit_rows(uuid), public.competition_winners(uuid), public.advance_one(uuid, uuid, uuid),
  public.arena_prize_route(uuid, uuid), public.guard_arena_rows() from public, anon, authenticated;
notify pgrst, 'reload schema';
