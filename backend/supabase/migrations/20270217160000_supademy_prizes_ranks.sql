-- =====================================================================
-- Supademy 1.1, prizes and ranks. Run after 20270217150000_supademy_fair_talks.sql. Safe to run again.
--  * what kind of gift a prize is (money, a gift, free lessons, a lab on the front page, a talk with somebody from the field, the school cup);
--    a money prize is shown to the public only when an organizer has recorded that the money is in place
--  * two lines of feedback on every certificate of a competition, and a badge for the best tenth
--  * small extra prizes (best explanation, best in a local language, best first-time school, most helpful person)
--  * ranks by three-month season: bronze, silver, gold, platinum, master; a board of me, my class, or the top
-- =====================================================================

-- ---------- the kind of gift ----------
create table if not exists public.prize_gifts (
  competition_id uuid not null references public.competitions on delete cascade,
  place          int not null check (place between 1 and 10),
  kind           text not null default 'gift' check (kind in ('money', 'gift', 'lessons', 'front_lab', 'talk', 'school_cup')),
  in_place       boolean not null default false,
  recorded_by    uuid references public.profiles on delete set null,
  recorded_at    timestamptz,
  primary key (competition_id, place)
);
create index if not exists prize_gifts_recorded_by on public.prize_gifts (recorded_by);
alter table public.prize_gifts enable row level security;
revoke all on public.prize_gifts from public, anon, authenticated;
grant all on public.prize_gifts to service_role;

create or replace function public.prize_hidden(p_comp uuid, p_place int) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from prize_gifts g where g.competition_id = p_comp and g.place = p_place and g.kind = 'money' and not g.in_place)
$$;
-- the public reads the prizes that may be shown; the organizers read all
drop policy if exists "competition prizes read" on public.competition_prizes;
create policy "competition prizes read" on public.competition_prizes for select
  using (public.competition_visible(competition_id) and (public.organizes_competition(competition_id) or not public.prize_hidden(competition_id, place)));

-- the organizers say what kind a prize is, and whether a money prize is in place
create or replace function public.set_prize_gift(p_comp uuid, p_place int, p_kind text, p_in_place boolean default false) returns void
language plpgsql security definer set search_path = public as $$
declare root uuid := public.competition_root(p_comp);
begin
  if not public.organizes_competition(p_comp) then raise exception 'Only the organizers can do this'; end if;
  if not exists (select 1 from competition_prizes where competition_id = root and place = p_place) then raise exception 'There is no prize at this place'; end if;
  if p_kind not in ('money', 'gift', 'lessons', 'front_lab', 'talk', 'school_cup') then raise exception 'Choose what kind of prize this is'; end if;
  insert into prize_gifts (competition_id, place, kind, in_place, recorded_by, recorded_at) values (root, p_place, p_kind, coalesce(p_in_place, false), auth.uid(), now())
  on conflict (competition_id, place) do update set kind = excluded.kind, in_place = excluded.in_place, recorded_by = excluded.recorded_by, recorded_at = excluded.recorded_at;
end $$;
create or replace function public.prize_gifts_of(p_comp uuid) returns table (place int, kind text, in_place boolean)
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.organizes_competition(p_comp) then return; end if;
  return query select g.place, g.kind, g.in_place from prize_gifts g where g.competition_id = public.competition_root(p_comp) order by g.place;
end $$;

-- ---------- feedback and the best tenth ----------
alter table public.certificates add column if not exists feedback text not null default '' check (length(feedback) <= 600);

create or replace function public.certificate_feedback() returns trigger
language plpgsql security definer set search_path = public as $$
declare r record; n int; solved int; total int; l1 text; l2 text; u uuid;
begin
  if new.competition_id is null or new.feedback <> '' then return new; end if;
  select coalesce(e.team_id, e.id) into u from competition_entries e where e.competition_id = new.competition_id and e.user_id = new.user_id limit 1;
  select count(*) into n from public.competition_units(new.competition_id);
  select * into r from public.competition_units(new.competition_id) z where z.unit = u;
  select count(distinct s.problem_id) filter (where s.accepted), (select count(*) from arena_problems p where p.competition_id = new.competition_id)
    into solved, total from arena_submissions s where s.competition_id = new.competition_id and s.user_id = new.user_id;
  if r.unit is null then
    l1 := 'You took part and finished. Well done.';
  else
    l1 := format('You came %s of %s with %s of %s points.', r.place, n, trim(to_char(r.score, 'FM999990.##')), trim(to_char(r.max_score, 'FM999990.##')));
  end if;
  if coalesce(total, 0) > 0 then l2 := format('You solved %s of %s problems. Try the ones you left on the practice page.', coalesce(solved, 0), total);
  elsif r.unit is not null and r.place * 10 <= n then l2 := 'You were among the best tenth. Explain your way to someone else, it makes it stronger.';
  elsif r.unit is not null and r.place * 2 <= n then l2 := 'You were in the upper half. Look at what you missed and try it once more.';
  else l2 := 'Every round you finish teaches you something. The practice page has the same kind of questions.'; end if;
  new.feedback := l1 || E'\n' || l2;
  return new;
