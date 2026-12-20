-- =====================================================================
-- Askolar v3, phase 12: teams, rounds, results and certificates for competitions. Safe to run again.
--
--  • Teams: a competition may be for teams (team_max > 1). Someone makes a team and shares its code; the captain opens
--    the questions and hands in, once, for everyone. Every member keeps an entry, and all of them carry the team's
--    one result, so a team counts once on the boards.
--  • Rounds: a round is a competition linked to the one before it (previous_id), with its own dates, questions and
--    judging. Nobody joins a later round: the organizers send the best of the round before. Points start again in
--    every round; the last round decides.
--  • Results: finish_competition closes a round, checks that everything is judged, and freezes the scores.
--  • Certificates: in the same table as every other certificate, with a code anyone can check. They say what was
--    true when they were issued, also if the competition is deleted later.
--  • Closed here: questions were readable before the clock started; an entrant could leave and join again to get a
--    new clock; questions could change after someone had started; an organizer could compete in their own quiz.
-- Judging, publishing results, sending people on and certificates are all written in the audit log.
-- =====================================================================

-- ---------- Tables ----------
alter table public.competitions add column if not exists team_max int not null default 1;
alter table public.competitions add column if not exists previous_id uuid references public.competitions on delete cascade;
alter table public.competitions add column if not exists results_at timestamptz;   -- set only by finish_competition
alter table public.competitions add column if not exists certs_at timestamptz;     -- set only by issue_competition_certificates
do $$ begin
  alter table public.competitions add constraint competitions_team_max check (team_max between 1 and 10);
exception when duplicate_object then null; end $$;
do $$ begin
  alter table public.competitions add constraint competitions_not_itself check (previous_id is distinct from id);
exception when duplicate_object then null; end $$;
create unique index if not exists competitions_one_next on public.competitions (previous_id) where previous_id is not null;

create table if not exists public.competition_teams (
  id             uuid primary key default gen_random_uuid(),
  competition_id uuid not null references public.competitions on delete cascade,
  name           text not null check (length(trim(name)) between 2 and 40),
  code           text not null unique,
  captain_id     uuid references public.profiles on delete set null,
  school_id      uuid references public.schools on delete set null,
  created_at     timestamptz not null default now()
);
create unique index if not exists competition_teams_name on public.competition_teams (competition_id, lower(trim(name)));
alter table public.competition_entries add column if not exists team_id uuid references public.competition_teams on delete set null;
create index if not exists competition_entries_team on public.competition_entries (team_id);

create or replace function public.in_competition_team(p_team uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from competition_entries where team_id = p_team and user_id = auth.uid())
$$;
alter table public.competition_teams enable row level security;
drop policy if exists "competition teams read" on public.competition_teams;
create policy "competition teams read" on public.competition_teams for select to authenticated using (public.in_competition_team(id) or public.organizes_competition(competition_id));
revoke all on public.competition_teams from anon, authenticated;   -- made and joined only through the functions below
grant select on public.competition_teams to authenticated;
grant all on public.competition_teams to service_role;

-- ---------- What may change, and when ----------
-- an entry has begun when its questions were opened or it was handed in
create or replace function public.entry_begun(e public.competition_entries) returns boolean
language sql immutable as $$ select e.status <> 'joined' or e.answers ? '_started' $$;
create or replace function public.competition_begun(p_comp uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from competition_entries e where e.competition_id = p_comp and public.entry_begun(e))
$$;

create or replace function public.guard_competition() returns trigger
language plpgsql security definer set search_path = public as $$
declare prev competitions;
begin
  if coalesce(current_setting('askolar.compete', true), '') = '1' then return new; end if;   -- the functions below
  if tg_op = 'INSERT' then new.results_at := null; new.certs_at := null;
  else
    new.results_at := old.results_at; new.certs_at := old.certs_at; new.created_at := old.created_at;
    if new.created_by is not null then new.created_by := old.created_by; end if;   -- (it becomes empty when that account is deleted)
    if old.results_at is not null and (new.status <> 'closed' or new.ends_at <> old.ends_at or new.starts_at <> old.starts_at) then raise exception 'The results are published, so the dates and status can no longer change'; end if;
    if (new.kind, new.team_max, new.previous_id) is distinct from (old.kind, old.team_max, old.previous_id) and exists (select 1 from competition_entries where competition_id = old.id) then
      raise exception 'People have joined, so the kind, teams and rounds can no longer change';
    end if;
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
    new.team_max := prev.team_max; new.visibility := prev.visibility; new.school_id := prev.school_id; new.for_schools := prev.for_schools;   -- the same competition, so the same people
  end if;
  return new;
