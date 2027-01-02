-- =====================================================================
-- Supademy 1.1, arena, part 1: the code arena. New file, safe to run again. Nothing is deleted or weakened.
--
--  • arena_problems       practice problems (for everyone), and the problems of a code round (opened when the round is opened)
--  • arena_hidden_tests   what a program is tested with. Nobody who takes part can read this table.
--  • arena_submissions    every program somebody sent, with what it passed and how it was made (time, runs, pasted parts)
--  • A new kind of round, 'code', and one line for every round: what it says about AI.
--
-- How a program is checked without a server of our own: the browser gets only the INPUTS of the check tests, runs the program and
-- sends back what it printed. The database compares that with the right answers and says how many passed. In a round this result is
-- provisional: after the end a judge's browser runs every best program again, with more tests, and that decides (arena_final_*).
-- Production note: this file is applied by the owner, staging first.
-- =====================================================================

-- ---------- Rounds: the new kind, and the rule about AI ----------
-- 'quest' and 'data' are opened by the next files of 1.1; they are allowed here so that this rule changes only once
alter table public.competitions drop constraint if exists competitions_kind_check;
alter table public.competitions add constraint competitions_kind_check check (kind in ('quiz', 'project', 'lab', 'code', 'quest', 'data'));
alter table public.competitions add column if not exists ai_rule text not null default '';
do $$ begin
  alter table public.competitions add constraint competitions_ai_rule check (ai_rule in ('', 'none', 'say', 'tool'));   -- '': the round says nothing
exception when duplicate_object then null; end $$;

-- ---------- Tables ----------
create table if not exists public.arena_problems (
  id             text primary key check (id ~ '^[a-z0-9][a-z0-9-]{2,59}$'),
  competition_id uuid references public.competitions on delete cascade,      -- empty: practice
  level          int not null default 1 check (level between 1 and 3),
  topic          text not null default '' check (length(topic) <= 40),
  position       int not null default 0,
  points         int not null default 100 check (points between 1 and 1000),
  title          text not null check (length(trim(title)) between 2 and 120),
  body           jsonb not null default '{}' check (length(body::text) <= 20000),   -- story, input, output, examples, hints. Empty for practice: those texts come with the site
  published      boolean not null default true,
  created_at     timestamptz not null default now()
);
create index if not exists arena_problems_c on public.arena_problems (competition_id, position);
create table if not exists public.arena_hidden_tests (
  problem_id text not null references public.arena_problems on delete cascade,
  kind       text not null check (kind in ('check', 'final')),                -- check: when somebody sends. final: only in the final check
  n          int  not null check (n between 1 and 60),
  input      text not null check (length(input) <= 200000),
  output     text not null check (length(output) <= 200000),
  primary key (problem_id, kind, n)
);
create table if not exists public.arena_submissions (
  id             uuid primary key default gen_random_uuid(),
  problem_id     text not null references public.arena_problems on delete cascade,
  competition_id uuid references public.competitions on delete cascade,
  user_id        uuid not null references public.profiles on delete cascade,
  lang           text not null check (lang in ('python', 'javascript')),
  code           text not null check (length(code) between 1 and 20000),
  passed         int not null default 0,
  total          int not null default 0,
  accepted       boolean not null default false,
  facts          jsonb not null default '{}',                                 -- seconds, runs, pasted, hints: information, never a verdict
  ai_note        text not null default '' check (length(ai_note) <= 600),     -- what the person says about their use of AI
  shared         boolean not null default false,                              -- may others who solved it read this?
  final_passed   int, final_total int, final_at timestamptz,
  final_by       uuid references public.profiles on delete set null,
  created_at     timestamptz not null default now()
);
create index if not exists arena_submissions_mine on public.arena_submissions (user_id, problem_id, created_at desc);
create index if not exists arena_submissions_round on public.arena_submissions (competition_id, problem_id) where competition_id is not null;
create index if not exists arena_submissions_shared on public.arena_submissions (problem_id) where shared and accepted;
create index if not exists arena_submissions_problem on public.arena_submissions (problem_id);
create index if not exists arena_submissions_comp on public.arena_submissions (competition_id);
create index if not exists arena_submissions_final_by on public.arena_submissions (final_by);
-- "this helped me": for a shared solution
create table if not exists public.arena_thanks (
  submission_id uuid not null references public.arena_submissions on delete cascade,
  user_id       uuid not null references public.profiles on delete cascade,
  at            timestamptz not null default now(),
  primary key (submission_id, user_id)
);
create index if not exists arena_thanks_user on public.arena_thanks (user_id);

