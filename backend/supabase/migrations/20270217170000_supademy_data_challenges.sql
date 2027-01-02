-- =====================================================================
-- Supademy 1.1, arena, part 4: data challenges. New file, safe to run again. Nothing is deleted or weakened. Needs 20270217120000.
--
-- A data challenge gives data to download (or to open in the Python editor) and questions about it. A person sends a file of answers and gets an
-- instant score on one half of the questions. The other half decides the result and stays hidden until the results are published.
-- At most five tries in a day. The database checks the answers and keeps them; nobody who takes part can read them.
-- Data is the organizers' own or openly licensed, and is never data of real people: the organizer states both when saving.
-- The method is published after the end. Production note: this file is applied by the owner, staging first.
-- =====================================================================

create table if not exists public.data_files (
  competition_id uuid not null references public.competitions on delete cascade,
  name           text not null check (name ~ '^[A-Za-z0-9._-]{1,60}$'),
  content        text not null check (length(content) between 1 and 500000),
  license        text not null check (length(trim(license)) between 3 and 200),
  source         text not null default '' check (length(source) <= 300),
  no_people      boolean not null check (no_people),
  primary key (competition_id, name)
);
create table if not exists public.data_questions (
  competition_id uuid not null references public.competitions on delete cascade,
  id             text not null check (id ~ '^[a-z0-9_]{1,20}$'),
  position       int not null default 0,
  prompt         text not null check (length(trim(prompt)) between 5 and 1000),
  kind           text not null default 'number' check (kind in ('number', 'text')),
  half           text not null check (half in ('open', 'hidden')),
  answer         text not null check (length(trim(answer)) between 1 and 200),
  tolerance      numeric not null default 0 check (tolerance >= 0),
  points         int not null default 10 check (points between 1 and 100),
  primary key (competition_id, id)
);
create table if not exists public.data_tries (
  id             uuid primary key default gen_random_uuid(),
  competition_id uuid not null references public.competitions on delete cascade,
  unit           uuid not null,
  user_id        uuid not null references public.profiles on delete cascade,
  answers        jsonb not null,
  open_score     numeric not null,
  hidden_score   numeric not null,
  at             timestamptz not null default now()
);
create index if not exists data_tries_unit on public.data_tries (competition_id, unit, at);
create index if not exists data_tries_user on public.data_tries (user_id);
create table if not exists public.data_methods (
  competition_id uuid primary key references public.competitions on delete cascade,
  body           text not null default '' check (length(body) <= 6000)
);
alter table public.data_files     enable row level security;
alter table public.data_questions enable row level security;
alter table public.data_tries     enable row level security;
alter table public.data_methods   enable row level security;
drop policy if exists "data files org" on public.data_files;
create policy "data files org" on public.data_files for all to authenticated using (public.organizes_competition(competition_id)) with check (public.organizes_competition(competition_id));
drop policy if exists "data questions org" on public.data_questions;
create policy "data questions org" on public.data_questions for all to authenticated using (public.organizes_competition(competition_id)) with check (public.organizes_competition(competition_id));
drop policy if exists "data methods org" on public.data_methods;
create policy "data methods org" on public.data_methods for all to authenticated using (public.organizes_competition(competition_id)) with check (public.organizes_competition(competition_id));
drop policy if exists "data tries read" on public.data_tries;
create policy "data tries read" on public.data_tries for select to authenticated using (user_id = (select auth.uid()) or public.organizes_competition(competition_id));
revoke all on public.data_files, public.data_questions, public.data_tries, public.data_methods from public, anon, authenticated;
grant select, insert, update, delete on public.data_files, public.data_questions, public.data_methods to authenticated;
grant select on public.data_tries to authenticated;
grant all on public.data_files, public.data_questions, public.data_tries, public.data_methods to service_role;

-- once somebody has started, the data and the questions stay as they are
create or replace function public.guard_data_rows() returns trigger
language plpgsql security definer set search_path = public as $$
declare cid uuid := case when tg_op = 'DELETE' then old.competition_id else new.competition_id end;
begin
  if exists (select 1 from competitions where id = cid) and public.competition_begun(cid) then raise exception 'Someone has started, so the data challenge can no longer change'; end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
drop trigger if exists data_files_guard on public.data_files;
create trigger data_files_guard before insert or update or delete on public.data_files for each row execute function public.guard_data_rows();
drop trigger if exists data_questions_guard on public.data_questions;
create trigger data_questions_guard before insert or update or delete on public.data_questions for each row execute function public.guard_data_rows();

-- a data challenge opens when it has data and questions on both halves
create or replace function public.guard_data_publish() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.kind = 'data' and new.status = 'published' and (tg_op = 'INSERT' or old.status is distinct from new.status or old.kind is distinct from new.kind)
    and (not exists (select 1 from data_files f where f.competition_id = new.id)
      or (select count(*) from data_questions q where q.competition_id = new.id and q.half = 'open') < 2
      or (select count(*) from data_questions q where q.competition_id = new.id and q.half = 'hidden') < 2) then
    raise exception 'Add the data and at least two questions for each half first';
  end if;
  return new;