end $$;
drop trigger if exists competitions_guard on public.competitions;
create trigger competitions_guard before insert or update on public.competitions for each row execute function public.guard_competition();

-- later rounds follow the first: who may take part, and the size of the teams
create or replace function public.follow_first_round() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if (new.visibility, new.school_id, new.for_schools, new.team_max) is distinct from (old.visibility, old.school_id, old.for_schools, old.team_max) then
    update competitions set previous_id = new.id where previous_id = new.id;
  end if;
  return null;
end $$;
drop trigger if exists competitions_follow on public.competitions;
create trigger competitions_follow after update on public.competitions for each row execute function public.follow_first_round();

create or replace function public.guard_competition_questions() returns trigger
language plpgsql security definer set search_path = public as $$
declare cid uuid;
begin
  if tg_table_name = 'competition_keys' then select q.competition_id into cid from competition_questions q where q.id = case when tg_op = 'DELETE' then old.question_id else new.question_id end;
  else cid := case when tg_op = 'DELETE' then old.competition_id else new.competition_id end; end if;
  -- when the whole competition is being deleted it is already gone here, and the questions may go too
  if exists (select 1 from competitions where id = cid) and public.competition_begun(cid) then raise exception 'Someone has started, so the questions can no longer change'; end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
drop trigger if exists competition_questions_guard on public.competition_questions;
create trigger competition_questions_guard before insert or update or delete on public.competition_questions for each row execute function public.guard_competition_questions();
drop trigger if exists competition_keys_guard on public.competition_keys;
create trigger competition_keys_guard before insert or update or delete on public.competition_keys for each row execute function public.guard_competition_questions();

-- Questions open only when the clock has started (for a team: when its captain opened them)
drop policy if exists "competition questions read" on public.competition_questions;
create policy "competition questions read" on public.competition_questions for select using (
  public.organizes_competition(competition_id)
  or exists (select 1 from competition_entries e join competitions c on c.id = e.competition_id
             where e.competition_id = competition_questions.competition_id and e.user_id = auth.uid() and public.entry_begun(e) and c.starts_at <= now() and c.status <> 'draft'));
-- Leaving is possible only before the questions are open
drop policy if exists "competition entries remove" on public.competition_entries;
create policy "competition entries remove" on public.competition_entries for delete to authenticated
  using ((public.organizes_competition(competition_id) and exists (select 1 from competitions c where c.id = competition_id and c.results_at is null))
    or (user_id = auth.uid() and not public.entry_begun(competition_entries)));

-- When someone leaves, the team gets a new captain; an empty team goes
create or replace function public.tidy_competition_team() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if old.team_id is null then return null; end if;
  if not exists (select 1 from competition_entries where team_id = old.team_id) then delete from competition_teams where id = old.team_id;
  else update competition_teams t set captain_id = (select e.user_id from competition_entries e where e.team_id = t.id order by e.started_at, e.id limit 1)
    where t.id = old.team_id and (t.captain_id is null or t.captain_id = old.user_id); end if;
  return null;
end $$;
drop trigger if exists competition_entries_tidy on public.competition_entries;
create trigger competition_entries_tidy after delete on public.competition_entries for each row execute function public.tidy_competition_team();

-- ---------- Joining, alone or as a team ----------
create or replace function public.check_can_compete(c public.competitions) returns void
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null or not exists (select 1 from profiles where id = auth.uid()) then raise exception 'Log in or create an account to join'; end if;
  if c.id is null or c.status <> 'published' or not public.competition_visible(c.id) then raise exception 'This competition is not open'; end if;
  if c.ends_at <= now() then raise exception 'This competition has finished'; end if;
  if c.previous_id is not null then raise exception 'People reach this round from the round before'; end if;
  if public.organizes_competition(c.id) then raise exception 'You run this competition, so you cannot compete in it'; end if;