-- ---------- Who may read what ----------
alter table public.arena_problems     enable row level security;
alter table public.arena_hidden_tests enable row level security;
alter table public.arena_submissions  enable row level security;
alter table public.arena_thanks       enable row level security;

-- may this person open the problems of this round? (after "start", like the questions of a quiz)
create or replace function public.arena_round_open(p_comp uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from competition_entries e join competitions c on c.id = e.competition_id
    where e.competition_id = p_comp and e.user_id = auth.uid() and public.entry_begun(e) and c.starts_at <= now() and c.status <> 'draft')
$$;
create or replace function public.arena_may_read(p_comp uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select public.arena_round_open(p_comp) or public.is_competition_judge(p_comp)
$$;
-- runs a round: its organizers; for practice, the Supademy team
create or replace function public.arena_runs_problem(p_comp uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select case when p_comp is null then public.is_admin() else public.organizes_competition(p_comp) end
$$;

drop policy if exists "arena problems read" on public.arena_problems;
create policy "arena problems read" on public.arena_problems for select using (competition_id is null and published);
drop policy if exists "arena round problems read" on public.arena_problems;
create policy "arena round problems read" on public.arena_problems for select to authenticated using (
  (competition_id is not null and public.arena_may_read(competition_id)) or public.arena_runs_problem(competition_id));
drop policy if exists "arena problems write" on public.arena_problems;
create policy "arena problems write" on public.arena_problems for all to authenticated using (public.arena_runs_problem(competition_id)) with check (public.arena_runs_problem(competition_id));
-- the tests: whoever runs the round. A judge gets only the inputs, through arena_final_inputs(). Never somebody who takes part.
drop policy if exists "arena tests" on public.arena_hidden_tests;
drop policy if exists "arena tests write" on public.arena_hidden_tests;
create policy "arena tests write" on public.arena_hidden_tests for all to authenticated
  using (exists (select 1 from public.arena_problems p where p.id = problem_id and public.arena_runs_problem(p.competition_id)))
  with check (exists (select 1 from public.arena_problems p where p.id = problem_id and public.arena_runs_problem(p.competition_id)));
drop policy if exists "arena submissions read" on public.arena_submissions;
create policy "arena submissions read" on public.arena_submissions for select to authenticated using (
  user_id = (select auth.uid()) or (competition_id is not null and public.organizes_competition(competition_id)));   -- a judge sees programs without names, through arena_final_queue()
drop policy if exists "arena thanks read" on public.arena_thanks;
create policy "arena thanks read" on public.arena_thanks for select to authenticated using (user_id = (select auth.uid()));

revoke all on public.arena_problems, public.arena_hidden_tests, public.arena_submissions, public.arena_thanks from anon, authenticated;
grant select on public.arena_problems to anon, authenticated;
grant insert, update, delete on public.arena_problems to authenticated;
grant select, insert, update, delete on public.arena_hidden_tests to authenticated;
grant select on public.arena_submissions, public.arena_thanks to authenticated;      -- written only by the functions below
grant all on public.arena_problems, public.arena_hidden_tests, public.arena_submissions, public.arena_thanks to service_role;

-- ---------- What may change, and when ----------
-- once somebody has started a round, its problems and tests stay as they are
create or replace function public.guard_arena_problems() returns trigger
language plpgsql security definer set search_path = public as $$
declare cid uuid;
begin
  if tg_table_name = 'arena_hidden_tests' then
    select p.competition_id into cid from arena_problems p where p.id = case when tg_op = 'DELETE' then old.problem_id else new.problem_id end;
  else
    cid := case when tg_op = 'DELETE' then old.competition_id else new.competition_id end;
    if tg_op = 'UPDATE' and new.competition_id is distinct from old.competition_id then raise exception 'A problem stays in its round'; end if;
  end if;
  if cid is not null and exists (select 1 from competitions where id = cid) and public.competition_begun(cid) then raise exception 'Someone has started, so the problems can no longer change'; end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
drop trigger if exists arena_problems_guard on public.arena_problems;
create trigger arena_problems_guard before insert or update or delete on public.arena_problems for each row execute function public.guard_arena_problems();
drop trigger if exists arena_tests_guard on public.arena_hidden_tests;
create trigger arena_tests_guard before insert or update or delete on public.arena_hidden_tests for each row execute function public.guard_arena_problems();

-- a code round opens when it has at least one problem with tests
create or replace function public.guard_arena_publish() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.kind = 'code' and new.status = 'published' and (tg_op = 'INSERT' or old.status is distinct from new.status or old.kind is distinct from new.kind)
    and not exists (select 1 from arena_problems p join arena_hidden_tests t on t.problem_id = p.id and t.kind = 'check' where p.competition_id = new.id) then
    raise exception 'Write at least one problem with its tests first';
  end if;
  return new;
end $$;
drop trigger if exists competitions_arena_publish on public.competitions;
create trigger competitions_arena_publish before insert or update on public.competitions for each row execute function public.guard_arena_publish();

-- an entry in one of the new kinds is scored only by its own functions, so an older app cannot hand in a link where a program is asked
create or replace function public.guard_arena_entry() returns trigger
language plpgsql security definer set search_path = public as $$
declare k text;
begin
  if coalesce(current_setting('askolar.arena', true), '') = '1' then return new; end if;
  select kind into k from competitions where id = new.competition_id;
  if k in ('code', 'quest', 'data') and (new.status, new.score, new.max_score, new.link) is distinct from (old.status, old.score, old.max_score, old.link) then
    raise exception 'Open this round on the website to take part';
  end if;
  return new;
end $$;
drop trigger if exists competition_entries_arena on public.competition_entries;
create trigger competition_entries_arena before update on public.competition_entries for each row execute function public.guard_arena_entry();

-- ---------- Small helpers ----------
-- two outputs are the same when they differ only in spaces at the end of a line and empty lines at the end
create or replace function public.arena_tidy(p text) returns text
language sql immutable set search_path = public as $$
  select regexp_replace(regexp_replace(replace(coalesce(p, ''), E'\r', ''), '[ \t]+(\n|$)', '\1', 'g'), '\n+$', '')
$$;
-- the facts about the way of working: known names and whole numbers only
create or replace function public.arena_facts(p jsonb) returns jsonb
language sql immutable set search_path = public as $$
  select coalesce(jsonb_object_agg(k, least((p->>k)::numeric, 1000000)::int), '{}'::jsonb) from unnest(array['seconds', 'runs', 'pastes', 'pasted', 'typed', 'hints', 'readings']) k
  where jsonb_typeof(p) = 'object' and coalesce(p->>k, '') ~ '^\d{1,9}$'
$$;
-- the problem, if this person may send a program for it now; a clear sentence otherwise
create or replace function public.arena_may_send(p_problem text) returns public.arena_problems
language plpgsql stable security definer set search_path = public as $$
declare p arena_problems; c competitions; e competition_entries; why text;
begin
  if auth.uid() is null or not exists (select 1 from profiles where id = auth.uid()) then raise exception 'Log in or create an account to send your answer'; end if;
  select * into p from arena_problems where id = p_problem;
  if p.id is null or (p.competition_id is null and not p.published) then raise exception 'This problem is not open yet'; end if;
  if p.competition_id is null then return p; end if;
  select * into c from competitions where id = p.competition_id;
  select * into e from competition_entries where competition_id = c.id and user_id = auth.uid();
  if e.id is null then raise exception 'Join the competition first'; end if;
  if c.kind <> 'code' then raise exception 'This round has no programs'; end if;
  if not public.entry_begun(e) then raise exception 'Open the problems first'; end if;
  if now() < c.starts_at then raise exception 'The competition has not started yet'; end if;
  if now() > c.ends_at + interval '2 minutes' or c.status <> 'published' or c.results_at is not null then raise exception 'The competition has finished'; end if;
  if c.minutes is not null and now() > e.started_at + make_interval(mins => c.minutes + 1) then raise exception 'Your time is up'; end if;
  why := public.team_problem(e.team_id, c.id);
  if why is not null then raise exception '%', why; end if;
  return p;
end $$;

-- ---------- Sending a program ----------
-- step 1: the inputs of the check tests. Never an answer.
create or replace function public.arena_inputs(p_problem text) returns text[]
language plpgsql stable security definer set search_path = public as $$
declare p arena_problems; res text[];
begin
  p := public.arena_may_send(p_problem);
  select array_agg(t.input order by t.n) into res from arena_hidden_tests t where t.problem_id = p.id and t.kind = 'check';
  if res is null then raise exception 'This problem is not ready yet'; end if;
  return res;
end $$;

-- the score of a round: for each problem its points times the best share of tests passed. After the final check its result counts.
create or replace function public.arena_score_entry(p_comp uuid, p_unit uuid) returns numeric
language plpgsql security definer set search_path = public as $$
declare sc numeric; mx numeric; last timestamptz; n int;
begin
  with people as (select e.user_id from competition_entries e where e.competition_id = p_comp and coalesce(e.team_id, e.id) = p_unit),
    best as (select distinct on (s.problem_id) s.problem_id, s.created_at,
        case when s.final_at is not null then s.final_passed::numeric / nullif(s.final_total, 0) else s.passed::numeric / nullif(s.total, 0) end share
      from arena_submissions s where s.competition_id = p_comp and s.user_id in (select user_id from people)
      order by s.problem_id, (s.passed::numeric / nullif(s.total, 0)) desc nulls last, s.created_at)
  select coalesce(sum(round(p.points * coalesce(b.share, 0), 1)), 0), sum(p.points), max(b.created_at), count(b.problem_id) into sc, mx, last, n
  from arena_problems p left join best b on b.problem_id = p.id where p.competition_id = p_comp;
  if n = 0 then return 0; end if;
  perform set_config('askolar.arena', '1', true);
  update competition_entries set score = sc, max_score = mx, status = 'submitted', submitted_at = case when score is distinct from sc or submitted_at is null then last else submitted_at end
    where competition_id = p_comp and coalesce(team_id, id) = p_unit;
  perform set_config('askolar.arena', '', true);
  return sc;
end $$;

-- step 2: what the program printed for each input. The answer is a number of tests, never which test and never the right output.
create or replace function public.arena_send(p_problem text, p_lang text, p_code text, p_outputs text[], p_facts jsonb default '{}', p_ai_note text default '') returns jsonb
language plpgsql security definer set search_path = public as $$
declare p arena_problems; e competition_entries; ok int; n int; sid uuid; sc numeric; before boolean;
begin
  p := public.arena_may_send(p_problem);
  if p_lang is null or p_lang not in ('python', 'javascript') then raise exception 'Choose Python or JavaScript'; end if;
  if length(trim(coalesce(p_code, ''))) = 0 then raise exception 'Write your program first'; end if;
  if length(p_code) > 20000 then raise exception 'The program is too long (at most 20,000 characters)'; end if;
  if (select count(*) from arena_submissions s where s.user_id = auth.uid() and s.created_at > now() - interval '10 minutes') >= 20 then raise exception 'You have sent many programs in a short time. Wait a few minutes and try again.'; end if;
  -- the outputs come back in the order of arena_inputs(), also when a number is missing
  select count(*), count(*) filter (where public.arena_tidy(t.output) = public.arena_tidy(p_outputs[t.k])) into n, ok
    from (select x.output, row_number() over (order by x.n)::int k from arena_hidden_tests x where x.problem_id = p.id and x.kind = 'check') t;
  if n = 0 then raise exception 'This problem is not ready yet'; end if;
  before := exists (select 1 from arena_submissions s where s.user_id = auth.uid() and s.problem_id = p.id and s.accepted);
  insert into arena_submissions (problem_id, competition_id, user_id, lang, code, passed, total, accepted, facts, ai_note)
    values (p.id, p.competition_id, auth.uid(), p_lang, p_code, ok, n, ok = n, public.arena_facts(p_facts), left(coalesce(p_ai_note, ''), 600)) returning id into sid;
  -- practice keeps the last 20 programs of a person for a problem, and always the accepted ones
  if p.competition_id is null then
    delete from arena_submissions s where s.user_id = auth.uid() and s.problem_id = p.id and not s.accepted
      and s.id not in (select x.id from arena_submissions x where x.user_id = auth.uid() and x.problem_id = p.id order by x.created_at desc limit 20);
  else
    select * into e from competition_entries where competition_id = p.competition_id and user_id = auth.uid();
    perform 1 from competition_entries where competition_id = p.competition_id and coalesce(team_id, id) = coalesce(e.team_id, e.id) order by id for update;
    sc := public.arena_score_entry(p.competition_id, coalesce(e.team_id, e.id));
  end if;
  return jsonb_build_object('id', sid, 'passed', ok, 'total', n, 'accepted', ok = n, 'first', ok = n and not before, 'score', sc);
end $$;

-- what I have done: solved problems and tries (for the path), newest first
create or replace function public.my_arena() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_object_agg(x.problem_id, jsonb_build_object('solved', x.solved, 'tries', x.tries, 'passed', x.passed, 'total', x.total, 'at', x.at)), '{}'::jsonb)
  from (select s.problem_id, bool_or(s.accepted) solved, count(*) tries, max(s.passed) passed, max(s.total) total, max(s.created_at) at
        from arena_submissions s where s.user_id = auth.uid() and s.competition_id is null group by s.problem_id) x
$$;

-- ---------- Learning from others ----------
create or replace function public.arena_share(p_submission uuid, p_on boolean default true) returns void
language plpgsql security definer set search_path = public as $$
declare s arena_submissions;
begin
  select * into s from arena_submissions where id = p_submission and user_id = auth.uid();
  if s.id is null then raise exception 'This is not your program'; end if;
  if p_on and not s.accepted then raise exception 'Only a program that passed every test can be shown to others'; end if;
  update arena_submissions set shared = false where user_id = auth.uid() and problem_id = s.problem_id and lang = s.lang and id <> s.id and p_on;   -- one for each language
  update arena_submissions set shared = p_on where id = s.id;
end $$;
-- solutions that others chose to show. Only for somebody who solved it; for a round, only after its results are out.
create or replace function public.arena_solutions(p_problem text) returns table (id uuid, name text, lang text, code text, thanks int, thanked boolean, mine boolean)
language sql stable security definer set search_path = public as $$
  select s.id, public.board_name(s.user_id), s.lang, s.code, (select count(*)::int from arena_thanks t where t.submission_id = s.id),
    exists (select 1 from arena_thanks t where t.submission_id = s.id and t.user_id = auth.uid()), s.user_id = auth.uid()
  from arena_submissions s join arena_problems p on p.id = s.problem_id
  where s.problem_id = p_problem and s.shared and s.accepted
    and exists (select 1 from arena_submissions m where m.problem_id = p_problem and m.user_id = auth.uid() and m.accepted)
    and (p.competition_id is null or exists (select 1 from competitions c where c.id = p.competition_id and c.results_at is not null))
  order by 5 desc, length(s.code) limit 30
$$;
create or replace function public.arena_thank(p_submission uuid, p_on boolean default true) returns int
language plpgsql security definer set search_path = public as $$
declare s arena_submissions;
begin
  select * into s from arena_submissions where id = p_submission;
  if s.id is null or not exists (select 1 from public.arena_solutions(s.problem_id) x where x.id = s.id) then raise exception 'Solve the problem first'; end if;
  if s.user_id = auth.uid() then raise exception 'This is your own program'; end if;
  if p_on then insert into arena_thanks (submission_id, user_id) values (s.id, auth.uid()) on conflict do nothing;
  else delete from arena_thanks where submission_id = s.id and user_id = auth.uid(); end if;
  return (select count(*) from arena_thanks where submission_id = s.id);
end $$;

-- ---------- The problems of a round ----------
create or replace function public.arena_round(p_comp uuid) returns table (id text, "position" int, points int, level int, topic text, title text, body jsonb, passed int, total int, tries int, last jsonb)
language sql stable security definer set search_path = public as $$
  select p.id, p.position, p.points, p.level, p.topic, p.title, p.body, b.passed, b.total, coalesce(b.tries, 0), b.last
  from arena_problems p left join lateral (
    select max(s.passed) passed, max(s.total) total, count(*)::int tries, (array_agg(jsonb_build_object('lang', s.lang, 'code', s.code) order by s.passed desc, s.created_at))[1] last
    from arena_submissions s where s.problem_id = p.id and s.user_id in (
      select e.user_id from competition_entries e join competition_entries m on m.competition_id = p_comp and m.user_id = auth.uid() and coalesce(e.team_id, e.id) = coalesce(m.team_id, m.id) where e.competition_id = p_comp)) b on true
  where p.competition_id = p_comp and (public.arena_round_open(p_comp) or public.organizes_competition(p_comp) or public.is_competition_judge(p_comp))
  order by p.position, p.id
$$;

-- ---------- The final check, in a judge's browser ----------
create or replace function public.arena_may_judge(p_comp uuid) returns public.competitions
language plpgsql stable security definer set search_path = public as $$
declare c competitions;
begin
  select * into c from competitions where id = p_comp;
  if c.id is null or not (public.organizes_competition(p_comp) or public.is_competition_judge(p_comp)) then raise exception 'Only the organizers and judges can judge'; end if;
  return c;
end $$;
-- the best program of each person or team for each problem. No names: only a reference, as in judging a project.
create or replace function public.arena_final_queue(p_comp uuid) returns table (submission uuid, ref text, problem text, title text, lang text, code text, passed int, total int, final_passed int, final_total int, facts jsonb, ai_note text)
language plpgsql stable security definer set search_path = public as $$
declare c competitions;
begin
  c := public.arena_may_judge(p_comp);
  if c.ends_at > now() and c.status <> 'closed' then raise exception 'The final check opens when the round is over'; end if;
  return query
    select b.id, 'E-' || upper(left(md5(b.unit::text), 5)), b.problem_id, p.title, b.lang, b.code, b.passed, b.total, b.final_passed, b.final_total, b.facts, b.ai_note
    from (select distinct on (coalesce(e.team_id, e.id), s.problem_id) s.*, coalesce(e.team_id, e.id) unit
          from arena_submissions s join competition_entries e on e.competition_id = s.competition_id and e.user_id = s.user_id
          where s.competition_id = p_comp order by coalesce(e.team_id, e.id), s.problem_id, (s.passed::numeric / nullif(s.total, 0)) desc nulls last, s.created_at) b
    join arena_problems p on p.id = b.problem_id order by p.position, 2;
end $$;
-- the inputs a judge's browser runs: the check tests first, then the final ones
create or replace function public.arena_final_inputs(p_problem text) returns text[]
language plpgsql stable security definer set search_path = public as $$
declare p arena_problems; c competitions;
begin
  select * into p from arena_problems where id = p_problem;
  c := public.arena_may_judge(p.competition_id);
  if c.ends_at > now() and c.status <> 'closed' then raise exception 'The final check opens when the round is over'; end if;
  return (select array_agg(t.input order by t.kind, t.n) from arena_hidden_tests t where t.problem_id = p.id);
end $$;
create or replace function public.arena_final_save(p_submission uuid, p_outputs text[]) returns jsonb
language plpgsql security definer set search_path = public as $$
declare s arena_submissions; c competitions; e competition_entries; ok int; n int;
begin
  select * into s from arena_submissions where id = p_submission for update;
  if s.competition_id is null then raise exception 'This program is not in a round'; end if;
  c := public.arena_may_judge(s.competition_id);
  if c.ends_at > now() and c.status <> 'closed' then raise exception 'The final check opens when the round is over'; end if;
  if c.results_at is not null then raise exception 'The results are published, so the marks can no longer change'; end if;
  select count(*), count(*) filter (where public.arena_tidy(t.output) = public.arena_tidy(p_outputs[t.k])) into n, ok
    from (select x.output, row_number() over (order by x.kind, x.n)::int k from arena_hidden_tests x where x.problem_id = s.problem_id) t;
  if coalesce(array_length(p_outputs, 1), 0) <> n then raise exception 'Run every test first'; end if;
  update arena_submissions set final_passed = ok, final_total = n, final_at = now(), final_by = auth.uid() where id = s.id;
  select * into e from competition_entries where competition_id = s.competition_id and user_id = s.user_id;
  if e.id is not null then perform public.arena_score_entry(s.competition_id, coalesce(e.team_id, e.id)); end if;
  return jsonb_build_object('passed', ok, 'total', n);
end $$;
-- the results of a code round wait for the final check
create or replace function public.guard_arena_results() returns trigger
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if new.kind = 'code' and new.results_at is not null and old.results_at is null then
    select count(*) into n from (select distinct on (coalesce(e.team_id, e.id), s.problem_id) s.final_at
      from arena_submissions s join competition_entries e on e.competition_id = s.competition_id and e.user_id = s.user_id
      where s.competition_id = new.id order by coalesce(e.team_id, e.id), s.problem_id, (s.passed::numeric / nullif(s.total, 0)) desc nulls last, s.created_at) b where b.final_at is null;
    if n > 0 then raise exception 'Run the final check first (% programs are left)', n; end if;
  end if;
  return new;
end $$;
drop trigger if exists competitions_arena_results on public.competitions;
create trigger competitions_arena_results before update of results_at on public.competitions for each row execute function public.guard_arena_results();

-- what the public page says in addition to competition_public(): the rule about AI and how many problems there are
create or replace function public.competition_extra(p_comp uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('ai_rule', c.ai_rule, 'problems', (select count(*) from arena_problems p where p.competition_id = c.id),
    'points', (select sum(p.points) from arena_problems p where p.competition_id = c.id),
    'judge', auth.uid() is not null and (public.organizes_competition(c.id) or public.is_competition_judge(c.id)))
  from competitions c where c.id = p_comp and public.competition_visible(c.id)
$$;

-- the code rounds that wait for a final check by me (I organize or judge them)
create or replace function public.my_final_checks() returns table (id uuid, title text, ends_at timestamptz, programs int, unchecked int)
language sql stable security definer set search_path = public as $$
  select c.id, c.title, c.ends_at, count(s.id)::int, count(s.id) filter (where s.final_at is null)::int
  from competitions c left join lateral (
    select distinct on (coalesce(e.team_id, e.id), x.problem_id) x.id, x.final_at from arena_submissions x join competition_entries e on e.competition_id = x.competition_id and e.user_id = x.user_id
    where x.competition_id = c.id order by coalesce(e.team_id, e.id), x.problem_id, (x.passed::numeric / nullif(x.total, 0)) desc nulls last, x.created_at) s on true
  where auth.uid() is not null and c.kind = 'code' and c.status <> 'draft' and c.results_at is null and (c.ends_at <= now() or c.status = 'closed')
    and (public.organizes_competition(c.id) or public.is_competition_judge(c.id))
  group by c.id, c.title, c.ends_at order by c.ends_at
$$;

-- ---------- Permissions ----------
revoke execute on function public.my_final_checks() from public, anon;
grant execute on function public.my_final_checks() to authenticated, service_role;
revoke execute on function public.arena_score_entry(uuid, uuid), public.arena_may_send(text), public.arena_may_judge(uuid) from public, anon, authenticated;
revoke execute on function public.arena_inputs(text), public.arena_send(text, text, text, text[], jsonb, text), public.my_arena(), public.arena_share(uuid, boolean), public.arena_solutions(text),
  public.arena_thank(uuid, boolean), public.arena_round(uuid), public.arena_final_queue(uuid), public.arena_final_inputs(text), public.arena_final_save(uuid, text[]) from public, anon;
grant execute on function public.arena_inputs(text), public.arena_send(text, text, text, text[], jsonb, text), public.my_arena(), public.arena_share(uuid, boolean), public.arena_solutions(text),
  public.arena_thank(uuid, boolean), public.arena_round(uuid), public.arena_final_queue(uuid), public.arena_final_inputs(text), public.arena_final_save(uuid, text[]) to authenticated, service_role;
grant execute on function public.competition_extra(uuid), public.arena_round_open(uuid), public.arena_may_read(uuid), public.arena_runs_problem(uuid), public.arena_tidy(text), public.arena_facts(jsonb) to anon, authenticated, service_role;
