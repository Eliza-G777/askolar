-- Supademy 1.1: the weekly goal (contract E). A student picks one goal (labs, days or minutes a week); it is counted from
-- work that is already saved (labs, saved lab results, lessons finished, hand-ins, exams taken), so nobody ticks boxes.
-- A week runs Monday to Sunday (UTC). Weeks in a row: one week off in any four does not break it.
-- A parent or a class teacher can send one of six fixed cheers (numbers 1 to 6, no free text). Safe to run again.

create table if not exists public.weekly_goals (
  user_id    uuid primary key references public.profiles on delete cascade,
  unit       text not null check (unit in ('labs', 'days', 'minutes')),
  target     int  not null check (target between 1 and 2000),
  updated_at timestamptz not null default now(),
  check ((unit = 'days' and target <= 7) or (unit = 'labs' and target <= 30) or (unit = 'minutes' and target >= 10))
);
alter table public.weekly_goals enable row level security;
revoke all on public.weekly_goals from public, anon, authenticated;
grant all on public.weekly_goals to service_role;

create table if not exists public.cheers (
  id        uuid primary key default gen_random_uuid(),
  child_id  uuid not null references public.profiles on delete cascade,
  sender_id uuid not null references public.profiles on delete cascade,
  kind      text not null check (kind in ('parent', 'teacher')),
  number    int  not null check (number between 1 and 6),
  sent_at   timestamptz not null default now()
);
create index if not exists cheers_child on public.cheers (child_id, sent_at desc);
create index if not exists cheers_sender on public.cheers (sender_id);
alter table public.cheers enable row level security;
revoke all on public.cheers from public, anon, authenticated;
grant all on public.cheers to service_role;

-- What one person did in one week (a Monday). Counted only from saved work. Labs: a lab touched this week for a minute
-- or more, or finished, or with a saved result. Minutes: the time of those labs (their total time is the only time kept).
create or replace function public._week_of(p_user uuid, p_monday date)
returns jsonb language sql stable security definer set search_path = public as $$
  with w as (select p_monday::timestamptz as a, (p_monday + 7)::timestamptz as b),
  labs as (
    select lab_id, max(last_at) as at, max(seconds) as seconds from (
      select lab_id, last_at, seconds from lab_progress, w
       where user_id = p_user and last_at >= w.a and last_at < w.b and (seconds >= 60 or completed)
      union all
      select lab_id, saved_at, 0 from lab_results, w where user_id = p_user and saved_at >= w.a and saved_at < w.b
    ) x group by lab_id),
  acts as (
    select at from labs
    union all select completed_at from lesson_progress, w where user_id = p_user and completed_at >= w.a and completed_at < w.b
    union all select submitted_at from submissions, w where user_id = p_user and submitted_at >= w.a and submitted_at < w.b
    union all select submitted_at from attempts, w where user_id = p_user and submitted_at >= w.a and submitted_at < w.b
  ),
  d as (select (at at time zone 'UTC')::date as day from acts group by 1)
  select jsonb_build_object(
    'days', (select coalesce(jsonb_agg(exists (select 1 from d where d.day = p_monday + g) order by g), '[]') from generate_series(0, 6) g),
    'active', (select count(*) from d),
    'labs', (select count(*) from labs),
    'minutes', (select coalesce(sum(seconds), 0) / 60 from labs))
$$;

-- The number that counts towards the goal for one week's record.
create or replace function public._week_done(p_week jsonb, p_unit text)
returns int language sql immutable set search_path = public as $$
  select case p_unit when 'labs' then (p_week->>'labs')::int when 'minutes' then (p_week->>'minutes')::int else (p_week->>'active')::int end
$$;