end $$;

create or replace function public.join_competition(p_comp uuid, p_for_school boolean default false) returns uuid
language plpgsql security definer set search_path = public as $$
declare c competitions; eid uuid;
begin
  select * into c from competitions where id = p_comp;
  select id into eid from competition_entries where competition_id = p_comp and user_id = auth.uid();
  if eid is not null then return eid; end if;
  perform public.check_can_compete(c);
  if c.team_max > 1 then raise exception 'This competition is for teams: make a team, or join one with its code'; end if;
  insert into competition_entries (competition_id, user_id, school_id)
  select c.id, p.id, case when p_for_school and c.for_schools then p.school_id end from profiles p where p.id = auth.uid()
  on conflict (competition_id, user_id) do nothing returning id into eid;
  if eid is null then select id into eid from competition_entries where competition_id = c.id and user_id = auth.uid(); end if;
  return eid;
end $$;

create or replace function public.new_team_code() returns text
language sql volatile set search_path = public as $$
  select string_agg(substr('ABCDEFGHJKMNPQRSTUVWXYZ23456789', 1 + get_byte(b, i) % 31, 1), '') from (select uuid_send(gen_random_uuid()) b) r, unnest(array[0, 1, 2, 3, 4, 5, 10, 11]) i
$$;

create or replace function public.create_competition_team(p_comp uuid, p_name text, p_for_school boolean default false) returns uuid
language plpgsql security definer set search_path = public as $$
declare c competitions; tid uuid; sid uuid; nm text := regexp_replace(trim(coalesce(p_name, '')), '\s+', ' ', 'g');
begin
  select * into c from competitions where id = p_comp;
  perform public.check_can_compete(c);
  if c.team_max < 2 then raise exception 'This competition is not for teams'; end if;
  if exists (select 1 from competition_entries where competition_id = c.id and user_id = auth.uid()) then raise exception 'You are already in this competition'; end if;
  if length(nm) not between 2 and 40 then raise exception 'Give the team a name of 2 to 40 letters'; end if;
  if public.has_contact_details(nm) then raise exception 'Please do not share phone numbers or email addresses here'; end if;
  if p_for_school and c.for_schools then select school_id into sid from profiles where id = auth.uid(); end if;
  begin
    insert into competition_teams (competition_id, name, code, captain_id, school_id) values (c.id, nm, public.new_team_code(), auth.uid(), sid) returning id into tid;
  exception when unique_violation then raise exception 'Another team already has this name'; end;
  insert into competition_entries (competition_id, user_id, school_id, team_id) values (c.id, auth.uid(), sid, tid);
  return tid;
end $$;

create or replace function public.join_competition_team(p_code text) returns uuid
language plpgsql security definer set search_path = public as $$
declare t competition_teams; c competitions;
begin
  if auth.uid() is null then raise exception 'Log in or create an account to join'; end if;
  select * into t from competition_teams where code = upper(regexp_replace(coalesce(p_code, ''), '[\s-]', '', 'g')) for update;   -- one at a time, so a team never gets too many
  if t.id is null then raise exception 'No team has this code'; end if;
  select * into c from competitions where id = t.competition_id;
  if exists (select 1 from competition_entries where team_id = t.id and user_id = auth.uid()) then return c.id; end if;
  perform public.check_can_compete(c);
  if exists (select 1 from competition_entries where competition_id = c.id and user_id = auth.uid()) then raise exception 'You are already in this competition'; end if;
  if exists (select 1 from competition_entries e where e.team_id = t.id and public.entry_begun(e)) then raise exception 'This team has already started'; end if;
  if (select count(*) from competition_entries where team_id = t.id) >= c.team_max then raise exception 'This team is full'; end if;
  if t.school_id is not null and t.school_id is distinct from (select school_id from profiles where id = auth.uid()) then raise exception 'This team competes for its school, so only people of that school can join it'; end if;
  insert into competition_entries (competition_id, user_id, school_id, team_id) values (c.id, auth.uid(), t.school_id, t.id);
  if t.captain_id is distinct from auth.uid() then perform notify(t.captain_id, 'competition.team', public.display_name_for(auth.uid(), t.captain_id) || ' joined your team', t.name, '#competition/' || c.id); end if;
  return c.id;
