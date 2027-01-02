-- =====================================================================
-- Supademy 1.1, arena, part 4: fair play with AI. New file, safe to run again. Nothing is deleted or weakened. Needs 20270217120000.
--
--  * A prize place needs a short talk (five minutes, three questions, two judges). A child has a parent or teacher in the room. The person may object, politely, and the
--    organizers decide. A round turns the rule on with talk_rule; prizes are then not given to somebody whose talk has not been held and passed.
--  * A round with prizes is never a four-choice quiz (new rounds only): such questions are answered by an AI in a second.
-- =====================================================================

alter table public.competitions add column if not exists talk_rule boolean not null default false;

create table if not exists public.competition_talks (
  id             uuid primary key default gen_random_uuid(),
  competition_id uuid not null references public.competitions on delete cascade,
  unit           uuid not null,                                   -- the team, or the entry of one person
  scheduled_at   timestamptz,
  judge_a        uuid not null references public.profiles on delete cascade,
  judge_b        uuid not null references public.profiles on delete cascade,
  questions      text[] not null default array['Tell us in your own words what you made, and why.', 'What was the hardest part, and how did you get past it?', 'What would you change if you did it again?'],
  adult          text not null default '' check (length(adult) <= 120),     -- a child: who was in the room
  status         text not null default 'planned' check (status in ('planned', 'done', 'objected')),
  result         text check (result in ('pass', 'again')),
  notes          text not null default '' check (length(notes) <= 1000),
  objection      text not null default '' check (length(objection) <= 1000),
  decided_by     uuid references public.profiles on delete set null,
  decided_at     timestamptz,
  created_at     timestamptz not null default now(),
  check (judge_a <> judge_b),
  unique (competition_id, unit)
);
create index if not exists competition_talks_a on public.competition_talks (judge_a);
create index if not exists competition_talks_b on public.competition_talks (judge_b);
create index if not exists competition_talks_decided_by on public.competition_talks (decided_by);
alter table public.competition_talks enable row level security;
revoke all on public.competition_talks from anon, authenticated;
grant all on public.competition_talks to service_role;

