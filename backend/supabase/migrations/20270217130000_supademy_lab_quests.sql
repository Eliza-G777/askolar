-- =====================================================================
-- Supademy 1.1, arena, part 2: lab quests. New file, safe to run again. Nothing is deleted or weakened. Needs 20270217120000.
--
-- A lab quest is a round in which every person (or team) gets numbers of their own, so a friend's answer is of no use. The organizer's
-- page makes many versions with their answers; the database gives one to each entry and keeps it. Nobody who takes part can read an answer.
-- An answer is taken only with at least three readings from the lab and a few words on how it was found.
-- Production note: this file is applied by the owner, staging first.
-- =====================================================================

create table if not exists public.quest_versions (
  competition_id uuid not null references public.competitions on delete cascade,
  n              int  not null check (n between 1 and 500),
  given          jsonb not null check (jsonb_typeof(given) = 'object' and length(given::text) <= 2000),   -- what the person sees: the settings of the lab, and the goal
  answer         numeric not null,
  tolerance      numeric not null check (tolerance > 0),
  primary key (competition_id, n)
);
create table if not exists public.quest_given (
  competition_id uuid not null references public.competitions on delete cascade,
  unit           uuid not null,                                       -- the team, or the entry of one person
  n              int  not null,
  at             timestamptz not null default now(),
  primary key (competition_id, unit)
);
create table if not exists public.quest_answers (
  id             uuid primary key default gen_random_uuid(),
  competition_id uuid not null references public.competitions on delete cascade,
  unit           uuid not null,
  user_id        uuid not null references public.profiles on delete cascade,
  value          numeric not null,
  readings       jsonb not null default '[]',
  note           text not null default '' check (length(note) <= 2000),
  facts          jsonb not null default '{}',
  score          numeric not null,
  at             timestamptz not null default now()
);
create index if not exists quest_answers_unit on public.quest_answers (competition_id, unit, at);
create index if not exists quest_answers_user on public.quest_answers (user_id);

alter table public.quest_versions enable row level security;
alter table public.quest_given    enable row level security;
alter table public.quest_answers  enable row level security;
-- the versions with their answers: only whoever runs the round
drop policy if exists "quest versions" on public.quest_versions;
create policy "quest versions" on public.quest_versions for all to authenticated using (public.organizes_competition(competition_id)) with check (public.organizes_competition(competition_id));
drop policy if exists "quest answers read" on public.quest_answers;
create policy "quest answers read" on public.quest_answers for select to authenticated using (user_id = (select auth.uid()) or public.organizes_competition(competition_id));
revoke all on public.quest_versions, public.quest_given, public.quest_answers from anon, authenticated;
grant select, insert, update, delete on public.quest_versions to authenticated;
grant select on public.quest_answers to authenticated;
grant all on public.quest_versions, public.quest_given, public.quest_answers to service_role;

-- once somebody has started, the versions stay as they are; and a quest opens when it has versions
create or replace function public.guard_quest_versions() returns trigger
language plpgsql security definer set search_path = public as $$
declare cid uuid := case when tg_op = 'DELETE' then old.competition_id else new.competition_id end;
begin
  if exists (select 1 from competitions where id = cid) and public.competition_begun(cid) then raise exception 'Someone has started, so the quest can no longer change'; end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
drop trigger if exists quest_versions_guard on public.quest_versions;
create trigger quest_versions_guard before insert or update or delete on public.quest_versions for each row execute function public.guard_quest_versions();
create or replace function public.guard_quest_publish() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.kind = 'quest' and new.status = 'published' and (tg_op = 'INSERT' or old.status is distinct from new.status or old.kind is distinct from new.kind)
    and (new.lab_id = '' or (select count(*) from quest_versions v where v.competition_id = new.id) < 10) then
    raise exception 'Choose the quest first, and make its versions';
  end if;
  return new;
end $$;
drop trigger if exists competitions_quest_publish on public.competitions;
create trigger competitions_quest_publish before insert or update on public.competitions for each row execute function public.guard_quest_publish();

-- may this person work on the quest now? a clear sentence otherwise
create or replace function public.quest_entry(p_comp uuid) returns public.competition_entries
language plpgsql stable security definer set search_path = public as $$
declare c competitions; e competition_entries; why text;
begin
  select * into c from competitions where id = p_comp;
  select * into e from competition_entries where competition_id = p_comp and user_id = auth.uid();
  if c.id is null or e.id is null then raise exception 'Join the competition first'; end if;
  if c.kind <> 'quest' then raise exception 'This is not a lab quest'; end if;
  if not public.entry_begun(e) then raise exception 'Open the challenge first'; end if;
  if now() < c.starts_at then raise exception 'The competition has not started yet'; end if;
  why := public.team_problem(e.team_id, c.id);
  if why is not null then raise exception '%', why; end if;
  return e;
end $$;