create or replace function public._may_see_week(p_person uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and (p_person = auth.uid() or public.is_guardian_of(p_person) or public.teaches_student(p_person))
$$;

-- The week of the caller, or of a child the caller is a parent or class teacher of.
create or replace function public.my_week(p_person uuid default null)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  me uuid := coalesce(p_person, auth.uid());
  mon date := (date_trunc('week', now() at time zone 'UTC'))::date;
  g weekly_goals;
  cur jsonb; prev jsonb;
  streak int := 0; gap int := 99; i int;
  hist int[] := '{}'; sug_days numeric; sug_labs numeric; sug jsonb;
  done int; cheers jsonb;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  if not public._may_see_week(me) then raise exception 'Not allowed'; end if;
  select * into g from weekly_goals where user_id = me;
  cur := public._week_of(me, mon);
  -- the four weeks before this one
  sug_days := 0; sug_labs := 0;
  for i in 1..4 loop
    prev := public._week_of(me, mon - 7 * i);
    sug_days := sug_days + (prev->>'active')::int; sug_labs := sug_labs + (prev->>'labs')::int;
  end loop;
  sug_days := sug_days / 4.0; sug_labs := sug_labs / 4.0;
  sug := case when sug_labs >= 2 then jsonb_build_object('unit', 'labs', 'target', least(30, ceil(sug_labs)::int))
              else jsonb_build_object('unit', 'days', 'target', least(7, greatest(2, ceil(sug_days)::int))) end;
  if g.user_id is null then
    return jsonb_build_object('person', me, 'goal', null, 'done', 0, 'unit', null, 'target', null, 'days', cur->'days',
      'weeks_in_a_row', 0, 'minutes', (cur->>'minutes')::int, 'labs', (cur->>'labs')::int, 'suggest', sug,
      'cheers', '[]'::jsonb, 'week_start', mon, 'mine', me = auth.uid());
  end if;
  done := public._week_done(cur, g.unit);
  -- weeks in a row: this week counts once it is met, and never breaks it while it is still going. One week off in any
  -- four is forgiven (walking back, a missed week is forgiven if no other missed week was forgiven within the last four).
  if done >= g.target then streak := 1; end if;
  for i in 1..52 loop
    prev := public._week_of(me, mon - 7 * i);
    if public._week_done(prev, g.unit) >= g.target then streak := streak + 1; gap := gap + 1;
    elsif gap >= 3 then
      -- forgiven only when it sits between met weeks, so an empty run of weeks does not count
      if public._week_done(public._week_of(me, mon - 7 * (i + 1)), g.unit) >= g.target then gap := 0; else exit; end if;
    else exit; end if;
  end loop;
  select coalesce(jsonb_agg(jsonb_build_object('number', number, 'from', kind, 'at', sent_at) order by sent_at desc), '[]')
    into cheers from (select * from cheers where child_id = me and sent_at >= mon::timestamptz - interval '7 days' order by sent_at desc limit 12) c;
  return jsonb_build_object('person', me, 'goal', jsonb_build_object('unit', g.unit, 'target', g.target), 'done', done, 'unit', g.unit,
    'target', g.target, 'days', cur->'days', 'weeks_in_a_row', streak, 'minutes', (cur->>'minutes')::int, 'labs', (cur->>'labs')::int,
    'suggest', sug, 'cheers', cheers, 'week_start', mon, 'mine', me = auth.uid());
end $$;

create or replace function public.set_weekly_goal(p_unit text, p_target int default null)
returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  if coalesce(p_unit, '') = '' then delete from weekly_goals where user_id = auth.uid(); return public.my_week(); end if;
  if p_unit not in ('labs', 'days', 'minutes') then raise exception 'Choose labs, days or minutes'; end if;
  if p_target is null or (p_unit = 'days' and p_target not between 1 and 7) or (p_unit = 'labs' and p_target not between 1 and 30)
     or (p_unit = 'minutes' and p_target not between 10 and 2000) then raise exception 'That goal is out of range'; end if;
  insert into weekly_goals (user_id, unit, target) values (auth.uid(), p_unit, p_target)
    on conflict (user_id) do update set unit = excluded.unit, target = excluded.target, updated_at = now();
  return public.my_week();
end $$;

-- A parent or a class teacher sends one of six fixed cheers (the words are in the app). At most three a day for one child.
create or replace function public.send_cheer(p_child uuid, p_number int)
returns void language plpgsql security definer set search_path = public as $$
declare k text;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  if p_number is null or p_number not between 1 and 6 then raise exception 'Choose one of the six cheers'; end if;
  if public.is_guardian_of(p_child) then k := 'parent';
  elsif public.teaches_student(p_child) then k := 'teacher';
  else raise exception 'Not allowed'; end if;
  if (select count(*) from cheers where sender_id = auth.uid() and child_id = p_child and sent_at > now() - interval '1 day') >= 3 then
    raise exception 'That is enough cheers for today'; end if;
  insert into cheers (child_id, sender_id, kind, number) values (p_child, auth.uid(), k, p_number);
end $$;

revoke all on function public._week_of(uuid, date), public._week_done(jsonb, text), public._may_see_week(uuid) from public, anon, authenticated;
grant execute on function public._week_of(uuid, date), public._week_done(jsonb, text), public._may_see_week(uuid) to service_role;
revoke all on function public.my_week(uuid), public.set_weekly_goal(text, int), public.send_cheer(uuid, int) from public, anon;
grant execute on function public.my_week(uuid), public.set_weekly_goal(text, int), public.send_cheer(uuid, int) to authenticated, service_role;

notify pgrst, 'reload schema';
