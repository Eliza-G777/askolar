-- =====================================================================
-- Supademy 1.1, arena, release 2: mind games and class against class. New file, safe to run again. Needs 20270217160000.
--  * the daily five: one small result for each person and day (so it also works when it was sent later, from a phone that was offline)
--  * class against class: the teacher starts a five-minute round with a code on the board; pupils of the class send their points; the board shows
--    the class total and the number of players, never a name and never the weakest
--  * a weekly cup of classes (shown only inside their own school) and a cup of schools for the season (in every school's name only)
-- Production note: applied by the owner, staging first.
-- =====================================================================

create table if not exists public.game_days (
  user_id uuid not null references public.profiles on delete cascade,
  day     date not null,
  score   int not null check (score between 0 and 5),
  total   int not null default 5 check (total = 5),
  at      timestamptz not null default now(),
  primary key (user_id, day)
);
alter table public.game_days enable row level security;
drop policy if exists "game days mine" on public.game_days;
create policy "game days mine" on public.game_days for select to authenticated using (user_id = (select auth.uid()));
revoke all on public.game_days from public, anon, authenticated;
grant select on public.game_days to authenticated;
grant all on public.game_days to service_role;

-- the first result of a day counts; one sent later (an hour, a day, a week after) is fine, up to two weeks
create or replace function public.save_game_day(p_day date, p_score int, p_total int default 5) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Log in first'; end if;
  if p_total is distinct from 5 or p_score is null or p_score not between 0 and 5 then raise exception 'A daily five has five rounds'; end if;
  if p_day is null or p_day > current_date + 1 or p_day < current_date - 14 then raise exception 'This day is too far away'; end if;
  insert into game_days (user_id, day, score, total) values (auth.uid(), p_day, p_score, 5) on conflict (user_id, day) do nothing;
end $$;

create table if not exists public.class_rounds (
  id         uuid primary key default gen_random_uuid(),
  class_id   uuid not null references public.classes on delete cascade,
  code       text not null unique check (code ~ '^[A-Z0-9]{6}$'),
  started_by uuid references public.profiles on delete set null,
  starts_at  timestamptz not null default now(),
  ends_at    timestamptz not null default now() + interval '8 minutes',
  seed_day   date not null default current_date
);
create index if not exists class_rounds_class on public.class_rounds (class_id, starts_at desc);
create index if not exists class_rounds_started_by on public.class_rounds (started_by);
create table if not exists public.class_round_scores (
  round_id uuid not null references public.class_rounds on delete cascade,
  user_id  uuid not null references public.profiles on delete cascade,
  points   int not null check (points between 0 and 100),
  at       timestamptz not null default now(),
  primary key (round_id, user_id)
);
create index if not exists class_round_scores_user on public.class_round_scores (user_id);
alter table public.class_rounds       enable row level security;
alter table public.class_round_scores enable row level security;
revoke all on public.class_rounds, public.class_round_scores from public, anon, authenticated;
grant all on public.class_rounds, public.class_round_scores to service_role;
-- no policies: all through the functions below; nobody reads another pupil's points

create or replace function public.teaches_class(p_class uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from class_members m where m.class_id = p_class and m.user_id = auth.uid() and m.role = 'teacher')
    or exists (select 1 from classes c where c.id = p_class and c.owner_id = auth.uid())
    or exists (select 1 from profiles p where p.id = auth.uid() and p.role = 'admin')
$$;

-- a teacher starts a round: a code for the board; it closes after eight minutes (five to play, and time to join)
create or replace function public.start_class_round(p_class uuid) returns table (id uuid, code text, ends_at timestamptz, seed_day date)
language plpgsql security definer set search_path = public as $$
declare c text; alphabet text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; i int; r class_rounds;
begin
  if not public.teaches_class(p_class) then raise exception 'Only the teacher of the class can start a round'; end if;
  if exists (select 1 from class_rounds x where x.class_id = p_class and x.starts_at > now() - interval '1 minute') then raise exception 'A round has just started. Wait a minute'; end if;
  loop
    c := ''; for i in 1..6 loop c := c || substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1); end loop;
    begin insert into class_rounds (class_id, code, started_by) values (p_class, c, auth.uid()) returning * into r; exit; exception when unique_violation then null; end;
  end loop;
  return query select r.id, r.code, r.ends_at, r.seed_day;
end $$;

-- a pupil of the class sends points: once, at most 100 (five rounds of twenty)
create or replace function public.send_class_score(p_code text, p_points int) returns void
language plpgsql security definer set search_path = public as $$
declare r class_rounds;
begin
  if auth.uid() is null then raise exception 'Log in first'; end if;
  select * into r from class_rounds where code = upper(trim(coalesce(p_code, '')));
  if r.id is null then raise exception 'This code is not a round'; end if;
  if not exists (select 1 from class_members m where m.class_id = r.class_id and m.user_id = auth.uid() and m.role = 'student') then raise exception 'This round is for the pupils of the class'; end if;
  if now() > r.ends_at + interval '1 minute' then raise exception 'This round is over'; end if;
  if p_points is null or p_points not between 0 and 100 then raise exception 'Points go from 0 to 100'; end if;
  insert into class_round_scores (round_id, user_id, points) values (r.id, auth.uid(), p_points) on conflict (round_id, user_id) do nothing;