-- my version: given once, the least used first, by chance among equals. Never with its answer.
create or replace function public.my_quest(p_comp uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c competitions; e competition_entries; u uuid; g quest_given; v quest_versions; used int;
begin
  e := public.quest_entry(p_comp); u := coalesce(e.team_id, e.id);
  select * into c from competitions where id = p_comp;
  select * into g from quest_given where competition_id = p_comp and unit = u;
  if g.unit is null then
    if now() > c.ends_at or c.status <> 'published' then raise exception 'The competition has finished'; end if;
    perform pg_advisory_xact_lock(hashtext('quest' || p_comp::text));
    insert into quest_given (competition_id, unit, n)
      select p_comp, u, x.n from quest_versions x left join quest_given y on y.competition_id = x.competition_id and y.n = x.n
      where x.competition_id = p_comp group by x.n order by count(y.unit), random() limit 1
      on conflict (competition_id, unit) do nothing;
    select * into g from quest_given where competition_id = p_comp and unit = u;
    if g.unit is null then raise exception 'The quest is not ready yet'; end if;
  end if;
  select * into v from quest_versions where competition_id = p_comp and n = g.n;
  select count(*) into used from quest_answers where competition_id = p_comp and unit = u;
  return jsonb_build_object('given', v.given, 'tries', c.lab_tries, 'used', used, 'best', (select max(score) from quest_answers where competition_id = p_comp and unit = u),
    'last', (select jsonb_build_object('value', a.value, 'readings', a.readings, 'note', a.note, 'score', a.score) from quest_answers a where a.competition_id = p_comp and a.unit = u order by a.at desc limit 1));
end $$;

-- at least three readings at different settings: a list of pairs of numbers
create or replace function public.quest_readings_ok(p jsonb) returns boolean
language sql immutable set search_path = public as $$
  select case when jsonb_typeof(p) is distinct from 'array' or jsonb_array_length(p) not between 3 and 60 then false else
    (select bool_and(case when jsonb_typeof(r) = 'array' and jsonb_array_length(r) = 2 then jsonb_typeof(r->0) = 'number' and jsonb_typeof(r->1) = 'number' else false end) and count(distinct r->0) >= 3 from jsonb_array_elements(p) r) end
$$;
create or replace function public.send_quest(p_comp uuid, p_value numeric, p_readings jsonb, p_note text, p_facts jsonb default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare c competitions; e competition_entries; u uuid; v quest_versions; n int; sc numeric; best numeric; miss numeric;
begin
  e := public.quest_entry(p_comp); u := coalesce(e.team_id, e.id);
  select * into c from competitions where id = p_comp;
  if now() > c.ends_at + interval '2 minutes' or c.status <> 'published' or c.results_at is not null then raise exception 'The competition has finished'; end if;
  if c.minutes is not null and now() > e.started_at + make_interval(mins => c.minutes + 1) then raise exception 'Your time is up'; end if;
  select x.* into v from quest_given g join quest_versions x on x.competition_id = g.competition_id and x.n = g.n where g.competition_id = p_comp and g.unit = u;
  if v.n is null then raise exception 'Open the challenge first'; end if;
  if p_value is null or p_value::text in ('NaN', 'Infinity', '-Infinity') then raise exception 'Type your answer as a number'; end if;
  if not public.quest_readings_ok(p_readings) then raise exception 'Take at least three readings at different settings'; end if;
  if length(trim(coalesce(p_note, ''))) < 40 then raise exception 'Write two sentences about how you found it'; end if;
  perform 1 from competition_entries where competition_id = p_comp and coalesce(team_id, id) = u order by id for update;
  select count(*) into n from quest_answers where competition_id = p_comp and unit = u;
  if n >= c.lab_tries then raise exception 'You have used all % tries', c.lab_tries; end if;
  if exists (select 1 from quest_answers where competition_id = p_comp and unit = u and at > now() - interval '10 seconds') then raise exception 'Wait a few seconds between tries'; end if;
  miss := greatest(0, abs(p_value - v.answer) - v.tolerance);
  sc := greatest(0, round(100 * (1 - miss / (4 * v.tolerance)), 1));
  insert into quest_answers (competition_id, unit, user_id, value, readings, note, facts, score) values (p_comp, u, auth.uid(), p_value, p_readings, left(trim(p_note), 2000), public.arena_facts(p_facts), sc);
  select max(score) into best from quest_answers where competition_id = p_comp and unit = u;
  perform set_config('askolar.arena', '1', true);
  update competition_entries set score = best, max_score = 100, status = 'submitted', submitted_at = case when score is distinct from best or submitted_at is null then now() else submitted_at end
    where competition_id = p_comp and coalesce(team_id, id) = u;
  perform set_config('askolar.arena', '', true);
  return jsonb_build_object('score', sc, 'best', best, 'hit', abs(p_value - v.answer) <= v.tolerance, 'tries_left', c.lab_tries - n - 1);
end $$;

-- for the organizers and judges, without names: every last answer with its readings and words
create or replace function public.quest_work(p_comp uuid) returns table (ref text, value numeric, readings jsonb, note text, facts jsonb, score numeric, tries int)
language plpgsql stable security definer set search_path = public as $$
begin
  perform public.arena_may_judge(p_comp);
  return query select distinct on (a.unit) 'E-' || upper(left(md5(a.unit::text), 5)), a.value, a.readings, a.note, a.facts, a.score, (select count(*)::int from quest_answers z where z.competition_id = p_comp and z.unit = a.unit)
    from quest_answers a where a.competition_id = p_comp order by a.unit, a.score desc, a.at;
end $$;

revoke execute on function public.quest_entry(uuid) from public, anon, authenticated;
revoke execute on function public.my_quest(uuid), public.send_quest(uuid, numeric, jsonb, text, jsonb), public.quest_work(uuid) from public, anon;
grant execute on function public.my_quest(uuid), public.send_quest(uuid, numeric, jsonb, text, jsonb), public.quest_work(uuid) to authenticated, service_role;
notify pgrst, 'reload schema';