-- has this person or team passed its talk (or does the round not ask for one)?
create or replace function public.talk_ok(p_comp uuid, p_unit uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select not coalesce((select talk_rule from competitions where id = p_comp), false)
    or exists (select 1 from competition_talks t where t.competition_id = p_comp and t.unit = p_unit and t.status = 'done' and t.result = 'pass')
$$;
create or replace function public.guard_award_talk() returns trigger
language plpgsql security definer set search_path = public as $$
declare u uuid := coalesce(new.team_id, (select id from competition_entries where competition_id = new.competition_id and user_id = new.user_id));
begin
  if not public.talk_ok(new.competition_id, u) then raise exception 'A prize place needs a talk first. The talk of % has not been held and passed', public.board_name(new.user_id); end if;
  return new;
end $$;
drop trigger if exists competition_awards_talk on public.competition_awards;
create trigger competition_awards_talk before insert on public.competition_awards for each row execute function public.guard_award_talk();

-- new prize rounds are never four-choice quizzes
create or replace function public.guard_prize_quiz() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is not null and new.kind = 'quiz' and new.status = 'published' and new.created_at >= timestamptz '2027-01-02'
     and (tg_op = 'INSERT' or old.status is distinct from new.status)
     and exists (select 1 from competition_prizes p where p.competition_id = public.competition_root(new.id)) then
    raise exception 'A round with prizes cannot be a four-choice quiz. Use code problems, a lab quest or a project';
  end if;
  return new;
end $$;
drop trigger if exists competitions_prize_quiz on public.competitions;
create trigger competitions_prize_quiz before insert or update on public.competitions for each row execute function public.guard_prize_quiz();

-- judges and organizers plan a talk; two different judges
create or replace function public.plan_talk(p_comp uuid, p_unit uuid, p_at timestamptz, p_a uuid, p_b uuid) returns uuid
language plpgsql security definer set search_path = public as $$
declare id uuid; j uuid;
begin
  if not public.organizes_competition(p_comp) then raise exception 'Only the organizers can plan a talk'; end if;
  if p_a is null or p_b is null or p_a = p_b then raise exception 'Two different judges must be in the talk'; end if;
  foreach j in array array[p_a, p_b] loop
    if not (exists (select 1 from competition_judges cj where cj.competition_id = public.competition_root(p_comp) and cj.user_id = j)
            or exists (select 1 from competitions c where c.id = p_comp and c.created_by = j)) then raise exception 'Both must be judges of this round'; end if;
  end loop;
  if not exists (select 1 from competition_entries e where e.competition_id = p_comp and coalesce(e.team_id, e.id) = p_unit) then raise exception 'That entry is not in this round'; end if;
  if exists (select 1 from competition_entries e where e.competition_id = p_comp and coalesce(e.team_id, e.id) = p_unit and e.user_id in (p_a, p_b)) then raise exception 'Nobody judges their own talk'; end if;
  insert into competition_talks (competition_id, unit, scheduled_at, judge_a, judge_b) values (p_comp, p_unit, p_at, p_a, p_b)
  on conflict (competition_id, unit) do update set scheduled_at = excluded.scheduled_at, judge_a = excluded.judge_a, judge_b = excluded.judge_b where competition_talks.status = 'planned'
  returning competition_talks.id into id;
  if id is null then raise exception 'This talk has been held already'; end if;
  perform public.notify(e.user_id, 'talk.planned', 'A short talk about your work', 'Five minutes, three questions.', '#my/challenges/entries') from competition_entries e where e.competition_id = p_comp and coalesce(e.team_id, e.id) = p_unit;
  return id;
end $$;
-- one of the two judges writes down how it went
create or replace function public.record_talk(p_talk uuid, p_adult text, p_result text, p_notes text default '') returns void
language plpgsql security definer set search_path = public as $$
declare t competition_talks; child boolean;
begin
  select * into t from competition_talks where id = p_talk;
  if t.id is null or auth.uid() not in (t.judge_a, t.judge_b) then raise exception 'Only the two judges of the talk can do this'; end if;
  if t.status = 'done' then raise exception 'This talk is written down already'; end if;
  if p_result not in ('pass', 'again') then raise exception 'Say if it went well (pass) or must be held again'; end if;
  select exists (select 1 from competition_entries e where e.competition_id = t.competition_id and coalesce(e.team_id, e.id) = t.unit and public.is_minor(e.user_id)) into child;
  if child and length(trim(coalesce(p_adult, ''))) < 3 then raise exception 'A child has a parent or teacher in the room. Write who it was'; end if;
  update competition_talks set status = 'done', result = p_result, adult = left(trim(coalesce(p_adult, '')), 120), notes = left(trim(coalesce(p_notes, '')), 1000), decided_by = auth.uid(), decided_at = now() where id = p_talk;
end $$;
-- the person, or a parent, does not agree with how it went
create or replace function public.object_talk(p_talk uuid, p_text text) returns void
language plpgsql security definer set search_path = public as $$
declare t competition_talks;
begin
  select * into t from competition_talks where id = p_talk;
  if t.id is null or not exists (select 1 from competition_entries e where e.competition_id = t.competition_id and coalesce(e.team_id, e.id) = t.unit and (e.user_id = auth.uid() or public.is_guardian_of(e.user_id))) then raise exception 'This is not your talk'; end if;
  if t.status <> 'done' then raise exception 'You can object after the talk has been written down'; end if;
  if length(trim(coalesce(p_text, ''))) < 10 then raise exception 'Say in a few words what you would like the organizers to look at again'; end if;
  update competition_talks set status = 'objected', objection = left(trim(p_text), 1000) where id = p_talk;
  perform public.notify(c.created_by, 'talk.objection', 'A talk was objected to', c.title, '#my/challenges/organize/' || c.id::text) from competitions c where c.id = t.competition_id and c.created_by is not null;
end $$;
-- the organizers decide after an objection (not one of the two judges of the talk)
create or replace function public.resolve_talk(p_talk uuid, p_result text, p_notes text default '') returns void
language plpgsql security definer set search_path = public as $$
declare t competition_talks;
begin
  select * into t from competition_talks where id = p_talk;
  if t.id is null or not public.organizes_competition(t.competition_id) then raise exception 'Only the organizers can do this'; end if;
  if auth.uid() in (t.judge_a, t.judge_b) then raise exception 'Somebody who was in the talk cannot decide about it'; end if;
  if t.status <> 'objected' then raise exception 'Nobody has objected'; end if;
  if p_result not in ('pass', 'again') then raise exception 'Say pass or again'; end if;
  update competition_talks set status = case when p_result = 'pass' then 'done' else 'planned' end, result = case when p_result = 'pass' then 'pass' else null end, notes = left(trim(coalesce(p_notes, t.notes)), 1000), decided_by = auth.uid(), decided_at = now() where id = p_talk;
end $$;
-- what each side may read: the judges and organizers, the people of the entry and their parents
create or replace function public.round_talks(p_comp uuid) returns table (id uuid, unit uuid, who text, scheduled_at timestamptz, status text, result text, judge_a text, judge_b text, mine boolean, adult text, notes text, objection text, child boolean)
language plpgsql stable security definer set search_path = public as $$
declare may boolean := public.organizes_competition(p_comp) or public.is_competition_judge(p_comp);
begin
  return query select t.id, t.unit, (select string_agg(public.board_name(e.user_id), ', ' order by e.id) from competition_entries e where e.competition_id = p_comp and coalesce(e.team_id, e.id) = t.unit),
      t.scheduled_at, t.status, t.result, public.board_name(t.judge_a), public.board_name(t.judge_b), auth.uid() in (t.judge_a, t.judge_b), t.adult, t.notes, t.objection,
      exists (select 1 from competition_entries e where e.competition_id = p_comp and coalesce(e.team_id, e.id) = t.unit and public.is_minor(e.user_id))
    from competition_talks t where t.competition_id = p_comp
     and (may or exists (select 1 from competition_entries e where e.competition_id = p_comp and coalesce(e.team_id, e.id) = t.unit and (e.user_id = auth.uid() or public.is_guardian_of(e.user_id))))
    order by t.scheduled_at nulls last, t.created_at;
end $$;
-- the entries that still need a talk, for the judges (no names: the talk itself is where they meet)
create or replace function public.talks_needed(p_comp uuid) returns table (unit uuid, place int, score numeric, who text)
language plpgsql stable security definer set search_path = public as $$
begin
  perform public.arena_may_judge(p_comp);
  return query select r.unit, r.place, r.score, (select string_agg(public.board_name(e.user_id), ', ' order by e.id) from competition_entries e where e.competition_id = p_comp and coalesce(e.team_id, e.id) = r.unit)
    from public.competition_unit_rows(p_comp) r where not exists (select 1 from competition_talks t where t.competition_id = p_comp and t.unit = r.unit) order by r.place limit 50;
end $$;

revoke all on function public.talk_ok(uuid, uuid), public.guard_award_talk(), public.guard_prize_quiz(), public.plan_talk(uuid, uuid, timestamptz, uuid, uuid), public.record_talk(uuid, text, text, text), public.object_talk(uuid, text),
  public.resolve_talk(uuid, text, text), public.round_talks(uuid), public.talks_needed(uuid) from public, anon, authenticated;
grant execute on function public.plan_talk(uuid, uuid, timestamptz, uuid, uuid), public.record_talk(uuid, text, text, text), public.object_talk(uuid, text), public.resolve_talk(uuid, text, text), public.round_talks(uuid), public.talks_needed(uuid) to authenticated, service_role;
notify pgrst, 'reload schema';