end $$;

-- the board: the class total and how many played. Nothing about any one pupil.
create or replace function public.class_round_board(p_code text) returns table (class_name text, players int, total int, open boolean, ends_at timestamptz, seed_day date)
language plpgsql stable security definer set search_path = public as $$
declare r class_rounds;
begin
  select * into r from class_rounds where code = upper(trim(coalesce(p_code, '')));
  if r.id is null or not (public.teaches_class(r.class_id) or exists (select 1 from class_members m where m.class_id = r.class_id and m.user_id = auth.uid())) then return; end if;
  return query select (select c.name from classes c where c.id = r.class_id), (select count(*)::int from class_round_scores s where s.round_id = r.id),
    coalesce((select sum(s.points)::int from class_round_scores s where s.round_id = r.id), 0), now() <= r.ends_at, r.ends_at, r.seed_day;
end $$;

-- the weekly cup, inside the schools of the person asking: the average of the points of the pupils who played (a round counts from five players)
create or replace function public.class_cup(p_weeks_back int default 0) returns table (place int, class_name text, school_name text, rounds int, average numeric)
language plpgsql stable security definer set search_path = public as $$
declare w0 timestamptz := date_trunc('week', now()) - make_interval(weeks => greatest(0, least(coalesce(p_weeks_back, 0), 52)));
begin
  if auth.uid() is null then raise exception 'Log in first'; end if;
  return query
    with mine as (select distinct c.school_id from class_members m join classes c on c.id = m.class_id where m.user_id = auth.uid() and c.school_id is not null),
    per as (select r.class_id, count(s.user_id) n, avg(s.points) a from class_rounds r join class_round_scores s on s.round_id = r.id
            where r.starts_at >= w0 and r.starts_at < w0 + interval '7 days' group by r.id having count(s.user_id) >= 5),
    agg as (select p.class_id, count(*)::int rounds, round(avg(p.a), 1) average from per p group by p.class_id)
    select (rank() over (order by g.average desc))::int, c.name, (select sc.name from schools sc where sc.id = c.school_id), g.rounds, g.average
    from agg g join classes c on c.id = g.class_id where c.school_id in (select school_id from mine) order by 1, 2 limit 30;
end $$;

-- the cup of schools for the season: open to everybody, schools only
create or replace function public.school_cup() returns table (place int, school_name text, classes int, average numeric)
language sql stable security definer set search_path = public as $$
  with st as (select public.season_start() d),
  per as (select c.school_id, r.class_id, r.id, avg(s.points) a from class_rounds r join classes c on c.id = r.class_id join class_round_scores s on s.round_id = r.id, st
          where c.school_id is not null and r.starts_at >= st.d and r.starts_at < st.d + interval '3 months' group by c.school_id, r.class_id, r.id having count(s.user_id) >= 5),
  agg as (select school_id, count(distinct class_id)::int classes, round(avg(a), 1) average from per group by school_id having count(distinct class_id) >= 2)
  select (rank() over (order by g.average desc))::int, sc.name, g.classes, g.average from agg g join schools sc on sc.id = g.school_id order by 1, 2 limit 20
$$;

-- a finished daily five is worth five points in the season (one a day, never more)
create or replace function public.season_points(p_user uuid, p_start date default public.season_start()) returns int
language sql stable security definer set search_path = public as $$
  select (10 * (select count(distinct s.problem_id) from arena_submissions s where s.user_id = p_user and s.accepted and s.created_at >= p_start and s.created_at < p_start + interval '3 months')
        + 25 * (select count(*) from certificates c where c.user_id = p_user and c.competition_id is not null and c.issued_at >= p_start and c.issued_at < p_start + interval '3 months')
        + 5 * (select count(*) from game_days g where g.user_id = p_user and g.day >= p_start and g.day < p_start + interval '3 months'))::int
$$;

revoke all on function public.teaches_class(uuid), public.save_game_day(date, int, int), public.start_class_round(uuid), public.send_class_score(text, int), public.class_round_board(text), public.class_cup(int), public.school_cup() from public, anon, authenticated;
revoke all on function public.season_points(uuid, date) from public, anon, authenticated;
grant execute on function public.save_game_day(date, int, int), public.start_class_round(uuid), public.send_class_score(text, int), public.class_round_board(text), public.class_cup(int) to authenticated, service_role;
grant execute on function public.school_cup() to anon, authenticated, service_role;
notify pgrst, 'reload schema';