end $$;
drop trigger if exists competitions_data_publish on public.competitions;
create trigger competitions_data_publish before insert or update on public.competitions for each row execute function public.guard_data_publish();

-- the organizer saves the data, the questions and the method in one step
create or replace function public.save_data_challenge(p_comp uuid, p_files jsonb, p_questions jsonb, p_method text default '') returns void
language plpgsql security definer set search_path = public as $$
declare f jsonb; q jsonb; i int := 0;
begin
  if not public.organizes_competition(p_comp) then raise exception 'Only the organizers can do this'; end if;
  if not exists (select 1 from competitions where id = p_comp and kind = 'data') then raise exception 'This is not a data challenge'; end if;
  if jsonb_typeof(p_files) is distinct from 'array' or jsonb_array_length(p_files) not between 1 and 5 then raise exception 'Give one to five data files'; end if;
  if jsonb_typeof(p_questions) is distinct from 'array' or jsonb_array_length(p_questions) not between 4 and 40 then raise exception 'Give four to forty questions'; end if;
  for f in select * from jsonb_array_elements(p_files) loop
    if coalesce((f->>'no_people')::boolean, false) is not true then raise exception 'Say that the data has nothing about real people'; end if;
    if length(trim(coalesce(f->>'license', ''))) < 3 then raise exception 'Say whose the data is or what licence it has'; end if;
  end loop;
  delete from data_files where competition_id = p_comp;
  delete from data_questions where competition_id = p_comp;
  for f in select * from jsonb_array_elements(p_files) loop
    insert into data_files (competition_id, name, content, license, source, no_people) values (p_comp, f->>'name', f->>'content', f->>'license', coalesce(f->>'source', ''), true);
  end loop;
  for q in select * from jsonb_array_elements(p_questions) loop
    i := i + 1;
    insert into data_questions (competition_id, id, position, prompt, kind, half, answer, tolerance, points)
    values (p_comp, q->>'id', i, q->>'prompt', coalesce(q->>'kind', 'number'), q->>'half', q->>'answer', coalesce((q->>'tolerance')::numeric, 0), coalesce((q->>'points')::int, 10));
  end loop;
  insert into data_methods (competition_id, body) values (p_comp, left(coalesce(p_method, ''), 6000)) on conflict (competition_id) do update set body = excluded.body;
end $$;