end $$;
drop trigger if exists certificates_feedback on public.certificates;
create trigger certificates_feedback before insert on public.certificates for each row execute function public.certificate_feedback();

create or replace function public.certificate_tenth() returns trigger
language plpgsql security definer set search_path = public as $$
declare r record; n int; u uuid;
begin
  if new.competition_id is null then return null; end if;
  select coalesce(e.team_id, e.id) into u from competition_entries e where e.competition_id = new.competition_id and e.user_id = new.user_id limit 1;
  select count(*) into n from public.competition_units(new.competition_id);
  select * into r from public.competition_units(new.competition_id) z where z.unit = u;
  if r.unit is not null and n >= 10 and r.place * 10 <= n then
    insert into badges (user_id, name, competition_id, place) values (new.user_id, 'Best tenth: ' || left(new.title, 80), new.competition_id, null)
    on conflict (user_id, competition_id) where competition_id is not null do nothing;
  end if;
  return null;
end $$;
drop trigger if exists certificates_tenth on public.certificates;
create trigger certificates_tenth after insert on public.certificates for each row execute function public.certificate_tenth();

-- ---------- small extra prizes ----------
create table if not exists public.competition_extras (
  id             uuid primary key default gen_random_uuid(),
  competition_id uuid not null references public.competitions on delete cascade,
  kind           text not null check (kind in ('explanation', 'language', 'first_school', 'helpful')),
  user_id        uuid references public.profiles on delete cascade,
  school_id      uuid references public.schools on delete cascade,
  note           text not null default '' check (length(note) <= 200),
  given_by       uuid references public.profiles on delete set null,
  created_at     timestamptz not null default now(),
  unique (competition_id, kind),
  check ((kind = 'first_school') = (school_id is not null and user_id is null))
);
create index if not exists competition_extras_user on public.competition_extras (user_id);
create index if not exists competition_extras_school on public.competition_extras (school_id);
create index if not exists competition_extras_given_by on public.competition_extras (given_by);
alter table public.competition_extras enable row level security;
revoke all on public.competition_extras from public, anon, authenticated;
grant all on public.competition_extras to service_role;

create or replace function public.give_extra_prize(p_comp uuid, p_kind text, p_user uuid, p_school uuid, p_note text default '') returns void
language plpgsql security definer set search_path = public as $$
declare root uuid := public.competition_root(p_comp);
begin
  if not public.organizes_competition(p_comp) then raise exception 'Only the organizers can do this'; end if;
  if p_kind not in ('explanation', 'language', 'first_school', 'helpful') then raise exception 'Choose one of the four extra prizes'; end if;
  if p_kind = 'first_school' then
    if p_school is null or not exists (select 1 from schools where id = p_school) then raise exception 'Choose a school'; end if;
    if not exists (select 1 from competition_entries e where e.competition_id in (select id from competitions where public.competition_root(id) = root) and e.school_id = p_school) then raise exception 'This school has nobody in the round'; end if;
    p_user := null;
  else
    if not exists (select 1 from competition_entries e where e.competition_id in (select id from competitions where public.competition_root(id) = root) and e.user_id = p_user) then raise exception 'This person did not take part'; end if;
    p_school := null;
  end if;
  insert into competition_extras (competition_id, kind, user_id, school_id, note, given_by) values (root, p_kind, p_user, p_school, left(trim(coalesce(p_note, '')), 200), auth.uid())
  on conflict (competition_id, kind) do update set user_id = excluded.user_id, school_id = excluded.school_id, note = excluded.note, given_by = excluded.given_by, created_at = now();
  if p_user is not null then perform public.notify(p_user, 'competition.extra', 'A small prize for you', (select title from competitions where id = root), '#my/challenges/entries'); end if;
end $$;

-- everybody reads them once the results are published
create or replace function public.round_extras(p_comp uuid) returns table (kind text, who text, note text)
language plpgsql stable security definer set search_path = public as $$
declare root uuid := public.competition_root(p_comp);
begin
  if not (public.competition_visible(root) and (public.organizes_competition(root) or exists (select 1 from competitions c where c.id = root and c.results_at is not null)
      or exists (select 1 from competitions c where public.competition_root(c.id) = root and c.results_at is not null))) then return; end if;
  return query select x.kind, case when x.user_id is not null then public.board_name(x.user_id) else (select s.name from schools s where s.id = x.school_id) end, x.note
    from competition_extras x where x.competition_id = root order by x.kind;
end $$;

-- the people and schools of a round, for the organizers who choose who gets a small prize
create or replace function public.round_people(p_comp uuid) returns table (user_id uuid, who text, school_id uuid, school text)
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.organizes_competition(p_comp) then return; end if;
  return query select e.user_id, public.board_name(e.user_id), e.school_id, (select sc.name from schools sc where sc.id = e.school_id)
    from competition_entries e where e.competition_id in (select id from competitions where public.competition_root(id) = public.competition_root(p_comp)) order by 2 limit 500;