end $$;

-- how one person is shown to another (display_name is always for the person who is asking now)
create or replace function public.display_name_for(p_user uuid, p_viewer uuid) returns text
language sql stable security definer set search_path = public as $$
  select case when v.role = 'admin' or (p.school_id is not null and p.school_id = v.school_id) then p.full_name
    else split_part(trim(p.full_name), ' ', 1) || case when position(' ' in trim(p.full_name)) > 0 then ' ' || left(split_part(trim(p.full_name), ' ', 2), 1) || '.' else '' end end
  from profiles p left join profiles v on v.id = p_viewer where p.id = p_user
$$;

-- my team in a competition: its code (for the captain to share) and who is in it
create or replace function public.my_competition_team(p_comp uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', t.id, 'name', t.name, 'code', t.code, 'school', s.name, 'captain', t.captain_id = auth.uid(),
    'members', (select jsonb_agg(jsonb_build_object('name', public.display_name(e.user_id), 'captain', e.user_id = t.captain_id, 'me', e.user_id = auth.uid()) order by e.user_id <> t.captain_id, e.started_at)
                from competition_entries e where e.team_id = t.id))
  from competition_teams t join competition_entries m on m.team_id = t.id and m.user_id = auth.uid() left join schools s on s.id = t.school_id
  where t.competition_id = p_comp
$$;

create or replace function public.leave_competition(p_comp uuid) returns void
language plpgsql security definer set search_path = public as $$
declare e competition_entries;
begin
  select * into e from competition_entries where competition_id = p_comp and user_id = auth.uid();
  if e.id is null then return; end if;
  if public.entry_begun(e) then raise exception 'You have started, so you can no longer leave'; end if;
  delete from competition_entries where id = e.id;
end $$;

-- ---------- Starting and handing in ----------
-- the rows that share one result: my own, or my team's (then I must be its captain)
create or replace function public.my_entry_rows(p_comp uuid) returns uuid[]
language plpgsql stable security definer set search_path = public as $$
declare e competition_entries;
begin
  select * into e from competition_entries where competition_id = p_comp and user_id = auth.uid();
  if e.id is null then raise exception 'Join the competition first'; end if;
  if e.team_id is null then return array[e.id]; end if;
  if not exists (select 1 from competition_teams where id = e.team_id and captain_id = auth.uid()) then raise exception 'Only the team''s captain can do this'; end if;
  return array(select id from competition_entries where team_id = e.team_id);
end $$;

create or replace function public.start_competition(p_comp uuid) returns timestamptz
language plpgsql security definer set search_path = public as $$
declare e competition_entries; c competitions; ids uuid[];
begin
  select * into c from competitions where id = p_comp;
  select * into e from competition_entries where competition_id = p_comp and user_id = auth.uid() for update;
  if e.id is null then raise exception 'Join the competition first'; end if;
  if public.entry_begun(e) then return e.started_at; end if;
  if now() < c.starts_at then raise exception 'The competition has not started yet'; end if;
  if now() > c.ends_at or c.status <> 'published' then raise exception 'The competition has finished'; end if;
  ids := public.my_entry_rows(p_comp);
  if e.team_id is not null then perform 1 from competition_teams where id = e.team_id for update; ids := public.my_entry_rows(p_comp); end if;   -- nobody joins while it opens
  update competition_entries set started_at = now(), answers = '{"_started":"1"}'::jsonb where id = any(ids);
  return now();
end $$;

create or replace function public.submit_competition(p_comp uuid, p_answers jsonb default '{}', p_link text default '', p_note text default '') returns jsonb
language plpgsql security definer set search_path = public as $$
declare c competitions; e competition_entries; ids uuid[]; sc numeric := 0; mx numeric := 0; q record; lnk text := trim(coalesce(p_link, ''));
begin
  select * into c from competitions where id = p_comp;
  select * into e from competition_entries where competition_id = p_comp and user_id = auth.uid();
  if c.id is null or e.id is null then raise exception 'Join the competition first'; end if;
  ids := public.my_entry_rows(p_comp);
  perform 1 from competition_entries where id = any(ids) order by id for update;
  select * into e from competition_entries where id = e.id;
  if e.status <> 'joined' then raise exception 'You have already handed in'; end if;
  if now() < c.starts_at then raise exception 'The competition has not started yet'; end if;
  if now() > c.ends_at + interval '2 minutes' or c.status <> 'published' then raise exception 'The competition has finished'; end if;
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