-- the organizer reads it back (with answers); nobody else
create or replace function public.data_challenge_setup(p_comp uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.organizes_competition(p_comp) then return null; end if;
  return jsonb_build_object(
    'files', coalesce((select jsonb_agg(jsonb_build_object('name', f.name, 'content', f.content, 'license', f.license, 'source', f.source, 'no_people', f.no_people) order by f.name) from data_files f where f.competition_id = p_comp), '[]'),
    'questions', coalesce((select jsonb_agg(jsonb_build_object('id', q.id, 'prompt', q.prompt, 'kind', q.kind, 'half', q.half, 'answer', q.answer, 'tolerance', q.tolerance, 'points', q.points) order by q.position) from data_questions q where q.competition_id = p_comp), '[]'),
    'method', coalesce((select body from data_methods where competition_id = p_comp), ''));
end $$;

create or replace function public.data_entry(p_comp uuid) returns public.competition_entries
language plpgsql stable security definer set search_path = public as $$
declare c competitions; e competition_entries; why text;
begin
  select * into c from competitions where id = p_comp;
  select * into e from competition_entries where competition_id = p_comp and user_id = auth.uid();
  if c.id is null or e.id is null then raise exception 'Join the competition first'; end if;
  if c.kind <> 'data' then raise exception 'This is not a data challenge'; end if;
  if not public.entry_begun(e) then raise exception 'Open the challenge first'; end if;
  if now() < c.starts_at then raise exception 'The competition has not started yet'; end if;
  why := public.team_problem(e.team_id, c.id);
  if why is not null then raise exception '%', why; end if;
  return e;
end $$;

-- what a person sees: the data, the questions (no answers, no halves), and how many tries are left today
create or replace function public.my_data(p_comp uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare e competition_entries; u uuid; used int;
begin
  e := public.data_entry(p_comp); u := coalesce(e.team_id, e.id);
  select count(*) into used from data_tries where competition_id = p_comp and unit = u and at > now() - interval '24 hours';
  return jsonb_build_object(
    'files', coalesce((select jsonb_agg(jsonb_build_object('name', f.name, 'content', f.content, 'license', f.license, 'source', f.source) order by f.name) from data_files f where f.competition_id = p_comp), '[]'),
    'questions', coalesce((select jsonb_agg(jsonb_build_object('id', q.id, 'prompt', q.prompt, 'kind', q.kind) order by q.position) from data_questions q where q.competition_id = p_comp), '[]'),
    'tries_left', greatest(0, 5 - used), 'tries_today', used,
    'last', (select jsonb_build_object('open_score', t.open_score, 'at', t.at) from data_tries t where t.competition_id = p_comp and t.unit = u order by t.at desc limit 1),
    'best_open', (select max(open_score) from data_tries where competition_id = p_comp and unit = u));
end $$;

create or replace function public.data_same(p_kind text, p_got text, p_want text, p_tol numeric) returns boolean
language plpgsql immutable set search_path = public as $$
begin
  if p_got is null then return false; end if;
  if p_kind = 'number' then
    begin return abs(replace(trim(p_got), ',', '.')::numeric - replace(trim(p_want), ',', '.')::numeric) <= p_tol; exception when others then return false; end;
  end if;
  return lower(regexp_replace(trim(p_got), '\s+', ' ', 'g')) = lower(regexp_replace(trim(p_want), '\s+', ' ', 'g'));
end $$;

-- send a file of answers: { "q1": 42, "q2": "north" }. The open half is scored at once. The hidden half decides and stays hidden.
create or replace function public.send_data(p_comp uuid, p_answers jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c competitions; e competition_entries; u uuid; used int; o numeric; h numeric; ot numeric; ht numeric; best_o numeric; final_h numeric; q record; ok_n int := 0; open_n int := 0; open_ok int := 0;
begin
  e := public.data_entry(p_comp); u := coalesce(e.team_id, e.id);
  select * into c from competitions where id = p_comp;
  if now() > c.ends_at + interval '2 minutes' or c.status <> 'published' or c.results_at is not null then raise exception 'The competition has finished'; end if;
  if c.minutes is not null and now() > e.started_at + make_interval(mins => c.minutes + 1) then raise exception 'Your time is up'; end if;
  if jsonb_typeof(p_answers) is distinct from 'object' or length(p_answers::text) > 20000 then raise exception 'Send the answers as a list of question and answer'; end if;
  perform 1 from competition_entries where competition_id = p_comp and coalesce(team_id, id) = u order by id for update;
  select count(*) into used from data_tries where competition_id = p_comp and unit = u and at > now() - interval '24 hours';
  if used >= 5 then raise exception 'You have used your five tries for today. Come back tomorrow'; end if;
  if exists (select 1 from data_tries where competition_id = p_comp and unit = u and at > now() - interval '10 seconds') then raise exception 'Wait a few seconds between tries'; end if;
  o := 0; h := 0; ot := 0; ht := 0;
  for q in select * from data_questions where competition_id = p_comp loop
    if q.half = 'open' then ot := ot + q.points; open_n := open_n + 1; else ht := ht + q.points; end if;
    if public.data_same(q.kind, p_answers->>q.id, q.answer, q.tolerance) then
      if q.half = 'open' then o := o + q.points; open_ok := open_ok + 1; else h := h + q.points; end if;
    end if;
  end loop;
  o := case when ot = 0 then 0 else round(100 * o / ot, 1) end; h := case when ht = 0 then 0 else round(100 * h / ht, 1) end;
  insert into data_tries (competition_id, unit, user_id, answers, open_score, hidden_score) values (p_comp, u, auth.uid(), p_answers, o, h);
  -- the result is the hidden half of the try that did best on the open half (the latest among equals)
  select t.hidden_score into final_h from data_tries t where t.competition_id = p_comp and t.unit = u order by t.open_score desc, t.at desc limit 1;
  select max(open_score) into best_o from data_tries where competition_id = p_comp and unit = u;
  perform set_config('askolar.arena', '1', true);
  update competition_entries set score = final_h, max_score = 100, status = 'submitted', submitted_at = now() where competition_id = p_comp and coalesce(team_id, id) = u;
  perform set_config('askolar.arena', '', true);
  return jsonb_build_object('open_score', o, 'open_right', open_ok, 'open_total', open_n, 'best_open', best_o, 'tries_left', 4 - used);
end $$;

-- the method: the organizers any time, everybody after the results
create or replace function public.data_method_of(p_comp uuid) returns text
language plpgsql stable security definer set search_path = public as $$
begin
  if public.organizes_competition(p_comp) or exists (select 1 from competitions c where c.id = p_comp and c.results_at is not null and public.competition_visible(c.id)) then
    return (select body from data_methods where competition_id = p_comp);
  end if;
  return null;
end $$;

revoke execute on function public.guard_data_rows(), public.guard_data_publish(), public.data_entry(uuid), public.data_same(text, text, text, numeric) from public, anon, authenticated;
revoke execute on function public.save_data_challenge(uuid, jsonb, jsonb, text), public.data_challenge_setup(uuid), public.my_data(uuid), public.send_data(uuid, jsonb) from public, anon;
grant execute on function public.save_data_challenge(uuid, jsonb, jsonb, text), public.data_challenge_setup(uuid), public.my_data(uuid), public.send_data(uuid, jsonb) to authenticated, service_role;
grant execute on function public.data_method_of(uuid) to anon, authenticated, service_role;
notify pgrst, 'reload schema';