end $$;

-- who was thanked most for their shown solutions (a hint for "most helpful")
create or replace function public.helpful_candidates(p_comp uuid) returns table (user_id uuid, who text, thanks bigint)
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.organizes_competition(p_comp) then return; end if;
  return query select s.user_id, public.board_name(s.user_id), count(*)::bigint from arena_thanks t join arena_submissions s on s.id = t.submission_id
    where s.competition_id in (select id from competitions where public.competition_root(id) = public.competition_root(p_comp)) group by s.user_id order by 3 desc, 2 limit 5;
end $$;

-- ---------- ranks by season ----------
-- a season is a calendar quarter
create or replace function public.season_start(p_at timestamptz default now()) returns date
language sql immutable as $$ select date_trunc('quarter', p_at)::date $$;
create or replace function public.rank_name(p_points int) returns text
language sql immutable as $$ select case when p_points >= 900 then 'master' when p_points >= 400 then 'platinum' when p_points >= 150 then 'gold' when p_points >= 50 then 'silver' else 'bronze' end $$;
create or replace function public.rank_floor(p_rank text) returns int
language sql immutable as $$ select case p_rank when 'bronze' then 0 when 'silver' then 50 when 'gold' then 150 when 'platinum' then 400 else 900 end $$;

-- 10 points for each problem solved for the first time in the season, 25 for each competition finished
create or replace function public.season_points(p_user uuid, p_start date default public.season_start()) returns int
language sql stable security definer set search_path = public as $$
  select (10 * (select count(distinct s.problem_id) from arena_submissions s where s.user_id = p_user and s.accepted and s.created_at >= p_start and s.created_at < p_start + interval '3 months')
        + 25 * (select count(*) from certificates c where c.user_id = p_user and c.competition_id is not null and c.issued_at >= p_start and c.issued_at < p_start + interval '3 months'))::int
$$;

create or replace function public.my_rank() returns table (season date, points int, rank text, next_rank text, to_next int)
language plpgsql stable security definer set search_path = public as $$
declare st date := public.season_start(); pts int; r text; nx text;
begin
  if auth.uid() is null then raise exception 'Log in first'; end if;
  pts := public.season_points(auth.uid(), st); r := public.rank_name(pts);
  nx := case r when 'bronze' then 'silver' when 'silver' then 'gold' when 'gold' then 'platinum' when 'platinum' then 'master' else null end;
  return query select st, pts, r, nx, case when nx is null then 0 else public.rank_floor(nx) - pts end;
end $$;

-- me, my classmates, or the top; names as each person has chosen (a hidden name stays hidden)
create or replace function public.season_board(p_scope text default 'me') returns table (place int, who text, points int, rank text, is_me boolean)
language plpgsql stable security definer set search_path = public as $$
declare st date := public.season_start();
begin
  if auth.uid() is null then raise exception 'Log in first'; end if;
  if p_scope not in ('me', 'class', 'top') then raise exception 'Choose me, my class or the top'; end if;
  return query
    with pool as (
      select auth.uid() as u where p_scope = 'me'
      union select m2.user_id from class_members m1 join class_members m2 on m2.class_id = m1.class_id where p_scope = 'class' and m1.user_id = auth.uid()
      union (select s.user_id from arena_submissions s where p_scope = 'top' and s.accepted and s.created_at >= st group by s.user_id order by count(distinct s.problem_id) desc limit 200)
      union select auth.uid() where p_scope in ('class', 'top')),
    pts as (select pool.u, public.season_points(pool.u, st) p from pool)
    select (row_number() over (order by p desc, u))::int, case when u = auth.uid() then 'You' else public.board_name(u) end, p, public.rank_name(p), u = auth.uid()
    from pts order by p desc, u limit case when p_scope = 'top' then 20 else 50 end;
end $$;

revoke all on function public.prize_hidden(uuid, int), public.set_prize_gift(uuid, int, text, boolean), public.prize_gifts_of(uuid), public.certificate_feedback(), public.certificate_tenth(),
  public.give_extra_prize(uuid, text, uuid, uuid, text), public.round_extras(uuid), public.helpful_candidates(uuid), public.round_people(uuid), public.season_points(uuid, date), public.my_rank(), public.season_board(text) from public, anon, authenticated;
grant execute on function public.prize_hidden(uuid, int) to anon, authenticated, service_role;
grant execute on function public.set_prize_gift(uuid, int, text, boolean), public.prize_gifts_of(uuid), public.give_extra_prize(uuid, text, uuid, uuid, text), public.helpful_candidates(uuid), public.round_people(uuid), public.my_rank(), public.season_board(text) to authenticated, service_role;
grant execute on function public.round_extras(uuid) to anon, authenticated, service_role;
notify pgrst, 'reload schema';