-- ---------- Judging ----------
create or replace function public.judge_competition_entry(p_entry uuid, p_score numeric, p_feedback text default '') returns void
language plpgsql security definer set search_path = public as $$
declare e competition_entries; c competitions; m record;
begin
  select * into e from competition_entries where id = p_entry;
  if e.id is null or not public.organizes_competition(e.competition_id) then raise exception 'Only the organizers can judge'; end if;
  select * into c from competitions where id = e.competition_id;
  if c.kind <> 'project' then raise exception 'A quiz is marked by its answers'; end if;
  if c.results_at is not null then raise exception 'The results are published, so the marks can no longer change'; end if;
  if e.status = 'joined' then raise exception 'This entry has not been handed in'; end if;
  if p_score is null or p_score < 0 or p_score > 100 then raise exception 'Give marks from 0 to 100'; end if;
  for m in select * from competition_entries where id = e.id or (e.team_id is not null and team_id = e.team_id) loop
    update competition_entries set score = p_score, max_score = 100, feedback = left(coalesce(p_feedback, ''), 1000), status = 'judged' where id = m.id;
    perform notify(m.user_id, 'competition.judged', 'Your entry was judged', c.title, '#competition/' || c.id);
  end loop;
  perform audit('competition.judge', 'competition_entry', e.id::text, jsonb_build_object('competition', c.title, 'from', e.score, 'to', p_score), c.school_id);
end $$;

-- ---------- Boards: a team counts once ----------
-- one row for each person or team with a result (inside the database only)
create or replace function public.competition_units(p_comp uuid)
returns table (place int, unit uuid, team_id uuid, user_id uuid, school_id uuid, score numeric, max_score numeric, submitted_at timestamptz)
language sql stable security definer set search_path = public as $$
  select (rank() over (order by u.score desc))::int, u.unit, u.team_id, u.user_id, u.school_id, u.score, u.max_score, u.submitted_at
  from (select distinct on (coalesce(e.team_id, e.id)) coalesce(e.team_id, e.id) unit, e.team_id, e.user_id, e.school_id, e.score, e.max_score, e.submitted_at
        from competition_entries e where e.competition_id = p_comp and e.score is not null order by coalesce(e.team_id, e.id), e.id) u
$$;
create or replace function public.competition_board(p_comp uuid)
returns table (rank int, name text, school text, score numeric, max_score numeric, is_me boolean)
language sql stable security definer set search_path = public as $$
  select u.place, case when u.team_id is not null then coalesce(t.name, '') else
      split_part(trim(p.full_name), ' ', 1) || case when position(' ' in trim(p.full_name)) > 0 then ' ' || left(split_part(trim(p.full_name), ' ', 2), 1) || '.' else '' end end,
    s.name, u.score, u.max_score, coalesce(case when u.team_id is not null then public.in_competition_team(u.team_id) else u.user_id = auth.uid() end, false)
  from competition_units(p_comp) u join profiles p on p.id = u.user_id left join competition_teams t on t.id = u.team_id left join schools s on s.id = u.school_id
  where public.competition_visible(p_comp)
  order by u.score desc, u.submitted_at
  limit 50
$$;
create or replace function public.competition_school_board(p_comp uuid)
returns table (rank int, school text, slug text, entrants int, points numeric)
language sql stable security definer set search_path = public as $$
  with r as (select u.school_id, u.score, row_number() over (partition by u.school_id order by u.score desc) n
             from competition_units(p_comp) u where u.school_id is not null and public.competition_visible(p_comp)),
       t as (select school_id, count(*)::int entrants, sum(score) filter (where n <= 5) points from r group by school_id)
  select (rank() over (order by t.points desc))::int, s.name, s.slug, t.entrants, t.points from t join schools s on s.id = t.school_id order by t.points desc limit 20
$$;

