-- Supademy 1.1: Today (contract J). At most four steps and about twenty minutes: something that is due, practice on the subject I
-- find hardest, a lab to go on with, one puzzle. It works for anybody with an account, with or without a school or a tutor.
-- A day is a UTC day. Yesterday's steps do not pile up: the list is made new every day. Safe to run again.

create table if not exists public.today_done (
  user_id uuid not null references public.profiles on delete cascade,
  day     date not null,
  kind    text not null check (kind in ('practice', 'puzzle')),
  done_at timestamptz not null default now(),
  primary key (user_id, day, kind)
);
alter table public.today_done enable row level security;
revoke all on public.today_done from public, anon, authenticated;
grant all on public.today_done to service_role;

create or replace function public.mark_today(p_kind text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  if p_kind not in ('practice', 'puzzle') then raise exception 'Choose practice or puzzle'; end if;
  insert into today_done (user_id, day, kind) values (auth.uid(), (now() at time zone 'UTC')::date, p_kind) on conflict do nothing;
end $$;

create or replace function public.my_today() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  me uuid := auth.uid(); d date := (now() at time zone 'UTC')::date; a timestamptz := d::timestamptz; b timestamptz := (d + 1)::timestamptz;
  steps jsonb := '[]'; n record; sub text; lab record; touched record; hand record;
begin
  if me is null then raise exception 'Please log in'; end if;
  -- 1. something that is due (work with a date, or a lecture today or tomorrow)
  select * into n from public.next_up(4) x where x.kind in ('handin', 'lecture') order by x.weight, x.due limit 1;
  if n.kind is not null then
    steps := steps || jsonb_build_array(jsonb_build_object('kind', 'due', 'title', left(n.title, 100), 'minutes', case n.kind when 'lecture' then 40 else 20 end, 'link', n.link, 'done', false));
  end if;
  -- 2. practice on the subject I found hardest lately (the lowest best score of the last sixty days), else the subject of my last lab
  select e.subject_id into sub from attempts t join exams e on e.id = t.exam_id
   where t.user_id = me and t.submitted_at > now() - interval '60 days' and e.subject_id <> '' order by t.percent, t.submitted_at desc limit 1;
  if sub is null then select l.subject_id into sub from lab_progress p join labs l on l.id = p.lab_id where p.user_id = me order by p.last_at desc limit 1; end if;
  steps := steps || jsonb_build_array(jsonb_build_object('kind', 'practice', 'title', case when sub is null then 'Three quick questions' else 'Three questions to practise' end,
    'subject', coalesce(sub, 'all'), 'minutes', 5, 'link', '#today/practice/' || coalesce(sub, 'all'),
    'done', exists (select 1 from today_done t where t.user_id = me and t.day = d and t.kind = 'practice')));
  -- 3. a lab: the one I touched today (done), else one I started and have not finished, else a new one in my subject
  select l.id, l.title into touched from lab_progress p join labs l on l.id = p.lab_id and l.published
   where p.user_id = me and p.last_at >= a and p.last_at < b and (p.completed or p.seconds >= 60) order by p.last_at desc limit 1;
  if touched.id is not null then lab := touched;
  else
    select l.id, l.title into lab from lab_progress p join labs l on l.id = p.lab_id and l.published where p.user_id = me and not p.completed order by p.last_at desc limit 1;
    if lab.id is null then
      select l.id, l.title into lab from labs l where l.published and (sub is null or l.subject_id = sub)
        and not exists (select 1 from lab_progress p where p.user_id = me and p.lab_id = l.id) order by l.position, l.title limit 1;
    end if;
  end if;
  if lab.id is not null then
    steps := steps || jsonb_build_array(jsonb_build_object('kind', 'lab', 'title', left(lab.title, 100), 'minutes', 15, 'link', '#' || lab.id, 'done', touched.id is not null));
  end if;
  -- 4. one puzzle
  steps := steps || jsonb_build_array(jsonb_build_object('kind', 'puzzle', 'title', 'Today''s puzzle', 'minutes', 3, 'link', '#today/puzzle',
    'done', exists (select 1 from today_done t where t.user_id = me and t.day = d and t.kind = 'puzzle')));
  return jsonb_build_object('day', d, 'steps', steps, 'finished', not exists (select 1 from jsonb_array_elements(steps) s where not (s->>'done')::boolean),
    'minutes', (select coalesce(sum((s->>'minutes')::int), 0) from jsonb_array_elements(steps) s where not (s->>'done')::boolean));
end $$;

revoke all on function public.mark_today(text), public.my_today() from public, anon;
grant execute on function public.mark_today(text), public.my_today() to authenticated, service_role;
notify pgrst, 'reload schema';