-- ---------- Results, the next round, certificates ----------
create or replace function public.finish_competition(p_comp uuid) returns void
language plpgsql security definer set search_path = public as $$
declare c competitions; n int;
begin
  if not public.organizes_competition(p_comp) then raise exception 'Only the organizers can do this'; end if;
  select * into c from competitions where id = p_comp for update;
  if c.results_at is not null then return; end if;
  if c.status = 'draft' then raise exception 'This is still a draft'; end if;
  if c.status = 'published' and c.ends_at > now() then raise exception 'People can still hand in. Wait until it ends, or close it first.'; end if;
  select count(distinct coalesce(team_id, id)) into n from competition_entries where competition_id = c.id and status = 'submitted' and score is null;
  if n > 0 then raise exception 'Some entries are not judged yet (%)', n; end if;
  perform set_config('askolar.compete', '1', true);
  update competitions set status = 'closed', results_at = now() where id = c.id;
  perform set_config('askolar.compete', '', true);
  perform audit('competition.results', 'competition', c.id::text, jsonb_build_object('title', c.title, 'results', (select count(*) from competition_units(c.id))), c.school_id);
  insert into notifications (user_id, kind, title, body, link)
  select user_id, 'competition.results', 'The results are out', c.title, '#competition/' || c.id from competition_entries where competition_id = c.id and score is not null;
end $$;

-- the best p_top places go on to the next round (people or teams; equal scores at the edge all go on)
create or replace function public.advance_competition(p_comp uuid, p_top int) returns int
language plpgsql security definer set search_path = public as $$
declare c competitions; nx competitions; u record; tid uuid; n int := 0; got int;
begin
  if not public.organizes_competition(p_comp) then raise exception 'Only the organizers can do this'; end if;
  select * into c from competitions where id = p_comp;
  select * into nx from competitions where previous_id = p_comp for update;
  if c.results_at is null then raise exception 'Publish the results of this round first'; end if;
  if nx.id is null then raise exception 'Make the next round first'; end if;
  if nx.status <> 'published' or nx.ends_at <= now() then raise exception 'The next round is not open. Publish it first.'; end if;
  if p_top is null or p_top < 1 then raise exception 'Choose how many go on'; end if;
  for u in select * from competition_units(p_comp) where place <= p_top loop
    tid := null;
    if u.team_id is not null then
      select t2.id into tid from competition_teams t1 join competition_teams t2 on t2.competition_id = nx.id and lower(trim(t2.name)) = lower(trim(t1.name)) where t1.id = u.team_id;
      if tid is null then insert into competition_teams (competition_id, name, code, captain_id, school_id) select nx.id, name, public.new_team_code(), captain_id, school_id from competition_teams where id = u.team_id returning id into tid; end if;
    end if;
    with added as (insert into competition_entries (competition_id, user_id, school_id, team_id) select nx.id, e.user_id, e.school_id, tid from competition_entries e
        where e.competition_id = p_comp and (e.id = u.unit or (u.team_id is not null and e.team_id = u.team_id)) on conflict (competition_id, user_id) do nothing returning user_id),
      told as (insert into notifications (user_id, kind, title, body, link) select user_id, 'competition.advanced', 'You are in the next round!', nx.title, '#competition/' || nx.id from added)
    select count(*) into got from added;
    if got > 0 then n := n + 1; end if;
  end loop;
  perform audit('competition.advance', 'competition', p_comp::text, jsonb_build_object('title', c.title, 'to', nx.id, 'top', p_top, 'sent', n), c.school_id);
  return n;
end $$;

-- the rounds of a competition, first to last (for anyone who may see them)
create or replace function public.competition_rounds(p_comp uuid)
returns table (id uuid, round int, title text, kind text, starts_at timestamptz, ends_at timestamptz, status text, results_at timestamptz, mine boolean)
language sql stable security definer set search_path = public as $$
  with recursive up as (select c.id, c.previous_id, 0 n from competitions c where c.id = p_comp union all select c.id, c.previous_id, up.n + 1 from competitions c join up on c.id = up.previous_id where up.n < 50),
    down as (select (select id from up order by n desc limit 1) id, 1 round union all select c.id, down.round + 1 from competitions c join down on c.previous_id = down.id where down.round < 50)
  select c.id, d.round, c.title, c.kind, c.starts_at, c.ends_at, c.status, c.results_at, exists (select 1 from competition_entries e where e.competition_id = c.id and e.user_id = auth.uid())
  from down d join competitions c on c.id = d.id where public.competition_visible(c.id) order by d.round
$$;

alter table public.certificates add column if not exists competition_id uuid references public.competitions on delete set null;
alter table public.certificates add column if not exists title text not null default '';   -- the competition, as it was called
alter table public.certificates add column if not exists place int;                        -- 1, 2 or 3 in the last round
alter table public.certificates add column if not exists team text not null default '';

-- Once, for the whole competition: everyone who handed in, in the furthest round they reached.
-- level 3: a place from 1 to 3 · level 2: took part in the last of several rounds · level 1: took part
create or replace function public.issue_competition_certificates(p_comp uuid) returns int
language plpgsql security definer set search_path = public as $$
declare c competitions; n int;
begin
  if not public.organizes_competition(p_comp) then raise exception 'Only the organizers can do this'; end if;
  select * into c from competitions where id = p_comp for update;
  if exists (select 1 from competitions where previous_id = c.id) then raise exception 'Give the certificates from the last round'; end if;
  if c.results_at is null then raise exception 'Publish the results first'; end if;
  if c.certs_at is not null then return 0; end if;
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
      returning user_id, title),
    told as (insert into notifications (user_id, kind, title, body, link) select user_id, 'competition.certificate', 'You have a new certificate', title, '#certificates' from made)
  select count(*) into n from made;
  perform set_config('askolar.compete', '1', true);
  update competitions set certs_at = now() where id = c.id;
  perform set_config('askolar.compete', '', true);
  perform audit('competition.certificates', 'competition', c.id::text, jsonb_build_object('title', c.title, 'certificates', n), c.school_id);
  return n;
end $$;

-- Checking a code works for both kinds of certificate
create or replace function public.verify_certificate(p_code text) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce((select jsonb_build_object('valid', true, 'full_name', p.full_name, 'subject_id', c.subject_id,
                   'subject_name', coalesce(s.name, 'All subjects'), 'level', c.level, 'issued_at', c.issued_at, 'code', c.code)
                     || case when c.subject_id like 'competition:%' then jsonb_build_object('title', c.title, 'place', c.place, 'team', c.team) else '{}'::jsonb end
                   from certificates c join profiles p on p.id = c.user_id left join subjects s on s.id = c.subject_id
                   where upper(c.code) = upper(trim(p_code))),
                  jsonb_build_object('valid', false))
$$;

-- Deleting a competition is written down
create or replace function public.audit_competition_delete() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  perform audit('competition.delete', 'competition', old.id::text, jsonb_build_object('title', old.title, 'results', old.results_at is not null, 'certificates', old.certs_at is not null), (select id from schools where id = old.school_id));
  return old;
end $$;
drop trigger if exists competitions_audit_delete on public.competitions;
create trigger competitions_audit_delete before delete on public.competitions for each row execute function public.audit_competition_delete();

-- ---------- Permissions ----------
revoke execute on function public.create_competition_team(uuid, text, boolean), public.join_competition_team(text), public.my_competition_team(uuid), public.leave_competition(uuid),
  public.finish_competition(uuid), public.advance_competition(uuid, int), public.issue_competition_certificates(uuid) from public, anon;
grant execute on function public.create_competition_team(uuid, text, boolean), public.join_competition_team(text), public.my_competition_team(uuid), public.leave_competition(uuid),
  public.finish_competition(uuid), public.advance_competition(uuid, int), public.issue_competition_certificates(uuid) to authenticated, service_role;
grant execute on function public.competition_rounds(uuid), public.in_competition_team(uuid), public.entry_begun(public.competition_entries) to anon, authenticated, service_role;
revoke execute on function public.competition_units(uuid), public.check_can_compete(public.competitions), public.new_team_code(), public.my_entry_rows(uuid), public.competition_begun(uuid), public.display_name_for(uuid, uuid),
  public.guard_competition(), public.follow_first_round(), public.guard_competition_questions(), public.tidy_competition_team(), public.audit_competition_delete() from public, anon, authenticated;
notify pgrst, 'reload schema';
