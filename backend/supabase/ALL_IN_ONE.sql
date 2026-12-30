-- ============================================================
-- Supademy: the whole database in one file (66 migrations, made by tools/build_sql.py).
-- Paste ALL of this into Supabase -> SQL Editor -> New query, then click Run.
-- Safe to run again: it keeps your data. The last result should say tables_found = 102.
-- (With the Supabase CLI, run `supabase db push` instead; it uses backend/supabase/migrations.)
-- ============================================================
-- >>> 20261128120000_brana_stem_base.sql
-- =====================================================================
-- BranaSpace migration 1: the Brana STEM database as it was before BranaSpace
-- (schema + phases 2 to 7 + the electricity fix + permissions).
-- Every statement is safe to run again, so this also runs cleanly on the live
-- database that was set up by pasting ALL_IN_ONE.sql.
-- =====================================================================
-- ---------------------------------------------------------------------
-- from schema.sql
-- ---------------------------------------------------------------------
-- =====================================================================
-- Brana STEM — database
-- Run this ONCE in Supabase: Dashboard → SQL Editor → New query → paste → Run.
-- Safe design: students can only see their own data; exam answers never
-- reach the browser; marking and certificates happen inside the database.
-- =====================================================================

create extension if not exists pgcrypto;

-- ---------- People ----------
create table if not exists public.profiles (
  id         uuid primary key references auth.users on delete cascade,
  username   text unique not null,
  full_name  text not null default '',
  role       text not null default 'student' check (role in ('student','teacher','admin')),
  grade      text not null default '',
  created_at timestamptz not null default now()
);

create or replace function public.is_staff() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select role in ('teacher','admin') from profiles where id = auth.uid()), false)
$$;

create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select role = 'admin' from profiles where id = auth.uid()), false)
$$;

-- Every new login gets a profile. The very first account becomes admin.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into profiles (id, username, full_name, grade, role)
  values (
    new.id,
    lower(coalesce(new.raw_user_meta_data->>'username', split_part(new.email, '@', 1))),
    coalesce(new.raw_user_meta_data->>'full_name', ''),
    coalesce(new.raw_user_meta_data->>'grade', ''),
    case when exists (select 1 from profiles where role = 'admin') then 'student' else 'admin' end
  );
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- Only an admin (or the server) may change someone's role.
create or replace function public.protect_role() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.role is distinct from old.role
     and not public.is_admin()
     and coalesce(auth.jwt()->>'role', '') <> 'service_role' then
    raise exception 'Only an admin can change roles';
  end if;
  return new;
end $$;

drop trigger if exists profiles_protect_role on public.profiles;
create trigger profiles_protect_role before update on public.profiles
  for each row execute function public.protect_role();

alter table public.profiles enable row level security;
drop policy if exists "profiles read" on public.profiles;
create policy "profiles read" on public.profiles for select
  using (id = auth.uid() or public.is_staff());
drop policy if exists "profiles staff update" on public.profiles;
create policy "profiles staff update" on public.profiles for update
  using (public.is_admin() or (public.is_staff() and role = 'student'));

-- ---------- Subjects and labs (managed in the Admin page) ----------
create table if not exists public.subjects (
  id          text primary key check (id ~ '^[a-z0-9-]+$'),
  name        text not null,
  am          text not null default '',
  color       text not null default '#3d6fe6',
  description text not null default '',
  position    int  not null default 0,
  published   boolean not null default true
);

create table if not exists public.labs (
  id           text primary key check (id ~ '^[a-z0-9-]+$'),
  subject_id   text not null references public.subjects on update cascade on delete cascade,
  kind         text not null default 'builtin' check (kind in ('builtin','embed','guide')),
  title        text not null,
  level        text not null default '',
  blurb        text not null default '',
  instructions text not null default '',
  embed_url    text not null default '',
  position     int  not null default 0,
  published    boolean not null default true,
  created_at   timestamptz not null default now()
);

alter table public.subjects enable row level security;
alter table public.labs     enable row level security;
drop policy if exists "subjects read" on public.subjects;
create policy "subjects read" on public.subjects for select using (published or public.is_staff());
drop policy if exists "subjects admin" on public.subjects;
create policy "subjects admin" on public.subjects for all using (public.is_admin()) with check (public.is_admin());
drop policy if exists "labs read" on public.labs;
create policy "labs read" on public.labs for select using (published or public.is_staff());
drop policy if exists "labs admin" on public.labs;
create policy "labs admin" on public.labs for all using (public.is_admin()) with check (public.is_admin());

-- ---------- Notice board ----------
create table if not exists public.news (
  id         uuid primary key default gen_random_uuid(),
  date       date not null default current_date,
  tag        text not null default '',
  title      text not null,
  body       text not null default '',
  link       text not null default '',
  link_text  text not null default '',
  created_by uuid references public.profiles on delete set null default auth.uid(),
  created_at timestamptz not null default now()
);
alter table public.news enable row level security;
drop policy if exists "news read" on public.news;
create policy "news read" on public.news for select using (true);
drop policy if exists "news staff" on public.news;
create policy "news staff" on public.news for all using (public.is_staff()) with check (public.is_staff());

-- ---------- Lab progress ----------
create table if not exists public.lab_progress (
  user_id      uuid not null references public.profiles on delete cascade,
  lab_id       text not null,
  subject_id   text not null default '',
  seconds      int  not null default 0,
  interactions int  not null default 0,
  completed    boolean not null default false,
  first_at     timestamptz not null default now(),
  last_at      timestamptz not null default now(),
  primary key (user_id, lab_id)
);
alter table public.lab_progress enable row level security;
drop policy if exists "progress read" on public.lab_progress;
create policy "progress read" on public.lab_progress for select
  using (user_id = auth.uid() or public.is_staff());

-- Called by the site every ~20 s while a student uses a lab.
-- A lab counts as COMPLETED after 2 minutes of use and (for built-in labs) 10 interactions.
create or replace function public.track_lab(p_lab text, p_subject text, p_kind text, p_seconds int, p_interactions int)
returns public.lab_progress
language plpgsql security definer set search_path = public as $$
declare r lab_progress;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  insert into lab_progress as lp (user_id, lab_id, subject_id, seconds, interactions)
  values (auth.uid(), p_lab, coalesce(p_subject, ''),
          least(greatest(coalesce(p_seconds, 0), 0), 60),
          least(greatest(coalesce(p_interactions, 0), 0), 200))
  on conflict (user_id, lab_id) do update set
    seconds      = lp.seconds + excluded.seconds,
    interactions = lp.interactions + excluded.interactions,
    subject_id   = excluded.subject_id,
    last_at      = now()
  returning * into r;
  if not r.completed and r.seconds >= 120 and (r.interactions >= 10 or coalesce(p_kind, '') <> 'builtin') then
    update lab_progress set completed = true
     where user_id = r.user_id and lab_id = r.lab_id returning * into r;
  end if;
  return r;
end $$;

-- ---------- Exams ----------
create table if not exists public.exams (
  id           uuid primary key default gen_random_uuid(),
  title        text not null,
  subject_id   text not null default '',
  grade        text not null default '',
  description  text not null default '',
  time_limit   int  not null default 20,   -- minutes, 0 = no limit
  pass_mark    int  not null default 60,   -- percent
  max_attempts int  not null default 1,    -- 0 = unlimited (practice)
  published    boolean not null default false,
  created_by   uuid references public.profiles on delete set null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);
create table if not exists public.exam_questions (
  id       uuid primary key default gen_random_uuid(),
  exam_id  uuid not null references public.exams on delete cascade,
  position int  not null default 0,
  question text not null,
  options  jsonb not null default '[]',
  answer   int  not null default 0,
  points   int  not null default 1
);
create table if not exists public.attempts (
  id           uuid primary key default gen_random_uuid(),
  exam_id      uuid not null references public.exams on delete cascade,
  user_id      uuid not null references public.profiles on delete cascade,
  answers      jsonb not null default '{}',
  detail       jsonb not null default '[]',  -- per question: chosen option and whether it was correct
  score        int not null default 0,
  max_score    int not null default 0,
  percent      numeric(5,1) not null default 0,
  passed       boolean not null default false,
  started_at   timestamptz,
  submitted_at timestamptz not null default now()
);
create index if not exists attempts_user on public.attempts (user_id);
create index if not exists attempts_exam on public.attempts (exam_id);

alter table public.exams          enable row level security;
alter table public.exam_questions enable row level security;
alter table public.attempts       enable row level security;
drop policy if exists "exams read" on public.exams;
create policy "exams read" on public.exams for select using ((published and auth.uid() is not null) or public.is_staff());
drop policy if exists "exams staff" on public.exams;
create policy "exams staff" on public.exams for all using (public.is_staff()) with check (public.is_staff());
drop policy if exists "questions staff" on public.exam_questions;
create policy "questions staff" on public.exam_questions for all using (public.is_staff()) with check (public.is_staff());
drop policy if exists "attempts read" on public.attempts;
create policy "attempts read" on public.attempts for select using (user_id = auth.uid() or public.is_staff());

-- Teachers save an exam and its questions in one step.
create or replace function public.save_exam(p_exam jsonb, p_questions jsonb) returns uuid
language plpgsql security definer set search_path = public as $$
declare v_id uuid;
begin
  if not is_staff() then raise exception 'Only teachers can save exams'; end if;
  v_id := nullif(p_exam->>'id', '')::uuid;
  if v_id is null then
    insert into exams (title, subject_id, grade, description, time_limit, pass_mark, max_attempts, published, created_by)
    values (p_exam->>'title', coalesce(p_exam->>'subject_id', ''), coalesce(p_exam->>'grade', ''),
            coalesce(p_exam->>'description', ''), coalesce((p_exam->>'time_limit')::int, 20),
            coalesce((p_exam->>'pass_mark')::int, 60), coalesce((p_exam->>'max_attempts')::int, 1),
            coalesce((p_exam->>'published')::boolean, false), auth.uid())
    returning id into v_id;
  else
    update exams set
      title = p_exam->>'title', subject_id = coalesce(p_exam->>'subject_id', ''), grade = coalesce(p_exam->>'grade', ''),
      description = coalesce(p_exam->>'description', ''), time_limit = coalesce((p_exam->>'time_limit')::int, 20),
      pass_mark = coalesce((p_exam->>'pass_mark')::int, 60), max_attempts = coalesce((p_exam->>'max_attempts')::int, 1),
      published = coalesce((p_exam->>'published')::boolean, false), updated_at = now()
    where id = v_id;
  end if;
  delete from exam_questions where exam_id = v_id;
  insert into exam_questions (exam_id, position, question, options, answer, points)
  select v_id, (q.ord - 1)::int, q.val->>'question', coalesce(q.val->'options', '[]'::jsonb),
         coalesce((q.val->>'answer')::int, 0), greatest(coalesce((q.val->>'points')::int, 1), 0)
  from jsonb_array_elements(coalesce(p_questions, '[]'::jsonb)) with ordinality as q(val, ord);
  return v_id;
end $$;

-- The exam paper a student sees: questions and options, never the answers.
create or replace function public.get_exam_paper(p_exam uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare e exams; used int;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into e from exams where id = p_exam;
  if e.id is null or (not e.published and not is_staff()) then raise exception 'This exam is not available'; end if;
  select count(*) into used from attempts where exam_id = p_exam and user_id = auth.uid();
  return jsonb_build_object(
    'exam', to_jsonb(e),
    'attempts_used', used,
    'questions', coalesce((select jsonb_agg(jsonb_build_object('id', q.id, 'question', q.question, 'options', q.options, 'points', q.points) order by q.position)
                           from exam_questions q where q.exam_id = p_exam), '[]'::jsonb));
end $$;

-- Marking happens here. Correct answers are only shown when no attempts remain (or for practice exams).
create or replace function public.submit_exam(p_exam uuid, p_answers jsonb, p_started timestamptz) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  e exams; used int; s int := 0; m int := 0; det jsonb := '[]'; reveal jsonb := '{}';
  q record; a int; ok boolean; pct numeric; res attempts; show boolean;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into e from exams where id = p_exam;
  if e.id is null or not e.published then raise exception 'This exam is not available'; end if;
  select count(*) into used from attempts where exam_id = p_exam and user_id = auth.uid();
  if e.max_attempts > 0 and used >= e.max_attempts then raise exception 'You have no attempts left for this exam'; end if;
  show := e.max_attempts = 0 or used + 1 >= e.max_attempts;
  for q in select * from exam_questions where exam_id = p_exam order by position loop
    a  := case when (p_answers->>(q.id::text)) ~ '^\d+$' then (p_answers->>(q.id::text))::int end;
    ok := a is not null and a = q.answer;
    m  := m + q.points;
    if ok then s := s + q.points; end if;
    det := det || jsonb_build_array(jsonb_build_object('id', q.id, 'chosen', a, 'correct', ok));
    if show then reveal := reveal || jsonb_build_object(q.id::text, q.answer); end if;
  end loop;
  pct := case when m > 0 then round(100.0 * s / m, 1) else 0 end;
  insert into attempts (exam_id, user_id, answers, detail, score, max_score, percent, passed, started_at)
  values (p_exam, auth.uid(), coalesce(p_answers, '{}'::jsonb), det, s, m, pct, pct >= e.pass_mark, p_started)
  returning * into res;
  return to_jsonb(res) || jsonb_build_object('answers_key', reveal);
end $$;

-- ---------- Certificates ----------
create table if not exists public.certificates (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references public.profiles on delete cascade,
  subject_id text not null,           -- a subject id, or 'all' for the STEM Scholar award
  level      int  not null check (level between 1 and 3),
  code       text unique not null,
  issued_at  timestamptz not null default now(),
  unique (user_id, subject_id, level)
);
alter table public.certificates enable row level security;
drop policy if exists "certificates read" on public.certificates;
create policy "certificates read" on public.certificates for select using (user_id = auth.uid() or public.is_staff());

-- Progress toward each level, per subject.
--   Level 1 Explorer:     opened every lab in the subject
--   Level 2 Investigator: completed every lab and passed at least 1 exam in the subject
--   Level 3 Scientist:    Investigator, passed at least 2 exams, best scores average 85% or more
--   STEM Scholar ('all'): Investigator in every subject
create or replace function public.certificate_status(p_user uuid default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare uid uuid := coalesce(p_user, auth.uid()); out jsonb := '[]'; s record;
  total int; opened int; done int; passed int; avg_best numeric; lvl int;
begin
  if uid is null or (uid is distinct from auth.uid() and not is_staff()) then raise exception 'Not allowed'; end if;
  for s in select * from subjects where published order by position loop
    select count(*) into total from labs where subject_id = s.id and published;
    select count(*) filter (where true), count(*) filter (where p.completed) into opened, done
      from lab_progress p join labs l on l.id = p.lab_id and l.published and l.subject_id = s.id
     where p.user_id = uid;
    select count(*), coalesce(avg(best), 0) into passed, avg_best from (
      select max(a.percent) as best from attempts a join exams e on e.id = a.exam_id
       where a.user_id = uid and e.subject_id = s.id group by a.exam_id having bool_or(a.passed)) t;
    lvl := 0;
    if total > 0 and opened >= total then lvl := 1; end if;
    if lvl = 1 and done >= total and passed >= 1 then lvl := 2; end if;
    if lvl = 2 and passed >= 2 and avg_best >= 85 then lvl := 3; end if;
    out := out || jsonb_build_array(jsonb_build_object('subject_id', s.id, 'labs_total', total, 'labs_opened', opened,
      'labs_completed', done, 'exams_passed', passed, 'avg_best', round(avg_best, 1), 'level', lvl));
  end loop;
  return out;
end $$;

-- Issues any certificates the student has earned and returns all of theirs.
create or replace function public.claim_certificates() returns setof public.certificates
language plpgsql security definer set search_path = public as $$
declare st jsonb; x jsonb; l int; all_ok boolean := true; n int := 0;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  st := certificate_status(auth.uid());
  for x in select * from jsonb_array_elements(st) loop
    if (x->>'labs_total')::int > 0 then
      n := n + 1;
      if (x->>'level')::int < 2 then all_ok := false; end if;
      for l in 1 .. (x->>'level')::int loop
        insert into certificates (user_id, subject_id, level, code)
        values (auth.uid(), x->>'subject_id', l,
                'BRS-' || upper(left(x->>'subject_id', 4)) || '-' || l || '-' || upper(substr(md5(gen_random_uuid()::text), 1, 6)))
        on conflict (user_id, subject_id, level) do nothing;
      end loop;
    end if;
  end loop;
  if n > 0 and all_ok then
    insert into certificates (user_id, subject_id, level, code)
    values (auth.uid(), 'all', 1, 'BRS-STEM-S-' || upper(substr(md5(gen_random_uuid()::text), 1, 6)))
    on conflict (user_id, subject_id, level) do nothing;
  end if;
  return query select * from certificates where user_id = auth.uid() order by issued_at;
end $$;

-- Anyone (even without logging in) can check a certificate code.
create or replace function public.verify_certificate(p_code text) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce((select jsonb_build_object('valid', true, 'full_name', p.full_name, 'subject_id', c.subject_id,
                   'subject_name', coalesce(s.name, 'All subjects'), 'level', c.level, 'issued_at', c.issued_at, 'code', c.code)
                   from certificates c join profiles p on p.id = c.user_id left join subjects s on s.id = c.subject_id
                   where upper(c.code) = upper(trim(p_code))),
                  jsonb_build_object('valid', false))
$$;
grant execute on function public.verify_certificate(text) to anon, authenticated;

-- =====================================================================
-- Starting content: the four labs and their built-in simulations.
-- =====================================================================
insert into public.subjects (id, name, am, color, description, position) values
  ('chemistry',   'Chemistry',   'ኬሚስትሪ',  '#e5483a', 'Mix chemicals in a virtual beaker, watch what forms, and read the balanced equation.', 1),
  ('physics',     'Physics',     'ፊዚክስ',    '#e9a400', 'Electricity and mechanics: build circuits, launch projectiles, swing pendulums and push boxes to discover the laws of motion and energy.', 2),
  ('biology',     'Biology',     'ባዮሎጂ',    '#2c9a59', 'Watch populations rise and fall, and molecules move across a cell membrane.', 3),
  ('math',        'Mathematics', 'ሂሳብ',     '#3d6fe6', 'Move graphs with sliders, spin the unit circle, and test probability with dice.', 4)
on conflict (id) do nothing;

insert into public.labs (id, subject_id, kind, title, level, blurb, position) values
  ('reaction-mixer',     'chemistry',   'builtin', 'Reaction mixer', 'Grade 9–10', 'Choose two chemicals, mix them, and see what happens and why.', 1),
  ('ph-scale',           'chemistry',   'builtin', 'pH and indicators', 'Grade 9', 'Test everyday substances with universal indicator and see how acidic or alkaline they are.', 2),
  ('circuit-builder',    'physics',     'builtin', 'Circuit builder: series and parallel', 'Grade 9–10', 'Change the battery and two bulbs, then compare series and parallel circuits using Ohm’s law (V = I × R).', 1),
  ('ohms-law',           'physics',     'builtin', 'Ohm’s law lab', 'Grade 9', 'Take readings like a real experiment and plot current against voltage to find resistance.', 2),
  ('predator-prey',      'biology',     'builtin', 'Predators and prey', 'Grade 10–11', 'Antelope eat grass and lions eat antelope. Change the rates and watch both populations rise and fall in cycles.', 1),
  ('membrane-diffusion', 'biology',     'builtin', 'Diffusion through a cell membrane', 'Grade 9–10', 'Small molecules slip through the pores of a membrane; big ones are blocked. Change pore size and temperature.', 2),
  ('graph-transformer',  'math',        'builtin', 'Graph transformer', 'Grade 9–12', 'Pick a function and stretch, squash and shift it with sliders: y = a·f(b(x − h)) + k.', 1),
  ('unit-circle',        'math',        'builtin', 'Unit circle and the sine wave', 'Grade 10–12', 'A point goes round a circle of radius 1. Its height traces the sine wave, its sideways position is cosine.', 2),
  ('dice-probability',   'math',        'builtin', 'Two dice: probability', 'Grade 9–11', 'Roll two dice many times. Why is 7 the most common total? Compare results with the theory.', 3)
on conflict (id) do nothing;

-- Examples of the two other lab kinds the admin can add: an embedded outside simulation and a hands-on guide.
insert into public.labs (id, subject_id, kind, title, level, blurb, instructions, embed_url, position) values
  ('phet-circuit-kit', 'physics', 'embed', 'Circuit construction kit (PhET)', 'Grade 9–12',
   'Build any circuit you like with wires, batteries, bulbs and switches. A free simulation from the University of Colorado.',
   'Build a circuit with one battery and two bulbs in series. Then rebuild it in parallel. Which bulbs are brighter, and why?',
   'https://phet.colorado.edu/sims/html/circuit-construction-kit-dc/latest/circuit-construction-kit-dc_en.html', 3),
  ('hands-on-fizz', 'chemistry', 'guide', 'Hands-on: vinegar and baking soda', 'Grade 9',
   'A safe real experiment to do in class after the reaction mixer.',
   E'You need: vinegar, baking soda, a clear cup, a spoon, a balloon and a small bottle.
1. Put two spoons of baking soda in the cup.
2. Predict what will happen when you add vinegar. Write it down.
3. Slowly pour in half a cup of vinegar and watch.
4. Now put baking soda inside a balloon, vinegar in the bottle, and stretch the balloon over the bottle neck.
5. Lift the balloon so the powder falls in. What fills the balloon?
Safety: wear goggles and do not taste anything.', '', 3)
on conflict (id) do nothing;

insert into public.news (date, tag, title, body, link, link_text)
select current_date, 'News', 'Student accounts are here', 'Log in to track your lab progress, take exams and earn Brana STEM certificates.', '#login', 'Log in'
where not exists (select 1 from public.news);

-- ---------------------------------------------------------------------
-- from phase2.sql
-- ---------------------------------------------------------------------
-- =====================================================================
-- Brana STEM — Phase 2: AI tutor and coding labs
-- Run ONCE in Supabase → SQL Editor, AFTER schema.sql. Safe to run again.
-- =====================================================================

-- ---------- AI per subject ----------
alter table public.subjects add column if not exists ai_enabled boolean not null default true;
alter table public.subjects add column if not exists ai_instructions text not null default '';

-- ---------- Coding labs: a 4th kind of lab with starter code and automatic checks ----------
alter table public.labs add column if not exists starter_code text not null default '';
alter table public.labs add column if not exists tests text not null default '';
alter table public.labs drop constraint if exists labs_kind_check;
alter table public.labs add constraint labs_kind_check check (kind in ('builtin','embed','guide','code'));

-- A coding lab is completed when all its checks pass in the student's browser.
create or replace function public.complete_code_lab(p_lab text) returns public.lab_progress
language plpgsql security definer set search_path = public as $$
declare l labs; r lab_progress;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into l from labs where id = p_lab and kind = 'code' and published;
  if l.id is null then raise exception 'Not a coding lab'; end if;
  insert into lab_progress as lp (user_id, lab_id, subject_id, seconds, interactions, completed)
  values (auth.uid(), l.id, l.subject_id, 0, 1, true)
  on conflict (user_id, lab_id) do update set completed = true, interactions = lp.interactions + 1, last_at = now()
  returning * into r;
  return r;
end $$;

-- ---------- Settings the admin can change (AI limits) ----------
create table if not exists public.app_settings (
  key   text primary key,
  value jsonb not null
);
alter table public.app_settings enable row level security;
drop policy if exists "settings read" on public.app_settings;
create policy "settings read" on public.app_settings for select using (key = 'about' or (auth.uid() is not null and (key <> 'teacher_code' or public.is_admin())));
drop policy if exists "settings admin" on public.app_settings;
create policy "settings admin" on public.app_settings for all using (public.is_admin()) with check (public.is_admin());
insert into public.app_settings (key, value) values
  ('ai', '{"enabled": true, "student_daily": 20, "teacher_daily": 100}')
on conflict (key) do nothing;

-- ---------- AI usage: questions asked per person per day ----------
create table if not exists public.ai_usage (
  user_id uuid not null references public.profiles on delete cascade,
  day     date not null default current_date,
  count   int  not null default 0,
  primary key (user_id, day)
);
alter table public.ai_usage enable row level security;
drop policy if exists "ai usage read" on public.ai_usage;
create policy "ai usage read" on public.ai_usage for select using (user_id = auth.uid() or public.is_staff());

-- Called only by the server (tutor function): counts one question if the daily limit allows it.
create or replace function public.ai_take(p_user uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare s jsonb; role_ text; lim int; n int;
begin
  select value into s from app_settings where key = 'ai';
  s := coalesce(s, '{}'::jsonb);
  if not coalesce((s->>'enabled')::boolean, true) then
    return jsonb_build_object('allowed', false, 'reason', 'off');
  end if;
  select role into role_ from profiles where id = p_user;
  if role_ is null then return jsonb_build_object('allowed', false, 'reason', 'nouser'); end if;
  lim := case when role_ = 'student' then coalesce((s->>'student_daily')::int, 20) else coalesce((s->>'teacher_daily')::int, 100) end;
  insert into ai_usage as u (user_id, day, count) values (p_user, current_date, 1)
  on conflict (user_id, day) do update set count = u.count + 1 where u.count < lim
  returning count into n;
  if n is null then
    return jsonb_build_object('allowed', false, 'reason', 'limit', 'limit', lim);
  end if;
  return jsonb_build_object('allowed', true, 'used', n, 'limit', lim, 'role', role_);
end $$;
revoke execute on function public.ai_take(uuid) from public, anon, authenticated;
grant execute on function public.ai_take(uuid) to service_role;

-- ---------- Starting content: a Coding subject with four exercises ----------
insert into public.subjects (id, name, am, color, description, position) values
  ('coding', 'Coding', 'ፕሮግራሚንግ', '#0e8a8a', 'Write real Python in your browser: solve science and maths problems with code, and get your work checked straight away.', 5)
on conflict (id) do nothing;

insert into public.labs (id, subject_id, kind, title, level, blurb, instructions, starter_code, tests, position) values
('py-average', 'coding', 'code', 'Python first steps: class average', 'Grade 9',
 'Your first Python function: work out the average of a list of marks.',
 E'Finish the function average(marks) so it returns the average of the numbers in the list.\nPress Run to try it, then Check to test your answer.',
 E'# Finish the function so it returns the average of the marks.\ndef average(marks):\n    # Hint: use sum(marks) and len(marks)\n    return 0\n\nprint("Average:", average([70, 80, 90]))\n',
 E'assert average([70, 80, 90]) == 80, "average([70, 80, 90]) should be 80"\nassert average([50]) == 50, "With one mark, the average is that mark"\nassert abs(average([1, 2]) - 1.5) < 1e-9, "average([1, 2]) should be 1.5"',
 1),
('py-ohms-law', 'coding', 'code', 'Ohm''s law calculator', 'Grade 9–10',
 'Turn the formula V = I × R into Python functions for current and power.',
 E'Write current(voltage, resistance), which returns I = V ÷ R.\nThen write power(voltage, resistance), which returns P = V² ÷ R.\nCompare with the Ohm''s law lab in Electricity.',
 E'def current(voltage, resistance):\n    # I = V / R\n    return 0\n\ndef power(voltage, resistance):\n    # P = V * V / R\n    return 0\n\nprint("6 V across 3 ohms:", current(6, 3), "A and", power(6, 3), "W")\n',
 E'assert current(6, 3) == 2, "current(6, 3) should be 2 A"\nassert current(12, 4) == 3, "current(12, 4) should be 3 A"\nassert power(6, 3) == 12, "power(6, 3) should be 12 W"\nassert abs(power(9, 2) - 40.5) < 1e-9, "power(9, 2) should be 40.5 W"',
 2),
('py-projectile', 'coding', 'code', 'Physics with code: how far does a ball fly?', 'Grade 10–12',
 'Use the projectile formula to find the best angle to throw, and draw a graph with matplotlib.',
 E'A ball thrown at speed v and angle θ on flat ground lands R = v² × sin(2θ) ÷ g away (g = 9.8 m/s²).\n1. Finish flight_range(speed, angle_deg). Remember math.sin needs radians: use math.radians().\n2. Run it and find which angle gives the longest throw.\n3. Bonus: remove the # signs at the bottom to draw a graph.',
 E'import math\ng = 9.8\n\ndef flight_range(speed, angle_deg):\n    # R = v² × sin(2θ) / g\n    return 0\n\nfor angle in [15, 30, 45, 60, 75]:\n    print(angle, "degrees ->", round(flight_range(20, angle), 1), "m")\n\n# Bonus: draw the graph (remove the # signs below)\n# import matplotlib.pyplot as plt\n# angles = list(range(0, 91, 5))\n# plt.plot(angles, [flight_range(20, a) for a in angles])\n# plt.xlabel("Angle (degrees)")\n# plt.ylabel("Range (m)")\n# plt.show()\n',
 E'assert abs(flight_range(10, 45) - 10.204) < 0.01, "flight_range(10, 45) should be about 10.2 m"\nassert abs(flight_range(10, 90)) < 1e-6, "Thrown straight up (90°), the ball lands where it started"\nassert abs(flight_range(20, 30) - 35.35) < 0.01, "flight_range(20, 30) should be about 35.35 m"',
 3),
('py-primes', 'coding', 'code', 'Maths with code: prime numbers', 'Grade 9–11',
 'Write a function that decides whether a number is prime, then list the primes below 100.',
 E'A prime number has exactly two factors: 1 and itself. 1 is not prime.\nFinish is_prime(n) so it returns True or False.\nHint: try dividing n by every number from 2 up to n − 1 (or up to √n to be faster).',
 E'def is_prime(n):\n    # Return True if n is prime, otherwise False\n    return False\n\nprimes = [n for n in range(100) if is_prime(n)]\nprint(len(primes), "primes below 100:", primes)\n',
 E'assert is_prime(2), "2 is prime"\nassert is_prime(13), "13 is prime"\nassert is_prime(97), "97 is prime"\nassert not is_prime(1), "1 is not prime"\nassert not is_prime(0), "0 is not prime"\nassert not is_prime(15), "15 = 3 × 5 is not prime"\nassert not is_prime(49), "49 = 7 × 7 is not prime"',
 4)
on conflict (id) do nothing;

-- ---------------------------------------------------------------------
-- from phase3.sql
-- ---------------------------------------------------------------------
-- =====================================================================
-- Brana STEM — Phase 3: e-learning courses, assignments, AI model list
-- Run ONCE in Supabase → SQL Editor, AFTER schema.sql and phase2.sql. Safe to run again.
-- =====================================================================

-- ---------- Courses and lessons ----------
create table if not exists public.courses (
  id          uuid primary key default gen_random_uuid(),
  title       text not null,
  subject_id  text not null default '',
  grade       text not null default '',
  description text not null default '',
  color       text not null default '#1f3f99',
  published   boolean not null default false,
  position    int not null default 0,
  created_by  uuid references public.profiles on delete set null default auth.uid(),
  created_at  timestamptz not null default now()
);

create table if not exists public.lessons (
  id        uuid primary key default gen_random_uuid(),
  course_id uuid not null references public.courses on delete cascade,
  position  int not null default 0,
  title     text not null,
  body      text not null default '',
  video_url text not null default '',
  resources text not null default '',   -- one per line: Title | https://link
  lab_id    text not null default '',
  exam_id   uuid,
  minutes   int not null default 10
);

create table if not exists public.lesson_progress (
  user_id      uuid not null references public.profiles on delete cascade,
  lesson_id    uuid not null references public.lessons on delete cascade,
  course_id    uuid not null references public.courses on delete cascade,
  completed_at timestamptz not null default now(),
  primary key (user_id, lesson_id)
);

create table if not exists public.assignments (
  id           uuid primary key default gen_random_uuid(),
  course_id    uuid not null references public.courses on delete cascade,
  position     int not null default 0,
  title        text not null,
  instructions text not null default '',
  due_date     date,
  points       int not null default 10,
  published    boolean not null default true,
  created_at   timestamptz not null default now()
);

create table if not exists public.submissions (
  id            uuid primary key default gen_random_uuid(),
  assignment_id uuid not null references public.assignments on delete cascade,
  user_id       uuid not null references public.profiles on delete cascade default auth.uid(),
  answer        text not null default '',
  submitted_at  timestamptz not null default now(),
  grade         int,
  feedback      text not null default '',
  graded_at     timestamptz,
  graded_by     uuid references public.profiles on delete set null,
  unique (assignment_id, user_id)
);

create or replace function public.course_visible(p_course uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select published from courses where id = p_course), false) or is_staff()
$$;

alter table public.courses         enable row level security;
alter table public.lessons         enable row level security;
alter table public.lesson_progress enable row level security;
alter table public.assignments     enable row level security;
alter table public.submissions     enable row level security;

drop policy if exists "courses read" on public.courses;
create policy "courses read" on public.courses for select using ((published and auth.uid() is not null) or public.is_staff());
drop policy if exists "courses staff" on public.courses;
create policy "courses staff" on public.courses for all using (public.is_staff()) with check (public.is_staff());

drop policy if exists "lessons read" on public.lessons;
create policy "lessons read" on public.lessons for select using (auth.uid() is not null and public.course_visible(course_id));
drop policy if exists "lessons staff" on public.lessons;
create policy "lessons staff" on public.lessons for all using (public.is_staff()) with check (public.is_staff());

drop policy if exists "lesson progress read" on public.lesson_progress;
create policy "lesson progress read" on public.lesson_progress for select using (user_id = auth.uid() or public.is_staff());
drop policy if exists "lesson progress add" on public.lesson_progress;
create policy "lesson progress add" on public.lesson_progress for insert with check (user_id = auth.uid() and public.course_visible(course_id));
drop policy if exists "lesson progress remove" on public.lesson_progress;
create policy "lesson progress remove" on public.lesson_progress for delete using (user_id = auth.uid());

drop policy if exists "assignments read" on public.assignments;
create policy "assignments read" on public.assignments for select using ((published and auth.uid() is not null and public.course_visible(course_id)) or public.is_staff());
drop policy if exists "assignments staff" on public.assignments;
create policy "assignments staff" on public.assignments for all using (public.is_staff()) with check (public.is_staff());

drop policy if exists "submissions read" on public.submissions;
create policy "submissions read" on public.submissions for select using (user_id = auth.uid() or public.is_staff());
drop policy if exists "submissions add" on public.submissions;
create policy "submissions add" on public.submissions for insert with check (user_id = auth.uid());
drop policy if exists "submissions edit own" on public.submissions;
create policy "submissions edit own" on public.submissions for update using (user_id = auth.uid() and grade is null) with check (user_id = auth.uid());
drop policy if exists "submissions grade" on public.submissions;
create policy "submissions grade" on public.submissions for update using (public.is_staff()) with check (public.is_staff());

-- Students can only change their answer; only teachers can set grades and feedback.
create or replace function public.guard_submission() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if public.is_staff() then
    if tg_op = 'UPDATE' and (new.grade is distinct from old.grade or new.feedback is distinct from old.feedback) then
      new.graded_at := now(); new.graded_by := auth.uid();
    end if;
    return new;
  end if;
  if tg_op = 'INSERT' then
    new.grade := null; new.feedback := ''; new.graded_at := null; new.graded_by := null; new.submitted_at := now();
  else
    new.grade := old.grade; new.feedback := old.feedback; new.graded_at := old.graded_at; new.graded_by := old.graded_by;
    new.user_id := old.user_id; new.assignment_id := old.assignment_id; new.submitted_at := now();
  end if;
  return new;
end $$;
drop trigger if exists submissions_guard on public.submissions;
create trigger submissions_guard before insert or update on public.submissions
  for each row execute function public.guard_submission();

-- Teachers save a course with its lessons and assignments in one step.
-- Lessons/assignments keep their ids, so student progress is not lost when a course is edited.
create or replace function public.save_course(p_course jsonb, p_lessons jsonb, p_assignments jsonb) returns uuid
language plpgsql security definer set search_path = public as $$
declare v_id uuid; v_item uuid; x jsonb; i int := 0; keep uuid[] := '{}';
begin
  if not is_staff() then raise exception 'Only teachers can save courses'; end if;
  v_id := nullif(p_course->>'id', '')::uuid;
  if v_id is null or not exists (select 1 from courses where id = v_id) then
    insert into courses (id, title, subject_id, grade, description, color, published, position)
    values (coalesce(v_id, gen_random_uuid()), p_course->>'title', coalesce(p_course->>'subject_id', ''), coalesce(p_course->>'grade', ''),
            coalesce(p_course->>'description', ''), coalesce(p_course->>'color', '#1f3f99'), coalesce((p_course->>'published')::boolean, false),
            coalesce((p_course->>'position')::int, 0))
    returning id into v_id;
  else
    update courses set title = p_course->>'title', subject_id = coalesce(p_course->>'subject_id', ''), grade = coalesce(p_course->>'grade', ''),
      description = coalesce(p_course->>'description', ''), color = coalesce(p_course->>'color', '#1f3f99'),
      published = coalesce((p_course->>'published')::boolean, false), position = coalesce((p_course->>'position')::int, 0)
    where id = v_id;
  end if;

  for x in select * from jsonb_array_elements(coalesce(p_lessons, '[]')) loop
    i := i + 1;
    insert into lessons (id, course_id, position, title, body, video_url, resources, lab_id, exam_id, minutes)
    values (coalesce(nullif(x->>'id', '')::uuid, gen_random_uuid()), v_id, i, x->>'title', coalesce(x->>'body', ''), coalesce(x->>'video_url', ''),
            coalesce(x->>'resources', ''), coalesce(x->>'lab_id', ''), nullif(x->>'exam_id', '')::uuid, coalesce((x->>'minutes')::int, 10))
    on conflict (id) do update set position = excluded.position, title = excluded.title, body = excluded.body, video_url = excluded.video_url,
      resources = excluded.resources, lab_id = excluded.lab_id, exam_id = excluded.exam_id, minutes = excluded.minutes
    returning id into v_item;
    keep := keep || v_item;
  end loop;
  delete from lessons where course_id = v_id and not (id = any(keep));

  keep := '{}'; i := 0;
  for x in select * from jsonb_array_elements(coalesce(p_assignments, '[]')) loop
    i := i + 1;
    insert into assignments (id, course_id, position, title, instructions, due_date, points, published)
    values (coalesce(nullif(x->>'id', '')::uuid, gen_random_uuid()), v_id, i, x->>'title', coalesce(x->>'instructions', ''),
            nullif(x->>'due_date', '')::date, coalesce((x->>'points')::int, 10), coalesce((x->>'published')::boolean, true))
    on conflict (id) do update set position = excluded.position, title = excluded.title, instructions = excluded.instructions,
      due_date = excluded.due_date, points = excluded.points, published = excluded.published
    returning id into v_item;
    keep := keep || v_item;
  end loop;
  delete from assignments where course_id = v_id and not (id = any(keep));
  return v_id;
end $$;

-- ---------- AI Studio: the list of models the admin allows ----------
insert into public.app_settings (key, value) values ('ai_models', '[
  {"key":"claude","label":"Claude","provider":"anthropic","model":"claude-haiku-5-5","enabled":true,"staff_only":false},
  {"key":"gpt","label":"ChatGPT","provider":"openai","model":"gpt-6-luna","enabled":true,"staff_only":false},
  {"key":"gemini","label":"Gemini","provider":"gemini","model":"gemini-3.8-flash","enabled":true,"staff_only":false},
  {"key":"claude-pro","label":"Claude (advanced)","provider":"anthropic","model":"claude-sonnet-5-5","enabled":true,"staff_only":true}
]') on conflict (key) do nothing;

-- ---------- A starter course (added only the first time) ----------
do $seed$ begin
if not exists (select 1 from public.courses where id = '00000000-0000-4000-8000-000000000001') then
insert into public.courses (id, title, subject_id, grade, description, color, published, position) values
  ('00000000-0000-4000-8000-000000000001', 'Electricity basics', 'physics', 'Grade 9–10',
   'Current, voltage and resistance in four short lessons, with simulations, a hands-on task and a short exam.', '#e9a400', true, 1);

insert into public.lessons (id, course_id, position, title, body, lab_id, minutes) values
  ('00000000-0000-4000-8000-000000000011', '00000000-0000-4000-8000-000000000001', 1, 'What is electric current?',
   E'Electric current is a flow of electric charge. In metal wires, the charges that move are tiny particles called electrons.\nWe measure current in amperes (A) with an ammeter.\nKey ideas:\n- A circuit must be a complete loop for current to flow.\n- A switch opens or closes the loop.\n- More current through a bulb makes it brighter.\nOpen the circuit builder below and open and close the switch. Watch the electrons stop and start.', 'circuit-builder', 10),
  ('00000000-0000-4000-8000-000000000012', '00000000-0000-4000-8000-000000000001', 2, 'Voltage and resistance: Ohm''s law',
   E'Voltage (V, in volts) is the push that drives the current. Resistance (R, in ohms Ω) is how much a component resists the current.\nOhm''s law links them: V = I × R, so I = V ÷ R.\nExample: a 12 V battery and a 4 Ω resistor give I = 12 ÷ 4 = 3 A.\nIn the Ohm''s law lab, take at least three readings and find the mystery resistance from the graph.', 'ohms-law', 15),
  ('00000000-0000-4000-8000-000000000013', '00000000-0000-4000-8000-000000000001', 3, 'Series and parallel circuits',
   E'In a series circuit there is one path: the same current flows through every bulb, and resistances add up.\nIn a parallel circuit each bulb has its own path: each gets the full battery voltage, and if one bulb breaks the others stay on.\nThat is why the lights in a house are connected in parallel.\nUse the circuit builder to compare the brightness of the bulbs in series and in parallel.', 'circuit-builder', 15),
  ('00000000-0000-4000-8000-000000000014', '00000000-0000-4000-8000-000000000001', 4, 'Build it with code',
   E'Scientists and engineers use code to do calculations quickly.\nWrite a Python calculator for current and power in the coding exercise.', 'py-ohms-law', 15);

insert into public.assignments (id, course_id, position, title, instructions, points) values
  ('00000000-0000-4000-8000-000000000021', '00000000-0000-4000-8000-000000000001', 1, 'Electricity at home',
   E'Look at the electrical things in your home or school.\n1. Name three devices and say what they change electrical energy into.\n2. Are the lights in your home in series or in parallel? How do you know?\n3. Give one rule for using electricity safely.', 10);
end if;
end $seed$;

-- ---------------------------------------------------------------------
-- from phase4.sql
-- ---------------------------------------------------------------------
-- =====================================================================
-- Brana STEM — Phase 4: Physics, new labs, classes (classroom), student sign-up
-- Run AFTER schema.sql, phase2.sql and phase3.sql (or just run ALL_IN_ONE.sql). Safe to run again.
-- =====================================================================

-- ---------- Electricity becomes part of Physics ----------
-- Works whether the database has only Electricity, only Physics, or both (e.g. an old setup file was run again).
do $$ begin
  if exists (select 1 from public.subjects where id = 'electricity') and not exists (select 1 from public.subjects where id = 'physics') then
    update public.subjects set id = 'physics', name = 'Physics', am = 'ፊዚክስ',
      description = 'Electricity and mechanics: build circuits, launch projectiles, swing pendulums and push boxes to discover the laws of motion and energy.'
    where id = 'electricity';   -- labs follow automatically (on update cascade)
  end if;
end $$;
insert into public.subjects (id, name, am, color, description, position) values
  ('physics', 'Physics', 'ፊዚክስ', '#e9a400', 'Electricity and mechanics: build circuits, launch projectiles, swing pendulums and push boxes to discover the laws of motion and energy.', 2)
on conflict (id) do nothing;
update public.labs          set subject_id = 'physics' where subject_id = 'electricity';
update public.exams         set subject_id = 'physics' where subject_id = 'electricity';
update public.lab_progress  set subject_id = 'physics' where subject_id = 'electricity';
delete from public.certificates e where e.subject_id = 'electricity'
  and exists (select 1 from public.certificates p where p.user_id = e.user_id and p.subject_id = 'physics' and p.level = e.level);
update public.certificates  set subject_id = 'physics' where subject_id = 'electricity';
update public.courses       set subject_id = 'physics' where subject_id = 'electricity';
do $$ begin
  if to_regclass('public.classes') is not null then update public.classes set subject_id = 'physics' where subject_id = 'electricity'; end if;
end $$;
delete from public.subjects where id = 'electricity';
update public.subjects set description = 'Explore the human body, the beating heart and the cell, and watch populations and molecules change.' where id = 'biology' and description like 'Watch populations%';
update public.subjects set description = 'Mix chemicals, watch reactions happen particle by particle, and balance chemical equations.' where id = 'chemistry' and description like 'Mix chemicals in a virtual beaker%';

-- ---------- New built-in labs ----------
insert into public.labs (id, subject_id, kind, title, level, blurb, position) values
  ('projectile-motion', 'physics',  'builtin', 'Projectile motion: launch and land', 'Grade 9–11', 'Change the launch angle, speed and planet, then predict where the ball will land. Can you hit the target?', 4),
  ('pendulum-energy',   'physics',  'builtin', 'Pendulum and energy', 'Grade 10–12', 'Watch energy change between kinetic and potential as a pendulum swings. What changes the time of one swing?', 5),
  ('forces-motion',     'physics',  'builtin', 'Forces and motion: F = m × a', 'Grade 9–10', 'Push a box with different forces, masses and surfaces. See how friction and net force decide the acceleration.', 6),
  ('body-explorer',     'biology',  'builtin', 'Human body explorer', 'Grade 9–10', 'Click the organs to learn what they do, and switch on body systems to watch blood flow, breathing, digestion and nerve signals.', 0),
  ('heart-detail',      'biology',  'builtin', 'Inside the heart', 'Grade 10–12', 'Watch the four chambers, valves and blood flow through one heartbeat. Slow it down to see each step.', 0),
  ('cell-explorer',     'biology',  'builtin', 'Cell explorer: animal and plant cells', 'Grade 9', 'Compare an animal cell with a plant cell. Click each part to find out what it does.', 0),
  ('collision-theory',  'chemistry','builtin', 'Reactions up close: collision theory', 'Grade 10–11', 'Watch particles A and B collide and react to make AB. Change the temperature, concentration and catalyst and compare the reaction rates.', 2),
  ('balance-equations', 'chemistry','builtin', 'Balancing chemical equations', 'Grade 9–10', 'Atoms are never created or destroyed in a reaction. Change the numbers in front of each formula until every atom is balanced.', 3)
on conflict (id) do nothing;

-- ---------- Classes (like Google Classroom) ----------
create or replace function public.gen_class_code() returns text
language plpgsql volatile set search_path = public as $$
declare chars text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'; c text; i int;
begin
  loop
    c := ''; for i in 1..6 loop c := c || substr(chars, 1 + floor(random() * length(chars))::int, 1); end loop;
    exit when not exists (select 1 from classes where code = c);
  end loop;
  return c;
end $$;

create table if not exists public.classes (
  id          uuid primary key default gen_random_uuid(),
  name        text not null,
  subject_id  text not null default '',
  grade       text not null default '',
  description text not null default '',
  color       text not null default '#1f3f99',
  code        text unique,
  owner_id    uuid references public.profiles on delete set null default auth.uid(),
  archived    boolean not null default false,
  created_at  timestamptz not null default now()
);
create table if not exists public.class_members (
  class_id  uuid not null references public.classes on delete cascade,
  user_id   uuid not null references public.profiles on delete cascade,
  role      text not null default 'student' check (role in ('student','teacher')),
  joined_at timestamptz not null default now(),
  primary key (class_id, user_id)
);
create table if not exists public.class_posts (
  id         uuid primary key default gen_random_uuid(),
  class_id   uuid not null references public.classes on delete cascade,
  author_id  uuid references public.profiles on delete set null default auth.uid(),
  kind       text not null default 'announcement' check (kind in ('announcement','material','course','exam','assignment','lab')),
  title      text not null default '',
  body       text not null default '',
  ref_id     text not null default '',
  link       text not null default '',
  due_date   date,
  created_at timestamptz not null default now()
);
create table if not exists public.post_comments (
  id         uuid primary key default gen_random_uuid(),
  post_id    uuid not null references public.class_posts on delete cascade,
  author_id  uuid not null references public.profiles on delete cascade default auth.uid(),
  body       text not null,
  created_at timestamptz not null default now()
);
create index if not exists class_posts_class on public.class_posts (class_id);
create index if not exists post_comments_post on public.post_comments (post_id);

create or replace function public.class_code_default() returns trigger
language plpgsql set search_path = public as $$
begin if new.code is null or new.code = '' then new.code := gen_class_code(); end if; new.code := upper(new.code); return new; end $$;
drop trigger if exists classes_code on public.classes;
create trigger classes_code before insert on public.classes for each row execute function public.class_code_default();

-- the teacher who creates a class becomes its teacher member
create or replace function public.class_owner_member() returns trigger
language plpgsql security definer set search_path = public as $$
begin if new.owner_id is not null then insert into class_members (class_id, user_id, role) values (new.id, new.owner_id, 'teacher') on conflict do nothing; end if; return new; end $$;
drop trigger if exists classes_owner on public.classes;
create trigger classes_owner after insert on public.classes for each row execute function public.class_owner_member();

create or replace function public.is_class_member(p_class uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from class_members where class_id = p_class and user_id = auth.uid())
$$;

alter table public.classes       enable row level security;
alter table public.class_members enable row level security;
alter table public.class_posts   enable row level security;
alter table public.post_comments enable row level security;

drop policy if exists "classes read" on public.classes;
create policy "classes read" on public.classes for select using (public.is_staff() or public.is_class_member(id));
drop policy if exists "classes staff" on public.classes;
create policy "classes staff" on public.classes for all using (public.is_staff()) with check (public.is_staff());

drop policy if exists "members read" on public.class_members;
create policy "members read" on public.class_members for select using (public.is_staff() or user_id = auth.uid() or public.is_class_member(class_id));
drop policy if exists "members staff add" on public.class_members;
create policy "members staff add" on public.class_members for insert with check (public.is_staff());
drop policy if exists "members remove" on public.class_members;
create policy "members remove" on public.class_members for delete using (public.is_staff() or user_id = auth.uid());

drop policy if exists "posts read" on public.class_posts;
create policy "posts read" on public.class_posts for select using (public.is_staff() or public.is_class_member(class_id));
drop policy if exists "posts staff" on public.class_posts;
create policy "posts staff" on public.class_posts for all using (public.is_staff()) with check (public.is_staff());

drop policy if exists "comments read" on public.post_comments;
create policy "comments read" on public.post_comments for select using (public.is_staff() or exists (select 1 from class_posts p where p.id = post_id and public.is_class_member(p.class_id)));
drop policy if exists "comments add" on public.post_comments;
create policy "comments add" on public.post_comments for insert with check (author_id = auth.uid() and (public.is_staff() or exists (select 1 from class_posts p where p.id = post_id and public.is_class_member(p.class_id))));
drop policy if exists "comments remove" on public.post_comments;
create policy "comments remove" on public.post_comments for delete using (public.is_staff() or author_id = auth.uid());

-- Students join with a code
create or replace function public.join_class(p_code text) returns public.classes
language plpgsql security definer set search_path = public as $$
declare c classes;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into c from classes where code = upper(trim(p_code)) and not archived;
  if c.id is null then raise exception 'No class has that code. Check it with your teacher.'; end if;
  insert into class_members (class_id, user_id, role) values (c.id, auth.uid(), case when is_staff() then 'teacher' else 'student' end) on conflict do nothing;
  return c;
end $$;

-- Names of the people in a class (students can only read their own profile directly)
create or replace function public.class_people(p_class uuid) returns table (user_id uuid, full_name text, username text, grade text, role text, joined_at timestamptz)
language sql stable security definer set search_path = public as $$
  select m.user_id, p.full_name, case when is_staff() then p.username else '' end, p.grade, m.role, m.joined_at
  from class_members m join profiles p on p.id = m.user_id
  where m.class_id = p_class and (is_staff() or is_class_member(p_class))
  order by m.role desc, p.full_name
$$;

create or replace function public.reset_class_code(p_class uuid) returns text
language plpgsql security definer set search_path = public as $$
declare c text;
begin
  if not is_staff() then raise exception 'Teachers only'; end if;
  c := gen_class_code(); update classes set code = c where id = p_class; return c;
end $$;

-- ---------- Student sign-up setting ----------
insert into public.app_settings (key, value) values ('signup', '{"enabled": true}') on conflict (key) do nothing;

-- ---------------------------------------------------------------------
-- from phase5.sql
-- ---------------------------------------------------------------------
-- =====================================================================
-- Brana STEM — Phase 5: teacher sign-up with approval, ratings, likes, class leaderboard
-- Run AFTER phase4.sql (or just run ALL_IN_ONE.sql). Safe to run again.
-- =====================================================================

-- ---------- Teachers who signed up wait for approval ('pending') ----------
alter table public.profiles drop constraint if exists profiles_role_check;
alter table public.profiles add constraint profiles_role_check check (role in ('student','teacher','admin','pending','parent','tutor'));  -- parent and tutor: BranaSpace (kept here so this file can run again after the foundation)

-- The school teacher code: a teacher who signs up with it is approved at once.
-- Only the admin can read it (it is hidden from everyone else).
insert into public.app_settings (key, value)
values ('teacher_code', jsonb_build_object('enabled', true, 'code', upper(substr(md5(gen_random_uuid()::text), 1, 8))))
on conflict (key) do nothing;
drop policy if exists "settings read" on public.app_settings;
create policy "settings read" on public.app_settings for select
  using (key = 'about' or (auth.uid() is not null and (key <> 'teacher_code' or public.is_admin())));

-- A teacher waiting for approval cannot join classes yet
create or replace function public.join_class(p_code text) returns public.classes
language plpgsql security definer set search_path = public as $$
declare c classes;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  if (select role from profiles where id = auth.uid()) = 'pending' then raise exception 'Your teacher account is waiting for the admin to approve it.'; end if;
  select * into c from classes where code = upper(trim(p_code)) and not archived;
  if c.id is null then raise exception 'No class has that code. Check it with your teacher.'; end if;
  insert into class_members (class_id, user_id, role) values (c.id, auth.uid(), case when is_staff() then 'teacher' else 'student' end) on conflict do nothing;
  return c;
end $$;

-- ---------- Likes on class posts ----------
create table if not exists public.post_likes (
  post_id    uuid not null references public.class_posts on delete cascade,
  user_id    uuid not null references public.profiles on delete cascade default auth.uid(),
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);
alter table public.post_likes enable row level security;
drop policy if exists "likes read" on public.post_likes;
create policy "likes read" on public.post_likes for select
  using (public.is_staff() or exists (select 1 from class_posts p where p.id = post_id and public.is_class_member(p.class_id)));
drop policy if exists "likes add" on public.post_likes;
create policy "likes add" on public.post_likes for insert
  with check (user_id = auth.uid() and (public.is_staff() or exists (select 1 from class_posts p where p.id = post_id and public.is_class_member(p.class_id))));
drop policy if exists "likes remove" on public.post_likes;
create policy "likes remove" on public.post_likes for delete using (user_id = auth.uid());

-- ---------- Star ratings (1–5) for classes, labs and courses ----------
create table if not exists public.ratings (
  id          uuid primary key default gen_random_uuid(),
  target_type text not null check (target_type in ('class','lab','course')),
  target_id   text not null,
  user_id     uuid not null references public.profiles on delete cascade default auth.uid(),
  stars       int  not null check (stars between 1 and 5),
  comment     text not null default '' check (length(comment) <= 1000),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  unique (target_type, target_id, user_id)
);
create index if not exists ratings_target on public.ratings (target_type, target_id);
alter table public.ratings enable row level security;
-- people see their own ratings; teachers see all (with comments). Writing goes through rate().
drop policy if exists "ratings read" on public.ratings;
create policy "ratings read" on public.ratings for select using (user_id = auth.uid() or public.is_staff());
drop policy if exists "ratings remove" on public.ratings;
create policy "ratings remove" on public.ratings for delete using (user_id = auth.uid() or public.is_admin());

create or replace function public.rate(p_type text, p_target text, p_stars int, p_comment text default '') returns public.ratings
language plpgsql security definer set search_path = public as $$
declare me profiles; r ratings;
begin
  select * into me from profiles where id = auth.uid();
  if me.id is null then raise exception 'Please log in to rate'; end if;
  if me.role = 'pending' then raise exception 'Your account is waiting for approval'; end if;
  if p_stars is null or p_stars < 1 or p_stars > 5 then raise exception 'Choose 1 to 5 stars'; end if;
  if p_type = 'class' then
    if not exists (select 1 from class_members where class_id::text = p_target and user_id = me.id and role = 'student') then
      raise exception 'Only students in this class can rate it';
    end if;
  elsif p_type = 'lab' then
    if not exists (select 1 from labs where id = p_target) then raise exception 'Unknown lab'; end if;
  elsif p_type = 'course' then
    if not exists (select 1 from courses where id::text = p_target and (published or is_staff())) then raise exception 'Unknown course'; end if;
  else raise exception 'Unknown rating type';
  end if;
  insert into ratings (target_type, target_id, user_id, stars, comment)
  values (p_type, p_target, me.id, p_stars, left(coalesce(trim(p_comment), ''), 1000))
  on conflict (target_type, target_id, user_id) do update set stars = excluded.stars, comment = excluded.comment, updated_at = now()
  returning * into r;
  return r;
end $$;

-- Average stars for many items at once (no names, so anyone logged in may read it)
create or replace function public.rating_summary(p_type text, p_ids text[] default null)
returns table (target_id text, average numeric, total int, mine int)
language sql stable security definer set search_path = public as $$
  select r.target_id, round(avg(r.stars)::numeric, 1), count(*)::int,
         max(case when r.user_id = auth.uid() then r.stars end)::int
  from ratings r
  where auth.uid() is not null and r.target_type = p_type and (p_ids is null or r.target_id = any (p_ids))
  group by r.target_id
$$;

-- Who said what (teachers only)
create or replace function public.rating_details(p_type text, p_target text)
returns table (full_name text, grade text, stars int, comment text, updated_at timestamptz)
language sql stable security definer set search_path = public as $$
  select p.full_name, p.grade, r.stars, r.comment, r.updated_at
  from ratings r join profiles p on p.id = r.user_id
  where is_staff() and r.target_type = p_type and r.target_id = p_target
  order by r.updated_at desc
$$;

-- ---------- Class leaderboard ----------
alter table public.classes add column if not exists leaderboard boolean not null default true;

-- Points: each completed lab 10, each exam passed 20, each certificate 30, each lesson finished 5.
create or replace function public.class_leaderboard(p_class uuid)
returns table (user_id uuid, full_name text, labs int, exams int, certificates int, lessons int, points int)
language sql stable security definer set search_path = public as $$
  with allowed as (
    select 1 from classes c
    where c.id = p_class and (is_staff() or (is_class_member(p_class) and c.leaderboard))
  ), kids as (
    select m.user_id, p.full_name from class_members m join profiles p on p.id = m.user_id
    where m.class_id = p_class and m.role = 'student' and exists (select 1 from allowed)
  ), s as (
    select k.user_id, k.full_name,
      (select count(*) from lab_progress lp where lp.user_id = k.user_id and lp.completed)::int as labs,
      (select count(distinct a.exam_id) from attempts a where a.user_id = k.user_id and a.passed)::int as exams,
      (select count(*) from certificates ce where ce.user_id = k.user_id)::int as certificates,
      (select count(*) from lesson_progress l where l.user_id = k.user_id)::int as lessons
    from kids k
  )
  select user_id, full_name, labs, exams, certificates, lessons,
         labs * 10 + exams * 20 + certificates * 30 + lessons * 5 as points
  from s order by points desc, full_name
$$;

-- ---------- Permissions for the new tables ----------
grant select, insert, update, delete on public.post_likes, public.ratings to anon, authenticated, service_role;
grant execute on function public.rate(text, text, int, text), public.rating_summary(text, text[]), public.rating_details(text, text), public.class_leaderboard(uuid) to authenticated, service_role;
notify pgrst, 'reload schema';

-- ---------------------------------------------------------------------
-- from phase6.sql
-- ---------------------------------------------------------------------
-- =====================================================================
-- Brana STEM — Phase 6: About & Team page, class and course logos, four new labs
-- Run AFTER phase5.sql (or just run ALL_IN_ONE.sql). Safe to run again.
-- =====================================================================

-- ---------- About the club (shown to everyone, also visitors who are not logged in) ----------
insert into public.app_settings (key, value) values ('about', jsonb_build_object(
  'mission', 'Brana STEM is the STEM Club of Dangila General Secondary School. We learn science, technology, engineering and mathematics by doing: real experiments, simulations, coding and projects.',
  'school', 'Dangila General Secondary School',
  'place', 'Dangila, Ethiopia',
  'meets', '',
  'email', '',
  'phone', '',
  'founded', ''
)) on conflict (key) do nothing;

drop policy if exists "settings read" on public.app_settings;
create policy "settings read" on public.app_settings for select
  using (key = 'about' or (auth.uid() is not null and (key <> 'teacher_code' or public.is_admin())));

-- ---------- Team: leaders, teacher advisors and members (with photos) ----------
create table if not exists public.team_members (
  id         uuid primary key default gen_random_uuid(),
  name       text not null check (length(name) between 1 and 80),
  title      text not null default '' check (length(title) <= 80),     -- e.g. Club president, Physics advisor
  grp        text not null default 'member' check (grp in ('leader','advisor','member')),
  grade      text not null default '' check (length(grade) <= 40),
  bio        text not null default '' check (length(bio) <= 400),
  photo      text not null default '' check (length(photo) <= 300000), -- small picture saved as text (made smaller in the browser)
  position   int  not null default 0,
  published  boolean not null default true,
  created_at timestamptz not null default now()
);
alter table public.team_members enable row level security;
drop policy if exists "team read" on public.team_members;
create policy "team read" on public.team_members for select using (published or public.is_admin());
drop policy if exists "team admin" on public.team_members;
create policy "team admin" on public.team_members for all using (public.is_admin()) with check (public.is_admin());

-- ---------- A logo for every class and course ----------
alter table public.classes add column if not exists logo text not null default '';
alter table public.courses add column if not exists logo text not null default '';
do $$ begin
  alter table public.classes add constraint classes_logo_len check (length(logo) <= 200000);
exception when duplicate_object then null; end $$;
do $$ begin
  alter table public.courses add constraint courses_logo_len check (length(logo) <= 200000);
exception when duplicate_object then null; end $$;

-- ---------- Four new labs ----------
insert into public.labs (id, subject_id, kind, title, level, blurb, position) values
  ('enzyme-lab',      'biology',   'builtin', 'Enzymes: catalysis and denaturation', 'Grade 10–12', 'Heat, cool and change the pH around catalase. Watch oxygen bubbles, zoom in to the molecules, and see the enzyme unfold when it gets too hot.', 0),
  ('titration-lab',   'chemistry', 'builtin', 'Acid–base titration', 'Grade 10–12', 'Drip a base into an acid, watch the indicator change colour and the pH curve rise. Hit the equivalence point and find an unknown concentration.', 0),
  ('calculus-motion', 'math',      'builtin', 'Calculus in motion', 'Grade 11–12', 'Drag a tangent along a curve, shade the area with Riemann rectangles, and drive a car whose position, speed and acceleration come from f, f′ and f″.', 0)
on conflict (id) do nothing;
update public.labs set title = 'Projectile range: Earth, Moon and Mars', level = 'Grade 9–12',
  blurb = 'Aim a cannon, switch planets and air resistance, and see velocity and energy as the ball flies. Log every shot and hit the targets.'
where id = 'projectile-motion' and title = 'Projectile motion: launch and land';

-- ---------- Lab branches (e.g. Physics → Electricity / Mechanics) ----------
alter table public.labs add column if not exists branch text not null default '';
insert into public.labs (id, subject_id, kind, title, level, blurb, position, branch) values
  ('circuit-studio',  'physics',   'builtin', 'Circuit designer studio', 'Grade 9–12', 'Design your own circuit like an engineer: place batteries, resistors, bulbs, LEDs, switches and meters on a breadboard grid, wire them, and see every current and voltage. Save it as a project.', 10, 'Electricity'),
  ('cad-studio',      'physics',   'builtin', 'Mini CAD: design a 3D part', 'Grade 9–12', 'Build a part from boxes, cylinders and extruded sketches, turn it in 3D, choose a material and get its volume and mass. Save it as a project.', 11, 'Mechanics'),
  ('molecule-studio', 'chemistry', 'builtin', 'Hydrocarbon and reaction builder', 'Grade 10–12', 'Build alkanes, alkenes and alkynes with branches and halogens. Get the name, formula and mass, then brainstorm reactions: combustion, addition and substitution, balanced for you.', 10, 'Organic chemistry'),
  ('dissection-lab',  'biology',   'builtin', 'Virtual dissection: organ to molecule', 'Grade 9–12', 'Peel back skin and muscle, pick an organ, and zoom in level by level: organ, tissue, cell and molecule, with what each part does.', 10, 'Human body'),
  ('math-studio',     'math',      'builtin', 'Calculus solver and gradient descent', 'Grade 11–12', 'Type any function and get its derivative step by step, the integral area, and a gradient-descent run on a 3D-style contour map.', 10, 'Calculus')
on conflict (id) do nothing;
update public.labs set branch = 'Electricity' where branch = '' and id in ('circuit-builder', 'ohms-law', 'phet-circuit-kit', 'circuit-studio');
update public.labs set branch = 'Mechanics' where branch = '' and id in ('projectile-motion', 'pendulum-energy', 'forces-motion', 'cad-studio');
update public.labs set branch = 'Reactions' where branch = '' and id in ('reaction-mixer', 'collision-theory', 'balance-equations', 'hands-on-fizz');
update public.labs set branch = 'Acids and bases' where branch = '' and id in ('ph-scale', 'titration-lab');
update public.labs set branch = 'Organic chemistry' where branch = '' and id in ('molecule-studio');
update public.labs set branch = 'Human body' where branch = '' and id in ('body-explorer', 'heart-detail', 'dissection-lab');
update public.labs set branch = 'Cells and molecules' where branch = '' and id in ('cell-explorer', 'membrane-diffusion', 'enzyme-lab');
update public.labs set branch = 'Ecology' where branch = '' and id in ('predator-prey');
update public.labs set branch = 'Functions' where branch = '' and id in ('graph-transformer');
update public.labs set branch = 'Trigonometry' where branch = '' and id in ('unit-circle');
update public.labs set branch = 'Probability' where branch = '' and id in ('dice-probability');
update public.labs set branch = 'Calculus' where branch = '' and id in ('calculus-motion', 'math-studio');

-- ---------- Student projects (made in the studios) ----------
create table if not exists public.projects (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references public.profiles on delete cascade default auth.uid(),
  kind       text not null check (kind in ('circuit','cad','molecule','dissection','math','other')),
  title      text not null default 'My project' check (length(title) between 1 and 100),
  notes      text not null default '' check (length(notes) <= 2000),
  data       jsonb not null default '{}'::jsonb check (pg_column_size(data) <= 200000),
  is_public  boolean not null default false,
  updated_at timestamptz not null default now(),
  created_at timestamptz not null default now()
);
create index if not exists projects_user on public.projects (user_id);
alter table public.projects enable row level security;
drop policy if exists "projects read" on public.projects;
create policy "projects read" on public.projects for select using (user_id = auth.uid() or public.is_staff());
drop policy if exists "projects own" on public.projects;
create policy "projects own" on public.projects for all using (user_id = auth.uid()) with check (user_id = auth.uid());

-- ---------- Student profile / CV ----------
create table if not exists public.cv_profiles (
  user_id    uuid primary key references public.profiles on delete cascade default auth.uid(),
  headline   text not null default '' check (length(headline) <= 120),
  bio        text not null default '' check (length(bio) <= 1500),
  photo      text not null default '' check (length(photo) <= 300000),
  skills     text[] not null default '{}',
  interests  text not null default '' check (length(interests) <= 300),
  links      jsonb not null default '[]'::jsonb check (pg_column_size(links) <= 4000),
  is_public  boolean not null default false,
  updated_at timestamptz not null default now()
);
alter table public.cv_profiles enable row level security;
drop policy if exists "cv read" on public.cv_profiles;
create policy "cv read" on public.cv_profiles for select using (user_id = auth.uid() or public.is_staff());
drop policy if exists "cv own" on public.cv_profiles;
create policy "cv own" on public.cv_profiles for all using (user_id = auth.uid()) with check (user_id = auth.uid());

-- A shared CV: anyone with the link can see it, but only when the student made it public
create or replace function public.public_cv(p_username text) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when cv.is_public or p.id = auth.uid() or is_staff() then jsonb_build_object(
    'username', p.username, 'full_name', p.full_name, 'grade', p.grade, 'role', p.role, 'member_since', p.created_at,
    'headline', cv.headline, 'bio', cv.bio, 'photo', cv.photo, 'skills', to_jsonb(cv.skills), 'interests', cv.interests,
    'links', cv.links, 'is_public', cv.is_public,
    'labs_completed', (select count(*) from lab_progress lp where lp.user_id = p.id and lp.completed),
    'exams_passed', (select count(distinct a.exam_id) from attempts a where a.user_id = p.id and a.passed),
    'certificates', coalesce((select jsonb_agg(jsonb_build_object('code', c.code, 'level', c.level, 'subject_id', c.subject_id, 'issued_at', c.issued_at) order by c.issued_at desc) from certificates c where c.user_id = p.id), '[]'::jsonb),
    'projects', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'kind', x.kind, 'title', x.title, 'notes', x.notes, 'updated_at', x.updated_at) order by x.updated_at desc) from projects x where x.user_id = p.id and (x.is_public or p.id = auth.uid())), '[]'::jsonb)
  ) end
  from profiles p join cv_profiles cv on cv.user_id = p.id
  where p.username = lower(trim(p_username))
$$;

-- A shared project: visible when public, to its owner, or to teachers
create or replace function public.public_project(p_id uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', x.id, 'kind', x.kind, 'title', x.title, 'notes', x.notes, 'data', x.data, 'is_public', x.is_public,
    'updated_at', x.updated_at, 'owner', p.full_name, 'username', p.username, 'mine', x.user_id = auth.uid())
  from projects x join profiles p on p.id = x.user_id
  where x.id = p_id and (x.is_public or x.user_id = auth.uid() or is_staff())
$$;

grant select, insert, update, delete on public.projects, public.cv_profiles to anon, authenticated, service_role;
grant execute on function public.public_cv(text), public.public_project(uuid) to anon, authenticated, service_role;

grant select, insert, update, delete on public.team_members to anon, authenticated, service_role;
notify pgrst, 'reload schema';

-- ---------------------------------------------------------------------
-- from phase7.sql
-- ---------------------------------------------------------------------
-- =====================================================================
-- Brana STEM — Phase 7: Site & Branding, Lab Reports, Teacher Challenges, badges, gradebook, blog,
-- bulk student import support. Run AFTER phase6.sql (or just run ALL_IN_ONE.sql). Safe to run again:
-- it only adds tables, columns and functions; no existing data is changed or removed.
-- =====================================================================

-- ---------- Site & Branding (Admin → Site & Branding) ----------
-- Everyone, even visitors who are not logged in, may read the branding so the right name shows at once.
insert into public.app_settings (key, value) values ('brand', '{}'::jsonb) on conflict (key) do nothing;
drop policy if exists "settings read" on public.app_settings;
create policy "settings read" on public.app_settings for select
  using (key in ('about', 'brand') or (auth.uid() is not null and (key <> 'teacher_code' or public.is_admin())));

-- ---------- New labs ----------
insert into public.labs (id, subject_id, kind, title, level, blurb, position, branch) values
  ('optics-bench',      'physics', 'builtin', 'Ray optics bench: lenses, mirrors and prisms', 'Grade 10–12', 'Move an object in front of lenses and mirrors and watch the rays find the image. Split white light with a prism, and find the critical angle where light is totally reflected.', 12, 'Waves and optics'),
  ('genetics-lab',      'biology', 'builtin', 'Genetics: DNA to protein and Punnett squares', 'Grade 10–12', 'Transcribe DNA into mRNA, translate it into a protein, and see what different mutations do. Then cross parents in Punnett squares with up to three traits and test the ratios by breeding.', 1, 'Genetics'),
  ('advanced-calculus', 'math',    'builtin', 'Advanced calculus: integrals, series and slope fields', 'Grade 12+', 'Find areas under curves and spin them into solids (volume of revolution). Watch polynomials wrap around sin x, cos x and eˣ term by term. Draw slope fields and trace solutions to differential equations.', 2, 'Calculus'),
  ('applied-math',      'math',    'builtin', 'Applied maths: 3D shapes, chance and vectors', 'Grade 9–12', '3D Geometry & Surface Area Explorer (unfold solids into nets), Probability & Statistics Sandbox (dice, coins, live distributions and line fitting), and Vectors & Trigonometry Visualizer (forces and waves).', 3, 'Modelling')
on conflict (id) do nothing;
update public.labs set blurb = 'Build chains and rings (cyclohexane), alkenes, alkynes, alcohols and carboxylic acids, with branches and halogens. Get the IUPAC name, formula and mass, then brainstorm reactions, balanced for you.'
  where id = 'molecule-studio' and blurb like 'Build alkanes, alkenes and alkynes%';

-- ---------- Sign in with Google ----------
-- Accounts made by this website (class-code sign-up, teachers adding students, the setup page) carry app_metadata.brana = true,
-- which only the server can set. Anyone else who signs themselves up (Google, or the Supabase sign-up API) starts as 'pending'
-- until they enter a class code (→ student), the teacher code (→ teacher), or the admin approves them.
alter table public.profiles add column if not exists via text not null default '';
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
declare base text; uname text; n int := 1; prov text := coalesce(new.raw_app_meta_data->>'provider', 'email');
begin
  base := lower(coalesce(nullif(new.raw_user_meta_data->>'username', ''), split_part(coalesce(new.email, ''), '@', 1)));
  base := regexp_replace(base, '[^a-z0-9._-]', '', 'g');
  if length(base) < 3 then base := 'user' || base; end if;
  base := left(base, 30); uname := base;
  while exists (select 1 from profiles where username = uname) loop n := n + 1; uname := base || n; end loop;
  insert into profiles (id, username, full_name, grade, role, via)
  values (
    new.id, uname,
    left(coalesce(nullif(new.raw_user_meta_data->>'full_name', ''), nullif(new.raw_user_meta_data->>'name', ''), uname), 80),
    coalesce(new.raw_user_meta_data->>'grade', ''),
    case when not exists (select 1 from profiles where role = 'admin') then 'admin'
         when coalesce(new.raw_app_meta_data->>'brana', '') = 'true' then 'student'
         else 'pending' end,
    case when coalesce(new.raw_app_meta_data->>'brana', '') = 'true' then '' else prov end
  );
  return new;
end $$;
-- roles may also change inside finish_signup below
create or replace function public.protect_role() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.role is distinct from old.role
     and not public.is_admin()
     and coalesce(auth.jwt()->>'role', '') <> 'service_role'
     and coalesce(current_setting('brana.role_ok', true), '') <> '1' then
    raise exception 'Only an admin can change roles';
  end if;
  return new;
end $$;
-- A self-signed-up account (e.g. Google) finishes with a class code (becomes a student in that class) or the teacher code
create or replace function public.finish_signup(p_code text) returns text
language plpgsql security definer set search_path = public as $$
declare me profiles; c classes; tcode text;
begin
  select * into me from profiles where id = auth.uid();
  if me.id is null then raise exception 'Log in first'; end if;
  if me.role <> 'pending' then return me.role; end if;
  select * into c from classes where upper(code) = upper(trim(p_code)) and not archived;
  if c.id is not null then
    perform set_config('brana.role_ok', '1', true);
    update profiles set role = 'student' where id = me.id;
    insert into class_members (class_id, user_id, role) values (c.id, me.id, 'student') on conflict do nothing;
    return 'student';
  end if;
  select value->>'code' into tcode from app_settings where key = 'teacher_code' and coalesce((value->>'enabled')::boolean, true);
  if coalesce(tcode, '') <> '' and upper(trim(p_code)) = upper(tcode) then
    perform set_config('brana.role_ok', '1', true);
    update profiles set role = 'teacher' where id = me.id;
    return 'teacher';
  end if;
  raise exception 'That code is not right. Ask your teacher for your class code.';
end $$;
grant execute on function public.finish_signup(text) to authenticated, service_role;

-- ---------- Profile: profession and LinkedIn ----------
alter table public.cv_profiles add column if not exists profession text not null default '';
alter table public.cv_profiles add column if not exists linkedin text not null default '';
do $$ begin
  alter table public.cv_profiles add constraint cv_profession_len check (length(profession) <= 80);
exception when duplicate_object then null; end $$;
do $$ begin
  alter table public.cv_profiles add constraint cv_linkedin_url check (linkedin = '' or linkedin ~* '^https://([a-z]+\.)?linkedin\.com/');
exception when duplicate_object then null; end $$;

-- ---------- Lab reports (the "Lab report" drawer in every lab) ----------
create table if not exists public.lab_reports (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.profiles on delete cascade default auth.uid(),
  lab_id      text not null default '',
  title       text not null default '' check (length(title) <= 150),
  hypothesis  text not null default '' check (length(hypothesis) <= 4000),
  method      text not null default '' check (length(method) <= 4000),
  results     jsonb not null default '[]'::jsonb check (pg_column_size(results) <= 1200000),
  conclusion  text not null default '' check (length(conclusion) <= 4000),
  shared      boolean not null default false,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
alter table public.lab_reports enable row level security;
drop policy if exists "reports read" on public.lab_reports;
create policy "reports read" on public.lab_reports for select using (user_id = auth.uid() or public.is_staff());
drop policy if exists "reports own" on public.lab_reports;
create policy "reports own" on public.lab_reports for all using (user_id = auth.uid()) with check (user_id = auth.uid());

-- ---------- Teacher lab challenges, auto-grading and badges ----------
create table if not exists public.challenges (
  id           uuid primary key default gen_random_uuid(),
  class_id     uuid not null references public.classes on delete cascade,
  lab_id       text not null default '',
  title        text not null check (length(title) between 1 and 150),
  instructions text not null default '' check (length(instructions) <= 3000),
  kind         text not null default 'number' check (kind in ('number', 'mission', 'report')),
  unit         text not null default '' check (length(unit) <= 20),
  points       int  not null default 10 check (points between 0 and 1000),
  badge        text not null default '' check (length(badge) <= 60),
  target       text not null default '' check (length(target) <= 60), -- for 'mission' challenges: which lab mission to complete
  due_date     date,
  created_by   uuid references public.profiles on delete set null default auth.uid(),
  created_at   timestamptz not null default now()
);
alter table public.challenges add column if not exists target text not null default '';
-- The answer key is kept apart so students can never read it.
create table if not exists public.challenge_keys (
  challenge_id uuid primary key references public.challenges on delete cascade,
  answer       numeric,
  tolerance    numeric not null default 0,
  mission      text not null default ''
);
create table if not exists public.challenge_submissions (
  id           uuid primary key default gen_random_uuid(),
  challenge_id uuid not null references public.challenges on delete cascade,
  user_id      uuid not null references public.profiles on delete cascade default auth.uid(),
  value        text not null default '' check (length(value) <= 200),
  report_id    uuid references public.lab_reports on delete set null,
  passed       boolean,
  score        numeric,
  feedback     text not null default '' check (length(feedback) <= 2000),
  created_at   timestamptz not null default now()
);
create index if not exists challenge_subs_ch on public.challenge_submissions (challenge_id, user_id);
create table if not exists public.badges (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references public.profiles on delete cascade,
  name         text not null,
  challenge_id uuid references public.challenges on delete set null,
  class_id     uuid references public.classes on delete set null,
  awarded_at   timestamptz not null default now(),
  unique (user_id, challenge_id)
);
alter table public.challenges            enable row level security;
alter table public.challenge_keys        enable row level security;
alter table public.challenge_submissions enable row level security;
alter table public.badges                enable row level security;
drop policy if exists "challenges read" on public.challenges;
create policy "challenges read" on public.challenges for select using (public.is_staff() or public.is_class_member(class_id));
drop policy if exists "challenges staff" on public.challenges;
create policy "challenges staff" on public.challenges for all using (public.is_staff()) with check (public.is_staff());
drop policy if exists "keys staff" on public.challenge_keys;
create policy "keys staff" on public.challenge_keys for all using (public.is_staff()) with check (public.is_staff());
drop policy if exists "subs read" on public.challenge_submissions;
create policy "subs read" on public.challenge_submissions for select using (user_id = auth.uid() or public.is_staff());
drop policy if exists "subs staff" on public.challenge_submissions;
create policy "subs staff" on public.challenge_submissions for update using (public.is_staff()) with check (public.is_staff());
drop policy if exists "subs staff delete" on public.challenge_submissions;
create policy "subs staff delete" on public.challenge_submissions for delete using (public.is_staff());
drop policy if exists "badges read" on public.badges;
create policy "badges read" on public.badges for select using (user_id = auth.uid() or public.is_staff());
drop policy if exists "badges staff" on public.badges;
create policy "badges staff" on public.badges for all using (public.is_staff()) with check (public.is_staff());

-- A student hands in an answer: graded on the server against the hidden key. Returns {passed, score, badge}.
create or replace function public.submit_challenge(p_challenge uuid, p_value text default '', p_report uuid default null, p_mission text default '')
returns jsonb language plpgsql security definer set search_path = public as $$
declare ch challenges; k challenge_keys; v numeric; ok boolean; sc numeric; me uuid := auth.uid();
begin
  if me is null then raise exception 'Log in first'; end if;
  select * into ch from challenges where id = p_challenge;
  if ch.id is null then raise exception 'Challenge not found'; end if;
  if not is_class_member(ch.class_id) and not is_staff() then raise exception 'You are not in this class'; end if;
  select * into k from challenge_keys where challenge_id = ch.id;
  if ch.kind = 'number' then
    begin v := replace(trim(p_value), ',', '.')::numeric; exception when others then raise exception 'Type a number'; end;
    ok := k.answer is not null and abs(v - k.answer) <= greatest(coalesce(k.tolerance, 0), 1e-9);
    sc := case when ok then ch.points else 0 end;
  elsif ch.kind = 'mission' then
    ok := coalesce(nullif(k.mission, ''), ch.target, '') <> '' and p_mission = coalesce(nullif(k.mission, ''), ch.target); sc := case when ok then ch.points else 0 end;
  else
    if p_report is null or not exists (select 1 from lab_reports where id = p_report and user_id = me) then raise exception 'Attach one of your lab reports'; end if;
    ok := null; sc := null; -- the teacher marks reports
  end if;
  insert into challenge_submissions (challenge_id, user_id, value, report_id, passed, score)
  values (ch.id, me, left(coalesce(p_value, p_mission, ''), 200), p_report, ok, sc);
  if ok and ch.badge <> '' then
    insert into badges (user_id, name, challenge_id, class_id) values (me, ch.badge, ch.id, ch.class_id) on conflict (user_id, challenge_id) do nothing;
  end if;
  return jsonb_build_object('passed', ok, 'score', sc, 'badge', case when ok then ch.badge else '' end);
end $$;

-- A teacher marks a lab report handed in for a challenge (and gives the badge if it passes)
create or replace function public.mark_submission(p_id uuid, p_score numeric, p_passed boolean, p_feedback text default '')
returns void language plpgsql security definer set search_path = public as $$
declare s challenge_submissions; ch challenges;
begin
  if not is_staff() then raise exception 'Only teachers can mark'; end if;
  update challenge_submissions set score = p_score, passed = p_passed, feedback = left(coalesce(p_feedback, ''), 2000) where id = p_id returning * into s;
  select * into ch from challenges where id = s.challenge_id;
  if p_passed and ch.badge <> '' then insert into badges (user_id, name, challenge_id, class_id) values (s.user_id, ch.badge, ch.id, ch.class_id) on conflict (user_id, challenge_id) do nothing; end if;
end $$;

-- ---------- Blog: every user can write posts; everyone can read published ones ----------
create table if not exists public.blog_posts (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.profiles on delete cascade default auth.uid(),
  title       text not null check (length(title) between 1 and 150),
  body        text not null default '' check (length(body) <= 20000),
  cover       text not null default '' check (length(cover) <= 300000),
  tags        text[] not null default '{}',
  published   boolean not null default true,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
create table if not exists public.blog_comments (
  id         uuid primary key default gen_random_uuid(),
  post_id    uuid not null references public.blog_posts on delete cascade,
  user_id    uuid not null references public.profiles on delete cascade default auth.uid(),
  body       text not null check (length(body) between 1 and 1000),
  created_at timestamptz not null default now()
);
create table if not exists public.blog_likes (
  post_id uuid not null references public.blog_posts on delete cascade,
  user_id uuid not null references public.profiles on delete cascade default auth.uid(),
  primary key (post_id, user_id)
);
alter table public.blog_posts    enable row level security;
alter table public.blog_comments enable row level security;
alter table public.blog_likes    enable row level security;
drop policy if exists "blog read" on public.blog_posts;
create policy "blog read" on public.blog_posts for select using (published or user_id = auth.uid() or public.is_staff());
drop policy if exists "blog own" on public.blog_posts;
create policy "blog own" on public.blog_posts for all using (user_id = auth.uid()) with check (user_id = auth.uid() and (select role from profiles where id = auth.uid()) <> 'pending');
drop policy if exists "blog staff hide" on public.blog_posts;
create policy "blog staff hide" on public.blog_posts for update using (public.is_staff());
drop policy if exists "blog staff delete" on public.blog_posts;
create policy "blog staff delete" on public.blog_posts for delete using (public.is_staff());
drop policy if exists "blogc read" on public.blog_comments;
create policy "blogc read" on public.blog_comments for select using (exists (select 1 from blog_posts b where b.id = post_id and (b.published or b.user_id = auth.uid() or public.is_staff())));
drop policy if exists "blogc add" on public.blog_comments;
create policy "blogc add" on public.blog_comments for insert with check (user_id = auth.uid() and exists (select 1 from blog_posts b where b.id = post_id and b.published));
drop policy if exists "blogc del" on public.blog_comments;
create policy "blogc del" on public.blog_comments for delete using (user_id = auth.uid() or public.is_staff());
drop policy if exists "blogl read" on public.blog_likes;
create policy "blogl read" on public.blog_likes for select using (true);
drop policy if exists "blogl own" on public.blog_likes;
create policy "blogl own" on public.blog_likes for all using (user_id = auth.uid()) with check (user_id = auth.uid());

-- Blog lists and pages with author names (profiles are private, so these run with definer rights)
create or replace function public.blog_list(p_username text default null) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(x order by x->>'created_at' desc), '[]'::jsonb) from (
    select jsonb_build_object('id', b.id, 'title', b.title, 'excerpt', left(regexp_replace(b.body, '\s+', ' ', 'g'), 220), 'cover', b.cover, 'tags', to_jsonb(b.tags),
      'published', b.published, 'created_at', b.created_at, 'user_id', b.user_id, 'author_username', p.username, 'author_name', p.full_name,
      'likes', (select count(*) from blog_likes l where l.post_id = b.id), 'comments', (select count(*) from blog_comments c where c.post_id = b.id)) as x
    from blog_posts b join profiles p on p.id = b.user_id
    where (b.published or b.user_id = auth.uid() or is_staff()) and (p_username is null or p.username = lower(trim(p_username)))
    order by b.created_at desc limit 200) s
$$;
create or replace function public.blog_get(p_id uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', b.id, 'title', b.title, 'body', b.body, 'cover', b.cover, 'tags', to_jsonb(b.tags), 'published', b.published,
    'created_at', b.created_at, 'updated_at', b.updated_at, 'user_id', b.user_id, 'author_username', p.username, 'author_name', p.full_name,
    'author_photo', coalesce((select cv.photo from cv_profiles cv where cv.user_id = p.id and cv.is_public), ''),
    'likes', (select count(*) from blog_likes l where l.post_id = b.id),
    'liked', exists (select 1 from blog_likes l where l.post_id = b.id and l.user_id = auth.uid()),
    'comments', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'body', c.body, 'created_at', c.created_at, 'user_id', c.user_id, 'author_name', q.full_name, 'author_username', q.username) order by c.created_at)
      from blog_comments c join profiles q on q.id = c.user_id where c.post_id = b.id), '[]'::jsonb))
  from blog_posts b join profiles p on p.id = b.user_id
  where b.id = p_id and (b.published or b.user_id = auth.uid() or is_staff())
$$;

-- ---------- Shared CV now shows profession, LinkedIn, badges, shared lab reports and blog posts ----------
create or replace function public.public_cv(p_username text) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when cv.is_public or p.id = auth.uid() or is_staff() then jsonb_build_object(
    'username', p.username, 'full_name', p.full_name, 'grade', p.grade, 'role', p.role, 'member_since', p.created_at,
    'headline', cv.headline, 'bio', cv.bio, 'photo', cv.photo, 'skills', to_jsonb(cv.skills), 'interests', cv.interests,
    'links', cv.links, 'is_public', cv.is_public, 'profession', cv.profession, 'linkedin', cv.linkedin,
    'labs_completed', (select count(*) from lab_progress lp where lp.user_id = p.id and lp.completed),
    'exams_passed', (select count(distinct a.exam_id) from attempts a where a.user_id = p.id and a.passed),
    'certificates', coalesce((select jsonb_agg(jsonb_build_object('code', c.code, 'level', c.level, 'subject_id', c.subject_id, 'issued_at', c.issued_at) order by c.issued_at desc) from certificates c where c.user_id = p.id), '[]'::jsonb),
    'projects', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'kind', x.kind, 'title', x.title, 'notes', x.notes, 'updated_at', x.updated_at) order by x.updated_at desc) from projects x where x.user_id = p.id and (x.is_public or p.id = auth.uid())), '[]'::jsonb),
    'badges', coalesce((select jsonb_agg(jsonb_build_object('name', bd.name, 'awarded_at', bd.awarded_at) order by bd.awarded_at desc) from badges bd where bd.user_id = p.id), '[]'::jsonb),
    'reports', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'title', r.title, 'lab_id', r.lab_id, 'updated_at', r.updated_at) order by r.updated_at desc) from lab_reports r where r.user_id = p.id and (r.shared or p.id = auth.uid())), '[]'::jsonb),
    'blog', (select count(*) from blog_posts bp where bp.user_id = p.id and bp.published)
  ) end
  from profiles p join cv_profiles cv on cv.user_id = p.id
  where p.username = lower(trim(p_username))
$$;
-- A shared lab report: visible when shared, to its owner, or to teachers
create or replace function public.public_report(p_id uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select to_jsonb(r) || jsonb_build_object('author_name', p.full_name, 'author_username', p.username)
  from lab_reports r join profiles p on p.id = r.user_id
  where r.id = p_id and (r.shared or r.user_id = auth.uid() or is_staff())
$$;

grant select, insert, update, delete on public.lab_reports, public.challenges, public.challenge_keys, public.challenge_submissions, public.badges,
  public.blog_posts, public.blog_comments, public.blog_likes to anon, authenticated, service_role;
grant execute on function public.submit_challenge(uuid, text, uuid, text), public.mark_submission(uuid, numeric, boolean, text),
  public.blog_list(text), public.blog_get(uuid), public.public_cv(text), public.public_report(uuid) to anon, authenticated, service_role;

-- ---------------------------------------------------------------------
-- from fix_electricity.sql
-- ---------------------------------------------------------------------
-- Brana STEM: put "Electricity" back inside Physics (one-off fix). Safe to run more than once.
-- Supabase → SQL Editor → New query → paste all of this → Run.
insert into public.subjects (id, name, am, color, description, position) values
  ('physics', 'Physics', 'ፊዚክስ', '#e9a400', 'Electricity and mechanics: build circuits, launch projectiles, swing pendulums and push boxes to discover the laws of motion and energy.', 2)
on conflict (id) do nothing;
update public.labs          set subject_id = 'physics' where subject_id = 'electricity';
update public.exams         set subject_id = 'physics' where subject_id = 'electricity';
update public.lab_progress  set subject_id = 'physics' where subject_id = 'electricity';
delete from public.certificates e where e.subject_id = 'electricity'
  and exists (select 1 from public.certificates p where p.user_id = e.user_id and p.subject_id = 'physics' and p.level = e.level);
update public.certificates  set subject_id = 'physics' where subject_id = 'electricity';
update public.courses       set subject_id = 'physics' where subject_id = 'electricity';
do $$ begin
  if to_regclass('public.classes') is not null then update public.classes set subject_id = 'physics' where subject_id = 'electricity'; end if;
end $$;
delete from public.subjects where id = 'electricity';

-- ---------------------------------------------------------------------
-- from permissions.sql
-- ---------------------------------------------------------------------
-- =====================================================================
-- Permissions and refresh (safe to run any time).
-- Some newer Supabase projects do not give the website access to new tables
-- automatically. This gives access; row-level security above still decides
-- what each person may see or change.
-- =====================================================================
grant usage on schema public to anon, authenticated, service_role;
grant select, insert, update, delete on all tables in schema public to anon, authenticated, service_role;
grant usage, select on all sequences in schema public to anon, authenticated, service_role;
grant execute on all functions in schema public to anon, authenticated, service_role;
alter default privileges in schema public grant select, insert, update, delete on tables to anon, authenticated, service_role;
alter default privileges in schema public grant execute on functions to anon, authenticated, service_role;
-- the AI counter must stay server-only
revoke execute on function public.ai_take(uuid) from public, anon, authenticated;
grant execute on function public.ai_take(uuid) to service_role;
-- ask the Data API to see the new tables straight away
notify pgrst, 'reload schema';

-- >>> 20261128120100_branaspace_foundation.sql
-- =====================================================================
-- BranaSpace migration 2: the shared foundation (Phase 1)
--
-- Adds the pieces every BranaSpace product builds on:
--   schools and memberships (Dangila General Secondary School is school 1),
--   guardians, communities (the Brana STEM Club is community 1),
--   in-app notifications, user reports for moderation, an append-only audit log,
--   product switches, and privacy-aware public names for children.
--
-- It only adds tables, columns, functions and rules. No existing row is removed,
-- and every existing account keeps its role. Safe to run again.
-- =====================================================================

-- ---------- Fixed ids of the first school and the first community ----------
create or replace function public.default_school() returns uuid
language sql immutable as $$ select 'a0000000-0000-4000-8000-000000000001'::uuid $$;
create or replace function public.default_community() returns uuid
language sql immutable as $$ select 'b0000000-0000-4000-8000-000000000001'::uuid $$;

-- Keeps updated_at current on tables that have it
create or replace function public.touch_updated_at() returns trigger
language plpgsql as $$ begin new.updated_at := now(); return new; end $$;

-- ---------- Roles: parent and tutor (used by Brana Tutors from Phase 3) ----------
alter table public.profiles drop constraint if exists profiles_role_check;
alter table public.profiles add constraint profiles_role_check
  check (role in ('student','teacher','admin','pending','parent','tutor'));

-- Age band, set by the school or a guardian. Empty = unknown: students are then treated as children.
alter table public.profiles add column if not exists age_band text;
do $$ begin
  alter table public.profiles add constraint profiles_age_band check (age_band is null or age_band in ('under13','13to17','adult'));
exception when duplicate_object then null; end $$;

-- ---------- Schools ----------
create table if not exists public.schools (
  id          uuid primary key default gen_random_uuid(),
  slug        text not null unique check (slug ~ '^[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$'),
  name        text not null check (length(trim(name)) between 2 and 120),
  name_am     text not null default '' check (length(name_am) <= 120),
  city        text not null default '' check (length(city) <= 80),
  region      text not null default '' check (length(region) <= 80),
  about       text not null default '' check (length(about) <= 4000),
  logo        text not null default '' check (length(logo) <= 300000 and (logo = '' or logo ~ '^https://' or logo ~ '^data:image/(png|jpeg|webp);base64,')),
  status      text not null default 'active' check (status in ('pending','active','suspended')),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
drop trigger if exists schools_touch on public.schools;
create trigger schools_touch before update on public.schools for each row execute function public.touch_updated_at();

insert into public.schools (id, slug, name, name_am, city, region, about) values
  (public.default_school(), 'dangila-gss', 'Dangila General Secondary School', 'ዳንግላ አጠቃላይ ሁለተኛ ደረጃ ትምህርት ቤት',
   'Dangila', 'Amhara', 'The first school on BranaSpace and home of the Brana STEM Club.')
on conflict (id) do nothing;

-- ---------- Memberships: one row per role a person holds (platform-wide or in one school) ----------
create table if not exists public.memberships (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.profiles on delete cascade,
  school_id   uuid references public.schools on delete cascade,
  role        text not null check (role in ('platform_admin','tutor','parent','school_admin','teacher','student')),
  status      text not null default 'active' check (status in ('pending','active','suspended','ended')),
  source      text not null default 'manual' check (source in ('manual','role')),  -- 'role' rows follow profiles.role automatically
  created_by  uuid references public.profiles on delete set null default auth.uid(),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  constraint memberships_scope check ((school_id is null) = (role in ('platform_admin','tutor','parent')))
);
create unique index if not exists memberships_one on public.memberships (user_id, coalesce(school_id, '00000000-0000-0000-0000-000000000000'::uuid), role);
create index if not exists memberships_school on public.memberships (school_id, role) where status = 'active';
drop trigger if exists memberships_touch on public.memberships;
create trigger memberships_touch before update on public.memberships for each row execute function public.touch_updated_at();

-- Keep each person's memberships in step with profiles.role, so existing code and rules keep working
create or replace function public.sync_role_memberships(p_user uuid) returns void
language plpgsql security definer set search_path = public as $$
declare r text;
begin
  select role into r from profiles where id = p_user;
  delete from memberships where user_id = p_user and source = 'role';
  if r is null or r = 'pending' then return; end if;
  insert into memberships (user_id, school_id, role, source, created_by)
  select p_user, x.school_id, x.role, 'role', null
  from (values
    ('admin',   null::uuid,               'platform_admin'),
    ('admin',   public.default_school(),  'school_admin'),
    ('teacher', public.default_school(),  'teacher'),
    ('student', public.default_school(),  'student'),
    ('parent',  null::uuid,               'parent'),
    ('tutor',   null::uuid,               'tutor')
  ) as x(profile_role, school_id, role)
  where x.profile_role = r
  on conflict do nothing;   -- a manual membership with the same role is kept as it is
end $$;
revoke execute on function public.sync_role_memberships(uuid) from public, anon, authenticated;

create or replace function public.profiles_role_sync() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' or new.role is distinct from old.role then perform public.sync_role_memberships(new.id); end if;
  return new;
end $$;
drop trigger if exists profiles_role_sync on public.profiles;
create trigger profiles_role_sync after insert or update of role on public.profiles
  for each row execute function public.profiles_role_sync();

-- Everyone who already has an account gets their memberships now
do $$ declare p record; begin
  for p in select id from public.profiles loop perform public.sync_role_memberships(p.id); end loop;
end $$;

-- ---------- Guardians (parents link to a student's account; the linking steps arrive with Brana Tutors) ----------
create table if not exists public.guardianships (
  id           uuid primary key default gen_random_uuid(),
  guardian_id  uuid not null references public.profiles on delete cascade,
  student_id   uuid not null references public.profiles on delete cascade,
  relation     text not null default 'parent' check (relation in ('parent','guardian','other')),
  status       text not null default 'pending' check (status in ('pending','active','revoked')),
  approved_by  uuid references public.profiles on delete set null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  unique (guardian_id, student_id),
  check (guardian_id <> student_id)
);
create index if not exists guardianships_student on public.guardianships (student_id) where status = 'active';
drop trigger if exists guardianships_touch on public.guardianships;
create trigger guardianships_touch before update on public.guardianships for each row execute function public.touch_updated_at();

-- ---------- Communities (clubs and groups; the Brana STEM Club is community 1) ----------
create table if not exists public.communities (
  id          uuid primary key default gen_random_uuid(),
  slug        text not null unique check (slug ~ '^[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$'),
  name        text not null check (length(trim(name)) between 2 and 120),
  name_am     text not null default '' check (length(name_am) <= 120),
  kind        text not null default 'club' check (kind in ('club','group')),
  school_id   uuid references public.schools on delete cascade,
  description text not null default '' check (length(description) <= 2000),
  visibility  text not null default 'public' check (visibility in ('public','school','members')),
  status      text not null default 'active' check (status in ('active','archived')),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
drop trigger if exists communities_touch on public.communities;
create trigger communities_touch before update on public.communities for each row execute function public.touch_updated_at();
create table if not exists public.community_members (
  community_id uuid not null references public.communities on delete cascade,
  user_id      uuid not null references public.profiles on delete cascade,
  role         text not null default 'member' check (role in ('leader','member')),
  joined_at    timestamptz not null default now(),
  primary key (community_id, user_id)
);
create index if not exists community_members_user on public.community_members (user_id);

insert into public.communities (id, slug, name, name_am, kind, school_id, description, visibility) values
  (public.default_community(), 'brana-stem-club', 'Brana STEM Club', 'ብራና STEM ክበብ', 'club', public.default_school(),
   'The STEM Club of Dangila General Secondary School. We learn science, technology, engineering and mathematics by doing.', 'public')
on conflict (id) do nothing;
-- the site's admins lead the club
insert into public.community_members (community_id, user_id, role)
select public.default_community(), id, 'leader' from public.profiles where role = 'admin'
on conflict do nothing;

-- ---------- Access helpers used by every rule below (and by later phases) ----------
create or replace function public.is_platform_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and (
    coalesce((select role = 'admin' from profiles where id = auth.uid()), false)
    or exists (select 1 from memberships where user_id = auth.uid() and role = 'platform_admin' and status = 'active'))
$$;
create or replace function public.has_school_role(p_school uuid, p_roles text[]) returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and p_school is not null and (public.is_platform_admin() or exists (
    select 1 from memberships where user_id = auth.uid() and school_id = p_school and status = 'active' and role = any(p_roles)))
$$;
create or replace function public.my_school_ids() returns setof uuid
language sql stable security definer set search_path = public as $$
  select school_id from memberships where user_id = auth.uid() and status = 'active' and school_id is not null
$$;
create or replace function public.is_guardian_of(p_student uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from guardianships where guardian_id = auth.uid() and student_id = p_student and status = 'active')
$$;
create or replace function public.is_community_leader(p_community uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select public.is_platform_admin() or exists (select 1 from community_members where community_id = p_community and user_id = auth.uid() and role = 'leader')
$$;
create or replace function public.is_community_member(p_community uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from community_members where community_id = p_community and user_id = auth.uid())
$$;
-- A child until the school or a guardian says otherwise. Staff, parents and tutors are adults.
create or replace function public.is_minor(p_user uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select case when age_band is not null then age_band <> 'adult' else role in ('student','pending') end
                   from profiles where id = p_user), true)
$$;
-- The name other people see. A child's full name is shown only to themselves, their school, their guardians
-- and staff; everyone else (visitors, other schools) sees the first name and an initial, e.g. "Abebe K."
create or replace function public.display_name(p_user uuid) returns text
language sql stable security definer set search_path = public as $$
  select case
    when p.id = auth.uid() or public.is_staff() or public.is_platform_admin() or not public.is_minor(p.id)
      or public.is_guardian_of(p.id)
      or exists (select 1 from memberships a join memberships b on a.school_id = b.school_id
                 where a.user_id = auth.uid() and b.user_id = p.id and a.status = 'active' and b.status = 'active')
    then p.full_name
    else trim(split_part(trim(p.full_name), ' ', 1) ||
         case when split_part(trim(p.full_name), ' ', 2) <> '' then ' ' || left(split_part(trim(p.full_name), ' ', 2), 1) || '.' else '' end)
  end
  from profiles p where p.id = p_user
$$;

-- ---------- Schools, memberships, guardians and communities: who may see and change what ----------
alter table public.schools           enable row level security;
alter table public.memberships       enable row level security;
alter table public.guardianships     enable row level security;
alter table public.communities       enable row level security;
alter table public.community_members enable row level security;

drop policy if exists "schools read" on public.schools;
create policy "schools read" on public.schools for select
  using (status = 'active' or public.has_school_role(id, array['school_admin']));
drop policy if exists "schools admin update" on public.schools;
create policy "schools admin update" on public.schools for update
  using (public.has_school_role(id, array['school_admin'])) with check (public.has_school_role(id, array['school_admin']));
drop policy if exists "schools platform insert" on public.schools;
create policy "schools platform insert" on public.schools for insert with check (public.is_platform_admin());
drop policy if exists "schools platform delete" on public.schools;
create policy "schools platform delete" on public.schools for delete using (public.is_platform_admin());
-- only a platform admin can change a school's status or address (slug)
create or replace function public.guard_school() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if (new.status is distinct from old.status or new.slug is distinct from old.slug)
     and not public.is_platform_admin() and coalesce(auth.jwt()->>'role', '') <> 'service_role' then
    raise exception 'Only a platform admin can change a school''s status or address';
  end if;
  return new;
end $$;
drop trigger if exists schools_guard on public.schools;
create trigger schools_guard before update on public.schools for each row execute function public.guard_school();

drop policy if exists "memberships read" on public.memberships;
create policy "memberships read" on public.memberships for select
  using (user_id = auth.uid() or public.has_school_role(school_id, array['school_admin']) or public.is_platform_admin());
drop policy if exists "memberships platform" on public.memberships;
create policy "memberships platform" on public.memberships for all
  using (public.is_platform_admin()) with check (public.is_platform_admin());

drop policy if exists "guardianships read" on public.guardianships;
create policy "guardianships read" on public.guardianships for select
  using (guardian_id = auth.uid() or student_id = auth.uid() or public.is_platform_admin()
         or exists (select 1 from memberships m where m.user_id = guardianships.student_id and m.status = 'active'
                    and public.has_school_role(m.school_id, array['school_admin'])));
drop policy if exists "guardianships platform" on public.guardianships;
create policy "guardianships platform" on public.guardianships for all
  using (public.is_platform_admin()) with check (public.is_platform_admin());

drop policy if exists "communities read" on public.communities;
create policy "communities read" on public.communities for select
  using ((status = 'active' and visibility = 'public')
         or (visibility = 'school' and school_id in (select public.my_school_ids()))
         or public.is_community_member(id) or public.has_school_role(school_id, array['school_admin']) or public.is_platform_admin());
drop policy if exists "communities leader update" on public.communities;
create policy "communities leader update" on public.communities for update
  using (public.is_community_leader(id)) with check (public.is_community_leader(id));
drop policy if exists "communities create" on public.communities;
create policy "communities create" on public.communities for insert
  with check (public.is_platform_admin() or public.has_school_role(school_id, array['school_admin']));
drop policy if exists "communities delete" on public.communities;
create policy "communities delete" on public.communities for delete
  using (public.is_platform_admin() or public.has_school_role(school_id, array['school_admin']));

drop policy if exists "community members read" on public.community_members;
create policy "community members read" on public.community_members for select
  using (user_id = auth.uid() or public.is_community_leader(community_id)
         or exists (select 1 from communities c where c.id = community_id and public.has_school_role(c.school_id, array['school_admin','teacher'])));
drop policy if exists "community members leaders" on public.community_members;
create policy "community members leaders" on public.community_members for all
  using (public.is_community_leader(community_id)) with check (public.is_community_leader(community_id));

-- ---------- School-owned content gets a school (everything that exists today belongs to school 1) ----------
alter table public.classes    add column if not exists school_id uuid references public.schools on delete set null default public.default_school();
alter table public.courses    add column if not exists school_id uuid references public.schools on delete set null default public.default_school();
alter table public.exams      add column if not exists school_id uuid references public.schools on delete set null default public.default_school();
alter table public.news       add column if not exists school_id uuid references public.schools on delete set null default public.default_school();
alter table public.challenges add column if not exists school_id uuid references public.schools on delete set null default public.default_school();
update public.classes    set school_id = public.default_school() where school_id is null;
update public.courses    set school_id = public.default_school() where school_id is null;
update public.exams      set school_id = public.default_school() where school_id is null;
update public.news       set school_id = public.default_school() where school_id is null;
update public.challenges set school_id = public.default_school() where school_id is null;
create index if not exists classes_school    on public.classes (school_id);
create index if not exists courses_school    on public.courses (school_id);
create index if not exists exams_school      on public.exams (school_id);
create index if not exists news_school       on public.news (school_id);
create index if not exists challenges_school on public.challenges (school_id);

-- ---------- Audit log: who did what and when. Rows can be added, never changed or deleted. ----------
create table if not exists public.audit_log (
  id          bigint generated by default as identity primary key,
  at          timestamptz not null default now(),
  actor_id    uuid,
  actor_name  text not null default '',
  action      text not null check (action ~ '^[a-z_.]{2,60}$'),
  target_type text not null default '' check (length(target_type) <= 40),
  target_id   text not null default '' check (length(target_id) <= 80),
  school_id   uuid,
  details     jsonb not null default '{}'
);
create index if not exists audit_log_at on public.audit_log (at desc);
create index if not exists audit_log_target on public.audit_log (target_type, target_id);
create index if not exists audit_log_school on public.audit_log (school_id, at desc);
create or replace function public.audit_log_append_only() returns trigger
language plpgsql as $$ begin raise exception 'The audit log cannot be changed or deleted'; end $$;
drop trigger if exists audit_log_no_change on public.audit_log;
create trigger audit_log_no_change before update or delete on public.audit_log for each row execute function public.audit_log_append_only();
drop trigger if exists audit_log_no_truncate on public.audit_log;
create trigger audit_log_no_truncate before truncate on public.audit_log for each statement execute function public.audit_log_append_only();
alter table public.audit_log enable row level security;
drop policy if exists "audit read" on public.audit_log;
create policy "audit read" on public.audit_log for select
  using (public.is_platform_admin() or public.has_school_role(school_id, array['school_admin']));
revoke insert, update, delete, truncate on public.audit_log from anon, authenticated;

-- Database functions write to the log through this; the browser cannot call it
create or replace function public.audit(p_action text, p_target_type text default '', p_target_id text default '',
                                        p_details jsonb default '{}', p_school uuid default null) returns void
language sql security definer set search_path = public as $$
  insert into audit_log (actor_id, actor_name, action, target_type, target_id, details, school_id)
  values (auth.uid(),
          coalesce((select username from profiles where id = auth.uid()), case when coalesce(auth.jwt()->>'role', '') = 'service_role' then 'server' else '' end),
          p_action, coalesce(p_target_type, ''), coalesce(p_target_id, ''), coalesce(p_details, '{}'), p_school)
$$;
revoke execute on function public.audit(text, text, text, jsonb, uuid) from public, anon, authenticated;

-- Role and age changes made in the app (the server logs its own changes with the caller's name)
create or replace function public.audit_profile_change() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then return new; end if;
  if new.role is distinct from old.role then
    perform public.audit('user.role', 'profile', new.id::text, jsonb_build_object('username', new.username, 'from', old.role, 'to', new.role), public.default_school());
  end if;
  if new.age_band is distinct from old.age_band then
    perform public.audit('user.age_band', 'profile', new.id::text, jsonb_build_object('username', new.username, 'from', old.age_band, 'to', new.age_band), public.default_school());
  end if;
  return new;
end $$;
drop trigger if exists profiles_audit on public.profiles;
create trigger profiles_audit after update of role, age_band on public.profiles
  for each row execute function public.audit_profile_change();

-- Settings changes (only the setting's name is logged, never a secret value such as the teacher code)
create or replace function public.audit_settings_change() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then return coalesce(new, old); end if;
  perform public.audit('settings.' || lower(tg_op), 'setting', coalesce(new.key, old.key),
    case when coalesce(new.key, old.key) = 'products' and tg_op <> 'DELETE' then jsonb_build_object('value', new.value) else '{}'::jsonb end, null);
  return coalesce(new, old);
end $$;
drop trigger if exists app_settings_audit on public.app_settings;
create trigger app_settings_audit after insert or update or delete on public.app_settings
  for each row execute function public.audit_settings_change();

-- School, community and manual membership changes
create or replace function public.audit_row_change() returns trigger
language plpgsql security definer set search_path = public as $$
declare r jsonb := to_jsonb(coalesce(new, old)); sid uuid;
begin
  if auth.uid() is null then return coalesce(new, old); end if;
  if tg_table_name = 'memberships' and r->>'source' = 'role' then return coalesce(new, old); end if;
  sid := case when tg_table_name = 'schools' then (r->>'id')::uuid else nullif(r->>'school_id', '')::uuid end;
  perform public.audit(left(tg_table_name, 40) || '.' || lower(tg_op), tg_table_name,
    coalesce(r->>'id', r->>'community_id', ''),
    jsonb_strip_nulls(jsonb_build_object('name', r->>'name', 'role', r->>'role', 'status', r->>'status', 'user_id', r->>'user_id')), sid);
  return coalesce(new, old);
end $$;
drop trigger if exists schools_audit on public.schools;
create trigger schools_audit after insert or update or delete on public.schools for each row execute function public.audit_row_change();
drop trigger if exists communities_audit on public.communities;
create trigger communities_audit after insert or update or delete on public.communities for each row execute function public.audit_row_change();
drop trigger if exists memberships_audit on public.memberships;
create trigger memberships_audit after insert or update or delete on public.memberships for each row execute function public.audit_row_change();

-- Moderation: someone removed another person's post or comment
create or replace function public.audit_content_removed() returns trigger
language plpgsql security definer set search_path = public as $$
declare owner uuid := coalesce((to_jsonb(old)->>'user_id')::uuid, (to_jsonb(old)->>'author_id')::uuid);
begin
  if auth.uid() is not null and owner is distinct from auth.uid() then
    perform public.audit('content.removed', tg_table_name, old.id::text,
      jsonb_build_object('owner', owner, 'title', left(coalesce(to_jsonb(old)->>'title', to_jsonb(old)->>'body', ''), 120)), public.default_school());
  end if;
  return old;
end $$;
drop trigger if exists blog_posts_removed on public.blog_posts;
create trigger blog_posts_removed after delete on public.blog_posts for each row execute function public.audit_content_removed();
drop trigger if exists blog_comments_removed on public.blog_comments;
create trigger blog_comments_removed after delete on public.blog_comments for each row execute function public.audit_content_removed();
drop trigger if exists post_comments_removed on public.post_comments;
create trigger post_comments_removed after delete on public.post_comments for each row execute function public.audit_content_removed();

-- ---------- Notifications (the bell in the header) ----------
create table if not exists public.notifications (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.profiles on delete cascade,
  kind        text not null check (kind ~ '^[a-z_.]{2,40}$'),
  title       text not null check (length(title) between 1 and 200),
  body        text not null default '' check (length(body) <= 1000),
  link        text not null default '' check (link = '' or link ~ '^#[A-Za-z0-9/_.-]{1,200}$'),   -- in-app links only
  read_at     timestamptz,
  created_at  timestamptz not null default now()
);
create index if not exists notifications_user on public.notifications (user_id, created_at desc);
alter table public.notifications enable row level security;
drop policy if exists "notifications own" on public.notifications;
create policy "notifications own" on public.notifications for select using (user_id = auth.uid());
drop policy if exists "notifications delete own" on public.notifications;
create policy "notifications delete own" on public.notifications for delete using (user_id = auth.uid());
revoke insert, update on public.notifications from anon, authenticated;

-- Database functions and the server create notifications through this; the browser cannot
create or replace function public.notify(p_user uuid, p_kind text, p_title text, p_body text default '', p_link text default '') returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_user is null then return; end if;
  insert into notifications (user_id, kind, title, body, link)
  values (p_user, p_kind, left(p_title, 200), left(coalesce(p_body, ''), 1000), coalesce(p_link, ''));
  -- keep the list short: read notifications older than 60 days are cleared
  delete from notifications where user_id = p_user and read_at is not null and read_at < now() - interval '60 days';
end $$;
revoke execute on function public.notify(uuid, text, text, text, text) from public, anon, authenticated;

create or replace function public.mark_notifications_read(p_ids uuid[] default null) returns int
language sql security definer set search_path = public as $$
  with u as (update notifications set read_at = now()
             where user_id = auth.uid() and read_at is null and (p_ids is null or id = any(p_ids)) returning 1)
  select count(*)::int from u
$$;

-- What creates a notification today
create or replace function public.notify_assignment_marked() returns trigger
language plpgsql security definer set search_path = public as $$
declare t text;
begin
  if new.grade is not null and new.grade is distinct from old.grade then
    select title into t from assignments where id = new.assignment_id;
    perform public.notify(new.user_id, 'assignment.marked', 'Your assignment was marked', coalesce(t, ''), '#assignment-' || new.assignment_id);
  end if;
  return new;
end $$;
drop trigger if exists submissions_notify on public.submissions;
create trigger submissions_notify after update of grade on public.submissions for each row execute function public.notify_assignment_marked();

create or replace function public.notify_class_post() returns trigger
language plpgsql security definer set search_path = public as $$
declare c classes;
begin
  select * into c from classes where id = new.class_id;
  insert into notifications (user_id, kind, title, body, link)
  select m.user_id, 'class.post', left('New in ' || coalesce(c.name, 'your class'), 200),
         left(coalesce(nullif(new.title, ''), regexp_replace(new.body, '\s+', ' ', 'g')), 1000), '#class-' || new.class_id
  from class_members m where m.class_id = new.class_id and m.role = 'student' and m.user_id is distinct from new.author_id;
  return new;
end $$;
drop trigger if exists class_posts_notify on public.class_posts;
create trigger class_posts_notify after insert on public.class_posts for each row execute function public.notify_class_post();

create or replace function public.notify_challenge_marked() returns trigger
language plpgsql security definer set search_path = public as $$
declare t text; cid uuid;
begin
  if new.passed is not null and (new.passed is distinct from old.passed or new.score is distinct from old.score) then
    select title, class_id into t, cid from challenges where id = new.challenge_id;
    perform public.notify(new.user_id, 'challenge.marked', case when new.passed then 'Challenge passed' else 'Challenge marked' end, coalesce(t, ''), '#class-' || cid);
  end if;
  return new;
end $$;
drop trigger if exists challenge_submissions_notify on public.challenge_submissions;
create trigger challenge_submissions_notify after update of passed, score on public.challenge_submissions
  for each row execute function public.notify_challenge_marked();

create or replace function public.notify_account_approved() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if old.role = 'pending' and new.role = 'teacher' then
    perform public.notify(new.id, 'account.approved', 'Your teacher account is ready', 'You can now create classes, courses and exams.', '#dashboard');
  end if;
  return new;
end $$;
drop trigger if exists profiles_notify on public.profiles;
create trigger profiles_notify after update of role on public.profiles for each row execute function public.notify_account_approved();

-- ---------- User reports (the "Report" button) and the moderation queue ----------
create table if not exists public.reports (
  id           uuid primary key default gen_random_uuid(),
  reporter_id  uuid references public.profiles on delete set null default auth.uid(),
  target_type  text not null check (target_type in ('blog_post','blog_comment','class_post','post_comment','profile','lab_report','project','other')),
  target_id    text not null check (length(target_id) between 1 and 80),
  target_label text not null default '' check (length(target_label) <= 200),
  target_link  text not null default '' check (target_link = '' or target_link ~ '^#[A-Za-z0-9/_.-]{1,200}$'),
  school_id    uuid references public.schools on delete set null default public.default_school(),
  reason       text not null check (reason in ('unsafe','bullying','inappropriate','spam','privacy','other')),
  details      text not null default '' check (length(details) <= 2000),
  status       text not null default 'open' check (status in ('open','reviewing','resolved','dismissed')),
  resolution   text not null default '' check (length(resolution) <= 2000),
  handled_by   uuid references public.profiles on delete set null,
  handled_at   timestamptz,
  created_at   timestamptz not null default now()
);
create index if not exists reports_queue on public.reports (school_id, status, created_at desc);
create index if not exists reports_reporter on public.reports (reporter_id, created_at desc);
alter table public.reports enable row level security;
drop policy if exists "reports add" on public.reports;
create policy "reports add" on public.reports for insert
  with check (auth.uid() is not null and reporter_id = auth.uid() and status = 'open' and resolution = '' and handled_by is null and handled_at is null);
drop policy if exists "reports read" on public.reports;
create policy "reports read" on public.reports for select
  using (reporter_id = auth.uid() or public.has_school_role(school_id, array['school_admin','teacher']) or public.is_platform_admin());
revoke update, delete on public.reports from anon, authenticated;

-- No more than 10 reports an hour from one person (stops flooding the queue)
create or replace function public.reports_rate_limit() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if (select count(*) from reports where reporter_id = new.reporter_id and created_at > now() - interval '1 hour') >= 10 then
    raise exception 'You have sent many reports in the last hour. Please wait a little, or tell a teacher in person.';
  end if;
  return new;
end $$;
drop trigger if exists reports_limit on public.reports;
create trigger reports_limit before insert on public.reports for each row execute function public.reports_rate_limit();

-- Teachers and admins close a report; the decision is logged
create or replace function public.resolve_report(p_id uuid, p_status text, p_resolution text default '') returns void
language plpgsql security definer set search_path = public as $$
declare r reports;
begin
  select * into r from reports where id = p_id;
  if r.id is null then raise exception 'Report not found'; end if;
  if not (public.has_school_role(r.school_id, array['school_admin','teacher']) or public.is_platform_admin()) then
    raise exception 'Only teachers and admins can handle reports';
  end if;
  if p_status not in ('reviewing','resolved','dismissed') then raise exception 'Unknown status'; end if;
  update reports set status = p_status, resolution = left(coalesce(p_resolution, ''), 2000), handled_by = auth.uid(), handled_at = now() where id = p_id;
  perform public.audit('report.' || p_status, 'report', p_id::text,
    jsonb_build_object('target_type', r.target_type, 'target_id', r.target_id, 'reason', r.reason), r.school_id);
  if r.reporter_id is not null and p_status in ('resolved','dismissed') then
    perform public.notify(r.reporter_id, 'report.closed', 'Thank you for your report',
      case when p_status = 'resolved' then 'A teacher looked at it and took action.' else 'A teacher looked at it and decided no action was needed.' end, '');
  end if;
end $$;

-- ---------- Age band: set by an admin, or by a teacher for a student ----------
create or replace function public.set_age_band(p_user uuid, p_band text) returns void
language plpgsql security definer set search_path = public as $$
declare target profiles;
begin
  select * into target from profiles where id = p_user;
  if target.id is null then raise exception 'User not found'; end if;
  if p_band is not null and p_band not in ('under13','13to17','adult') then raise exception 'Unknown age band'; end if;
  if not (public.is_platform_admin() or (public.is_staff() and target.role in ('student','pending'))) then
    raise exception 'Only teachers and admins can set a student''s age band';
  end if;
  update profiles set age_band = p_band where id = p_user;
end $$;

-- ---------- Product switches: each product is on, preview (its page only, marked "coming") or off ----------
insert into public.app_settings (key, value) values
  ('products', '{"studio":"on","tutors":"preview","projects":"on","academy":"on","challenges":"on","community":"on"}')
on conflict (key) do nothing;
drop policy if exists "settings read" on public.app_settings;
create policy "settings read" on public.app_settings for select
  using (key in ('about', 'brand', 'products') or (auth.uid() is not null and (key <> 'teacher_code' or public.is_admin())));
create or replace function public.guard_products_setting() returns trigger
language plpgsql as $$
declare k text; v text;
begin
  if new.key <> 'products' then return new; end if;
  if jsonb_typeof(new.value) <> 'object' then raise exception 'Product switches must be a list of products'; end if;
  for k, v in select key, value #>> '{}' from jsonb_each(new.value) loop
    if k not in ('studio','tutors','projects','academy','challenges','community') then raise exception 'Unknown product: %', k; end if;
    if v not in ('on','preview','off') then raise exception 'A product can only be on, preview or off'; end if;
  end loop;
  return new;
end $$;
drop trigger if exists app_settings_products on public.app_settings;
create trigger app_settings_products before insert or update on public.app_settings for each row execute function public.guard_products_setting();

-- ---------- The platform's new name (only if the admin kept the old default name) ----------
update public.app_settings
   set value = value || '{"name":"BranaSpace","name_am":"ብራና ስፔስ","tagline":"One Space. Many Ways to Learn.","tagline_am":"አንድ ቦታ። ብዙ የመማሪያ መንገዶች።","branaspace_v1":true}'::jsonb
 where key = 'brand' and not (value ? 'branaspace_v1') and coalesce(value->>'name', '') in ('', 'Brana STEM');

-- ---------- Public pages show children's names safely ----------
create or replace function public.blog_list(p_username text default null) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(x order by x->>'created_at' desc), '[]'::jsonb) from (
    select jsonb_build_object('id', b.id, 'title', b.title, 'excerpt', left(regexp_replace(b.body, '\s+', ' ', 'g'), 220), 'cover', b.cover, 'tags', to_jsonb(b.tags),
      'published', b.published, 'created_at', b.created_at, 'user_id', b.user_id, 'author_username', p.username, 'author_name', public.display_name(p.id),
      'likes', (select count(*) from blog_likes l where l.post_id = b.id), 'comments', (select count(*) from blog_comments c where c.post_id = b.id)) as x
    from blog_posts b join profiles p on p.id = b.user_id
    where (b.published or b.user_id = auth.uid() or is_staff()) and (p_username is null or p.username = lower(trim(p_username)))
    order by b.created_at desc limit 200) s
$$;
create or replace function public.blog_get(p_id uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', b.id, 'title', b.title, 'body', b.body, 'cover', b.cover, 'tags', to_jsonb(b.tags), 'published', b.published,
    'created_at', b.created_at, 'updated_at', b.updated_at, 'user_id', b.user_id, 'author_username', p.username, 'author_name', public.display_name(p.id),
    'author_photo', coalesce((select cv.photo from cv_profiles cv where cv.user_id = p.id and cv.is_public and (not public.is_minor(p.id) or public.display_name(p.id) = p.full_name)), ''),
    'likes', (select count(*) from blog_likes l where l.post_id = b.id),
    'liked', exists (select 1 from blog_likes l where l.post_id = b.id and l.user_id = auth.uid()),
    'comments', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'body', c.body, 'created_at', c.created_at, 'user_id', c.user_id, 'author_name', public.display_name(q.id), 'author_username', q.username) order by c.created_at)
      from blog_comments c join profiles q on q.id = c.user_id where c.post_id = b.id), '[]'::jsonb))
  from blog_posts b join profiles p on p.id = b.user_id
  where b.id = p_id and (b.published or b.user_id = auth.uid() or is_staff())
$$;
create or replace function public.public_cv(p_username text) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when cv.is_public or p.id = auth.uid() or is_staff() then jsonb_build_object(
    'username', p.username, 'full_name', public.display_name(p.id), 'grade', p.grade, 'role', p.role, 'member_since', p.created_at,
    'headline', cv.headline, 'bio', cv.bio,
    'photo', case when not public.is_minor(p.id) or public.display_name(p.id) = p.full_name then cv.photo else '' end,
    'skills', to_jsonb(cv.skills), 'interests', cv.interests,
    'links', cv.links, 'is_public', cv.is_public, 'profession', cv.profession, 'linkedin', cv.linkedin,
    'labs_completed', (select count(*) from lab_progress lp where lp.user_id = p.id and lp.completed),
    'exams_passed', (select count(distinct a.exam_id) from attempts a where a.user_id = p.id and a.passed),
    'certificates', coalesce((select jsonb_agg(jsonb_build_object('code', c.code, 'level', c.level, 'subject_id', c.subject_id, 'issued_at', c.issued_at) order by c.issued_at desc) from certificates c where c.user_id = p.id), '[]'::jsonb),
    'projects', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'kind', x.kind, 'title', x.title, 'notes', x.notes, 'updated_at', x.updated_at) order by x.updated_at desc) from projects x where x.user_id = p.id and (x.is_public or p.id = auth.uid() or is_staff())), '[]'::jsonb),
    'badges', coalesce((select jsonb_agg(jsonb_build_object('name', bd.name, 'awarded_at', bd.awarded_at) order by bd.awarded_at desc) from badges bd where bd.user_id = p.id), '[]'::jsonb),
    'reports', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'title', r.title, 'lab_id', r.lab_id, 'updated_at', r.updated_at) order by r.updated_at desc) from lab_reports r where r.user_id = p.id and (r.shared or p.id = auth.uid())), '[]'::jsonb),
    'blog', (select count(*) from blog_posts bp where bp.user_id = p.id and bp.published)
  ) end
  from profiles p join cv_profiles cv on cv.user_id = p.id
  where p.username = lower(trim(p_username))
$$;
create or replace function public.public_report(p_id uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select to_jsonb(r) || jsonb_build_object('author_name', public.display_name(p.id), 'author_username', p.username)
  from lab_reports r join profiles p on p.id = r.user_id
  where r.id = p_id and (r.shared or r.user_id = auth.uid() or is_staff())
$$;

-- ---------- Access for the website (row-level security above still decides what each person sees) ----------
grant select, insert, update, delete on public.schools, public.memberships, public.guardianships, public.communities,
  public.community_members, public.reports to anon, authenticated, service_role;
grant select, delete on public.notifications to anon, authenticated;
grant select on public.audit_log to anon, authenticated;
grant all on public.notifications, public.audit_log to service_role;
revoke insert, update on public.notifications from anon, authenticated;
revoke insert, update, delete, truncate on public.audit_log from anon, authenticated;
revoke update, delete on public.reports from anon, authenticated;
grant execute on function public.is_platform_admin(), public.has_school_role(uuid, text[]), public.my_school_ids(), public.is_guardian_of(uuid),
  public.is_community_leader(uuid), public.is_community_member(uuid), public.is_minor(uuid), public.display_name(uuid),
  public.mark_notifications_read(uuid[]), public.resolve_report(uuid, text, text), public.set_age_band(uuid, text),
  public.default_school(), public.default_community() to anon, authenticated, service_role;
revoke execute on function public.notify(uuid, text, text, text, text), public.audit(text, text, text, jsonb, uuid),
  public.sync_role_memberships(uuid) from public, anon, authenticated;
grant execute on function public.notify(uuid, text, text, text, text), public.audit(text, text, text, jsonb, uuid),
  public.sync_role_memberships(uuid) to service_role;
notify pgrst, 'reload schema';

-- >>> 20261129120000_askolar_hardening.sql
-- Askolar: small security hardening suggested by the Supabase database checker. Safe to run again.
-- 1. Trigger functions are only meant to run as triggers: nobody needs to call them through the API.
--    (Postgres checks EXECUTE when a trigger is created, not when it fires, so the triggers keep working.)
revoke execute on function
  public.handle_new_user(), public.protect_role(), public.guard_submission(), public.class_code_default(), public.class_owner_member(),
  public.profiles_role_sync(), public.guard_school(), public.audit_profile_change(), public.audit_settings_change(), public.audit_row_change(),
  public.audit_content_removed(), public.notify_assignment_marked(), public.notify_class_post(), public.notify_challenge_marked(),
  public.notify_account_approved(), public.reports_rate_limit(), public.audit_log_append_only(), public.guard_products_setting(),
  public.touch_updated_at()
from public, anon, authenticated;
-- 2. Fixed search paths for the small helper functions
alter function public.default_school() set search_path = public;
alter function public.default_community() set search_path = public;
alter function public.touch_updated_at() set search_path = public;
alter function public.audit_log_append_only() set search_path = public;
alter function public.guard_products_setting() set search_path = public;
notify pgrst, 'reload schema';

-- >>> 20261129130000_askolar_accounts.sql
-- =====================================================================
-- Askolar accounts: independent teachers, independent students and school requests. Safe to run again.
--
--  • An independent teacher (profiles.role = 'educator') is not school staff. They create their own classes,
--    courses, exams and challenges, and see only the students who joined one of their classes: never the
--    rest of the platform. School teachers ('teacher') and admins keep the school-wide view they had.
--  • An independent student (profiles.independent = true) learns on their own or in an independent teacher's
--    class, and belongs to no school.
--  • A school asks to join through a school request; the platform admin follows it up. School spaces
--    themselves (askolar.com/<school>) arrive in the next phase.
-- =====================================================================

-- ---------- Account types ----------
alter table public.profiles drop constraint if exists profiles_role_check;
alter table public.profiles add constraint profiles_role_check
  check (role in ('student','teacher','admin','pending','parent','tutor','educator'));
alter table public.profiles add column if not exists independent boolean not null default false;

create or replace function public.is_educator() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select role = 'educator' from profiles where id = auth.uid()), false)
$$;
-- the class was made by this person (school staff and independent teachers alike)
create or replace function public.owns_class(p_class uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and exists (select 1 from classes where id = p_class and owner_id = auth.uid())
$$;
-- the student is in one of this person's classes
create or replace function public.teaches_student(p_user uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and exists (
    select 1 from class_members m join classes c on c.id = m.class_id
    where m.user_id = p_user and m.role = 'student' and c.owner_id = auth.uid())
$$;
create or replace function public.owns_exam(p_exam uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and exists (select 1 from exams where id = p_exam and created_by = auth.uid())
$$;
create or replace function public.owns_course(p_course uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and exists (select 1 from courses where id = p_course and created_by = auth.uid())
$$;

-- An independent teacher's classes, courses, exams and challenges belong to no school
create or replace function public.educator_no_school() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if public.is_educator() then new.school_id := null; end if;
  return new;
end $$;
drop trigger if exists classes_educator_school on public.classes;
create trigger classes_educator_school before insert on public.classes for each row execute function public.educator_no_school();
drop trigger if exists courses_educator_school on public.courses;
create trigger courses_educator_school before insert on public.courses for each row execute function public.educator_no_school();
drop trigger if exists exams_educator_school on public.exams;
create trigger exams_educator_school before insert on public.exams for each row execute function public.educator_no_school();
drop trigger if exists challenges_educator_school on public.challenges;
create trigger challenges_educator_school before insert on public.challenges for each row execute function public.educator_no_school();

-- Independent people have no school membership (platform-wide roles such as parent or tutor still count)
create or replace function public.sync_role_memberships(p_user uuid) returns void
language plpgsql security definer set search_path = public as $$
declare r text; ind boolean;
begin
  select role, independent into r, ind from profiles where id = p_user;
  delete from memberships where user_id = p_user and source = 'role';
  if r is null or r = 'pending' then return; end if;
  insert into memberships (user_id, school_id, role, source, created_by)
  select p_user, x.school_id, x.role, 'role', null
  from (values
    ('admin',   null::uuid,               'platform_admin'),
    ('admin',   public.default_school(),  'school_admin'),
    ('teacher', public.default_school(),  'teacher'),
    ('student', public.default_school(),  'student'),
    ('parent',  null::uuid,               'parent'),
    ('tutor',   null::uuid,               'tutor')
  ) as x(profile_role, school_id, role)
  where x.profile_role = r and (x.school_id is null or not coalesce(ind, false))
  on conflict do nothing;
end $$;
revoke execute on function public.sync_role_memberships(uuid) from public, anon, authenticated;
create or replace function public.profiles_role_sync() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' or new.role is distinct from old.role or new.independent is distinct from old.independent then
    perform public.sync_role_memberships(new.id);
  end if;
  return new;
end $$;
drop trigger if exists profiles_role_sync on public.profiles;
create trigger profiles_role_sync after insert or update of role, independent on public.profiles
  for each row execute function public.profiles_role_sync();
-- only the server and admins decide whether an account is independent
create or replace function public.protect_independent() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.independent is distinct from old.independent
     and not public.is_admin() and coalesce(auth.jwt()->>'role', '') <> 'service_role' then
    raise exception 'Only an admin can change this';
  end if;
  return new;
end $$;
drop trigger if exists profiles_protect_independent on public.profiles;
create trigger profiles_protect_independent before update on public.profiles for each row execute function public.protect_independent();

-- ---------- What an independent teacher may do (always only their own) ----------
drop policy if exists "classes educator" on public.classes;
create policy "classes educator" on public.classes for all
  using (public.is_educator() and owner_id = auth.uid()) with check (public.is_educator() and owner_id = auth.uid());
drop policy if exists "members educator add" on public.class_members;
create policy "members educator add" on public.class_members for insert with check (public.is_educator() and public.owns_class(class_id));
drop policy if exists "members educator remove" on public.class_members;
create policy "members educator remove" on public.class_members for delete using (public.is_educator() and public.owns_class(class_id));
drop policy if exists "posts educator" on public.class_posts;
create policy "posts educator" on public.class_posts for all
  using (public.is_educator() and public.owns_class(class_id)) with check (public.is_educator() and public.owns_class(class_id));
drop policy if exists "comments educator remove" on public.post_comments;
create policy "comments educator remove" on public.post_comments for delete
  using (public.is_educator() and exists (select 1 from class_posts p where p.id = post_id and public.owns_class(p.class_id)));
drop policy if exists "challenges educator" on public.challenges;
create policy "challenges educator" on public.challenges for all
  using (public.is_educator() and public.owns_class(class_id)) with check (public.is_educator() and public.owns_class(class_id));
drop policy if exists "keys educator" on public.challenge_keys;
create policy "keys educator" on public.challenge_keys for all
  using (public.is_educator() and exists (select 1 from challenges c where c.id = challenge_id and public.owns_class(c.class_id)))
  with check (public.is_educator() and exists (select 1 from challenges c where c.id = challenge_id and public.owns_class(c.class_id)));
drop policy if exists "subs educator read" on public.challenge_submissions;
create policy "subs educator read" on public.challenge_submissions for select
  using (public.is_educator() and exists (select 1 from challenges c where c.id = challenge_id and public.owns_class(c.class_id)));
drop policy if exists "badges educator read" on public.badges;
create policy "badges educator read" on public.badges for select using (public.is_educator() and public.teaches_student(user_id));
drop policy if exists "profiles educator read" on public.profiles;
create policy "profiles educator read" on public.profiles for select using (public.is_educator() and public.teaches_student(id));
drop policy if exists "progress educator read" on public.lab_progress;
create policy "progress educator read" on public.lab_progress for select using (public.is_educator() and public.teaches_student(user_id));
drop policy if exists "certificates educator read" on public.certificates;
create policy "certificates educator read" on public.certificates for select using (public.is_educator() and public.teaches_student(user_id));
drop policy if exists "lesson progress educator read" on public.lesson_progress;
create policy "lesson progress educator read" on public.lesson_progress for select using (public.is_educator() and public.owns_course(course_id));
drop policy if exists "reports educator read" on public.lab_reports;
create policy "reports educator read" on public.lab_reports for select
  using (public.is_educator() and (
    exists (select 1 from challenge_submissions s join challenges c on c.id = s.challenge_id where s.report_id = lab_reports.id and public.owns_class(c.class_id))
    or (shared and public.teaches_student(user_id))));
drop policy if exists "exams educator" on public.exams;
create policy "exams educator" on public.exams for all
  using (public.is_educator() and created_by = auth.uid()) with check (public.is_educator() and created_by = auth.uid());
drop policy if exists "questions educator" on public.exam_questions;
create policy "questions educator" on public.exam_questions for all
  using (public.is_educator() and public.owns_exam(exam_id)) with check (public.is_educator() and public.owns_exam(exam_id));
drop policy if exists "attempts educator read" on public.attempts;
create policy "attempts educator read" on public.attempts for select using (public.is_educator() and public.owns_exam(exam_id));
drop policy if exists "courses educator" on public.courses;
create policy "courses educator" on public.courses for all
  using (public.is_educator() and created_by = auth.uid()) with check (public.is_educator() and created_by = auth.uid());
drop policy if exists "lessons educator" on public.lessons;
create policy "lessons educator" on public.lessons for all
  using (public.is_educator() and public.owns_course(course_id)) with check (public.is_educator() and public.owns_course(course_id));
drop policy if exists "assignments educator" on public.assignments;
create policy "assignments educator" on public.assignments for all
  using (public.is_educator() and public.owns_course(course_id)) with check (public.is_educator() and public.owns_course(course_id));
drop policy if exists "submissions educator read" on public.submissions;
create policy "submissions educator read" on public.submissions for select
  using (public.is_educator() and exists (select 1 from assignments a where a.id = assignment_id and public.owns_course(a.course_id)));
drop policy if exists "submissions educator grade" on public.submissions;
create policy "submissions educator grade" on public.submissions for update
  using (public.is_educator() and exists (select 1 from assignments a where a.id = assignment_id and public.owns_course(a.course_id)))
  with check (public.is_educator() and exists (select 1 from assignments a where a.id = assignment_id and public.owns_course(a.course_id)));

-- ---------- Functions that checked "school staff" now also accept the owner ----------
create or replace function public.guard_submission() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if public.is_staff() or (public.is_educator() and exists (select 1 from assignments a where a.id = new.assignment_id and public.owns_course(a.course_id))) then
    if tg_op = 'UPDATE' and (new.grade is distinct from old.grade or new.feedback is distinct from old.feedback) then
      new.graded_at := now(); new.graded_by := auth.uid();
    end if;
    return new;
  end if;
  if tg_op = 'INSERT' then
    new.grade := null; new.feedback := ''; new.graded_at := null; new.graded_by := null; new.submitted_at := now();
  else
    new.grade := old.grade; new.feedback := old.feedback; new.graded_at := old.graded_at; new.graded_by := old.graded_by;
    new.user_id := old.user_id; new.assignment_id := old.assignment_id; new.submitted_at := now();
  end if;
  return new;
end $$;

create or replace function public.save_exam(p_exam jsonb, p_questions jsonb) returns uuid
language plpgsql security definer set search_path = public as $$
declare v_id uuid;
begin
  if not (is_staff() or is_educator()) then raise exception 'Only teachers can save exams'; end if;
  v_id := nullif(p_exam->>'id', '')::uuid;
  if v_id is not null and not is_staff() and not owns_exam(v_id) then raise exception 'You can only change your own exams'; end if;
  if v_id is null then
    insert into exams (title, subject_id, grade, description, time_limit, pass_mark, max_attempts, published, created_by)
    values (p_exam->>'title', coalesce(p_exam->>'subject_id', ''), coalesce(p_exam->>'grade', ''),
            coalesce(p_exam->>'description', ''), coalesce((p_exam->>'time_limit')::int, 20),
            coalesce((p_exam->>'pass_mark')::int, 60), coalesce((p_exam->>'max_attempts')::int, 1),
            coalesce((p_exam->>'published')::boolean, false), auth.uid())
    returning id into v_id;
  else
    update exams set
      title = p_exam->>'title', subject_id = coalesce(p_exam->>'subject_id', ''), grade = coalesce(p_exam->>'grade', ''),
      description = coalesce(p_exam->>'description', ''), time_limit = coalesce((p_exam->>'time_limit')::int, 20),
      pass_mark = coalesce((p_exam->>'pass_mark')::int, 60), max_attempts = coalesce((p_exam->>'max_attempts')::int, 1),
      published = coalesce((p_exam->>'published')::boolean, false), updated_at = now()
    where id = v_id;
  end if;
  delete from exam_questions where exam_id = v_id;
  insert into exam_questions (exam_id, position, question, options, answer, points)
  select v_id, (q.ord - 1)::int, q.val->>'question', coalesce(q.val->'options', '[]'::jsonb),
         coalesce((q.val->>'answer')::int, 0), greatest(coalesce((q.val->>'points')::int, 1), 0)
  from jsonb_array_elements(coalesce(p_questions, '[]'::jsonb)) with ordinality as q(val, ord);
  return v_id;
end $$;

create or replace function public.get_exam_paper(p_exam uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare e exams; used int;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into e from exams where id = p_exam;
  if e.id is null or (not e.published and not is_staff() and e.created_by is distinct from auth.uid()) then raise exception 'This exam is not available'; end if;
  select count(*) into used from attempts where exam_id = p_exam and user_id = auth.uid();
  return jsonb_build_object(
    'exam', to_jsonb(e),
    'attempts_used', used,
    'questions', coalesce((select jsonb_agg(jsonb_build_object('id', q.id, 'question', q.question, 'options', q.options, 'points', q.points) order by q.position)
                           from exam_questions q where q.exam_id = p_exam), '[]'::jsonb));
end $$;

create or replace function public.save_course(p_course jsonb, p_lessons jsonb, p_assignments jsonb) returns uuid
language plpgsql security definer set search_path = public as $$
declare v_id uuid; v_item uuid; x jsonb; i int := 0; keep uuid[] := '{}';
begin
  if not (is_staff() or is_educator()) then raise exception 'Only teachers can save courses'; end if;
  v_id := nullif(p_course->>'id', '')::uuid;
  if v_id is not null and exists (select 1 from courses where id = v_id) and not is_staff() and not owns_course(v_id) then
    raise exception 'You can only change your own courses';
  end if;
  if v_id is null or not exists (select 1 from courses where id = v_id) then
    insert into courses (id, title, subject_id, grade, description, color, published, position)
    values (coalesce(v_id, gen_random_uuid()), p_course->>'title', coalesce(p_course->>'subject_id', ''), coalesce(p_course->>'grade', ''),
            coalesce(p_course->>'description', ''), coalesce(p_course->>'color', '#1f3f99'), coalesce((p_course->>'published')::boolean, false),
            coalesce((p_course->>'position')::int, 0))
    returning id into v_id;
  else
    update courses set title = p_course->>'title', subject_id = coalesce(p_course->>'subject_id', ''), grade = coalesce(p_course->>'grade', ''),
      description = coalesce(p_course->>'description', ''), color = coalesce(p_course->>'color', '#1f3f99'),
      published = coalesce((p_course->>'published')::boolean, false), position = coalesce((p_course->>'position')::int, 0)
    where id = v_id;
  end if;
  for x in select * from jsonb_array_elements(coalesce(p_lessons, '[]')) loop
    i := i + 1;
    insert into lessons (id, course_id, position, title, body, video_url, resources, lab_id, exam_id, minutes)
    values (coalesce(nullif(x->>'id', '')::uuid, gen_random_uuid()), v_id, i, x->>'title', coalesce(x->>'body', ''), coalesce(x->>'video_url', ''),
            coalesce(x->>'resources', ''), coalesce(x->>'lab_id', ''), nullif(x->>'exam_id', '')::uuid, coalesce((x->>'minutes')::int, 10))
    on conflict (id) do update set position = excluded.position, title = excluded.title, body = excluded.body, video_url = excluded.video_url,
      resources = excluded.resources, lab_id = excluded.lab_id, exam_id = excluded.exam_id, minutes = excluded.minutes
    returning id into v_item;
    keep := keep || v_item;
  end loop;
  delete from lessons where course_id = v_id and not (id = any(keep));
  keep := '{}'; i := 0;
  for x in select * from jsonb_array_elements(coalesce(p_assignments, '[]')) loop
    i := i + 1;
    insert into assignments (id, course_id, position, title, instructions, due_date, points, published)
    values (coalesce(nullif(x->>'id', '')::uuid, gen_random_uuid()), v_id, i, x->>'title', coalesce(x->>'instructions', ''),
            nullif(x->>'due_date', '')::date, coalesce((x->>'points')::int, 10), coalesce((x->>'published')::boolean, true))
    on conflict (id) do update set position = excluded.position, title = excluded.title, instructions = excluded.instructions,
      due_date = excluded.due_date, points = excluded.points, published = excluded.published
    returning id into v_item;
    keep := keep || v_item;
  end loop;
  delete from assignments where course_id = v_id and not (id = any(keep));
  return v_id;
end $$;

create or replace function public.class_people(p_class uuid) returns table (user_id uuid, full_name text, username text, grade text, role text, joined_at timestamptz)
language sql stable security definer set search_path = public as $$
  select m.user_id, p.full_name, case when is_staff() or owns_class(p_class) then p.username else '' end, p.grade, m.role, m.joined_at
  from class_members m join profiles p on p.id = m.user_id
  where m.class_id = p_class and (is_staff() or is_class_member(p_class))
  order by m.role desc, p.full_name
$$;

create or replace function public.class_leaderboard(p_class uuid)
returns table (user_id uuid, full_name text, labs int, exams int, certificates int, lessons int, points int)
language sql stable security definer set search_path = public as $$
  with allowed as (
    select 1 from classes c
    where c.id = p_class and (is_staff() or owns_class(p_class) or (is_class_member(p_class) and c.leaderboard))
  ), kids as (
    select m.user_id, p.full_name from class_members m join profiles p on p.id = m.user_id
    where m.class_id = p_class and m.role = 'student' and exists (select 1 from allowed)
  ), s as (
    select k.user_id, k.full_name,
      (select count(*) from lab_progress lp where lp.user_id = k.user_id and lp.completed)::int as labs,
      (select count(distinct a.exam_id) from attempts a where a.user_id = k.user_id and a.passed)::int as exams,
      (select count(*) from certificates ce where ce.user_id = k.user_id)::int as certificates,
      (select count(*) from lesson_progress l where l.user_id = k.user_id)::int as lessons
    from kids k
  )
  select user_id, full_name, labs, exams, certificates, lessons,
         labs * 10 + exams * 20 + certificates * 30 + lessons * 5 as points
  from s order by points desc, full_name
$$;

create or replace function public.reset_class_code(p_class uuid) returns text
language plpgsql security definer set search_path = public as $$
declare c text;
begin
  if not (is_staff() or (is_educator() and owns_class(p_class))) then raise exception 'Teachers only'; end if;
  c := gen_class_code(); update classes set code = c where id = p_class; return c;
end $$;

create or replace function public.mark_submission(p_id uuid, p_score numeric, p_passed boolean, p_feedback text default '')
returns void language plpgsql security definer set search_path = public as $$
declare s challenge_submissions; ch challenges;
begin
  select * into s from challenge_submissions where id = p_id;
  if s.id is null then raise exception 'Submission not found'; end if;
  select * into ch from challenges where id = s.challenge_id;
  if not (is_staff() or (is_educator() and owns_class(ch.class_id))) then raise exception 'Only teachers can mark'; end if;
  update challenge_submissions set score = p_score, passed = p_passed, feedback = left(coalesce(p_feedback, ''), 2000) where id = p_id returning * into s;
  if p_passed and ch.badge <> '' then insert into badges (user_id, name, challenge_id, class_id) values (s.user_id, ch.badge, ch.id, ch.class_id) on conflict (user_id, challenge_id) do nothing; end if;
end $$;

create or replace function public.display_name(p_user uuid) returns text
language sql stable security definer set search_path = public as $$
  select case
    when p.id = auth.uid() or public.is_staff() or public.is_platform_admin() or not public.is_minor(p.id)
      or public.is_guardian_of(p.id) or public.teaches_student(p.id)
      or exists (select 1 from memberships a join memberships b on a.school_id = b.school_id
                 where a.user_id = auth.uid() and b.user_id = p.id and a.status = 'active' and b.status = 'active')
    then p.full_name
    else trim(split_part(trim(p.full_name), ' ', 1) ||
         case when split_part(trim(p.full_name), ' ', 2) <> '' then ' ' || left(split_part(trim(p.full_name), ' ', 2), 1) || '.' else '' end)
  end
  from profiles p where p.id = p_user
$$;

-- ---------- Schools that ask to join ----------
create table if not exists public.school_requests (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid references public.profiles on delete set null,
  school_name   text not null check (length(trim(school_name)) between 2 and 120),
  city          text not null default '' check (length(city) <= 80),
  region        text not null default '' check (length(region) <= 80),
  country       text not null default '' check (length(country) <= 60),
  students      int check (students is null or students between 0 and 100000),
  contact_name  text not null default '' check (length(contact_name) <= 80),
  contact_role  text not null default '' check (length(contact_role) <= 80),
  phone         text not null default '' check (length(phone) <= 40),
  email         text not null default '' check (length(email) <= 120),
  message       text not null default '' check (length(message) <= 2000),
  status        text not null default 'new' check (status in ('new','contacted','approved','declined')),
  handled_by    uuid references public.profiles on delete set null,
  handled_at    timestamptz,
  created_at    timestamptz not null default now()
);
create index if not exists school_requests_status on public.school_requests (status, created_at desc);
alter table public.school_requests enable row level security;
drop policy if exists "school requests read" on public.school_requests;
create policy "school requests read" on public.school_requests for select using (user_id = auth.uid() or public.is_platform_admin());
drop policy if exists "school requests admin" on public.school_requests;
create policy "school requests admin" on public.school_requests for update using (public.is_platform_admin()) with check (public.is_platform_admin());
grant select, update on public.school_requests to authenticated;
grant all on public.school_requests to service_role;
revoke insert, delete on public.school_requests from anon, authenticated;   -- requests are made by the sign-up server
create or replace function public.audit_school_request() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status is distinct from old.status then
    new.handled_by := auth.uid(); new.handled_at := now();
    perform public.audit('school_request.' || new.status, 'school_request', new.id::text, jsonb_build_object('name', new.school_name), null);
  end if;
  return new;
end $$;
drop trigger if exists school_requests_audit on public.school_requests;
create trigger school_requests_audit before update of status on public.school_requests for each row execute function public.audit_school_request();

-- Each kind of sign-up can be switched off in Admin → Users
insert into public.app_settings (key, value) values ('educator_signup', '{"enabled": true}'), ('school_signup', '{"enabled": true}')
on conflict (key) do nothing;

-- ---------- Permissions ----------
grant execute on function public.is_educator(), public.owns_class(uuid), public.teaches_student(uuid), public.owns_exam(uuid), public.owns_course(uuid)
  to anon, authenticated, service_role;
revoke execute on function public.educator_no_school(), public.protect_independent(), public.audit_school_request(), public.profiles_role_sync(),
  public.guard_submission() from public, anon, authenticated;
notify pgrst, 'reload schema';

-- >>> 20261203120000_askolar_schools.sql
-- =====================================================================
-- Askolar schools: every school is its own private space. Safe to run again.
--
--  • Each person belongs to at most one school (profiles.school_id). Independent people belong to none.
--  • School teachers and school admins see only their own school's people, classes, courses, exams and results.
--    Before this, every teacher had a platform-wide view; that now belongs to the platform admin alone.
--  • A school admin (a teacher with the school_admin membership) customizes the school's public site
--    (askolar.com/<school>), its pages and notices, approves teachers and manages the school's people.
--  • The platform admin turns a school request into a school with one call (approve_school_request).
-- =====================================================================

-- ---------- Which school each person belongs to ----------
do $$
begin
  if not exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'profiles' and column_name = 'school_id') then
    alter table public.profiles add column school_id uuid references public.schools on delete set null;
    -- one time only: everyone who was in the one school so far stays in it
    update public.profiles p set school_id = public.default_school()
     where not p.independent and (p.role in ('student','teacher','admin')
        or (p.role = 'pending' and not exists (select 1 from public.school_requests r where r.user_id = p.id)));
  end if;
end $$;
create index if not exists profiles_school on public.profiles (school_id, role);

-- ---------- Helpers (all read the caller's own profile) ----------
create or replace function public.my_school() returns uuid
language sql stable security definer set search_path = public as $$
  select school_id from profiles where id = auth.uid()
$$;
create or replace function public.is_teacher_role() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select role in ('teacher','admin','educator') from profiles where id = auth.uid()), false)
$$;
-- staff of this school: its teachers and admins, and the platform admin
create or replace function public.staff_in(p_school uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select public.is_admin() or (p_school is not null and exists (
    select 1 from profiles where id = auth.uid() and role in ('teacher','admin') and school_id = p_school))
$$;
-- the school's own admins (and the platform admin)
create or replace function public.school_admin_of(p_school uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select public.is_platform_admin() or (p_school is not null and public.my_school() = p_school
    and public.has_school_role(p_school, array['school_admin']))
$$;
-- the student is in one of this teacher's classes (only for people who teach)
create or replace function public.teaches_student(p_user uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and public.is_teacher_role() and exists (
    select 1 from class_members m join classes c on c.id = m.class_id
    where m.user_id = p_user and m.role = 'student' and c.owner_id = auth.uid())
$$;
-- a teacher may see this person: same school, or a student in one of their classes
create or replace function public.staff_sees_user(p_user uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select public.is_admin() or public.teaches_student(p_user) or exists (
    select 1 from profiles me join profiles t on t.school_id = me.school_id
    where me.id = auth.uid() and me.role in ('teacher','admin') and me.school_id is not null and t.id = p_user)
$$;
create or replace function public.staff_of_class(p_class uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from classes c where c.id = p_class
    and (public.staff_in(c.school_id) or (c.owner_id = auth.uid() and public.is_teacher_role())))
$$;
create or replace function public.staff_of_course(p_course uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from courses c where c.id = p_course
    and (public.staff_in(c.school_id) or (c.created_by = auth.uid() and public.is_teacher_role())))
$$;
create or replace function public.staff_of_exam(p_exam uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from exams e where e.id = p_exam
    and (public.staff_in(e.school_id) or (e.created_by = auth.uid() and public.is_teacher_role())))
$$;
create or replace function public.staff_of_challenge(p_challenge uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from challenges c where c.id = p_challenge and public.staff_of_class(c.class_id))
$$;
create or replace function public.course_visible(p_course uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select public.staff_of_course(p_course) or exists (select 1 from courses c where c.id = p_course and c.published
    and (c.school_id is null or c.school_id = public.my_school()))
$$;

-- New school content belongs to the school of the person who makes it
alter table public.classes    alter column school_id set default public.my_school();
alter table public.courses    alter column school_id set default public.my_school();
alter table public.exams      alter column school_id set default public.my_school();
alter table public.news       alter column school_id set default public.my_school();
alter table public.challenges alter column school_id set default public.my_school();
alter table public.reports    alter column school_id set default public.my_school();

-- ---------- Memberships follow the profile's school ----------
create or replace function public.sync_role_memberships(p_user uuid) returns void
language plpgsql security definer set search_path = public as $$
declare r text; s uuid;
begin
  select role, school_id into r, s from profiles where id = p_user;
  delete from memberships where user_id = p_user and source = 'role';
  -- a person who left a school is no longer its admin
  delete from memberships where user_id = p_user and source = 'manual' and school_id is not null and school_id is distinct from s;
  if r is null or r = 'pending' then return; end if;
  insert into memberships (user_id, school_id, role, source, created_by)
  select p_user, x.school_id, x.role, 'role', null
  from (values
    ('admin',   null::uuid, 'platform_admin'),
    ('admin',   s,          'school_admin'),
    ('teacher', s,          'teacher'),
    ('student', s,          'student'),
    ('parent',  null::uuid, 'parent'),
    ('tutor',   null::uuid, 'tutor')
  ) as x(profile_role, school_id, role)
  where x.profile_role = r and (x.school_id is not null or x.role in ('platform_admin','parent','tutor'))
  on conflict do nothing;
end $$;
revoke execute on function public.sync_role_memberships(uuid) from public, anon, authenticated;
create or replace function public.profiles_role_sync() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' or new.role is distinct from old.role or new.independent is distinct from old.independent
     or new.school_id is distinct from old.school_id then
    perform public.sync_role_memberships(new.id);
  end if;
  return new;
end $$;
drop trigger if exists profiles_role_sync on public.profiles;
create trigger profiles_role_sync after insert or update of role, independent, school_id on public.profiles
  for each row execute function public.profiles_role_sync();
do $$ begin
  -- one time: sync everyone once school_id exists (only rows that are out of step)
  perform public.sync_role_memberships(p.id) from public.profiles p
   where p.role in ('teacher','student') and p.school_id is not null
     and not exists (select 1 from public.memberships m where m.user_id = p.id and m.school_id = p.school_id and m.source = 'role');
end $$;

-- Only the platform admin, the server or a database function may move someone between schools
-- (security invoker on purpose: current_user is the caller for a direct update, and the owner inside a function)
create or replace function public.protect_independent() returns trigger
language plpgsql security invoker set search_path = public as $$
begin
  if (new.independent is distinct from old.independent or new.school_id is distinct from old.school_id)
     and current_user in ('authenticated', 'anon') and not public.is_admin() then
    raise exception 'Only an admin can change this';
  end if;
  return new;
end $$;
drop trigger if exists profiles_protect_independent on public.profiles;
create trigger profiles_protect_independent before update on public.profiles for each row execute function public.protect_independent();

-- ---------- Every "teacher" rule is now limited to the teacher's own school ----------
drop policy if exists "profiles read" on public.profiles;
create policy "profiles read" on public.profiles for select using (id = auth.uid() or public.staff_sees_user(id));
drop policy if exists "profiles staff update" on public.profiles;
create policy "profiles staff update" on public.profiles for update
  using (public.is_admin() or (role = 'student' and public.staff_sees_user(id)))
  with check (public.is_admin() or (role = 'student' and public.staff_sees_user(id)));

drop policy if exists "ai usage read" on public.ai_usage;
create policy "ai usage read" on public.ai_usage for select using (user_id = auth.uid() or public.staff_sees_user(user_id));
drop policy if exists "attempts read" on public.attempts;
create policy "attempts read" on public.attempts for select using (user_id = auth.uid() or public.staff_of_exam(exam_id) or public.staff_sees_user(user_id));
drop policy if exists "badges read" on public.badges;
create policy "badges read" on public.badges for select using (user_id = auth.uid() or public.staff_sees_user(user_id));
drop policy if exists "badges staff" on public.badges;
create policy "badges staff" on public.badges for all using (public.staff_of_class(class_id)) with check (public.staff_of_class(class_id));
drop policy if exists "certificates read" on public.certificates;
create policy "certificates read" on public.certificates for select using (user_id = auth.uid() or public.staff_sees_user(user_id));
drop policy if exists "cv read" on public.cv_profiles;
create policy "cv read" on public.cv_profiles for select using (user_id = auth.uid() or public.staff_sees_user(user_id));
drop policy if exists "progress read" on public.lab_progress;
create policy "progress read" on public.lab_progress for select using (user_id = auth.uid() or public.staff_sees_user(user_id));
drop policy if exists "reports read" on public.lab_reports;
create policy "reports read" on public.lab_reports for select using (user_id = auth.uid() or public.staff_sees_user(user_id));
drop policy if exists "lesson progress read" on public.lesson_progress;
create policy "lesson progress read" on public.lesson_progress for select using (user_id = auth.uid() or public.staff_of_course(course_id) or public.staff_sees_user(user_id));
drop policy if exists "projects read" on public.projects;
create policy "projects read" on public.projects for select using (user_id = auth.uid() or public.staff_sees_user(user_id));
drop policy if exists "ratings read" on public.ratings;
create policy "ratings read" on public.ratings for select using (user_id = auth.uid() or public.staff_sees_user(user_id));

drop policy if exists "blog read" on public.blog_posts;
create policy "blog read" on public.blog_posts for select using (published or user_id = auth.uid() or public.staff_sees_user(user_id));
drop policy if exists "blog staff hide" on public.blog_posts;
create policy "blog staff hide" on public.blog_posts for update using (public.staff_sees_user(user_id));
drop policy if exists "blog staff delete" on public.blog_posts;
create policy "blog staff delete" on public.blog_posts for delete using (public.staff_sees_user(user_id));
drop policy if exists "blogc read" on public.blog_comments;
create policy "blogc read" on public.blog_comments for select
  using (exists (select 1 from blog_posts b where b.id = post_id and (b.published or b.user_id = auth.uid() or public.staff_sees_user(b.user_id))));
drop policy if exists "blogc del" on public.blog_comments;
create policy "blogc del" on public.blog_comments for delete using (user_id = auth.uid() or public.staff_sees_user(user_id));

drop policy if exists "classes read" on public.classes;
create policy "classes read" on public.classes for select using (public.staff_in(school_id) or public.is_class_member(id));
drop policy if exists "classes staff" on public.classes;
create policy "classes staff" on public.classes for all using (public.staff_in(school_id)) with check (public.staff_in(school_id));
drop policy if exists "members read" on public.class_members;
create policy "members read" on public.class_members for select using (public.staff_of_class(class_id) or user_id = auth.uid() or public.is_class_member(class_id));
drop policy if exists "members staff add" on public.class_members;
create policy "members staff add" on public.class_members for insert with check (public.staff_of_class(class_id));
drop policy if exists "members remove" on public.class_members;
create policy "members remove" on public.class_members for delete using (public.staff_of_class(class_id) or user_id = auth.uid());
drop policy if exists "posts read" on public.class_posts;
create policy "posts read" on public.class_posts for select using (public.staff_of_class(class_id) or public.is_class_member(class_id));
drop policy if exists "posts staff" on public.class_posts;
create policy "posts staff" on public.class_posts for all using (public.staff_of_class(class_id)) with check (public.staff_of_class(class_id));
drop policy if exists "comments read" on public.post_comments;
create policy "comments read" on public.post_comments for select
  using (exists (select 1 from class_posts p where p.id = post_id and (public.staff_of_class(p.class_id) or public.is_class_member(p.class_id))));
drop policy if exists "comments add" on public.post_comments;
create policy "comments add" on public.post_comments for insert
  with check (author_id = auth.uid() and exists (select 1 from class_posts p where p.id = post_id and (public.staff_of_class(p.class_id) or public.is_class_member(p.class_id))));
drop policy if exists "comments remove" on public.post_comments;
create policy "comments remove" on public.post_comments for delete
  using (author_id = auth.uid() or exists (select 1 from class_posts p where p.id = post_id and public.staff_of_class(p.class_id)));
drop policy if exists "likes read" on public.post_likes;
create policy "likes read" on public.post_likes for select
  using (exists (select 1 from class_posts p where p.id = post_id and (public.staff_of_class(p.class_id) or public.is_class_member(p.class_id))));
drop policy if exists "likes add" on public.post_likes;
create policy "likes add" on public.post_likes for insert
  with check (user_id = auth.uid() and exists (select 1 from class_posts p where p.id = post_id and (public.staff_of_class(p.class_id) or public.is_class_member(p.class_id))));

drop policy if exists "challenges read" on public.challenges;
create policy "challenges read" on public.challenges for select using (public.staff_of_class(class_id) or public.is_class_member(class_id));
drop policy if exists "challenges staff" on public.challenges;
create policy "challenges staff" on public.challenges for all using (public.staff_of_class(class_id)) with check (public.staff_of_class(class_id));
drop policy if exists "keys staff" on public.challenge_keys;
create policy "keys staff" on public.challenge_keys for all using (public.staff_of_challenge(challenge_id)) with check (public.staff_of_challenge(challenge_id));
drop policy if exists "subs read" on public.challenge_submissions;
create policy "subs read" on public.challenge_submissions for select using (user_id = auth.uid() or public.staff_of_challenge(challenge_id));
drop policy if exists "subs staff" on public.challenge_submissions;
create policy "subs staff" on public.challenge_submissions for update using (public.staff_of_challenge(challenge_id)) with check (public.staff_of_challenge(challenge_id));
drop policy if exists "subs staff delete" on public.challenge_submissions;
create policy "subs staff delete" on public.challenge_submissions for delete using (public.staff_of_challenge(challenge_id));

drop policy if exists "courses read" on public.courses;
create policy "courses read" on public.courses for select using (auth.uid() is not null and public.course_visible(id));
drop policy if exists "courses staff" on public.courses;
create policy "courses staff" on public.courses for all using (public.staff_in(school_id)) with check (public.staff_in(school_id));
drop policy if exists "lessons staff" on public.lessons;
create policy "lessons staff" on public.lessons for all using (public.staff_of_course(course_id)) with check (public.staff_of_course(course_id));
drop policy if exists "assignments read" on public.assignments;
create policy "assignments read" on public.assignments for select
  using ((published and auth.uid() is not null and public.course_visible(course_id)) or public.staff_of_course(course_id));
drop policy if exists "assignments staff" on public.assignments;
create policy "assignments staff" on public.assignments for all using (public.staff_of_course(course_id)) with check (public.staff_of_course(course_id));
drop policy if exists "submissions read" on public.submissions;
create policy "submissions read" on public.submissions for select
  using (user_id = auth.uid() or exists (select 1 from assignments a where a.id = assignment_id and public.staff_of_course(a.course_id)));
drop policy if exists "submissions grade" on public.submissions;
create policy "submissions grade" on public.submissions for update
  using (exists (select 1 from assignments a where a.id = assignment_id and public.staff_of_course(a.course_id)))
  with check (exists (select 1 from assignments a where a.id = assignment_id and public.staff_of_course(a.course_id)));

drop policy if exists "exams read" on public.exams;
create policy "exams read" on public.exams for select
  using ((published and auth.uid() is not null and (school_id is null or school_id = public.my_school())) or public.staff_of_exam(id));
drop policy if exists "exams staff" on public.exams;
create policy "exams staff" on public.exams for all using (public.staff_in(school_id)) with check (public.staff_in(school_id));
drop policy if exists "questions staff" on public.exam_questions;
create policy "questions staff" on public.exam_questions for all using (public.staff_of_exam(exam_id)) with check (public.staff_of_exam(exam_id));

drop policy if exists "news staff" on public.news;
create policy "news staff" on public.news for all using (public.staff_in(school_id)) with check (public.staff_in(school_id));

drop policy if exists "memberships read" on public.memberships;
create policy "memberships read" on public.memberships for select
  using (user_id = auth.uid() or public.school_admin_of(school_id) or public.is_platform_admin());

-- ---------- Functions: the same rule (small, exact edits, checked one by one) ----------
create or replace function public._askolar_patch(p_fn regprocedure, p_pairs text[]) returns void
language plpgsql as $$
declare def text := pg_get_functiondef(p_fn); i int;
begin
  for i in 1 .. array_length(p_pairs, 1) / 2 loop
    if position(p_pairs[2*i] in def) > 0 and position(p_pairs[2*i-1] in def) = 0 then continue; end if;   -- already done
    if position(p_pairs[2*i-1] in def) = 0 then raise exception 'Cannot patch %: text not found: %', p_fn, p_pairs[2*i-1]; end if;
    def := replace(def, p_pairs[2*i-1], p_pairs[2*i]);
  end loop;
  execute def;
end $$;
select public._askolar_patch('public.blog_get(uuid)', array['or is_staff())', 'or staff_sees_user(b.user_id))']);
select public._askolar_patch('public.blog_list(text)', array['or is_staff())', 'or staff_sees_user(b.user_id))']);
select public._askolar_patch('public.certificate_status(uuid)', array['not is_staff())', 'not staff_sees_user(uid))']);
select public._askolar_patch('public.class_leaderboard(uuid)', array['is_staff() or owns_class(p_class) or', 'staff_of_class(p_class) or']);
select public._askolar_patch('public.class_people(uuid)', array['case when is_staff() or owns_class(p_class) then', 'case when staff_of_class(p_class) then',
  '(is_staff() or is_class_member(p_class))', '(staff_of_class(p_class) or is_class_member(p_class))']);
select public._askolar_patch('public.display_name(uuid)', array['public.is_staff() or', 'public.staff_sees_user(p.id) or']);
select public._askolar_patch('public.guard_submission()', array[
  'public.is_staff() or (public.is_educator() and exists (select 1 from assignments a where a.id = new.assignment_id and public.owns_course(a.course_id)))',
  'exists (select 1 from assignments a where a.id = new.assignment_id and public.staff_of_course(a.course_id))']);
select public._askolar_patch('public.mark_submission(uuid,numeric,boolean,text)', array['(is_staff() or (is_educator() and owns_class(ch.class_id)))', 'staff_of_class(ch.class_id)']);
select public._askolar_patch('public.public_cv(text)', array['or is_staff() then', 'or staff_sees_user(p.id) then', 'or p.id = auth.uid() or is_staff())', 'or p.id = auth.uid() or staff_sees_user(p.id))']);
select public._askolar_patch('public.public_project(uuid)', array['or is_staff())', 'or staff_sees_user(x.user_id))']);
select public._askolar_patch('public.public_report(uuid)', array['or is_staff())', 'or staff_sees_user(r.user_id))']);
select public._askolar_patch('public.rate(text,text,integer,text)', array['(published or is_staff())', 'course_visible(id)']);
select public._askolar_patch('public.rating_details(text,text)', array['where is_staff() and', 'where staff_sees_user(r.user_id) and']);
select public._askolar_patch('public.reset_class_code(uuid)', array['(is_staff() or (is_educator() and owns_class(p_class)))', 'staff_of_class(p_class)']);
select public._askolar_patch('public.set_age_band(uuid,text)', array['(public.is_staff() and target.role', '(public.staff_sees_user(target.id) and target.role']);
select public._askolar_patch('public.submit_challenge(uuid,text,uuid,text)', array['and not is_staff()', 'and not staff_of_class(ch.class_id)']);
select public._askolar_patch('public.submit_exam(uuid,jsonb,timestamptz)', array['if e.id is null or not e.published then',
  'if e.id is null or not e.published or not (e.school_id is null or e.school_id = my_school() or staff_of_exam(e.id)) then']);
select public._askolar_patch('public.get_exam_paper(uuid)', array['(not e.published and not is_staff() and e.created_by is distinct from auth.uid())',
  'not (staff_of_exam(e.id) or (e.published and (e.school_id is null or e.school_id = my_school())))']);
select public._askolar_patch('public.save_course(jsonb,jsonb,jsonb)', array['and not is_staff() and not owns_course(v_id) then', 'and not staff_of_course(v_id) then']);
select public._askolar_patch('public.save_exam(jsonb,jsonb)', array['if v_id is not null and not is_staff() and not owns_exam(v_id) then', 'if v_id is not null and not staff_of_exam(v_id) then']);
select public._askolar_patch('public.audit_profile_change()', array['public.default_school())', 'coalesce(new.school_id, old.school_id))']);
select public._askolar_patch('public.audit_content_removed()', array[', public.default_school());', ', (select school_id from profiles where id = owner));']);
drop function public._askolar_patch(regprocedure, text[]);

-- Joining a class: a school's class is only for that school's people
create or replace function public.join_class(p_code text) returns classes
language plpgsql security definer set search_path = public as $$
declare c classes; me profiles;
begin
  select * into me from profiles where id = auth.uid();
  if me.id is null then raise exception 'Please log in'; end if;
  if me.role = 'pending' then raise exception 'Your account is waiting for approval.'; end if;
  select * into c from classes where code = upper(trim(p_code)) and not archived;
  if c.id is null then raise exception 'No class has that code. Check it with your teacher.'; end if;
  if c.school_id is not null and c.school_id is distinct from me.school_id and not is_admin() then
    raise exception 'This class belongs to another school on Askolar. Ask your teacher.';
  end if;
  insert into class_members (class_id, user_id, role)
  values (c.id, me.id, case when c.school_id is not null and staff_in(c.school_id) then 'teacher' else 'student' end) on conflict do nothing;
  return c;
end $$;

-- ---------- What a school can customize ----------
alter table public.schools add column if not exists tagline  text not null default '' check (length(tagline) <= 160);
alter table public.schools add column if not exists color    text not null default '#7c3aed' check (color ~ '^#[0-9a-fA-F]{6}$');
alter table public.schools add column if not exists accent   text not null default '#f59e0b' check (accent ~ '^#[0-9a-fA-F]{6}$');
alter table public.schools add column if not exists cover    text not null default '' check (length(cover) <= 600000 and (cover = '' or cover ~ '^https://' or cover ~ '^data:image/(png|jpeg|webp);base64,'));
alter table public.schools add column if not exists country  text not null default 'Ethiopia' check (length(country) <= 60);
alter table public.schools add column if not exists email    text not null default '' check (length(email) <= 120);
alter table public.schools add column if not exists phone    text not null default '' check (length(phone) <= 40);
alter table public.schools add column if not exists address  text not null default '' check (length(address) <= 200);
alter table public.schools add column if not exists website  text not null default '' check (website = '' or (website ~ '^https://' and length(website) <= 200));
alter table public.schools add column if not exists listed   boolean not null default true;     -- shown in the list of schools
alter table public.schools add column if not exists home     jsonb not null default '{"stats": true, "news": true, "clubs": true, "join": true}'::jsonb;
alter table public.schools add column if not exists teacher_requests boolean not null default true;   -- teachers may ask to join without the code
grant select on public.schools to anon, authenticated;

drop policy if exists "schools admin update" on public.schools;
create policy "schools admin update" on public.schools for update using (public.school_admin_of(id)) with check (public.school_admin_of(id));
drop policy if exists "schools read" on public.schools;
create policy "schools read" on public.schools for select using (status = 'active' or public.school_admin_of(id));

-- A school's own pages (About, Admissions, Clubs ...), written in simple formatting
create table if not exists public.school_pages (
  id          uuid primary key default gen_random_uuid(),
  school_id   uuid not null references public.schools on delete cascade,
  slug        text not null check (slug ~ '^[a-z0-9][a-z0-9-]{0,38}[a-z0-9]$' and slug not in ('news','join','login')),
  title       text not null check (length(trim(title)) between 1 and 80),
  body        text not null default '' check (length(body) <= 20000),
  position    int not null default 0,
  published   boolean not null default false,
  in_nav      boolean not null default true,
  created_by  uuid references public.profiles on delete set null default auth.uid(),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  unique (school_id, slug)
);
drop trigger if exists school_pages_touch on public.school_pages;
create trigger school_pages_touch before update on public.school_pages for each row execute function public.touch_updated_at();
alter table public.school_pages enable row level security;
drop policy if exists "school pages read" on public.school_pages;
create policy "school pages read" on public.school_pages for select
  using ((published and exists (select 1 from schools s where s.id = school_id and s.status = 'active')) or public.school_admin_of(school_id));
drop policy if exists "school pages admin" on public.school_pages;
create policy "school pages admin" on public.school_pages for all using (public.school_admin_of(school_id)) with check (public.school_admin_of(school_id));
grant select on public.school_pages to anon, authenticated;
grant insert, update, delete on public.school_pages to authenticated;
grant all on public.school_pages to service_role;

-- The school's teacher code: only its admins can see it; the sign-up server checks it
create table if not exists public.school_secrets (
  school_id     uuid primary key references public.schools on delete cascade,
  teacher_code  text not null unique check (teacher_code ~ '^[A-Z0-9]{6,12}$'),
  updated_at    timestamptz not null default now()
);
alter table public.school_secrets enable row level security;
drop policy if exists "school secrets admin read" on public.school_secrets;
create policy "school secrets admin read" on public.school_secrets for select using (public.school_admin_of(school_id));
revoke all on public.school_secrets from anon, authenticated;
grant select on public.school_secrets to authenticated;
grant all on public.school_secrets to service_role;
create or replace function public.gen_teacher_code() returns text
language plpgsql set search_path = public as $$
declare chars text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'; c text; i int;
begin
  loop
    c := 'T'; for i in 1..7 loop c := c || substr(chars, 1 + floor(random() * length(chars))::int, 1); end loop;
    exit when not exists (select 1 from school_secrets where teacher_code = c);
  end loop;
  return c;
end $$;
create or replace function public.school_new_secret() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into school_secrets (school_id, teacher_code) values (new.id, gen_teacher_code()) on conflict do nothing;
  return new;
end $$;
drop trigger if exists schools_secret on public.schools;
create trigger schools_secret after insert on public.schools for each row execute function public.school_new_secret();
-- schools that existed before (school 1 keeps the teacher code it already used, if it has one)
insert into public.school_secrets (school_id, teacher_code)
select s.id, case when s.id = public.default_school()
    and upper(coalesce((select value->>'code' from app_settings where key = 'teacher_code'), '')) ~ '^[A-Z0-9]{6,12}$'
    and not exists (select 1 from school_secrets x where x.teacher_code = upper((select value->>'code' from app_settings where key = 'teacher_code')))
  then upper((select value->>'code' from app_settings where key = 'teacher_code')) else public.gen_teacher_code() end
from public.schools s where not exists (select 1 from public.school_secrets x where x.school_id = s.id);

create or replace function public.reset_teacher_code(p_school uuid) returns text
language plpgsql security definer set search_path = public as $$
declare c text;
begin
  if not school_admin_of(p_school) then raise exception 'Only the school''s admins can do this'; end if;
  c := gen_teacher_code();
  insert into school_secrets (school_id, teacher_code) values (p_school, c)
  on conflict (school_id) do update set teacher_code = excluded.teacher_code, updated_at = now();
  perform audit('school.teacher_code', 'school', p_school::text, '{}'::jsonb, p_school);
  return c;
end $$;

-- Numbers shown on a school's public site (counts only, never names)
create or replace function public.school_stats(p_school uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when exists (select 1 from schools where id = p_school and (status = 'active' or school_admin_of(p_school))) then jsonb_build_object(
    'students', (select count(*) from profiles where school_id = p_school and role = 'student'),
    'teachers', (select count(*) from profiles where school_id = p_school and role in ('teacher','admin')),
    'classes',  (select count(*) from classes where school_id = p_school and not archived),
    'courses',  (select count(*) from courses where school_id = p_school and published)) end
$$;

-- ---------- A school admin manages the school's people ----------
--   approve  a teacher who asked to join  → teacher        decline  → no longer waiting for this school
--   admin    a teacher becomes a school admin             unadmin  → back to teacher (a school keeps at least one admin)
--   remove   the person leaves the school (their classes pass to the admin; a student leaves the school's classes)
create or replace function public.set_school_member(p_user uuid, p_action text) returns void
language plpgsql security definer set search_path = public as $$
declare t profiles; s uuid;
begin
  select * into t from profiles where id = p_user;
  if t.id is null then raise exception 'User not found'; end if;
  s := t.school_id;
  if s is null or not school_admin_of(s) then raise exception 'Only the school''s admins can do this'; end if;
  if t.role = 'admin' and not is_platform_admin() then raise exception 'This account is managed by the Askolar team'; end if;
  perform set_config('brana.role_ok', '1', true);
  if p_action = 'approve' then
    if t.role <> 'pending' then raise exception 'This person is not waiting for approval'; end if;
    update profiles set role = 'teacher', independent = false where id = p_user;
  elsif p_action = 'decline' then
    if t.role <> 'pending' then raise exception 'This person is not waiting for approval'; end if;
    update profiles set school_id = null where id = p_user;
  elsif p_action = 'admin' then
    if t.role <> 'teacher' then raise exception 'Only a teacher of the school can be a school admin'; end if;
    insert into memberships (user_id, school_id, role, source, status) values (p_user, s, 'school_admin', 'manual', 'active')
    on conflict (user_id, coalesce(school_id, '00000000-0000-0000-0000-000000000000'::uuid), role) do update set status = 'active', source = 'manual';
  elsif p_action = 'unadmin' then
    if (select count(*) from memberships m join profiles p on p.id = m.user_id
         where m.school_id = s and m.role = 'school_admin' and m.status = 'active' and p.school_id = s and m.user_id <> p_user) = 0 then
      raise exception 'A school needs at least one admin. Make someone else an admin first.';
    end if;
    delete from memberships where user_id = p_user and school_id = s and role = 'school_admin' and source = 'manual';
  elsif p_action = 'remove' then
    if p_user = auth.uid() then raise exception 'You cannot remove yourself'; end if;
    update classes set owner_id = auth.uid() where owner_id = p_user and school_id = s;
    delete from class_members m using classes c where c.id = m.class_id and c.school_id = s and m.user_id = p_user;
    delete from memberships where user_id = p_user and school_id = s;
    update profiles set school_id = null, independent = (t.role = 'student'),
      role = case when t.role = 'student' then 'student' else 'pending' end where id = p_user;
  else raise exception 'Unknown action';
  end if;
  perform audit('school.member.' || p_action, 'profile', p_user::text, jsonb_build_object('username', t.username), s);
end $$;

-- ---------- The platform admin turns a school request into a school ----------
alter table public.school_requests add column if not exists school_id uuid references public.schools on delete set null;
create or replace function public.approve_school_request(p_request uuid, p_slug text, p_name text default null) returns uuid
language plpgsql security definer set search_path = public as $$
declare r school_requests; sid uuid; sl text := lower(trim(p_slug));
begin
  if not is_platform_admin() then raise exception 'Only the Askolar team can approve schools'; end if;
  select * into r from school_requests where id = p_request;
  if r.id is null then raise exception 'Request not found'; end if;
  if r.school_id is not null then return r.school_id; end if;
  if sl !~ '^[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$' then raise exception 'The address may use small letters, numbers and dashes (3 to 50).'; end if;
  if exists (select 1 from schools where slug = sl) then raise exception 'Another school already uses that address'; end if;
  insert into schools (slug, name, city, region, country, email, phone, status)
  values (sl, coalesce(nullif(trim(p_name), ''), r.school_name), r.city, r.region, coalesce(nullif(r.country, ''), 'Ethiopia'), r.email, r.phone, 'active')
  returning id into sid;
  if r.user_id is not null then
    perform set_config('brana.role_ok', '1', true);
    update profiles set role = 'teacher', school_id = sid, independent = false where id = r.user_id;
    insert into memberships (user_id, school_id, role, source, status) values (r.user_id, sid, 'school_admin', 'manual', 'active')
    on conflict (user_id, coalesce(school_id, '00000000-0000-0000-0000-000000000000'::uuid), role) do update set status = 'active';
    perform notify(r.user_id, 'school.ready', 'Your school is ready on Askolar', 'Open My school to set up your school''s site, pages and teachers.', '#my/school');
  end if;
  update school_requests set status = 'approved', school_id = sid where id = r.id;
  perform audit('school.create', 'school', sid::text, jsonb_build_object('name', r.school_name, 'slug', sl), sid);
  return sid;
end $$;

-- ---------- Signing up with a code: the class or the teacher code decides the school ----------
create or replace function public.finish_signup(p_code text) returns text
language plpgsql security definer set search_path = public as $$
declare me profiles; c classes; tcode text; sid uuid;
begin
  select * into me from profiles where id = auth.uid();
  if me.id is null then raise exception 'Log in first'; end if;
  if me.role <> 'pending' then return me.role; end if;
  select * into c from classes where upper(code) = upper(trim(p_code)) and not archived;
  if c.id is not null then
    perform set_config('brana.role_ok', '1', true);
    update profiles set role = 'student', school_id = c.school_id, independent = (c.school_id is null) where id = me.id;
    insert into class_members (class_id, user_id, role) values (c.id, me.id, 'student') on conflict do nothing;
    return 'student';
  end if;
  select school_id into sid from school_secrets where teacher_code = upper(trim(p_code));
  if sid is null then
    select value->>'code' into tcode from app_settings where key = 'teacher_code' and coalesce((value->>'enabled')::boolean, true);
    if coalesce(tcode, '') <> '' and upper(trim(p_code)) = upper(tcode) then sid := default_school(); end if;
  end if;
  if sid is not null then
    perform set_config('brana.role_ok', '1', true);
    update profiles set role = 'teacher', school_id = sid, independent = false where id = me.id;
    return 'teacher';
  end if;
  raise exception 'That code is not right. Ask your teacher for your class code.';
end $$;

-- ---------- Permissions ----------
grant execute on function public.my_school(), public.is_teacher_role(), public.staff_in(uuid), public.school_admin_of(uuid), public.staff_sees_user(uuid),
  public.staff_of_class(uuid), public.staff_of_course(uuid), public.staff_of_exam(uuid), public.staff_of_challenge(uuid), public.course_visible(uuid),
  public.school_stats(uuid) to anon, authenticated, service_role;
grant execute on function public.reset_teacher_code(uuid), public.set_school_member(uuid, text), public.approve_school_request(uuid, text, text) to authenticated, service_role;
revoke execute on function public.reset_teacher_code(uuid), public.set_school_member(uuid, text), public.approve_school_request(uuid, text, text) from anon, public;
revoke execute on function public.school_new_secret(), public.gen_teacher_code() from public, anon, authenticated;
notify pgrst, 'reload schema';

-- >>> 20261203130000_askolar_tutors.sql
-- =====================================================================
-- Askolar Tutors: tutors offer lessons, families find them and ask for a session. Safe to run again.
--
--  • A tutor (profiles.role = 'tutor') writes a profile and accepts the tutor agreement, then sends it for
--    checking. The Askolar team checks the tutor's Fayda ID in person and one reference, and only then lists
--    the profile. Askolar never stores ID numbers: only that the check was done, when and by whom.
--  • Students may ask for online sessions; in-person sessions must be asked for by a parent account.
--    A request names an area (town, sub-city), never a home address.
--  • Tutor and family write to each other only after the tutor accepts. The Askolar team can read these
--    messages to keep children safe, and both sides are told so.
--  • No payments: a tutor may write their price as information only.
-- =====================================================================

create or replace function public.is_tutor() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select role = 'tutor' from profiles where id = auth.uid()), false)
$$;
create or replace function public.my_role() returns text
language sql stable security definer set search_path = public as $$
  select role from profiles where id = auth.uid()
$$;

-- ---------- Tutor profiles ----------
create table if not exists public.tutor_profiles (
  user_id            uuid primary key references public.profiles on delete cascade,
  headline           text not null default '' check (length(headline) <= 120),
  bio                text not null default '' check (length(bio) <= 4000),
  photo              text not null default '' check (length(photo) <= 300000 and (photo = '' or photo ~ '^https://' or photo ~ '^data:image/(png|jpeg|webp);base64,')),
  subjects           text[] not null default '{}' check (cardinality(subjects) <= 12),
  grades             text[] not null default '{}' check (cardinality(grades) <= 16),
  languages          text[] not null default '{}' check (cardinality(languages) <= 8),
  online             boolean not null default true,
  in_person          boolean not null default false,
  areas              text not null default '' check (length(areas) <= 200),        -- towns or sub-cities, never a home address
  rate_note          text not null default '' check (length(rate_note) <= 80),     -- information only: Askolar takes no payments
  availability       jsonb not null default '{}'::jsonb,                            -- {"mon": ["morning","evening"], ...}
  color              text not null default '#059669' check (color ~ '^#[0-9a-fA-F]{6}$'),
  listed             boolean not null default true,                                  -- the tutor can hide their profile
  status             text not null default 'draft' check (status in ('draft','submitted','approved','rejected','suspended')),
  agreed_at          timestamptz,
  agreement_version  int,
  id_checked         boolean not null default false,
  reference_checked  boolean not null default false,
  review_note        text not null default '' check (length(review_note) <= 1000),  -- from the Askolar team to the tutor
  reviewed_by        uuid references public.profiles on delete set null,
  reviewed_at        timestamptz,
  submitted_at       timestamptz,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now()
);
create index if not exists tutor_profiles_listed on public.tutor_profiles (status, listed);
drop trigger if exists tutor_profiles_touch on public.tutor_profiles;
create trigger tutor_profiles_touch before update on public.tutor_profiles for each row execute function public.touch_updated_at();
alter table public.tutor_profiles enable row level security;
drop policy if exists "tutor profiles read" on public.tutor_profiles;
create policy "tutor profiles read" on public.tutor_profiles for select
  using ((status = 'approved' and listed) or user_id = auth.uid() or public.is_platform_admin());
drop policy if exists "tutor profiles own" on public.tutor_profiles;
create policy "tutor profiles own" on public.tutor_profiles for insert with check (user_id = auth.uid() and public.is_tutor());
drop policy if exists "tutor profiles edit" on public.tutor_profiles;
create policy "tutor profiles edit" on public.tutor_profiles for update
  using ((user_id = auth.uid() and public.is_tutor()) or public.is_platform_admin())
  with check ((user_id = auth.uid() and public.is_tutor()) or public.is_platform_admin());
grant select on public.tutor_profiles to anon, authenticated;
grant insert, update on public.tutor_profiles to authenticated;
grant all on public.tutor_profiles to service_role;

-- What a tutor may change themself, and what only the Askolar team decides
create or replace function public.guard_tutor_profile() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    if not public.is_platform_admin() and coalesce(auth.jwt()->>'role', '') <> 'service_role' then
      new.status := 'draft'; new.id_checked := false; new.reference_checked := false; new.review_note := '';
      new.reviewed_by := null; new.reviewed_at := null; new.agreed_at := null; new.agreement_version := null; new.submitted_at := null;
    end if;
    return new;
  end if;
  if public.is_platform_admin() or coalesce(auth.jwt()->>'role', '') = 'service_role' or coalesce(current_setting('askolar.tutor_ok', true), '') = '1' then
    if new.status = 'approved' and old.status is distinct from 'approved' and not (new.id_checked and new.reference_checked) then
      raise exception 'Check the tutor''s ID and a reference before approving';
    end if;
    if new.status is distinct from old.status or new.review_note is distinct from old.review_note then
      new.reviewed_by := auth.uid(); new.reviewed_at := now();
    end if;
    return new;
  end if;
  -- the tutor: never the checks or the decision; may only withdraw a profile that is waiting
  new.id_checked := old.id_checked; new.reference_checked := old.reference_checked; new.review_note := old.review_note;
  new.reviewed_by := old.reviewed_by; new.reviewed_at := old.reviewed_at; new.agreed_at := old.agreed_at;
  new.agreement_version := old.agreement_version; new.submitted_at := old.submitted_at; new.user_id := old.user_id;
  if new.status is distinct from old.status and not (old.status = 'submitted' and new.status = 'draft') then
    raise exception 'Send your profile for checking with the "Send for checking" button';
  end if;
  return new;
end $$;
drop trigger if exists tutor_profiles_guard on public.tutor_profiles;
create trigger tutor_profiles_guard before insert or update on public.tutor_profiles for each row execute function public.guard_tutor_profile();

create or replace function public.tutor_profile_changed() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status is distinct from old.status and new.status in ('approved','rejected','suspended') then
    perform notify(new.user_id, 'tutor.' || new.status,
      case new.status when 'approved' then 'Your tutor profile is listed' when 'rejected' then 'Your tutor profile needs changes' else 'Your tutor profile is paused' end,
      coalesce(nullif(new.review_note, ''), case new.status when 'approved' then 'Families can now find you and ask for sessions.' else 'Open My tutoring to see what the Askolar team wrote.' end), '#my/tutors');
    perform audit('tutor.' || new.status, 'tutor', new.user_id::text, jsonb_build_object('username', (select username from profiles where id = new.user_id)), null);
  end if;
  return new;
end $$;
drop trigger if exists tutor_profiles_changed on public.tutor_profiles;
create trigger tutor_profiles_changed after update on public.tutor_profiles for each row execute function public.tutor_profile_changed();

-- The agreement texts (the platform admin edits them in Admin → Tutors). The first time only, Tutors also
-- leaves "coming soon" (if the admin had not changed that switch).
do $$
begin
  if not exists (select 1 from public.app_settings where key = 'tutors') then
    update public.app_settings set value = jsonb_set(value, '{tutors}', '"on"') where key = 'products' and value->>'tutors' = 'preview';
    insert into public.app_settings (key, value) values ('tutors', jsonb_build_object('version', 1, 'starter', true,
      'tutor_agreement', E'1. I am the person in this profile, and I show my Fayda ID to the Askolar team.\n2. I meet a child in person only when a parent has asked for the session, and a parent or another adult is at home or we meet in a public place.\n3. I never ask a student for their home address, photos or private phone number. Parents arrange in-person details.\n4. My messages are about learning. I am polite, patient and on time.\n5. I tell the Askolar team at once about anything that worries me.\n6. I understand that the Askolar team can read messages to keep children safe, and can pause my profile.',
      'family_rules', E'1. Students can ask for online sessions. In-person sessions are asked for by a parent.\n2. Write only your area (town or sub-city) here, never your home address. Agree on in-person details with the tutor by phone.\n3. For a session with a child, a parent or another adult is at home, or you meet in a public place.\n4. Tell the Askolar team at once about anything that worries you (use Report).\n5. The Askolar team can read messages to keep children safe.'));
  end if;
end $$;
insert into public.app_settings (key, value) values ('tutor_signup', '{"enabled": true}'), ('parent_signup', '{"enabled": true}') on conflict (key) do nothing;

create or replace function public.accept_tutor_agreement() returns timestamptz
language plpgsql security definer set search_path = public as $$
declare v int := coalesce((select (value->>'version')::int from app_settings where key = 'tutors'), 1);
begin
  if not is_tutor() then raise exception 'Only tutors accept the tutor agreement'; end if;
  insert into tutor_profiles (user_id) values (auth.uid()) on conflict do nothing;
  perform set_config('askolar.tutor_ok', '1', true);
  update tutor_profiles set agreed_at = now(), agreement_version = v where user_id = auth.uid();
  return now();
end $$;
create or replace function public.submit_tutor_profile() returns void
language plpgsql security definer set search_path = public as $$
declare t tutor_profiles;
begin
  if not is_tutor() then raise exception 'Only tutors can do this'; end if;
  select * into t from tutor_profiles where user_id = auth.uid();
  if t.user_id is null then raise exception 'Write your profile first'; end if;
  if t.status not in ('draft','rejected') then raise exception 'Your profile is already sent'; end if;
  if t.agreed_at is null then raise exception 'Accept the tutor agreement first'; end if;
  if length(trim(t.headline)) < 5 or cardinality(t.subjects) = 0 or length(trim(t.bio)) < 40 or not (t.online or t.in_person) then
    raise exception 'Add a headline, at least one subject, how you teach, and a few sentences about yourself (40 letters or more)';
  end if;
  perform set_config('askolar.tutor_ok', '1', true);
  update tutor_profiles set status = 'submitted', submitted_at = now() where user_id = auth.uid();
  perform notify(p.id, 'tutor.submitted', 'A tutor profile is waiting for checking', (select full_name from profiles where id = auth.uid()), '#my/admin/tutors')
    from profiles p where p.role = 'admin';
end $$;

-- ---------- Session requests ----------
create table if not exists public.tutor_requests (
  id             uuid primary key default gen_random_uuid(),
  tutor_id       uuid not null references public.profiles on delete cascade,
  requester_id   uuid not null references public.profiles on delete cascade,
  learner_name   text not null default '' check (length(learner_name) <= 40),   -- first name only
  learner_grade  text not null default '' check (length(learner_grade) <= 20),
  subject        text not null check (length(trim(subject)) between 2 and 60),
  mode           text not null check (mode in ('online','in_person')),
  area           text not null default '' check (length(area) <= 120),
  times          text not null default '' check (length(times) <= 300),
  message        text not null default '' check (length(message) <= 1000),
  status         text not null default 'requested' check (status in ('requested','accepted','declined','cancelled','completed')),
  tutor_note     text not null default '' check (length(tutor_note) <= 500),
  agreed_at      timestamptz not null,
  responded_at   timestamptz,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  check (tutor_id <> requester_id)
);
create index if not exists tutor_requests_tutor on public.tutor_requests (tutor_id, status, created_at desc);
create index if not exists tutor_requests_requester on public.tutor_requests (requester_id, created_at desc);
drop trigger if exists tutor_requests_touch on public.tutor_requests;
create trigger tutor_requests_touch before update on public.tutor_requests for each row execute function public.touch_updated_at();
alter table public.tutor_requests enable row level security;
drop policy if exists "tutor requests read" on public.tutor_requests;
create policy "tutor requests read" on public.tutor_requests for select
  using (tutor_id = auth.uid() or requester_id = auth.uid() or public.is_platform_admin());
revoke insert, update, delete on public.tutor_requests from anon, authenticated;   -- only through request_tutor and set_tutor_request
grant select on public.tutor_requests to authenticated;
grant all on public.tutor_requests to service_role;

create or replace function public.request_tutor(p_tutor uuid, p_subject text, p_mode text, p_area text default '', p_times text default '',
  p_message text default '', p_learner_name text default '', p_learner_grade text default '', p_agree boolean default false) returns uuid
language plpgsql security definer set search_path = public as $$
declare me profiles; t tutor_profiles; rid uuid;
begin
  select * into me from profiles where id = auth.uid();
  if me.id is null then raise exception 'Please log in'; end if;
  if me.role not in ('student','parent') then raise exception 'Only students and parents can ask a tutor for sessions'; end if;
  if not coalesce(p_agree, false) then raise exception 'Read and accept the safety rules first'; end if;
  select * into t from tutor_profiles where user_id = p_tutor and status = 'approved' and listed;
  if t.user_id is null or (select role from profiles where id = p_tutor) <> 'tutor' then raise exception 'This tutor is not available'; end if;
  if p_mode not in ('online','in_person') then raise exception 'Choose online or in person'; end if;
  if p_mode = 'in_person' and me.role <> 'parent' then raise exception 'In-person sessions are asked for by a parent. Ask a parent to make an Askolar account, or choose online.'; end if;
  if (p_mode = 'online' and not t.online) or (p_mode = 'in_person' and not t.in_person) then raise exception 'This tutor does not teach that way'; end if;
  if exists (select 1 from tutor_requests where tutor_id = p_tutor and requester_id = me.id and status in ('requested','accepted')) then
    raise exception 'You already have an open request with this tutor';
  end if;
  if (select count(*) from tutor_requests where requester_id = me.id and status = 'requested') >= 5 then
    raise exception 'You have 5 requests waiting for an answer. Wait for a tutor to reply first.';
  end if;
  insert into tutor_requests (tutor_id, requester_id, learner_name, learner_grade, subject, mode, area, times, message, agreed_at)
  values (p_tutor, me.id, left(trim(coalesce(p_learner_name, '')), 40), left(trim(coalesce(p_learner_grade, '')), 20), left(trim(p_subject), 60), p_mode,
          case when p_mode = 'in_person' then left(trim(coalesce(p_area, '')), 120) else '' end,
          left(trim(coalesce(p_times, '')), 300), left(trim(coalesce(p_message, '')), 1000), now())
  returning id into rid;
  perform notify(p_tutor, 'tutor.request', 'New session request: ' || left(trim(p_subject), 60), display_name(me.id) || case when p_mode = 'online' then ' · online' else ' · in person' end, '#my/tutors/requests');
  return rid;
end $$;

-- The tutor accepts, declines or completes; the family cancels
create or replace function public.set_tutor_request(p_id uuid, p_status text, p_note text default '') returns void
language plpgsql security definer set search_path = public as $$
declare r tutor_requests; other uuid; ok boolean := false;
begin
  select * into r from tutor_requests where id = p_id;
  if r.id is null or auth.uid() not in (r.tutor_id, r.requester_id) then raise exception 'Request not found'; end if;
  if auth.uid() = r.tutor_id then
    ok := (r.status = 'requested' and p_status in ('accepted','declined')) or (r.status = 'accepted' and p_status in ('completed','cancelled'));
    other := r.requester_id;
  else
    ok := r.status in ('requested','accepted') and p_status = 'cancelled';
    other := r.tutor_id;
  end if;
  if not ok then raise exception 'That change is not possible now'; end if;
  update tutor_requests set status = p_status, responded_at = coalesce(responded_at, now()),
    tutor_note = case when auth.uid() = r.tutor_id and p_note is not null and p_note <> '' then left(trim(p_note), 500) else tutor_note end
  where id = p_id;
  perform notify(other, 'tutor.request.' || p_status,
    case p_status when 'accepted' then 'Your tutor request was accepted' when 'declined' then 'Your tutor request was declined'
      when 'completed' then 'Sessions marked as finished: you can write a review' else 'A tutor request was cancelled' end,
    r.subject, case when other = r.tutor_id then '#my/tutors/requests' else '#my/tutors/mine' end);
end $$;

-- ---------- Messages between a tutor and a family (after the tutor accepts) ----------
create table if not exists public.tutor_messages (
  id          uuid primary key default gen_random_uuid(),
  request_id  uuid not null references public.tutor_requests on delete cascade,
  sender_id   uuid references public.profiles on delete set null default auth.uid(),
  body        text not null check (length(trim(body)) between 1 and 2000),
  created_at  timestamptz not null default now()
);
create index if not exists tutor_messages_request on public.tutor_messages (request_id, created_at);
alter table public.tutor_messages enable row level security;
create or replace function public.in_tutor_request(p_request uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from tutor_requests where id = p_request and auth.uid() in (tutor_id, requester_id))
$$;
drop policy if exists "tutor messages read" on public.tutor_messages;
create policy "tutor messages read" on public.tutor_messages for select using (public.in_tutor_request(request_id) or public.is_platform_admin());
drop policy if exists "tutor messages send" on public.tutor_messages;
create policy "tutor messages send" on public.tutor_messages for insert
  with check (sender_id = auth.uid() and exists (select 1 from tutor_requests r where r.id = request_id and auth.uid() in (r.tutor_id, r.requester_id) and r.status in ('accepted','completed')));
grant select, insert on public.tutor_messages to authenticated;
grant all on public.tutor_messages to service_role;
create or replace function public.tutor_message_sent() returns trigger
language plpgsql security definer set search_path = public as $$
declare r tutor_requests;
begin
  if (select count(*) from tutor_messages where sender_id = new.sender_id and created_at > now() - interval '10 minutes') > 30 then
    raise exception 'You are sending messages very fast. Please wait a few minutes.';
  end if;
  select * into r from tutor_requests where id = new.request_id;
  perform notify(case when new.sender_id = r.tutor_id then r.requester_id else r.tutor_id end, 'tutor.message', 'New message: ' || r.subject,
    left(new.body, 140), case when new.sender_id = r.tutor_id then '#my/tutors/mine' else '#my/tutors/requests' end);
  return new;
end $$;
drop trigger if exists tutor_messages_sent on public.tutor_messages;
create trigger tutor_messages_sent before insert on public.tutor_messages for each row execute function public.tutor_message_sent();

-- ---------- Reviews (after the sessions are finished) ----------
create table if not exists public.tutor_reviews (
  request_id  uuid primary key references public.tutor_requests on delete cascade,
  tutor_id    uuid not null references public.profiles on delete cascade,
  author_id   uuid not null references public.profiles on delete cascade default auth.uid(),
  stars       int not null check (stars between 1 and 5),
  comment     text not null default '' check (length(comment) <= 1000),
  created_at  timestamptz not null default now()
);
create index if not exists tutor_reviews_tutor on public.tutor_reviews (tutor_id, created_at desc);
alter table public.tutor_reviews enable row level security;
drop policy if exists "tutor reviews read" on public.tutor_reviews;
create policy "tutor reviews read" on public.tutor_reviews for select using (author_id = auth.uid() or tutor_id = auth.uid() or public.is_platform_admin());
drop policy if exists "tutor reviews write" on public.tutor_reviews;
create policy "tutor reviews write" on public.tutor_reviews for insert
  with check (author_id = auth.uid() and exists (select 1 from tutor_requests r where r.id = request_id and r.requester_id = auth.uid() and r.tutor_id = tutor_reviews.tutor_id and r.status = 'completed'));
drop policy if exists "tutor reviews remove" on public.tutor_reviews;
create policy "tutor reviews remove" on public.tutor_reviews for delete using (author_id = auth.uid() or public.is_platform_admin());
grant select, insert, delete on public.tutor_reviews to authenticated;
grant all on public.tutor_reviews to service_role;

-- ---------- Public reading: listed tutors, their numbers and their reviews (children's names shortened) ----------
create or replace function public.tutor_card(t tutor_profiles) returns jsonb
language sql stable security definer set search_path = public as $$
  select to_jsonb(t) - 'id_checked' - 'reference_checked' - 'review_note' - 'reviewed_by' - 'reviewed_at' - 'agreed_at' - 'agreement_version' - 'submitted_at'
    || jsonb_build_object('full_name', p.full_name, 'username', p.username, 'verified', t.id_checked and t.reference_checked,
       'stars', (select round(avg(stars)::numeric, 1) from tutor_reviews where tutor_id = t.user_id), 'reviews', (select count(*) from tutor_reviews where tutor_id = t.user_id),
       'sessions', (select count(*) from tutor_requests where tutor_id = t.user_id and status in ('accepted','completed')))
  from profiles p where p.id = t.user_id
$$;
create or replace function public.tutor_directory() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(tutor_card(t) order by t.reviewed_at desc nulls last), '[]'::jsonb)
  from tutor_profiles t join profiles p on p.id = t.user_id where t.status = 'approved' and t.listed and p.role = 'tutor'
$$;
create or replace function public.tutor_page(p_username text) returns jsonb
language sql stable security definer set search_path = public as $$
  select tutor_card(t) || jsonb_build_object('review_list', coalesce((select jsonb_agg(jsonb_build_object('stars', r.stars, 'comment', r.comment, 'created_at', r.created_at, 'author', display_name(r.author_id)) order by r.created_at desc)
    from tutor_reviews r where r.tutor_id = t.user_id), '[]'::jsonb))
  from tutor_profiles t join profiles p on p.id = t.user_id
  where p.username = lower(trim(p_username)) and p.role = 'tutor'
    and ((t.status = 'approved' and t.listed) or t.user_id = auth.uid() or is_platform_admin())
$$;
-- Names in requests and messages: a tutor sees the family's display name (a child's name shortened)
create or replace function public.tutor_request_people(p_ids uuid[]) returns table (id uuid, name text, role text)
language sql stable security definer set search_path = public as $$
  select p.id, display_name(p.id), p.role from profiles p
  where p.id = any(p_ids) and (p.id = auth.uid() or is_platform_admin() or exists (
    select 1 from tutor_requests r where auth.uid() in (r.tutor_id, r.requester_id) and p.id in (r.tutor_id, r.requester_id)))
$$;

-- Reports can point at tutor profiles and messages
alter table public.reports drop constraint if exists reports_target_type_check;
alter table public.reports add constraint reports_target_type_check
  check (target_type in ('blog_post','blog_comment','class_post','post_comment','profile','lab_report','project','tutor_profile','tutor_message','tutor_request','other'));

-- ---------- Permissions ----------
grant execute on function public.is_tutor(), public.my_role(), public.in_tutor_request(uuid), public.tutor_directory(), public.tutor_page(text) to anon, authenticated, service_role;
grant execute on function public.accept_tutor_agreement(), public.submit_tutor_profile(), public.request_tutor(uuid, text, text, text, text, text, text, text, boolean),
  public.set_tutor_request(uuid, text, text), public.tutor_request_people(uuid[]) to authenticated, service_role;
revoke execute on function public.accept_tutor_agreement(), public.submit_tutor_profile(), public.request_tutor(uuid, text, text, text, text, text, text, text, boolean),
  public.set_tutor_request(uuid, text, text), public.tutor_request_people(uuid[]) from anon, public;
revoke execute on function public.tutor_card(tutor_profiles), public.guard_tutor_profile(), public.tutor_profile_changed(), public.tutor_message_sent() from public, anon, authenticated;
notify pgrst, 'reload schema';

-- >>> 20261206120000_askolar_school_admin.sql
-- =====================================================================
-- Askolar school administration. Safe to run again.
--
--  • Academic year: a school's terms (one is "current").
--  • Sections (homerooms such as 9A): each student is in at most one, with a homeroom teacher.
--  • Attendance: any teacher of the school takes it for a section and a day.
--  • Gradebook: a class's assessments (tests, assignments …) with weights; teachers enter scores.
--    Works for school classes and for independent teachers' classes.
--  • Report cards: per student and term, built from the gradebook and attendance, with comments.
--    Teachers write comments; the school's admins publish. Students and their linked parents see published ones.
--  • Families: a student (or their teacher) makes a family code; a parent enters it to link to the child.
--  • A school calendar (holidays, exams, events) shown on the school's site and in Academy.
-- =====================================================================

-- ---------- Terms ----------
create table if not exists public.school_terms (
  id          uuid primary key default gen_random_uuid(),
  school_id   uuid not null references public.schools on delete cascade,
  name        text not null check (length(trim(name)) between 1 and 60),
  starts_on   date not null,
  ends_on     date not null,
  is_current  boolean not null default false,
  created_at  timestamptz not null default now(),
  check (ends_on >= starts_on),
  unique (school_id, name)
);
create unique index if not exists school_terms_current on public.school_terms (school_id) where is_current;
create or replace function public.school_term_current() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.is_current then update school_terms set is_current = false where school_id = new.school_id and id <> new.id and is_current; end if;
  return new;
end $$;
drop trigger if exists school_terms_current_one on public.school_terms;
create trigger school_terms_current_one before insert or update of is_current on public.school_terms for each row execute function public.school_term_current();
alter table public.school_terms enable row level security;
drop policy if exists "terms read" on public.school_terms;
create policy "terms read" on public.school_terms for select using (school_id = public.my_school() or public.is_admin());
drop policy if exists "terms admin" on public.school_terms;
create policy "terms admin" on public.school_terms for all using (public.school_admin_of(school_id)) with check (public.school_admin_of(school_id));
grant select, insert, update, delete on public.school_terms to authenticated;
grant all on public.school_terms to service_role;

-- ---------- Sections (homerooms) ----------
create table if not exists public.school_sections (
  id                uuid primary key default gen_random_uuid(),
  school_id         uuid not null references public.schools on delete cascade,
  grade             text not null default '' check (length(grade) <= 20),
  name              text not null check (length(trim(name)) between 1 and 30),
  homeroom_teacher  uuid references public.profiles on delete set null,
  archived          boolean not null default false,
  created_at        timestamptz not null default now(),
  unique (school_id, name)
);
create or replace function public.section_school(p_section uuid) returns uuid
language sql stable security definer set search_path = public as $$
  select school_id from school_sections where id = p_section
$$;
create or replace function public.guard_section() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.homeroom_teacher is not null and not exists (select 1 from profiles where id = new.homeroom_teacher and school_id = new.school_id and role in ('teacher','admin')) then
    raise exception 'The homeroom teacher must be a teacher of this school';
  end if;
  return new;
end $$;
drop trigger if exists school_sections_guard on public.school_sections;
create trigger school_sections_guard before insert or update on public.school_sections for each row execute function public.guard_section();
alter table public.school_sections enable row level security;
drop policy if exists "sections read" on public.school_sections;
create policy "sections read" on public.school_sections for select using (school_id = public.my_school() or public.is_admin());
drop policy if exists "sections admin" on public.school_sections;
create policy "sections admin" on public.school_sections for all using (public.school_admin_of(school_id)) with check (public.school_admin_of(school_id));
grant select, insert, update, delete on public.school_sections to authenticated;
grant all on public.school_sections to service_role;

create table if not exists public.section_members (
  section_id  uuid not null references public.school_sections on delete cascade,
  user_id     uuid not null references public.profiles on delete cascade,
  added_at    timestamptz not null default now(),
  primary key (section_id, user_id),
  unique (user_id)                                   -- one homeroom per student
);
create or replace function public.guard_section_member() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from profiles p join school_sections s on s.id = new.section_id where p.id = new.user_id and p.role = 'student' and p.school_id = s.school_id) then
    raise exception 'Only students of this school can be in its sections';
  end if;
  return new;
end $$;
drop trigger if exists section_members_guard on public.section_members;
create trigger section_members_guard before insert or update on public.section_members for each row execute function public.guard_section_member();
alter table public.section_members enable row level security;
drop policy if exists "section members read" on public.section_members;
create policy "section members read" on public.section_members for select
  using (public.staff_in(public.section_school(section_id)) or user_id = auth.uid() or public.is_guardian_of(user_id));
drop policy if exists "section members admin" on public.section_members;
create policy "section members admin" on public.section_members for all
  using (public.school_admin_of(public.section_school(section_id))) with check (public.school_admin_of(public.section_school(section_id)));
grant select, insert, update, delete on public.section_members to authenticated;
grant all on public.section_members to service_role;

-- ---------- Attendance ----------
create table if not exists public.attendance (
  section_id  uuid not null references public.school_sections on delete cascade,
  user_id     uuid not null references public.profiles on delete cascade,
  day         date not null,
  status      text not null check (status in ('present','absent','late','excused')),
  note        text not null default '' check (length(note) <= 200),
  taken_by    uuid references public.profiles on delete set null default auth.uid(),
  taken_at    timestamptz not null default now(),
  primary key (section_id, user_id, day)
);
create index if not exists attendance_user on public.attendance (user_id, day);
alter table public.attendance enable row level security;
drop policy if exists "attendance read" on public.attendance;
create policy "attendance read" on public.attendance for select
  using (public.staff_in(public.section_school(section_id)) or user_id = auth.uid() or public.is_guardian_of(user_id));
revoke insert, update, delete on public.attendance from anon, authenticated;   -- through save_attendance
grant select on public.attendance to authenticated;
grant all on public.attendance to service_role;

create or replace function public.save_attendance(p_section uuid, p_day date, p_rows jsonb) returns int
language plpgsql security definer set search_path = public as $$
declare s school_sections; x jsonb; n int := 0;
begin
  select * into s from school_sections where id = p_section;
  if s.id is null or not staff_in(s.school_id) then raise exception 'Only teachers of this school can take attendance'; end if;
  if p_day > current_date then raise exception 'You cannot take attendance for a day in the future'; end if;
  if p_day < current_date - 60 then raise exception 'That day is too long ago to change'; end if;
  for x in select * from jsonb_array_elements(coalesce(p_rows, '[]'::jsonb)) loop
    if not exists (select 1 from section_members where section_id = p_section and user_id = (x->>'user_id')::uuid) then continue; end if;
    insert into attendance (section_id, user_id, day, status, note, taken_by, taken_at)
    values (p_section, (x->>'user_id')::uuid, p_day, coalesce(x->>'status', 'present'), left(coalesce(x->>'note', ''), 200), auth.uid(), now())
    on conflict (section_id, user_id, day) do update set status = excluded.status, note = excluded.note, taken_by = excluded.taken_by, taken_at = now();
    n := n + 1;
  end loop;
  return n;
end $$;

-- ---------- Gradebook ----------
create table if not exists public.assessments (
  id          uuid primary key default gen_random_uuid(),
  class_id    uuid not null references public.classes on delete cascade,
  term_id     uuid references public.school_terms on delete set null,
  title       text not null check (length(trim(title)) between 1 and 120),
  kind        text not null default 'test' check (kind in ('test','quiz','assignment','exam','project','lab','other')),
  max_points  numeric not null default 100 check (max_points > 0 and max_points <= 1000),
  weight      numeric not null default 10 check (weight >= 0 and weight <= 100),
  due_on      date,
  published   boolean not null default true,
  created_by  uuid references public.profiles on delete set null default auth.uid(),
  created_at  timestamptz not null default now()
);
create index if not exists assessments_class on public.assessments (class_id, term_id);
create or replace function public.assessment_class(p_assessment uuid) returns uuid
language sql stable security definer set search_path = public as $$
  select class_id from assessments where id = p_assessment
$$;
create or replace function public.guard_assessment() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.term_id is not null and not exists (select 1 from school_terms t join classes c on c.school_id = t.school_id where t.id = new.term_id and c.id = new.class_id) then
    raise exception 'That term belongs to another school';
  end if;
  return new;
end $$;
drop trigger if exists assessments_guard on public.assessments;
create trigger assessments_guard before insert or update on public.assessments for each row execute function public.guard_assessment();
alter table public.assessments enable row level security;
drop policy if exists "assessments read" on public.assessments;
create policy "assessments read" on public.assessments for select using (public.staff_of_class(class_id) or (published and public.is_class_member(class_id)));
drop policy if exists "assessments staff" on public.assessments;
create policy "assessments staff" on public.assessments for all using (public.staff_of_class(class_id)) with check (public.staff_of_class(class_id));
grant select, insert, update, delete on public.assessments to authenticated;
grant all on public.assessments to service_role;

create table if not exists public.assessment_scores (
  assessment_id  uuid not null references public.assessments on delete cascade,
  user_id        uuid not null references public.profiles on delete cascade,
  score          numeric check (score is null or score >= 0),
  comment        text not null default '' check (length(comment) <= 300),
  updated_by     uuid references public.profiles on delete set null default auth.uid(),
  updated_at     timestamptz not null default now(),
  primary key (assessment_id, user_id)
);
create or replace function public.guard_score() returns trigger
language plpgsql security definer set search_path = public as $$
declare a assessments;
begin
  select * into a from assessments where id = new.assessment_id;
  if new.score is not null and new.score > a.max_points then raise exception 'A score cannot be more than %', a.max_points; end if;
  if not exists (select 1 from class_members where class_id = a.class_id and user_id = new.user_id and role = 'student') then
    raise exception 'That student is not in this class';
  end if;
  new.updated_by := auth.uid(); new.updated_at := now();
  return new;
end $$;
drop trigger if exists assessment_scores_guard on public.assessment_scores;
create trigger assessment_scores_guard before insert or update on public.assessment_scores for each row execute function public.guard_score();
alter table public.assessment_scores enable row level security;
drop policy if exists "scores read" on public.assessment_scores;
create policy "scores read" on public.assessment_scores for select
  using (public.staff_of_class(public.assessment_class(assessment_id))
     or (user_id = auth.uid() and exists (select 1 from assessments a where a.id = assessment_id and a.published)));
drop policy if exists "scores staff" on public.assessment_scores;
create policy "scores staff" on public.assessment_scores for all
  using (public.staff_of_class(public.assessment_class(assessment_id))) with check (public.staff_of_class(public.assessment_class(assessment_id)));
grant select, insert, update, delete on public.assessment_scores to authenticated;
grant all on public.assessment_scores to service_role;

-- A student's percentage in a class (for a term, or all terms): weighted, over the marked assessments
create or replace function public.class_percent(p_class uuid, p_user uuid, p_term uuid default null) returns numeric
language sql stable security definer set search_path = public as $$
  select case when sum(a.weight) > 0 then round(100 * sum(a.weight * s.score / a.max_points) / sum(a.weight), 1) end
  from assessments a join assessment_scores s on s.assessment_id = a.id and s.user_id = p_user and s.score is not null
  where a.class_id = p_class and a.published and (p_term is null or a.term_id = p_term)
$$;

-- ---------- Report cards ----------
create table if not exists public.report_cards (
  id                 uuid primary key default gen_random_uuid(),
  school_id          uuid not null references public.schools on delete cascade,
  term_id            uuid not null references public.school_terms on delete cascade,
  user_id            uuid not null references public.profiles on delete cascade,
  homeroom_comment   text not null default '' check (length(homeroom_comment) <= 1000),
  principal_comment  text not null default '' check (length(principal_comment) <= 1000),
  published          boolean not null default false,
  published_at       timestamptz,
  updated_by         uuid references public.profiles on delete set null,
  updated_at         timestamptz not null default now(),
  unique (term_id, user_id)
);
create or replace function public.guard_report_card() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from school_terms where id = new.term_id and school_id = new.school_id) then raise exception 'That term belongs to another school'; end if;
  if not exists (select 1 from profiles where id = new.user_id and school_id = new.school_id and role = 'student') then raise exception 'That student is not in this school'; end if;
  if new.published is distinct from (case when tg_op = 'UPDATE' then old.published else false end)
     and not public.school_admin_of(new.school_id) and coalesce(auth.jwt()->>'role', '') <> 'service_role' then
    raise exception 'Only the school''s admins publish report cards';
  end if;
  if new.published and (tg_op = 'INSERT' or not old.published) then new.published_at := now(); end if;
  if new.principal_comment is distinct from (case when tg_op = 'UPDATE' then old.principal_comment else '' end) and not public.school_admin_of(new.school_id) then
    raise exception 'Only the school''s admins write the principal''s comment';
  end if;
  new.updated_by := auth.uid(); new.updated_at := now();
  return new;
end $$;
drop trigger if exists report_cards_guard on public.report_cards;
create trigger report_cards_guard before insert or update on public.report_cards for each row execute function public.guard_report_card();
create or replace function public.report_card_published() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.published and (tg_op = 'INSERT' or not old.published) then
    perform notify(new.user_id, 'report.published', 'Your report card is ready', (select name from school_terms where id = new.term_id), '#my/academy/reportcards');
    perform notify(g.guardian_id, 'report.published', 'A report card is ready', display_name(new.user_id) || ' · ' || (select name from school_terms where id = new.term_id), '#my/family')
      from guardianships g where g.student_id = new.user_id and g.status = 'active';
  end if;
  return new;
end $$;
drop trigger if exists report_cards_notify on public.report_cards;
create trigger report_cards_notify after insert or update of published on public.report_cards for each row execute function public.report_card_published();
alter table public.report_cards enable row level security;
drop policy if exists "report cards read" on public.report_cards;
create policy "report cards read" on public.report_cards for select
  using (public.staff_in(school_id) or (published and (user_id = auth.uid() or public.is_guardian_of(user_id))));
drop policy if exists "report cards staff" on public.report_cards;
create policy "report cards staff" on public.report_cards for all using (public.staff_in(school_id)) with check (public.staff_in(school_id));
grant select, insert, update, delete on public.report_cards to authenticated;
grant all on public.report_cards to service_role;

-- Everything on one report card (only for the school's staff, or the student and their parents once published)
create or replace function public.report_card(p_user uuid, p_term uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare t school_terms; rc report_cards; st profiles; sec text;
begin
  select * into t from school_terms where id = p_term;
  select * into st from profiles where id = p_user;
  if t.id is null or st.id is null or st.school_id is distinct from t.school_id then return null; end if;
  select * into rc from report_cards where term_id = p_term and user_id = p_user;
  if not (staff_in(t.school_id) or (coalesce(rc.published, false) and (p_user = auth.uid() or is_guardian_of(p_user)))) then return null; end if;
  select s.name into sec from section_members m join school_sections s on s.id = m.section_id where m.user_id = p_user;
  return jsonb_build_object(
    'student', jsonb_build_object('id', st.id, 'full_name', st.full_name, 'grade', st.grade, 'section', sec),
    'school', (select jsonb_build_object('name', name, 'logo', logo, 'color', color, 'city', city) from schools where id = t.school_id),
    'term', jsonb_build_object('id', t.id, 'name', t.name, 'starts_on', t.starts_on, 'ends_on', t.ends_on),
    'subjects', coalesce((select jsonb_agg(jsonb_build_object('class', c.name, 'subject_id', c.subject_id, 'teacher', (select full_name from profiles where id = c.owner_id),
        'percent', class_percent(c.id, p_user, p_term),
        'marked', (select count(*) from assessments a join assessment_scores s on s.assessment_id = a.id and s.user_id = p_user and s.score is not null where a.class_id = c.id and a.term_id = p_term and a.published),
        'total', (select count(*) from assessments a where a.class_id = c.id and a.term_id = p_term and a.published)) order by c.name)
      from classes c join class_members m on m.class_id = c.id and m.user_id = p_user and m.role = 'student' where c.school_id = t.school_id), '[]'::jsonb),
    'attendance', (select jsonb_build_object('present', count(*) filter (where status = 'present'), 'late', count(*) filter (where status = 'late'),
        'absent', count(*) filter (where status = 'absent'), 'excused', count(*) filter (where status = 'excused'))
      from attendance where user_id = p_user and day between t.starts_on and t.ends_on),
    'homeroom_comment', coalesce(rc.homeroom_comment, ''), 'principal_comment', coalesce(rc.principal_comment, ''),
    'published', coalesce(rc.published, false), 'published_at', rc.published_at);
end $$;

-- The school's admins publish (or take back) the report cards of a term, for one section or the whole school
create or replace function public.publish_report_cards(p_term uuid, p_section uuid default null, p_publish boolean default true) returns int
language plpgsql security definer set search_path = public as $$
declare t school_terms; n int := 0; u uuid;
begin
  select * into t from school_terms where id = p_term;
  if t.id is null or not school_admin_of(t.school_id) then raise exception 'Only the school''s admins publish report cards'; end if;
  for u in select p.id from profiles p where p.school_id = t.school_id and p.role = 'student'
      and (p_section is null or exists (select 1 from section_members m where m.section_id = p_section and m.user_id = p.id)) loop
    insert into report_cards (school_id, term_id, user_id, published) values (t.school_id, p_term, u, p_publish)
    on conflict (term_id, user_id) do update set published = excluded.published;
    n := n + 1;
  end loop;
  perform audit(case when p_publish then 'report_cards.publish' else 'report_cards.unpublish' end, 'term', p_term::text, jsonb_build_object('count', n, 'name', t.name), t.school_id);
  return n;
end $$;

-- ---------- Families: a code links a parent to a child ----------
create table if not exists public.family_codes (
  code        text primary key check (code ~ '^[A-Z0-9]{8}$'),
  student_id  uuid not null references public.profiles on delete cascade,
  created_by  uuid references public.profiles on delete set null default auth.uid(),
  created_at  timestamptz not null default now(),
  expires_at  timestamptz not null default now() + interval '14 days',
  used_by     uuid references public.profiles on delete set null,
  used_at     timestamptz
);
alter table public.family_codes enable row level security;
drop policy if exists "family codes read" on public.family_codes;
create policy "family codes read" on public.family_codes for select using (student_id = auth.uid() or created_by = auth.uid() or public.is_platform_admin());
revoke insert, update, delete on public.family_codes from anon, authenticated;
grant select on public.family_codes to authenticated;
grant all on public.family_codes to service_role;

create or replace function public.make_family_code(p_student uuid default null) returns text
language plpgsql security definer set search_path = public as $$
declare s uuid := coalesce(p_student, auth.uid()); c text; chars text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'; i int;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  if not ((s = auth.uid() and (select role from profiles where id = s) = 'student') or (s <> auth.uid() and staff_sees_user(s) and (select role from profiles where id = s) = 'student')) then
    raise exception 'Only a student, or their teacher, can make a family code';
  end if;
  delete from family_codes where student_id = s and used_at is null;
  loop
    c := ''; for i in 1..8 loop c := c || substr(chars, 1 + floor(random() * length(chars))::int, 1); end loop;
    exit when not exists (select 1 from family_codes where code = c);
  end loop;
  insert into family_codes (code, student_id) values (c, s);
  return c;
end $$;

create or replace function public.use_family_code(p_code text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare fc family_codes; me profiles;
begin
  select * into me from profiles where id = auth.uid();
  if me.id is null or me.role <> 'parent' then raise exception 'Only parent accounts can link to a child'; end if;
  select * into fc from family_codes where code = upper(trim(p_code));
  if fc.code is null or fc.used_at is not null or fc.expires_at < now() then raise exception 'That family code is not right, or it was already used. Ask for a new one.'; end if;
  if (select count(*) from guardianships where guardian_id = me.id and status = 'active') >= 10 then raise exception 'You can link at most 10 children'; end if;
  insert into guardianships (guardian_id, student_id, relation, status, approved_by) values (me.id, fc.student_id, 'parent', 'active', fc.created_by)
  on conflict (guardian_id, student_id) do update set status = 'active', approved_by = excluded.approved_by, updated_at = now();
  update family_codes set used_by = me.id, used_at = now() where code = fc.code;
  perform notify(fc.student_id, 'family.linked', 'A parent is linked to your account', me.full_name || ' can now see your report cards and attendance.', '#my/home/family');
  return jsonb_build_object('student_id', fc.student_id, 'full_name', (select full_name from profiles where id = fc.student_id));
end $$;

-- A student (or the parent) can remove a link
create or replace function public.unlink_family(p_guardian uuid, p_student uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() not in (p_guardian, p_student) and not is_platform_admin() then raise exception 'Not allowed'; end if;
  update guardianships set status = 'revoked', updated_at = now() where guardian_id = p_guardian and student_id = p_student;
end $$;

create or replace function public.my_family() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'children', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'full_name', p.full_name, 'grade', p.grade, 'school', (select name from schools where id = p.school_id),
        'section', (select s.name from section_members m join school_sections s on s.id = m.section_id where m.user_id = p.id)) order by p.full_name)
      from guardianships g join profiles p on p.id = g.student_id where g.guardian_id = auth.uid() and g.status = 'active'), '[]'::jsonb),
    'parents', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'full_name', p.full_name) order by p.full_name)
      from guardianships g join profiles p on p.id = g.guardian_id where g.student_id = auth.uid() and g.status = 'active'), '[]'::jsonb))
$$;

-- What a parent sees about one child
create or replace function public.child_overview(p_student uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare st profiles;
begin
  if not is_guardian_of(p_student) then raise exception 'Not linked to this child'; end if;
  select * into st from profiles where id = p_student;
  return jsonb_build_object(
    'student', jsonb_build_object('id', st.id, 'full_name', st.full_name, 'grade', st.grade, 'school', (select name from schools where id = st.school_id)),
    'attendance', (select jsonb_build_object('present', count(*) filter (where status = 'present'), 'late', count(*) filter (where status = 'late'),
        'absent', count(*) filter (where status = 'absent'), 'excused', count(*) filter (where status = 'excused')) from attendance where user_id = p_student and day > current_date - 30),
    'absences', coalesce((select jsonb_agg(jsonb_build_object('day', day, 'status', status, 'note', note) order by day desc) from (select * from attendance where user_id = p_student and status <> 'present' order by day desc limit 10) a), '[]'::jsonb),
    'report_cards', coalesce((select jsonb_agg(jsonb_build_object('term_id', t.id, 'term', t.name, 'published_at', r.published_at) order by t.starts_on desc)
      from report_cards r join school_terms t on t.id = r.term_id where r.user_id = p_student and r.published), '[]'::jsonb),
    'classes', coalesce((select jsonb_agg(jsonb_build_object('name', c.name, 'subject_id', c.subject_id, 'percent', class_percent(c.id, p_student, null)) order by c.name)
      from classes c join class_members m on m.class_id = c.id and m.user_id = p_student and m.role = 'student' where not c.archived), '[]'::jsonb),
    'labs_completed', (select count(*) from lab_progress where user_id = p_student and completed),
    'certificates', (select count(*) from certificates where user_id = p_student),
    'exams', coalesce((select jsonb_agg(x order by x->>'at' desc) from (select jsonb_build_object('title', e.title, 'percent', a.percent, 'passed', a.passed, 'at', a.submitted_at) x
      from attempts a join exams e on e.id = a.exam_id where a.user_id = p_student order by a.submitted_at desc limit 5) q), '[]'::jsonb));
end $$;

-- ---------- The school calendar ----------
create table if not exists public.school_events (
  id          uuid primary key default gen_random_uuid(),
  school_id   uuid not null references public.schools on delete cascade,
  title       text not null check (length(trim(title)) between 1 and 120),
  kind        text not null default 'event' check (kind in ('holiday','exam','event','meeting','term')),
  starts_on   date not null,
  ends_on     date,
  details     text not null default '' check (length(details) <= 500),
  public      boolean not null default true,
  created_by  uuid references public.profiles on delete set null default auth.uid(),
  created_at  timestamptz not null default now(),
  check (ends_on is null or ends_on >= starts_on)
);
create index if not exists school_events_when on public.school_events (school_id, starts_on);
alter table public.school_events enable row level security;
drop policy if exists "events read" on public.school_events;
create policy "events read" on public.school_events for select
  using ((public and exists (select 1 from schools s where s.id = school_id and s.status = 'active')) or school_id = public.my_school() or public.is_admin());
drop policy if exists "events admin" on public.school_events;
create policy "events admin" on public.school_events for all using (public.school_admin_of(school_id)) with check (public.school_admin_of(school_id));
grant select on public.school_events to anon, authenticated;
grant insert, update, delete on public.school_events to authenticated;
grant all on public.school_events to service_role;

-- ---------- Numbers for the Askolar team's dashboard ----------
create or replace function public.platform_stats() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not is_platform_admin() then raise exception 'Admins only'; end if;
  return jsonb_build_object(
    'users', (select jsonb_object_agg(role, n) from (select role, count(*) n from profiles group by role) x),
    'schools', (select count(*) from schools where status = 'active'),
    'school_requests', (select count(*) from school_requests where status = 'new'),
    'tutors_listed', (select count(*) from tutor_profiles where status = 'approved'),
    'tutors_waiting', (select count(*) from tutor_profiles where status = 'submitted'),
    'reports_open', (select count(*) from reports where status = 'open'),
    'pending', (select count(*) from profiles where role = 'pending'),
    'active_week', (select count(distinct user_id) from lab_progress where last_at > now() - interval '7 days'),
    'labs_completed', (select count(*) from lab_progress where completed),
    'classes', (select count(*) from classes where not archived),
    'tutor_requests', (select count(*) from tutor_requests where created_at > now() - interval '30 days'));
end $$;

-- ---------- Permissions ----------
grant execute on function public.section_school(uuid), public.assessment_class(uuid), public.class_percent(uuid, uuid, uuid) to authenticated, service_role;
grant execute on function public.save_attendance(uuid, date, jsonb), public.report_card(uuid, uuid), public.publish_report_cards(uuid, uuid, boolean),
  public.make_family_code(uuid), public.use_family_code(text), public.unlink_family(uuid, uuid), public.my_family(), public.child_overview(uuid), public.platform_stats() to authenticated, service_role;
revoke execute on function public.save_attendance(uuid, date, jsonb), public.report_card(uuid, uuid), public.publish_report_cards(uuid, uuid, boolean),
  public.make_family_code(uuid), public.use_family_code(text), public.unlink_family(uuid, uuid), public.my_family(), public.child_overview(uuid), public.platform_stats(),
  public.section_school(uuid), public.assessment_class(uuid), public.class_percent(uuid, uuid, uuid) from anon, public;
revoke execute on function public.school_term_current(), public.guard_section(), public.guard_section_member(), public.guard_assessment(), public.guard_score(),
  public.guard_report_card(), public.report_card_published() from public, anon, authenticated;
notify pgrst, 'reload schema';

-- >>> 20261207120000_askolar_platform_admin.sql
-- =====================================================================
-- The Askolar team (platform admins) belongs to no school. Safe to run again.
--
-- A platform admin manages every school from Administration, so their account names no school:
-- they are not listed among any school's people, and no school is "their" school.
-- (A school's own admins are teachers of that school with the school_admin role; that does not change.)
-- =====================================================================

create or replace function public.platform_admin_no_school() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.role = 'admin' then new.school_id := null; end if;
  return new;
end $$;
-- runs before the other checks on profiles (triggers run in name order)
drop trigger if exists profiles_admin_no_school on public.profiles;
create trigger profiles_admin_no_school before insert or update of role, school_id on public.profiles
  for each row execute function public.platform_admin_no_school();
revoke execute on function public.platform_admin_no_school() from public, anon, authenticated;

-- one time: platform admins leave the school they were put in when Askolar had one school
-- (profiles_role_sync then removes their school memberships)
update public.profiles set school_id = null where role = 'admin' and school_id is not null;
-- and their memberships match (only the platform role)
do $$ begin perform public.sync_role_memberships(p.id) from public.profiles p where p.role = 'admin'; end $$;

-- >>> 20261211120000_askolar_open_platform.sql
-- =====================================================================
-- Askolar: a smoother start and open competitions (December 2026)
--  1. Products each person chose ("interests"): their menus show those first.
--  2. Finishing an account made with Google (or any self sign-up): choose student, teacher,
--     independent teacher, parent, tutor or school, with the same rules as the sign-up form.
--  3. Competitions open to everyone: any subject, not tied to a class or a lab. Anyone with an
--     account can join a public competition, alone or for their school. Quiz answers are marked
--     by the database (the answer key is never readable by entrants); projects are judged.
-- Safe to run more than once.
-- =====================================================================

-- ---------- 1. The products a person chose ----------
alter table public.profiles add column if not exists interests text[];   -- null: not chosen yet

create or replace function public.set_interests(p_list text[]) returns text[]
language plpgsql security definer set search_path = public as $$
declare v text[];
begin
  if auth.uid() is null then raise exception 'Log in first'; end if;
  -- Askolar 2.0 products (Learn = academy, Labs = studio, Studio = create, Explore, School); the old names now mean Explore
  select coalesce(array_agg(distinct y order by y), '{}') into v from (
    select case when x in ('tutors', 'challenges', 'community') then 'explore' else x end y from unnest(coalesce(p_list, '{}')) x) z
   where y in ('academy', 'studio', 'create', 'explore', 'school');
  update profiles set interests = v where id = auth.uid();
  return v;
end $$;
revoke execute on function public.set_interests(text[]) from public, anon;
grant execute on function public.set_interests(text[]) to authenticated, service_role;

-- ---------- 2. Finishing an account made with Google ----------
-- Only for accounts that signed themselves up (via <> '') and are still 'pending'.
create or replace function public.choose_account(p_kind text, p_code text default '', p_school text default '', p_details jsonb default '{}')
returns text language plpgsql security definer set search_path = public as $$
declare me profiles; c classes; sc schools; tcode text; st jsonb; d jsonb := coalesce(p_details, '{}');
begin
  select * into me from profiles where id = auth.uid();
  if me.id is null then raise exception 'Log in first'; end if;
  if me.role <> 'pending' or coalesce(me.via, '') = '' then return me.role; end if;
  if exists (select 1 from school_requests where user_id = me.id and status in ('new', 'contacted')) then raise exception 'Your school request is already with the Askolar team'; end if;
  perform set_config('brana.role_ok', '1', true);

  if p_kind = 'student' then
    if coalesce(trim(p_code), '') <> '' then
      select * into c from classes where upper(code) = upper(trim(p_code)) and not archived;
      if c.id is null then raise exception 'That class code is not right. Check it with your teacher.'; end if;
      update profiles set role = 'student', school_id = c.school_id, independent = (c.school_id is null),
        grade = coalesce(nullif(left(d->>'grade', 20), ''), grade) where id = me.id;
      insert into class_members (class_id, user_id, role) values (c.id, me.id, 'student') on conflict do nothing;
      return 'student';
    end if;
    select value into st from app_settings where key = 'signup';
    if st is not null and (st->>'enabled') = 'false' then raise exception 'Sign-up for students is closed at the moment. Ask your teacher for a class code.'; end if;
    update profiles set role = 'student', school_id = null, independent = true, grade = coalesce(nullif(left(d->>'grade', 20), ''), grade) where id = me.id;
    return 'student';

  elsif p_kind = 'teacher' then
    select value into st from app_settings where key = 'teacher_code';
    if st is not null and (st->>'enabled') = 'false' then raise exception 'Teacher sign-up is closed. Ask your school admin to create your account.'; end if;
    select * into sc from schools where slug = lower(trim(p_school)) and status = 'active';
    if sc.id is null then raise exception 'Choose your school.'; end if;
    select teacher_code into tcode from school_secrets where school_id = sc.id;
    if coalesce(trim(p_code), '') <> '' then
      if tcode is null or upper(trim(p_code)) <> upper(tcode) then raise exception 'That teacher code is not right. Check it with your school admin, or leave it empty to ask to join.'; end if;
      update profiles set role = 'teacher', school_id = sc.id, independent = false where id = me.id;
      return 'teacher';
    end if;
    if sc.teacher_requests = false then raise exception '% adds teachers with its teacher code only. Ask your school admin for it.', sc.name; end if;
    update profiles set school_id = sc.id, independent = false, via = '' where id = me.id;   -- now waits for the school's admins
    return 'pending';

  elsif p_kind in ('educator', 'parent', 'tutor') then
    select value into st from app_settings where key = p_kind || '_signup';
    if st is not null and (st->>'enabled') = 'false' then raise exception 'Sign-up for this kind of account is closed at the moment.'; end if;
    update profiles set role = p_kind, school_id = null, independent = true where id = me.id;
    return p_kind;

  elsif p_kind = 'school' then
    select value into st from app_settings where key = 'school_signup';
    if st is not null and (st->>'enabled') = 'false' then raise exception 'School sign-up is closed at the moment. Please write to us instead.'; end if;
    if length(trim(coalesce(d->>'name', ''))) < 2 then raise exception 'Type the school''s name.'; end if;
    if coalesce(trim(d->>'phone'), '') = '' and coalesce(trim(d->>'email'), '') = '' then raise exception 'Give a phone number or an email address so we can reach you.'; end if;
    insert into school_requests (user_id, school_name, city, region, country, students, contact_name, contact_role, phone, email, message)
    values (me.id, left(trim(d->>'name'), 120), left(coalesce(d->>'city', ''), 80), left(coalesce(d->>'region', ''), 80), left(coalesce(d->>'country', ''), 60),
      case when coalesce(d->>'students', '') ~ '^\d{1,6}$' then least((d->>'students')::int, 100000) end,
      left(me.full_name, 80), left(coalesce(d->>'role', ''), 80), left(coalesce(d->>'phone', ''), 40), left(coalesce(d->>'email', ''), 120), left(coalesce(d->>'message', ''), 2000));
    return 'pending';
  end if;
  raise exception 'Choose what kind of account you want';
end $$;
revoke execute on function public.choose_account(text, text, text, jsonb) from public, anon;
grant execute on function public.choose_account(text, text, text, jsonb) to authenticated, service_role;

-- ---------- 3. Competitions ----------
create table if not exists public.competitions (
  id          uuid primary key default gen_random_uuid(),
  title       text not null check (length(trim(title)) between 3 and 120),
  subject     text not null default '' check (length(subject) <= 60),     -- any subject: Physics, History, Coding, Art…
  kind        text not null default 'quiz' check (kind in ('quiz', 'project')),
  summary     text not null default '' check (length(summary) <= 300),
  details     text not null default '' check (length(details) <= 5000),
  prize       text not null default '' check (length(prize) <= 200),
  color       text not null default '#e11d48' check (color ~ '^#[0-9a-fA-F]{6}$'),
  starts_at   timestamptz not null default now(),
  ends_at     timestamptz not null default now() + interval '14 days',
  minutes     int check (minutes is null or minutes between 1 and 600),   -- quiz time limit
  visibility  text not null default 'public' check (visibility in ('public', 'school')),
  school_id   uuid references public.schools on delete cascade,           -- the host school; none = the Askolar team
  for_schools boolean not null default true,                              -- entrants may compete for their school
  status      text not null default 'draft' check (status in ('draft', 'published', 'closed')),
  created_by  uuid references public.profiles on delete set null default auth.uid(),
  created_at  timestamptz not null default now(),
  constraint competitions_dates check (ends_at > starts_at),
  constraint competitions_scope check (visibility = 'public' or school_id is not null)
);
create table if not exists public.competition_questions (
  id             uuid primary key default gen_random_uuid(),
  competition_id uuid not null references public.competitions on delete cascade,
  position       int not null default 0,
  prompt         text not null check (length(trim(prompt)) between 1 and 1000),
  options        text[] not null check (array_length(options, 1) between 2 and 6),
  points         int not null default 1 check (points between 1 and 100)
);
create index if not exists competition_questions_c on public.competition_questions (competition_id, position);
-- the right answers are kept apart, so entrants can never read them
create table if not exists public.competition_keys (
  question_id uuid primary key references public.competition_questions on delete cascade,
  correct     int not null check (correct between 0 and 5)
);
create table if not exists public.competition_entries (
  id             uuid primary key default gen_random_uuid(),
  competition_id uuid not null references public.competitions on delete cascade,
  user_id        uuid not null references public.profiles on delete cascade default auth.uid(),
  school_id      uuid references public.schools on delete set null,      -- competing for this school
  answers        jsonb not null default '{}',
  link           text not null default '' check (length(link) <= 300),
  note           text not null default '' check (length(note) <= 2000),
  score          numeric,
  max_score      numeric,
  status         text not null default 'joined' check (status in ('joined', 'submitted', 'judged')),
  feedback       text not null default '' check (length(feedback) <= 1000),
  started_at     timestamptz not null default now(),
  submitted_at   timestamptz,
  unique (competition_id, user_id)
);
create index if not exists competition_entries_board on public.competition_entries (competition_id, score desc);

-- who runs a competition: whoever made it, the host school's admins, and the Askolar team
create or replace function public.organizes_competition(p uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from competitions c where c.id = p and (public.is_admin() or c.created_by = auth.uid() or (c.school_id is not null and public.school_admin_of(c.school_id))))
$$;
-- who sees one: everyone (public), the host school's people (school), and its organizers (drafts too)
create or replace function public.competition_visible(p uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from competitions c where c.id = p and ((c.status <> 'draft' and (c.visibility = 'public' or c.school_id = public.my_school())) or public.organizes_competition(c.id)))
$$;
-- may this person make a competition like this? (public ones: school admins and the Askolar team; school ones: its teachers too)
create or replace function public.may_host_competition(p_school uuid, p_visibility text) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(public.is_admin(), false) or (p_school is not null and public.staff_in(p_school) and (p_visibility = 'school' or public.school_admin_of(p_school)))
$$;

alter table public.competitions          enable row level security;
alter table public.competition_questions enable row level security;
alter table public.competition_keys      enable row level security;
alter table public.competition_entries   enable row level security;

drop policy if exists "competitions read" on public.competitions;
create policy "competitions read" on public.competitions for select using (public.competition_visible(id));
drop policy if exists "competitions add" on public.competitions;
create policy "competitions add" on public.competitions for insert to authenticated with check (created_by = auth.uid() and public.may_host_competition(school_id, visibility));
drop policy if exists "competitions change" on public.competitions;
create policy "competitions change" on public.competitions for update to authenticated using (public.organizes_competition(id)) with check (public.may_host_competition(school_id, visibility) or (public.organizes_competition(id) and visibility = 'school'));
drop policy if exists "competitions remove" on public.competitions;
create policy "competitions remove" on public.competitions for delete to authenticated using (public.organizes_competition(id));

drop policy if exists "competition questions read" on public.competition_questions;
create policy "competition questions read" on public.competition_questions for select using (
  public.organizes_competition(competition_id)
  or exists (select 1 from competition_entries e join competitions c on c.id = e.competition_id
             where e.competition_id = competition_questions.competition_id and e.user_id = auth.uid() and c.starts_at <= now() and c.status <> 'draft'));
drop policy if exists "competition questions write" on public.competition_questions;
create policy "competition questions write" on public.competition_questions for all to authenticated using (public.organizes_competition(competition_id)) with check (public.organizes_competition(competition_id));
drop policy if exists "competition keys" on public.competition_keys;
create policy "competition keys" on public.competition_keys for all to authenticated
  using (public.organizes_competition((select q.competition_id from competition_questions q where q.id = question_id)))
  with check (public.organizes_competition((select q.competition_id from competition_questions q where q.id = question_id)));
-- entrants read their own entry; organizers read every entry (joining, answering and judging go through the functions below)
drop policy if exists "competition entries read" on public.competition_entries;
create policy "competition entries read" on public.competition_entries for select to authenticated using (user_id = auth.uid() or public.organizes_competition(competition_id));
drop policy if exists "competition entries remove" on public.competition_entries;
create policy "competition entries remove" on public.competition_entries for delete to authenticated using (public.organizes_competition(competition_id) or (user_id = auth.uid() and status = 'joined'));

-- the list everyone sees (guests too): open, coming and finished competitions, with how many joined
create or replace function public.competition_list()
returns table (id uuid, title text, subject text, kind text, summary text, prize text, color text, starts_at timestamptz, ends_at timestamptz, minutes int,
  visibility text, school_id uuid, school_name text, school_slug text, for_schools boolean, status text, entrants int, mine text, organizer boolean, questions int)
language sql stable security definer set search_path = public as $$
  select c.id, c.title, c.subject, c.kind, c.summary, c.prize, c.color, c.starts_at, c.ends_at, c.minutes, c.visibility, c.school_id, s.name, s.slug, c.for_schools, c.status,
    (select count(*)::int from competition_entries e where e.competition_id = c.id),
    (select e.status from competition_entries e where e.competition_id = c.id and e.user_id = auth.uid()),
    public.organizes_competition(c.id),
    (select count(*)::int from competition_questions q where q.competition_id = c.id)
  from competitions c left join schools s on s.id = c.school_id
  where public.competition_visible(c.id)
  order by (c.ends_at < now()), c.starts_at desc
$$;

-- join (log in first); compete for your school if you have one and the competition allows it
create or replace function public.join_competition(p_comp uuid, p_for_school boolean default false) returns uuid
language plpgsql security definer set search_path = public as $$
declare c competitions; me profiles; eid uuid;
begin
  select * into me from profiles where id = auth.uid();
  if me.id is null then raise exception 'Log in or create an account to join'; end if;
  select * into c from competitions where id = p_comp;
  if c.id is null or c.status <> 'published' or not public.competition_visible(c.id) then raise exception 'This competition is not open'; end if;
  if c.ends_at <= now() then raise exception 'This competition has finished'; end if;
  insert into competition_entries (competition_id, user_id, school_id)
  values (c.id, me.id, case when p_for_school and c.for_schools and me.school_id is not null then me.school_id end)
  on conflict (competition_id, user_id) do nothing returning id into eid;
  if eid is null then select id into eid from competition_entries where competition_id = c.id and user_id = me.id; end if;
  return eid;
end $$;

-- hand in: quizzes are marked here (once), projects wait for the organizers
create or replace function public.submit_competition(p_comp uuid, p_answers jsonb default '{}', p_link text default '', p_note text default '') returns jsonb
language plpgsql security definer set search_path = public as $$
declare c competitions; e competition_entries; sc numeric := 0; mx numeric := 0; q record; lnk text := trim(coalesce(p_link, ''));
begin
  select * into c from competitions where id = p_comp;
  select * into e from competition_entries where competition_id = p_comp and user_id = auth.uid();
  if c.id is null or e.id is null then raise exception 'Join the competition first'; end if;
  if e.status <> 'joined' then raise exception 'You have already handed in'; end if;
  if now() < c.starts_at then raise exception 'The competition has not started yet'; end if;
  if now() > c.ends_at + interval '2 minutes' then raise exception 'The competition has finished'; end if;
  if c.kind = 'quiz' then
    if c.minutes is not null and now() > e.started_at + make_interval(mins => c.minutes + 1) then raise exception 'Your time is up'; end if;
    for q in select qq.id, qq.points, k.correct from competition_questions qq join competition_keys k on k.question_id = qq.id where qq.competition_id = c.id loop
      mx := mx + q.points;
      if coalesce(p_answers->>q.id::text, '') ~ '^\d$' and (p_answers->>q.id::text)::int = q.correct then sc := sc + q.points; end if;
    end loop;
    update competition_entries set answers = coalesce(p_answers, '{}'), score = sc, max_score = mx, status = 'submitted', submitted_at = now() where id = e.id;
    return jsonb_build_object('score', sc, 'max_score', mx,
      'rank', (select count(*) + 1 from competition_entries x where x.competition_id = c.id and x.score > sc));
  end if;
  if lnk !~* '^https://[^\s]{4,}$' then raise exception 'Add a link to your project (it starts with https://)'; end if;
  update competition_entries set link = left(lnk, 300), note = left(coalesce(p_note, ''), 2000), status = 'submitted', submitted_at = now() where id = e.id;
  return jsonb_build_object('submitted', true);
end $$;

-- quizzes: the organizers may also start an entrant's clock when they open the questions
create or replace function public.start_competition(p_comp uuid) returns timestamptz
language plpgsql security definer set search_path = public as $$
declare e competition_entries; c competitions;
begin
  select * into c from competitions where id = p_comp;
  select * into e from competition_entries where competition_id = p_comp and user_id = auth.uid();
  if e.id is null then raise exception 'Join the competition first'; end if;
  if now() < c.starts_at then raise exception 'The competition has not started yet'; end if;
  if e.status = 'joined' and e.submitted_at is null and e.answers = '{}'::jsonb then
    update competition_entries set started_at = now(), answers = '{"_started":"1"}'::jsonb where id = e.id returning started_at into e.started_at;
  end if;
  return e.started_at;
end $$;

-- projects: the organizers give marks and feedback
create or replace function public.judge_competition_entry(p_entry uuid, p_score numeric, p_feedback text default '') returns void
language plpgsql security definer set search_path = public as $$
declare e competition_entries; c competitions;
begin
  select * into e from competition_entries where id = p_entry;
  if e.id is null or not public.organizes_competition(e.competition_id) then raise exception 'Only the organizers can judge'; end if;
  if e.status = 'joined' then raise exception 'This entry has not been handed in'; end if;
  if p_score is null or p_score < 0 or p_score > 100 then raise exception 'Give marks from 0 to 100'; end if;
  select * into c from competitions where id = e.competition_id;
  update competition_entries set score = p_score, max_score = 100, feedback = left(coalesce(p_feedback, ''), 1000), status = 'judged' where id = e.id;
  perform notify(e.user_id, 'competition.judged', 'Your entry was judged', c.title, '#competition/' || c.id);
end $$;

-- every entry, for the organizers (names and schools included)
create or replace function public.competition_entries_for(p_comp uuid)
returns table (id uuid, user_id uuid, full_name text, username text, school_name text, status text, score numeric, max_score numeric, link text, note text, feedback text, submitted_at timestamptz)
language sql stable security definer set search_path = public as $$
  select e.id, e.user_id, p.full_name, p.username, s.name, e.status, e.score, e.max_score, e.link, e.note, e.feedback, e.submitted_at
  from competition_entries e join profiles p on p.id = e.user_id left join schools s on s.id = e.school_id
  where e.competition_id = p_comp and public.organizes_competition(p_comp)
  order by e.score desc nulls last, e.submitted_at
$$;

-- the leaderboard everyone sees: first name and the initial of the last name only (many entrants are children)
create or replace function public.competition_board(p_comp uuid)
returns table (rank int, name text, school text, score numeric, max_score numeric, is_me boolean)
language sql stable security definer set search_path = public as $$
  select (rank() over (order by e.score desc))::int,
    split_part(trim(p.full_name), ' ', 1) || case when position(' ' in trim(p.full_name)) > 0 then ' ' || left(split_part(trim(p.full_name), ' ', 2), 1) || '.' else '' end,
    s.name, e.score, e.max_score, e.user_id = auth.uid()
  from competition_entries e join profiles p on p.id = e.user_id left join schools s on s.id = e.school_id
  where e.competition_id = p_comp and e.score is not null and public.competition_visible(p_comp)
  order by e.score desc, e.submitted_at
  limit 50
$$;
-- schools against schools: the five best scores of each school's entrants
create or replace function public.competition_school_board(p_comp uuid)
returns table (rank int, school text, slug text, entrants int, points numeric)
language sql stable security definer set search_path = public as $$
  with r as (select e.school_id, e.score, row_number() over (partition by e.school_id order by e.score desc) n
             from competition_entries e where e.competition_id = p_comp and e.school_id is not null and e.score is not null and public.competition_visible(p_comp)),
       t as (select school_id, count(*)::int entrants, sum(score) filter (where n <= 5) points from r group by school_id)
  select (rank() over (order by t.points desc))::int, s.name, s.slug, t.entrants, t.points from t join schools s on s.id = t.school_id order by t.points desc limit 20
$$;

revoke execute on function public.join_competition(uuid, boolean), public.submit_competition(uuid, jsonb, text, text), public.start_competition(uuid),
  public.judge_competition_entry(uuid, numeric, text), public.competition_entries_for(uuid) from public, anon;
grant execute on function public.join_competition(uuid, boolean), public.submit_competition(uuid, jsonb, text, text), public.start_competition(uuid),
  public.judge_competition_entry(uuid, numeric, text), public.competition_entries_for(uuid) to authenticated, service_role;
grant execute on function public.competition_list(), public.competition_board(uuid), public.competition_school_board(uuid),
  public.organizes_competition(uuid), public.competition_visible(uuid), public.may_host_competition(uuid, text) to anon, authenticated, service_role;
grant select on public.competitions, public.competition_questions to anon, authenticated;
grant insert, update, delete on public.competitions, public.competition_questions, public.competition_keys to authenticated;
grant select on public.competition_keys, public.competition_entries to authenticated;
grant delete on public.competition_entries to authenticated;
notify pgrst, 'reload schema';

-- >>> 20261215120000_askolar_activities.sql
-- =====================================================================
-- Askolar 2.0c: one activity, many steps.
-- A teacher builds one assignment from steps: read (a short lesson), a lab, a Python exercise and a quiz.
-- The student does them in one flow. Lab steps count when the database shows the lab was opened;
-- quizzes are marked here from answer keys students can never read. The teacher confirms the mark.
-- Safe to run more than once.
-- =====================================================================
alter table public.assignments add column if not exists steps jsonb not null default '[]';
alter table public.submissions add column if not exists auto_score numeric;
alter table public.submissions add column if not exists auto_max numeric;
alter table public.submissions add column if not exists steps_done jsonb not null default '{}';

-- quiz answers, per assignment: { "<step index>": [right option per question, …] } (teachers of the course only)
create table if not exists public.assignment_keys (
  assignment_id uuid primary key references public.assignments on delete cascade,
  answers       jsonb not null default '{}'
);
alter table public.assignment_keys enable row level security;
drop policy if exists "assignment keys staff" on public.assignment_keys;
create policy "assignment keys staff" on public.assignment_keys for all to authenticated
  using (exists (select 1 from assignments a where a.id = assignment_id and public.staff_of_course(a.course_id)))
  with check (exists (select 1 from assignments a where a.id = assignment_id and public.staff_of_course(a.course_id)));
grant select, insert, update, delete on public.assignment_keys to authenticated;

-- students change only their answer: the automatic mark and the steps done are written by submit_activity alone
create or replace function public.guard_submission() returns trigger
language plpgsql security definer set search_path = public as $$
declare by_fn boolean := coalesce(current_setting('askolar.activity', true), '') = '1';
begin
  if public.is_staff() then
    if tg_op = 'UPDATE' and (new.grade is distinct from old.grade or new.feedback is distinct from old.feedback) then
      new.graded_at := now(); new.graded_by := auth.uid();
    end if;
    if tg_op = 'UPDATE' and not by_fn then new.auto_score := old.auto_score; new.auto_max := old.auto_max; new.steps_done := old.steps_done; end if;
    return new;
  end if;
  if tg_op = 'INSERT' then
    new.grade := null; new.feedback := ''; new.graded_at := null; new.graded_by := null; new.submitted_at := now();
    if not by_fn then new.auto_score := null; new.auto_max := null; new.steps_done := '{}'; end if;
  else
    new.grade := old.grade; new.feedback := old.feedback; new.graded_at := old.graded_at; new.graded_by := old.graded_by;
    new.user_id := old.user_id; new.assignment_id := old.assignment_id; new.submitted_at := now();
    if not by_fn then new.auto_score := old.auto_score; new.auto_max := old.auto_max; new.steps_done := old.steps_done; end if;
  end if;
  return new;
end $$;

-- hand in an activity: the written answer, the quiz answers ({ "<step>": [choice, …] }) and the steps the student finished
create or replace function public.submit_activity(p_assignment uuid, p_answer text default '', p_quiz jsonb default '{}', p_done jsonb default '{}')
returns jsonb language plpgsql security definer set search_path = public as $$
declare a assignments; k jsonb; sc numeric := 0; mx numeric := 0; i int; st jsonb; j int; done jsonb := '{}'; s submissions;
begin
  if auth.uid() is null then raise exception 'Log in first'; end if;
  select * into a from assignments where id = p_assignment;
  if a.id is null or not ((a.published and public.course_visible(a.course_id)) or public.staff_of_course(a.course_id)) then raise exception 'Activity not found'; end if;
  select * into s from submissions where assignment_id = a.id and user_id = auth.uid();
  if s.grade is not null then raise exception 'This work has been marked, so it can no longer be changed'; end if;
  select answers into k from assignment_keys where assignment_id = a.id;
  for i in 0 .. coalesce(jsonb_array_length(a.steps), 0) - 1 loop
    st := a.steps -> i;
    if st->>'kind' = 'quiz' then
      for j in 0 .. coalesce(jsonb_array_length(st->'questions'), 0) - 1 loop
        mx := mx + 1;
        if (p_quiz -> i::text ->> j) is not null and (p_quiz -> i::text ->> j) = (k -> i::text ->> j) then sc := sc + 1; end if;
      end loop;
      done := done || jsonb_build_object(i::text, (p_quiz ? i::text));
    elsif st->>'kind' = 'lab' then   -- a lab counts when the database shows this student opened it
      done := done || jsonb_build_object(i::text, exists (select 1 from lab_progress lp where lp.user_id = auth.uid() and lp.lab_id = st->>'lab_id'));
    else
      done := done || jsonb_build_object(i::text, coalesce((p_done ->> i::text)::boolean, false));
    end if;
  end loop;
  perform set_config('askolar.activity', '1', true);
  insert into submissions (assignment_id, user_id, answer, auto_score, auto_max, steps_done)
  values (a.id, auth.uid(), left(coalesce(p_answer, ''), 20000), case when mx > 0 then sc end, case when mx > 0 then mx end, done)
  on conflict (assignment_id, user_id) do update set answer = excluded.answer, auto_score = excluded.auto_score, auto_max = excluded.auto_max, steps_done = excluded.steps_done;
  perform set_config('askolar.activity', '', true);
  return jsonb_build_object('score', case when mx > 0 then sc end, 'max', case when mx > 0 then mx end, 'done', done);
end $$;
revoke execute on function public.submit_activity(uuid, text, jsonb, jsonb) from public, anon;
grant execute on function public.submit_activity(uuid, text, jsonb, jsonb) to authenticated, service_role;
notify pgrst, 'reload schema';

-- >>> 20261215130000_askolar_tutor_market.sql
-- =====================================================================
-- Askolar 2.0: tutors show a price per hour (in birr), so families can compare tutors.
-- Information only: families and tutors agree the price; Askolar takes no payments yet.
-- Safe to run more than once.
-- =====================================================================
alter table public.tutor_profiles add column if not exists hour_rate int;
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'tutor_profiles_hour_rate') then
    alter table public.tutor_profiles add constraint tutor_profiles_hour_rate check (hour_rate is null or hour_rate between 0 and 100000);
  end if;
end $$;
notify pgrst, 'reload schema';

-- >>> 20261216120000_askolar_live.sql
-- Askolar live updates (no manual refresh).
-- Lets Supabase Realtime tell signed-in browsers when rows in these tables are added or changed, so the page they
-- are looking at can redraw itself (assets/js/live.js).
--
-- Safety:
--  * Realtime checks every changed row against the table's row-level security for each listener, exactly like a
--    normal read, so nobody is sent a row they could not already select. No policy is changed here.
--  * Answer keys (assignment_keys, challenge_keys, competition_keys), school_secrets, family_codes, audit_log,
--    ai_usage, app_settings and profiles are NOT added.
--  * Nothing is dropped or rewritten; running this again does nothing. On a database without Supabase Realtime
--    (no supabase_realtime publication) it only prints a notice.
do $$
declare
  t text;
  pub record;
begin
  select * into pub from pg_publication where pubname = 'supabase_realtime';
  if not found then
    raise notice 'Askolar live updates: no supabase_realtime publication on this database, skipped';
    return;
  end if;
  if pub.puballtables then
    raise notice 'Askolar live updates: supabase_realtime already covers every table';
    return;
  end if;
  foreach t in array array['notifications', 'class_posts', 'post_comments', 'assignments', 'submissions', 'attendance',
    'assessment_scores', 'report_cards', 'attempts', 'exams', 'competitions', 'competition_entries', 'tutor_requests',
    'tutor_messages', 'school_events', 'school_requests', 'memberships', 'class_members', 'news', 'lab_reports',
    'projects', 'certificates']
  loop
    if to_regclass('public.' || t) is not null and not exists (
      select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t
    ) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;

-- >>> 20261219120000_askolar_lecture_hall.sql
-- =====================================================================
-- Askolar Lecture Hall: school courses that work like university courses. Safe to run again.
--
--  • A course has a code (PHYS 101), an instructor, a term, when it meets, and a syllabus
--    (objectives, grading, textbook, office hours, policies).
--  • A course is organised in units (Week 1, Week 2 …). Each lecture belongs to a unit.
--  • A lecture has slides (typed in Askolar, or a link), a recording, notes, a transcript and key points; a lecturer and a room;
--    when it is given (scheduled_at) and when students can open it (release_at). Before release_at
--    the database does not send the lecture to students at all; the course's teachers always see it.
--  • A course can be limited to some of the school's sections (9A, 9B …). Without sections it is for
--    the whole school, as before.
--  • Each student keeps private notes on each lecture (only they can read them).
--  • Questions and answers under each lecture: students ask, others add "I have this question too",
--    the course's teachers answer, pin or hide. Students see other students' first name and initial only.
--  • Course announcements, sent to the course's students as notifications.
--
-- Also closes a hole in save_course: it could change another school's course, or move a lesson from
-- another course, because it ran with full rights and did not check whose course it was.
-- =====================================================================

-- ---------- Courses: code, instructor, term, meeting times, syllabus ----------
alter table public.courses add column if not exists code          text not null default '';
alter table public.courses add column if not exists instructor_id uuid references public.profiles on delete set null;
alter table public.courses add column if not exists term_id       uuid references public.school_terms on delete set null;
alter table public.courses add column if not exists meets         text not null default '';
alter table public.courses add column if not exists syllabus      jsonb not null default '{}'::jsonb;
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'courses_lecture_fields') then
    alter table public.courses add constraint courses_lecture_fields check (
      length(code) <= 20 and length(meets) <= 160 and jsonb_typeof(syllabus) = 'object' and length(syllabus::text) <= 20000);
  end if;
end $$;

-- ---------- Units (weeks or modules) ----------
create table if not exists public.course_units (
  id         uuid primary key default gen_random_uuid(),
  course_id  uuid not null references public.courses on delete cascade,
  position   int not null default 0,
  title      text not null check (length(trim(title)) between 1 and 120),
  summary    text not null default '' check (length(summary) <= 1000),
  starts_on  date
);
create index if not exists course_units_course on public.course_units (course_id, position);

-- ---------- Lectures: more fields on lessons ----------
alter table public.lessons add column if not exists unit_id      uuid references public.course_units on delete set null;
alter table public.lessons add column if not exists kind         text not null default 'lesson';
alter table public.lessons add column if not exists slides_url   text not null default '';
alter table public.lessons add column if not exists slides       text not null default '';   -- slides typed in Askolar, separated by lines of ---
alter table public.lessons add column if not exists transcript   text not null default '';
alter table public.lessons add column if not exists takeaways    text not null default '';
alter table public.lessons add column if not exists scheduled_at timestamptz;
alter table public.lessons add column if not exists release_at   timestamptz;
alter table public.lessons add column if not exists lecturer_id  uuid references public.profiles on delete set null;
alter table public.lessons add column if not exists room         text not null default '';
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'lessons_lecture_fields') then
    alter table public.lessons add constraint lessons_lecture_fields check (
      kind in ('lecture', 'lesson', 'reading', 'lab', 'tutorial')
      and (slides_url = '' or slides_url ~* '^https://') and length(slides_url) <= 500
      and length(slides) <= 60000 and length(transcript) <= 100000 and length(takeaways) <= 4000 and length(room) <= 60);
  end if;
end $$;
create index if not exists lessons_unit on public.lessons (unit_id);
create index if not exists lessons_scheduled on public.lessons (scheduled_at) where scheduled_at is not null;

-- ---------- Sections a course is for ----------
create table if not exists public.course_sections (
  course_id   uuid not null references public.courses on delete cascade,
  section_id  uuid not null references public.school_sections on delete cascade,
  primary key (course_id, section_id)
);

-- ---------- Helpers ----------
-- Who may see a course: its teachers; or, when published, people of its school (or everyone for a course
-- of no school), and when the course names sections, only the students of those sections (and the school's staff).
create or replace function public.course_visible(p_course uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select public.staff_of_course(p_course) or exists (
    select 1 from courses c where c.id = p_course and c.published
      and (c.school_id is null or c.school_id = public.my_school())
      and (not exists (select 1 from course_sections cs where cs.course_id = c.id)
           or public.staff_in(c.school_id)
           or exists (select 1 from course_sections cs join section_members sm on sm.section_id = cs.section_id
                      where cs.course_id = c.id and sm.user_id = auth.uid())))
$$;

-- A lecture is open to a student once the course is visible and its release time has come
create or replace function public.lesson_open(p_lesson uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from lessons l where l.id = p_lesson
    and (public.staff_of_course(l.course_id)
         or (public.course_visible(l.course_id) and (l.release_at is null or l.release_at <= now()))))
$$;

create or replace function public.lesson_course(p_lesson uuid) returns uuid
language sql stable security definer set search_path = public as $$
  select course_id from lessons where id = p_lesson
$$;

-- The instructor, the lecturer and the term must belong to the course's school (or, for a course of no
-- school, the instructor is the teacher who made it)
create or replace function public.guard_course_lecture() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.instructor_id is not null and not exists (select 1 from profiles p where p.id = new.instructor_id
      and ((new.school_id is not null and p.school_id = new.school_id and p.role in ('teacher', 'admin'))
           or (new.school_id is null and p.id = new.created_by))) then
    raise exception 'The instructor must be a teacher of this school';
  end if;
  if new.term_id is not null and not exists (select 1 from school_terms t where t.id = new.term_id and t.school_id = new.school_id) then
    raise exception 'The term must be one of this school''s terms';
  end if;
  return new;
end $$;
drop trigger if exists courses_lecture_guard on public.courses;
create trigger courses_lecture_guard before insert or update of instructor_id, term_id, school_id on public.courses
  for each row execute function public.guard_course_lecture();

create or replace function public.guard_lesson_lecture() returns trigger
language plpgsql security definer set search_path = public as $$
declare c courses;
begin
  if new.unit_id is not null and not exists (select 1 from course_units u where u.id = new.unit_id and u.course_id = new.course_id) then
    raise exception 'That unit belongs to another course';
  end if;
  if new.lecturer_id is not null then
    select * into c from courses where id = new.course_id;
    if not exists (select 1 from profiles p where p.id = new.lecturer_id
        and ((c.school_id is not null and p.school_id = c.school_id and p.role in ('teacher', 'admin'))
             or (c.school_id is null and p.id = c.created_by))) then
      raise exception 'The lecturer must be a teacher of this school';
    end if;
  end if;
  return new;
end $$;
drop trigger if exists lessons_lecture_guard on public.lessons;
create trigger lessons_lecture_guard before insert or update of unit_id, lecturer_id, course_id on public.lessons
  for each row execute function public.guard_lesson_lecture();

create or replace function public.guard_course_section() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from courses c join school_sections s on s.school_id = c.school_id
                 where c.id = new.course_id and s.id = new.section_id) then
    raise exception 'The section must be one of the course''s school';
  end if;
  return new;
end $$;
drop trigger if exists course_sections_guard on public.course_sections;
create trigger course_sections_guard before insert or update on public.course_sections
  for each row execute function public.guard_course_section();

-- ---------- Row-level security: units, sections, lectures ----------
alter table public.course_units    enable row level security;
alter table public.course_sections enable row level security;

drop policy if exists "units read" on public.course_units;
create policy "units read" on public.course_units for select using (auth.uid() is not null and public.course_visible(course_id));
drop policy if exists "units staff" on public.course_units;
create policy "units staff" on public.course_units for all using (public.staff_of_course(course_id)) with check (public.staff_of_course(course_id));

drop policy if exists "course sections read" on public.course_sections;
create policy "course sections read" on public.course_sections for select using (public.staff_of_course(course_id) or public.course_visible(course_id));
drop policy if exists "course sections staff" on public.course_sections;
create policy "course sections staff" on public.course_sections for all using (public.staff_of_course(course_id)) with check (public.staff_of_course(course_id));

-- students see a lecture only from its release time
drop policy if exists "lessons read" on public.lessons;
create policy "lessons read" on public.lessons for select
  using (auth.uid() is not null and public.course_visible(course_id) and (release_at is null or release_at <= now()));
drop policy if exists "lesson progress add" on public.lesson_progress;
create policy "lesson progress add" on public.lesson_progress for insert
  with check (user_id = auth.uid() and public.lesson_open(lesson_id) and public.lesson_course(lesson_id) = course_id);

grant select, insert, update, delete on public.course_units, public.course_sections to authenticated;
grant all on public.course_units, public.course_sections to service_role;

-- ---------- Private lecture notes ----------
create table if not exists public.lecture_notes (
  user_id    uuid not null references public.profiles on delete cascade default auth.uid(),
  lesson_id  uuid not null references public.lessons on delete cascade,
  body       text not null default '' check (length(body) <= 20000),
  updated_at timestamptz not null default now(),
  primary key (user_id, lesson_id)
);
alter table public.lecture_notes enable row level security;
drop policy if exists "lecture notes own" on public.lecture_notes;
create policy "lecture notes own" on public.lecture_notes for select using (user_id = auth.uid());
drop policy if exists "lecture notes add" on public.lecture_notes;
create policy "lecture notes add" on public.lecture_notes for insert with check (user_id = auth.uid() and public.lesson_open(lesson_id));
drop policy if exists "lecture notes edit" on public.lecture_notes;
create policy "lecture notes edit" on public.lecture_notes for update using (user_id = auth.uid()) with check (user_id = auth.uid() and public.lesson_open(lesson_id));
drop policy if exists "lecture notes remove" on public.lecture_notes;
create policy "lecture notes remove" on public.lecture_notes for delete using (user_id = auth.uid());
grant select, insert, update, delete on public.lecture_notes to authenticated;
grant all on public.lecture_notes to service_role;

-- ---------- Lecture questions and answers ----------
create table if not exists public.lecture_questions (
  id          uuid primary key default gen_random_uuid(),
  lesson_id   uuid not null references public.lessons on delete cascade,
  course_id   uuid not null references public.courses on delete cascade,
  author_id   uuid not null references public.profiles on delete cascade default auth.uid(),
  body        text not null check (length(trim(body)) between 1 and 2000),
  answer      text not null default '' check (length(answer) <= 4000),
  answered_by uuid references public.profiles on delete set null,
  answered_at timestamptz,
  pinned      boolean not null default false,
  hidden      boolean not null default false,
  created_at  timestamptz not null default now()
);
create index if not exists lecture_questions_lesson on public.lecture_questions (lesson_id, created_at);
create table if not exists public.lecture_question_votes (
  question_id uuid not null references public.lecture_questions on delete cascade,
  user_id     uuid not null references public.profiles on delete cascade default auth.uid(),
  primary key (question_id, user_id)
);

-- Students write questions; only the course's teachers answer, pin and hide
create or replace function public.guard_lecture_question() returns trigger
language plpgsql security definer set search_path = public as $$
declare staff boolean;
begin
  new.course_id := (select course_id from lessons where id = new.lesson_id);
  staff := public.staff_of_course(new.course_id);
  if tg_op = 'INSERT' then
    new.author_id := auth.uid(); new.created_at := now();
    if not staff then new.answer := ''; new.answered_by := null; new.answered_at := null; new.pinned := false; new.hidden := false; end if;
    if staff and new.answer <> '' then new.answered_by := auth.uid(); new.answered_at := now(); end if;
    return new;
  end if;
  new.id := old.id; new.lesson_id := old.lesson_id; new.course_id := old.course_id; new.author_id := old.author_id; new.created_at := old.created_at;
  if staff then
    if new.answer is distinct from old.answer then
      new.answered_by := case when new.answer = '' then null else auth.uid() end;
      new.answered_at := case when new.answer = '' then null else now() end;
    else new.answered_by := old.answered_by; new.answered_at := old.answered_at; end if;
    if old.author_id <> auth.uid() then new.body := old.body; end if;   -- teachers answer; they do not rewrite a student's question
  else
    if old.answer <> '' then raise exception 'This question has been answered and can no longer be changed'; end if;
    new.answer := old.answer; new.answered_by := old.answered_by; new.answered_at := old.answered_at; new.pinned := old.pinned; new.hidden := old.hidden;
  end if;
  return new;
end $$;
drop trigger if exists lecture_questions_guard on public.lecture_questions;
create trigger lecture_questions_guard before insert or update on public.lecture_questions
  for each row execute function public.guard_lecture_question();

create or replace function public.notify_lecture_answer() returns trigger
language plpgsql security definer set search_path = public as $$
declare t text;
begin
  if new.answer <> '' and (tg_op = 'INSERT' or new.answer is distinct from old.answer) and new.author_id is distinct from new.answered_by then
    select title into t from lessons where id = new.lesson_id;
    perform public.notify(new.author_id, 'lecture.answer', 'Your question was answered', coalesce(t, ''), '#lesson-' || new.course_id || '-' || new.lesson_id);
  end if;
  return new;
end $$;
drop trigger if exists lecture_questions_notify on public.lecture_questions;
create trigger lecture_questions_notify after insert or update of answer on public.lecture_questions
  for each row execute function public.notify_lecture_answer();

alter table public.lecture_questions      enable row level security;
alter table public.lecture_question_votes enable row level security;
drop policy if exists "lecture questions read" on public.lecture_questions;
create policy "lecture questions read" on public.lecture_questions for select
  using (public.staff_of_course(course_id) or (public.lesson_open(lesson_id) and (not hidden or author_id = auth.uid())));
drop policy if exists "lecture questions ask" on public.lecture_questions;
create policy "lecture questions ask" on public.lecture_questions for insert
  with check (author_id = auth.uid() and public.lesson_open(lesson_id));
drop policy if exists "lecture questions edit" on public.lecture_questions;
create policy "lecture questions edit" on public.lecture_questions for update
  using (author_id = auth.uid() or public.staff_of_course(course_id)) with check (author_id = auth.uid() or public.staff_of_course(course_id));
drop policy if exists "lecture questions remove" on public.lecture_questions;
create policy "lecture questions remove" on public.lecture_questions for delete
  using (author_id = auth.uid() or public.staff_of_course(course_id));
drop policy if exists "lecture votes read" on public.lecture_question_votes;
create policy "lecture votes read" on public.lecture_question_votes for select using (user_id = auth.uid());
drop policy if exists "lecture votes add" on public.lecture_question_votes;
create policy "lecture votes add" on public.lecture_question_votes for insert
  with check (user_id = auth.uid() and exists (select 1 from lecture_questions q where q.id = question_id and public.lesson_open(q.lesson_id) and not q.hidden));
drop policy if exists "lecture votes remove" on public.lecture_question_votes;
create policy "lecture votes remove" on public.lecture_question_votes for delete using (user_id = auth.uid());
grant select, insert, update, delete on public.lecture_questions, public.lecture_question_votes to authenticated;
grant all on public.lecture_questions, public.lecture_question_votes to service_role;

-- The questions under one lecture, with names: teachers see full names; students see "You" for their own
-- and the first name and initial of others (children's privacy)
create or replace function public.lecture_qa(p_lesson uuid)
returns table (id uuid, body text, answer text, pinned boolean, hidden boolean, created_at timestamptz, answered_at timestamptz,
               mine boolean, author_name text, answerer_name text, votes int, voted boolean)
language sql stable security definer set search_path = public as $$
  select q.id, q.body, q.answer, q.pinned, q.hidden, q.created_at, q.answered_at,
         q.author_id = auth.uid(),
         case when q.author_id = auth.uid() then 'You'
              when public.staff_of_course(q.course_id) then coalesce(nullif(a.full_name, ''), a.username)
              else split_part(coalesce(nullif(trim(a.full_name), ''), a.username), ' ', 1)
                   || coalesce(' ' || nullif(left(split_part(trim(a.full_name), ' ', 2), 1), '') || '.', '') end,
         coalesce(nullif(b.full_name, ''), b.username),
         (select count(*)::int from lecture_question_votes v where v.question_id = q.id),
         exists (select 1 from lecture_question_votes v where v.question_id = q.id and v.user_id = auth.uid())
  from lecture_questions q
  join profiles a on a.id = q.author_id
  left join profiles b on b.id = q.answered_by
  where q.lesson_id = p_lesson and auth.uid() is not null
    and (public.staff_of_course(q.course_id) or (public.lesson_open(q.lesson_id) and (not q.hidden or q.author_id = auth.uid())))
  order by q.pinned desc, (select count(*) from lecture_question_votes v where v.question_id = q.id) desc, q.created_at
$$;
revoke execute on function public.lecture_qa(uuid) from public, anon;
grant execute on function public.lecture_qa(uuid) to authenticated;

-- ---------- Course announcements ----------
create table if not exists public.course_announcements (
  id         uuid primary key default gen_random_uuid(),
  course_id  uuid not null references public.courses on delete cascade,
  author_id  uuid references public.profiles on delete set null default auth.uid(),
  title      text not null check (length(trim(title)) between 1 and 120),
  body       text not null default '' check (length(body) <= 5000),
  pinned     boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists course_announcements_course on public.course_announcements (course_id, created_at desc);
alter table public.course_announcements enable row level security;
drop policy if exists "announcements read" on public.course_announcements;
create policy "announcements read" on public.course_announcements for select using (auth.uid() is not null and public.course_visible(course_id));
drop policy if exists "announcements staff" on public.course_announcements;
create policy "announcements staff" on public.course_announcements for all using (public.staff_of_course(course_id)) with check (public.staff_of_course(course_id));
grant select, insert, update, delete on public.course_announcements to authenticated;
grant all on public.course_announcements to service_role;

create or replace function public.stamp_announcement() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then new.author_id := auth.uid(); new.created_at := now();
  else new.author_id := old.author_id; new.created_at := old.created_at; new.course_id := old.course_id; end if;
  return new;
end $$;
drop trigger if exists course_announcements_stamp on public.course_announcements;
create trigger course_announcements_stamp before insert or update on public.course_announcements
  for each row execute function public.stamp_announcement();

-- The course's students: of the named sections; else every student of the school; for a course of no
-- school, the students who have started it
create or replace function public.course_students(p_course uuid) returns setof uuid
language sql stable security definer set search_path = public as $$
  select p.id from courses c join profiles p on p.role = 'student'
  where c.id = p_course and c.published and c.school_id is not null and p.school_id = c.school_id
    and (not exists (select 1 from course_sections cs where cs.course_id = c.id)
         or exists (select 1 from course_sections cs join section_members sm on sm.section_id = cs.section_id where cs.course_id = c.id and sm.user_id = p.id))
  union
  select distinct lp.user_id from courses c join lesson_progress lp on lp.course_id = c.id
  where c.id = p_course and c.published and c.school_id is null
$$;
revoke execute on function public.course_students(uuid) from public, anon, authenticated;

create or replace function public.notify_course_announcement() returns trigger
language plpgsql security definer set search_path = public as $$
declare c courses;
begin
  select * into c from courses where id = new.course_id;
  insert into notifications (user_id, kind, title, body, link)
  select s, 'course.announcement', left(coalesce(nullif(c.code, '') || ': ', '') || new.title, 200),
         left(regexp_replace(new.body, '\s+', ' ', 'g'), 1000), '#course-' || new.course_id
  from public.course_students(new.course_id) s where s is distinct from new.author_id
  limit 5000;
  return new;
end $$;
drop trigger if exists course_announcements_notify on public.course_announcements;
create trigger course_announcements_notify after insert on public.course_announcements
  for each row execute function public.notify_course_announcement();

-- ---------- Saving a course with its units, lectures, assignments and sections ----------
-- Only the course's own teachers may change it. A lesson or unit id that belongs to another course is refused.
-- Keys that are left out keep their current values (so the older save_course below still works).
create or replace function public.save_course_v2(p_course jsonb, p_units jsonb, p_lessons jsonb, p_assignments jsonb, p_sections jsonb default null)
returns uuid
language plpgsql security definer set search_path = public as $$
declare v_id uuid; v_item uuid; x jsonb; i int := 0; keep uuid[] := '{}'; v_new boolean;
begin
  if not (is_staff() or is_educator()) then raise exception 'Only teachers can save courses'; end if;
  v_id := nullif(p_course->>'id', '')::uuid;
  v_new := v_id is null or not exists (select 1 from courses where id = v_id);
  if not v_new and not public.staff_of_course(v_id) then raise exception 'You can only change your own school''s courses'; end if;
  if coalesce(trim(p_course->>'title'), '') = '' then raise exception 'Give the course a title'; end if;

  if v_new then
    insert into courses (id, title, subject_id, grade, description, color, published, position, code, instructor_id, term_id, meets, syllabus)
    values (coalesce(v_id, gen_random_uuid()), left(trim(p_course->>'title'), 160), coalesce(p_course->>'subject_id', ''), coalesce(p_course->>'grade', ''),
            coalesce(p_course->>'description', ''), coalesce(p_course->>'color', '#1f3f99'), coalesce((p_course->>'published')::boolean, false),
            coalesce((p_course->>'position')::int, 0), upper(trim(coalesce(p_course->>'code', ''))), nullif(p_course->>'instructor_id', '')::uuid,
            nullif(p_course->>'term_id', '')::uuid, trim(coalesce(p_course->>'meets', '')), coalesce(p_course->'syllabus', '{}'::jsonb))
    returning id into v_id;
  else
    update courses set title = left(trim(p_course->>'title'), 160), subject_id = coalesce(p_course->>'subject_id', ''), grade = coalesce(p_course->>'grade', ''),
      description = coalesce(p_course->>'description', ''), color = coalesce(p_course->>'color', '#1f3f99'),
      published = coalesce((p_course->>'published')::boolean, false), position = coalesce((p_course->>'position')::int, 0),
      code          = case when p_course ? 'code'          then upper(trim(coalesce(p_course->>'code', ''))) else code end,
      instructor_id = case when p_course ? 'instructor_id' then nullif(p_course->>'instructor_id', '')::uuid else instructor_id end,
      term_id       = case when p_course ? 'term_id'       then nullif(p_course->>'term_id', '')::uuid else term_id end,
      meets         = case when p_course ? 'meets'         then trim(coalesce(p_course->>'meets', '')) else meets end,
      syllabus      = case when p_course ? 'syllabus'      then coalesce(p_course->'syllabus', '{}'::jsonb) else syllabus end
    where id = v_id;
  end if;

  -- units (left alone when p_units is null)
  if p_units is not null then
    for x in select * from jsonb_array_elements(p_units) loop
      i := i + 1; v_item := null;
      insert into course_units (id, course_id, position, title, summary, starts_on)
      values (coalesce(nullif(x->>'id', '')::uuid, gen_random_uuid()), v_id, i, left(trim(coalesce(x->>'title', '')), 120), left(coalesce(x->>'summary', ''), 1000), nullif(x->>'starts_on', '')::date)
      on conflict (id) do update set position = excluded.position, title = excluded.title, summary = excluded.summary, starts_on = excluded.starts_on
        where course_units.course_id = v_id
      returning id into v_item;
      if v_item is null then raise exception 'That unit belongs to another course'; end if;
      keep := keep || v_item;
    end loop;
    update lessons set unit_id = null where course_id = v_id and unit_id is not null and not (unit_id = any(keep));
    delete from course_units where course_id = v_id and not (id = any(keep));
  end if;

  -- lectures and lessons
  keep := '{}'; i := 0;
  for x in select * from jsonb_array_elements(coalesce(p_lessons, '[]')) loop
    i := i + 1; v_item := null;
    insert into lessons (id, course_id, position, title, body, video_url, resources, lab_id, exam_id, minutes,
                         unit_id, kind, slides_url, slides, transcript, takeaways, scheduled_at, release_at, lecturer_id, room)
    values (coalesce(nullif(x->>'id', '')::uuid, gen_random_uuid()), v_id, i, x->>'title', coalesce(x->>'body', ''), coalesce(x->>'video_url', ''),
            coalesce(x->>'resources', ''), coalesce(x->>'lab_id', ''), nullif(x->>'exam_id', '')::uuid, coalesce((x->>'minutes')::int, 10),
            nullif(x->>'unit_id', '')::uuid, coalesce(nullif(x->>'kind', ''), 'lesson'), coalesce(x->>'slides_url', ''), coalesce(x->>'slides', ''), coalesce(x->>'transcript', ''),
            coalesce(x->>'takeaways', ''), nullif(x->>'scheduled_at', '')::timestamptz, nullif(x->>'release_at', '')::timestamptz,
            nullif(x->>'lecturer_id', '')::uuid, coalesce(x->>'room', ''))
    on conflict (id) do update set position = excluded.position, title = excluded.title, body = excluded.body, video_url = excluded.video_url,
      resources = excluded.resources, lab_id = excluded.lab_id, exam_id = excluded.exam_id, minutes = excluded.minutes,
      unit_id      = case when x ? 'unit_id'      then excluded.unit_id      else lessons.unit_id end,
      kind         = case when x ? 'kind'         then excluded.kind         else lessons.kind end,
      slides_url   = case when x ? 'slides_url'   then excluded.slides_url   else lessons.slides_url end,
      slides       = case when x ? 'slides'       then excluded.slides       else lessons.slides end,
      transcript   = case when x ? 'transcript'   then excluded.transcript   else lessons.transcript end,
      takeaways    = case when x ? 'takeaways'    then excluded.takeaways    else lessons.takeaways end,
      scheduled_at = case when x ? 'scheduled_at' then excluded.scheduled_at else lessons.scheduled_at end,
      release_at   = case when x ? 'release_at'   then excluded.release_at   else lessons.release_at end,
      lecturer_id  = case when x ? 'lecturer_id'  then excluded.lecturer_id  else lessons.lecturer_id end,
      room         = case when x ? 'room'         then excluded.room         else lessons.room end
      where lessons.course_id = v_id
    returning id into v_item;
    if v_item is null then raise exception 'That lesson belongs to another course'; end if;
    keep := keep || v_item;
  end loop;
  delete from lessons where course_id = v_id and not (id = any(keep));

  -- assignments
  keep := '{}'; i := 0;
  for x in select * from jsonb_array_elements(coalesce(p_assignments, '[]')) loop
    i := i + 1; v_item := null;
    insert into assignments (id, course_id, position, title, instructions, due_date, points, published)
    values (coalesce(nullif(x->>'id', '')::uuid, gen_random_uuid()), v_id, i, x->>'title', coalesce(x->>'instructions', ''),
            nullif(x->>'due_date', '')::date, coalesce((x->>'points')::int, 10), coalesce((x->>'published')::boolean, true))
    on conflict (id) do update set position = excluded.position, title = excluded.title, instructions = excluded.instructions,
      due_date = excluded.due_date, points = excluded.points, published = excluded.published
      where assignments.course_id = v_id
    returning id into v_item;
    if v_item is null then raise exception 'That assignment belongs to another course'; end if;
    keep := keep || v_item;
  end loop;
  delete from assignments where course_id = v_id and not (id = any(keep));

  -- sections (left alone when p_sections is null)
  if p_sections is not null then
    delete from course_sections where course_id = v_id;
    insert into course_sections (course_id, section_id)
    select v_id, (s #>> '{}')::uuid from jsonb_array_elements(p_sections) s on conflict do nothing;
  end if;
  return v_id;
end $$;
revoke execute on function public.save_course_v2(jsonb, jsonb, jsonb, jsonb, jsonb) from public, anon;
grant execute on function public.save_course_v2(jsonb, jsonb, jsonb, jsonb, jsonb) to authenticated;

-- The older entry point: same checks, keeps units and lecture fields as they are
create or replace function public.save_course(p_course jsonb, p_lessons jsonb, p_assignments jsonb) returns uuid
language sql security definer set search_path = public as $$
  select public.save_course_v2(p_course, null, p_lessons, p_assignments, null)
$$;

-- The outline of a course: every lecture's title, unit, time and room, with "open" saying whether its
-- content may be read now. Lectures that are not open yet show only these few facts, never their content.
create or replace function public.course_outline(p_course uuid)
returns table (id uuid, unit_id uuid, pos int, title text, kind text, minutes int, scheduled_at timestamptz,
               release_at timestamptz, room text, lecturer_id uuid, open boolean)
language sql stable security definer set search_path = public as $$
  select l.id, l.unit_id, l.position, l.title, l.kind, l.minutes, l.scheduled_at, l.release_at, l.room, l.lecturer_id,
         public.staff_of_course(l.course_id) or l.release_at is null or l.release_at <= now()
  from lessons l
  where l.course_id = p_course and auth.uid() is not null and public.course_visible(p_course)
  order by l.position
$$;
revoke execute on function public.course_outline(uuid) from public, anon;
grant execute on function public.course_outline(uuid) to authenticated;

-- Lectures given between two times in every course this person may see: the timetable
create or replace function public.lecture_timetable(p_from timestamptz, p_to timestamptz)
returns table (course_id uuid, course_title text, course_code text, color text, subject_id text, lesson_id uuid, title text,
               kind text, minutes int, scheduled_at timestamptz, room text, open boolean)
language sql stable security definer set search_path = public as $$
  select c.id, c.title, c.code, c.color, c.subject_id, l.id, l.title, l.kind, l.minutes, l.scheduled_at, l.room,
         public.staff_of_course(c.id) or l.release_at is null or l.release_at <= now()
  from lessons l join courses c on c.id = l.course_id
  where auth.uid() is not null and l.scheduled_at >= p_from and l.scheduled_at < p_to
    and p_to - p_from <= interval '62 days'
    and (c.school_id is null or c.school_id = public.my_school() or public.is_admin())
    and public.course_visible(c.id)
  order by l.scheduled_at
  limit 500
$$;
revoke execute on function public.lecture_timetable(timestamptz, timestamptz) from public, anon;
grant execute on function public.lecture_timetable(timestamptz, timestamptz) to authenticated;

-- The names of a course's instructor and lecturers (teachers), for anyone who may see the course
create or replace function public.course_teacher_names(p_course uuid) returns table (id uuid, full_name text)
language sql stable security definer set search_path = public as $$
  select p.id, coalesce(nullif(p.full_name, ''), p.username) from profiles p
  where auth.uid() is not null and public.course_visible(p_course) and p.role in ('teacher', 'admin', 'educator')
    and (p.id = (select instructor_id from courses where id = p_course)
         or p.id in (select lecturer_id from lessons where course_id = p_course and lecturer_id is not null))
$$;
revoke execute on function public.course_teacher_names(uuid) from public, anon;
grant execute on function public.course_teacher_names(uuid) to authenticated;

grant execute on function public.course_visible(uuid), public.lesson_open(uuid), public.lesson_course(uuid) to authenticated;

-- ---------- Live updates for the new tables (see 20261216120000_askolar_live.sql) ----------
do $$
declare t text; pub record;
begin
  select * into pub from pg_publication where pubname = 'supabase_realtime';
  if not found or pub.puballtables then return; end if;
  foreach t in array array['lecture_questions', 'course_announcements', 'lessons', 'course_units'] loop
    if to_regclass('public.' || t) is not null and not exists (
      select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;

-- >>> 20261220120000_askolar_pilot.sql
-- =====================================================================
-- Askolar v3, phase 10: pilot schools. Safe to run again.
--
--  • A school or an account can be marked as a demo (is_demo), and the site labels it everywhere.
--  • Only the Askolar team, or the server, can set or remove the mark. A real school can never be turned into
--    a demo by its own admins, and a demo can never pass as a real school.
--  • This file adds no demo data. The demo schools are in supabase/demo/ and are loaded by hand only.
-- =====================================================================

alter table public.schools  add column if not exists is_demo boolean not null default false;
alter table public.profiles add column if not exists is_demo boolean not null default false;
create index if not exists schools_demo  on public.schools (id)  where is_demo;
create index if not exists profiles_demo on public.profiles (id) where is_demo;

-- Security invoker on purpose: current_user is the caller for a direct change from the browser
-- (the same way protect_independent works).
create or replace function public.guard_demo_mark() returns trigger
language plpgsql security invoker set search_path = public as $$
begin
  if current_user in ('authenticated', 'anon') and not public.is_platform_admin()
     and new.is_demo is distinct from (case when tg_op = 'INSERT' then false else old.is_demo end) then
    raise exception 'Only the Askolar team can mark a demo';
  end if;
  return new;
end $$;
revoke execute on function public.guard_demo_mark() from public, anon, authenticated;
drop trigger if exists schools_demo_guard on public.schools;
create trigger schools_demo_guard before insert or update on public.schools
  for each row execute function public.guard_demo_mark();
drop trigger if exists profiles_demo_guard on public.profiles;
create trigger profiles_demo_guard before insert or update on public.profiles
  for each row execute function public.guard_demo_mark();

-- ---------- The Askolar team's numbers count real schools and people only ----------
create or replace function public.platform_stats() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not is_platform_admin() then raise exception 'Admins only'; end if;
  return jsonb_build_object(
    'users', (select jsonb_object_agg(role, n) from (select role, count(*) n from profiles where not is_demo group by role) x),
    'schools', (select count(*) from schools where status = 'active' and not is_demo),
    'demo_schools', (select count(*) from schools where is_demo),
    'school_requests', (select count(*) from school_requests where status = 'new'),
    'tutors_listed', (select count(*) from tutor_profiles where status = 'approved'),
    'tutors_waiting', (select count(*) from tutor_profiles where status = 'submitted'),
    'reports_open', (select count(*) from reports where status = 'open'),
    'pending', (select count(*) from profiles where role = 'pending'),
    'active_week', (select count(distinct l.user_id) from lab_progress l join profiles p on p.id = l.user_id where l.last_at > now() - interval '7 days' and not p.is_demo),
    'labs_completed', (select count(*) from lab_progress l join profiles p on p.id = l.user_id where l.completed and not p.is_demo),
    'classes', (select count(*) from classes c where not c.archived and not exists (select 1 from schools s where s.id = c.school_id and s.is_demo)),
    'tutor_requests', (select count(*) from tutor_requests where created_at > now() - interval '30 days'));
end $$;

notify pgrst, 'reload schema';

-- >>> 20261221120000_askolar_community.sql
-- =====================================================================
-- Askolar v3, phase 11: the community feed, on the clubs and groups that already exist. Safe to run again.
--
--  • People join a club: at once, by asking its leaders, or only when a leader adds them (join_rule).
--    A school's club is for people of that school. Groups with no school are for students and teachers.
--  • Members write posts and questions and comment; leaders also post announcements and events.
--  • Who reads: members read everything; others of the same school see announcements and events; a visitor sees
--    only the announcements and events a leader made public, never who wrote, joined, liked or commented.
--  • A child's name is shortened for people outside their school (display_name, as everywhere).
--  • Leaders, the school's teachers and the Askolar team can hide a post or comment (the author is told, and it is
--    written in the audit log). Reports about a club's post go to the club's own school.
--  • Phone numbers and email addresses are refused in posts and comments, to keep children safe.
-- Stories (blog_posts) and notices (news) stay as they are; the feed page shows them together with these posts.
-- =====================================================================

alter table public.communities add column if not exists join_rule text not null default 'ask';
do $$ begin
  alter table public.communities add constraint communities_join_rule check (join_rule in ('open', 'ask', 'closed'));
exception when duplicate_object then null; end $$;

-- ---------- What a person may do in a club: 0 nothing, 1 read announcements and events, 2 take part, 3 lead and moderate ----------
create or replace function public.community_access(p_community uuid) returns int
language sql stable security definer set search_path = public as $$
  select coalesce((
    select case
      when public.is_platform_admin() or public.staff_in(c.school_id) then 3
      when c.school_id is not null and c.school_id is distinct from me.school_id then 0   -- a school's club is for its own people
      when m.role = 'leader' then 3
      when m.role = 'member' then 2
      when c.school_id is not null and c.visibility in ('public', 'school') then 1
      when c.school_id is null and c.visibility = 'public' and me.role in ('student', 'teacher', 'educator') then 1
      else 0 end
    from communities c join profiles me on me.id = auth.uid() and me.role <> 'pending'
    left join community_members m on m.community_id = c.id and m.user_id = me.id
    where c.id = p_community), 0)
$$;

-- ---------- Members ----------
create or replace function public.may_join_community(p_community uuid, p_user uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from communities c, profiles p where c.id = p_community and p.id = p_user and (p.role = 'admin'
    or (c.school_id is not null and p.school_id = c.school_id and p.role in ('student', 'teacher'))
    or (c.school_id is null and p.role in ('student', 'teacher', 'educator'))))
$$;
create or replace function public.guard_community_member() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if not public.may_join_community(new.community_id, new.user_id) then raise exception 'This club is only for people of its school'; end if;
  return new;
end $$;
drop trigger if exists community_members_guard on public.community_members;
create trigger community_members_guard before insert on public.community_members for each row execute function public.guard_community_member();

create table if not exists public.community_requests (
  community_id uuid not null references public.communities on delete cascade,
  user_id      uuid not null references public.profiles on delete cascade,
  created_at   timestamptz not null default now(),
  primary key (community_id, user_id)
);
alter table public.community_requests enable row level security;
drop policy if exists "community requests read" on public.community_requests;
create policy "community requests read" on public.community_requests for select using (user_id = auth.uid() or public.community_access(community_id) = 3);
revoke all on public.community_requests from anon, authenticated;   -- changed only through the functions below
grant select on public.community_requests to authenticated;
grant all on public.community_requests to service_role;

-- Whoever makes a club leads it (school admins and the Askolar team make clubs: see "communities create")
create or replace function public.community_first_leader() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is not null and public.may_join_community(new.id, auth.uid()) then
    insert into community_members (community_id, user_id, role) values (new.id, auth.uid(), 'leader') on conflict do nothing;
  end if;
  return new;
end $$;
drop trigger if exists communities_first_leader on public.communities;
create trigger communities_first_leader after insert on public.communities for each row execute function public.community_first_leader();

-- A person who leaves a school also leaves its clubs
create or replace function public.leave_school_communities() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if old.school_id is not null and new.school_id is distinct from old.school_id and new.role <> 'admin' then
    delete from community_members m using communities c where c.id = m.community_id and m.user_id = new.id and c.school_id = old.school_id;
    delete from community_requests r using communities c where c.id = r.community_id and r.user_id = new.id and c.school_id = old.school_id;
  end if;
  return new;
end $$;
drop trigger if exists profiles_leave_communities on public.profiles;
create trigger profiles_leave_communities after update of school_id on public.profiles for each row execute function public.leave_school_communities();

create or replace function public.join_community(p_community uuid) returns text
language plpgsql security definer set search_path = public as $$
declare c communities;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into c from communities where id = p_community and status = 'active';
  if c.id is null or c.visibility = 'members' or not public.may_join_community(p_community, auth.uid()) then raise exception 'This club is only for people of its school'; end if;
  if public.is_community_member(p_community) then return 'member'; end if;
  if c.join_rule = 'open' then
    insert into community_members (community_id, user_id) values (p_community, auth.uid()) on conflict do nothing;
    delete from community_requests where community_id = p_community and user_id = auth.uid();
    return 'member';
  elsif c.join_rule = 'ask' then
    insert into community_requests (community_id, user_id) values (p_community, auth.uid()) on conflict do nothing;
    if found then
      perform notify(m.user_id, 'community.request', 'Someone asked to join ' || left(c.name, 120), display_name(auth.uid()), '#community/' || c.slug)
        from community_members m where m.community_id = c.id and m.role = 'leader';
    end if;
    return 'asked';
  end if;
  raise exception 'Only the club''s leaders can add people';
end $$;

create or replace function public.leave_community(p_community uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  if exists (select 1 from community_members where community_id = p_community and user_id = auth.uid() and role = 'leader')
     and not exists (select 1 from community_members where community_id = p_community and user_id <> auth.uid() and role = 'leader') then
    raise exception 'A club needs a leader. Make someone else a leader first.';
  end if;
  delete from community_members where community_id = p_community and user_id = auth.uid();
  delete from community_requests where community_id = p_community and user_id = auth.uid();
end $$;

-- Leaders: accept or decline a request, remove a member, make or unmake a leader
create or replace function public.set_community_member(p_community uuid, p_user uuid, p_action text) returns void
language plpgsql security definer set search_path = public as $$
declare c communities;
begin
  if public.community_access(p_community) < 3 then raise exception 'Only the club''s leaders can do this'; end if;
  select * into c from communities where id = p_community;
  if p_action in ('accept', 'decline') then
    delete from community_requests where community_id = p_community and user_id = p_user;
    if not found then raise exception 'That request is no longer open'; end if;
    if p_action = 'accept' then
      insert into community_members (community_id, user_id) values (p_community, p_user) on conflict do nothing;
      perform notify(p_user, 'community.joined', 'You are now a member of ' || left(c.name, 150), '', '#community/' || c.slug);
    end if;
  elsif p_action in ('leader', 'member', 'remove') then
    if not exists (select 1 from community_members where community_id = p_community and user_id = p_user) then raise exception 'That person is not a member'; end if;
    if p_action <> 'leader' and exists (select 1 from community_members where community_id = p_community and user_id = p_user and role = 'leader')
       and not exists (select 1 from community_members where community_id = p_community and user_id <> p_user and role = 'leader') then
      raise exception 'A club needs a leader. Make someone else a leader first.';
    end if;
    if p_action = 'remove' then delete from community_members where community_id = p_community and user_id = p_user;
    else update community_members set role = p_action where community_id = p_community and user_id = p_user; end if;
  else raise exception 'Unknown action'; end if;
  perform audit('community.' || p_action, 'community', p_community::text, jsonb_build_object('user_id', p_user, 'name', c.name), c.school_id);
end $$;

-- The people of a club, for its leaders only (everyone else sees a number)
create or replace function public.community_people(p_community uuid)
returns table (user_id uuid, name text, grade text, account text, role text, asked boolean, since timestamptz)
language sql stable security definer set search_path = public as $$
  select p.id, display_name(p.id), p.grade, p.role, m.role, false, m.joined_at from community_members m join profiles p on p.id = m.user_id
   where m.community_id = p_community and public.community_access(p_community) = 3
  union all
  select p.id, display_name(p.id), p.grade, p.role, '', true, r.created_at from community_requests r join profiles p on p.id = r.user_id
   where r.community_id = p_community and public.community_access(p_community) = 3
  order by 6 desc, 5, 2
$$;

-- A school's admins already make and delete its clubs; they can edit them too. Nobody moves a club to another school.
drop policy if exists "communities school admin update" on public.communities;
create policy "communities school admin update" on public.communities for update to authenticated
  using (public.has_school_role(school_id, array['school_admin'])) with check (public.has_school_role(school_id, array['school_admin']));
create or replace function public.guard_community_school() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is not null and not public.is_platform_admin() then new.school_id := old.school_id; end if;
  return new;
end $$;
drop trigger if exists communities_school_guard on public.communities;
create trigger communities_school_guard before update on public.communities for each row execute function public.guard_community_school();

-- What the club's page and the list need to know about me and the club
create or replace function public.community_status(p_ids uuid[] default null)
returns table (id uuid, members int, access int, role text, asked boolean, can_join boolean)
language sql stable security definer set search_path = public as $$
  select c.id, (select count(*)::int from community_members m where m.community_id = c.id), public.community_access(c.id),
    (select m.role from community_members m where m.community_id = c.id and m.user_id = auth.uid()),
    exists (select 1 from community_requests r where r.community_id = c.id and r.user_id = auth.uid()),
    auth.uid() is not null and c.join_rule <> 'closed' and c.visibility <> 'members' and public.may_join_community(c.id, auth.uid())
  from communities c where c.status = 'active' and (p_ids is null or c.id = any(p_ids)) and (c.visibility = 'public' or public.community_access(c.id) > 0)
$$;

-- ---------- Posts, comments and likes ----------
create table if not exists public.community_posts (
  id           uuid primary key default gen_random_uuid(),
  community_id uuid not null references public.communities on delete cascade,
  author_id    uuid references public.profiles on delete cascade default auth.uid(),
  kind         text not null default 'post' check (kind in ('post', 'question', 'announcement', 'event')),
  title        text not null default '' check (length(title) <= 140),
  body         text not null default '' check (length(body) <= 5000),
  starts_at    timestamptz,
  ends_at      timestamptz,
  place        text not null default '' check (length(place) <= 120),
  is_public    boolean not null default false,          -- announcements and events only: visitors may read it
  pinned       boolean not null default false,
  locked       boolean not null default false,          -- no more comments
  hidden       boolean not null default false,
  created_at   timestamptz not null default now(),
  edited_at    timestamptz,
  constraint community_posts_text check (length(trim(title)) + length(trim(body)) > 0),
  constraint community_posts_event check ((kind = 'event') = (starts_at is not null) and (ends_at is null or ends_at >= starts_at)),
  constraint community_posts_public check (not is_public or kind in ('announcement', 'event'))
);
create index if not exists community_posts_list on public.community_posts (community_id, created_at desc);
create index if not exists community_posts_events on public.community_posts (starts_at) where kind = 'event';
create table if not exists public.community_comments (
  id         uuid primary key default gen_random_uuid(),
  post_id    uuid not null references public.community_posts on delete cascade,
  author_id  uuid references public.profiles on delete cascade default auth.uid(),
  body       text not null check (length(trim(body)) between 1 and 2000),
  hidden     boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists community_comments_post on public.community_comments (post_id, created_at);
create table if not exists public.community_likes (       -- for an event it means "I am going"
  post_id    uuid not null references public.community_posts on delete cascade,
  user_id    uuid not null references public.profiles on delete cascade default auth.uid(),
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);

-- Ethiopian phone numbers and email addresses
create or replace function public.has_contact_details(p text) returns boolean
language sql immutable as $$
  select coalesce(p, '') ~* '[a-z0-9._%+-]+@[a-z0-9-]+\.[a-z]{2,}' or coalesce(p, '') ~ '(\+?251|(^|[^0-9.])0)[ .-]?[79]([ .-]?[0-9]){8}([^0-9]|$)'
$$;

create or replace function public.guard_community_post() returns trigger
language plpgsql security definer set search_path = public as $$
declare a int := public.community_access(new.community_id);
begin
  if auth.uid() is null then return new; end if;   -- the server (for example the demo loader)
  if tg_op = 'INSERT' then
    if has_contact_details(new.title || ' ' || new.body || ' ' || new.place) then raise exception 'Please do not share phone numbers or email addresses here'; end if;
    new.author_id := auth.uid(); new.created_at := now(); new.edited_at := null; new.hidden := false; new.locked := false;
    if a < 2 then raise exception 'Join the club to post in it'; end if;
    if a < 3 and new.kind in ('announcement', 'event') then raise exception 'Only the club''s leaders can post announcements and events'; end if;
    if a < 3 then new.pinned := false; new.is_public := false; end if;
    if (select count(*) from community_posts where author_id = auth.uid() and created_at > now() - interval '1 hour') >= 20 then
      raise exception 'You have posted many times in the last hour. Please wait a little.';
    end if;
    return new;
  end if;
  new.id := old.id; new.community_id := old.community_id; new.author_id := old.author_id; new.created_at := old.created_at; new.kind := old.kind; new.edited_at := old.edited_at;
  if coalesce(current_setting('askolar.moderate', true), '') <> '1' then new.hidden := old.hidden; end if;   -- only through moderate_community, which records it
  if a < 3 then new.pinned := old.pinned; new.locked := old.locked; new.is_public := old.is_public; end if;
  if old.author_id is distinct from auth.uid() then   -- a leader may pin, lock and publish, but not rewrite someone's words
    new.title := old.title; new.body := old.body; new.starts_at := old.starts_at; new.ends_at := old.ends_at; new.place := old.place;
  elsif (new.title, new.body, new.place) is distinct from (old.title, old.body, old.place) then
    if has_contact_details(new.title || ' ' || new.body || ' ' || new.place) then raise exception 'Please do not share phone numbers or email addresses here'; end if;
    new.edited_at := now();
  end if;
  return new;
end $$;
drop trigger if exists community_posts_guard on public.community_posts;
create trigger community_posts_guard before insert or update on public.community_posts for each row execute function public.guard_community_post();

create or replace function public.guard_community_comment() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then return new; end if;
  if has_contact_details(new.body) then raise exception 'Please do not share phone numbers or email addresses here'; end if;
  new.author_id := auth.uid(); new.created_at := now(); new.hidden := false;
  if (select count(*) from community_comments where author_id = auth.uid() and created_at > now() - interval '1 hour') >= 60 then
    raise exception 'You have commented many times in the last hour. Please wait a little.';
  end if;
  return new;
end $$;
drop trigger if exists community_comments_guard on public.community_comments;
create trigger community_comments_guard before insert on public.community_comments for each row execute function public.guard_community_comment();

-- What this person may do with one post: 0 nothing, 1 read it, 2 read the replies and answer, 3 moderate
create or replace function public.community_post_access(p_post uuid) returns int
language sql stable security definer set search_path = public as $$
  select coalesce((select case when x.a = 3 then 3 when p.hidden then case when p.author_id = auth.uid() and x.a > 0 then 1 else 0 end
      when x.a = 2 then 2 when x.a = 1 and p.kind in ('announcement', 'event') then 1 else 0 end
    from community_posts p, lateral (select public.community_access(p.community_id) a) x where p.id = p_post), 0)
$$;

alter table public.community_posts    enable row level security;
alter table public.community_comments enable row level security;
alter table public.community_likes    enable row level security;
drop policy if exists "community posts read" on public.community_posts;
create policy "community posts read" on public.community_posts for select to authenticated
  using (public.community_access(community_id) = 3 or (not hidden and public.community_access(community_id) = 2)
    or (not hidden and kind in ('announcement', 'event') and public.community_access(community_id) = 1) or (author_id = auth.uid() and public.community_access(community_id) > 0));
drop policy if exists "community posts add" on public.community_posts;
create policy "community posts add" on public.community_posts for insert to authenticated
  with check (author_id = auth.uid() and public.community_access(community_id) >= 2 and exists (select 1 from communities c where c.id = community_id and c.status = 'active'));
drop policy if exists "community posts change" on public.community_posts;
create policy "community posts change" on public.community_posts for update to authenticated
  using ((author_id = auth.uid() and not hidden and public.community_access(community_id) >= 2) or public.community_access(community_id) = 3)
  with check ((author_id = auth.uid() and public.community_access(community_id) >= 2) or public.community_access(community_id) = 3);
drop policy if exists "community posts remove" on public.community_posts;
create policy "community posts remove" on public.community_posts for delete to authenticated using (author_id = auth.uid() or public.community_access(community_id) = 3);

drop policy if exists "community comments read" on public.community_comments;
create policy "community comments read" on public.community_comments for select to authenticated
  using (public.community_post_access(post_id) = 3 or (public.community_post_access(post_id) = 2 and (not hidden or author_id = auth.uid())));
drop policy if exists "community comments add" on public.community_comments;
create policy "community comments add" on public.community_comments for insert to authenticated
  with check (author_id = auth.uid() and public.community_post_access(post_id) >= 2
    and exists (select 1 from community_posts p join communities c on c.id = p.community_id where p.id = post_id and not p.hidden and c.status = 'active' and (not p.locked or public.community_access(c.id) = 3)));
drop policy if exists "community comments remove" on public.community_comments;
create policy "community comments remove" on public.community_comments for delete to authenticated using (author_id = auth.uid() or public.community_post_access(post_id) = 3);

drop policy if exists "community likes own" on public.community_likes;
create policy "community likes own" on public.community_likes for select to authenticated using (user_id = auth.uid());
drop policy if exists "community likes add" on public.community_likes;
create policy "community likes add" on public.community_likes for insert to authenticated with check (user_id = auth.uid() and public.community_post_access(post_id) >= 1);
drop policy if exists "community likes remove" on public.community_likes;
create policy "community likes remove" on public.community_likes for delete to authenticated using (user_id = auth.uid());

revoke all on public.community_posts, public.community_comments, public.community_likes from anon, authenticated;
grant select, insert, update, delete on public.community_posts to authenticated;
grant select, insert, delete on public.community_comments, public.community_likes to authenticated;
grant all on public.community_posts, public.community_comments, public.community_likes to service_role;

-- ---------- Reading the feed ----------
-- Without p_community: my school's clubs and the clubs I am in. The database decides what each person gets.
create or replace function public.community_feed(p_community uuid default null, p_kinds text[] default null, p_post uuid default null, p_before timestamptz default null, p_limit int default 30)
returns table (id uuid, community_id uuid, club text, slug text, kind text, title text, body text, starts_at timestamptz, ends_at timestamptz, place text, is_public boolean, pinned boolean, locked boolean,
  hidden boolean, created_at timestamptz, edited_at timestamptz, author text, author_staff boolean, mine boolean, likes int, liked boolean, comments int, access int)
language sql stable security definer set search_path = public as $$
  with c as materialized (select k.id, k.name, k.slug, public.community_access(k.id) a from communities k
      where k.status = 'active' and (k.id = p_community or (p_community is null and (p_post is not null or k.school_id = public.my_school() or public.is_community_member(k.id)))))
  select p.id, c.id, c.name, c.slug, p.kind, p.title, p.body, p.starts_at, p.ends_at, p.place, p.is_public, p.pinned, p.locked, p.hidden, p.created_at, p.edited_at,
    display_name(p.author_id), coalesce(u.role in ('teacher', 'admin', 'educator'), false), p.author_id = auth.uid(),
    (select count(*)::int from community_likes l where l.post_id = p.id), exists (select 1 from community_likes l where l.post_id = p.id and l.user_id = auth.uid()),
    case when c.a >= 2 then (select count(*)::int from community_comments x where x.post_id = p.id and not x.hidden) else 0 end, c.a
  from community_posts p join c on c.id = p.community_id and c.a > 0 left join profiles u on u.id = p.author_id
  where auth.uid() is not null and (p_kinds is null or p.kind = any(p_kinds)) and (p_post is null or p.id = p_post) and (p_before is null or p.created_at < p_before)
    and (c.a >= 2 or p.kind in ('announcement', 'event')) and (not p.hidden or c.a = 3 or p.author_id = auth.uid())
  order by (p_community is not null and p.pinned) desc, p.created_at desc limit least(greatest(coalesce(p_limit, 30), 1), 100)
$$;
create or replace function public.community_thread(p_post uuid)
returns table (id uuid, body text, created_at timestamptz, hidden boolean, author text, author_staff boolean, mine boolean)
language sql stable security definer set search_path = public as $$
  select x.id, x.body, x.created_at, x.hidden, display_name(x.author_id), coalesce(u.role in ('teacher', 'admin', 'educator'), false), x.author_id = auth.uid()
  from community_comments x left join profiles u on u.id = x.author_id
  where x.post_id = p_post and public.community_post_access(p_post) >= 2 and (not x.hidden or x.author_id = auth.uid() or public.community_post_access(p_post) = 3)
  order by x.created_at limit 500
$$;
-- For anyone, logged in or not: what a public club chose to show. No names, no numbers of people.
create or replace function public.community_public(p_community uuid)
returns table (id uuid, kind text, title text, body text, starts_at timestamptz, ends_at timestamptz, place text, created_at timestamptz)
language sql stable security definer set search_path = public as $$
  select p.id, p.kind, p.title, p.body, p.starts_at, p.ends_at, p.place, p.created_at from community_posts p join communities c on c.id = p.community_id
  where c.id = p_community and c.status = 'active' and c.visibility = 'public' and p.is_public and not p.hidden
  order by p.created_at desc limit 20
$$;

-- ---------- Moderation ----------
create or replace function public.moderate_community(p_type text, p_id uuid, p_hidden boolean, p_reason text default '') returns void
language plpgsql security definer set search_path = public as $$
declare p community_posts; x community_comments; c communities; who uuid;
begin
  if p_type = 'community_comment' then select * into x from community_comments where id = p_id; end if;
  select * into p from community_posts where id = case p_type when 'community_comment' then x.post_id when 'community_post' then p_id end;
  if p.id is null or public.community_access(p.community_id) < 3 then raise exception 'Only the club''s leaders and the school''s teachers can do this'; end if;
  select * into c from communities where id = p.community_id;
  who := case p_type when 'community_comment' then x.author_id else p.author_id end;
  if p_type = 'community_comment' then update community_comments set hidden = p_hidden where id = p_id;
  else
    perform set_config('askolar.moderate', '1', true);
    update community_posts set hidden = p_hidden where id = p_id;
    perform set_config('askolar.moderate', '', true);
  end if;
  perform audit(case when p_hidden then 'community.hide' else 'community.show' end, p_type, p_id::text, jsonb_build_object('owner', who, 'reason', left(coalesce(p_reason, ''), 300)), c.school_id);
  if p_hidden and who is distinct from auth.uid() then
    perform notify(who, 'community.hidden', 'Something you wrote in ' || left(c.name, 120) || ' was hidden', left(coalesce(nullif(trim(p_reason), ''), 'Talk to a club leader or a teacher if you have a question.'), 500), '#community/' || c.slug);
  end if;
end $$;

alter table public.reports drop constraint if exists reports_target_type_check;
alter table public.reports add constraint reports_target_type_check
  check (target_type in ('blog_post','blog_comment','class_post','post_comment','profile','lab_report','project','tutor_profile','tutor_message','tutor_request','community_post','community_comment','other'));
-- A report about a club goes to the club's school, wherever the person who reports is; and only about something they can see
create or replace function public.route_community_report() returns trigger
language plpgsql security definer set search_path = public as $$
declare pid uuid;
begin
  if new.target_type not in ('community_post', 'community_comment') then return new; end if;
  begin pid := new.target_id::uuid; exception when others then raise exception 'That post no longer exists'; end;
  if new.target_type = 'community_comment' then select post_id into pid from community_comments where id = pid; end if;
  if pid is null or public.community_post_access(pid) = 0 then raise exception 'That post no longer exists'; end if;
  select c.school_id, '#community/' || c.slug || '/' || p.id into new.school_id, new.target_link from community_posts p join communities c on c.id = p.community_id where p.id = pid;
  return new;
end $$;
drop trigger if exists reports_community on public.reports;
create trigger reports_community before insert on public.reports for each row execute function public.route_community_report();

-- ---------- Notifications ----------
create or replace function public.notify_community_post() returns trigger
language plpgsql security definer set search_path = public as $$
declare c communities;
begin
  if new.kind not in ('announcement', 'event') or auth.uid() is null then return new; end if;
  select * into c from communities where id = new.community_id;
  insert into notifications (user_id, kind, title, body, link)
  select m.user_id, 'community.' || new.kind, left(c.name || ': ' || coalesce(nullif(new.title, ''), new.kind), 200), left(regexp_replace(new.body, '\s+', ' ', 'g'), 1000), '#community/' || c.slug || '/' || new.id
  from community_members m where m.community_id = new.community_id and m.user_id is distinct from new.author_id limit 5000;
  return new;
end $$;
drop trigger if exists community_posts_notify on public.community_posts;
create trigger community_posts_notify after insert on public.community_posts for each row execute function public.notify_community_post();
create or replace function public.notify_community_comment() returns trigger
language plpgsql security definer set search_path = public as $$
declare p community_posts; c communities;
begin
  if auth.uid() is null then return new; end if;
  select * into p from community_posts where id = new.post_id;
  select * into c from communities where id = p.community_id;
  if p.author_id is distinct from new.author_id then
    perform notify(p.author_id, 'community.comment', 'New reply in ' || left(c.name, 150), left(new.body, 140), '#community/' || c.slug || '/' || p.id);
  end if;
  return new;
end $$;
drop trigger if exists community_comments_notify on public.community_comments;
create trigger community_comments_notify after insert on public.community_comments for each row execute function public.notify_community_comment();

-- ---------- Permissions ----------
revoke execute on function public.join_community(uuid), public.leave_community(uuid), public.set_community_member(uuid, uuid, text), public.community_people(uuid),
  public.community_feed(uuid, text[], uuid, timestamptz, int), public.community_thread(uuid), public.moderate_community(text, uuid, boolean, text) from public, anon;
grant execute on function public.join_community(uuid), public.leave_community(uuid), public.set_community_member(uuid, uuid, text), public.community_people(uuid),
  public.community_feed(uuid, text[], uuid, timestamptz, int), public.community_thread(uuid), public.moderate_community(text, uuid, boolean, text) to authenticated, service_role;
grant execute on function public.community_status(uuid[]), public.community_public(uuid), public.community_access(uuid), public.community_post_access(uuid) to anon, authenticated, service_role;
revoke execute on function public.may_join_community(uuid, uuid), public.guard_community_school(), public.guard_community_member(), public.community_first_leader(), public.leave_school_communities(), public.guard_community_post(),
  public.guard_community_comment(), public.route_community_report(), public.notify_community_post(), public.notify_community_comment() from public, anon, authenticated;

-- ---------- Live updates (see 20261216120000_askolar_live.sql) ----------
do $$
declare t text; pub record;
begin
  select * into pub from pg_publication where pubname = 'supabase_realtime';
  if not found or pub.puballtables then return; end if;
  foreach t in array array['community_posts', 'community_comments'] loop
    if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;
notify pgrst, 'reload schema';

-- >>> 20261222120000_askolar_competitions.sql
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

-- >>> 20261223120000_askolar_tutor_courses.sql
-- =====================================================================
-- Askolar Tutor courses (phase 13). Run after 20261222120000_askolar_competitions.sql. Safe to run again.
-- A tutor builds a course with the same weeks, lectures, theatre, notes, questions and timetable as a school course.
--  • courses.tutor_id says the course is a tutor's. The database sets it; nobody can give it away or take it.
--  • Only the tutor (while not paused) and the Askolar team run it. Only students with an active place can open it,
--    and only while the Askolar team lists the tutor: pausing a tutor closes their courses at once.
--  • A place: the student (or a linked parent) asks and the tutor accepts, or the tutor invites a student whose
--    request for sessions they accepted and the student says yes. The student, a linked parent or the tutor can end it.
--  • Visitors see a course's description and titles, never its content or who is in it.
--  • Online only: in-person sessions stay with the parents' requests. No payments of any kind.
-- =====================================================================

alter table public.courses add column if not exists tutor_id uuid references public.profiles on delete cascade;
create index if not exists courses_tutor on public.courses (tutor_id) where tutor_id is not null;

-- ---------- Places ----------
create table if not exists public.course_members (
  course_id     uuid not null references public.courses on delete cascade,
  user_id       uuid not null references public.profiles on delete cascade,
  status        text not null check (status in ('requested', 'invited', 'active', 'declined', 'left', 'removed', 'stopped')),
                -- declined: no to a request or an invitation · left: by the student · removed: by the tutor · stopped: by a linked parent
  note          text not null default '' check (length(note) <= 500),
  agreed_at     timestamptz,                                              -- the safety rules were read (by the student or a parent)
  changed_by    uuid references public.profiles on delete set null,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  primary key (course_id, user_id)
);
create index if not exists course_members_user on public.course_members (user_id, status);

-- ---------- Who runs and who may open a tutor's course ----------
-- this tutor is listed by the Askolar team (their students may open the courses)
create or replace function public.tutor_is_open(p_tutor uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from tutor_profiles t join profiles p on p.id = t.user_id where t.user_id = p_tutor and t.status = 'approved' and p.role = 'tutor')
$$;
-- the person logged in is a tutor the Askolar team has not paused
create or replace function public.tutor_not_paused() returns boolean
language sql stable security definer set search_path = public as $$
  select public.is_tutor() and not exists (select 1 from tutor_profiles where user_id = auth.uid() and status = 'suspended')
$$;
create or replace function public.staff_of_course(p_course uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from courses c where c.id = p_course
    and (public.staff_in(c.school_id)
         or (c.tutor_id is null and c.created_by = auth.uid() and public.is_teacher_role())
         or (c.tutor_id = auth.uid() and public.tutor_not_paused())))
$$;
create or replace function public.course_visible(p_course uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select public.staff_of_course(p_course) or exists (
    select 1 from courses c where c.id = p_course and c.published and c.tutor_id is null
      and (c.school_id is null or c.school_id = public.my_school())
      and (not exists (select 1 from course_sections cs where cs.course_id = c.id)
           or public.staff_in(c.school_id)
           or exists (select 1 from course_sections cs join section_members sm on sm.section_id = cs.section_id
                      where cs.course_id = c.id and sm.user_id = auth.uid())))
  or exists (
    select 1 from courses c join course_members m on m.course_id = c.id and m.user_id = auth.uid() and m.status = 'active'
    where c.id = p_course and c.published and c.tutor_id is not null and public.tutor_is_open(c.tutor_id))
$$;
-- announcements go to the students with a place
create or replace function public.course_students(p_course uuid) returns setof uuid
language sql stable security definer set search_path = public as $$
  select p.id from courses c join profiles p on p.role = 'student'
  where c.id = p_course and c.published and c.school_id is not null and p.school_id = c.school_id
    and (not exists (select 1 from course_sections cs where cs.course_id = c.id)
         or exists (select 1 from course_sections cs join section_members sm on sm.section_id = cs.section_id where cs.course_id = c.id and sm.user_id = p.id))
  union
  select distinct lp.user_id from courses c join lesson_progress lp on lp.course_id = c.id
  where c.id = p_course and c.published and c.school_id is null and c.tutor_id is null
  union
  select m.user_id from courses c join course_members m on m.course_id = c.id and m.status = 'active'
  where c.id = p_course and c.published and c.tutor_id is not null
$$;
revoke execute on function public.course_students(uuid) from public, anon, authenticated;

create or replace function public.course_teacher_names(p_course uuid) returns table (id uuid, full_name text)
language sql stable security definer set search_path = public as $$
  select p.id, coalesce(nullif(p.full_name, ''), p.username) from profiles p
  where auth.uid() is not null and public.course_visible(p_course) and p.role in ('teacher', 'admin', 'educator', 'tutor')
    and (p.id in (select unnest(array[c.instructor_id, c.tutor_id]) from courses c where c.id = p_course)
         or p.id in (select lecturer_id from lessons where course_id = p_course and lecturer_id is not null))
$$;
revoke execute on function public.course_teacher_names(uuid) from public, anon;
grant execute on function public.course_teacher_names(uuid) to authenticated;

-- ---------- Ownership: set by the database, never by the page ----------
create or replace function public.guard_tutor_course() returns trigger
language plpgsql security definer set search_path = public as $$
declare trusted boolean := coalesce(auth.jwt()->>'role', '') = 'service_role' or auth.uid() is null;
begin
  if tg_op = 'UPDATE' then new.tutor_id := old.tutor_id;         -- a course never changes between a tutor's and a school's
  elsif public.is_tutor() then new.tutor_id := auth.uid();
  elsif not trusted then new.tutor_id := null; end if;
  if new.tutor_id is null then return new; end if;
  new.school_id := null; new.term_id := null;
  if tg_op = 'INSERT' or new.created_by is not null then new.created_by := new.tutor_id; end if;          -- empty only while the account is being deleted
  if tg_op = 'INSERT' or new.instructor_id is not null then new.instructor_id := new.tutor_id; end if;
  if not trusted and public.is_tutor() and not public.tutor_not_paused() then raise exception 'Your tutor profile is paused'; end if;
  if new.published and (tg_op = 'INSERT' or not old.published) and not public.tutor_is_open(new.tutor_id) then
    raise exception 'You can publish a course once the Askolar team lists your tutor profile. Save it as a draft until then.';
  end if;
  return new;
end $$;
drop trigger if exists courses_a_tutor_guard on public.courses;       -- "a": before the other guards of this table
create trigger courses_a_tutor_guard before insert or update on public.courses for each row execute function public.guard_tutor_course();

-- a tutor's lectures are online, so they have no room
create or replace function public.guard_tutor_lesson() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.room <> '' and exists (select 1 from courses where id = new.course_id and tutor_id is not null) then
    raise exception 'Tutor courses are online. In-person sessions are asked for by a parent in My requests.';
  end if;
  return new;
end $$;
drop trigger if exists lessons_tutor_guard on public.lessons;
create trigger lessons_tutor_guard before insert or update of room, course_id on public.lessons for each row execute function public.guard_tutor_lesson();

create or replace function public.tutor_course_changed() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'DELETE' then
    if old.tutor_id is not null and exists (select 1 from profiles where id = old.tutor_id) then
      insert into notifications (user_id, kind, title, body, link)
        select m.user_id, 'tutor.course.closed', 'A tutor course was closed', left(old.title, 200), '#my/tutors/places'
        from course_members m where m.course_id = old.id and m.status in ('active', 'requested', 'invited');
      perform audit('tutor.course.delete', 'course', old.id::text, jsonb_build_object('title', old.title), null);
    end if;
    return old;
  end if;
  if new.tutor_id is not null and ((tg_op = 'INSERT' and new.published) or (tg_op = 'UPDATE' and new.published is distinct from old.published)) then
    perform audit(case when new.published then 'tutor.course.publish' else 'tutor.course.unpublish' end, 'course', new.id::text, jsonb_build_object('title', new.title), null);
  end if;
  return new;
end $$;
drop trigger if exists courses_tutor_changed on public.courses;
create trigger courses_tutor_changed after insert or update on public.courses for each row execute function public.tutor_course_changed();
drop trigger if exists courses_tutor_deleted on public.courses;
create trigger courses_tutor_deleted before delete on public.courses for each row execute function public.tutor_course_changed();

-- ---------- Row-level security ----------
drop policy if exists "courses tutor" on public.courses;
create policy "courses tutor" on public.courses for all to authenticated
  using (tutor_id = auth.uid() and public.tutor_not_paused()) with check (tutor_id = auth.uid() and public.tutor_not_paused());

alter table public.course_members enable row level security;
drop policy if exists "course members read" on public.course_members;
create policy "course members read" on public.course_members for select to authenticated
  using (user_id = auth.uid() or public.is_guardian_of(user_id) or public.staff_of_course(course_id));
revoke all on public.course_members from anon, authenticated;          -- changes only through the functions below
grant select on public.course_members to authenticated;
grant all on public.course_members to service_role;

-- work in a tutor's course can be handed in only by its students
create or replace function public.can_hand_in(p_assignment uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select not exists (select 1 from assignments a join courses c on c.id = a.course_id
    where a.id = p_assignment and c.tutor_id is not null and not (a.published and public.course_visible(c.id)) and not public.staff_of_course(c.id))
$$;
drop policy if exists "submissions tutor course" on public.submissions;
create policy "submissions tutor course" on public.submissions as restrictive for insert to authenticated with check (public.can_hand_in(assignment_id));
drop policy if exists "submissions tutor course edit" on public.submissions;
create policy "submissions tutor course edit" on public.submissions as restrictive for update to authenticated
  using (public.can_hand_in(assignment_id)) with check (public.can_hand_in(assignment_id));

-- ---------- Saving and marking: the same functions, now also for the course's tutor ----------
create or replace function public._askolar_patch(p_fn regprocedure, p_pairs text[]) returns void
language plpgsql as $$
declare def text := pg_get_functiondef(p_fn); i int;
begin
  for i in 1 .. array_length(p_pairs, 1) / 2 loop
    if position(p_pairs[2*i] in def) > 0 then continue; end if;   -- already done
    if position(p_pairs[2*i-1] in def) = 0 then raise exception 'Cannot patch %: text not found: %', p_fn, p_pairs[2*i-1]; end if;
    def := replace(def, p_pairs[2*i-1], p_pairs[2*i]);
  end loop;
  execute def;
end $$;
select public._askolar_patch('public.save_course_v2(jsonb,jsonb,jsonb,jsonb,jsonb)',
  array['(is_staff() or is_educator())', '(is_staff() or is_educator() or tutor_not_paused())']);
-- the mark of the course's own teacher is kept (an independent teacher's marks were dropped since the activities update)
select public._askolar_patch('public.guard_submission()', array['if public.is_staff() then',
  'if public.is_staff() or exists (select 1 from assignments a where a.id = new.assignment_id and public.staff_of_course(a.course_id)) then']);
drop function public._askolar_patch(regprocedure, text[]);

-- ---------- What everyone may read about a tutor's course ----------
create or replace function public.tutor_course_card(c public.courses) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', c.id, 'title', c.title, 'subject_id', c.subject_id, 'grade', c.grade, 'description', c.description, 'color', c.color, 'logo', to_jsonb(c)->'logo',
    'meets', c.meets, 'published', c.published, 'tutor_id', c.tutor_id, 'tutor_username', p.username, 'tutor_name', p.full_name,
    'open', c.published and public.tutor_is_open(c.tutor_id),
    'weeks', (select count(*) from course_units u where u.course_id = c.id), 'lectures', (select count(*) from lessons l where l.course_id = c.id),
    'students', (select count(*) from course_members m where m.course_id = c.id and m.status = 'active'))
  from profiles p where p.id = c.tutor_id
$$;
-- the published courses of listed tutors (of one tutor, when named)
create or replace function public.tutor_courses(p_username text default null) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(public.tutor_course_card(c) order by c.created_at desc), '[]'::jsonb)
  from courses c join profiles p on p.id = c.tutor_id join tutor_profiles t on t.user_id = c.tutor_id
  where c.published and t.status = 'approved' and t.listed and p.role = 'tutor' and (p_username is null or p.username = lower(trim(p_username)))
$$;
-- one course: its syllabus and the titles of its weeks and lectures, and the visitor's own (or children's) places
create or replace function public.tutor_course_page(p_course uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select public.tutor_course_card(c) || jsonb_build_object('syllabus', c.syllabus, 'mine', public.staff_of_course(c.id),
    'units', coalesce((select jsonb_agg(jsonb_build_object('id', u.id, 'title', u.title, 'summary', u.summary, 'starts_on', u.starts_on) order by u.position) from course_units u where u.course_id = c.id), '[]'::jsonb),
    'lessons', coalesce((select jsonb_agg(jsonb_build_object('unit_id', l.unit_id, 'title', l.title, 'kind', l.kind, 'minutes', l.minutes) order by l.position) from lessons l where l.course_id = c.id), '[]'::jsonb),
    'places', coalesce((select jsonb_agg(jsonb_build_object('user_id', m.user_id, 'status', m.status)) from course_members m
                        where m.course_id = c.id and auth.uid() is not null and (m.user_id = auth.uid() or public.is_guardian_of(m.user_id))), '[]'::jsonb))
  from courses c left join tutor_profiles t on t.user_id = c.tutor_id
  where c.id = p_course and c.tutor_id is not null and ((c.published and t.listed and public.tutor_is_open(c.tutor_id)) or public.staff_of_course(c.id)
    or (c.published and exists (select 1 from course_members m where m.course_id = c.id and auth.uid() is not null and (m.user_id = auth.uid() or public.is_guardian_of(m.user_id))
                 and m.status in ('requested', 'invited', 'active'))))
$$;

-- ---------- Places: asking, inviting, answering, ending ----------
create or replace function public.tell_guardians(p_student uuid, p_kind text, p_title text, p_body text) returns void
language plpgsql security definer set search_path = public as $$
declare g record;
begin
  for g in select guardian_id from guardianships where student_id = p_student and status = 'active' and guardian_id is distinct from auth.uid() loop
    perform notify(g.guardian_id, p_kind, p_title, p_body, '#my/tutors/places');
  end loop;
end $$;

-- A student asks for a place, or a parent asks for a linked child
create or replace function public.ask_tutor_course(p_course uuid, p_agree boolean default false, p_note text default '', p_student uuid default null) returns text
language plpgsql security definer set search_path = public as $$
declare c courses; m course_members; s uuid := coalesce(p_student, auth.uid()); by_parent boolean; st text;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  by_parent := s <> auth.uid();
  if by_parent and not is_guardian_of(s) then raise exception 'You can ask only for yourself or a child linked to your account'; end if;
  if not exists (select 1 from profiles where id = s and role = 'student') then raise exception 'Courses are for students. A parent asks for a linked child.'; end if;
  if not coalesce(p_agree, false) then raise exception 'Read and accept the safety rules first'; end if;
  perform pg_advisory_xact_lock(hashtext('tutor-place-' || s::text));
  select * into c from courses where id = p_course and published and tutor_id is not null;
  select * into m from course_members where course_id = p_course and user_id = s;
  -- a tutor who hides their profile takes no new requests, but an invitation still counts
  if c.id is null or not tutor_is_open(c.tutor_id) or (m.status is distinct from 'invited' and not exists (select 1 from tutor_profiles where user_id = c.tutor_id and listed)) then
    raise exception 'This course is not open';
  end if;
  if m.status = 'active' then raise exception 'This student already has a place'; end if;
  if m.status = 'requested' then raise exception 'You already asked. Wait for the tutor to answer.'; end if;
  if m.status = 'removed' then raise exception 'The tutor ended this place. Ask the tutor to invite you again.'; end if;
  if m.status = 'stopped' and not by_parent then raise exception 'A parent ended this place, so a parent has to ask again'; end if;
  if m.status is distinct from 'invited' and (select count(*) from course_members where user_id = s and status = 'requested') >= 5 then
    raise exception 'You have 5 requests waiting for an answer. Wait for a tutor to reply first.';
  end if;
  st := case when m.status = 'invited' then 'active' else 'requested' end;        -- an invitation is the tutor's yes
  insert into course_members (course_id, user_id, status, note, agreed_at, changed_by) values (c.id, s, st, left(trim(coalesce(p_note, '')), 500), now(), auth.uid())
  on conflict (course_id, user_id) do update set status = excluded.status, note = excluded.note, agreed_at = now(), changed_by = auth.uid(), updated_at = now();
  perform notify(c.tutor_id, case st when 'active' then 'tutor.course.joined' else 'tutor.course.request' end,
    case st when 'active' then 'A student accepted your invitation' else 'A student asks for a place in your course' end, c.title, '#my/tutors/courses/' || c.id);
  perform tell_guardians(s, 'tutor.course.guardian', case st when 'active' then 'Your child joined a tutor course' else 'Your child asked for a place in a tutor course' end, c.title);
  if by_parent then perform notify(s, 'tutor.course.asked', 'A parent asked for a place for you', c.title, '#my/tutors/places'); end if;
  return st;
end $$;

-- The tutor invites someone whose request for sessions they accepted. A student gets an invitation; a parent gets
-- a message with the course, and asks for the child themself.
create or replace function public.invite_tutor_course(p_course uuid, p_request uuid) returns text
language plpgsql security definer set search_path = public as $$
declare c courses; r tutor_requests; m course_members;
begin
  select * into c from courses where id = p_course and tutor_id = auth.uid();
  if c.id is null or not tutor_not_paused() then raise exception 'Course not found'; end if;
  if not c.published then raise exception 'Publish the course first'; end if;
  if not tutor_is_open(c.tutor_id) then raise exception 'This course is not open'; end if;
  select * into r from tutor_requests where id = p_request and tutor_id = auth.uid() and status in ('accepted', 'completed');
  if r.id is null then raise exception 'You can invite only people whose request for sessions you accepted'; end if;
  if (select role from profiles where id = r.requester_id) <> 'student' then
    if exists (select 1 from notifications where user_id = r.requester_id and kind = 'tutor.course.invited' and link = '#tutor-course/' || c.id and created_at > now() - interval '7 days') then
      raise exception 'You told this family about the course in the last 7 days';
    end if;
    perform notify(r.requester_id, 'tutor.course.invited', 'A tutor invites your child to a course', c.title, '#tutor-course/' || c.id);
    return 'told';
  end if;
  perform pg_advisory_xact_lock(hashtext('tutor-place-' || r.requester_id::text));
  select * into m from course_members where course_id = c.id and user_id = r.requester_id;
  if m.status = 'active' then raise exception 'This student already has a place'; end if;
  if m.status = 'invited' then raise exception 'You already invited this student'; end if;
  if m.status = 'requested' then raise exception 'This student already asked: accept the request'; end if;
  if m.status = 'stopped' then raise exception 'A parent ended this place, so a parent has to ask again'; end if;
  if m.status = 'declined' and m.changed_by = m.user_id and m.updated_at > now() - interval '7 days' then raise exception 'This student said no. You can invite again after 7 days.'; end if;
  insert into course_members (course_id, user_id, status, changed_by) values (c.id, r.requester_id, 'invited', auth.uid())
  on conflict (course_id, user_id) do update set status = 'invited', note = '', agreed_at = null, changed_by = auth.uid(), updated_at = now();
  perform notify(r.requester_id, 'tutor.course.invited', 'A tutor invites you to a course', c.title, '#tutor-course/' || c.id);
  perform tell_guardians(r.requester_id, 'tutor.course.guardian', 'A tutor invited your child to a course', c.title);
  return 'invited';
end $$;

-- Answering and ending. The tutor: accept, decline, take back an invitation, remove. The student: say no, leave. A linked parent: stop.
create or replace function public.set_course_place(p_course uuid, p_user uuid, p_status text) returns void
language plpgsql security definer set search_path = public as $$
declare c courses; m course_members; side text;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into m from course_members where course_id = p_course and user_id = p_user for update;
  select * into c from courses where id = p_course;
  side := case when m.user_id is null then null when m.user_id = auth.uid() then 'student'
    when c.tutor_id = auth.uid() and tutor_not_paused() then 'tutor' when is_guardian_of(m.user_id) then 'parent' when is_platform_admin() then 'tutor' end;
  if side is null then raise exception 'Place not found'; end if;
  if not coalesce(case side
    when 'tutor' then (m.status = 'requested' and p_status in ('active', 'declined')) or (m.status = 'invited' and p_status = 'declined') or (m.status = 'active' and p_status = 'removed')
    when 'student' then (m.status = 'invited' and p_status = 'declined') or (m.status in ('active', 'requested') and p_status = 'left')
    else m.status in ('active', 'requested', 'invited') and p_status = 'stopped' end, false) then
    raise exception 'That change is not possible now';
  end if;
  if p_status = 'active' and not (c.published and tutor_is_open(c.tutor_id)) then raise exception 'This course is not open'; end if;
  update course_members set status = p_status, changed_by = auth.uid(), updated_at = now() where course_id = p_course and user_id = p_user;
  if side = 'tutor' then
    perform notify(p_user, case p_status when 'active' then 'tutor.course.accepted' when 'declined' then 'tutor.course.declined' else 'tutor.course.ended' end,
      case when p_status = 'active' then 'You have a place in a tutor course' when m.status = 'invited' then 'A tutor took back an invitation' when p_status = 'declined' then 'The tutor could not give you a place' else 'Your place in a tutor course ended' end,
      c.title, case when p_status = 'active' then '#course-' || c.id else '#my/tutors/places' end);
    if m.status <> 'invited' then
      perform tell_guardians(p_user, 'tutor.course.guardian', case p_status when 'active' then 'Your child has a place in a tutor course' when 'declined' then 'The tutor could not give your child a place' else 'Your child''s place in a tutor course ended' end, c.title);
    end if;
  else
    perform notify(c.tutor_id, 'tutor.course.ended', case when p_status = 'declined' then 'A student said no to your invitation' when m.status = 'requested' then 'A student took back a request' else 'A student left your course' end, c.title, '#my/tutors/courses/' || c.id);
    if side = 'parent' then perform notify(p_user, 'tutor.course.ended', 'A parent ended your place in a tutor course', c.title, '#my/tutors/places'); end if;
  end if;
  if p_status in ('removed', 'stopped') then perform audit('tutor.course.' || p_status, 'course', c.id::text, jsonb_build_object('user', p_user, 'was', m.status), null); end if;
end $$;

-- The students of one course, for its tutor: a child's name is shortened, as everywhere for tutors
create or replace function public.tutor_course_people(p_course uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when public.staff_of_course(p_course) and exists (select 1 from courses where id = p_course and tutor_id is not null) then
    coalesce((select jsonb_agg(jsonb_build_object('user_id', m.user_id, 'name', display_name(m.user_id), 'grade', p.grade, 'status', m.status, 'note', m.note, 'updated_at', m.updated_at,
        'done', (select count(*) from lesson_progress lp where lp.course_id = p_course and lp.user_id = m.user_id)) order by m.updated_at desc)
      from course_members m join profiles p on p.id = m.user_id where m.course_id = p_course), '[]'::jsonb) end
$$;
-- My places (a student), or my linked children's (a parent)
create or replace function public.my_course_places() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(public.tutor_course_card(c) || jsonb_build_object('user_id', m.user_id, 'student', display_name(m.user_id), 'status', m.status, 'updated_at', m.updated_at,
      'done', (select count(*) from lesson_progress lp where lp.course_id = c.id and lp.user_id = m.user_id)) order by m.updated_at desc), '[]'::jsonb)
  from course_members m join courses c on c.id = m.course_id
  where auth.uid() is not null and (m.user_id = auth.uid() or public.is_guardian_of(m.user_id))
$$;
-- The tutor's own courses, with how many people wait for an answer
create or replace function public.my_tutor_courses() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(public.tutor_course_card(c) || jsonb_build_object('waiting', (select count(*) from course_members m where m.course_id = c.id and m.status = 'requested')) order by c.created_at desc), '[]'::jsonb)
  from courses c where c.tutor_id = auth.uid() and public.tutor_not_paused()
$$;

-- ---------- Permissions ----------
grant execute on function public.staff_of_course(uuid), public.course_visible(uuid), public.tutor_courses(text), public.tutor_course_page(uuid) to anon, authenticated, service_role;
revoke execute on function public.tutor_not_paused(), public.can_hand_in(uuid), public.ask_tutor_course(uuid, boolean, text, uuid), public.invite_tutor_course(uuid, uuid),
  public.set_course_place(uuid, uuid, text), public.tutor_course_people(uuid), public.my_course_places(), public.my_tutor_courses() from public, anon;
grant execute on function public.tutor_not_paused(), public.can_hand_in(uuid), public.ask_tutor_course(uuid, boolean, text, uuid), public.invite_tutor_course(uuid, uuid),
  public.set_course_place(uuid, uuid, text), public.tutor_course_people(uuid), public.my_course_places(), public.my_tutor_courses() to authenticated, service_role;
revoke execute on function public.tutor_course_card(public.courses), public.tutor_is_open(uuid), public.tell_guardians(uuid, text, text, text),
  public.guard_tutor_course(), public.guard_tutor_lesson(), public.tutor_course_changed() from public, anon, authenticated;
notify pgrst, 'reload schema';

-- >>> 20261224120000_askolar_payments.sql
-- =====================================================================
-- Askolar Payments for tutor courses (phase 14, v3.1). Run after 20261223120000_askolar_tutor_courses.sql. Safe to run again.
-- A tutor can put a fee on a course. A student with a place (or a linked parent) pays it, and only then opens the lectures.
--  • The fee and the money are the database's: a page can neither mark a payment paid nor open a paid course for free.
--  • Two ways to pay. "manual": the family pays the tutor directly (mobile money, bank, cash) and the tutor confirms
--    they received it. "chapa": hosted online checkout; only the server, after asking Chapa itself, can mark it paid
--    (record_payment_result is for the service role only). Online checkout stays OFF until the Askolar team switches it on.
--  • Askolar stores no card, bank or phone details of families. A tutor's own payment instructions are shown only to the
--    student with a place and their linked parent.
--  • A payment is a record that is never edited or deleted by a page: a mistake is a refund, which keeps the history.
--  • Places that were active before a fee was set keep their place (a "waived" record says so).
-- =====================================================================

-- ---------- The fee ----------
create table if not exists public.course_prices (
  course_id    uuid primary key references public.courses on delete cascade,
  amount_minor int  not null check (amount_minor between 100 and 100000000),      -- santim: 100 = 1 birr
  currency     text not null default 'ETB' check (currency = 'ETB'),
  how_to_pay   text not null default '' check (length(how_to_pay) <= 500),         -- the tutor's own words for paying them directly
  updated_at   timestamptz not null default now()
);

-- ---------- The record of every payment ----------
create table if not exists public.payments (
  id           uuid primary key default gen_random_uuid(),
  course_id    uuid references public.courses on delete set null,
  course_title text not null default '',
  tutor_id     uuid references public.profiles on delete set null,
  user_id      uuid references public.profiles on delete set null,               -- the student who gets the place
  payer_id     uuid references public.profiles on delete set null,               -- who pays: the student or a linked parent
  amount_minor int  not null check (amount_minor between 0 and 100000000),
  currency     text not null default 'ETB' check (currency = 'ETB'),
  provider     text not null check (provider in ('manual', 'chapa', 'waived')),
  status       text not null default 'pending' check (status in ('pending', 'paid', 'failed', 'cancelled', 'refunded')),
  tx_ref       text not null unique default ('ask-' || replace(gen_random_uuid()::text, '-', '')),
  provider_ref text not null default '' check (length(provider_ref) <= 200),
  claimed_at   timestamptz,                                                         -- manual: the family says they paid
  paid_at      timestamptz,
  confirmed_by uuid references public.profiles on delete set null,
  note         text not null default '' check (length(note) <= 500),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);
create unique index if not exists payments_one_paid on public.payments (course_id, user_id) where status = 'paid';
create unique index if not exists payments_one_pending on public.payments (course_id, user_id) where status = 'pending';
create index if not exists payments_user on public.payments (user_id, created_at desc);
create index if not exists payments_payer on public.payments (payer_id, created_at desc);
create index if not exists payments_course on public.payments (course_id, created_at desc);

alter table public.course_prices enable row level security;
alter table public.payments enable row level security;
drop policy if exists "course prices staff" on public.course_prices;
create policy "course prices staff" on public.course_prices for select to authenticated using (public.staff_of_course(course_id));
drop policy if exists "payments read" on public.payments;
create policy "payments read" on public.payments for select to authenticated
  using (payer_id = auth.uid() or user_id = auth.uid() or public.is_guardian_of(user_id) or public.staff_of_course(course_id) or public.is_platform_admin());
revoke all on public.course_prices, public.payments from anon, authenticated;       -- every change goes through the functions below
grant select on public.course_prices, public.payments to authenticated;
grant all on public.course_prices, public.payments to service_role;

-- ---------- Has this student met the fee? ----------
create or replace function public.course_fee_met(p_course uuid, p_user uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select not exists (select 1 from course_prices where course_id = p_course)
      or exists (select 1 from payments where course_id = p_course and user_id = p_user and status = 'paid')
$$;
revoke execute on function public.course_fee_met(uuid, uuid) from public, anon;
grant execute on function public.course_fee_met(uuid, uuid) to authenticated, service_role;

-- A place opens the lectures only when the fee is met (the rest of this function is as it was in phase 13)
create or replace function public.course_visible(p_course uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select public.staff_of_course(p_course) or exists (
    select 1 from courses c where c.id = p_course and c.published and c.tutor_id is null
      and (c.school_id is null or c.school_id = public.my_school())
      and (not exists (select 1 from course_sections cs where cs.course_id = c.id)
           or public.staff_in(c.school_id)
           or exists (select 1 from course_sections cs join section_members sm on sm.section_id = cs.section_id
                      where cs.course_id = c.id and sm.user_id = auth.uid())))
  or exists (
    select 1 from courses c join course_members m on m.course_id = c.id and m.user_id = auth.uid() and m.status = 'active'
    where c.id = p_course and c.published and c.tutor_id is not null and public.tutor_is_open(c.tutor_id)
      and public.course_fee_met(c.id, auth.uid()))
$$;

-- A fee set on a course that already has students does not lock them out
create or replace function public.course_price_set() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into payments (course_id, course_title, tutor_id, user_id, payer_id, amount_minor, provider, status, paid_at, confirmed_by, note)
    select c.id, c.title, c.tutor_id, m.user_id, c.tutor_id, 0, 'waived', 'paid', now(), c.tutor_id, 'Had a place before the fee was set'
    from course_members m join courses c on c.id = m.course_id
    where m.course_id = new.course_id and m.status = 'active'
      and not exists (select 1 from payments p where p.course_id = m.course_id and p.user_id = m.user_id and p.status = 'paid');
  return null;
end $$;
drop trigger if exists course_prices_set on public.course_prices;
create trigger course_prices_set after insert on public.course_prices for each row execute function public.course_price_set();

-- ---------- What everyone may read: the fee is public, the way to pay is not ----------
create or replace function public.tutor_course_card(c public.courses) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', c.id, 'title', c.title, 'subject_id', c.subject_id, 'grade', c.grade, 'description', c.description, 'color', c.color, 'logo', to_jsonb(c)->'logo',
    'meets', c.meets, 'published', c.published, 'tutor_id', c.tutor_id, 'tutor_username', p.username, 'tutor_name', p.full_name,
    'open', c.published and public.tutor_is_open(c.tutor_id),
    'weeks', (select count(*) from course_units u where u.course_id = c.id), 'lectures', (select count(*) from lessons l where l.course_id = c.id),
    'students', (select count(*) from course_members m where m.course_id = c.id and m.status = 'active'),
    'price', (select jsonb_build_object('amount_minor', x.amount_minor, 'currency', x.currency) from course_prices x where x.course_id = c.id))
  from profiles p where p.id = c.tutor_id
$$;

create or replace function public.tutor_course_people(p_course uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when public.staff_of_course(p_course) and exists (select 1 from courses where id = p_course and tutor_id is not null) then
    coalesce((select jsonb_agg(jsonb_build_object('user_id', m.user_id, 'name', display_name(m.user_id), 'grade', p.grade, 'status', m.status, 'note', m.note, 'updated_at', m.updated_at,
        'done', (select count(*) from lesson_progress lp where lp.course_id = p_course and lp.user_id = m.user_id),
        'fee_met', public.course_fee_met(p_course, m.user_id),
        'pending_payment', (select pm.id from payments pm where pm.course_id = p_course and pm.user_id = m.user_id and pm.status = 'pending')) order by m.updated_at desc)
      from course_members m join profiles p on p.id = m.user_id where m.course_id = p_course), '[]'::jsonb) end
$$;
create or replace function public.my_course_places() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(public.tutor_course_card(c) || jsonb_build_object('user_id', m.user_id, 'student', display_name(m.user_id), 'status', m.status, 'updated_at', m.updated_at,
      'done', (select count(*) from lesson_progress lp where lp.course_id = c.id and lp.user_id = m.user_id),
      'fee_met', public.course_fee_met(c.id, m.user_id)) order by m.updated_at desc), '[]'::jsonb)
  from course_members m join courses c on c.id = m.course_id
  where auth.uid() is not null and (m.user_id = auth.uid() or public.is_guardian_of(m.user_id))
$$;

-- The tutor's own courses, with the people waiting for an answer and the payments waiting for their yes
create or replace function public.my_tutor_courses() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(public.tutor_course_card(c) || jsonb_build_object('waiting', (select count(*) from course_members m where m.course_id = c.id and m.status = 'requested'),
      'to_confirm', (select count(*) from payments p where p.course_id = c.id and p.status = 'pending' and p.provider = 'manual' and p.claimed_at is not null)) order by c.created_at desc), '[]'::jsonb)
  from courses c where c.tutor_id = auth.uid() and public.tutor_not_paused()
$$;

-- ---------- The tutor sets the fee ----------
create or replace function public.set_course_price(p_course uuid, p_amount_minor int, p_how_to_pay text default '') returns void
language plpgsql security definer set search_path = public as $$
declare c courses;
begin
  select * into c from courses where id = p_course and tutor_id = auth.uid();
  if c.id is null or not tutor_not_paused() then raise exception 'Course not found'; end if;
  if not tutor_is_open(c.tutor_id) then raise exception 'You can set a fee once the Askolar team lists your tutor profile'; end if;
  if coalesce(p_amount_minor, 0) = 0 then
    delete from course_prices where course_id = c.id;
    perform audit('tutor.course.price', 'course', c.id::text, jsonb_build_object('free', true), null);
    return;
  end if;
  if p_amount_minor not between 100 and 100000000 then raise exception 'A fee is between 1 and 1,000,000 birr'; end if;
  insert into course_prices (course_id, amount_minor, how_to_pay) values (c.id, p_amount_minor, left(trim(coalesce(p_how_to_pay, '')), 500))
  on conflict (course_id) do update set amount_minor = excluded.amount_minor, how_to_pay = excluded.how_to_pay, updated_at = now();
  perform audit('tutor.course.price', 'course', c.id::text, jsonb_build_object('amount_minor', p_amount_minor), null);
end $$;

-- Which online ways to pay the Askolar team has switched on (no keys are ever kept here)
create or replace function public.payment_providers() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(p) filter (where p = 'manual' or coalesce((select (value->>p)::boolean from app_settings where key = 'payments'), false)), '[]'::jsonb)
  from unnest(array['manual', 'chapa']) p
$$;
create or replace function public.set_payments_setting(p_chapa boolean) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_platform_admin() then raise exception 'Only the Askolar team can change this'; end if;
  insert into app_settings (key, value) values ('payments', jsonb_build_object('chapa', coalesce(p_chapa, false)))
  on conflict (key) do update set value = excluded.value;
  perform audit('payments.setting', 'setting', 'payments', jsonb_build_object('chapa', coalesce(p_chapa, false)), null);
end $$;

-- ---------- What a family sees before and while paying ----------
create or replace function public.course_payment_info(p_course uuid, p_student uuid default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare s uuid := coalesce(p_student, auth.uid()); m course_members; pr course_prices; last_p payments; paid boolean;
begin
  if auth.uid() is null or not (s = auth.uid() or is_guardian_of(s)) then return null; end if;
  select * into pr from course_prices where course_id = p_course;
  if pr.course_id is null then return jsonb_build_object('free', true); end if;
  select * into m from course_members where course_id = p_course and user_id = s;
  select * into last_p from payments where course_id = p_course and user_id = s order by (status = 'paid') desc, (status = 'pending') desc, created_at desc limit 1;
  paid := course_fee_met(p_course, s);
  return jsonb_build_object('free', false, 'amount_minor', pr.amount_minor, 'currency', pr.currency, 'fee_met', paid, 'place', m.status,
    'providers', payment_providers(),
    'how_to_pay', case when m.status = 'active' and not paid then pr.how_to_pay else '' end,
    'payment', case when last_p.id is null then null else jsonb_build_object('id', last_p.id, 'status', last_p.status, 'provider', last_p.provider, 'amount_minor', last_p.amount_minor,
      'claimed_at', last_p.claimed_at, 'paid_at', last_p.paid_at, 'tx_ref', case when last_p.status = 'pending' then last_p.tx_ref end) end);
end $$;

-- ---------- Paying ----------
-- Start a payment for a student's place (the student, or a linked parent). One payment waits at a time.
create or replace function public.start_course_payment(p_course uuid, p_student uuid default null, p_provider text default 'manual') returns jsonb
language plpgsql security definer set search_path = public as $$
declare s uuid := coalesce(p_student, auth.uid()); c courses; pr course_prices; m course_members; pay payments;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  if s <> auth.uid() and not is_guardian_of(s) then raise exception 'You can pay only for yourself or a child linked to your account'; end if;
  if p_provider not in ('manual', 'chapa') or not (to_jsonb(p_provider) in (select jsonb_array_elements(payment_providers()))) then
    raise exception 'That way of paying is not switched on';
  end if;
  perform pg_advisory_xact_lock(hashtext('course-pay-' || p_course::text || s::text));
  select * into c from courses where id = p_course and published and tutor_id is not null;
  select * into pr from course_prices where course_id = p_course;
  select * into m from course_members where course_id = p_course and user_id = s;
  if c.id is null or pr.course_id is null then raise exception 'This course has no fee'; end if;
  if m.status is distinct from 'active' then raise exception 'The tutor has to give a place first'; end if;
  if not tutor_is_open(c.tutor_id) then raise exception 'This course is not open'; end if;
  if course_fee_met(p_course, s) then raise exception 'The fee is already paid'; end if;
  if p_provider = 'manual' and pr.how_to_pay = '' then raise exception 'The tutor has not said how to pay them yet. Ask the tutor.'; end if;
  -- a payment that was started but not finished is replaced (a late "paid" from the provider still counts, see record_payment_result)
  update payments set status = 'cancelled', updated_at = now() where course_id = p_course and user_id = s and status = 'pending';
  insert into payments (course_id, course_title, tutor_id, user_id, payer_id, amount_minor, provider)
    values (c.id, c.title, c.tutor_id, s, auth.uid(), pr.amount_minor, p_provider) returning * into pay;
  return jsonb_build_object('id', pay.id, 'tx_ref', pay.tx_ref, 'amount_minor', pay.amount_minor, 'currency', pay.currency, 'provider', pay.provider);
end $$;

-- Manual: the family says they paid the tutor
create or replace function public.claim_manual_payment(p_payment uuid) returns void
language plpgsql security definer set search_path = public as $$
declare pay payments;
begin
  select * into pay from payments where id = p_payment and payer_id = auth.uid() and provider = 'manual' and status = 'pending' for update;
  if pay.id is null then raise exception 'Payment not found'; end if;
  update payments set claimed_at = now(), updated_at = now() where id = pay.id;
  perform notify(pay.tutor_id, 'payment.claimed', 'A family says they paid you', pay.course_title, '#my/tutors/courses/' || pay.course_id);
end $$;

-- Manual: the tutor says yes (they received it) or no (they did not)
create or replace function public.answer_manual_payment(p_payment uuid, p_received boolean) returns void
language plpgsql security definer set search_path = public as $$
declare pay payments;
begin
  select * into pay from payments where id = p_payment and tutor_id = auth.uid() and provider = 'manual' and status = 'pending' for update;
  if pay.id is null or not tutor_not_paused() then raise exception 'Payment not found'; end if;
  if coalesce(p_received, false) then
    update payments set status = 'paid', paid_at = now(), confirmed_by = auth.uid(), updated_at = now() where id = pay.id;
    perform notify(pay.payer_id, 'payment.paid', 'Your payment was received', pay.course_title, '#tutor-course/' || pay.course_id);
    if pay.user_id is distinct from pay.payer_id then perform notify(pay.user_id, 'payment.paid', 'Your place is paid for', pay.course_title, '#tutor-course/' || pay.course_id); end if;
    perform audit('payment.paid', 'payment', pay.id::text, jsonb_build_object('provider', 'manual', 'amount_minor', pay.amount_minor), null);
  else
    update payments set status = 'failed', note = 'The tutor did not receive it', updated_at = now() where id = pay.id;
    perform notify(pay.payer_id, 'payment.failed', 'The tutor did not receive your payment', pay.course_title, '#tutor-course/' || pay.course_id);
  end if;
end $$;

-- Online: only the server, after asking the provider itself, says what happened to a payment.
create or replace function public.record_payment_result(p_tx_ref text, p_paid boolean, p_provider_ref text default '', p_amount_minor int default null, p_currency text default 'ETB') returns text
language plpgsql security definer set search_path = public as $$
declare pay payments;
begin
  if coalesce(auth.jwt()->>'role', '') <> 'service_role' and auth.uid() is not null then raise exception 'Not allowed'; end if;
  select * into pay from payments where tx_ref = p_tx_ref and provider = 'chapa' for update;
  if pay.id is null then raise exception 'Payment not found'; end if;
  if pay.status in ('paid', 'refunded') then return pay.status; end if;                 -- the same news twice changes nothing
  if not coalesce(p_paid, false) then
    if pay.status = 'pending' then update payments set status = 'failed', provider_ref = left(coalesce(p_provider_ref, ''), 200), updated_at = now() where id = pay.id; end if;
    return 'failed';
  end if;
  if p_amount_minor is distinct from pay.amount_minor or coalesce(p_currency, 'ETB') <> pay.currency then
    update payments set status = 'failed', note = 'The amount paid did not match the fee', provider_ref = left(coalesce(p_provider_ref, ''), 200), updated_at = now() where id = pay.id;
    perform audit('payment.mismatch', 'payment', pay.id::text, jsonb_build_object('expected', pay.amount_minor, 'got', p_amount_minor), null);
    return 'failed';
  end if;
  if exists (select 1 from payments where course_id = pay.course_id and user_id = pay.user_id and status = 'paid' and id <> pay.id) then
    perform audit('payment.duplicate', 'payment', pay.id::text, jsonb_build_object('amount_minor', pay.amount_minor), null);   -- paid twice: the Askolar team returns one
    update payments set note = 'Paid twice: to be returned', provider_ref = left(coalesce(p_provider_ref, ''), 200), updated_at = now() where id = pay.id;
    return pay.status;
  end if;
  update payments set status = 'paid', paid_at = now(), provider_ref = left(coalesce(p_provider_ref, ''), 200), updated_at = now() where id = pay.id;
  update payments set status = 'cancelled', updated_at = now() where course_id = pay.course_id and user_id = pay.user_id and status = 'pending' and id <> pay.id;   -- the family paid: nothing else is waiting
  perform notify(pay.payer_id, 'payment.paid', 'Your payment was received', pay.course_title, '#tutor-course/' || pay.course_id);
  if pay.user_id is distinct from pay.payer_id then perform notify(pay.user_id, 'payment.paid', 'Your place is paid for', pay.course_title, '#tutor-course/' || pay.course_id); end if;
  perform notify(pay.tutor_id, 'payment.paid', 'A place in your course was paid for', pay.course_title, '#my/tutors/courses/' || pay.course_id);
  perform audit('payment.paid', 'payment', pay.id::text, jsonb_build_object('provider', 'chapa', 'amount_minor', pay.amount_minor), null);
  return 'paid';
end $$;

-- The family cancels a payment they started but did not finish
create or replace function public.cancel_course_payment(p_payment uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  update payments set status = 'cancelled', updated_at = now() where id = p_payment and payer_id = auth.uid() and status = 'pending';
  if not found then raise exception 'Payment not found'; end if;
end $$;

-- The tutor lets a student in without a fee (a scholarship, a friend, a trial)
create or replace function public.waive_course_fee(p_course uuid, p_user uuid) returns void
language plpgsql security definer set search_path = public as $$
declare c courses;
begin
  select * into c from courses where id = p_course and tutor_id = auth.uid();
  if c.id is null or not tutor_not_paused() then raise exception 'Course not found'; end if;
  if not exists (select 1 from course_members where course_id = p_course and user_id = p_user and status = 'active') then raise exception 'This student has no place'; end if;
  if course_fee_met(p_course, p_user) then raise exception 'Nothing to waive'; end if;
  update payments set status = 'cancelled', updated_at = now() where course_id = p_course and user_id = p_user and status = 'pending';
  insert into payments (course_id, course_title, tutor_id, user_id, payer_id, amount_minor, provider, status, paid_at, confirmed_by, note)
    values (c.id, c.title, c.tutor_id, p_user, auth.uid(), 0, 'waived', 'paid', now(), auth.uid(), 'The tutor waived the fee');
  perform notify(p_user, 'payment.paid', 'The tutor opened your place without a fee', c.title, '#tutor-course/' || c.id);
  perform tell_guardians(p_user, 'tutor.course.guardian', 'The tutor opened your child''s place without a fee', c.title);
  perform audit('payment.waived', 'course', c.id::text, jsonb_build_object('user', p_user), null);
end $$;

-- Money given back. The tutor can mark a payment they took directly; the Askolar team any payment (it returns online payments from the provider first).
create or replace function public.refund_payment(p_payment uuid, p_reason text default '') returns void
language plpgsql security definer set search_path = public as $$
declare pay payments; by_team boolean := is_platform_admin();
begin
  select * into pay from payments where id = p_payment and status = 'paid' for update;
  if pay.id is null or not (by_team or (pay.tutor_id = auth.uid() and pay.provider in ('manual', 'waived') and tutor_not_paused())) then raise exception 'Payment not found'; end if;
  update payments set status = 'refunded', note = left(trim(coalesce(p_reason, '')), 500), updated_at = now() where id = pay.id;
  perform notify(pay.payer_id, 'payment.refunded', case when pay.provider = 'waived' then 'The tutor ended your free place' else 'Your payment was marked as given back' end, pay.course_title, '#my/tutors/payments');
  perform audit('payment.refunded', 'payment', pay.id::text, jsonb_build_object('provider', pay.provider, 'amount_minor', pay.amount_minor), null);
end $$;

-- ---------- Lists ----------
-- Payments I made, or my children's
create or replace function public.my_payments() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'course_id', p.course_id, 'course_title', p.course_title, 'student', display_name(p.user_id), 'amount_minor', p.amount_minor,
    'currency', p.currency, 'provider', p.provider, 'status', p.status, 'claimed_at', p.claimed_at, 'paid_at', p.paid_at, 'created_at', p.created_at, 'mine', p.payer_id = auth.uid()) order by p.created_at desc), '[]'::jsonb)
  from payments p where auth.uid() is not null and (p.payer_id = auth.uid() or p.user_id = auth.uid() or public.is_guardian_of(p.user_id))
$$;
-- The payments of one course, for its tutor, with what has come in
create or replace function public.course_payments(p_course uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when public.staff_of_course(p_course) and exists (select 1 from courses where id = p_course and tutor_id is not null) then jsonb_build_object(
    'received_minor', coalesce((select sum(amount_minor) from payments where course_id = p_course and status = 'paid'), 0),
    'paid', (select count(*) from payments where course_id = p_course and status = 'paid' and provider <> 'waived'),
    'fee', (select jsonb_build_object('amount_minor', x.amount_minor, 'how_to_pay', x.how_to_pay) from course_prices x where x.course_id = p_course),
    'rows', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'student', display_name(p.user_id), 'user_id', p.user_id, 'amount_minor', p.amount_minor, 'provider', p.provider, 'status', p.status,
      'claimed_at', p.claimed_at, 'paid_at', p.paid_at, 'created_at', p.created_at, 'note', p.note) order by p.created_at desc) from payments p where p.course_id = p_course), '[]'::jsonb)) end
$$;

-- ---------- Permissions ----------
revoke execute on function public.set_course_price(uuid, int, text), public.set_payments_setting(boolean), public.course_payment_info(uuid, uuid),
  public.start_course_payment(uuid, uuid, text), public.claim_manual_payment(uuid), public.answer_manual_payment(uuid, boolean), public.cancel_course_payment(uuid),
  public.waive_course_fee(uuid, uuid), public.refund_payment(uuid, text), public.my_payments(), public.course_payments(uuid), public.payment_providers() from public, anon;
grant execute on function public.set_course_price(uuid, int, text), public.set_payments_setting(boolean), public.course_payment_info(uuid, uuid),
  public.start_course_payment(uuid, uuid, text), public.claim_manual_payment(uuid), public.answer_manual_payment(uuid, boolean), public.cancel_course_payment(uuid),
  public.waive_course_fee(uuid, uuid), public.refund_payment(uuid, text), public.my_payments(), public.course_payments(uuid), public.payment_providers() to authenticated, service_role;
revoke execute on function public.record_payment_result(text, boolean, text, int, text) from public, anon, authenticated;
grant execute on function public.record_payment_result(text, boolean, text, int, text) to service_role;
revoke execute on function public.course_price_set() from public, anon, authenticated;
notify pgrst, 'reload schema';

-- >>> 20261225120000_askolar_classroom.sql
-- =====================================================================
-- Askolar Live classroom (phase 15, v3.1). Run after 20261224120000_askolar_payments.sql. Safe to run again.
-- A lecture can be taught live in a video room (Jitsi, open source: Askolar's own server or a public one, set by the Askolar team).
--  • The room name is a random secret kept by the database. It is given only while the class is live, and only to
--    people who may be in it: the course's teacher or tutor (host), the course's students (a tutor course's student only with
--    a place whose fee is met) and a linked parent of a student with a place (observer, so a child is never alone with an adult).
--  • The host starts the class (a new room name each time, so an old link is dead) and ends it. A class ends by itself after 4 hours.
--  • Attendance is recorded when someone joins. Video is not recorded or stored by Askolar.
-- =====================================================================

create table if not exists public.lesson_rooms (
  lesson_id  uuid primary key references public.lessons on delete cascade,
  course_id  uuid not null references public.courses on delete cascade,
  room       text not null unique,
  started_at timestamptz not null default now(),
  started_by uuid references public.profiles on delete set null,
  ended_at   timestamptz
);
create table if not exists public.classroom_visits (
  lesson_id  uuid not null references public.lessons on delete cascade,
  user_id    uuid not null references public.profiles on delete cascade,
  session    timestamptz not null,                                  -- which start of the class
  role       text not null check (role in ('host', 'student', 'observer')),
  joined_at  timestamptz not null default now(),
  primary key (lesson_id, user_id, session)
);
create index if not exists classroom_visits_user on public.classroom_visits (user_id, joined_at desc);

alter table public.lesson_rooms enable row level security;
alter table public.classroom_visits enable row level security;
drop policy if exists "classroom visits read" on public.classroom_visits;
create policy "classroom visits read" on public.classroom_visits for select to authenticated
  using (user_id = auth.uid() or public.is_guardian_of(user_id)
         or exists (select 1 from lessons l where l.id = lesson_id and public.staff_of_course(l.course_id)));
revoke all on public.lesson_rooms, public.classroom_visits from anon, authenticated;     -- lesson_rooms: no one reads the room names directly
grant select on public.classroom_visits to authenticated;
grant all on public.lesson_rooms, public.classroom_visits to service_role;

-- ---------- Who may be in a class ----------
create or replace function public.classroom_role(p_course uuid) returns text
language sql stable security definer set search_path = public as $$
  select case
    when auth.uid() is null then null
    when public.staff_of_course(p_course) then 'host'
    when public.course_visible(p_course) then 'student'
    when exists (select 1 from courses c join course_members m on m.course_id = c.id and m.status = 'active'
                 where c.id = p_course and c.published and c.tutor_id is not null and public.tutor_is_open(c.tutor_id)
                   and public.is_guardian_of(m.user_id) and public.course_fee_met(c.id, m.user_id)) then 'observer'
  end
$$;
revoke execute on function public.classroom_role(uuid) from public, anon;
grant execute on function public.classroom_role(uuid) to authenticated, service_role;

-- The name others see in the video room: a teacher's or tutor's own name; anyone else (a child, a parent) first name and an initial
create or replace function public.classroom_name(p_user uuid) returns text
language sql stable security definer set search_path = public as $$
  select case when p.role in ('teacher', 'admin', 'educator', 'tutor') then coalesce(nullif(trim(p.full_name), ''), p.username)
    else coalesce(nullif(trim(split_part(trim(p.full_name), ' ', 1) || case when split_part(trim(p.full_name), ' ', 2) <> '' then ' ' || left(split_part(trim(p.full_name), ' ', 2), 1) || '.' else '' end), ''), 'Student') end
  from profiles p where p.id = p_user
$$;
revoke execute on function public.classroom_name(uuid) from public, anon, authenticated;

-- a class is live from its start until it is ended, or 4 hours
create or replace function public.classroom_is_live(r public.lesson_rooms) returns boolean
language sql stable as $$ select r.ended_at is null and r.started_at > now() - interval '4 hours' $$;

-- ---------- The host starts and ends the class ----------
create or replace function public.start_classroom(p_lesson uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lessons; c courses; r lesson_rooms; name text := 'askolar-' || replace(gen_random_uuid()::text, '-', '');
begin
  select * into l from lessons where id = p_lesson;
  if l.id is null or public.classroom_role(l.course_id) is distinct from 'host' then raise exception 'Lecture not found'; end if;
  select * into c from courses where id = l.course_id;
  if not c.published then raise exception 'Publish the course first'; end if;
  if c.tutor_id is not null and not tutor_is_open(c.tutor_id) then raise exception 'You can teach live once the Askolar team lists your tutor profile'; end if;
  select * into r from lesson_rooms where lesson_id = l.id;
  if r.lesson_id is not null and classroom_is_live(r) then
    return jsonb_build_object('room', r.room, 'started_at', r.started_at, 'role', 'host', 'name', classroom_name(auth.uid()));       -- already live: carry on
  end if;
  insert into lesson_rooms (lesson_id, course_id, room, started_at, started_by, ended_at) values (l.id, l.course_id, name, now(), auth.uid(), null)
  on conflict (lesson_id) do update set room = excluded.room, started_at = now(), started_by = auth.uid(), ended_at = null
  returning * into r;
  insert into classroom_visits (lesson_id, user_id, session, role) values (l.id, auth.uid(), r.started_at, 'host') on conflict do nothing;
  -- the students are told once per class
  insert into notifications (user_id, kind, title, body, link)
    select s, 'classroom.started', 'Class is live', left(l.title, 200), '#lesson-' || l.course_id || '-' || l.id
    from (select distinct s from public.course_students(l.course_id) s) q where s <> auth.uid() and public.course_fee_met(l.course_id, s);
  perform audit('classroom.start', 'lesson', l.id::text, jsonb_build_object('course', l.course_id), null);
  return jsonb_build_object('room', r.room, 'started_at', r.started_at, 'role', 'host', 'name', classroom_name(auth.uid()));
end $$;

create or replace function public.end_classroom(p_lesson uuid) returns void
language plpgsql security definer set search_path = public as $$
declare l lessons;
begin
  select * into l from lessons where id = p_lesson;
  if l.id is null or public.classroom_role(l.course_id) is distinct from 'host' then raise exception 'Lecture not found'; end if;
  update lesson_rooms set ended_at = now() where lesson_id = l.id and ended_at is null;
  perform audit('classroom.end', 'lesson', l.id::text, jsonb_build_object('course', l.course_id), null);
end $$;

-- ---------- Joining: the room name is given here and nowhere else ----------
create or replace function public.join_classroom(p_lesson uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare l lessons; r lesson_rooms; who text;
begin
  select * into l from lessons where id = p_lesson;
  who := case when l.id is null then null else public.classroom_role(l.course_id) end;
  if who is null then raise exception 'Lecture not found'; end if;
  select * into r from lesson_rooms where lesson_id = l.id;
  if r.lesson_id is null or not classroom_is_live(r) then raise exception 'This class is not live. The teacher starts it when it begins.'; end if;
  insert into classroom_visits (lesson_id, user_id, session, role) values (l.id, auth.uid(), r.started_at, who) on conflict do nothing;
  return jsonb_build_object('room', r.room, 'started_at', r.started_at, 'role', who, 'name', classroom_name(auth.uid()));
end $$;

-- ---------- What a page may know without the room name ----------
create or replace function public.classroom_state(p_lesson uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when l.id is null or public.classroom_role(l.course_id) is null then null else jsonb_build_object(
    'role', public.classroom_role(l.course_id),
    'live', coalesce(r.lesson_id is not null and public.classroom_is_live(r), false),
    'started_at', case when r.lesson_id is not null and public.classroom_is_live(r) then r.started_at end,
    'here', (select count(*) from classroom_visits v where r.lesson_id is not null and v.lesson_id = l.id and v.session = r.started_at and public.classroom_is_live(r))) end
  from (select 1) x left join lessons l on l.id = p_lesson left join lesson_rooms r on r.lesson_id = l.id
$$;
-- The classes I could join right now
create or replace function public.my_live_classes() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('lesson_id', l.id, 'course_id', c.id, 'title', l.title, 'course', c.title, 'started_at', r.started_at, 'role', public.classroom_role(c.id)) order by r.started_at desc), '[]'::jsonb)
  from lesson_rooms r join lessons l on l.id = r.lesson_id join courses c on c.id = l.course_id
  where auth.uid() is not null and public.classroom_is_live(r) and public.classroom_role(c.id) is not null
$$;
-- Who came to a class, for its host
create or replace function public.classroom_people(p_lesson uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when public.classroom_role(l.course_id) = 'host' then coalesce((select jsonb_agg(jsonb_build_object('user_id', v.user_id, 'name', display_name(v.user_id), 'role', v.role, 'joined_at', v.joined_at, 'session', v.session)
    order by v.session desc, v.joined_at) from classroom_visits v where v.lesson_id = l.id), '[]'::jsonb) end
  from lessons l where l.id = p_lesson
$$;

revoke execute on function public.start_classroom(uuid), public.end_classroom(uuid), public.join_classroom(uuid), public.classroom_state(uuid),
  public.my_live_classes(), public.classroom_people(uuid) from public, anon;
grant execute on function public.start_classroom(uuid), public.end_classroom(uuid), public.join_classroom(uuid), public.classroom_state(uuid),
  public.my_live_classes(), public.classroom_people(uuid) to authenticated, service_role;
revoke execute on function public.classroom_is_live(public.lesson_rooms) from public, anon, authenticated;
grant execute on function public.classroom_is_live(public.lesson_rooms) to service_role;
notify pgrst, 'reload schema';

-- >>> 20261226120000_askolar_products_own.sql
-- =====================================================================
-- Askolar 3.2, stage 1: Tutors and Compete are products of their own
--  The products a person chose ("interests") now include "tutors" and "challenges" (Compete),
--  and the order is kept: the first product is the one the person came for (for example the
--  front door they signed up from). Until now the database folded both into "explore" and
--  sorted the list, which lost the order.
-- Safe to run more than once. Changes no rows; nobody's saved choice is rewritten. A choice saved before
-- this update (it contains "explore" and neither new product) is read by the site as "Explore, Tutors and Compete".
-- =====================================================================

create or replace function public.set_interests(p_list text[]) returns text[]
language plpgsql security definer set search_path = public as $$
declare v text[];
begin
  if auth.uid() is null then raise exception 'Log in first'; end if;
  -- the seven choices, once each, in the order given; the old name "community" means Explore
  select coalesce(array_agg(y order by first_pos), '{}') into v from (
    select y, min(pos) as first_pos from (
      select case when x = 'community' then 'explore' else x end as y, pos
        from unnest(coalesce(p_list, '{}'::text[])) with ordinality as t(x, pos)) a
     where y in ('academy', 'studio', 'create', 'explore', 'school', 'tutors', 'challenges')
     group by y) b;
  update profiles set interests = v where id = auth.uid();
  return v;
end $$;
revoke execute on function public.set_interests(text[]) from public, anon;
grant execute on function public.set_interests(text[]) to authenticated, service_role;

-- >>> 20261227120000_askolar_arena.sql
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

-- >>> 20261228120000_askolar_studio.sql
-- =====================================================================
-- Askolar 3.2, stage 3: Tutor Studio. Run after 20261227120000_askolar_arena.sql. Safe to run again. Never deletes data.
--  • Recordings and files: a private Storage bucket "studio-files" (video, audio, PDF; 300 MB at most each). The database decides who may
--    read a file: the owner; for a class recording only that course's teacher, students and linked parents, and only for 30 days; for a lesson
--    recorded alone only people who may open the lesson once the tutor publishes it (or anyone, if the lesson is the free preview);
--    a tutor's video introduction once the tutor is listed.
--  • A clean-up function (purge_expired_files) deletes expired class recordings; it is scheduled with pg_cron when that is switched on.
--  • The whiteboard of a class is saved to the lecture when class ends; only people who may be in the class read it.
--  • Realtime: the channel "class:<lecture id>" can be joined only by people who may be in that class while it is live, and only the host sends.
--  • Library: lessons can hold labs, exams, other lectures and courses (only if the owner shared them) and files.
--  • Tutor front door: a free preview lesson, and the introduction video.
-- =====================================================================

alter table public.lessons add column if not exists free_preview boolean not null default false;
create unique index if not exists lessons_one_free_preview on public.lessons (course_id) where free_preview;
alter table public.courses add column if not exists shared_for_reuse boolean not null default false;

-- ---------- Files ----------
create table if not exists public.studio_files (
  id          uuid primary key default gen_random_uuid(),
  owner_id    uuid not null references public.profiles on delete cascade default auth.uid(),
  kind        text not null check (kind in ('class', 'solo', 'intro', 'video', 'pdf')),
  lesson_id   uuid references public.lessons on delete cascade,
  title       text not null default '' check (length(title) <= 120),
  path        text not null unique check (path ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}\.(webm|mp4|pdf)$'),
  mime        text not null check (mime in ('video/webm', 'video/mp4', 'audio/webm', 'application/pdf')),
  size_bytes  bigint not null check (size_bytes between 1 and 314572800),
  seconds     int check (seconds is null or seconds between 0 and 14400),
  trim_start  int not null default 0 check (trim_start >= 0),
  trim_end    int check (trim_end is null or trim_end > trim_start),
  published   boolean not null default false,
  expires_at  timestamptz,
  created_at  timestamptz not null default now(),
  check (kind <> 'class' or (lesson_id is not null and not published and expires_at is not null)),
  check (kind in ('class') or expires_at is null)
);
create index if not exists studio_files_owner on public.studio_files (owner_id, created_at desc);
create index if not exists studio_files_lesson on public.studio_files (lesson_id) where lesson_id is not null;
create index if not exists studio_files_expiry on public.studio_files (expires_at) where expires_at is not null;
alter table public.studio_files enable row level security;
drop policy if exists "studio files owner" on public.studio_files;
create policy "studio files owner" on public.studio_files for select to authenticated using (owner_id = auth.uid() or public.is_platform_admin());
-- every change goes through the functions below
revoke insert, update, delete on public.studio_files from anon, authenticated;
grant select on public.studio_files to authenticated;
revoke all on public.studio_files from anon;

alter table public.tutor_profiles add column if not exists intro_file uuid references public.studio_files on delete set null;

-- ---------- Who may use the studio, and who may read a file ----------
create or replace function public.studio_role() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from profiles p where p.id = auth.uid() and p.role in ('tutor', 'teacher', 'educator', 'admin'))
$$;

create or replace function public.can_view_file(p_path text) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare f studio_files; l lessons; c courses;
begin
  select * into f from studio_files where path = p_path;
  if f.id is null then return false; end if;
  if auth.uid() is not null and (f.owner_id = auth.uid() or public.is_platform_admin()) then return true; end if;
  if f.kind = 'intro' then return f.published and public.tutor_is_open(f.owner_id); end if;
  if f.lesson_id is null then return false; end if;
  select * into l from lessons where id = f.lesson_id;
  select * into c from courses where id = l.course_id;
  if f.kind = 'class' then
    return f.expires_at > now() and auth.uid() is not null and public.classroom_role(l.course_id) is not null;
  end if;
  if not f.published then return false; end if;
  -- the free preview of an open tutor's published course is public; everything else needs the right to open the lecture
  if l.free_preview and c.published and c.tutor_id is not null and public.tutor_is_open(c.tutor_id) then return true; end if;
  return auth.uid() is not null and public.lesson_open(l.id);
end $$;

-- Storage: a private bucket, and rules that ask the database
do $$ begin
  if to_regclass('storage.buckets') is not null then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
    values ('studio-files', 'studio-files', false, 314572800, array['video/webm', 'video/mp4', 'audio/webm', 'application/pdf'])
    on conflict (id) do update set public = false, file_size_limit = 314572800, allowed_mime_types = excluded.allowed_mime_types;
  end if;
  if to_regclass('storage.objects') is not null then
    drop policy if exists "studio files read" on storage.objects;
    create policy "studio files read" on storage.objects for select to anon, authenticated using (bucket_id = 'studio-files' and public.can_view_file(name));
    drop policy if exists "studio files upload" on storage.objects;
    create policy "studio files upload" on storage.objects for insert to authenticated
      with check (bucket_id = 'studio-files' and (storage.foldername(name))[1] = auth.uid()::text and public.studio_role());
    drop policy if exists "studio files change" on storage.objects;
    create policy "studio files change" on storage.objects for update to authenticated
      using (bucket_id = 'studio-files' and (storage.foldername(name))[1] = auth.uid()::text) with check (bucket_id = 'studio-files' and (storage.foldername(name))[1] = auth.uid()::text);
    drop policy if exists "studio files remove" on storage.objects;
    create policy "studio files remove" on storage.objects for delete to authenticated using (bucket_id = 'studio-files' and (storage.foldername(name))[1] = auth.uid()::text);
  end if;
end $$;

-- ---------- Registering, publishing, attaching, deleting ----------
create or replace function public.register_file(p_kind text, p_path text, p_mime text, p_size bigint, p_seconds int default null, p_title text default '',
  p_lesson uuid default null, p_trim_start int default 0, p_trim_end int default null) returns uuid
language plpgsql security definer set search_path = public as $$
declare id uuid; exp timestamptz;
begin
  if auth.uid() is null or not public.studio_role() then raise exception 'Only tutors and teachers can use the studio'; end if;
  if split_part(coalesce(p_path, ''), '/', 1) <> auth.uid()::text then raise exception 'Files are kept in your own folder'; end if;
  if p_kind in ('class', 'solo', 'video', 'pdf') and p_lesson is not null and not public.staff_of_course(public.lesson_course(p_lesson)) then
    raise exception 'You can only add files to your own lectures'; end if;
  if p_kind = 'class' and p_lesson is null then raise exception 'A class recording belongs to a lecture'; end if;
  if p_kind = 'intro' and not public.is_tutor() then raise exception 'Only tutors have an introduction video'; end if;
  if p_kind = 'intro' and p_lesson is not null then raise exception 'An introduction video is not part of a lecture'; end if;
  if p_kind = 'pdf' and p_mime <> 'application/pdf' then raise exception 'That is not a PDF'; end if;
  if p_kind <> 'pdf' and p_mime = 'application/pdf' then raise exception 'That is a PDF, not a video'; end if;
  exp := case when p_kind = 'class' then now() + interval '30 days' end;
  insert into studio_files (owner_id, kind, lesson_id, title, path, mime, size_bytes, seconds, trim_start, trim_end, expires_at)
  values (auth.uid(), p_kind, p_lesson, left(coalesce(p_title, ''), 120), p_path, p_mime, p_size, p_seconds, greatest(0, coalesce(p_trim_start, 0)), p_trim_end, exp) returning studio_files.id into id;
  perform audit('studio.file', 'studio_file', id::text, jsonb_build_object('kind', p_kind), null);
  return id;
end $$;

create or replace function public.set_file_published(p_id uuid, p_published boolean) returns void
language plpgsql security definer set search_path = public as $$
declare f studio_files;
begin
  select * into f from studio_files where id = p_id and owner_id = auth.uid();
  if f.id is null then raise exception 'File not found'; end if;
  if f.kind = 'class' and p_published then raise exception 'A class recording stays with the class and is deleted after 30 days. Record the lesson alone to publish it.'; end if;
  update studio_files set published = coalesce(p_published, false) where id = f.id;
end $$;

create or replace function public.attach_file_to_lesson(p_id uuid, p_lesson uuid) returns void
language plpgsql security definer set search_path = public as $$
declare f studio_files;
begin
  select * into f from studio_files where id = p_id and owner_id = auth.uid();
  if f.id is null then raise exception 'File not found'; end if;
  if f.kind in ('class', 'intro') then raise exception 'This file cannot be moved to another lecture'; end if;
  if p_lesson is not null and not public.staff_of_course(public.lesson_course(p_lesson)) then raise exception 'You can only add files to your own lectures'; end if;
  update studio_files set lesson_id = p_lesson where id = f.id;
end $$;

create or replace function public.delete_file(p_id uuid) returns void
language plpgsql security definer set search_path = public as $$
declare f studio_files;
begin
  select * into f from studio_files where id = p_id and owner_id = auth.uid();
  if f.id is null then raise exception 'File not found'; end if;
  if to_regclass('storage.objects') is not null then execute 'delete from storage.objects where bucket_id = $1 and name = $2' using 'studio-files', f.path; end if;
  delete from studio_files where id = f.id;
end $$;

create or replace function public.set_tutor_intro(p_id uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_tutor() then raise exception 'Only tutors have a profile'; end if;
  if p_id is not null and not exists (select 1 from studio_files where id = p_id and owner_id = auth.uid() and kind = 'intro') then raise exception 'That is not your introduction video'; end if;
  update tutor_profiles set intro_file = p_id where user_id = auth.uid();
  if p_id is not null then update studio_files set published = true where id = p_id; end if;
end $$;

create or replace function public.set_free_preview(p_lesson uuid, p_on boolean) returns void
language plpgsql security definer set search_path = public as $$
declare cid uuid := public.lesson_course(p_lesson);
begin
  if cid is null or not public.staff_of_course(cid) then raise exception 'Lecture not found'; end if;
  if p_on then update lessons set free_preview = false where course_id = cid and free_preview and id <> p_lesson; end if;
  update lessons set free_preview = coalesce(p_on, false) where id = p_lesson;
end $$;

-- the files of one lecture that I may read
create or replace function public.lesson_files(p_lesson uuid)
returns table (id uuid, kind text, title text, path text, mime text, seconds int, trim_start int, trim_end int, size_bytes bigint, published boolean, expires_at timestamptz, mine boolean)
language sql stable security definer set search_path = public as $$
  select f.id, f.kind, f.title, f.path, f.mime, f.seconds, f.trim_start, f.trim_end, f.size_bytes, f.published, f.expires_at, f.owner_id = auth.uid()
  from studio_files f where f.lesson_id = p_lesson and public.can_view_file(f.path) order by f.created_at
$$;
create or replace function public.my_files()
returns table (id uuid, kind text, title text, path text, mime text, seconds int, trim_start int, trim_end int, size_bytes bigint, published boolean, expires_at timestamptz, lesson_id uuid, lesson text, created_at timestamptz)
language sql stable security definer set search_path = public as $$
  select f.id, f.kind, f.title, f.path, f.mime, f.seconds, f.trim_start, f.trim_end, f.size_bytes, f.published, f.expires_at, f.lesson_id, l.title, f.created_at
  from studio_files f left join lessons l on l.id = f.lesson_id where f.owner_id = auth.uid() order by f.created_at desc
$$;

-- clean-up: class recordings are deleted after 30 days (run by pg_cron, or by hand as the service role)
create or replace function public.purge_expired_files() returns int
language plpgsql security definer set search_path = public as $$
declare n int := 0; r record;
begin
  for r in select id, path from studio_files where expires_at is not null and expires_at < now() loop
    if to_regclass('storage.objects') is not null then execute 'delete from storage.objects where bucket_id = $1 and name = $2' using 'studio-files', r.path; end if;
    delete from studio_files where id = r.id; n := n + 1;
  end loop;
  return n;
end $$;
do $$ begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.unschedule(jobid) from cron.job where jobname = 'askolar-purge-recordings';
    perform cron.schedule('askolar-purge-recordings', '17 3 * * *', 'select public.purge_expired_files()');
  end if;
exception when others then raise notice 'pg_cron is not set up here, run purge_expired_files() by hand or from a schedule: %', sqlerrm;
end $$;

-- ---------- The whiteboard of a class ----------
create table if not exists public.lesson_boards (
  lesson_id uuid not null references public.lessons on delete cascade,
  session   timestamptz not null,
  data      jsonb not null check (jsonb_typeof(data) = 'array' and length(data::text) <= 400000),
  saved_by  uuid references public.profiles on delete set null,
  saved_at  timestamptz not null default now(),
  primary key (lesson_id, session)
);
alter table public.lesson_boards enable row level security;
revoke all on public.lesson_boards from anon, authenticated;     -- only the functions below touch it

create or replace function public.save_board(p_lesson uuid, p_data jsonb) returns void
language plpgsql security definer set search_path = public as $$
declare cid uuid := public.lesson_course(p_lesson); s timestamptz;
begin
  if cid is null or not public.staff_of_course(cid) then raise exception 'Lecture not found'; end if;
  if jsonb_typeof(p_data) <> 'array' then raise exception 'That is not a whiteboard'; end if;
  if length(p_data::text) > 400000 then raise exception 'The whiteboard is too big to save. Clear it and start again.'; end if;
  select started_at into s from lesson_rooms where lesson_id = p_lesson;
  insert into lesson_boards (lesson_id, session, data, saved_by) values (p_lesson, coalesce(s, now()), p_data, auth.uid())
  on conflict (lesson_id, session) do update set data = excluded.data, saved_by = excluded.saved_by, saved_at = now();
end $$;
create or replace function public.lesson_board(p_lesson uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select b.data from lesson_boards b where b.lesson_id = p_lesson and public.classroom_role(public.lesson_course(p_lesson)) is not null
  order by b.session desc limit 1
$$;

-- ---------- Realtime: the channel of one class ----------
create or replace function public.class_channel_role(p_topic text) returns text
language plpgsql stable security definer set search_path = public as $$
declare lid uuid; r text; live boolean;
begin
  if auth.uid() is null or p_topic !~ '^class:[0-9a-f-]{36}$' then return null; end if;
  lid := substr(p_topic, 7)::uuid;
  r := public.classroom_role(public.lesson_course(lid));
  if r is null then return null; end if;
  select exists (select 1 from lesson_rooms x where x.lesson_id = lid and x.ended_at is null and x.started_at > now() - interval '4 hours') into live;
  if r = 'host' then return r; end if;          -- the host may open the channel before starting
  return case when live then r end;
end $$;
do $$ begin
  if to_regclass('realtime.messages') is not null then
    execute 'alter table realtime.messages enable row level security';
    execute 'drop policy if exists "class channel read" on realtime.messages';
    execute $p$create policy "class channel read" on realtime.messages for select to authenticated using (public.class_channel_role((select realtime.topic())) is not null)$p$;
    execute 'drop policy if exists "class channel send" on realtime.messages';
    execute $p$create policy "class channel send" on realtime.messages for insert to authenticated with check (public.class_channel_role((select realtime.topic())) = 'host')$p$;
  end if;
end $$;

-- ---------- Library: what a lecture holds ----------
create table if not exists public.lesson_items (
  id        uuid primary key default gen_random_uuid(),
  lesson_id uuid not null references public.lessons on delete cascade,
  kind      text not null check (kind in ('lab', 'exam', 'lecture', 'course', 'file')),
  ref       text not null check (length(ref) between 1 and 80),
  title     text not null default '' check (length(title) <= 160),
  position  int not null default 0,
  created_at timestamptz not null default now(),
  unique (lesson_id, kind, ref)
);
create index if not exists lesson_items_lesson on public.lesson_items (lesson_id, position);
alter table public.lesson_items enable row level security;
drop policy if exists "lesson items read" on public.lesson_items;
create policy "lesson items read" on public.lesson_items for select to authenticated using (public.lesson_open(lesson_id));
drop policy if exists "lesson items write" on public.lesson_items;
create policy "lesson items write" on public.lesson_items for all to authenticated
  using (public.staff_of_course(public.lesson_course(lesson_id))) with check (public.staff_of_course(public.lesson_course(lesson_id)));
grant select, insert, update, delete on public.lesson_items to authenticated;
revoke all on public.lesson_items from anon;

-- what may be put in: a lab by its id; an exam the person can see; a file of their own; a course or lecture they teach, or one its owner shared
create or replace function public.guard_lesson_item() returns trigger
language plpgsql security definer set search_path = public as $$
declare cid uuid; ok boolean := false;
begin
  if new.kind = 'lab' then ok := new.ref ~ '^[a-z0-9][a-z0-9-]{1,60}$';
  elsif new.kind = 'file' then ok := new.ref ~ '^[0-9a-f-]{36}$' and exists (select 1 from studio_files f where f.id = new.ref::uuid and f.owner_id = auth.uid());
  elsif new.kind = 'exam' then ok := new.ref ~ '^[0-9a-f-]{36}$' and exists (select 1 from exams e where e.id = new.ref::uuid and (e.created_by = auth.uid() or public.is_platform_admin()));
  elsif new.kind in ('course', 'lecture') then
    cid := case when new.ref !~ '^[0-9a-f-]{36}$' then null when new.kind = 'course' then new.ref::uuid else public.lesson_course(new.ref::uuid) end;
    ok := cid is not null and (public.staff_of_course(cid) or exists (select 1 from courses c where c.id = cid and c.published and c.shared_for_reuse));
  end if;
  if not ok then raise exception 'You can only add your own things, or things whose owner shared them'; end if;
  return new;
end $$;
drop trigger if exists lesson_items_guard on public.lesson_items;
create trigger lesson_items_guard before insert or update on public.lesson_items for each row execute function public.guard_lesson_item();

-- search what I may reuse: my own courses and lectures, and published courses their owners shared
create or replace function public.library_search(p_q text default '') returns jsonb
language sql stable security definer set search_path = public as $$
  with q as (select '%' || lower(trim(coalesce(p_q, ''))) || '%' as t)
  select jsonb_build_object(
    'courses', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'title', c.title, 'mine', public.staff_of_course(c.id), 'owner', p.full_name) order by c.title)
      from courses c left join profiles p on p.id = coalesce(c.tutor_id, c.created_by), q
      where lower(c.title) like q.t and (public.staff_of_course(c.id) or (c.published and c.shared_for_reuse))), '[]'::jsonb),
    'lectures', coalesce((select jsonb_agg(jsonb_build_object('id', l.id, 'title', l.title, 'course', c.title, 'mine', public.staff_of_course(c.id)) order by c.title, l.position)
      from lessons l join courses c on c.id = l.course_id, q
      where lower(l.title) like q.t and (public.staff_of_course(c.id) or (c.published and c.shared_for_reuse)) limit 40), '[]'::jsonb),
    'exams', coalesce((select jsonb_agg(jsonb_build_object('id', e.id, 'title', e.title) order by e.title) from exams e, q
      where lower(e.title) like q.t and (e.created_by = auth.uid() or public.is_platform_admin())), '[]'::jsonb))
  where auth.uid() is not null and public.studio_role()
$$;

-- ---------- The tutor's front door ----------
create or replace function public.tutor_front(p_username text) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('username', p.username,
    'intro', (select f.path from studio_files f where f.id = t.intro_file and f.published),
    'intro_seconds', (select f.seconds from studio_files f where f.id = t.intro_file and f.published),
    'preview', coalesce((select jsonb_agg(jsonb_build_object('course_id', c.id, 'course', c.title, 'lesson_id', l.id, 'title', l.title, 'takeaways', l.takeaways,
        'files', coalesce((select jsonb_agg(jsonb_build_object('title', f.title, 'path', f.path, 'seconds', f.seconds, 'trim_start', f.trim_start, 'trim_end', f.trim_end)) from studio_files f where f.lesson_id = l.id and f.published and f.kind in ('solo', 'video')), '[]'::jsonb)))
      from courses c join lessons l on l.course_id = c.id and l.free_preview where c.tutor_id = p.id and c.published), '[]'::jsonb))
  from profiles p join tutor_profiles t on t.user_id = p.id where lower(p.username) = lower(coalesce(p_username, '')) and public.tutor_is_open(p.id)
$$;

-- ---------- Who may call what ----------
revoke execute on function public.studio_role(), public.can_view_file(text), public.register_file(text, text, text, bigint, int, text, uuid, int, int), public.set_file_published(uuid, boolean),
  public.attach_file_to_lesson(uuid, uuid), public.delete_file(uuid), public.set_tutor_intro(uuid), public.set_free_preview(uuid, boolean), public.lesson_files(uuid), public.my_files(),
  public.purge_expired_files(), public.save_board(uuid, jsonb), public.lesson_board(uuid), public.class_channel_role(text), public.library_search(text), public.tutor_front(text), public.guard_lesson_item()
  from public, anon, authenticated;
grant execute on function public.studio_role(), public.register_file(text, text, text, bigint, int, text, uuid, int, int), public.set_file_published(uuid, boolean),
  public.attach_file_to_lesson(uuid, uuid), public.delete_file(uuid), public.set_tutor_intro(uuid), public.set_free_preview(uuid, boolean), public.lesson_files(uuid), public.my_files(),
  public.save_board(uuid, jsonb), public.lesson_board(uuid), public.class_channel_role(text), public.library_search(text) to authenticated, service_role;
grant execute on function public.can_view_file(text), public.tutor_front(text) to anon, authenticated, service_role;     -- visitors may see a listed tutor's introduction and free preview
grant execute on function public.purge_expired_files() to service_role;

-- >>> 20261229120000_askolar_hardening_visitors.sql
-- =====================================================================
-- Askolar 3.2, stage 4 (part 1): visitors can no longer call functions that only make sense after login.
-- New file, safe to run again. It only removes the right to run a function from signed-out visitors ("anon");
-- signed-in people (authenticated) and the server (service_role) keep exactly what they had. No data is touched,
-- no row-level rule is changed. Public pages keep working: the functions they need are not in this list.
-- =====================================================================
do $$
declare f text;
begin
  foreach f in array array[
    -- trigger functions (nobody should call them through the API; later migrations had opened them again)
    'guard_course_lecture()', 'guard_course_section()', 'guard_lecture_question()', 'guard_lesson_lecture()',
    'notify_course_announcement()', 'notify_lecture_answer()', 'stamp_announcement()',
    -- actions that need an account
    'claim_certificates()', 'complete_code_lab(text)', 'finish_signup(text)', 'get_exam_paper(uuid)', 'join_class(text)',
    'mark_notifications_read(uuid[])', 'mark_submission(uuid,numeric,boolean,text)', 'rate(text,text,integer,text)',
    'rating_details(text,text)', 'rating_summary(text,text[])', 'reset_class_code(uuid)', 'resolve_report(uuid,text,text)',
    'save_course(jsonb,jsonb,jsonb)', 'save_exam(jsonb,jsonb)', 'set_age_band(uuid,text)',
    'submit_challenge(uuid,text,uuid,text)', 'submit_exam(uuid,jsonb,timestamptz)', 'track_lab(text,text,text,integer,integer)',
    -- reads that need an account
    'class_leaderboard(uuid)', 'class_people(uuid)', 'certificate_status(uuid)', 'my_role()'
  ] loop
    if to_regprocedure('public.' || f) is not null then
      execute format('revoke execute on function public.%s from public, anon', f);
    end if;
  end loop;
end $$;
notify pgrst, 'reload schema';

-- >>> 20261230120000_askolar_hardening_speed.sql
-- =====================================================================
-- Askolar 3.2, stage 4 (part 2): faster rules and indexes. New file, safe to run again. No data is changed or removed and no
-- rule gets weaker: every rule keeps the same meaning.
--  1. Row-level rules that call auth.uid() now call (select auth.uid()), so Postgres works it out once per query and not
--     once per row. (select auth.uid()) is the same value for the whole query, so who may see what does not change.
--     Only the USING / WITH CHECK text changes; the command, the roles and the name of every rule stay as they are.
--  2. Every foreign key in the public schema that has no index starting with its columns gets one (joins and deletes of
--     the parent row no longer scan the whole table).
-- Production note: creating an index briefly blocks writes to that table. The tables are small today; run it at a quiet time.
-- =====================================================================
do $$
declare p record; q text; w text; changed int := 0;
  marker constant text := '@@WRAPPED_UID@@';
begin
  for p in select schemaname, tablename, policyname, qual, with_check from pg_policies
           where schemaname = 'public' and (coalesce(qual, '') like '%auth.uid()%' or coalesce(with_check, '') like '%auth.uid()%') loop
    q := p.qual; w := p.with_check;
    if q is not null then
      q := replace(replace(replace(q, '( SELECT auth.uid() AS uid)', marker), 'auth.uid()', '( SELECT auth.uid() AS uid)'), marker, '( SELECT auth.uid() AS uid)');
    end if;
    if w is not null then
      w := replace(replace(replace(w, '( SELECT auth.uid() AS uid)', marker), 'auth.uid()', '( SELECT auth.uid() AS uid)'), marker, '( SELECT auth.uid() AS uid)');
    end if;
    if q is not distinct from p.qual and w is not distinct from p.with_check then continue; end if;
    execute format('alter policy %I on %I.%I%s%s', p.policyname, p.schemaname, p.tablename,
      case when q is not null then ' using (' || q || ')' else '' end,
      case when w is not null then ' with check (' || w || ')' else '' end);
    changed := changed + 1;
  end loop;
  raise notice 'Askolar hardening: % rules now use (select auth.uid())', changed;
end $$;

do $$
declare f record; made int := 0;
begin
  for f in
    select c.conrelid::regclass as tbl, c.conname, c.conkey, c.conrelid,
           (select string_agg(quote_ident(a.attname), ', ' order by k.ord) from unnest(c.conkey) with ordinality k(attnum, ord) join pg_attribute a on a.attrelid = c.conrelid and a.attnum = k.attnum) as cols,
           (select string_agg(a.attname, '_' order by k.ord) from unnest(c.conkey) with ordinality k(attnum, ord) join pg_attribute a on a.attrelid = c.conrelid and a.attnum = k.attnum) as nm
    from pg_constraint c join pg_class t on t.oid = c.conrelid join pg_namespace n on n.oid = t.relnamespace
    where c.contype = 'f' and n.nspname = 'public' and t.relkind = 'r'
      and not exists (select 1 from pg_index i where i.indrelid = c.conrelid and i.indisvalid and i.indpred is null
                      and (string_to_array(i.indkey::text, ' ')::int2[])[1:cardinality(c.conkey)] = c.conkey)
  loop
    execute format('create index if not exists %I on %s (%s)', left('fk_' || (select relname from pg_class where oid = f.conrelid) || '_' || f.nm, 63), f.tbl, f.cols);
    made := made + 1;
  end loop;
  raise notice 'Askolar hardening: % foreign-key indexes added', made;
end $$;
notify pgrst, 'reload schema';

-- >>> 20261231120000_askolar_library_books.sql
-- Askolar 3.2: the book library (links to official textbooks, national exam information and free guides).
-- Made by tools/build_library.py from tools/library/books.json. Rerunnable: it keeps everything else and refreshes these rows.
-- Askolar does not host the books: every row is a link to the publisher or the Ministry.
create table if not exists public.library_books (
  id        text primary key check (id ~ '^[a-z0-9-]+$'),
  country   text not null check (country ~ '^[A-Z]{2,3}$'),
  kind      text not null check (kind in ('textbook', 'teacher_guide', 'exam', 'guide', 'framework')),
  subject   text not null check (subject ~ '^[a-z-]+$'),
  grade     text not null check (length(grade) between 1 and 12),
  title     text not null check (length(title) between 1 and 200),
  lang      text not null default 'en' check (length(lang) between 2 and 8),
  source    text not null default '' check (length(source) <= 120),
  url       text not null check (url ~ '^https://[^[:space:]]+$' and length(url) <= 500),
  how       text not null default 'portal' check (how in ('file', 'portal')),
  checked   date,
  note      text not null default '' check (length(note) <= 300),
  position  int not null default 0,
  published boolean not null default true,
  created_at timestamptz not null default now()
);
alter table public.library_books enable row level security;
-- the rules are only created when missing, so running this file again never undoes a later, stricter rule (20261231130000 replaces "library read")
do $$ begin
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'library_books' and policyname = 'library read') then
    create policy "library read" on public.library_books for select using (published or public.is_admin());
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'library_books' and policyname = 'library admin write') then
    create policy "library admin write" on public.library_books for all using (public.is_admin()) with check (public.is_admin());
  end if;
end $$;
revoke all on public.library_books from anon, authenticated;
grant select on public.library_books to anon, authenticated;
grant insert, update, delete on public.library_books to authenticated;   -- the policy above lets only an Askolar admin through
insert into public.library_books (id, country, kind, subject, grade, title, lang, source, url, how, checked, note, position) values
  ('et-mathematics-g9-student', 'ET', 'textbook', 'mathematics', '9', 'Mathematics, Grade 9: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 1),
  ('et-mathematics-g10-student', 'ET', 'textbook', 'mathematics', '10', 'Mathematics, Grade 10: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 2),
  ('et-mathematics-g11-student', 'ET', 'textbook', 'mathematics', '11', 'Mathematics, Grade 11: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 3),
  ('et-mathematics-g12-student', 'ET', 'textbook', 'mathematics', '12', 'Mathematics, Grade 12: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 4),
  ('et-mathematics-teacher', 'ET', 'teacher_guide', 'mathematics', '9-12', 'Mathematics: teacher guides, Grades 9 to 12', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Teacher guides sit next to the student textbooks on the same portal.', 5),
  ('et-physics-g9-student', 'ET', 'textbook', 'physics', '9', 'Physics, Grade 9: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 6),
  ('et-physics-g10-student', 'ET', 'textbook', 'physics', '10', 'Physics, Grade 10: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 7),
  ('et-physics-g11-student', 'ET', 'textbook', 'physics', '11', 'Physics, Grade 11: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 8),
  ('et-physics-g12-student', 'ET', 'textbook', 'physics', '12', 'Physics, Grade 12: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 9),
  ('et-physics-teacher', 'ET', 'teacher_guide', 'physics', '9-12', 'Physics: teacher guides, Grades 9 to 12', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Teacher guides sit next to the student textbooks on the same portal.', 10),
  ('et-chemistry-g9-student', 'ET', 'textbook', 'chemistry', '9', 'Chemistry, Grade 9: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 11),
  ('et-chemistry-g10-student', 'ET', 'textbook', 'chemistry', '10', 'Chemistry, Grade 10: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 12),
  ('et-chemistry-g11-student', 'ET', 'textbook', 'chemistry', '11', 'Chemistry, Grade 11: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 13),
  ('et-chemistry-g12-student', 'ET', 'textbook', 'chemistry', '12', 'Chemistry, Grade 12: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 14),
  ('et-chemistry-teacher', 'ET', 'teacher_guide', 'chemistry', '9-12', 'Chemistry: teacher guides, Grades 9 to 12', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Teacher guides sit next to the student textbooks on the same portal.', 15),
  ('et-biology-g9-student', 'ET', 'textbook', 'biology', '9', 'Biology, Grade 9: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 16),
  ('et-biology-g10-student', 'ET', 'textbook', 'biology', '10', 'Biology, Grade 10: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 17),
  ('et-biology-g11-student', 'ET', 'textbook', 'biology', '11', 'Biology, Grade 11: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 18),
  ('et-biology-g12-student', 'ET', 'textbook', 'biology', '12', 'Biology, Grade 12: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 19),
  ('et-biology-teacher', 'ET', 'teacher_guide', 'biology', '9-12', 'Biology: teacher guides, Grades 9 to 12', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Teacher guides sit next to the student textbooks on the same portal.', 20),
  ('et-ict-g9-student', 'ET', 'textbook', 'ict', '9', 'Information technology, Grade 9: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 21),
  ('et-ict-g10-student', 'ET', 'textbook', 'ict', '10', 'Information technology, Grade 10: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 22),
  ('et-ict-g11-student', 'ET', 'textbook', 'ict', '11', 'Information technology, Grade 11: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 23),
  ('et-ict-g12-student', 'ET', 'textbook', 'ict', '12', 'Information technology, Grade 12: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 24),
  ('et-ict-teacher', 'ET', 'teacher_guide', 'ict', '9-12', 'Information technology: teacher guides, Grades 9 to 12', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Teacher guides sit next to the student textbooks on the same portal.', 25),
  ('et-technical-drawing-g9-student', 'ET', 'textbook', 'technical-drawing', '9', 'Technical drawing, Grade 9: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 26),
  ('et-technical-drawing-g10-student', 'ET', 'textbook', 'technical-drawing', '10', 'Technical drawing, Grade 10: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 27),
  ('et-technical-drawing-g11-student', 'ET', 'textbook', 'technical-drawing', '11', 'Technical drawing, Grade 11: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 28),
  ('et-technical-drawing-g12-student', 'ET', 'textbook', 'technical-drawing', '12', 'Technical drawing, Grade 12: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 29),
  ('et-technical-drawing-teacher', 'ET', 'teacher_guide', 'technical-drawing', '9-12', 'Technical drawing: teacher guides, Grades 9 to 12', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Teacher guides sit next to the student textbooks on the same portal.', 30),
  ('et-mathematics-g7-student', 'ET', 'textbook', 'mathematics', '7', 'Mathematics, Grade 7: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 31),
  ('et-mathematics-g8-student', 'ET', 'textbook', 'mathematics', '8', 'Mathematics, Grade 8: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 32),
  ('et-general-science-g7-student', 'ET', 'textbook', 'general-science', '7', 'General science, Grade 7: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 33),
  ('et-general-science-g8-student', 'ET', 'textbook', 'general-science', '8', 'General science, Grade 8: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://elearn.moe.gov.et/', 'portal', null, 'Open the Ministry eLearn portal, choose the subject and the grade.', 34),
  ('et-english-g9-student', 'ET', 'textbook', 'english', '9', 'English, Grade 9: student textbook', 'en', 'Ministry of Education, Ethiopia', 'https://learn-english.moe.gov.et/storage/English%20Textbook/15.%20English%20Grade%209%20TextbookFinal_June%2030.pdf', 'file', '2026-12-23'::date, 'A PDF file from the Ministry English portal.', 35),
  ('et-english-portal', 'ET', 'guide', 'english', 'all', 'Ministry English learning portal', 'en', 'Ministry of Education, Ethiopia', 'https://learn-english.moe.gov.et/', 'portal', '2026-12-23'::date, 'English textbooks and learning material from the Ministry.', 36),
  ('et-framework', 'ET', 'framework', 'all', 'all', 'Curriculum framework for Ethiopian education (KG to Grade 12)', 'en', 'Ministry of Education, Ethiopia', 'https://moe.gov.et/storage/Books/Curriculum%20Framework%20for%20Ethiopian%20Education%20(KG%20%E2%80%93%20Grade%2012).pdf', 'file', '2026-12-23'::date, 'What each stage of school is meant to teach, from the Ministry.', 37),
  ('et-exam-info', 'ET', 'exam', 'all', '12', 'Grade 12 national exam: official information desk', 'en', 'Ministry of Education, Ethiopia', 'https://examinfo.moe.gov.et/', 'portal', '2026-12-23'::date, 'Subjects, dates, structure and notices for the Grade 12 national exam (Ethiopian Secondary School Leaving Certificate Examination).', 38),
  ('et-exam-about', 'ET', 'exam', 'all', '12', 'About the Grade 12 national exam', 'en', 'Ministry of Education, Ethiopia', 'https://examinfo.moe.gov.et/about', 'portal', '2026-12-23'::date, 'How the exam is run and who runs it.', 39),
  ('et-moe', 'ET', 'guide', 'all', 'all', 'Ministry of Education, Ethiopia: books and documents', 'en', 'Ministry of Education, Ethiopia', 'https://moe.gov.et/', 'portal', '2026-12-23'::date, 'The Ministry website. Official papers and notices are published here.', 40),
  ('ext-khan', 'ALL', 'guide', 'all', 'all', 'Khan Academy: free lessons in maths, physics, chemistry and biology', 'en', 'Khan Academy', 'https://www.khanacademy.org/', 'portal', '2026-12-23'::date, 'Free videos and practice.', 41),
  ('ext-openstax', 'ALL', 'guide', 'all', '11-12', 'OpenStax: free open textbooks for science and maths', 'en', 'OpenStax, Rice University', 'https://openstax.org/', 'portal', '2026-12-23'::date, 'Free textbooks under an open licence. Written for other countries, so use them beside the Ethiopian books.', 42),
  ('ext-libretexts', 'ALL', 'guide', 'all', '11-12', 'LibreTexts: free open textbooks', 'en', 'LibreTexts', 'https://libretexts.org/', 'portal', '2026-12-23'::date, 'Free chemistry, physics, biology and maths texts.', 43),
  ('ext-phet', 'ALL', 'guide', 'all', 'all', 'PhET: free science and maths simulations', 'en', 'University of Colorado Boulder', 'https://phet.colorado.edu/', 'portal', '2026-12-23'::date, 'Simulations to try beside the Askolar labs.', 44),
  ('et-kh-mathematics-g9', 'ET', 'textbook', 'mathematics', '9', 'Mathematics, Grade 9: student textbook (new curriculum, PDF page)', 'en', 'Kehulum (third-party site)', 'https://kehulum.com/student-textbook/new/grade-9/mathematics', 'portal', '2026-12-23'::date, 'A copy of the Ministry book on a third-party site, with a download button. Ministry original: eLearn portal.', 45),
  ('et-kh-physics-g9', 'ET', 'textbook', 'physics', '9', 'Physics, Grade 9: student textbook (new curriculum, PDF page)', 'en', 'Kehulum (third-party site)', 'https://kehulum.com/student-textbook/new/grade-9/physics', 'portal', '2026-12-23'::date, 'A copy of the Ministry book on a third-party site, with a download button. Ministry original: eLearn portal.', 46),
  ('et-kh-chemistry-g9', 'ET', 'textbook', 'chemistry', '9', 'Chemistry, Grade 9: student textbook (new curriculum, PDF page)', 'en', 'Kehulum (third-party site)', 'https://kehulum.com/student-textbook/new/grade-9/chemistry', 'portal', '2026-12-23'::date, 'A copy of the Ministry book on a third-party site, with a download button. Ministry original: eLearn portal.', 47),
  ('et-kh-biology-g9', 'ET', 'textbook', 'biology', '9', 'Biology, Grade 9: student textbook (new curriculum, PDF page)', 'en', 'Kehulum (third-party site)', 'https://kehulum.com/student-textbook/new/grade-9/biology', 'portal', '2026-12-23'::date, 'A copy of the Ministry book on a third-party site, with a download button. Ministry original: eLearn portal.', 48),
  ('et-kh-ict-g9', 'ET', 'textbook', 'ict', '9', 'Information technology, Grade 9: student textbook (new curriculum, PDF page)', 'en', 'Kehulum (third-party site)', 'https://kehulum.com/student-textbook/new/grade-9/information-technology', 'portal', '2026-12-23'::date, 'A copy of the Ministry book on a third-party site, with a download button. Ministry original: eLearn portal.', 49),
  ('et-kh-mathematics-g10', 'ET', 'textbook', 'mathematics', '10', 'Mathematics, Grade 10: student textbook (new curriculum, PDF page)', 'en', 'Kehulum (third-party site)', 'https://kehulum.com/student-textbook/new/grade-10/mathematics', 'portal', '2026-12-23'::date, 'A copy of the Ministry book on a third-party site, with a download button. Ministry original: eLearn portal.', 50),
  ('et-kh-physics-g10', 'ET', 'textbook', 'physics', '10', 'Physics, Grade 10: student textbook (new curriculum, PDF page)', 'en', 'Kehulum (third-party site)', 'https://kehulum.com/student-textbook/new/grade-10/physics', 'portal', '2026-12-23'::date, 'A copy of the Ministry book on a third-party site, with a download button. Ministry original: eLearn portal.', 51),
  ('et-kh-ict-g10', 'ET', 'textbook', 'ict', '10', 'Information technology, Grade 10: student textbook (new curriculum, PDF page)', 'en', 'Kehulum (third-party site)', 'https://kehulum.com/student-textbook/new/grade-10/information-technology', 'portal', '2026-12-23'::date, 'A copy of the Ministry book on a third-party site, with a download button. Ministry original: eLearn portal.', 52),
  ('et-kh-mathematics-g11', 'ET', 'textbook', 'mathematics', '11', 'Mathematics, Grade 11: student textbook (new curriculum, PDF page)', 'en', 'Kehulum (third-party site)', 'https://kehulum.com/student-textbook/new/grade-11/mathematics', 'portal', '2026-12-23'::date, 'A copy of the Ministry book on a third-party site, with a download button. Ministry original: eLearn portal.', 53),
  ('et-kh-chemistry-g11', 'ET', 'textbook', 'chemistry', '11', 'Chemistry, Grade 11: student textbook (new curriculum, PDF page)', 'en', 'Kehulum (third-party site)', 'https://kehulum.com/student-textbook/new/grade-11/chemistry', 'portal', '2026-12-23'::date, 'A copy of the Ministry book on a third-party site, with a download button. Ministry original: eLearn portal.', 54),
  ('et-kh-biology-g11', 'ET', 'textbook', 'biology', '11', 'Biology, Grade 11: student textbook (new curriculum, PDF page)', 'en', 'Kehulum (third-party site)', 'https://kehulum.com/student-textbook/new/grade-11/biology', 'portal', '2026-12-23'::date, 'A copy of the Ministry book on a third-party site, with a download button. Ministry original: eLearn portal.', 55),
  ('et-kh-ict-g11', 'ET', 'textbook', 'ict', '11', 'Information technology, Grade 11: student textbook (new curriculum, PDF page)', 'en', 'Kehulum (third-party site)', 'https://kehulum.com/student-textbook/new/grade-11/information-technology', 'portal', '2026-12-23'::date, 'A copy of the Ministry book on a third-party site, with a download button. Ministry original: eLearn portal.', 56),
  ('et-kh-mathematics-g12', 'ET', 'textbook', 'mathematics', '12', 'Mathematics, Grade 12: student textbook (new curriculum, PDF page)', 'en', 'Kehulum (third-party site)', 'https://kehulum.com/student-textbook/new/grade-12/mathematics', 'portal', '2026-12-23'::date, 'A copy of the Ministry book on a third-party site, with a download button. Ministry original: eLearn portal.', 57),
  ('et-kh-physics-g12', 'ET', 'textbook', 'physics', '12', 'Physics, Grade 12: student textbook (new curriculum, PDF page)', 'en', 'Kehulum (third-party site)', 'https://kehulum.com/student-textbook/new/grade-12/physics', 'portal', '2026-12-23'::date, 'A copy of the Ministry book on a third-party site, with a download button. Ministry original: eLearn portal.', 58),
  ('et-kh-chemistry-g12', 'ET', 'textbook', 'chemistry', '12', 'Chemistry, Grade 12: student textbook (new curriculum, PDF page)', 'en', 'Kehulum (third-party site)', 'https://kehulum.com/student-textbook/new/grade-12/chemistry', 'portal', '2026-12-23'::date, 'A copy of the Ministry book on a third-party site, with a download button. Ministry original: eLearn portal.', 59),
  ('et-kh-biology-g12', 'ET', 'textbook', 'biology', '12', 'Biology, Grade 12: student textbook (new curriculum, PDF page)', 'en', 'Kehulum (third-party site)', 'https://kehulum.com/student-textbook/new/grade-12/biology', 'portal', '2026-12-23'::date, 'A copy of the Ministry book on a third-party site, with a download button. Ministry original: eLearn portal.', 60),
  ('et-kh-ict-g12', 'ET', 'textbook', 'ict', '12', 'Information technology, Grade 12: student textbook (new curriculum, PDF page)', 'en', 'Kehulum (third-party site)', 'https://kehulum.com/student-textbook/new/grade-12/information-technology', 'portal', '2026-12-23'::date, 'A copy of the Ministry book on a third-party site, with a download button. Ministry original: eLearn portal.', 61),
  ('et-kh-hub-g9', 'ET', 'textbook', 'all', '9', 'Every Grade 9 textbook, all subjects', 'en', 'Kehulum (third-party site)', 'https://kehulum.com/textbook/grade-9', 'portal', '2026-12-23'::date, 'Kehulum lists the Grade 9 books by subject, new and old curriculum.', 62),
  ('et-kh-hub-g10', 'ET', 'textbook', 'all', '10', 'Every Grade 10 textbook, all subjects', 'en', 'Kehulum (third-party site)', 'https://kehulum.com/textbook/grade-10', 'portal', '2026-12-23'::date, 'Kehulum lists the Grade 10 books by subject, new and old curriculum.', 63),
  ('et-kh-hub-g11', 'ET', 'textbook', 'all', '11', 'Every Grade 11 textbook, all subjects', 'en', 'Kehulum (third-party site)', 'https://kehulum.com/textbook/grade-11', 'portal', '2026-12-23'::date, 'Kehulum lists the Grade 11 books by subject, new and old curriculum.', 64),
  ('et-kh-hub-g12', 'ET', 'textbook', 'all', '12', 'Every Grade 12 textbook, all subjects', 'en', 'Kehulum (third-party site)', 'https://kehulum.com/textbook/grade-12', 'portal', '2026-12-23'::date, 'Kehulum lists the Grade 12 books by subject, new and old curriculum.', 65),
  ('et-kh-entrance', 'ET', 'exam', 'all', '12', 'Grade 12 entrance exam questions and answers (natural and social science)', 'en', 'Kehulum (third-party site)', 'https://kehulum.com/entrance-exam', 'portal', '2026-12-23'::date, 'Older entrance (EUEE) papers with answers, for practice. Not the Ministry site: check the year.', 66),
  ('et-kh-entrance-model', 'ET', 'exam', 'all', '12', 'Entrance model exams with answers', 'en', 'Kehulum (third-party site)', 'https://kehulum.com/ethio-exam/entrance-model-exams', 'portal', '2026-12-23'::date, 'Model papers for practice.', 67),
  ('et-kh-mock', 'ET', 'exam', 'all', '12', 'Mock questions with answers', 'en', 'Kehulum (third-party site)', 'https://kehulum.com/ethio-exam/mock-questions', 'portal', '2026-12-23'::date, 'Practice questions.', 68),
  ('et-kh-g8exam', 'ET', 'exam', 'all', '8', 'Grade 8 exam questions with answers', 'en', 'Kehulum (third-party site)', 'https://kehulum.com/ethio-exam/grade-8-exam', 'portal', '2026-12-23'::date, 'Practice for the Grade 8 exam.', 69)
on conflict (id) do update set country = excluded.country, kind = excluded.kind, subject = excluded.subject, grade = excluded.grade, title = excluded.title,
  lang = excluded.lang, source = excluded.source, url = excluded.url, how = excluded.how, checked = excluded.checked, note = excluded.note, position = excluded.position;
notify pgrst, 'reload schema';

-- >>> 20261231130000_askolar_library_shared.sql
-- Askolar 3.2: teachers can share a book with everyone (a link or a PDF). Nothing shows to others until an Askolar admin approves it.
-- Rerunnable; changes no existing row. Needs 20261231120000_askolar_library_books.sql first.
alter table public.library_books add column if not exists added_by uuid references public.profiles(id) on delete set null;
alter table public.library_books add column if not exists status text not null default 'approved';
alter table public.library_books add column if not exists file_path text not null default '';
alter table public.library_books add column if not exists review_note text not null default '';
alter table public.library_books add column if not exists created_day date not null default current_date;
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'library_books_status_check') then
    alter table public.library_books add constraint library_books_status_check check (status in ('pending', 'approved', 'rejected'));
    alter table public.library_books add constraint library_books_file_check check (length(file_path) <= 300 and length(review_note) <= 300);
  end if;
end $$;
create index if not exists fk_library_books_added_by on public.library_books (added_by);
-- the file is the link: a shared book has either one or the other
alter table public.library_books alter column url drop not null;
alter table public.library_books drop constraint if exists library_books_url_check;
alter table public.library_books add constraint library_books_url_check check (url is null or (url ~ '^https://[^[:space:]]+$' and length(url) <= 500));
alter table public.library_books drop constraint if exists library_books_has_target;
alter table public.library_books add constraint library_books_has_target check (url is not null or file_path <> '');

-- who may share: teachers, independent teachers, tutors and the Askolar team (never students or parents)
create or replace function public.library_can_share() returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.profiles where id = auth.uid() and role in ('teacher', 'educator', 'tutor', 'admin')) $$;

-- the rows people may see: published and approved ones, their own, and everything for an Askolar admin
drop policy if exists "library read" on public.library_books;
create policy "library read" on public.library_books for select
  using ((published and status = 'approved') or added_by = (select auth.uid()) or public.is_admin());

-- sharing goes through this function (the table itself stays admin-write)
create or replace function public.library_submit(p_title text, p_kind text, p_subject text, p_grade text, p_url text, p_file_path text, p_note text, p_rights boolean)
returns text language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); who text; nm text; nid text; mine int; url_ text := nullif(trim(coalesce(p_url, '')), ''); fp text := trim(coalesce(p_file_path, ''));
begin
  if me is null or not public.library_can_share() then raise exception 'Only teachers and tutors can share a book'; end if;
  if p_rights is not true then raise exception 'Confirm that you may share this book'; end if;
  if length(trim(coalesce(p_title, ''))) not between 3 and 200 then raise exception 'Give the book a title (3 to 200 letters)'; end if;
  if p_kind not in ('textbook', 'teacher_guide', 'exam', 'guide') then raise exception 'Choose what kind of book it is'; end if;
  if coalesce(p_subject, '') !~ '^[a-z-]{2,30}$' then raise exception 'Choose a subject'; end if;
  if length(coalesce(p_grade, '')) not between 1 and 12 then raise exception 'Choose a grade'; end if;
  if (url_ is null) = (fp = '') then raise exception 'Give either a link or a PDF file, not both'; end if;
  if url_ is not null and (url_ !~ '^https://[^[:space:]]+$' or length(url_) > 500) then raise exception 'The link must start with https://'; end if;
  if fp <> '' and (fp !~ '^[0-9a-f-]{36}/[A-Za-z0-9._-]{1,120}\.pdf$' or split_part(fp, '/', 1) <> me::text) then raise exception 'The file must be a PDF uploaded to your own folder'; end if;
  select count(*) into mine from public.library_books where added_by = me and created_day = current_date;
  if mine >= 10 then raise exception 'You can share up to 10 books a day. Try again tomorrow'; end if;
  select role, split_part(coalesce(nullif(full_name, ''), username), ' ', 1) into who, nm from public.profiles where id = me;
  nid := 'u-' || replace(gen_random_uuid()::text, '-', '');
  insert into public.library_books (id, country, kind, subject, grade, title, lang, source, url, how, note, position, published, added_by, status, file_path)
  values (nid, 'ET', p_kind, p_subject, left(trim(p_grade), 12), left(trim(p_title), 200), 'en', 'Shared by ' || left(nm, 40), url_, case when fp <> '' then 'file' else 'portal' end,
          left(trim(coalesce(p_note, '')), 300), 1000, who = 'admin', me, case when who = 'admin' then 'approved' else 'pending' end, fp);   -- not published until approved, so even the first migration's simpler rule hides it
  return nid;
end $$;

-- an Askolar admin approves or turns down a shared book
create or replace function public.library_review(p_id text, p_approve boolean, p_note text default '') returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'Only the Askolar team can review shared books'; end if;
  update public.library_books set published = p_approve, status = case when p_approve then 'approved' else 'rejected' end, review_note = left(coalesce(p_note, ''), 300) where id = p_id and added_by is not null;
  if not found then raise exception 'That shared book does not exist'; end if;
end $$;

-- the person who shared a book can take it back
create or replace function public.library_unshare(p_id text) returns void language plpgsql security definer set search_path = public as $$
declare fp text;
begin
  select file_path into fp from public.library_books where id = p_id and added_by = auth.uid();
  if not found then raise exception 'That is not your book'; end if;
  delete from public.library_books where id = p_id;
  if fp <> '' and to_regclass('storage.objects') is not null then execute 'delete from storage.objects where bucket_id = $1 and name = $2' using 'library-files', fp; end if;
end $$;

revoke execute on function public.library_submit(text, text, text, text, text, text, text, boolean), public.library_review(text, boolean, text), public.library_unshare(text) from public, anon;
grant execute on function public.library_submit(text, text, text, text, text, text, text, boolean), public.library_review(text, boolean, text), public.library_unshare(text) to authenticated;
grant execute on function public.library_can_share() to anon, authenticated;

-- the PDF files: private bucket, 20 MB, PDF only. A file can be opened by anyone only while its book is approved.
do $$ begin
  if to_regclass('storage.buckets') is not null then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values ('library-files', 'library-files', false, 20971520, array['application/pdf'])
    on conflict (id) do update set public = false, file_size_limit = 20971520, allowed_mime_types = array['application/pdf'];
  end if;
  if to_regclass('storage.objects') is not null then
    drop policy if exists "library files read" on storage.objects;
    create policy "library files read" on storage.objects for select to anon, authenticated using (bucket_id = 'library-files' and exists (
      select 1 from public.library_books b where b.file_path = name and ((b.published and b.status = 'approved') or b.added_by = auth.uid() or public.is_admin())));
    drop policy if exists "library files upload" on storage.objects;
    create policy "library files upload" on storage.objects for insert to authenticated
      with check (bucket_id = 'library-files' and (storage.foldername(name))[1] = auth.uid()::text and public.library_can_share());
    drop policy if exists "library files remove" on storage.objects;
    create policy "library files remove" on storage.objects for delete to authenticated using (bucket_id = 'library-files' and ((storage.foldername(name))[1] = auth.uid()::text or public.is_admin()));
  end if;
end $$;
notify pgrst, 'reload schema';

-- >>> 20270101120000_askolar_notifications_v2.sql
-- Askolar 3.4 (Phase 1, part c): notifications that speak the reader's language, per-kind settings, device tokens for
-- push (switched OFF), the push outbox, and "send to my computer".
-- Safe to run again. Nothing here sends anything by itself: push needs the switch `push_enabled` in app_settings AND a sender
-- (the Edge Function in supabase/functions/send-push) AND your Firebase and Apple keys.

-- 1. Each person's language. Notifications are written once and shown in the reader's language when they are read.
alter table public.profiles add column if not exists lang text;
alter table public.profiles drop constraint if exists profiles_lang_check;
alter table public.profiles add constraint profiles_lang_check check (lang is null or lang in ('en', 'am', 'om', 'sw'));

create or replace function public.set_my_language(p_lang text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Please log in first'; end if;
  if p_lang is null or p_lang not in ('en', 'am', 'om') then raise exception 'Choose English (en), Amharic (am) or Afaan Oromoo (om)'; end if;
  update profiles set lang = p_lang where id = auth.uid();
end $$;
revoke execute on function public.set_my_language(text) from public, anon;
grant execute on function public.set_my_language(text) to authenticated;

-- 2. Templates: a notification can carry a template name and values instead of fixed text.
create table if not exists public.notification_templates (
  template text not null check (template ~ '^[a-z_]{2,40}$'),
  lang     text not null check (lang in ('en', 'am', 'om')),
  title    text not null check (length(title) between 1 and 200),
  body     text not null default '' check (length(body) <= 1000),
  primary key (template, lang)
);
alter table public.notification_templates enable row level security;
drop policy if exists "templates read" on public.notification_templates;
create policy "templates read" on public.notification_templates for select using (true);   -- plain public text; nobody can change it from the app
revoke insert, update, delete on public.notification_templates from anon, authenticated;

alter table public.notifications add column if not exists template text;
alter table public.notifications add column if not exists params jsonb not null default '{}'::jsonb;
alter table public.notifications drop constraint if exists notifications_template_check;
alter table public.notifications add constraint notifications_template_check check (template is null or template ~ '^[a-z_]{2,40}$');
alter table public.notifications drop constraint if exists notifications_params_check;
alter table public.notifications add constraint notifications_params_check check (jsonb_typeof(params) = 'object' and length(params::text) <= 2000);

-- {name} in a template becomes the value of "name" in the notification's params.
create or replace function public.render_text(p_text text, p_params jsonb) returns text
language plpgsql immutable as $$
declare r record; t text := coalesce(p_text, '');
begin
  for r in select key, value from jsonb_each_text(coalesce(p_params, '{}'::jsonb)) loop
    t := replace(t, '{' || r.key || '}', coalesce(r.value, ''));
  end loop;
  return t;
end $$;

-- One text per notification, in the reader's language (their profile, else English, else the text stored when it was written).
create or replace function public.render_notification(p_id uuid) returns table (id uuid, user_id uuid, kind text, title text, body text, link text, read_at timestamptz, created_at timestamptz, lang text)
language sql stable security definer set search_path = public as $$
  select n.id, n.user_id, n.kind,
         case when n.template is null then n.title else coalesce(public.render_text(coalesce(tl.title, te.title), n.params), n.title) end,
         case when n.template is null then n.body  else coalesce(public.render_text(coalesce(tl.body,  te.body),  n.params), n.body)  end,
         n.link, n.read_at, n.created_at, coalesce(p.lang, 'en')
  from notifications n
  left join profiles p on p.id = n.user_id
  left join notification_templates tl on tl.template = n.template and tl.lang = coalesce(p.lang, 'en')
  left join notification_templates te on te.template = n.template and te.lang = 'en'
  where n.id = p_id
$$;
revoke execute on function public.render_notification(uuid) from public, anon, authenticated;   -- for the push sender (service role) only
grant execute on function public.render_notification(uuid) to service_role;

create or replace function public.my_notifications(p_limit int default 30) returns table (id uuid, kind text, title text, body text, link text, read_at timestamptz, created_at timestamptz)
language sql stable security definer set search_path = public as $$
  select n.id, n.kind,
         case when n.template is null then n.title else coalesce(public.render_text(coalesce(tl.title, te.title), n.params), n.title) end,
         case when n.template is null then n.body  else coalesce(public.render_text(coalesce(tl.body,  te.body),  n.params), n.body)  end,
         n.link, n.read_at, n.created_at
  from notifications n
  left join notification_templates tl on tl.template = n.template and tl.lang = coalesce((select lang from profiles where id = auth.uid()), 'en')
  left join notification_templates te on te.template = n.template and te.lang = 'en'
  where n.user_id = auth.uid()
  order by n.created_at desc
  limit least(greatest(coalesce(p_limit, 30), 1), 200)
$$;
revoke execute on function public.my_notifications(int) from public, anon;
grant execute on function public.my_notifications(int) to authenticated;

-- Writing a templated notification. The stored title and body are the English text, so an older app still shows something sensible.
create or replace function public.notify_t(p_user uuid, p_kind text, p_template text, p_params jsonb default '{}'::jsonb, p_link text default '') returns void
language plpgsql security definer set search_path = public as $$
declare tt text; tb text;
begin
  if p_user is null then return; end if;
  select title, body into tt, tb from notification_templates where template = p_template and lang = 'en';
  if tt is null then raise exception 'No English text for the notification template %', p_template; end if;
  insert into notifications (user_id, kind, title, body, link, template, params)
  values (p_user, p_kind, left(public.render_text(tt, p_params), 200), left(public.render_text(tb, p_params), 1000), coalesce(p_link, ''), p_template, coalesce(p_params, '{}'::jsonb));
  delete from notifications where user_id = p_user and read_at is not null and read_at < now() - interval '60 days';   -- same tidy-up as notify()
end $$;
revoke execute on function public.notify_t(uuid, text, text, jsonb, text) from public, anon, authenticated;
grant execute on function public.notify_t(uuid, text, text, jsonb, text) to service_role;

insert into public.notification_templates (template, lang, title, body) values
  ('assignment_marked', 'en', 'Your assignment was marked', '{title}'),
  ('assignment_marked', 'am', 'የክፍል ሥራዎ ተመርምሯል', '{title}'),
  ('assignment_marked', 'om', 'Hojiin kee sirraa''eera', '{title}'),
  ('handoff_computer',  'en', 'Open this on your computer', 'You sent this page from your phone. Tap to open it.'),
  ('handoff_computer',  'am', 'ይህን በኮምፒውተርዎ ይክፈቱ', 'ይህን ገጽ ከስልክዎ ልከውታል። ለመክፈት ይንኩ።'),
  ('handoff_computer',  'om', 'Kana kompiitara kee irratti bani', 'Fuulli kun bilbila keetii ergameera. Bananiif tuqi.')
on conflict (template, lang) do update set title = excluded.title, body = excluded.body;

-- The first real notification to use a template: a marked assignment (it used fixed English text before).
create or replace function public.notify_assignment_marked() returns trigger
language plpgsql security definer set search_path = public as $$
declare t text;
begin
  if new.grade is not null and new.grade is distinct from old.grade then
    select title into t from assignments where id = new.assignment_id;
    perform public.notify_t(new.user_id, 'assignment.marked', 'assignment_marked', jsonb_build_object('title', coalesce(t, '')), '#assignment-' || new.assignment_id);
  end if;
  return new;
end $$;

-- 3. Settings per kind of notification. "system" ones (security, payments, approvals of your own account) cannot be turned off.
create or replace function public.notification_group(p_kind text) returns text
language sql immutable as $$
  select case
    when p_kind ~ '^tutor\.course\.guardian' then 'system'   -- a parent's approval for a child's course: never switched off
    when p_kind ~ '^(tutor|session)' then 'tutors'
    when p_kind ~ '^(competition|team|challenge|round)' then 'compete'
    when p_kind ~ '^(family|guardian|child)' then 'family'
    when p_kind ~ '^(assignment|class|classroom|community|course|lecture|exam|attendance|news|notice|school\.news|report|marks)' then 'school'
    else 'system'   -- account, school.ready, payment and the like
  end
$$;

create table if not exists public.notification_prefs (
  user_id uuid not null references public.profiles on delete cascade,
  grp     text not null check (grp in ('school', 'tutors', 'compete', 'family')),
  in_app  boolean not null default true,
  push    boolean not null default true,
  primary key (user_id, grp)
);
alter table public.notification_prefs enable row level security;
drop policy if exists "prefs own" on public.notification_prefs;
create policy "prefs own" on public.notification_prefs for all using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- Every producer (a database trigger, notify(), notify_t()) inserts into notifications, so the setting is applied there, once.
create or replace function public.notifications_prefs_gate() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from notification_prefs where user_id = new.user_id and grp = public.notification_group(new.kind) and not in_app) then
    return null;   -- this person turned this kind off in the app
  end if;
  return new;
end $$;
drop trigger if exists notifications_gate on public.notifications;
create trigger notifications_gate before insert on public.notifications for each row execute function public.notifications_prefs_gate();

-- 4. Phones that may get push. A token belongs to whoever signed in on that phone last (a shared phone moves it to the new person).
create table if not exists public.device_tokens (
  id       uuid primary key default gen_random_uuid(),
  user_id  uuid not null references public.profiles on delete cascade,
  platform text not null check (platform in ('android', 'ios', 'web')),
  token    text not null check (length(token) between 20 and 4096),
  seen_at  timestamptz not null default now(),
  unique (token)
);
create index if not exists device_tokens_user on public.device_tokens (user_id);
alter table public.device_tokens enable row level security;
drop policy if exists "tokens own read" on public.device_tokens;
create policy "tokens own read" on public.device_tokens for select using (user_id = (select auth.uid()));
revoke insert, update, delete on public.device_tokens from anon, authenticated;

create or replace function public.register_device(p_platform text, p_token text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Please log in first'; end if;
  insert into device_tokens (user_id, platform, token) values (auth.uid(), p_platform, p_token)
  on conflict (token) do update set user_id = auth.uid(), platform = excluded.platform, seen_at = now();
end $$;
create or replace function public.unregister_device(p_token text) returns void
language sql security definer set search_path = public as $$
  delete from device_tokens where token = p_token and user_id = auth.uid()
$$;
revoke execute on function public.register_device(text, text), public.unregister_device(text) from public, anon;
grant execute on function public.register_device(text, text), public.unregister_device(text) to authenticated;

-- 5. The outbox the push sender reads (service role only). A row is added only when the switch is on, the person has a phone
-- registered, and they have not turned push off for that kind.
insert into public.app_settings (key, value) values ('push_enabled', 'false'::jsonb) on conflict (key) do nothing;

create table if not exists public.push_outbox (
  id              bigint generated always as identity primary key,
  notification_id uuid not null references public.notifications on delete cascade,
  user_id         uuid not null,
  status          text not null default 'pending' check (status in ('pending', 'sent', 'failed', 'skipped')),
  attempts        int not null default 0,
  error           text,
  created_at      timestamptz not null default now(),
  sent_at         timestamptz
);
create index if not exists push_outbox_pending on public.push_outbox (created_at) where status = 'pending';
create index if not exists push_outbox_notification on public.push_outbox (notification_id);
alter table public.push_outbox enable row level security;   -- no policy: only the service role can read or write it
revoke all on public.push_outbox from anon, authenticated;

create or replace function public.enqueue_push() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if coalesce((select value = 'true'::jsonb from app_settings where key = 'push_enabled'), false) is not true then return new; end if;
  if not exists (select 1 from device_tokens where user_id = new.user_id) then return new; end if;
  if exists (select 1 from notification_prefs where user_id = new.user_id and grp = public.notification_group(new.kind) and not push) then return new; end if;
  insert into push_outbox (notification_id, user_id) values (new.id, new.user_id);
  return new;
end $$;
drop trigger if exists notifications_push on public.notifications;
create trigger notifications_push after insert on public.notifications for each row execute function public.enqueue_push();

-- 6. "Open on a computer": a notification to yourself that opens the same page on the big screen.
create or replace function public.send_to_my_computer(p_link text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Please log in first'; end if;
  if p_link is null or p_link !~ '^#[A-Za-z0-9/_.-]{1,200}$' then raise exception 'That is not a page of Askolar'; end if;
  if (select count(*) from notifications where user_id = auth.uid() and kind = 'handoff.computer' and created_at > now() - interval '1 hour') >= 20 then
    raise exception 'You have sent many pages in the last hour. Try again later';
  end if;
  perform public.notify_t(auth.uid(), 'handoff.computer', 'handoff_computer', jsonb_build_object('page', p_link), p_link);
end $$;
revoke execute on function public.send_to_my_computer(text) from public, anon;
grant execute on function public.send_to_my_computer(text) to authenticated;

notify pgrst, 'reload schema';

-- >>> 20270102120000_askolar_next_up.sql
-- Askolar 3.4 (Phase 1, part d): "Next up", the few things this person should do next, from one place.
-- It is a read-only function that runs with the caller's own access rules (security invoker): it can only list what the person
-- may already read, so no new access is given. The website's home and the app's Home both call it, and so do the number badges.
-- It returns a kind and plain values, never a sentence: each screen writes the sentence in the reader's language.
-- Safe to run again.

-- A parent reads a linked child's name through my_family(), not the profiles table, so "Next up" needs the same narrow door: the name of one
-- child, only for that child's own active guardian (anyone else gets nothing). It gives a parent nothing my_family() does not already give.
create or replace function public.linked_child_name(p_child uuid) returns text
language sql stable security definer set search_path = public as $$
  select p.full_name from profiles p where p.id = p_child and public.is_guardian_of(p_child)
$$;
revoke execute on function public.linked_child_name(uuid) from public, anon;
grant execute on function public.linked_child_name(uuid) to authenticated;

create or replace function public.next_up(p_limit int default 8)
returns table (kind text, ref text, title text, detail text, due timestamptz, n int, link text, weight int)
language plpgsql stable security invoker set search_path = public as $$
declare me uuid := auth.uid(); r text; lim int := least(greatest(coalesce(p_limit, 8), 1), 20);
begin
  if me is null then return; end if;
  select role into r from profiles where id = me;
  return query
  with items as (
    -- a student: work with a due date that is not handed in yet (overdue ones first, up to two weeks back)
    select 'handin'::text k, a.id::text rf, a.title t, coalesce(c.title, '') d,
           (a.due_date + 1)::timestamptz - interval '1 second' du, 1 nn, '#assignment-' || a.id lk,
           case when a.due_date < current_date then 10 else 20 end w
      from assignments a join courses c on c.id = a.course_id
     where r = 'student' and a.published and a.due_date is not null and a.due_date >= current_date - 14
       and not exists (select 1 from submissions s where s.assignment_id = a.id and s.user_id = me)
    union all
    -- a student: a lecture that starts in the next two days, or started in the last two hours (and is already released)
    select 'lecture', l.id::text, l.title, coalesce(c.title, ''), l.scheduled_at, 1, '#lectures/' || to_char(l.scheduled_at at time zone 'UTC', 'YYYY-MM-DD'), 30
      from lessons l join courses c on c.id = l.course_id
     where r = 'student' and l.scheduled_at is not null
       and l.scheduled_at between now() - interval '2 hours' and now() + interval '2 days'
       and (l.release_at is null or l.release_at <= now())
    union all
    -- a teacher: hand-ins waiting for a mark in their own courses (one line, with the number)
    select 'mark', null, '', '', min(s.submitted_at), count(*)::int, '#my/academy/assignments', 15
      from submissions s join assignments a on a.id = s.assignment_id join courses c on c.id = a.course_id
     where r in ('teacher', 'educator') and c.created_by = me and s.grade is null
    having count(*) > 0
    union all
    -- a tutor: new requests waiting for an answer (what a tutor may read is decided by the requests table's own rules)
    select 'request', null, '', '', min(q.created_at), count(*)::int, '#my/tutors/requests', 12
      from tutor_requests q
     where r = 'tutor' and q.tutor_id = me and q.status = 'requested'
    having count(*) > 0
    union all
    -- a parent: a linked child marked absent today (only for children the parent is linked to: the attendance rules decide)
    select 'absent', att.user_id::text, coalesce(public.linked_child_name(att.user_id), ''), '', att.day::timestamptz, 1, '#my/family', 11
      from attendance att
     where r = 'parent' and att.day = current_date and att.status = 'absent' and public.is_guardian_of(att.user_id)
  )
  select i.k, i.rf, i.t, i.d, i.du, i.nn, i.lk, i.w from items i order by i.w, i.du nulls last, i.t limit lim;
end $$;
revoke execute on function public.next_up(int) from public, anon;
grant execute on function public.next_up(int) to authenticated;

notify pgrst, 'reload schema';

-- >>> 20270103120000_askolar_search.sql
-- Askolar 3.4 (Phase 1, part f): one search over what anybody may already see.
--
--   search_all(query, kinds, limit)  ->  (kind, ref, title, detail, link, rank)
--
-- It finds approved and listed tutors, published tutor courses, competitions, library books, active schools and public clubs.
-- It is a convenience over doors that already exist, not a new door:
--   • it runs with the CALLER's own rules (security invoker), never with more;
--   • tutors and tutor courses are read through tutor_directory() and tutor_courses(), the same public doors the Tutors page uses;
--   • competitions are read through competition_list(), so a school-only competition appears only for that school's people and a draft never does;
--   • books are only the published ones, schools only the active ones, clubs only the active public ones (a club limited to a school or to
--     its members never shows up in a search, for anybody);
--   • people are not searchable: no student, parent or teacher name can be found here.
-- It returns sentences-free facts (a kind, an id, a title, a short detail and a link to a page of the website), never a private column.
-- A query shorter than 2 or longer than 60 characters returns nothing; % and _ in the query are plain characters, not wildcards;
-- at most 30 rows come back. Running this file again changes nothing.

create or replace function public.search_all(p_query text, p_kinds text[] default null, p_limit int default 20)
returns table (kind text, ref text, title text, detail text, link text, rank int)
language plpgsql stable security invoker set search_path = public as $$
#variable_conflict use_column
declare
  q   text := regexp_replace(lower(btrim(coalesce(p_query, ''))), '\s+', ' ', 'g');
  pat text;
  lim int  := least(greatest(coalesce(p_limit, 20), 1), 30);
  want text[] := coalesce(p_kinds, array['tutor', 'tutor_course', 'competition', 'book', 'school', 'club']);
begin
  if length(q) < 2 or length(q) > 60 then return; end if;
  pat := '%' || replace(replace(replace(q, '\', '\\'), '%', '\%'), '_', '\_') || '%';
  return query
  select r.kind, r.ref, r.title, r.detail, r.link, r.rank from (
    select * from (
      select 'tutor'::text as kind, t->>'username' as ref, coalesce(nullif(t->>'full_name', ''), t->>'username') as title,
             concat_ws(' · ', nullif(t->>'headline', ''), nullif(array_to_string(array(select jsonb_array_elements_text(coalesce(t->'subjects', '[]'::jsonb))), ', '), '')) as detail,
             '#tutor/' || (t->>'username') as link,
             case when lower(coalesce(t->>'full_name', '')) like pat escape '\' then 1 else 2 end as rank
      from jsonb_array_elements(public.tutor_directory()) t
      where 'tutor' = any(want) and (lower(coalesce(t->>'full_name', '')) like pat escape '\' or lower(coalesce(t->>'headline', '')) like pat escape '\'
                                     or lower(coalesce(t->>'subjects', '')) like pat escape '\' or lower(coalesce(t->>'areas', '')) like pat escape '\')
      order by 6, 3 limit lim) a
    union all
    select * from (
      select 'tutor_course'::text, c->>'id', c->>'title',
             concat_ws(' · ', nullif(c->>'tutor_name', ''), nullif(c->>'grade', '')),
             '#tutor-course/' || (c->>'id'),
             case when lower(coalesce(c->>'title', '')) like pat escape '\' then 1 else 2 end
      from jsonb_array_elements(public.tutor_courses()) c
      where 'tutor_course' = any(want) and (lower(coalesce(c->>'title', '')) like pat escape '\' or lower(coalesce(c->>'description', '')) like pat escape '\'
                                            or lower(coalesce(c->>'tutor_name', '')) like pat escape '\')
      order by 6, 3 limit lim) b
    union all
    select * from (
      select 'competition'::text, c.id::text, c.title, concat_ws(' · ', nullif(c.kind, ''), nullif(c.subject, '')), '#competition/' || c.id::text,
             case when lower(c.title) like pat escape '\' then 1 else 2 end
      from public.competition_list() c
      where 'competition' = any(want) and c.status <> 'draft'
        and (lower(c.title) like pat escape '\' or lower(coalesce(c.summary, '')) like pat escape '\' or lower(coalesce(c.subject, '')) like pat escape '\')
      order by 6, 3 limit lim) d
    union all
    select * from (
      select 'book'::text, b.id, b.title, concat_ws(' · ', b.kind, b.subject, 'grade ' || b.grade, nullif(b.source, '')), '#library',
             case when lower(b.title) like pat escape '\' then 1 else 2 end
      from public.library_books b
      where 'book' = any(want) and b.published
        and (lower(b.title) like pat escape '\' or lower(b.subject) like pat escape '\' or lower(b.source) like pat escape '\')
      order by 6, 3 limit lim) e
    union all
    select * from (
      select 'school'::text, s.id::text, s.name, concat_ws(' · ', nullif(s.city, ''), nullif(s.region, '')), '#s/' || s.slug,
             case when lower(s.name) like pat escape '\' or lower(s.name_am) like pat escape '\' then 1 else 2 end
      from public.schools s
      where 'school' = any(want) and s.status = 'active'
        and (lower(s.name) like pat escape '\' or lower(s.name_am) like pat escape '\' or lower(s.city) like pat escape '\' or lower(s.region) like pat escape '\')
      order by 6, 3 limit lim) f
    union all
    select * from (
      select 'club'::text, k.id::text, k.name, k.kind, '#community/' || k.slug,
             case when lower(k.name) like pat escape '\' or lower(k.name_am) like pat escape '\' then 1 else 2 end
      from public.communities k
      where 'club' = any(want) and k.status = 'active' and k.visibility = 'public'
        and (lower(k.name) like pat escape '\' or lower(k.name_am) like pat escape '\' or lower(k.description) like pat escape '\')
      order by 6, 3 limit lim) g
  ) r
  order by r.rank, r.title, r.ref
  limit lim;
end $$;

revoke execute on function public.search_all(text, text[], int) from public;
grant execute on function public.search_all(text, text[], int) to anon, authenticated, service_role;

notify pgrst, 'reload schema';

-- >>> 20270104120000_askolar_speed_unread.sql
-- =====================================================================
-- Askolar: two small indexes for two numbers the site and the app ask for all the time. New file, safe to run again.
-- No data and no rule changes.
--  * The bell's unread count reads only unread rows of notifications, a table that only grows.
--  * The teacher's "Marking" badge counts only unmarked submissions, a thin slice of all the work ever handed in.
-- A partial index holds just that slice, so it stays small while the table grows.
-- Production note: creating an index briefly blocks writes to that table. Run it at a quiet time.
-- =====================================================================
create index if not exists notifications_unread on public.notifications (user_id) where read_at is null;
create index if not exists submissions_ungraded on public.submissions (assignment_id) where grade is null;

-- >>> 20270105120000_askolar_speed_policies.sql
-- Askolar, Plan C Phase 4: the same access rules, asked once per query instead of once per row.
--
-- Most read policies called a function for every row ("is this course mine to see?"), so a screen got slower with
-- every school that joined: at 100 schools a student's course list took 2 s and a teacher's marking badge 17 s.
-- Each helper below answers the question the other way round, once: "which courses (classes, people...) are
-- mine?", and the policy asks whether the row is in that set. Who can see what does not change.
-- (tests/check_rls_equivalence.sh compares every person's rows before and after this file.)
--
-- Only rules that govern reading change (SELECT, and ALL whose USING also filters reads); rules for
-- INSERT/UPDATE/DELETE alone keep their one-row checks. Safe to run again.

-- ---------------------------------------------------------------------------------------------------------------
-- What is mine: each helper returns only what the signed-in person could already find out for themselves.

-- the school I work at (teacher or school admin); null for everyone else (the platform admin is checked separately)
create or replace function public.my_staff_school() returns uuid language sql stable security definer set search_path = public as $$
  select school_id from profiles where id = auth.uid() and role in ('teacher','admin')
$$;

-- the school I administer (for the rules that used school_admin_of)
create or replace function public.my_admin_school() returns uuid language sql stable security definer set search_path = public as $$
  select public.my_school() where public.has_school_role(public.my_school(), array['school_admin'])
$$;

-- courses where staff_of_course() is true
create or replace function public.my_staff_course_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select id from courses where (select public.is_admin())
  union all select id from courses where school_id = (select public.my_staff_school())
  union all select id from courses where created_by = (select auth.uid()) and tutor_id is null and (select public.is_teacher_role())
  union all select id from courses where tutor_id = (select auth.uid()) and (select public.tutor_not_paused())
$$;

-- courses where course_visible() is true: the staff ones; published school or open courses (by section when the
-- course is limited to sections); tutor courses I joined, while the tutor is open and the fee is met
create or replace function public.my_visible_course_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select public.my_staff_course_ids()
  union all
  select c.id from courses c
   where c.school_id is null and c.published and c.tutor_id is null
     and (not exists (select 1 from course_sections cs where cs.course_id = c.id)
          or c.id in (select cs.course_id from course_sections cs join section_members sm on sm.section_id = cs.section_id
                       where sm.user_id = (select auth.uid())))
  union all
  select c.id from courses c
   where c.school_id = (select public.my_school()) and c.published and c.tutor_id is null
     and (not exists (select 1 from course_sections cs where cs.course_id = c.id)
          or c.id in (select cs.course_id from course_sections cs join section_members sm on sm.section_id = cs.section_id
                       where sm.user_id = (select auth.uid())))
  union all
  select c.id from course_members m join courses c on c.id = m.course_id
   where m.user_id = (select auth.uid()) and m.status = 'active' and c.published and c.tutor_id is not null
     and public.tutor_is_open(c.tutor_id) and public.course_fee_met(c.id, (select auth.uid()))
$$;

-- courses I created (owns_course)
create or replace function public.my_owned_course_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select id from courses where created_by = (select auth.uid())
$$;

-- assignments of the courses I staff, and of the courses I created
create or replace function public.my_staff_assignment_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select id from assignments where course_id in (select public.my_staff_course_ids())
$$;
create or replace function public.my_owned_assignment_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select id from assignments where course_id in (select public.my_owned_course_ids())
$$;

-- classes I am a member of; classes where staff_of_class() is true; classes I own
create or replace function public.my_class_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select class_id from class_members where user_id = (select auth.uid())
$$;
create or replace function public.my_staff_class_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select id from classes where (select public.is_admin())
  union all select id from classes where school_id = (select public.my_staff_school())
  union all select id from classes where owner_id = (select auth.uid()) and (select public.is_teacher_role())
$$;
create or replace function public.my_owned_class_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select id from classes where owner_id = (select auth.uid())
$$;

-- exams where staff_of_exam() is true; exams I created
create or replace function public.my_staff_exam_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select id from exams where (select public.is_admin())
  union all select id from exams where school_id = (select public.my_staff_school())
  union all select id from exams where created_by = (select auth.uid()) and (select public.is_teacher_role())
$$;
create or replace function public.my_owned_exam_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select id from exams where created_by = (select auth.uid())
$$;

-- students in the classes I own (teaches_student), and everyone staff_sees_user() lets me see apart from the
-- platform admin, who is asked about on its own: those students and the people of the school I work at
create or replace function public.my_taught_student_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select m.user_id from class_members m join classes c on c.id = m.class_id
   where c.owner_id = (select auth.uid()) and m.role = 'student' and (select public.is_teacher_role())
$$;
create or replace function public.my_seen_user_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select public.my_taught_student_ids()
  union all select id from profiles where school_id = (select public.my_staff_school())
$$;

-- the children linked to me (is_guardian_of)
create or replace function public.my_ward_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select student_id from guardianships where guardian_id = (select auth.uid()) and status = 'active'
$$;

-- sections of the school I work at, and of the school I administer
create or replace function public.my_staff_section_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select id from school_sections where school_id = (select public.my_staff_school())
$$;
create or replace function public.my_admin_section_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select id from school_sections where school_id = (select public.my_admin_school())
$$;

-- assessments of the classes I staff
create or replace function public.my_staff_assessment_ids() returns setof uuid language sql stable security definer set search_path = public as $$
  select id from assessments where class_id in (select public.my_staff_class_ids())
$$;

do $$
declare f text;
begin
  -- visitors may call what the old helpers let them call (they get nothing of anyone's)
  foreach f in array array['my_staff_school','my_admin_school','my_staff_course_ids','my_visible_course_ids','my_owned_course_ids',
    'my_staff_assignment_ids','my_owned_assignment_ids','my_class_ids','my_staff_class_ids','my_owned_class_ids','my_staff_exam_ids',
    'my_owned_exam_ids','my_taught_student_ids','my_seen_user_ids','my_ward_ids'] loop
    execute format('revoke all on function public.%I() from public', f);
    execute format('grant execute on function public.%I() to anon, authenticated, service_role', f);
  end loop;
  -- section_school() and assessment_class() were never callable by visitors, and these stand in for them
  foreach f in array array['my_staff_section_ids','my_admin_section_ids','my_staff_assessment_ids'] loop
    execute format('revoke all on function public.%I() from public, anon', f);
    execute format('grant execute on function public.%I() to authenticated, service_role', f);
  end loop;
end $$;

-- ---------------------------------------------------------------------------------------------------------------
-- People

alter policy "profiles read" on public.profiles
  using (id = (select auth.uid()) or (select public.is_admin()) or id in (select public.my_seen_user_ids()));
alter policy "profiles educator read" on public.profiles
  using ((select public.is_educator()) and id in (select public.my_taught_student_ids()));

-- ---------------------------------------------------------------------------------------------------------------
-- Courses and what hangs from them

alter policy "courses read" on public.courses
  using ((select auth.uid()) is not null and id in (select public.my_visible_course_ids()));
alter policy "courses staff" on public.courses
  using ((select public.is_admin()) or school_id = (select public.my_staff_school()))
  with check ((select public.is_admin()) or school_id = (select public.my_staff_school()));
alter policy "courses educator" on public.courses
  using ((select public.is_educator()) and created_by = (select auth.uid()))
  with check ((select public.is_educator()) and created_by = (select auth.uid()));
alter policy "courses tutor" on public.courses
  using (tutor_id = (select auth.uid()) and (select public.tutor_not_paused()))
  with check (tutor_id = (select auth.uid()) and (select public.tutor_not_paused()));

alter policy "course sections read" on public.course_sections
  using (course_id in (select public.my_visible_course_ids()));
alter policy "course sections staff" on public.course_sections
  using (course_id in (select public.my_staff_course_ids()))
  with check (course_id in (select public.my_staff_course_ids()));

alter policy "units read" on public.course_units
  using ((select auth.uid()) is not null and course_id in (select public.my_visible_course_ids()));
alter policy "units staff" on public.course_units
  using (course_id in (select public.my_staff_course_ids()))
  with check (course_id in (select public.my_staff_course_ids()));

alter policy "announcements read" on public.course_announcements
  using ((select auth.uid()) is not null and course_id in (select public.my_visible_course_ids()));
alter policy "announcements staff" on public.course_announcements
  using (course_id in (select public.my_staff_course_ids()))
  with check (course_id in (select public.my_staff_course_ids()));

alter policy "course members read" on public.course_members
  using (user_id = (select auth.uid()) or user_id in (select public.my_ward_ids()) or course_id in (select public.my_staff_course_ids()));

alter policy "lessons read" on public.lessons
  using ((select auth.uid()) is not null and course_id in (select public.my_visible_course_ids())
         and (release_at is null or release_at <= now()));
alter policy "lessons staff" on public.lessons
  using (course_id in (select public.my_staff_course_ids()))
  with check (course_id in (select public.my_staff_course_ids()));
alter policy "lessons educator" on public.lessons
  using ((select public.is_educator()) and course_id in (select public.my_owned_course_ids()))
  with check ((select public.is_educator()) and course_id in (select public.my_owned_course_ids()));

alter policy "lesson progress read" on public.lesson_progress
  using (user_id = (select auth.uid()) or course_id in (select public.my_staff_course_ids())
         or (select public.is_admin()) or user_id in (select public.my_seen_user_ids()));
alter policy "lesson progress educator read" on public.lesson_progress
  using ((select public.is_educator()) and course_id in (select public.my_owned_course_ids()));

alter policy "assignments read" on public.assignments
  using ((published and (select auth.uid()) is not null and course_id in (select public.my_visible_course_ids()))
         or course_id in (select public.my_staff_course_ids()));
alter policy "assignments staff" on public.assignments
  using (course_id in (select public.my_staff_course_ids()))
  with check (course_id in (select public.my_staff_course_ids()));
alter policy "assignments educator" on public.assignments
  using ((select public.is_educator()) and course_id in (select public.my_owned_course_ids()))
  with check ((select public.is_educator()) and course_id in (select public.my_owned_course_ids()));
alter policy "assignment keys staff" on public.assignment_keys
  using (assignment_id in (select public.my_staff_assignment_ids()))
  with check (assignment_id in (select public.my_staff_assignment_ids()));

alter policy "submissions read" on public.submissions
  using (user_id = (select auth.uid()) or assignment_id in (select public.my_staff_assignment_ids()));
alter policy "submissions educator read" on public.submissions
  using ((select public.is_educator()) and assignment_id in (select public.my_owned_assignment_ids()));

-- ---------------------------------------------------------------------------------------------------------------
-- Classes

alter policy "classes read" on public.classes
  using ((select public.is_admin()) or school_id = (select public.my_staff_school()) or id in (select public.my_class_ids()));
alter policy "classes staff" on public.classes
  using ((select public.is_admin()) or school_id = (select public.my_staff_school()))
  with check ((select public.is_admin()) or school_id = (select public.my_staff_school()));
alter policy "classes educator" on public.classes
  using ((select public.is_educator()) and owner_id = (select auth.uid()))
  with check ((select public.is_educator()) and owner_id = (select auth.uid()));

alter policy "members read" on public.class_members
  using (class_id in (select public.my_staff_class_ids()) or user_id = (select auth.uid()) or class_id in (select public.my_class_ids()));

alter policy "assessments read" on public.assessments
  using (class_id in (select public.my_staff_class_ids()) or (published and class_id in (select public.my_class_ids())));
alter policy "assessments staff" on public.assessments
  using (class_id in (select public.my_staff_class_ids()))
  with check (class_id in (select public.my_staff_class_ids()));
alter policy "scores read" on public.assessment_scores
  using (assessment_id in (select public.my_staff_assessment_ids())
         or (user_id = (select auth.uid()) and exists (select 1 from public.assessments a where a.id = assessment_scores.assessment_id and a.published)));
alter policy "scores staff" on public.assessment_scores
  using (assessment_id in (select public.my_staff_assessment_ids()))
  with check (assessment_id in (select public.my_staff_assessment_ids()));

-- ---------------------------------------------------------------------------------------------------------------
-- Exams

alter policy "exams read" on public.exams
  using ((published and (select auth.uid()) is not null and (school_id is null or school_id = (select public.my_school())))
         or id in (select public.my_staff_exam_ids()));
alter policy "exams staff" on public.exams
  using ((select public.is_admin()) or school_id = (select public.my_staff_school()))
  with check ((select public.is_admin()) or school_id = (select public.my_staff_school()));
alter policy "exams educator" on public.exams
  using ((select public.is_educator()) and created_by = (select auth.uid()))
  with check ((select public.is_educator()) and created_by = (select auth.uid()));

alter policy "questions staff" on public.exam_questions
  using (exam_id in (select public.my_staff_exam_ids()))
  with check (exam_id in (select public.my_staff_exam_ids()));
alter policy "questions educator" on public.exam_questions
  using ((select public.is_educator()) and exam_id in (select public.my_owned_exam_ids()))
  with check ((select public.is_educator()) and exam_id in (select public.my_owned_exam_ids()));

alter policy "attempts read" on public.attempts
  using (user_id = (select auth.uid()) or exam_id in (select public.my_staff_exam_ids())
         or (select public.is_admin()) or user_id in (select public.my_seen_user_ids()));
alter policy "attempts educator read" on public.attempts
  using ((select public.is_educator()) and exam_id in (select public.my_owned_exam_ids()));

-- ---------------------------------------------------------------------------------------------------------------
-- A student's own records, seen by their school and teachers

alter policy "progress read" on public.lab_progress
  using (user_id = (select auth.uid()) or (select public.is_admin()) or user_id in (select public.my_seen_user_ids()));
alter policy "progress educator read" on public.lab_progress
  using ((select public.is_educator()) and user_id in (select public.my_taught_student_ids()));

alter policy "certificates read" on public.certificates
  using (user_id = (select auth.uid()) or (select public.is_admin()) or user_id in (select public.my_seen_user_ids()));
alter policy "certificates educator read" on public.certificates
  using ((select public.is_educator()) and user_id in (select public.my_taught_student_ids()));

alter policy "badges read" on public.badges
  using (user_id = (select auth.uid()) or (select public.is_admin()) or user_id in (select public.my_seen_user_ids()));
alter policy "badges educator read" on public.badges
  using ((select public.is_educator()) and user_id in (select public.my_taught_student_ids()));
alter policy "badges staff" on public.badges
  using (class_id in (select public.my_staff_class_ids()))
  with check (class_id in (select public.my_staff_class_ids()));

-- ---------------------------------------------------------------------------------------------------------------
-- Sections, attendance and report cards

alter policy "attendance read" on public.attendance
  using ((select public.is_admin()) or section_id in (select public.my_staff_section_ids())
         or user_id = (select auth.uid()) or user_id in (select public.my_ward_ids()));
alter policy "section members read" on public.section_members
  using ((select public.is_admin()) or section_id in (select public.my_staff_section_ids())
         or user_id = (select auth.uid()) or user_id in (select public.my_ward_ids()));
alter policy "section members admin" on public.section_members
  using ((select public.is_platform_admin()) or section_id in (select public.my_admin_section_ids()))
  with check ((select public.is_platform_admin()) or section_id in (select public.my_admin_section_ids()));
alter policy "report cards read" on public.report_cards
  using ((select public.is_admin()) or school_id = (select public.my_staff_school())
         or (published and (user_id = (select auth.uid()) or user_id in (select public.my_ward_ids()))));
alter policy "report cards staff" on public.report_cards
  using ((select public.is_admin()) or school_id = (select public.my_staff_school()))
  with check ((select public.is_admin()) or school_id = (select public.my_staff_school()));

-- ---------------------------------------------------------------------------------------------------------------
-- Payments

alter policy "payments read" on public.payments
  using (payer_id = (select auth.uid()) or user_id = (select auth.uid()) or user_id in (select public.my_ward_ids())
         or course_id in (select public.my_staff_course_ids()) or (select public.is_platform_admin()));

-- >>> 20270105130000_askolar_speed_reads.sql
-- Askolar, Plan C Phase 4: one request where a screen made many, and summaries where a screen summed everything.
--   * my_ungraded_count() / my_ungraded(): the teacher's "to mark" badge and list, from their own courses only
--     (it asked every 90 s by counting every hand-in the database holds: 0.5 s at 500,000 students)
--   * report_cards_for(term, section): a section's report cards in one call instead of one per student
--   * competition boards: for very large competitions they are worked out once a minute (ten minutes once the
--     results are out) and kept, instead of ranking every entry on every view (1 s for 100,000 entries)
--   * search looks at competitions directly instead of counting every competition's entries first
-- Nobody can see anything they could not see before. Safe to run again.

-- ---------------------------------------------------------------------------------------------------------------
-- Marking

create or replace function public.my_ungraded_count() returns bigint language sql stable security definer set search_path = public as $$
  select count(*) from assignments a join submissions s on s.assignment_id = a.id and s.grade is null
   where a.course_id in (select public.my_staff_course_ids())
$$;

create or replace function public.my_ungraded(p_limit int default 40) returns setof public.submissions language sql stable security definer set search_path = public as $$
  select s.* from assignments a join submissions s on s.assignment_id = a.id and s.grade is null
   where a.course_id in (select public.my_staff_course_ids())
   order by s.submitted_at desc, s.id
   limit least(greatest(coalesce(p_limit, 40), 1), 200)
$$;

-- ---------------------------------------------------------------------------------------------------------------
-- A section's report cards in one call, for the school's staff: {student id: card}. Each card is exactly what
-- report_card() returns, with its own checks.

create or replace function public.report_cards_for(p_term uuid, p_section uuid) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_object_agg(x.user_id, x.card) filter (where x.card is not null), '{}'::jsonb)
    from (select m.user_id, public.report_card(m.user_id, p_term) as card
            from school_sections s
            join school_terms t on t.id = p_term and t.school_id = s.school_id
            join section_members m on m.section_id = s.id
           where s.id = p_section and public.staff_in(s.school_id)
           order by m.user_id
           limit 200) x
$$;

-- ---------------------------------------------------------------------------------------------------------------
-- Competition boards

-- kept boards of very large competitions; only the functions below read or write it
create table if not exists public.competition_board_cache (
  competition_id uuid primary key references public.competitions(id) on delete cascade,
  board jsonb not null,
  computed_at timestamptz not null default now()
);
alter table public.competition_board_cache enable row level security;
revoke all on public.competition_board_cache from public, anon, authenticated;

-- the boards as they are now, with the ids that say who "you" are (never sent out)
create or replace function public.competition_board_data(p_comp uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  with u as materialized (select * from public.competition_unit_rows(p_comp))
  select jsonb_build_object(
    'people', coalesce((select jsonb_agg(x order by (x->>'rank')::int, x->>'name') from (
        select jsonb_build_object('rank', u.place, 'name', public.arena_short_name(p.full_name), 'school', s.name, 'club', case when cm.visibility = 'public' then cm.name end, 'score', u.score, 'max_score', u.max_score, 'uid', u.user_id) x
        from u join profiles p on p.id = u.user_id left join schools s on s.id = u.school_id left join communities cm on cm.id = u.community_id where u.team_id is null order by u.place, u.submitted_at limit 50) t), '[]'::jsonb),
    'teams', coalesce((select jsonb_agg(x order by (x->>'rank')::int, x->>'name') from (
        select jsonb_build_object('rank', u.place, 'name', t.name, 'school', s.name, 'club', case when cm.visibility = 'public' then cm.name end, 'score', u.score, 'max_score', u.max_score, 'tid', t.id) x
        from u join competition_teams t on t.id = u.team_id left join schools s on s.id = u.school_id left join communities cm on cm.id = u.community_id order by u.place, u.submitted_at limit 50) t2), '[]'::jsonb),
    'clubs', coalesce((select jsonb_agg(x order by (x->>'rank')::int) from (
        select jsonb_build_object('rank', (rank() over (order by r.points desc))::int, 'name', cm.name, 'slug', cm.slug, 'entrants', r.entrants, 'points', r.points) x
        from (select q.community_id, count(*)::int entrants, sum(q.score) filter (where q.n <= 5) points from (select u.community_id, u.score, row_number() over (partition by u.community_id order by u.score desc) n from u where u.community_id is not null) q group by q.community_id) r
        join communities cm on cm.id = r.community_id and cm.visibility = 'public' order by r.points desc limit 20) t3), '[]'::jsonb),
    'schools', coalesce((select jsonb_agg(x order by (x->>'rank')::int) from (
        select jsonb_build_object('rank', (rank() over (order by r.points desc))::int, 'name', s.name, 'slug', s.slug, 'entrants', r.entrants, 'points', r.points) x
        from (select q.school_id, count(*)::int entrants, sum(q.score) filter (where q.n <= 5) points from (select u.school_id, u.score, row_number() over (partition by u.school_id order by u.score desc) n from u where u.school_id is not null) q group by q.school_id) r
        join schools s on s.id = r.school_id order by r.points desc limit 20) t4), '[]'::jsonb),
    -- the first three places that belong to a school or a club, with which one, for "Our wins"
    'top', coalesce((select jsonb_agg(jsonb_build_object('place', u.place, 'team', u.team_id is not null, 'school_id', u.school_id, 'community_id', u.community_id,
        'who', case when u.team_id is not null then (select t.name from competition_teams t where t.id = u.team_id)
                    else public.arena_short_name((select p.full_name from profiles p where p.id = u.user_id)) end) order by u.place, u.submitted_at) from u
        where u.place <= 3 and (u.school_id is not null or u.community_id is not null)), '[]'::jsonb))
$$;

-- the boards to show: worked out now for small competitions; kept for large ones (more than 2,000 entries), one
-- person's request refreshing them while everyone else reads the kept copy
create or replace function public.competition_board_cached(p_comp uuid) returns jsonb
language plpgsql volatile security definer set search_path = public as $$
declare kept competition_board_cache; fresh interval; res jsonb;
begin
  if not exists (select 1 from competition_entries where competition_id = p_comp offset 2000 limit 1) then
    return public.competition_board_data(p_comp);
  end if;
  select * into kept from competition_board_cache where competition_id = p_comp;
  select case when c.results_at is not null and c.results_at < now() then interval '10 minutes' else interval '1 minute' end
    into fresh from competitions c where c.id = p_comp;
  if kept.competition_id is not null and kept.computed_at > now() - fresh then return kept.board; end if;
  if kept.competition_id is not null and not pg_try_advisory_xact_lock(hashtext('competition_board'), hashtext(p_comp::text)) then
    return kept.board;   -- someone else is working it out
  end if;
  res := public.competition_board_data(p_comp);
  insert into competition_board_cache (competition_id, board, computed_at) values (p_comp, res, now())
    on conflict (competition_id) do update set board = excluded.board, computed_at = excluded.computed_at;
  return res;
end $$;

-- an entry that is taken away must leave the kept board at once
create or replace function public.competition_board_forget() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  delete from competition_board_cache where competition_id in (select competition_id from gone);
  return null;
end $$;
drop trigger if exists competition_board_forget on public.competition_entries;
create trigger competition_board_forget after delete on public.competition_entries
  referencing old table as gone for each statement execute function public.competition_board_forget();

create or replace function public.competition_boards(p_comp uuid) returns jsonb
language plpgsql volatile security definer set search_path = public as $$
declare b jsonb;
begin
  if not public.competition_visible(p_comp) then return jsonb_build_object('people', '[]'::jsonb, 'teams', '[]'::jsonb, 'clubs', '[]'::jsonb, 'schools', '[]'::jsonb); end if;
  b := public.competition_board_cached(p_comp);
  return jsonb_build_object(
    'people', coalesce((select jsonb_agg((x - 'uid') || jsonb_build_object('is_me', (x->>'uid')::uuid = auth.uid()) order by n) from jsonb_array_elements(b->'people') with ordinality as t(x, n)), '[]'::jsonb),
    'teams', coalesce((select jsonb_agg((x - 'tid') || jsonb_build_object('is_me', public.in_competition_team((x->>'tid')::uuid)) order by n) from jsonb_array_elements(b->'teams') with ordinality as t(x, n)), '[]'::jsonb),
    'clubs', b->'clubs', 'schools', b->'schools');
end $$;

-- the functions that show boards inside them may write the kept copy, so they are volatile now; the same text
-- otherwise (the arena migration has the originals)
alter function public.competition_public(uuid) volatile;
alter function public.competition_club_board(uuid) volatile;

create or replace function public.competition_wins(p_school uuid default null, p_community uuid default null) returns jsonb
language sql volatile security definer set search_path = public as $$
  with fin as (select c.id, c.title, c.subject, c.results_at from competitions c
               where c.visibility = 'public' and c.status <> 'draft' and c.results_at is not null and not exists (select 1 from competitions n where n.previous_id = c.id)),
  boards as materialized (select f.*, public.competition_board_cached(f.id) as board from fin f),
  hit as (
    select f.id, f.title, f.subject, f.results_at, (e.v->>'place')::int as place, case when (e.v->>'team')::boolean then 'team' else 'person' end as as_what, e.v->>'who' as who
    from boards f cross join lateral jsonb_array_elements(f.board->'top') as e(v)
    where (p_school is not null and e.v->>'school_id' = p_school::text) or (p_community is not null and e.v->>'community_id' = p_community::text)
    union all
    select f.id, f.title, f.subject, f.results_at, (e.v->>'rank')::int, case when p_school is not null then 'school' else 'club' end, e.v->>'name'
    from boards f cross join lateral jsonb_array_elements(case when p_school is not null then f.board->'schools' else f.board->'clubs' end) as e(v)
    where (e.v->>'rank')::int <= 3 and ((p_school is not null and e.v->>'slug' = (select slug from schools where id = p_school)) or (p_community is not null and e.v->>'slug' = (select slug from communities where id = p_community))))
  select coalesce(jsonb_agg(jsonb_build_object('competition_id', r.id, 'title', r.title, 'subject', r.subject, 'date', r.results_at, 'place', r.place, 'as', r.as_what, 'who', r.who) order by r.results_at desc, r.place), '[]'::jsonb)
  from (select * from hit order by results_at desc, place limit 20) r
$$;

revoke all on function public.competition_board_data(uuid), public.competition_board_cached(uuid), public.competition_board_forget()
  from public, anon, authenticated;
grant execute on function public.competition_board_data(uuid), public.competition_board_cached(uuid) to service_role;

-- ---------------------------------------------------------------------------------------------------------------
-- Search: the competitions themselves, not competition_list() (which counts every entry of every competition)

create or replace function public.search_all(p_query text, p_kinds text[] default null, p_limit int default 20)
returns table (kind text, ref text, title text, detail text, link text, rank int)
language plpgsql stable security invoker set search_path = public as $$
#variable_conflict use_column
declare
  q   text := regexp_replace(lower(btrim(coalesce(p_query, ''))), '\s+', ' ', 'g');
  pat text;
  lim int  := least(greatest(coalesce(p_limit, 20), 1), 30);
  want text[] := coalesce(p_kinds, array['tutor', 'tutor_course', 'competition', 'book', 'school', 'club']);
begin
  if length(q) < 2 or length(q) > 60 then return; end if;
  pat := '%' || replace(replace(replace(q, '\', '\\'), '%', '\%'), '_', '\_') || '%';
  return query
  select r.kind, r.ref, r.title, r.detail, r.link, r.rank from (
    select * from (
      select 'tutor'::text as kind, t->>'username' as ref, coalesce(nullif(t->>'full_name', ''), t->>'username') as title,
             concat_ws(' · ', nullif(t->>'headline', ''), nullif(array_to_string(array(select jsonb_array_elements_text(coalesce(t->'subjects', '[]'::jsonb))), ', '), '')) as detail,
             '#tutor/' || (t->>'username') as link,
             case when lower(coalesce(t->>'full_name', '')) like pat escape '\' then 1 else 2 end as rank
      from jsonb_array_elements(public.tutor_directory()) t
      where 'tutor' = any(want) and (lower(coalesce(t->>'full_name', '')) like pat escape '\' or lower(coalesce(t->>'headline', '')) like pat escape '\'
                                     or lower(coalesce(t->>'subjects', '')) like pat escape '\' or lower(coalesce(t->>'areas', '')) like pat escape '\')
      order by 6, 3 limit lim) a
    union all
    select * from (
      select 'tutor_course'::text, c->>'id', c->>'title',
             concat_ws(' · ', nullif(c->>'tutor_name', ''), nullif(c->>'grade', '')),
             '#tutor-course/' || (c->>'id'),
             case when lower(coalesce(c->>'title', '')) like pat escape '\' then 1 else 2 end
      from jsonb_array_elements(public.tutor_courses()) c
      where 'tutor_course' = any(want) and (lower(coalesce(c->>'title', '')) like pat escape '\' or lower(coalesce(c->>'description', '')) like pat escape '\'
                                            or lower(coalesce(c->>'tutor_name', '')) like pat escape '\')
      order by 6, 3 limit lim) b
    union all
    select * from (
      select 'competition'::text, c.id::text, c.title, concat_ws(' · ', nullif(c.kind, ''), nullif(c.subject, '')), '#competition/' || c.id::text,
             case when lower(c.title) like pat escape '\' then 1 else 2 end
      from public.competitions c
      where 'competition' = any(want) and c.status <> 'draft' and public.competition_visible(c.id)
        and (lower(c.title) like pat escape '\' or lower(coalesce(c.summary, '')) like pat escape '\' or lower(coalesce(c.subject, '')) like pat escape '\')
      order by 6, 3 limit lim) d
    union all
    select * from (
      select 'book'::text, b.id, b.title, concat_ws(' · ', b.kind, b.subject, 'grade ' || b.grade, nullif(b.source, '')), '#library',
             case when lower(b.title) like pat escape '\' then 1 else 2 end
      from public.library_books b
      where 'book' = any(want) and b.published
        and (lower(b.title) like pat escape '\' or lower(b.subject) like pat escape '\' or lower(b.source) like pat escape '\')
      order by 6, 3 limit lim) e
    union all
    select * from (
      select 'school'::text, s.id::text, s.name, concat_ws(' · ', nullif(s.city, ''), nullif(s.region, '')), '#s/' || s.slug,
             case when lower(s.name) like pat escape '\' or lower(s.name_am) like pat escape '\' then 1 else 2 end
      from public.schools s
      where 'school' = any(want) and s.status = 'active'
        and (lower(s.name) like pat escape '\' or lower(s.name_am) like pat escape '\' or lower(s.city) like pat escape '\' or lower(s.region) like pat escape '\')
      order by 6, 3 limit lim) f
    union all
    select * from (
      select 'club'::text, k.id::text, k.name, k.kind, '#community/' || k.slug,
             case when lower(k.name) like pat escape '\' or lower(k.name_am) like pat escape '\' then 1 else 2 end
      from public.communities k
      where 'club' = any(want) and k.status = 'active' and k.visibility = 'public'
        and (lower(k.name) like pat escape '\' or lower(k.name_am) like pat escape '\' or lower(k.description) like pat escape '\')
      order by 6, 3 limit lim) g
  ) r
  order by r.rank, r.title, r.ref
  limit lim;
end $$;

do $$
declare f text;
begin
  foreach f in array array['my_ungraded_count()', 'my_ungraded(integer)', 'report_cards_for(uuid,uuid)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated, service_role', f);
  end loop;
end $$;

-- >>> 20270106120000_askolar_tutor_parent_ok.sql
-- Askolar, decision D2: a child's tutor request goes to a linked parent first.
--   * A request from a student who counts as a child (public.is_minor) waits as "waiting_parent". The tutor sees
--     nothing of it: not the request, not the name, not the message, and gets no notification.
--   * A linked parent says yes (the tutor is told) or no. With no linked parent it keeps waiting.
--   * Adults (18+) and parents ask directly, as before. In-person sessions are still asked for by a parent.
--   * A request from a child that the tutor has not answered yet is moved to waiting_parent too (the one change to
--     existing rows; accepted and finished ones are left as they are).
-- Safe to run again.

alter table public.tutor_requests
  add column if not exists needs_parent boolean not null default false,
  add column if not exists parent_ok boolean,
  add column if not exists parent_id uuid references public.profiles on delete set null,
  add column if not exists parent_answered_at timestamptz;
create index if not exists tutor_requests_parent_idx on public.tutor_requests (parent_id);
alter table public.tutor_requests drop constraint if exists tutor_requests_status_check;
alter table public.tutor_requests add constraint tutor_requests_status_check
  check (status in ('waiting_parent', 'requested', 'accepted', 'declined', 'cancelled', 'completed', 'parent_declined'));

-- ---------------------------------------------------------------------------------------------------------------
-- Who may see a request: the person who asked; the tutor, only when no parent's yes is needed or it was given;
-- a linked parent, for their child's requests that needed their yes; the Askolar team.
drop policy if exists "tutor requests read" on public.tutor_requests;
create policy "tutor requests read" on public.tutor_requests for select
  using (requester_id = (select auth.uid())
         or (tutor_id = (select auth.uid()) and (not needs_parent or parent_ok is true))
         or (needs_parent and requester_id in (select public.my_ward_ids()))
         or (select public.is_platform_admin()));

-- names shown with requests and messages follow the same rule
create or replace function public.tutor_request_people(p_ids uuid[]) returns table (id uuid, name text, role text)
language sql stable security definer set search_path = public as $$
  select p.id, display_name(p.id), p.role from profiles p
  where p.id = any(p_ids) and (p.id = auth.uid() or is_platform_admin() or exists (
    select 1 from tutor_requests r where p.id in (r.tutor_id, r.requester_id) and (
      r.requester_id = auth.uid()
      or (r.tutor_id = auth.uid() and (not r.needs_parent or r.parent_ok is true))
      or (r.needs_parent and r.requester_id in (select public.my_ward_ids())))))
$$;

create or replace function public.in_tutor_request(p_request uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from tutor_requests r where r.id = p_request
    and (r.requester_id = auth.uid() or (r.tutor_id = auth.uid() and (not r.needs_parent or r.parent_ok is true))))
$$;

-- ---------------------------------------------------------------------------------------------------------------
-- Notification texts, in the reader's language. The question to a parent is about a child's safety: it cannot be
-- turned off.
create or replace function public.notification_group(p_kind text) returns text
language sql immutable as $$
  select case
    when p_kind ~ '^tutor\.course\.guardian' then 'system'   -- a parent's approval for a child's course: never switched off
    when p_kind = 'tutor.approval' then 'system'             -- a parent's approval for a child's tutor request: never switched off
    when p_kind ~ '^(tutor|session)' then 'tutors'
    when p_kind ~ '^(competition|team|challenge|round)' then 'compete'
    when p_kind ~ '^(family|guardian|child)' then 'family'
    when p_kind ~ '^(assignment|class|classroom|community|course|lecture|exam|attendance|news|notice|school\.news|report|marks)' then 'school'
    else 'system'   -- account, school.ready, payment and the like
  end
$$;

insert into public.notification_templates (template, lang, title, body) values
  ('tutor_approval', 'en', '{child} asks for a tutor', '{tutor} · {subject}. The tutor sees nothing until you say yes.'),
  ('tutor_approval', 'am', '{child} አስጠኚ ይፈልጋል', '{tutor} · {subject}። እርስዎ እስኪፈቅዱ ድረስ አስጠኚው ምንም አያይም።'),
  ('tutor_approval', 'om', '{child} barsiisaa gaafateera', '{tutor} · {subject}. Hanga isin eeyyamtanitti barsiisaan homaa hin argu.'),
  ('tutor_approval_yes', 'en', 'Your parent said yes', 'Your request to {tutor} was sent.'),
  ('tutor_approval_yes', 'am', 'ወላጅዎ ፈቅደዋል', 'ለ{tutor} ጥያቄዎ ተልኳል።'),
  ('tutor_approval_yes', 'om', 'Maatiin kee eeyyamaniiru', 'Gaaffiin kee {tutor}f ergameera.'),
  ('tutor_approval_no', 'en', 'Your parent said no', 'Your request to {tutor} was not sent.'),
  ('tutor_approval_no', 'am', 'ወላጅዎ አልፈቀዱም', 'ለ{tutor} ጥያቄዎ አልተላከም።'),
  ('tutor_approval_no', 'om', 'Maatiin kee hin eeyyamne', 'Gaaffiin kee {tutor}f hin ergamne.')
on conflict (template, lang) do update set title = excluded.title, body = excluded.body;

-- ---------------------------------------------------------------------------------------------------------------
-- Asking. The same rules as before, plus: a child's request waits for a parent.
create or replace function public.request_tutor(p_tutor uuid, p_subject text, p_mode text, p_area text default '', p_times text default '',
  p_message text default '', p_learner_name text default '', p_learner_grade text default '', p_agree boolean default false) returns uuid
language plpgsql security definer set search_path = public as $$
declare me profiles; t tutor_profiles; rid uuid; waits boolean; g record; tname text; subj text;
begin
  select * into me from profiles where id = auth.uid();
  if me.id is null then raise exception 'Please log in'; end if;
  if me.role not in ('student','parent') then raise exception 'Only students and parents can ask a tutor for sessions'; end if;
  if not coalesce(p_agree, false) then raise exception 'Read and accept the safety rules first'; end if;
  select * into t from tutor_profiles where user_id = p_tutor and status = 'approved' and listed;
  if t.user_id is null or (select role from profiles where id = p_tutor) <> 'tutor' then raise exception 'This tutor is not available'; end if;
  if p_mode not in ('online','in_person') then raise exception 'Choose online or in person'; end if;
  if p_mode = 'in_person' and me.role <> 'parent' then raise exception 'In-person sessions are asked for by a parent. Ask a parent to make an Askolar account, or choose online.'; end if;
  if (p_mode = 'online' and not t.online) or (p_mode = 'in_person' and not t.in_person) then raise exception 'This tutor does not teach that way'; end if;
  if exists (select 1 from tutor_requests where tutor_id = p_tutor and requester_id = me.id and status in ('waiting_parent','requested','accepted')) then
    raise exception 'You already have an open request with this tutor';
  end if;
  if (select count(*) from tutor_requests where requester_id = me.id and status in ('waiting_parent','requested')) >= 5 then
    raise exception 'You have 5 requests waiting for an answer. Wait for a tutor to reply first.';
  end if;
  waits := me.role = 'student' and public.is_minor(me.id);
  subj := left(trim(p_subject), 60);
  insert into tutor_requests (tutor_id, requester_id, learner_name, learner_grade, subject, mode, area, times, message, agreed_at, needs_parent, status)
  values (p_tutor, me.id, left(trim(coalesce(p_learner_name, '')), 40), left(trim(coalesce(p_learner_grade, '')), 20), subj, p_mode,
          case when p_mode = 'in_person' then left(trim(coalesce(p_area, '')), 120) else '' end,
          left(trim(coalesce(p_times, '')), 300), left(trim(coalesce(p_message, '')), 1000), now(),
          waits, case when waits then 'waiting_parent' else 'requested' end)
  returning id into rid;
  if waits then
    select full_name into tname from profiles where id = p_tutor;
    for g in select gs.guardian_id from guardianships gs where gs.student_id = me.id and gs.status = 'active' and not public.is_minor(gs.guardian_id) loop
      perform public.notify_t(g.guardian_id, 'tutor.approval', 'tutor_approval',
        jsonb_build_object('child', me.full_name, 'tutor', coalesce(tname, ''), 'subject', subj), '#my/tutors/mine');
    end loop;
  else
    perform notify(p_tutor, 'tutor.request', 'New session request: ' || subj, display_name(me.id) || case when p_mode = 'online' then ' · online' else ' · in person' end, '#my/tutors/requests');
  end if;
  return rid;
end $$;

-- A linked parent answers: yes sends the request to the tutor, no ends it. The tutor is told only of a yes.
create or replace function public.answer_child_tutor_request(p_id uuid, p_ok boolean) returns void
language plpgsql security definer set search_path = public as $$
declare r tutor_requests; tname text; child profiles;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into r from tutor_requests where id = p_id for update;
  if r.id is null or not r.needs_parent or auth.uid() = r.requester_id or not public.is_guardian_of(r.requester_id) or public.is_minor(auth.uid()) then
    raise exception 'Request not found';
  end if;
  if r.status <> 'waiting_parent' then raise exception 'That request was already answered'; end if;
  if p_ok is null then raise exception 'Choose yes or no'; end if;
  select full_name into tname from profiles where id = r.tutor_id;
  if p_ok then
    if not exists (select 1 from tutor_profiles t join profiles p on p.id = t.user_id where t.user_id = r.tutor_id and t.status = 'approved' and t.listed and p.role = 'tutor') then
      raise exception 'This tutor is not taking new students now';
    end if;
    update tutor_requests set status = 'requested', parent_ok = true, parent_id = auth.uid(), parent_answered_at = now() where id = p_id;
    select * into child from profiles where id = r.requester_id;
    -- the tutor sees a child's short name, as in the request itself
    perform notify(r.tutor_id, 'tutor.request', 'New session request: ' || r.subject,
      public.arena_short_name(child.full_name) || case when r.mode = 'online' then ' · online' else ' · in person' end, '#my/tutors/requests');
    perform public.notify_t(r.requester_id, 'tutor.approval.yes', 'tutor_approval_yes', jsonb_build_object('tutor', coalesce(tname, '')), '#my/tutors/mine');
  else
    update tutor_requests set status = 'parent_declined', parent_ok = false, parent_id = auth.uid(), parent_answered_at = now() where id = p_id;
    perform public.notify_t(r.requester_id, 'tutor.approval.no', 'tutor_approval_no', jsonb_build_object('tutor', coalesce(tname, '')), '#my/tutors/mine');
  end if;
end $$;
revoke execute on function public.answer_child_tutor_request(uuid, boolean) from public, anon;
grant execute on function public.answer_child_tutor_request(uuid, boolean) to authenticated, service_role;

-- The tutor accepts, declines or completes; the family cancels (also while waiting for a parent).
create or replace function public.set_tutor_request(p_id uuid, p_status text, p_note text default '') returns void
language plpgsql security definer set search_path = public as $$
declare r tutor_requests; other uuid; ok boolean := false; hidden boolean;
begin
  select * into r from tutor_requests where id = p_id;
  -- a request still waiting for a parent does not exist for the tutor
  hidden := r.needs_parent and r.parent_ok is not true;
  if r.id is null or auth.uid() not in (r.tutor_id, r.requester_id) or (auth.uid() = r.tutor_id and hidden) then raise exception 'Request not found'; end if;
  if auth.uid() = r.tutor_id then
    ok := (r.status = 'requested' and p_status in ('accepted','declined')) or (r.status = 'accepted' and p_status in ('completed','cancelled'));
    other := r.requester_id;
  else
    ok := r.status in ('waiting_parent','requested','accepted') and p_status = 'cancelled';
    other := r.tutor_id;
  end if;
  if not ok then raise exception 'That change is not possible now'; end if;
  update tutor_requests set status = p_status, responded_at = coalesce(responded_at, now()),
    tutor_note = case when auth.uid() = r.tutor_id and p_note is not null and p_note <> '' then left(trim(p_note), 500) else tutor_note end
  where id = p_id;
  if other = r.tutor_id and hidden then return; end if;   -- the tutor never heard of it
  perform notify(other, 'tutor.request.' || p_status,
    case p_status when 'accepted' then 'Your tutor request was accepted' when 'declined' then 'Your tutor request was declined'
      when 'completed' then 'Sessions marked as finished: you can write a review' else 'A tutor request was cancelled' end,
    r.subject, case when other = r.tutor_id then '#my/tutors/requests' else '#my/tutors/mine' end);
end $$;

-- ---------------------------------------------------------------------------------------------------------------
-- "Next up" tells a parent there is something to answer
create or replace function public.next_up(p_limit int default 8)
returns table (kind text, ref text, title text, detail text, due timestamptz, n int, link text, weight int)
language plpgsql stable security invoker set search_path = public as $$
declare me uuid := auth.uid(); r text; lim int := least(greatest(coalesce(p_limit, 8), 1), 20);
begin
  if me is null then return; end if;
  select role into r from profiles where id = me;
  return query
  with items as (
    -- a student: work with a due date that is not handed in yet (overdue ones first, up to two weeks back)
    select 'handin'::text k, a.id::text rf, a.title t, coalesce(c.title, '') d,
           (a.due_date + 1)::timestamptz - interval '1 second' du, 1 nn, '#assignment-' || a.id lk,
           case when a.due_date < current_date then 10 else 20 end w
      from assignments a join courses c on c.id = a.course_id
     where r = 'student' and a.published and a.due_date is not null and a.due_date >= current_date - 14
       and not exists (select 1 from submissions s where s.assignment_id = a.id and s.user_id = me)
    union all
    -- a student: a lecture that starts in the next two days, or started in the last two hours (and is already released)
    select 'lecture', l.id::text, l.title, coalesce(c.title, ''), l.scheduled_at, 1, '#lectures/' || to_char(l.scheduled_at at time zone 'UTC', 'YYYY-MM-DD'), 30
      from lessons l join courses c on c.id = l.course_id
     where r = 'student' and l.scheduled_at is not null
       and l.scheduled_at between now() - interval '2 hours' and now() + interval '2 days'
       and (l.release_at is null or l.release_at <= now())
    union all
    -- a teacher: hand-ins waiting for a mark in their own courses (one line, with the number)
    select 'mark', null, '', '', min(s.submitted_at), count(*)::int, '#my/academy/assignments', 15
      from submissions s join assignments a on a.id = s.assignment_id join courses c on c.id = a.course_id
     where r in ('teacher', 'educator') and c.created_by = me and s.grade is null
    having count(*) > 0
    union all
    -- a tutor: new requests waiting for an answer (what a tutor may read is decided by the requests table's own rules)
    select 'request', null, '', '', min(q.created_at), count(*)::int, '#my/tutors/requests', 12
      from tutor_requests q
     where r = 'tutor' and q.tutor_id = me and q.status = 'requested'
    having count(*) > 0
    union all
    -- a parent: a child's tutor requests waiting for their yes or no
    select 'approve', null, '', '', min(q.created_at), count(*)::int, '#my/tutors/mine', 9
      from tutor_requests q
     where r = 'parent' and q.needs_parent and q.status = 'waiting_parent' and q.requester_id in (select public.my_ward_ids())
    having count(*) > 0
    union all
    -- a parent: a linked child marked absent today (only for children the parent is linked to: the attendance rules decide)
    select 'absent', att.user_id::text, coalesce(public.linked_child_name(att.user_id), ''), '', att.day::timestamptz, 1, '#my/family', 11
      from attendance att
     where r = 'parent' and att.day = current_date and att.status = 'absent' and public.is_guardian_of(att.user_id)
  )
  select i.k, i.rf, i.t, i.d, i.du, i.nn, i.lk, i.w from items i order by i.w, i.du nulls last, i.t limit lim;
end $$;
revoke execute on function public.next_up(int) from public, anon;
grant execute on function public.next_up(int) to authenticated;

-- ---------------------------------------------------------------------------------------------------------------
-- A child's request the tutor has not answered waits for a parent too, and the parents are asked.
do $$
declare m record; g record;
begin
  for m in
    update tutor_requests q set status = 'waiting_parent', needs_parent = true
      from profiles p
     where p.id = q.requester_id and p.role = 'student' and public.is_minor(p.id) and q.status = 'requested' and not q.needs_parent
    returning q.id, q.requester_id, q.tutor_id, q.subject, p.full_name
  loop
    for g in select gs.guardian_id from guardianships gs where gs.student_id = m.requester_id and gs.status = 'active' and not public.is_minor(gs.guardian_id) loop
      perform public.notify_t(g.guardian_id, 'tutor.approval', 'tutor_approval',
        jsonb_build_object('child', m.full_name, 'tutor', (select full_name from profiles where id = m.tutor_id), 'subject', m.subject), '#my/tutors/mine');
    end loop;
  end loop;
end $$;

notify pgrst, 'reload schema';

-- >>> 20270107120000_askolar_parent_marks.sql
-- Askolar 3.4: a parent is told when a child's assignment is marked. (The Family page already shows the mark to a linked
-- parent; this only tells them it is there.) Safe to run again: it replaces one trigger function and one notification text.
-- Rules: only a linked (active) grown-up is told, by the child's first name; the kind 'family.mark' is in the Family group,
-- so the parent can switch it off in Settings; the student is told exactly as before.

insert into public.notification_templates (template, lang, title, body) values
  ('child_marked', 'en', '{name}: an assignment was marked', '{title}'),
  ('child_marked', 'am', '{name}፦ የክፍል ሥራ ተመርምሯል', '{title}'),
  ('child_marked', 'om', '{name}: hojiin sirreeffameera', '{title}')
on conflict (template, lang) do update set title = excluded.title, body = excluded.body;

create or replace function public.notify_assignment_marked() returns trigger
language plpgsql security definer set search_path = public as $$
declare t text; first_name text;
begin
  if new.grade is not null and new.grade is distinct from old.grade then
    select title into t from assignments where id = new.assignment_id;
    perform public.notify_t(new.user_id, 'assignment.marked', 'assignment_marked', jsonb_build_object('title', coalesce(t, '')), '#assignment-' || new.assignment_id);
    select split_part(trim(full_name), ' ', 1) into first_name from profiles where id = new.user_id;
    perform public.notify_t(g.guardian_id, 'family.mark', 'child_marked', jsonb_build_object('name', coalesce(first_name, ''), 'title', coalesce(t, '')), '#my/family')
      from guardianships g where g.student_id = new.user_id and g.status = 'active' and not public.is_minor(g.guardian_id);
  end if;
  return new;
end $$;
revoke execute on function public.notify_assignment_marked() from public, anon, authenticated;

-- >>> 20270108120000_askolar_school_news.sql
-- Askolar 3.4 (Plan C, Parents): a school notice reaches the school's students and their linked parents, and a parent can
-- read their children's schools' notices and public calendar in one call. Safe to run again.
-- Rules: only a notice of a school notifies (news of Askolar itself tells nobody). Students of that school, and the active,
-- grown-up parents or guardians of those students, are told once each, never the person who wrote it, in their own language,
-- unless they switched the School group off. Parents see only events the school marked public, the same rule as before.

insert into public.notification_templates (template, lang, title, body) values
  ('school_notice', 'en', 'New notice from {school}', '{title}'),
  ('school_notice', 'am', 'ከ{school} አዲስ ማስታወቂያ', '{title}'),
  ('school_notice', 'om', 'Beeksisa haaraa {school} irraa', '{title}')
on conflict (template, lang) do update set title = excluded.title, body = excluded.body;

-- One set-based insert (no loop): the settings gate and the push queue on notifications apply to every row as usual.
create or replace function public.notify_school_news() returns trigger
language plpgsql security definer set search_path = public as $$
declare p jsonb; t text; b text;
begin
  if new.school_id is null then return new; end if;
  select jsonb_build_object('school', left(name, 120), 'title', left(new.title, 200)) into p from schools where id = new.school_id;
  if p is null then return new; end if;
  select title, body into t, b from notification_templates where template = 'school_notice' and lang = 'en';
  insert into notifications (user_id, kind, title, body, link, template, params)
  select distinct on (r.user_id) r.user_id, 'school.news', left(public.render_text(t, p), 200), left(public.render_text(b, p), 1000),
         r.link, 'school_notice', p
  from (
    select id as user_id, '#my/school/notices' as link, 1 as pref from profiles where school_id = new.school_id and role = 'student'
    union all
    select g.guardian_id, '#my/family/school', 2 from guardianships g join profiles s on s.id = g.student_id
     where s.school_id = new.school_id and s.role = 'student' and g.status = 'active' and not public.is_minor(g.guardian_id)
  ) r
  where r.user_id is distinct from new.created_by
  order by r.user_id, r.pref;
  return new;
end $$;
revoke execute on function public.notify_school_news() from public, anon, authenticated;
drop trigger if exists news_notify on public.news;
create trigger news_notify after insert on public.news for each row execute function public.notify_school_news();

-- A parent's School screen in one call: the schools their linked children attend, the newest notices and the coming public events.
create or replace function public.family_school(p_limit int default 10) returns jsonb
language sql stable security definer set search_path = public as $$
  with kids as (
    select p.school_id, string_agg(split_part(trim(p.full_name), ' ', 1), ', ' order by p.full_name) as names
    from guardianships g join profiles p on p.id = g.student_id
    where g.guardian_id = auth.uid() and g.status = 'active' and p.school_id is not null
    group by p.school_id
  )
  select jsonb_build_object(
    'schools', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name, 'slug', s.slug, 'children', k.names) order by s.name)
                         from kids k join schools s on s.id = k.school_id), '[]'::jsonb),
    'notices', coalesce((select jsonb_agg(to_jsonb(x) order by x.date desc, x.created_at desc) from (
                  select n.id, n.date, n.tag, n.title, n.body, n.link, n.link_text, n.school_id, n.created_at
                  from news n where n.school_id in (select school_id from kids)
                  order by n.date desc, n.created_at desc limit least(greatest(coalesce(p_limit, 10), 1), 50)) x), '[]'::jsonb),
    'events', coalesce((select jsonb_agg(to_jsonb(y) order by y.starts_on, y.title) from (
                  select e.id, e.school_id, e.title, e.kind, e.starts_on, e.ends_on, e.details
                  from school_events e join schools s on s.id = e.school_id and s.status = 'active'
                  where e.school_id in (select school_id from kids) and e.public and coalesce(e.ends_on, e.starts_on) >= current_date
                  order by e.starts_on, e.title limit 20) y), '[]'::jsonb))
$$;
revoke execute on function public.family_school(int) from public, anon;
grant execute on function public.family_school(int) to authenticated;

-- >>> 20270109120000_askolar_school_work.sql
-- Askolar: one read for a person's school work.
--
-- The student home and Learn asked for every class and then every published course one at a time: eleven requests for
-- one class and one course, seven more for each further course, and again for the badge on the bottom bar. This returns
-- the same rows in one call.
--
-- SECURITY INVOKER: every table is read with the caller's own row rules, so it shows nothing they could not already read.
-- Safe to run again. A website or app that finds it missing asks the old way.

create or replace function public.my_school_work() returns jsonb
language sql stable security invoker set search_path = public as $$
  with cls as (select c.* from classes c),
       posts as (select p.* from class_posts p where p.class_id in (select id from cls)),
       crs as (select c.* from courses c where c.published),
       -- courses whose lessons are counted: the published ones, and any a class has set as work
       counted as (select id from crs
                   union
                   select case when p.ref_id ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then p.ref_id::uuid end
                   from posts p where p.kind = 'course')
  select jsonb_build_object(
    'classes', coalesce((select jsonb_agg(to_jsonb(c) order by c.created_at desc) from cls c), '[]'::jsonb),
    'posts', coalesce((select jsonb_agg(to_jsonb(p) order by p.created_at desc) from posts p), '[]'::jsonb),
    'courses', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'title', c.title, 'position', c.position) order by c.position) from crs c), '[]'::jsonb),
    -- course by course, so each is found through its index rather than by reading every school's rows
    'assignments', coalesce((select jsonb_agg(to_jsonb(a) order by a.position) from crs c cross join lateral
                             (select * from assignments where course_id = c.id) a), '[]'::jsonb),
    'lessons', coalesce((select jsonb_object_agg(c.id, x.n) from counted c cross join lateral
                         (select count(*) as n from lessons where course_id = c.id) x where x.n > 0), '{}'::jsonb))
$$;

revoke all on function public.my_school_work() from public, anon;
grant execute on function public.my_school_work() to authenticated;

-- >>> 20270110120000_askolar_hand_in_files.sql
-- Askolar: hand in photos of paper work.
--
-- A hand-in may carry up to four photos, kept in a private bucket. A photo can be opened by the student, by whoever may
-- already see that hand-in (the course's teachers or tutor), and by the student's linked parent. Nobody else.
-- Once the work is marked, its photos cannot be changed or removed. Safe to run again.

alter table public.submissions add column if not exists files text[] not null default '{}';

-- each path is <student>/<assignment>/<name>.jpg|png|webp, so a hand-in can only point at its own photos
create or replace function public.guard_submission_files() returns trigger
language plpgsql security definer set search_path = public as $$
declare f text;
begin
  -- marking must not change what the student handed in
  if tg_op = 'UPDATE' and auth.uid() is distinct from old.user_id and auth.uid() is not null then new.files := old.files; end if;
  new.files := coalesce(new.files, '{}');
  if tg_op = 'INSERT' or new.files is distinct from old.files then
    if cardinality(new.files) > 4 then raise exception 'At most four photos'; end if;
    foreach f in array new.files loop
      if f is null or f !~ ('^' || new.user_id || '/' || new.assignment_id || '/[A-Za-z0-9_-]{1,60}\.(jpg|jpeg|png|webp)$') then
        raise exception 'That photo does not belong to this hand-in';
      end if;
    end loop;
  end if;
  return new;
end $$;
-- after submissions_guard (triggers run in name order)
drop trigger if exists submissions_guard_files on public.submissions;
create trigger submissions_guard_files before insert or update on public.submissions
  for each row execute function public.guard_submission_files();

-- a photo that is part of marked work stays
create or replace function public.hand_in_locked(p_name text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from submissions s where s.user_id = auth.uid() and s.grade is not null and p_name = any (s.files))
$$;

-- whether this person may add one more photo at this path
create or replace function public.hand_in_upload_ok(p_name text) returns boolean
language plpgsql stable security definer set search_path = public as $$
declare parts text[] := string_to_array(p_name, '/'); a uuid;
begin
  if auth.uid() is null or cardinality(parts) <> 3 or parts[1] <> auth.uid()::text then return false; end if;
  if parts[2] !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then return false; end if;
  a := parts[2]::uuid;
  if not exists (select 1 from assignments x where x.id = a and x.published and public.course_visible(x.course_id)) then return false; end if;
  if not public.can_hand_in(a) then return false; end if;
  if exists (select 1 from submissions s where s.user_id = auth.uid() and s.assignment_id = a and s.grade is not null) then return false; end if;
  -- four on a hand-in; a few spares for retakes, not a place to keep files
  if to_regclass('storage.objects') is null then return true; end if;
  return (select count(*) from storage.objects o where o.bucket_id = 'hand-ins' and o.name like parts[1] || '/' || parts[2] || '/%') < 12;
end $$;

revoke execute on function public.hand_in_locked(text), public.hand_in_upload_ok(text) from public, anon;
grant execute on function public.hand_in_locked(text), public.hand_in_upload_ok(text) to authenticated;

do $$ begin
  if to_regclass('storage.buckets') is not null then
    insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
    values ('hand-ins', 'hand-ins', false, 5242880, array['image/jpeg', 'image/png', 'image/webp'])
    on conflict (id) do update set public = false, file_size_limit = 5242880, allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp'];
  end if;
  if to_regclass('storage.objects') is not null then
    -- the read of public.submissions inside this runs with the reader's own row rules
    drop policy if exists "hand-ins read" on storage.objects;
    create policy "hand-ins read" on storage.objects for select to authenticated using (bucket_id = 'hand-ins' and (
      (storage.foldername(name))[1] = auth.uid()::text
      or exists (select 1 from public.submissions s where objects.name = any (s.files))
      or exists (select 1 from public.guardianships g where g.guardian_id = auth.uid() and g.status = 'active'
                 and g.student_id::text = (storage.foldername(objects.name))[1])));
    drop policy if exists "hand-ins upload" on storage.objects;
    create policy "hand-ins upload" on storage.objects for insert to authenticated
      with check (bucket_id = 'hand-ins' and public.hand_in_upload_ok(name));
    drop policy if exists "hand-ins remove" on storage.objects;
    create policy "hand-ins remove" on storage.objects for delete to authenticated
      using (bucket_id = 'hand-ins' and (storage.foldername(name))[1] = auth.uid()::text and not public.hand_in_locked(name));
    -- no update rule: a photo cannot be replaced, only added or (until marked) removed
  end if;
end $$;
notify pgrst, 'reload schema';

-- >>> 20270111120000_askolar_api_queue.sql
-- Askolar, Plan C Phase 5: what the API server needs from the database.
--   1. A job queue for slow work (report cards, certificates), with retries and a list of the jobs that gave up.
--   2. Rate limits for the public addresses.
--   3. Idempotency keys, so a request sent twice (slow network, double tap) is carried out once.
-- Safe to run again. Nothing here is used until the API functions are deployed; applying it changes nothing a person sees.

-- ---------- 1. The queue ----------
create table if not exists public.jobs (
  id           uuid primary key default gen_random_uuid(),
  lane         text not null default 'bulk' check (lane in ('interactive', 'bulk')),
  kind         text not null check (kind in ('report_cards_publish', 'certificates_issue')),
  payload      jsonb not null default '{}',
  requested_by uuid not null references public.profiles on delete cascade,
  status       text not null default 'queued' check (status in ('queued', 'running', 'done', 'failed', 'dead')),
  attempts     int not null default 0,
  max_attempts int not null default 6 check (max_attempts between 1 and 20),
  run_at       timestamptz not null default now(),
  locked_by    text,
  locked_until timestamptz,
  result       jsonb,
  last_error   text,
  idem_key     text,
  created_at   timestamptz not null default now(),
  finished_at  timestamptz
);
create index if not exists jobs_ready on public.jobs (lane, run_at) where status = 'queued';
create index if not exists jobs_running on public.jobs (locked_until) where status = 'running';
create index if not exists jobs_person on public.jobs (requested_by, created_at desc);
-- one waiting or running job per piece of work: asking again gives back the same job
create unique index if not exists jobs_one_open on public.jobs (idem_key) where status in ('queued', 'running') and idem_key is not null;
alter table public.jobs enable row level security;   -- no policy: read only through job_status()
revoke all on public.jobs from anon, authenticated;
grant all on public.jobs to service_role;

create or replace function public.add_job(p_kind text, p_payload jsonb, p_idem text) returns uuid
language plpgsql security definer set search_path = public as $$
declare j uuid;
begin
  if auth.uid() is null then raise exception 'Please log in first'; end if;
  insert into jobs (kind, payload, requested_by, idem_key) values (p_kind, p_payload, auth.uid(), p_idem)
    on conflict (idem_key) where status in ('queued', 'running') and idem_key is not null do nothing
    returning id into j;
  if j is null then select id into j from jobs where idem_key = p_idem and status in ('queued', 'running'); end if;
  return j;
end $$;
revoke execute on function public.add_job(text, jsonb, text) from public, anon, authenticated;

-- The two things a person may queue. Who may is decided here, and again by the function that does the work.
create or replace function public.enqueue_report_cards(p_term uuid, p_section uuid default null, p_publish boolean default true) returns uuid
language plpgsql security definer set search_path = public as $$
declare t school_terms;
begin
  select * into t from school_terms where id = p_term;
  if t.id is null or not coalesce(school_admin_of(t.school_id), false) then raise exception 'Only the school''s admins publish report cards'; end if;
  return add_job('report_cards_publish', jsonb_build_object('term', p_term, 'section', p_section, 'publish', coalesce(p_publish, true)),
    'report_cards:' || p_term || ':' || coalesce(p_section::text, 'all') || ':' || coalesce(p_publish, true));
end $$;

create or replace function public.enqueue_certificates(p_comp uuid) returns uuid
language plpgsql security definer set search_path = public as $$
begin
  if not coalesce(organizes_competition(p_comp), false) then raise exception 'Only the organizers can do this'; end if;
  return add_job('certificates_issue', jsonb_build_object('competition', p_comp), 'certificates:' || p_comp);
end $$;

-- What became of a job: only for the person who asked for it.
create or replace function public.job_status(p_id uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', id, 'kind', kind, 'status', status, 'attempts', attempts, 'result', result,
                            'created_at', created_at, 'finished_at', finished_at)
    from jobs where id = p_id and requested_by = auth.uid()
$$;

revoke execute on function public.enqueue_report_cards(uuid, uuid, boolean), public.enqueue_certificates(uuid), public.job_status(uuid) from public, anon;
grant execute on function public.enqueue_report_cards(uuid, uuid, boolean), public.enqueue_certificates(uuid), public.job_status(uuid) to authenticated, service_role;

-- ---------- The worker (service role only) ----------
create or replace function public.claim_jobs(p_worker text, p_n int default 5, p_lease_seconds int default 120) returns setof public.jobs
language plpgsql security definer set search_path = public as $$
begin
  -- a worker that stopped without answering: its job goes back, or gives up when it has had all its tries
  update jobs set status = case when attempts >= max_attempts then 'dead' else 'queued' end,
                  finished_at = case when attempts >= max_attempts then now() end,
                  last_error = 'The worker did not finish in time', locked_by = null, locked_until = null
   where status = 'running' and locked_until < now();
  return query
    update jobs j set status = 'running', attempts = j.attempts + 1, locked_by = p_worker,
                      locked_until = now() + make_interval(secs => greatest(p_lease_seconds, 10))
     where j.id in (select id from jobs where status = 'queued' and run_at <= now()
                     order by (lane = 'bulk'), run_at
                     for update skip locked limit least(greatest(p_n, 1), 50))
     returning j.*;
end $$;

-- Does one claimed job, in the name of the person who asked: the same rules decide as when they press the button.
-- A job that fails is tried again later (30 s, doubling, at most 1 hour); after max_attempts it is left as 'dead' for a person to look at.
-- A refusal by the rules is not tried again.
create or replace function public.run_job(p_id uuid, p_worker text) returns text
language plpgsql security definer set search_path = public as $$
declare j jobs; n int; before text := current_setting('request.jwt.claims', true); msg text; code text; wait int;
begin
  select * into j from jobs where id = p_id and status = 'running' and locked_by = p_worker for update;
  if j.id is null then return 'gone'; end if;
  begin
    perform set_config('request.jwt.claims', json_build_object('sub', j.requested_by, 'role', 'authenticated')::text, true);
    perform set_config('request.jwt.claim.sub', j.requested_by::text, true);
    if j.kind = 'report_cards_publish' then
      n := publish_report_cards((j.payload->>'term')::uuid, (j.payload->>'section')::uuid, coalesce((j.payload->>'publish')::boolean, true));
    elsif j.kind = 'certificates_issue' then
      n := issue_competition_certificates((j.payload->>'competition')::uuid);
    end if;
    perform set_config('request.jwt.claims', coalesce(before, ''), true);
    perform set_config('request.jwt.claim.sub', '', true);
    update jobs set status = 'done', result = jsonb_build_object('count', n), last_error = null, finished_at = now(), locked_by = null, locked_until = null where id = j.id;
    return 'done';
  exception when others then
    get stacked diagnostics msg = message_text, code = returned_sqlstate;
  end;
  perform set_config('request.jwt.claims', coalesce(before, ''), true);
  perform set_config('request.jwt.claim.sub', '', true);
  if code = 'P0001' then      -- raised on purpose by a rule
    update jobs set status = 'failed', last_error = left(msg, 500), finished_at = now(), locked_by = null, locked_until = null where id = j.id;
    return 'failed';
  end if;
  if j.attempts >= j.max_attempts then
    update jobs set status = 'dead', last_error = left(msg, 500), finished_at = now(), locked_by = null, locked_until = null where id = j.id;
    return 'dead';
  end if;
  wait := least(3600, 30 * (2 ^ j.attempts)::int);
  update jobs set status = 'queued', last_error = left(msg, 500), locked_by = null, locked_until = null,
                  run_at = now() + make_interval(secs => wait + floor(random() * wait * 0.2)::int) where id = j.id;
  return 'retry';
end $$;
revoke execute on function public.claim_jobs(text, int, int), public.run_job(uuid, text) from public, anon, authenticated;
grant execute on function public.claim_jobs(text, int, int), public.run_job(uuid, text) to service_role;

-- ---------- 2. Rate limits ----------
create table if not exists public.rate_limits (
  key          text not null,
  window_start timestamptz not null,
  hits         int not null default 0,
  primary key (key, window_start)
);
alter table public.rate_limits enable row level security;
revoke all on public.rate_limits from anon, authenticated;
grant all on public.rate_limits to service_role;

-- Counts one request. 0 = go on; otherwise the number of seconds to wait.
create or replace function public.rate_hit(p_key text, p_seconds int, p_max int) returns int
language plpgsql security definer set search_path = public as $$
declare start timestamptz := to_timestamp(floor(extract(epoch from now()) / p_seconds) * p_seconds); n int;
begin
  insert into rate_limits as r (key, window_start, hits) values (left(p_key, 200), start, 1)
    on conflict (key, window_start) do update set hits = r.hits + 1 returning hits into n;
  if n <= p_max then return 0; end if;
  return greatest(1, ceil(extract(epoch from start + make_interval(secs => p_seconds) - now()))::int);
end $$;
revoke execute on function public.rate_hit(text, int, int) from public, anon, authenticated;
grant execute on function public.rate_hit(text, int, int) to service_role;

-- ---------- 3. Idempotency keys ----------
create table if not exists public.idempotency_keys (
  person       text not null,
  key          text not null check (length(key) between 8 and 100),
  request_hash text not null,
  status       int,               -- null while the first request is still being carried out
  response     jsonb,
  created_at   timestamptz not null default now(),
  primary key (person, key)
);
create index if not exists idempotency_keys_age on public.idempotency_keys (created_at);
alter table public.idempotency_keys enable row level security;
revoke all on public.idempotency_keys from anon, authenticated;
grant all on public.idempotency_keys to service_role;

-- 'new' = carry it out; 'done' = here is the first answer again; 'busy' = the first one is still running;
-- 'mismatch' = the key was used for something else.
create or replace function public.idem_begin(p_person text, p_key text, p_hash text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r idempotency_keys;
begin
  delete from idempotency_keys where person = p_person and key = p_key
     and (created_at < now() - interval '24 hours' or (status is null and created_at < now() - interval '2 minutes'));
  insert into idempotency_keys (person, key, request_hash) values (p_person, p_key, p_hash) on conflict do nothing;
  if found then return jsonb_build_object('state', 'new'); end if;
  select * into r from idempotency_keys where person = p_person and key = p_key;
  if r.request_hash is distinct from p_hash then return jsonb_build_object('state', 'mismatch'); end if;
  if r.status is null then return jsonb_build_object('state', 'busy'); end if;
  return jsonb_build_object('state', 'done', 'status', r.status, 'response', r.response);
end $$;

-- Keeps the answer; with no status, forgets the key so the request can be tried again.
create or replace function public.idem_finish(p_person text, p_key text, p_status int default null, p_response jsonb default null) returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_status is null then delete from idempotency_keys where person = p_person and key = p_key;
  else update idempotency_keys set status = p_status, response = p_response where person = p_person and key = p_key; end if;
end $$;
revoke execute on function public.idem_begin(text, text, text), public.idem_finish(text, text, int, jsonb) from public, anon, authenticated;
grant execute on function public.idem_begin(text, text, text), public.idem_finish(text, text, int, jsonb) to service_role;

-- ---------- Cleaning (run by the worker) ----------
create or replace function public.api_cleanup() returns void
language sql security definer set search_path = public as $$
  delete from rate_limits where window_start < now() - interval '2 days';
  delete from idempotency_keys where created_at < now() - interval '24 hours';
  delete from jobs where status in ('done', 'failed') and finished_at < now() - interval '30 days';
$$;
revoke execute on function public.api_cleanup() from public, anon, authenticated;
grant execute on function public.api_cleanup() to service_role;

notify pgrst, 'reload schema';

-- >>> 20270112120000_askolar_tutor_sessions.sql
-- Askolar, decision D7 (first part): a tutor's sessions and timetable.
--   request -> accepted -> the tutor sets sessions (day, time, length, fee) -> done or cancelled.
-- A session exists only on an accepted request, so a child's sessions exist only after a parent said yes and the tutor
-- accepted. The fee is written on the session when it is made and cannot be edited: cancel and set a new one.
-- Paying a session's fee is not part of this file. Safe to run again.

create table if not exists public.tutor_sessions (
  id           uuid primary key default gen_random_uuid(),
  request_id   uuid not null references public.tutor_requests on delete cascade,
  starts_at    timestamptz not null,
  minutes      int not null check (minutes between 15 and 240),
  fee_minor    int not null default 0 check (fee_minor between 0 and 10000000),
  currency     text not null default 'ETB' check (currency = 'ETB'),
  status       text not null default 'scheduled' check (status in ('scheduled', 'done', 'cancelled')),
  note         text not null default '' check (length(note) <= 300),
  cancelled_by uuid references public.profiles on delete set null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);
create index if not exists tutor_sessions_request on public.tutor_sessions (request_id, starts_at);
create index if not exists tutor_sessions_time on public.tutor_sessions (starts_at) where status = 'scheduled';
create index if not exists tutor_sessions_cancelled_by on public.tutor_sessions (cancelled_by);

-- Who may see a request's sessions: the same people who may see the request.
create or replace function public.may_see_sessions(p_request uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from tutor_requests r where r.id = p_request and (
       r.requester_id = auth.uid()
    or (r.tutor_id = auth.uid() and (not r.needs_parent or r.parent_ok is true))
    or (r.needs_parent and r.requester_id in (select public.my_ward_ids()))
    or public.is_platform_admin()))
$$;

alter table public.tutor_sessions enable row level security;
drop policy if exists "tutor sessions read" on public.tutor_sessions;
create policy "tutor sessions read" on public.tutor_sessions for select using (public.may_see_sessions(request_id));
revoke insert, update, delete on public.tutor_sessions from anon, authenticated;   -- only through the functions below
grant select on public.tutor_sessions to authenticated;
grant all on public.tutor_sessions to service_role;

-- Tells the family: the person who asked, and a child's parents.
create or replace function public.tell_session_family(p_request tutor_requests, p_kind text, p_title text, p_body text) returns void
language plpgsql security definer set search_path = public as $$
declare g record;
begin
  perform notify(p_request.requester_id, p_kind, p_title, p_body, '#my/tutors/mine');
  if p_request.needs_parent then
    for g in select guardian_id from guardianships where student_id = p_request.requester_id and status = 'active' and not public.is_minor(guardian_id) loop
      perform notify(g.guardian_id, p_kind, p_title, p_body, '#my/tutors/mine');
    end loop;
  end if;
end $$;
revoke execute on function public.tell_session_family(tutor_requests, text, text, text) from public, anon, authenticated;

create or replace function public.schedule_session(p_request uuid, p_starts timestamptz, p_minutes int, p_fee_minor int default 0, p_note text default '') returns uuid
language plpgsql security definer set search_path = public as $$
declare r tutor_requests; sid uuid;
begin
  select * into r from tutor_requests where id = p_request for update;
  if r.id is null or r.tutor_id is distinct from auth.uid() or (r.needs_parent and r.parent_ok is not true) then raise exception 'Request not found'; end if;
  if not coalesce(tutor_not_paused(), false) then raise exception 'Your tutor profile is paused'; end if;
  if r.status <> 'accepted' then raise exception 'Accept the request first'; end if;
  if p_starts is null or p_starts < now() or p_starts > now() + interval '180 days' then raise exception 'Choose a time in the next six months'; end if;
  if p_minutes is null or p_minutes not between 15 and 240 then raise exception 'A session lasts from 15 minutes to 4 hours'; end if;
  if coalesce(p_fee_minor, 0) not between 0 and 10000000 then raise exception 'Check the fee'; end if;
  -- one tutor, one place at a time
  perform pg_advisory_xact_lock(hashtextextended('session:' || auth.uid()::text, 0));
  if exists (select 1 from tutor_sessions s join tutor_requests q on q.id = s.request_id
              where q.tutor_id = auth.uid() and s.status = 'scheduled'
                and s.starts_at < p_starts + make_interval(mins => p_minutes)
                and s.starts_at + make_interval(mins => s.minutes) > p_starts) then
    raise exception 'You already have a session at that time';
  end if;
  insert into tutor_sessions (request_id, starts_at, minutes, fee_minor, note)
    values (p_request, p_starts, p_minutes, coalesce(p_fee_minor, 0), left(trim(coalesce(p_note, '')), 300))
    returning id into sid;
  -- the time is written for Ethiopia, where the sessions are
  perform tell_session_family(r, 'session.scheduled', 'A tutoring session was set',
    r.subject || ' · ' || to_char(p_starts at time zone 'Africa/Addis_Ababa', 'DD Mon, HH24:MI'));
  return sid;
end $$;

-- The tutor marks a session done (after it started) or cancels it; the person who asked, or a child's parent, may cancel.
create or replace function public.set_session(p_id uuid, p_status text) returns void
language plpgsql security definer set search_path = public as $$
declare s tutor_sessions; r tutor_requests; is_tutor boolean; is_family boolean;
begin
  select * into s from tutor_sessions where id = p_id for update;
  if s.id is not null then select * into r from tutor_requests where id = s.request_id; end if;
  is_tutor := coalesce(r.tutor_id = auth.uid(), false);
  is_family := coalesce(r.requester_id = auth.uid() or (r.needs_parent and public.is_guardian_of(r.requester_id) and not public.is_minor(auth.uid())), false);
  if s.id is null or not (is_tutor or is_family) then raise exception 'Session not found'; end if;
  if s.status <> 'scheduled' or p_status not in ('done', 'cancelled') or (p_status = 'done' and not is_tutor) then raise exception 'That change is not possible now'; end if;
  if p_status = 'done' and s.starts_at > now() then raise exception 'The session has not started yet'; end if;
  update tutor_sessions set status = p_status, cancelled_by = case when p_status = 'cancelled' then auth.uid() end, updated_at = now() where id = p_id;
  if p_status = 'cancelled' then
    if is_tutor then
      perform tell_session_family(r, 'session.cancelled', 'A tutoring session was cancelled', r.subject);
    else
      perform notify(r.tutor_id, 'session.cancelled', 'A tutoring session was cancelled', r.subject, '#my/tutors/requests');
    end if;
  end if;
end $$;

-- A request that ends takes its coming sessions with it.
create or replace function public.close_request_sessions() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status is distinct from old.status and new.status <> 'accepted' then
    update tutor_sessions set status = 'cancelled', updated_at = now() where request_id = new.id and status = 'scheduled' and starts_at > now();
  end if;
  return new;
end $$;
drop trigger if exists tutor_request_sessions on public.tutor_requests;
create trigger tutor_request_sessions after update of status on public.tutor_requests for each row execute function public.close_request_sessions();

-- The timetable of the person asking: as tutor, as the one who asked, or as a child's parent. One call.
-- From 60 days ago onwards, at most 200.
create or replace function public.my_sessions() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(x.item order by x.starts_at), '[]'::jsonb) from (
    select s.starts_at, jsonb_build_object(
        'id', s.id, 'request_id', r.id, 'subject', r.subject, 'mode', r.mode,
        'starts_at', s.starts_at, 'minutes', s.minutes, 'fee_minor', s.fee_minor, 'currency', s.currency, 'status', s.status, 'note', s.note,
        'as_tutor', r.tutor_id = auth.uid(),
        -- each side sees the other's short name (a child's is first name and initial)
        'with', case when r.tutor_id = auth.uid() then public.display_name(r.requester_id) else public.display_name(r.tutor_id) end,
        'child', case when r.needs_parent and r.requester_id <> auth.uid() and r.tutor_id <> auth.uid() then public.display_name(r.requester_id) end) as item
      from tutor_requests r join tutor_sessions s on s.request_id = r.id
     where auth.uid() is not null and s.starts_at > now() - interval '60 days'
       and (   r.requester_id = auth.uid()
            or (r.tutor_id = auth.uid() and (not r.needs_parent or r.parent_ok is true))
            or (r.needs_parent and r.requester_id in (select public.my_ward_ids())))
     order by s.starts_at limit 200) x
$$;

revoke execute on function public.may_see_sessions(uuid), public.schedule_session(uuid, timestamptz, int, int, text), public.set_session(uuid, text), public.my_sessions() from public, anon;
grant execute on function public.may_see_sessions(uuid), public.schedule_session(uuid, timestamptz, int, int, text), public.set_session(uuid, text), public.my_sessions() to authenticated, service_role;
revoke execute on function public.close_request_sessions() from public, anon, authenticated;

notify pgrst, 'reload schema';

-- >>> 20270113120000_askolar_session_payments.sql
-- Askolar, decision D7 (second part): paying a tutoring session's fee. Safe to run again.
-- A session's fee is paid through the payments that courses already use:
--   * "manual": the family pays the tutor directly (mobile money, bank, cash) and says so; the tutor says whether it arrived;
--   * "chapa": online checkout, only once the Askolar team has switched it on; only the server marks it paid.
-- A payment is for a course or for a session, never both. Askolar holds no money and keeps no card, bank or phone details.
-- Course payments behave as before: only their notices and duplicate checks now know a payment can be a session's.

alter table public.payments add column if not exists session_id uuid references public.tutor_sessions on delete set null;
alter table public.payments drop constraint if exists payments_one_thing;
alter table public.payments add constraint payments_one_thing check (course_id is null or session_id is null);
create index if not exists payments_session on public.payments (session_id);
create unique index if not exists payments_session_one_paid on public.payments (session_id) where status = 'paid';
create unique index if not exists payments_session_one_pending on public.payments (session_id) where status = 'pending';

-- Who may read payments is unchanged: the payer, the learner, the learner's parent, the course's staff, the Askolar team.
-- A tutor learns a session's payment state from my_sessions(), which shows no one's details.

insert into public.notification_templates (template, lang, title, body) values
  ('session_fee_claimed',       'en', 'A family says they paid you', '{subject} · {date}. Say whether it arrived.'),
  ('session_fee_claimed',       'am', 'አንድ ቤተሰብ እንደከፈለዎት ገልጿል', '{subject} · {date}። ደርሶዎት እንደሆነ ያረጋግጡ።'),
  ('session_fee_claimed',       'om', 'Maatiin tokko siif kaffaluu himeera', '{subject} · {date}. Si ga''uu isaa mirkaneessi.'),
  ('session_fee_received',      'en', 'Your payment was received', '{subject} · {date}'),
  ('session_fee_received',      'am', 'ክፍያዎ ደርሷል', '{subject} · {date}'),
  ('session_fee_received',      'om', 'Kaffaltiin kee ga''eera', '{subject} · {date}'),
  ('session_fee_missing',       'en', 'The tutor did not receive your payment', '{subject} · {date}. Check how you paid, then tell the tutor.'),
  ('session_fee_missing',       'am', 'አስጠኚው ክፍያዎ አልደረሳቸውም', '{subject} · {date}። እንዴት እንደከፈሉ ያረጋግጡና ለአስጠኚው ይንገሩ።'),
  ('session_fee_missing',       'om', 'Barsiisaan kaffaltii kee hin arganne', '{subject} · {date}. Akkamitti akka kaffalte mirkaneessii barsiisaatti himi.'),
  ('session_fee_tutor_paid',    'en', 'A session was paid for', '{subject} · {date}'),
  ('session_fee_tutor_paid',    'am', 'የአንድ ክፍለ ጊዜ ክፍያ ተከፍሏል', '{subject} · {date}'),
  ('session_fee_tutor_paid',    'om', 'Kaffaltiin yeroo barnootaa kaffalameera', '{subject} · {date}'),
  ('session_fee_return_tutor',  'en', 'Give the fee back', '{subject} · {date} was cancelled after a payment. Give the money back, then mark it given back.'),
  ('session_fee_return_tutor',  'am', 'ክፍያውን ይመልሱ', '{subject} · {date} ከተከፈለ በኋላ ተሰርዟል። ገንዘቡን መልሰው እንደመለሱ ምልክት ያድርጉ።'),
  ('session_fee_return_tutor',  'om', 'Kaffaltii deebisi', '{subject} · {date} erga kaffalamee booda haqameera. Maallaqa deebisiitii akka deebiste mallatteessi.'),
  ('session_fee_return_family', 'en', 'Ask for your fee back', '{subject} · {date} was cancelled. Ask the tutor to give the fee back.'),
  ('session_fee_return_family', 'am', 'ክፍያዎ እንዲመለስ ይጠይቁ', '{subject} · {date} ተሰርዟል። አስጠኚው ክፍያውን እንዲመልሱ ይጠይቁ።'),
  ('session_fee_return_family', 'om', 'Kaffaltiin kee akka deebi''u gaafadhu', '{subject} · {date} haqameera. Barsiisaan kaffaltii akka deebisu gaafadhu.')
on conflict (template, lang) do update set title = excluded.title, body = excluded.body;

-- Where a payment's notices point: a course's page, or the sessions.
create or replace function public.payment_link(p public.payments, p_for_tutor boolean) returns text
language sql immutable as $$
  select case
    when p.course_id is not null then case when p_for_tutor then '#my/tutors/courses/' else '#tutor-course/' end || p.course_id
    when p.session_id is not null then case when p_for_tutor then '#lectures' else '#my/tutors/mine' end
    else '#my/tutors/payments' end
$$;

-- The words of a session's notice.
create or replace function public.session_notice(p_session uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce((select jsonb_build_object('subject', left(r.subject, 120), 'date', to_char(s.starts_at at time zone 'Africa/Addis_Ababa', 'DD Mon'))
    from tutor_sessions s join tutor_requests r on r.id = s.request_id where s.id = p_session), jsonb_build_object('subject', '', 'date', ''))
$$;

-- The family pays a session's fee: the person who asked for the tutor, or a child's parent.
create or replace function public.pay_session(p_session uuid, p_provider text default 'manual') returns jsonb
language plpgsql security definer set search_path = public as $$
declare s tutor_sessions; r tutor_requests; pay payments;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into s from tutor_sessions where id = p_session for update;        -- one payment change at a time per session
  if s.id is not null then select * into r from tutor_requests where id = s.request_id; end if;
  if s.id is null or not coalesce(r.requester_id = auth.uid() or (r.needs_parent and public.is_guardian_of(r.requester_id) and not public.is_minor(auth.uid())), false) then
    raise exception 'Session not found';
  end if;
  if s.status = 'cancelled' then raise exception 'That session was cancelled'; end if;
  if s.fee_minor <= 0 then raise exception 'This session has no fee'; end if;
  if p_provider is null or p_provider not in ('manual', 'chapa') or not (to_jsonb(p_provider) in (select jsonb_array_elements(payment_providers()))) then
    raise exception 'That way of paying is not switched on';
  end if;
  if exists (select 1 from payments where session_id = s.id and status = 'paid') then raise exception 'The fee is already paid'; end if;
  select * into pay from payments where session_id = s.id and status = 'pending';
  if pay.id is not null and pay.provider = 'manual' and pay.claimed_at is not null then
    if p_provider <> 'manual' then raise exception 'You already told the tutor you paid. Wait for their answer.'; end if;
    -- "I paid" pressed again: the tutor was already told once
    return jsonb_build_object('id', pay.id, 'tx_ref', pay.tx_ref, 'amount_minor', pay.amount_minor, 'currency', pay.currency, 'provider', pay.provider);
  end if;
  -- an online payment that was not finished is replaced (a late "paid" from the provider still counts, see record_payment_result)
  update payments set status = 'cancelled', updated_at = now() where session_id = s.id and status = 'pending';
  insert into payments (session_id, course_title, tutor_id, user_id, payer_id, amount_minor, currency, provider, claimed_at)
    values (s.id, left('Tutoring: ' || r.subject || ' · ' || to_char(s.starts_at at time zone 'Africa/Addis_Ababa', 'DD Mon'), 200),
            r.tutor_id, r.requester_id, auth.uid(), s.fee_minor, s.currency, p_provider, case when p_provider = 'manual' then now() end)
    returning * into pay;
  if p_provider = 'manual' then
    perform notify_t(r.tutor_id, 'payment.claimed', 'session_fee_claimed', public.session_notice(s.id), '#lectures');
  end if;
  return jsonb_build_object('id', pay.id, 'tx_ref', pay.tx_ref, 'amount_minor', pay.amount_minor, 'currency', pay.currency, 'provider', pay.provider);
end $$;

-- Manual: the family says they paid (courses start a payment first; a session's is claimed when it is made).
create or replace function public.claim_manual_payment(p_payment uuid) returns void
language plpgsql security definer set search_path = public as $$
declare pay payments;
begin
  select * into pay from payments where id = p_payment and payer_id = auth.uid() and provider = 'manual' and status = 'pending' for update;
  if pay.id is null then raise exception 'Payment not found'; end if;
  if pay.session_id is not null and pay.claimed_at is not null then return; end if;
  update payments set claimed_at = now(), updated_at = now() where id = pay.id;
  perform notify(pay.tutor_id, 'payment.claimed', 'A family says they paid you', pay.course_title, public.payment_link(pay, true));
end $$;

-- Manual: the tutor says yes (they received it) or no (they did not).
create or replace function public.answer_manual_payment(p_payment uuid, p_received boolean) returns void
language plpgsql security definer set search_path = public as $$
declare pay payments; words jsonb; gone boolean;
begin
  select * into pay from payments where id = p_payment and tutor_id = auth.uid() and provider = 'manual' and status = 'pending' for update;
  if pay.id is null or not tutor_not_paused() then raise exception 'Payment not found'; end if;
  words := public.session_notice(pay.session_id);
  gone := exists (select 1 from tutor_sessions where id = pay.session_id and status = 'cancelled');
  if coalesce(p_received, false) then
    update payments set status = 'paid', paid_at = now(), confirmed_by = auth.uid(), updated_at = now() where id = pay.id;
    if pay.session_id is not null then
      perform notify_t(pay.payer_id, 'payment.paid', case when gone then 'session_fee_return_family' else 'session_fee_received' end, words, public.payment_link(pay, false));
      if pay.user_id is distinct from pay.payer_id then
        perform notify_t(pay.user_id, 'payment.paid', case when gone then 'session_fee_return_family' else 'session_fee_received' end, words, public.payment_link(pay, false));
      end if;
    else
      perform notify(pay.payer_id, 'payment.paid', 'Your payment was received', pay.course_title, public.payment_link(pay, false));
      if pay.user_id is distinct from pay.payer_id then perform notify(pay.user_id, 'payment.paid', 'Your place is paid for', pay.course_title, public.payment_link(pay, false)); end if;
    end if;
    perform audit('payment.paid', 'payment', pay.id::text, jsonb_build_object('provider', 'manual', 'amount_minor', pay.amount_minor), null);
  else
    update payments set status = 'failed', note = 'The tutor did not receive it', updated_at = now() where id = pay.id;
    if pay.session_id is not null then
      perform notify_t(pay.payer_id, 'payment.failed', 'session_fee_missing', words, public.payment_link(pay, false));
    else
      perform notify(pay.payer_id, 'payment.failed', 'The tutor did not receive your payment', pay.course_title, public.payment_link(pay, false));
    end if;
  end if;
end $$;

-- Online: only the server, after asking the provider itself, says what happened to a payment.
create or replace function public.record_payment_result(p_tx_ref text, p_paid boolean, p_provider_ref text default '', p_amount_minor int default null, p_currency text default 'ETB') returns text
language plpgsql security definer set search_path = public as $$
declare pay payments; words jsonb; gone boolean;
begin
  if coalesce(auth.jwt()->>'role', '') <> 'service_role' and auth.uid() is not null then raise exception 'Not allowed'; end if;
  select * into pay from payments where tx_ref = p_tx_ref and provider = 'chapa' for update;
  if pay.id is null then raise exception 'Payment not found'; end if;
  if pay.status in ('paid', 'refunded') then return pay.status; end if;                 -- the same news twice changes nothing
  if not coalesce(p_paid, false) then
    if pay.status = 'pending' then update payments set status = 'failed', provider_ref = left(coalesce(p_provider_ref, ''), 200), updated_at = now() where id = pay.id; end if;
    return 'failed';
  end if;
  if p_amount_minor is distinct from pay.amount_minor or coalesce(p_currency, 'ETB') <> pay.currency then
    update payments set status = 'failed', note = 'The amount paid did not match the fee', provider_ref = left(coalesce(p_provider_ref, ''), 200), updated_at = now() where id = pay.id;
    perform audit('payment.mismatch', 'payment', pay.id::text, jsonb_build_object('expected', pay.amount_minor, 'got', p_amount_minor), null);
    return 'failed';
  end if;
  if exists (select 1 from payments q where q.status = 'paid' and q.id <> pay.id
              and case when pay.session_id is not null then q.session_id = pay.session_id else q.course_id = pay.course_id and q.user_id = pay.user_id end) then
    perform audit('payment.duplicate', 'payment', pay.id::text, jsonb_build_object('amount_minor', pay.amount_minor), null);   -- paid twice: the Askolar team returns one
    update payments set note = 'Paid twice: to be returned', provider_ref = left(coalesce(p_provider_ref, ''), 200), updated_at = now() where id = pay.id;
    return pay.status;
  end if;
  gone := exists (select 1 from tutor_sessions where id = pay.session_id and status = 'cancelled');
  update payments set status = 'paid', paid_at = now(), provider_ref = left(coalesce(p_provider_ref, ''), 200),
         note = case when gone then 'The session was cancelled: to be returned' else note end, updated_at = now() where id = pay.id;
  update payments q set status = 'cancelled', updated_at = now() where q.status = 'pending' and q.id <> pay.id     -- the family paid: nothing else is waiting
     and case when pay.session_id is not null then q.session_id = pay.session_id else q.course_id = pay.course_id and q.user_id = pay.user_id end;
  if pay.session_id is not null then
    words := public.session_notice(pay.session_id);
    perform notify_t(pay.payer_id, 'payment.paid', case when gone then 'session_fee_return_family' else 'session_fee_received' end, words, public.payment_link(pay, false));
    if pay.user_id is distinct from pay.payer_id then
      perform notify_t(pay.user_id, 'payment.paid', case when gone then 'session_fee_return_family' else 'session_fee_received' end, words, public.payment_link(pay, false));
    end if;
    perform notify_t(pay.tutor_id, 'payment.paid', 'session_fee_tutor_paid', words, public.payment_link(pay, true));
  else
    perform notify(pay.payer_id, 'payment.paid', 'Your payment was received', pay.course_title, public.payment_link(pay, false));
    if pay.user_id is distinct from pay.payer_id then perform notify(pay.user_id, 'payment.paid', 'Your place is paid for', pay.course_title, public.payment_link(pay, false)); end if;
    perform notify(pay.tutor_id, 'payment.paid', 'A place in your course was paid for', pay.course_title, public.payment_link(pay, true));
  end if;
  perform audit('payment.paid', 'payment', pay.id::text, jsonb_build_object('provider', 'chapa', 'amount_minor', pay.amount_minor), null);
  return 'paid';
end $$;

-- A cancelled session: an unfinished online checkout is dropped. A direct payment the family reported stays, so the tutor
-- can answer it; money already received is to be given back, and both sides are told.
create or replace function public.session_payment_close() returns trigger
language plpgsql security definer set search_path = public as $$
declare pay payments;
begin
  if new.status = 'cancelled' and old.status is distinct from 'cancelled' then
    update payments set status = 'cancelled', updated_at = now()
     where session_id = new.id and status = 'pending' and not (provider = 'manual' and claimed_at is not null);
    select * into pay from payments where session_id = new.id and status in ('paid', 'pending') order by (status = 'paid') desc limit 1;
    if pay.id is not null then
      perform notify_t(pay.tutor_id, 'payment.return', 'session_fee_return_tutor', public.session_notice(new.id), '#lectures');
      perform notify_t(pay.payer_id, 'payment.return', 'session_fee_return_family', public.session_notice(new.id), '#my/tutors/mine');
    end if;
  end if;
  return new;
end $$;
drop trigger if exists tutor_session_payment_close on public.tutor_sessions;
create trigger tutor_session_payment_close after update of status on public.tutor_sessions for each row execute function public.session_payment_close();

-- The timetable of the person asking, now with each session's payment and whether online checkout is on.
create or replace function public.my_sessions() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(x.item order by x.starts_at), '[]'::jsonb) from (
    select s.starts_at, jsonb_build_object(
        'id', s.id, 'request_id', r.id, 'subject', r.subject, 'mode', r.mode,
        'starts_at', s.starts_at, 'minutes', s.minutes, 'fee_minor', s.fee_minor, 'currency', s.currency, 'status', s.status, 'note', s.note,
        'as_tutor', r.tutor_id = auth.uid(),
        -- each side sees the other's short name (a child's is first name and initial)
        'with', case when r.tutor_id = auth.uid() then public.display_name(r.requester_id) else public.display_name(r.tutor_id) end,
        'child', case when r.needs_parent and r.requester_id <> auth.uid() and r.tutor_id <> auth.uid() then public.display_name(r.requester_id) end,
        'payment', (select jsonb_build_object('id', p.id, 'status', p.status, 'provider', p.provider, 'claimed_at', p.claimed_at)
                      from payments p where p.session_id = s.id order by (p.status = 'paid') desc, (p.status = 'pending') desc, p.created_at desc limit 1),
        'online', o.online) as item
      from tutor_requests r join tutor_sessions s on s.request_id = r.id
     cross join (select public.payment_providers() ? 'chapa' as online) o
     where auth.uid() is not null and s.starts_at > now() - interval '60 days'
       and (   r.requester_id = auth.uid()
            or (r.tutor_id = auth.uid() and (not r.needs_parent or r.parent_ok is true))
            or (r.needs_parent and r.requester_id in (select public.my_ward_ids())))
     order by s.starts_at limit 200) x
$$;

revoke execute on function public.payment_link(public.payments, boolean), public.session_notice(uuid), public.session_payment_close() from public, anon, authenticated;
revoke execute on function public.pay_session(uuid, text) from public, anon;
grant execute on function public.pay_session(uuid, text) to authenticated, service_role;
revoke execute on function public.record_payment_result(text, boolean, text, int, text) from public, anon, authenticated;
grant execute on function public.record_payment_result(text, boolean, text, int, text) to service_role;

notify pgrst, 'reload schema';

-- >>> 20270114120000_askolar_lab_results.sql
-- Askolar: a student's result for the lab a lecture asks for (the journey lecture -> lab -> back to the lecture).
-- Lab progress only counts time. This keeps what the student found: a short note and the readings they noted, for
-- that lecture. The student sees their own; the people who teach the course see their students'. Safe to run again.

create table if not exists public.lab_results (
  user_id   uuid not null references public.profiles on delete cascade,
  lesson_id uuid not null references public.lessons on delete cascade,
  course_id uuid not null references public.courses on delete cascade,
  lab_id    text not null,
  note      text not null default '' check (length(note) <= 2000),
  readings  jsonb not null default '[]'::jsonb check (jsonb_typeof(readings) = 'array' and jsonb_array_length(readings) <= 20),
  saved_at  timestamptz not null default now(),
  primary key (user_id, lesson_id)
);
create index if not exists lab_results_lesson on public.lab_results (lesson_id, saved_at desc);
create index if not exists lab_results_course on public.lab_results (course_id);
alter table public.lab_results enable row level security;

drop policy if exists "lab results read" on public.lab_results;
create policy "lab results read" on public.lab_results for select
  using (user_id = (select auth.uid()) or course_id in (select public.my_staff_course_ids()));

revoke all on public.lab_results from anon;
revoke insert, update, delete on public.lab_results from authenticated;   -- only through save_lab_result()
grant select on public.lab_results to authenticated;
grant all on public.lab_results to service_role;

-- A student saves (or changes) their result for a lecture's lab. The lab and course come from the lecture, never from
-- the caller; the lecture must be open to them.
create or replace function public.save_lab_result(p_lesson uuid, p_note text default '', p_readings jsonb default '[]'::jsonb)
returns public.lab_results
language plpgsql security definer set search_path = public as $$
declare
  l public.lessons;
  r public.lab_results;
  v_note text := trim(coalesce(p_note, ''));
  v_read jsonb;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into l from lessons where id = p_lesson;
  if l.id is null or not public.lesson_open(p_lesson) then raise exception 'This lecture is not open to you'; end if;
  if coalesce(l.lab_id, '') = '' then raise exception 'This lecture has no lab'; end if;
  if public.staff_of_course(l.course_id) then raise exception 'Lab results are saved by students'; end if;
  if length(v_note) > 2000 then raise exception 'Keep the note under 2000 letters'; end if;
  -- readings are short "what: value" pairs; anything else is dropped
  select coalesce(jsonb_agg(jsonb_build_object('label', s.label, 'value', s.value) order by s.n), '[]'::jsonb)
    into v_read
    from (select x.n, left(trim(x.e->>'label'), 80) as label, left(trim(x.e->>'value'), 80) as value
            from jsonb_array_elements(case when jsonb_typeof(p_readings) = 'array' then p_readings else '[]'::jsonb end)
                 with ordinality as x(e, n)
           where jsonb_typeof(x.e) = 'object' and trim(coalesce(x.e->>'label', '')) <> '' and trim(coalesce(x.e->>'value', '')) <> ''
           order by x.n limit 20) s;
  if v_note = '' and jsonb_array_length(v_read) = 0 then raise exception 'Write what you found, or add a reading'; end if;
  insert into lab_results (user_id, lesson_id, course_id, lab_id, note, readings)
  values (auth.uid(), l.id, l.course_id, l.lab_id, v_note, v_read)
  on conflict (user_id, lesson_id) do update set
    course_id = excluded.course_id, lab_id = excluded.lab_id, note = excluded.note, readings = excluded.readings,
    saved_at = now()
  returning * into r;
  return r;
end $$;

-- The results for one lecture, for the people who teach its course. A tutor sees a child's short name, as elsewhere.
create or replace function public.lesson_lab_results(p_lesson uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('user_id', r.user_id, 'name', public.display_name(r.user_id),
                  'note', r.note, 'readings', r.readings, 'saved_at', r.saved_at) order by r.saved_at desc), '[]'::jsonb)
    from (select * from lab_results where lesson_id = p_lesson and course_id in (select public.my_staff_course_ids())
           order by saved_at desc limit 500) r
$$;

revoke execute on function public.save_lab_result(uuid, text, jsonb), public.lesson_lab_results(uuid) from public, anon;
grant execute on function public.save_lab_result(uuid, text, jsonb), public.lesson_lab_results(uuid) to authenticated, service_role;

-- >>> 20270115120000_askolar_my_course_fees.sql
-- The tutor course fees still to pay, for the person asking and for the children linked to their account.
-- One call for the phone app and the family screens, so nobody has to open each course to learn what is owed.
-- It adds nothing anyone could not already see: each row is what course_payment_info gives that person for that course,
-- and only an active place in a published tutor course with a fee that is not met is listed. Safe to run again.
create or replace function public.my_course_fees() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(f.fee order by f.title, f.student), '[]'::jsonb) from (
    select c.title, who.name as student,
           public.course_payment_info(c.id, who.id)
             || jsonb_build_object('course_id', c.id, 'title', c.title, 'student_id', who.id, 'student', who.name, 'mine', who.id = auth.uid()) as fee
    from (
      select auth.uid() as id, '' as name where auth.uid() is not null
      union
      select g.student_id, public.display_name(g.student_id) from public.guardianships g where g.guardian_id = auth.uid() and g.status = 'active'
    ) who
    join public.course_members m on m.user_id = who.id and m.status = 'active'
    join public.courses c on c.id = m.course_id and c.published and c.tutor_id is not null
    join public.course_prices pr on pr.course_id = c.id
    where not public.course_fee_met(c.id, who.id)
  ) f
$$;
revoke execute on function public.my_course_fees() from public, anon;
grant execute on function public.my_course_fees() to authenticated, service_role;

-- >>> 20270116120000_askolar_account_deletion.sql
-- A person can ask for their account to be deleted, see that they asked, and take it back. The Askolar team sees the open requests,
-- removes the account by hand, and marks the request done. Nothing is deleted automatically: how long a school's records have to be kept
-- is not decided yet. Both app stores require that the asking can be done inside the app. Safe to run again.

create table if not exists public.deletion_requests (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid references public.profiles on delete set null,   -- empty once the account is gone: nothing personal stays behind
  note       text not null default '' check (length(note) <= 500),
  status     text not null default 'open' check (status in ('open', 'cancelled', 'done')),
  created_at timestamptz not null default now(),
  closed_at  timestamptz,
  closed_by  uuid references public.profiles on delete set null
);
create unique index if not exists deletion_requests_one_open on public.deletion_requests (user_id) where status = 'open';
create index if not exists deletion_requests_status on public.deletion_requests (status, created_at);
create index if not exists deletion_requests_user on public.deletion_requests (user_id);
create index if not exists deletion_requests_closed_by on public.deletion_requests (closed_by);
-- When the account goes, the note goes with it, also on a request that was still open
create or replace function public.deletion_request_forget() returns trigger language plpgsql set search_path = public as $$
begin
  if new.user_id is null then new.note := ''; end if;
  return new;
end $$;
drop trigger if exists deletion_requests_forget on public.deletion_requests;
create trigger deletion_requests_forget before update of user_id on public.deletion_requests for each row execute function public.deletion_request_forget();
alter table public.deletion_requests enable row level security;
drop policy if exists "deletion requests read" on public.deletion_requests;
create policy "deletion requests read" on public.deletion_requests for select using (user_id = (select auth.uid()) or (select public.is_platform_admin()));
-- no insert, update or delete policy: every change goes through the functions below
revoke all on public.deletion_requests from anon, authenticated;
grant select on public.deletion_requests to authenticated;

insert into public.notification_templates (template, lang, title, body) values
  ('deletion_asked', 'en', 'Account deletion asked', '{name} asked for their account to be deleted.'),
  ('deletion_asked', 'am', 'መለያ እንዲሰረዝ ተጠይቋል', '{name} መለያቸው እንዲሰረዝ ጠይቀዋል።'),
  ('deletion_asked', 'om', 'Herregni akka haqamu gaafatameera', '{name} herregni isaanii akka haqamu gaafataniiru.')
on conflict (template, lang) do update set title = excluded.title, body = excluded.body;

-- Ask. Asking again while a request is open changes nothing. The team is told at most once a day per person.
create or replace function public.request_account_deletion(p_note text default '') returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); r deletion_requests; told boolean; admin record; who text;
begin
  if me is null or not exists (select 1 from profiles where id = me) then raise exception 'Log in first'; end if;
  if length(coalesce(p_note, '')) > 500 then raise exception 'Keep the note under 500 characters'; end if;
  select * into r from deletion_requests where user_id = me and status = 'open';
  if r.id is null then
    told := exists (select 1 from deletion_requests where user_id = me and created_at > now() - interval '1 day');
    insert into deletion_requests (user_id, note) values (me, coalesce(trim(p_note), ''))
      on conflict (user_id) where status = 'open' do nothing returning * into r;
    if r.id is null then select * into r from deletion_requests where user_id = me and status = 'open'; return to_jsonb(r) - 'closed_by'; end if;
    if not told then
      select coalesce(nullif(full_name, ''), username) into who from profiles where id = me;
      for admin in select p.id from profiles p where p.id <> me and (p.role = 'admin'
          or exists (select 1 from memberships m where m.user_id = p.id and m.role = 'platform_admin' and m.status = 'active')) loop
        perform notify_t(admin.id, 'account.deletion', 'deletion_asked', jsonb_build_object('name', who), '#admin');
      end loop;
    end if;
  end if;
  return to_jsonb(r) - 'closed_by';
end $$;

create or replace function public.cancel_account_deletion() returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Log in first'; end if;
  update deletion_requests set status = 'cancelled', note = '', closed_at = now(), closed_by = auth.uid() where user_id = auth.uid() and status = 'open';
end $$;

-- The caller's own open request, or nothing.
create or replace function public.my_deletion_request() returns jsonb
language sql stable security definer set search_path = public as $$
  select to_jsonb(r) - 'closed_by' from deletion_requests r where r.user_id = auth.uid() and r.status = 'open'
$$;

-- The Askolar team: the open requests with who asked.
create or replace function public.deletion_request_list() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_platform_admin() then raise exception 'Only the Askolar team'; end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'created_at', r.created_at, 'note', r.note, 'user_id', r.user_id,
            'username', coalesce(p.username, ''), 'full_name', coalesce(p.full_name, ''), 'role', coalesce(p.role, ''),
            'school', coalesce(s.name, ''), 'child', p.id is not null and public.is_minor(p.id)) order by r.created_at), '[]'::jsonb)
          from deletion_requests r left join profiles p on p.id = r.user_id left join schools s on s.id = p.school_id
          where r.status = 'open');
end $$;

-- The Askolar team marks a request handled (after removing the account), or closes it as not going ahead.
create or replace function public.close_deletion_request(p_id uuid, p_done boolean default true) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_platform_admin() then raise exception 'Only the Askolar team'; end if;
  update deletion_requests set status = case when p_done then 'done' else 'cancelled' end, note = '', closed_at = now(), closed_by = auth.uid()
    where id = p_id and status = 'open';
  if not found then raise exception 'That request is not open any more'; end if;
end $$;

revoke execute on function public.request_account_deletion(text), public.cancel_account_deletion(), public.my_deletion_request(),
  public.deletion_request_list(), public.close_deletion_request(uuid, boolean) from public, anon;
grant execute on function public.request_account_deletion(text), public.cancel_account_deletion(), public.my_deletion_request(),
  public.deletion_request_list(), public.close_deletion_request(uuid, boolean) to authenticated, service_role;

-- >>> 20270116130000_askolar_notice_date.sql
-- A notice is dated with the day it is where the schools are. The default followed the server's clock (UTC), so a notice posted between
-- midnight and three in the morning in Ethiopia was dated the day before, and sat below notices posted earlier. Safe to run again.
alter table public.news alter column date set default ((now() at time zone 'Africa/Addis_Ababa')::date);

-- >>> 20270117120000_askolar_my_data.sql
-- Askolar: "Download my data". One function that returns what Askolar keeps about the signed-in person, as one JSON
-- object with plain section names. Every part is limited to the caller's own rows. Other people's names, words and
-- records are left out, except the link the person already sees (a parent's child, a student's parent, a tutor's
-- public name). Never passwords, sign-in or device keys, join codes, family codes or payment references.
-- Safe to run twice.

create or replace function public.my_data() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me profiles; tg jsonb;
begin
  select * into me from profiles where id = auth.uid();
  if me.id is null then raise exception 'Please log in'; end if;
  -- the Telegram link comes with a later migration, so it is read only where that table exists (its one-time codes never are)
  if to_regclass('public.telegram_links') is not null then
    select jsonb_build_object('linked', l.linked_at, 'chat_number', l.chat_id) into tg from telegram_links l where l.user_id = me.id;
  end if;
  return jsonb_build_object(
    'about_this_file', jsonb_build_object(
      'made_at', now(),
      'what', 'What Askolar keeps about your account. Other people''s names, words and records are left out. Passwords, sign-in keys and codes are never in it.'),

    'profile', jsonb_build_object('username', me.username, 'full_name', me.full_name, 'role', me.role, 'grade', me.grade,
      'age_band', me.age_band, 'language', me.lang, 'independent', me.independent, 'interests', me.interests,
      'account_made', me.created_at, 'signed_up_with', me.via, 'school', (select name from schools where id = me.school_id)),

    'school_and_classes', jsonb_build_object(
      'memberships', coalesce((select jsonb_agg(jsonb_build_object('school', s.name, 'role', m.role, 'status', m.status, 'since', m.created_at) order by m.created_at)
        from memberships m left join schools s on s.id = m.school_id where m.user_id = me.id), '[]'::jsonb),
      'sections', coalesce((select jsonb_agg(jsonb_build_object('section', x.name, 'grade', x.grade, 'since', sm.added_at))
        from section_members sm join school_sections x on x.id = sm.section_id where sm.user_id = me.id), '[]'::jsonb),
      'classes', coalesce((select jsonb_agg(jsonb_build_object('class', c.name, 'your_role', m.role, 'joined', m.joined_at) order by m.joined_at)
        from class_members m join classes c on c.id = m.class_id where m.user_id = me.id), '[]'::jsonb),
      'tutor_course_places', coalesce((select jsonb_agg(jsonb_build_object('course', c.title, 'status', m.status, 'note', m.note, 'since', m.created_at) order by m.created_at)
        from course_members m join courses c on c.id = m.course_id where m.user_id = me.id), '[]'::jsonb),
      'live_classes_you_joined', coalesce((select jsonb_agg(jsonb_build_object('lesson', l.title, 'as', v.role, 'at', v.joined_at) order by v.joined_at)
        from classroom_visits v join lessons l on l.id = v.lesson_id where v.user_id = me.id), '[]'::jsonb)),

    'family', jsonb_build_object(
      'your_children', coalesce((select jsonb_agg(jsonb_build_object('name', case when g.status = 'active' then p.full_name end, 'relation', g.relation, 'status', g.status, 'since', g.created_at) order by g.created_at)
        from guardianships g join profiles p on p.id = g.student_id where g.guardian_id = me.id), '[]'::jsonb),
      'your_parents', coalesce((select jsonb_agg(jsonb_build_object('name', case when g.status = 'active' then p.full_name end, 'relation', g.relation, 'status', g.status, 'since', g.created_at) order by g.created_at)
        from guardianships g join profiles p on p.id = g.guardian_id where g.student_id = me.id), '[]'::jsonb)),

    'hand_ins_and_marks', jsonb_build_object(
      'assignments', coalesce((select jsonb_agg(jsonb_build_object('assignment', a.title, 'course', c.title, 'handed_in', s.submitted_at, 'answer', s.answer, 'photos', s.files,
          'mark', s.grade, 'out_of', a.points, 'feedback', s.feedback, 'marked', s.graded_at, 'auto_score', s.auto_score, 'auto_out_of', s.auto_max, 'steps_done', s.steps_done) order by s.submitted_at)
        from submissions s join assignments a on a.id = s.assignment_id join courses c on c.id = a.course_id where s.user_id = me.id), '[]'::jsonb),
      'gradebook', coalesce((select jsonb_agg(jsonb_build_object('title', a.title, 'class', c.name, 'kind', a.kind, 'score', s.score, 'out_of', a.max_points, 'comment', s.comment, 'due_on', a.due_on, 'updated', s.updated_at) order by s.updated_at)
        from assessment_scores s join assessments a on a.id = s.assessment_id and a.published join classes c on c.id = a.class_id where s.user_id = me.id), '[]'::jsonb),
      'challenges', coalesce((select jsonb_agg(jsonb_build_object('challenge', h.title, 'value', s.value, 'passed', s.passed, 'score', s.score, 'feedback', s.feedback, 'at', s.created_at) order by s.created_at)
        from challenge_submissions s join challenges h on h.id = s.challenge_id where s.user_id = me.id), '[]'::jsonb),
      'report_cards', coalesce((select jsonb_agg(jsonb_build_object('term', t.name, 'school', sc.name, 'homeroom_comment', r.homeroom_comment, 'principal_comment', r.principal_comment, 'published', r.published_at) order by t.starts_on)
        from report_cards r join school_terms t on t.id = r.term_id join schools sc on sc.id = r.school_id where r.user_id = me.id and r.published), '[]'::jsonb)),

    'exam_results', coalesce((select jsonb_agg(jsonb_build_object('exam', e.title, 'started', a.started_at, 'submitted', a.submitted_at, 'score', a.score, 'out_of', a.max_score,
        'percent', a.percent, 'passed', a.passed, 'your_answers', a.answers, 'question_results', a.detail) order by a.submitted_at)
      from attempts a join exams e on e.id = a.exam_id where a.user_id = me.id), '[]'::jsonb),

    'attendance', coalesce((select jsonb_agg(jsonb_build_object('day', a.day, 'status', a.status, 'note', a.note, 'section', x.name) order by a.day)
      from attendance a join school_sections x on x.id = a.section_id where a.user_id = me.id), '[]'::jsonb),

    'competitions', jsonb_build_object(
      'entries', coalesce((select jsonb_agg(jsonb_build_object('competition', c.title, 'team', t.name, 'status', e.status, 'score', e.score, 'out_of', e.max_score, 'feedback', e.feedback,
          'answers', e.answers, 'link', e.link, 'note', e.note, 'started', e.started_at, 'sent', e.submitted_at) order by c.starts_at)
        from competition_entries e join competitions c on c.id = e.competition_id left join competition_teams t on t.id = e.team_id where e.user_id = me.id), '[]'::jsonb),
      'teams_you_lead', coalesce((select jsonb_agg(jsonb_build_object('team', t.name, 'competition', c.title, 'as', case when t.captain_id = me.id then 'captain' else 'coach' end, 'made', t.created_at) order by t.created_at)
        from competition_teams t join competitions c on c.id = t.competition_id where t.captain_id = me.id or t.coach_id = me.id), '[]'::jsonb),
      'practice_and_tries', coalesce((select jsonb_agg(jsonb_build_object('competition', c.title, 'kind', a.kind, 'value', a.value, 'score', a.score, 'at', a.at) order by a.at)
        from competition_attempts a join competitions c on c.id = a.competition_id where a.user_id = me.id), '[]'::jsonb),
      'prizes', coalesce((select jsonb_agg(jsonb_build_object('competition', c.title, 'prize', w.prize_title, 'place', w.place, 'status', w.status, 'handed', w.handed_at, 'at', w.created_at) order by w.created_at)
        from competition_awards w join competitions c on c.id = w.competition_id where w.user_id = me.id), '[]'::jsonb),
      'judging', coalesce((select jsonb_agg(jsonb_build_object('competition', c.title, 'since', j.added_at, 'marks_you_gave',
          (select count(*) from competition_marks k join competition_entries e on e.id = k.entry_id where k.judge_id = me.id and e.competition_id = c.id)) order by j.added_at)
        from competition_judges j join competitions c on c.id = j.competition_id where j.user_id = me.id), '[]'::jsonb)),

    'certificates_and_badges', jsonb_build_object(
      'certificates', coalesce((select jsonb_agg(jsonb_build_object('code', z.code, 'subject', s.name, 'level', z.level, 'title', z.title, 'place', z.place, 'team', z.team, 'issued', z.issued_at) order by z.issued_at)
        from certificates z left join subjects s on s.id = z.subject_id where z.user_id = me.id), '[]'::jsonb),
      'badges', coalesce((select jsonb_agg(jsonb_build_object('name', b.name, 'place', b.place, 'awarded', b.awarded_at) order by b.awarded_at)
        from badges b where b.user_id = me.id), '[]'::jsonb)),

    'labs_and_lessons', jsonb_build_object(
      'labs', coalesce((select jsonb_agg(jsonb_build_object('lab', coalesce(l.title, p.lab_id), 'seconds', p.seconds, 'actions', p.interactions, 'completed', p.completed, 'first', p.first_at, 'last', p.last_at) order by p.first_at)
        from lab_progress p left join labs l on l.id = p.lab_id where p.user_id = me.id), '[]'::jsonb),
      'lessons_finished', coalesce((select jsonb_agg(jsonb_build_object('course', c.title, 'lesson', l.title, 'at', p.completed_at) order by p.completed_at)
        from lesson_progress p join lessons l on l.id = p.lesson_id join courses c on c.id = p.course_id where p.user_id = me.id), '[]'::jsonb),
      'lab_results', coalesce((select jsonb_agg(jsonb_build_object('lab', coalesce(b.title, r.lab_id), 'lesson', l.title, 'note', r.note, 'readings', r.readings, 'saved', r.saved_at) order by r.saved_at)
        from lab_results r join lessons l on l.id = r.lesson_id left join labs b on b.id = r.lab_id where r.user_id = me.id), '[]'::jsonb),
      'lab_reports', coalesce((select jsonb_agg(jsonb_build_object('lab', coalesce(b.title, r.lab_id), 'title', r.title, 'hypothesis', r.hypothesis, 'method', r.method, 'results', r.results,
          'conclusion', r.conclusion, 'shared', r.shared, 'made', r.created_at, 'changed', r.updated_at) order by r.created_at)
        from lab_reports r left join labs b on b.id = r.lab_id where r.user_id = me.id), '[]'::jsonb),
      'private_lecture_notes', coalesce((select jsonb_agg(jsonb_build_object('lesson', l.title, 'note', n.body, 'changed', n.updated_at) order by n.updated_at)
        from lecture_notes n join lessons l on l.id = n.lesson_id where n.user_id = me.id), '[]'::jsonb),
      'lecture_questions', coalesce((select jsonb_agg(jsonb_build_object('lesson', l.title, 'question', q.body, 'answer', q.answer, 'answered', q.answered_at, 'hidden', q.hidden, 'asked', q.created_at) order by q.created_at)
        from lecture_questions q join lessons l on l.id = q.lesson_id where q.author_id = me.id), '[]'::jsonb),
      'questions_you_voted_for', (select count(*) from lecture_question_votes v where v.user_id = me.id)),

    'projects_and_cv', jsonb_build_object(
      'projects', coalesce((select jsonb_agg(jsonb_build_object('kind', j.kind, 'title', j.title, 'notes', j.notes, 'content', j.data, 'public', j.is_public, 'made', j.created_at, 'changed', j.updated_at) order by j.created_at)
        from projects j where j.user_id = me.id), '[]'::jsonb),
      'cv', (select jsonb_build_object('headline', v.headline, 'bio', v.bio, 'photo', v.photo, 'profession', v.profession, 'linkedin', v.linkedin, 'skills', v.skills, 'interests', v.interests,
          'links', v.links, 'public', v.is_public, 'changed', v.updated_at) from cv_profiles v where v.user_id = me.id)),

    'posts_and_messages', jsonb_build_object(
      'class_posts', coalesce((select jsonb_agg(jsonb_build_object('class', c.name, 'kind', p.kind, 'title', p.title, 'text', p.body, 'link', p.link, 'due', p.due_date, 'at', p.created_at) order by p.created_at)
        from class_posts p join classes c on c.id = p.class_id where p.author_id = me.id), '[]'::jsonb),
      'class_comments', coalesce((select jsonb_agg(jsonb_build_object('text', x.body, 'at', x.created_at) order by x.created_at) from post_comments x where x.author_id = me.id), '[]'::jsonb),
      'class_posts_you_liked', (select count(*) from post_likes x where x.user_id = me.id),
      'course_announcements', coalesce((select jsonb_agg(jsonb_build_object('course', c.title, 'title', a.title, 'text', a.body, 'at', a.created_at) order by a.created_at)
        from course_announcements a join courses c on c.id = a.course_id where a.author_id = me.id), '[]'::jsonb),
      'blog_posts', coalesce((select jsonb_agg(jsonb_build_object('title', b.title, 'text', b.body, 'tags', b.tags, 'published', b.published, 'made', b.created_at, 'changed', b.updated_at) order by b.created_at)
        from blog_posts b where b.user_id = me.id), '[]'::jsonb),
      'blog_comments', coalesce((select jsonb_agg(jsonb_build_object('text', x.body, 'at', x.created_at) order by x.created_at) from blog_comments x where x.user_id = me.id), '[]'::jsonb),
      'blog_posts_you_liked', (select count(*) from blog_likes x where x.user_id = me.id),
      'clubs', coalesce((select jsonb_agg(jsonb_build_object('club', k.name, 'your_role', m.role, 'joined', m.joined_at) order by m.joined_at)
        from community_members m join communities k on k.id = m.community_id where m.user_id = me.id), '[]'::jsonb),
      'club_requests', coalesce((select jsonb_agg(jsonb_build_object('club', k.name, 'at', r.created_at) order by r.created_at)
        from community_requests r join communities k on k.id = r.community_id where r.user_id = me.id), '[]'::jsonb),
      'club_posts', coalesce((select jsonb_agg(jsonb_build_object('club', k.name, 'kind', p.kind, 'title', p.title, 'text', p.body, 'hidden', p.hidden, 'at', p.created_at) order by p.created_at)
        from community_posts p join communities k on k.id = p.community_id where p.author_id = me.id), '[]'::jsonb),
      'club_replies', coalesce((select jsonb_agg(jsonb_build_object('club', k.name, 'text', x.body, 'hidden', x.hidden, 'at', x.created_at) order by x.created_at)
        from community_comments x join community_posts p on p.id = x.post_id join communities k on k.id = p.community_id where x.author_id = me.id), '[]'::jsonb),
      'club_posts_you_liked', (select count(*) from community_likes x where x.user_id = me.id),
      'ratings', coalesce((select jsonb_agg(jsonb_build_object('of', r.target_type, 'stars', r.stars, 'comment', r.comment, 'at', r.created_at) order by r.created_at)
        from ratings r where r.user_id = me.id), '[]'::jsonb),
      'reports_you_made', coalesce((select jsonb_agg(jsonb_build_object('about', r.target_type, 'reason', r.reason, 'details', r.details, 'status', r.status, 'answer', r.resolution, 'at', r.created_at, 'closed', r.handled_at) order by r.created_at)
        from reports r where r.reporter_id = me.id), '[]'::jsonb)),

    'tutoring', jsonb_build_object(
      'your_requests', coalesce((select jsonb_agg(jsonb_build_object('tutor', display_name(r.tutor_id), 'learner_name', r.learner_name, 'learner_grade', r.learner_grade, 'subject', r.subject, 'mode', r.mode, 'area', r.area,
          'times', r.times, 'your_message', r.message, 'status', r.status, 'tutor_reply', r.tutor_note, 'parent_said_yes', r.parent_ok, 'asked', r.created_at, 'answered', r.responded_at) order by r.created_at)
        from tutor_requests r where r.requester_id = me.id), '[]'::jsonb),
      'requests_to_you', coalesce((select jsonb_agg(jsonb_build_object('subject', r.subject, 'mode', r.mode, 'status', r.status, 'your_reply', r.tutor_note, 'asked', r.created_at, 'answered', r.responded_at) order by r.created_at)
        from tutor_requests r where r.tutor_id = me.id and (not r.needs_parent or r.parent_ok is true)), '[]'::jsonb),
      'your_answers_as_a_parent', coalesce((select jsonb_agg(jsonb_build_object('you_said_yes', r.parent_ok, 'at', r.parent_answered_at) order by r.parent_answered_at)
        from tutor_requests r where r.parent_id = me.id and r.parent_answered_at is not null), '[]'::jsonb),
      'your_messages', coalesce((select jsonb_agg(jsonb_build_object('text', m.body, 'at', m.created_at) order by m.created_at) from tutor_messages m where m.sender_id = me.id), '[]'::jsonb),
      'sessions', coalesce((select jsonb_agg(jsonb_build_object('your_side', case when r.tutor_id = me.id then 'tutor' else 'family' end, 'subject', r.subject, 'starts', s.starts_at, 'minutes', s.minutes,
          'fee_birr', s.fee_minor / 100.0, 'currency', s.currency, 'status', s.status, 'note', s.note) order by s.starts_at)
        from tutor_sessions s join tutor_requests r on r.id = s.request_id
        where r.requester_id = me.id or (r.tutor_id = me.id and (not r.needs_parent or r.parent_ok is true))), '[]'::jsonb),
      'reviews_you_wrote', coalesce((select jsonb_agg(jsonb_build_object('tutor', display_name(v.tutor_id), 'stars', v.stars, 'comment', v.comment, 'at', v.created_at) order by v.created_at)
        from tutor_reviews v where v.author_id = me.id), '[]'::jsonb),
      'your_tutor_profile', (select to_jsonb(t) - 'user_id' - 'reviewed_by' from tutor_profiles t where t.user_id = me.id)),

    'payments', jsonb_build_object(
      'for_you_or_by_you', coalesce((select jsonb_agg(jsonb_build_object('for', p.course_title, 'amount_birr', p.amount_minor / 100.0, 'currency', p.currency, 'paid_with', p.provider, 'status', p.status,
          'you_paid', p.payer_id = me.id, 'note', p.note, 'said_paid', p.claimed_at, 'confirmed', p.paid_at, 'made', p.created_at) order by p.created_at)
        from payments p where p.payer_id = me.id or p.user_id = me.id), '[]'::jsonb),
      'paid_to_you_as_a_tutor', coalesce((select jsonb_agg(jsonb_build_object('for', p.course_title, 'amount_birr', p.amount_minor / 100.0, 'currency', p.currency, 'status', p.status, 'confirmed', p.paid_at, 'made', p.created_at) order by p.created_at)
        from payments p where p.tutor_id = me.id and p.payer_id <> me.id and p.user_id <> me.id), '[]'::jsonb)),

    'notifications', jsonb_build_object(
      'settings', coalesce((select jsonb_agg(jsonb_build_object('group', n.grp, 'in_app', n.in_app, 'push', n.push) order by n.grp) from notification_prefs n where n.user_id = me.id), '[]'::jsonb),
      'phones_and_browsers_that_get_push', coalesce((select jsonb_agg(jsonb_build_object('platform', d.platform, 'last_seen', d.seen_at) order by d.seen_at) from device_tokens d where d.user_id = me.id), '[]'::jsonb),
      'telegram', tg,
      -- the words only for kinds that are about your own work or account: the others may name another person
      'received', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('kind', n.kind, 'at', n.created_at, 'read', n.read_at,
            'title', case when w.words then n.title end, 'text', case when w.words then n.body end)) order by n.created_at)
        from notifications n cross join lateral (select n.kind in ('assignment.marked', 'challenge.marked', 'account.approved', 'report.closed', 'school.ready', 'competition.judged',
            'competition.certificate', 'competition.advanced', 'lecture.answer', 'classroom.started', 'tutor.approved', 'tutor.rejected', 'tutor.suspended', 'community.joined',
            'handoff.computer', 'payment.claimed', 'payment.paid', 'payment.failed', 'payment.refunded', 'payment.return') or (n.kind = 'report.published' and me.role = 'student') as words) w
        where n.user_id = me.id), '[]'::jsonb)),

    'account_deletion_requests', coalesce((select jsonb_agg(jsonb_build_object('your_reason', d.note, 'status', d.status, 'asked', d.created_at, 'closed', d.closed_at) order by d.created_at)
      from deletion_requests d where d.user_id = me.id), '[]'::jsonb),

    'school_requests', coalesce((select jsonb_agg(jsonb_build_object('school_name', r.school_name, 'city', r.city, 'region', r.region, 'country', r.country, 'students', r.students,
        'contact_name', r.contact_name, 'contact_role', r.contact_role, 'phone', r.phone, 'email', r.email, 'message', r.message, 'status', r.status, 'asked', r.created_at) order by r.created_at)
      from school_requests r where r.user_id = me.id), '[]'::jsonb),

    'ai_tutor_use', coalesce((select jsonb_agg(jsonb_build_object('day', u.day, 'questions', u.count) order by u.day) from ai_usage u where u.user_id = me.id), '[]'::jsonb),

    'things_you_made', jsonb_build_object(
      'courses', coalesce((select jsonb_agg(jsonb_build_object('title', c.title, 'published', c.published, 'made', c.created_at) order by c.created_at) from courses c where c.created_by = me.id or c.tutor_id = me.id), '[]'::jsonb),
      'classes', coalesce((select jsonb_agg(jsonb_build_object('name', c.name, 'archived', c.archived, 'made', c.created_at) order by c.created_at) from classes c where c.owner_id = me.id), '[]'::jsonb),
      'homeroom_sections', coalesce((select jsonb_agg(jsonb_build_object('section', x.name, 'grade', x.grade) order by x.name) from school_sections x where x.homeroom_teacher = me.id), '[]'::jsonb),
      'gradebook_items', coalesce((select jsonb_agg(jsonb_build_object('title', a.title, 'made', a.created_at) order by a.created_at) from assessments a where a.created_by = me.id), '[]'::jsonb),
      'exams', coalesce((select jsonb_agg(jsonb_build_object('title', e.title, 'made', e.created_at) order by e.created_at) from exams e where e.created_by = me.id), '[]'::jsonb),
      'challenges', coalesce((select jsonb_agg(jsonb_build_object('title', h.title, 'made', h.created_at) order by h.created_at) from challenges h where h.created_by = me.id), '[]'::jsonb),
      'competitions', coalesce((select jsonb_agg(jsonb_build_object('title', c.title, 'made', c.created_at) order by c.created_at) from competitions c where c.created_by = me.id), '[]'::jsonb),
      'school_events', coalesce((select jsonb_agg(jsonb_build_object('title', e.title, 'on', e.starts_on) order by e.starts_on) from school_events e where e.created_by = me.id), '[]'::jsonb),
      'school_pages', coalesce((select jsonb_agg(jsonb_build_object('title', p.title, 'made', p.created_at) order by p.created_at) from school_pages p where p.created_by = me.id), '[]'::jsonb),
      'notices', coalesce((select jsonb_agg(jsonb_build_object('title', n.title, 'on', n.date) order by n.date) from news n where n.created_by = me.id), '[]'::jsonb),
      'studio_files', coalesce((select jsonb_agg(jsonb_build_object('title', f.title, 'kind', f.kind, 'bytes', f.size_bytes, 'made', f.created_at) order by f.created_at) from studio_files f where f.owner_id = me.id), '[]'::jsonb),
      'whiteboards_you_saved', coalesce((select jsonb_agg(jsonb_build_object('lesson', l.title, 'saved', b.saved_at) order by b.saved_at) from lesson_boards b join lessons l on l.id = b.lesson_id where b.saved_by = me.id), '[]'::jsonb),
      'library_books', coalesce((select jsonb_agg(jsonb_build_object('title', b.title, 'kind', b.kind, 'status', b.status, 'added', b.created_at) order by b.created_at) from library_books b where b.added_by = me.id), '[]'::jsonb),
      'background_jobs_you_started', coalesce((select jsonb_agg(jsonb_build_object('kind', j.kind, 'status', j.status, 'at', j.created_at) order by j.created_at) from jobs j where j.requested_by = me.id), '[]'::jsonb)),

    'activity_record', coalesce((select jsonb_agg(jsonb_build_object('at', l.at, 'action', l.action, 'on', l.target_type) order by l.at) from audit_log l where l.actor_id = me.id), '[]'::jsonb));
end $$;

revoke execute on function public.my_data() from public, anon;
grant execute on function public.my_data() to authenticated, service_role;

notify pgrst, 'reload schema';

-- >>> 20270117130000_askolar_early_warnings.sql
-- Askolar: early warnings. A teacher sees which of THEIR students need attention (classes they own, and the section
-- they are homeroom teacher of); a school's admins see it for the school (the Askolar team too, as on every other
-- school screen). Nobody else. Each signal is read only from what that person may already open:
--   attendance  under 80% of the days marked in the last 30 (present or late counts, excused does not), from 5 days;
--   missing     2 or more assignments past their due date (within the last 120 days) and not handed in; work that was
--               due before the student's account existed does not count;
--   marks       the last 3 marks average 15 points or more below the (up to 3) before them, last 120 days, from 5 marks
--               (gradebook, marked assignments and the best try of each exam).
-- The website's demo mode mirrors these numbers (assets/js/space/store-schooladmin.js). Safe to run twice.

create or replace function public.early_warnings(p_school uuid default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := auth.uid(); mine uuid; result jsonb;
begin
  if me is null then raise exception 'Please log in'; end if;
  if p_school is null then
    if not is_teacher_role() then raise exception 'Only teachers can see this'; end if;
    mine := my_staff_school();   -- null for an independent teacher, who is not staff of the students' schools
  else
    if not (is_teacher_role() and school_admin_of(p_school)) then raise exception 'Only the school''s admins can see this'; end if;
    mine := p_school;
  end if;

  with kid_ids as (
    select p.id from profiles p where p_school is not null and p.school_id = p_school and p.role = 'student'
    union
    select m.user_id from class_members m join classes c on c.id = m.class_id
      where p_school is null and c.owner_id = me and not c.archived and m.role = 'student'
    union
    select sm.user_id from section_members sm join school_sections x on x.id = sm.section_id join profiles p on p.id = sm.user_id and p.school_id = mine
      where p_school is null and x.homeroom_teacher = me and not x.archived and x.school_id = mine
  ), kids as (
    select p.id, p.full_name, p.grade, p.created_at from kid_ids i join profiles p on p.id = i.id and p.role = 'student'
  ), attend as (
    select a.user_id, count(*) filter (where a.status in ('present', 'late')) as there, count(*) as marked
    from attendance a join school_sections x on x.id = a.section_id and x.school_id = mine
    where a.user_id in (select id from kids) and a.day > current_date - 30 and a.day <= current_date
    group by a.user_id
  ), scope_courses as (
    select c.id from courses c where p_school is not null and c.school_id = p_school
    union
    select t.id from my_staff_course_ids() t(id) where p_school is null
  ), owed as (
    select k.id as user_id, a.title, a.due_date
    from (select distinct d.course_id from assignments d where d.published and d.due_date < current_date and d.due_date >= current_date - 120
            and d.course_id in (select id from scope_courses)) c
    cross join lateral course_students(c.course_id) s(id)
    join kids k on k.id = s.id
    join assignments a on a.course_id = c.course_id and a.published and a.due_date < current_date and a.due_date >= current_date - 120 and a.due_date >= k.created_at::date
    where not exists (select 1 from submissions h where h.assignment_id = a.id and h.user_id = k.id)
  ), missing as (
    select user_id, count(*) as n, to_jsonb((array_agg(title order by due_date desc, title))[1:3]) as titles from owed group by user_id having count(*) >= 2
  ), marks as (
    select s.user_id, 100.0 * s.score / a.max_points as pct, coalesce(a.due_on, s.updated_at::date) as day, s.updated_at as seen, s.assessment_id as k
    from assessment_scores s join assessments a on a.id = s.assessment_id and a.published
    join classes c on c.id = a.class_id and (c.school_id = mine or (p_school is null and c.owner_id = me))
    where s.score is not null and s.user_id in (select id from kids)
    union all
    select s.user_id, 100.0 * s.grade / a.points, coalesce(s.graded_at, s.submitted_at)::date, coalesce(s.graded_at, s.submitted_at), s.id
    from submissions s join assignments a on a.id = s.assignment_id and a.course_id in (select id from scope_courses)
    where s.grade is not null and a.points > 0 and s.user_id in (select id from kids)
    union all
    select b.user_id, b.percent, b.submitted_at::date, b.submitted_at, b.id from (
      select distinct on (t.user_id, t.exam_id) t.user_id, t.percent, t.submitted_at, t.id
      from attempts t where t.user_id in (select id from kids)
      order by t.user_id, t.exam_id, t.percent desc, t.submitted_at) b
  ), ranked as (
    select user_id, pct, row_number() over (partition by user_id order by day desc, seen desc, k desc) as r from marks where day > current_date - 120
  ), trend as (
    select user_id, round(avg(pct) filter (where r <= 3)) as recent, round(avg(pct) filter (where r between 4 and 6)) as earlier
    from ranked group by user_id
    having count(*) >= 5 and round(avg(pct) filter (where r between 4 and 6)) - round(avg(pct) filter (where r <= 3)) >= 15
  ), found as (
    select k.id, k.full_name, k.grade,
      (select x.name from section_members sm join school_sections x on x.id = sm.section_id and x.school_id = mine and not x.archived where sm.user_id = k.id limit 1) as section,
      case when t.marked >= 5 and round(100.0 * t.there / t.marked) < 80
        then jsonb_build_object('percent', round(100.0 * t.there / t.marked), 'there', t.there, 'marked', t.marked) end as attendance,
      case when m.n is not null then jsonb_build_object('count', m.n, 'titles', m.titles) end as missing,
      case when f.user_id is not null then jsonb_build_object('recent', f.recent, 'before', f.earlier) end as marks
    from kids k left join attend t on t.user_id = k.id left join missing m on m.user_id = k.id left join trend f on f.user_id = k.id
  )
  select jsonb_build_object('checked', (select count(*) from kids), 'students', coalesce(jsonb_agg(
      jsonb_build_object('user_id', z.id, 'full_name', z.full_name, 'grade', z.grade, 'section', z.section, 'attendance', z.attendance, 'missing', z.missing, 'marks', z.marks)
      order by (z.attendance is not null)::int + (z.missing is not null)::int + (z.marks is not null)::int desc, z.full_name), '[]'::jsonb))
  into result
  from found z where z.attendance is not null or z.missing is not null or z.marks is not null;
  return result;
end $$;

revoke execute on function public.early_warnings(uuid) from public, anon;
grant execute on function public.early_warnings(uuid) to authenticated, service_role;

notify pgrst, 'reload schema';

-- >>> 20270117140000_askolar_reserved_school_names.sql
-- No school may take an address that Askolar itself needs: askolar.com/<name>, and <name>.<domain> once school subdomains are on.
-- The same list is in packages/contracts/rules.json; tools/gen-db-contract.py --check fails if they differ.
-- Schools that already exist keep their address: only a new school or a changed address is checked. Safe to run again.
create or replace function public.reserved_school_names() returns text[]
language sql immutable set search_path = public as $$
  select array['www', 'app', 'api', 'admin', 'mail', 'email', 'smtp', 'imap', 'pop', 'ftp', 'cdn', 'static', 'assets', 'img', 'images', 'media', 'files', 'content', 'share', 'docs', 'help', 'support', 'blog', 'news', 'status', 'staging', 'test', 'tests', 'dev', 'demo', 'askolar', 'login', 'signin', 'signup', 'join', 'account', 'accounts', 'auth', 'root', 'system', 'secure', 'pay', 'payments', 'billing', 'team', 'school', 'schools', 'mobile', 'web', 'ns1', 'ns2', 'home', 'library', 'tutors', 'compete', 'learn', 'labs', 'explore', 'privacy', 'terms']::text[]
$$;

create or replace function public.guard_school_name() returns trigger
language plpgsql set search_path = public as $$
begin
  if (tg_op = 'INSERT' or new.slug is distinct from old.slug) and new.slug = any(public.reserved_school_names()) then
    raise exception 'That address is kept for Askolar itself. Choose another.';
  end if;
  return new;
end $$;

drop trigger if exists schools_reserved_name on public.schools;
create trigger schools_reserved_name before insert or update of slug on public.schools
  for each row execute function public.guard_school_name();

revoke execute on function public.reserved_school_names(), public.guard_school_name() from public, anon;
grant execute on function public.reserved_school_names(), public.guard_school_name() to authenticated, service_role;
notify pgrst, 'reload schema';

-- >>> 20270117150000_askolar_telegram.sql
-- Notices on Telegram, switched off until the owner turns it on (backend/supabase/functions/telegram/README.md).
-- A person links their own chat with a one-time code, and can unlink it. Messages follow their "On this phone" choices.
-- Safe to run again.
insert into public.app_settings (key, value) values ('telegram_enabled', 'false'::jsonb) on conflict (key) do nothing;
insert into public.app_settings (key, value) values ('telegram_bot', '""'::jsonb) on conflict (key) do nothing;   -- the bot's name, without @

create table if not exists public.telegram_links (
  user_id   uuid primary key references public.profiles on delete cascade,
  chat_id   bigint not null unique,
  linked_at timestamptz not null default now()
);
alter table public.telegram_links enable row level security;
drop policy if exists "telegram own link" on public.telegram_links;
create policy "telegram own link" on public.telegram_links for select to authenticated using (user_id = (select auth.uid()));
revoke all on public.telegram_links from anon, authenticated;
grant select on public.telegram_links to authenticated;

create table if not exists public.telegram_codes (
  code       text primary key,
  user_id    uuid not null references public.profiles on delete cascade,
  expires_at timestamptz not null
);
create index if not exists telegram_codes_user on public.telegram_codes (user_id);
alter table public.telegram_codes enable row level security;   -- no policy: only the functions below and the service role
revoke all on public.telegram_codes from anon, authenticated;

create table if not exists public.telegram_outbox (
  id              bigint generated always as identity primary key,
  notification_id uuid not null references public.notifications on delete cascade,
  user_id         uuid not null,
  status          text not null default 'pending' check (status in ('pending', 'sent', 'failed', 'skipped')),
  attempts        int not null default 0,
  error           text,
  created_at      timestamptz not null default now(),
  sent_at         timestamptz
);
create index if not exists telegram_outbox_pending on public.telegram_outbox (created_at) where status = 'pending';
create index if not exists telegram_outbox_notification on public.telegram_outbox (notification_id);
alter table public.telegram_outbox enable row level security;   -- no policy: only the service role
revoke all on public.telegram_outbox from anon, authenticated;

create or replace function public.enqueue_telegram() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if coalesce((select value = 'true'::jsonb from app_settings where key = 'telegram_enabled'), false) is not true then return new; end if;
  if not exists (select 1 from telegram_links where user_id = new.user_id) then return new; end if;
  if exists (select 1 from notification_prefs where user_id = new.user_id and grp = public.notification_group(new.kind) and not push) then return new; end if;
  insert into telegram_outbox (notification_id, user_id) values (new.id, new.user_id);
  return new;
end $$;
drop trigger if exists notifications_telegram on public.notifications;
create trigger notifications_telegram after insert on public.notifications for each row execute function public.enqueue_telegram();

-- What the settings screen shows: whether Telegram is on for the site, whether this person has linked a chat, and the bot's name
create or replace function public.telegram_status() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'on', coalesce((select value = 'true'::jsonb from app_settings where key = 'telegram_enabled'), false)
          and coalesce((select value #>> '{}' from app_settings where key = 'telegram_bot'), '') <> '',
    'linked', exists (select 1 from telegram_links where user_id = auth.uid()),
    'bot', coalesce((select value #>> '{}' from app_settings where key = 'telegram_bot'), ''))
$$;

-- A code to open the bot with (t.me/<bot>?start=<code>). One at a time, good for ten minutes.
create or replace function public.telegram_link_code() returns text
language plpgsql security definer set search_path = public as $$
declare c text;
begin
  if auth.uid() is null then raise exception 'Please log in first'; end if;
  if not coalesce((telegram_status()->>'on')::boolean, false) then raise exception 'Telegram is not switched on yet'; end if;
  c := replace(gen_random_uuid()::text, '-', '');
  delete from telegram_codes where user_id = auth.uid() or expires_at < now();
  insert into telegram_codes (code, user_id, expires_at) values (c, auth.uid(), now() + interval '10 minutes');
  return c;
end $$;

create or replace function public.unlink_telegram() returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Please log in first'; end if;
  delete from telegram_links where user_id = auth.uid();
  delete from telegram_codes where user_id = auth.uid();
end $$;

-- For the bot only (service role): what happens when someone presses Start with a code, or sends /stop
create or replace function public.telegram_link_chat(p_code text, p_chat bigint) returns text
language plpgsql security definer set search_path = public as $$
declare u uuid; l text;
begin
  select user_id into u from telegram_codes where code = p_code and expires_at > now();
  if u is null then return null; end if;
  delete from telegram_codes where user_id = u;
  delete from telegram_links where chat_id = p_chat or user_id = u;
  insert into telegram_links (user_id, chat_id) values (u, p_chat);
  select coalesce(lang, 'en') into l from profiles where id = u;
  return l;   -- the person's language, for the reply
end $$;

create or replace function public.telegram_unlink_chat(p_chat bigint) returns boolean
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  delete from telegram_links where chat_id = p_chat;
  get diagnostics n = row_count;
  return n > 0;
end $$;

revoke execute on function public.enqueue_telegram() from public, anon, authenticated;
revoke execute on function public.telegram_status(), public.telegram_link_code(), public.unlink_telegram() from public, anon;
grant execute on function public.telegram_status(), public.telegram_link_code(), public.unlink_telegram() to authenticated;
revoke execute on function public.telegram_link_chat(text, bigint), public.telegram_unlink_chat(bigint) from public, anon, authenticated;
grant execute on function public.telegram_link_chat(text, bigint), public.telegram_unlink_chat(bigint) to service_role;

notify pgrst, 'reload schema';

-- >>> 20270118120000_askolar_notice_reads.sql
-- Askolar 3.4 (Parents): a school can see how many of its students and families have read a notice. Safe to run again.
-- Rules: a read mark says only that this account opened the notices screen. A person can see their own marks and nobody
-- else's; the school's staff get numbers, never names. Only a student of the school, or an active grown-up parent or guardian
-- of one, can be counted. Marks are written through mark_notices_read(), never straight into the table.

create table if not exists public.notice_reads (
  news_id uuid not null references public.news on delete cascade,
  user_id uuid not null references public.profiles on delete cascade,
  read_at timestamptz not null default now(),
  primary key (news_id, user_id)
);
create index if not exists notice_reads_user_idx on public.notice_reads (user_id);
alter table public.notice_reads enable row level security;
drop policy if exists "notice reads own" on public.notice_reads;
create policy "notice reads own" on public.notice_reads for select using (user_id = (select auth.uid()));
revoke insert, update, delete, truncate on public.notice_reads from anon, authenticated;
grant select on public.notice_reads to authenticated;

create or replace function public.mark_notices_read(p_ids uuid[]) returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if auth.uid() is null then raise exception 'Log in first' using errcode = '42501'; end if;
  insert into notice_reads (news_id, user_id)
  select w.id, auth.uid() from news w
  where w.id = any (p_ids[1:50]) and w.school_id is not null and (
    exists (select 1 from profiles p where p.id = auth.uid() and p.school_id = w.school_id and p.role = 'student')
    or (not public.is_minor(auth.uid()) and exists (
      select 1 from guardianships g join profiles s on s.id = g.student_id
      where g.guardian_id = auth.uid() and g.status = 'active' and s.school_id = w.school_id and s.role = 'student')))
  on conflict do nothing;
  get diagnostics n = row_count;
  return n;
end $$;
revoke execute on function public.mark_notices_read(uuid[]) from public, anon;
grant execute on function public.mark_notices_read(uuid[]) to authenticated;

-- For the school's staff: for each of the newest notices, how many students have read it, and for how many students at least
-- one linked parent has. Anyone else gets an empty list.
create or replace function public.notice_read_counts(p_school uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  with pupils as (
    select p.id from profiles p where p.school_id = p_school and p.role = 'student' and public.staff_in(p_school)
  ), families as (
    select g.student_id, g.guardian_id from guardianships g join pupils k on k.id = g.student_id
    where g.status = 'active' and not public.is_minor(g.guardian_id)
  ), newest as (
    select n.id, n.date, n.created_at from news n where n.school_id = p_school and public.staff_in(p_school)
    order by n.date desc, n.created_at desc limit 50
  )
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', n.id,
    'students', (select count(*) from pupils),
    'students_read', (select count(*) from notice_reads r join pupils k on k.id = r.user_id where r.news_id = n.id),
    'families', (select count(distinct student_id) from families),
    'families_read', (select count(distinct f.student_id) from families f join notice_reads r on r.user_id = f.guardian_id and r.news_id = n.id)
  ) order by n.date desc, n.created_at desc), '[]'::jsonb)
  from newest n
$$;
revoke execute on function public.notice_read_counts(uuid) from public, anon;
grant execute on function public.notice_read_counts(uuid) to authenticated;

-- "Download my data" also lists the notices a person opened. The function is as in 20270117120000, with that one section added.
create or replace function public.my_data() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me profiles; tg jsonb;
begin
  select * into me from profiles where id = auth.uid();
  if me.id is null then raise exception 'Please log in'; end if;
  -- the Telegram link comes with a later migration, so it is read only where that table exists (its one-time codes never are)
  if to_regclass('public.telegram_links') is not null then
    select jsonb_build_object('linked', l.linked_at, 'chat_number', l.chat_id) into tg from telegram_links l where l.user_id = me.id;
  end if;
  return jsonb_build_object(
    'about_this_file', jsonb_build_object(
      'made_at', now(),
      'what', 'What Askolar keeps about your account. Other people''s names, words and records are left out. Passwords, sign-in keys and codes are never in it.'),

    'profile', jsonb_build_object('username', me.username, 'full_name', me.full_name, 'role', me.role, 'grade', me.grade,
      'age_band', me.age_band, 'language', me.lang, 'independent', me.independent, 'interests', me.interests,
      'account_made', me.created_at, 'signed_up_with', me.via, 'school', (select name from schools where id = me.school_id)),

    'school_and_classes', jsonb_build_object(
      'memberships', coalesce((select jsonb_agg(jsonb_build_object('school', s.name, 'role', m.role, 'status', m.status, 'since', m.created_at) order by m.created_at)
        from memberships m left join schools s on s.id = m.school_id where m.user_id = me.id), '[]'::jsonb),
      'sections', coalesce((select jsonb_agg(jsonb_build_object('section', x.name, 'grade', x.grade, 'since', sm.added_at))
        from section_members sm join school_sections x on x.id = sm.section_id where sm.user_id = me.id), '[]'::jsonb),
      'classes', coalesce((select jsonb_agg(jsonb_build_object('class', c.name, 'your_role', m.role, 'joined', m.joined_at) order by m.joined_at)
        from class_members m join classes c on c.id = m.class_id where m.user_id = me.id), '[]'::jsonb),
      'tutor_course_places', coalesce((select jsonb_agg(jsonb_build_object('course', c.title, 'status', m.status, 'note', m.note, 'since', m.created_at) order by m.created_at)
        from course_members m join courses c on c.id = m.course_id where m.user_id = me.id), '[]'::jsonb),
      'live_classes_you_joined', coalesce((select jsonb_agg(jsonb_build_object('lesson', l.title, 'as', v.role, 'at', v.joined_at) order by v.joined_at)
        from classroom_visits v join lessons l on l.id = v.lesson_id where v.user_id = me.id), '[]'::jsonb)),

    'family', jsonb_build_object(
      'your_children', coalesce((select jsonb_agg(jsonb_build_object('name', case when g.status = 'active' then p.full_name end, 'relation', g.relation, 'status', g.status, 'since', g.created_at) order by g.created_at)
        from guardianships g join profiles p on p.id = g.student_id where g.guardian_id = me.id), '[]'::jsonb),
      'your_parents', coalesce((select jsonb_agg(jsonb_build_object('name', case when g.status = 'active' then p.full_name end, 'relation', g.relation, 'status', g.status, 'since', g.created_at) order by g.created_at)
        from guardianships g join profiles p on p.id = g.guardian_id where g.student_id = me.id), '[]'::jsonb)),

    'hand_ins_and_marks', jsonb_build_object(
      'assignments', coalesce((select jsonb_agg(jsonb_build_object('assignment', a.title, 'course', c.title, 'handed_in', s.submitted_at, 'answer', s.answer, 'photos', s.files,
          'mark', s.grade, 'out_of', a.points, 'feedback', s.feedback, 'marked', s.graded_at, 'auto_score', s.auto_score, 'auto_out_of', s.auto_max, 'steps_done', s.steps_done) order by s.submitted_at)
        from submissions s join assignments a on a.id = s.assignment_id join courses c on c.id = a.course_id where s.user_id = me.id), '[]'::jsonb),
      'gradebook', coalesce((select jsonb_agg(jsonb_build_object('title', a.title, 'class', c.name, 'kind', a.kind, 'score', s.score, 'out_of', a.max_points, 'comment', s.comment, 'due_on', a.due_on, 'updated', s.updated_at) order by s.updated_at)
        from assessment_scores s join assessments a on a.id = s.assessment_id and a.published join classes c on c.id = a.class_id where s.user_id = me.id), '[]'::jsonb),
      'challenges', coalesce((select jsonb_agg(jsonb_build_object('challenge', h.title, 'value', s.value, 'passed', s.passed, 'score', s.score, 'feedback', s.feedback, 'at', s.created_at) order by s.created_at)
        from challenge_submissions s join challenges h on h.id = s.challenge_id where s.user_id = me.id), '[]'::jsonb),
      'report_cards', coalesce((select jsonb_agg(jsonb_build_object('term', t.name, 'school', sc.name, 'homeroom_comment', r.homeroom_comment, 'principal_comment', r.principal_comment, 'published', r.published_at) order by t.starts_on)
        from report_cards r join school_terms t on t.id = r.term_id join schools sc on sc.id = r.school_id where r.user_id = me.id and r.published), '[]'::jsonb)),

    'exam_results', coalesce((select jsonb_agg(jsonb_build_object('exam', e.title, 'started', a.started_at, 'submitted', a.submitted_at, 'score', a.score, 'out_of', a.max_score,
        'percent', a.percent, 'passed', a.passed, 'your_answers', a.answers, 'question_results', a.detail) order by a.submitted_at)
      from attempts a join exams e on e.id = a.exam_id where a.user_id = me.id), '[]'::jsonb),

    'attendance', coalesce((select jsonb_agg(jsonb_build_object('day', a.day, 'status', a.status, 'note', a.note, 'section', x.name) order by a.day)
      from attendance a join school_sections x on x.id = a.section_id where a.user_id = me.id), '[]'::jsonb),

    'competitions', jsonb_build_object(
      'entries', coalesce((select jsonb_agg(jsonb_build_object('competition', c.title, 'team', t.name, 'status', e.status, 'score', e.score, 'out_of', e.max_score, 'feedback', e.feedback,
          'answers', e.answers, 'link', e.link, 'note', e.note, 'started', e.started_at, 'sent', e.submitted_at) order by c.starts_at)
        from competition_entries e join competitions c on c.id = e.competition_id left join competition_teams t on t.id = e.team_id where e.user_id = me.id), '[]'::jsonb),
      'teams_you_lead', coalesce((select jsonb_agg(jsonb_build_object('team', t.name, 'competition', c.title, 'as', case when t.captain_id = me.id then 'captain' else 'coach' end, 'made', t.created_at) order by t.created_at)
        from competition_teams t join competitions c on c.id = t.competition_id where t.captain_id = me.id or t.coach_id = me.id), '[]'::jsonb),
      'practice_and_tries', coalesce((select jsonb_agg(jsonb_build_object('competition', c.title, 'kind', a.kind, 'value', a.value, 'score', a.score, 'at', a.at) order by a.at)
        from competition_attempts a join competitions c on c.id = a.competition_id where a.user_id = me.id), '[]'::jsonb),
      'prizes', coalesce((select jsonb_agg(jsonb_build_object('competition', c.title, 'prize', w.prize_title, 'place', w.place, 'status', w.status, 'handed', w.handed_at, 'at', w.created_at) order by w.created_at)
        from competition_awards w join competitions c on c.id = w.competition_id where w.user_id = me.id), '[]'::jsonb),
      'judging', coalesce((select jsonb_agg(jsonb_build_object('competition', c.title, 'since', j.added_at, 'marks_you_gave',
          (select count(*) from competition_marks k join competition_entries e on e.id = k.entry_id where k.judge_id = me.id and e.competition_id = c.id)) order by j.added_at)
        from competition_judges j join competitions c on c.id = j.competition_id where j.user_id = me.id), '[]'::jsonb)),

    'certificates_and_badges', jsonb_build_object(
      'certificates', coalesce((select jsonb_agg(jsonb_build_object('code', z.code, 'subject', s.name, 'level', z.level, 'title', z.title, 'place', z.place, 'team', z.team, 'issued', z.issued_at) order by z.issued_at)
        from certificates z left join subjects s on s.id = z.subject_id where z.user_id = me.id), '[]'::jsonb),
      'badges', coalesce((select jsonb_agg(jsonb_build_object('name', b.name, 'place', b.place, 'awarded', b.awarded_at) order by b.awarded_at)
        from badges b where b.user_id = me.id), '[]'::jsonb)),

    'labs_and_lessons', jsonb_build_object(
      'labs', coalesce((select jsonb_agg(jsonb_build_object('lab', coalesce(l.title, p.lab_id), 'seconds', p.seconds, 'actions', p.interactions, 'completed', p.completed, 'first', p.first_at, 'last', p.last_at) order by p.first_at)
        from lab_progress p left join labs l on l.id = p.lab_id where p.user_id = me.id), '[]'::jsonb),
      'lessons_finished', coalesce((select jsonb_agg(jsonb_build_object('course', c.title, 'lesson', l.title, 'at', p.completed_at) order by p.completed_at)
        from lesson_progress p join lessons l on l.id = p.lesson_id join courses c on c.id = p.course_id where p.user_id = me.id), '[]'::jsonb),
      'lab_results', coalesce((select jsonb_agg(jsonb_build_object('lab', coalesce(b.title, r.lab_id), 'lesson', l.title, 'note', r.note, 'readings', r.readings, 'saved', r.saved_at) order by r.saved_at)
        from lab_results r join lessons l on l.id = r.lesson_id left join labs b on b.id = r.lab_id where r.user_id = me.id), '[]'::jsonb),
      'lab_reports', coalesce((select jsonb_agg(jsonb_build_object('lab', coalesce(b.title, r.lab_id), 'title', r.title, 'hypothesis', r.hypothesis, 'method', r.method, 'results', r.results,
          'conclusion', r.conclusion, 'shared', r.shared, 'made', r.created_at, 'changed', r.updated_at) order by r.created_at)
        from lab_reports r left join labs b on b.id = r.lab_id where r.user_id = me.id), '[]'::jsonb),
      'private_lecture_notes', coalesce((select jsonb_agg(jsonb_build_object('lesson', l.title, 'note', n.body, 'changed', n.updated_at) order by n.updated_at)
        from lecture_notes n join lessons l on l.id = n.lesson_id where n.user_id = me.id), '[]'::jsonb),
      'lecture_questions', coalesce((select jsonb_agg(jsonb_build_object('lesson', l.title, 'question', q.body, 'answer', q.answer, 'answered', q.answered_at, 'hidden', q.hidden, 'asked', q.created_at) order by q.created_at)
        from lecture_questions q join lessons l on l.id = q.lesson_id where q.author_id = me.id), '[]'::jsonb),
      'questions_you_voted_for', (select count(*) from lecture_question_votes v where v.user_id = me.id)),

    'projects_and_cv', jsonb_build_object(
      'projects', coalesce((select jsonb_agg(jsonb_build_object('kind', j.kind, 'title', j.title, 'notes', j.notes, 'content', j.data, 'public', j.is_public, 'made', j.created_at, 'changed', j.updated_at) order by j.created_at)
        from projects j where j.user_id = me.id), '[]'::jsonb),
      'cv', (select jsonb_build_object('headline', v.headline, 'bio', v.bio, 'photo', v.photo, 'profession', v.profession, 'linkedin', v.linkedin, 'skills', v.skills, 'interests', v.interests,
          'links', v.links, 'public', v.is_public, 'changed', v.updated_at) from cv_profiles v where v.user_id = me.id)),

    'posts_and_messages', jsonb_build_object(
      'class_posts', coalesce((select jsonb_agg(jsonb_build_object('class', c.name, 'kind', p.kind, 'title', p.title, 'text', p.body, 'link', p.link, 'due', p.due_date, 'at', p.created_at) order by p.created_at)
        from class_posts p join classes c on c.id = p.class_id where p.author_id = me.id), '[]'::jsonb),
      'class_comments', coalesce((select jsonb_agg(jsonb_build_object('text', x.body, 'at', x.created_at) order by x.created_at) from post_comments x where x.author_id = me.id), '[]'::jsonb),
      'class_posts_you_liked', (select count(*) from post_likes x where x.user_id = me.id),
      'course_announcements', coalesce((select jsonb_agg(jsonb_build_object('course', c.title, 'title', a.title, 'text', a.body, 'at', a.created_at) order by a.created_at)
        from course_announcements a join courses c on c.id = a.course_id where a.author_id = me.id), '[]'::jsonb),
      'blog_posts', coalesce((select jsonb_agg(jsonb_build_object('title', b.title, 'text', b.body, 'tags', b.tags, 'published', b.published, 'made', b.created_at, 'changed', b.updated_at) order by b.created_at)
        from blog_posts b where b.user_id = me.id), '[]'::jsonb),
      'blog_comments', coalesce((select jsonb_agg(jsonb_build_object('text', x.body, 'at', x.created_at) order by x.created_at) from blog_comments x where x.user_id = me.id), '[]'::jsonb),
      'blog_posts_you_liked', (select count(*) from blog_likes x where x.user_id = me.id),
      'clubs', coalesce((select jsonb_agg(jsonb_build_object('club', k.name, 'your_role', m.role, 'joined', m.joined_at) order by m.joined_at)
        from community_members m join communities k on k.id = m.community_id where m.user_id = me.id), '[]'::jsonb),
      'club_requests', coalesce((select jsonb_agg(jsonb_build_object('club', k.name, 'at', r.created_at) order by r.created_at)
        from community_requests r join communities k on k.id = r.community_id where r.user_id = me.id), '[]'::jsonb),
      'club_posts', coalesce((select jsonb_agg(jsonb_build_object('club', k.name, 'kind', p.kind, 'title', p.title, 'text', p.body, 'hidden', p.hidden, 'at', p.created_at) order by p.created_at)
        from community_posts p join communities k on k.id = p.community_id where p.author_id = me.id), '[]'::jsonb),
      'club_replies', coalesce((select jsonb_agg(jsonb_build_object('club', k.name, 'text', x.body, 'hidden', x.hidden, 'at', x.created_at) order by x.created_at)
        from community_comments x join community_posts p on p.id = x.post_id join communities k on k.id = p.community_id where x.author_id = me.id), '[]'::jsonb),
      'club_posts_you_liked', (select count(*) from community_likes x where x.user_id = me.id),
      'ratings', coalesce((select jsonb_agg(jsonb_build_object('of', r.target_type, 'stars', r.stars, 'comment', r.comment, 'at', r.created_at) order by r.created_at)
        from ratings r where r.user_id = me.id), '[]'::jsonb),
      'reports_you_made', coalesce((select jsonb_agg(jsonb_build_object('about', r.target_type, 'reason', r.reason, 'details', r.details, 'status', r.status, 'answer', r.resolution, 'at', r.created_at, 'closed', r.handled_at) order by r.created_at)
        from reports r where r.reporter_id = me.id), '[]'::jsonb)),

    'tutoring', jsonb_build_object(
      'your_requests', coalesce((select jsonb_agg(jsonb_build_object('tutor', display_name(r.tutor_id), 'learner_name', r.learner_name, 'learner_grade', r.learner_grade, 'subject', r.subject, 'mode', r.mode, 'area', r.area,
          'times', r.times, 'your_message', r.message, 'status', r.status, 'tutor_reply', r.tutor_note, 'parent_said_yes', r.parent_ok, 'asked', r.created_at, 'answered', r.responded_at) order by r.created_at)
        from tutor_requests r where r.requester_id = me.id), '[]'::jsonb),
      'requests_to_you', coalesce((select jsonb_agg(jsonb_build_object('subject', r.subject, 'mode', r.mode, 'status', r.status, 'your_reply', r.tutor_note, 'asked', r.created_at, 'answered', r.responded_at) order by r.created_at)
        from tutor_requests r where r.tutor_id = me.id and (not r.needs_parent or r.parent_ok is true)), '[]'::jsonb),
      'your_answers_as_a_parent', coalesce((select jsonb_agg(jsonb_build_object('you_said_yes', r.parent_ok, 'at', r.parent_answered_at) order by r.parent_answered_at)
        from tutor_requests r where r.parent_id = me.id and r.parent_answered_at is not null), '[]'::jsonb),
      'your_messages', coalesce((select jsonb_agg(jsonb_build_object('text', m.body, 'at', m.created_at) order by m.created_at) from tutor_messages m where m.sender_id = me.id), '[]'::jsonb),
      'sessions', coalesce((select jsonb_agg(jsonb_build_object('your_side', case when r.tutor_id = me.id then 'tutor' else 'family' end, 'subject', r.subject, 'starts', s.starts_at, 'minutes', s.minutes,
          'fee_birr', s.fee_minor / 100.0, 'currency', s.currency, 'status', s.status, 'note', s.note) order by s.starts_at)
        from tutor_sessions s join tutor_requests r on r.id = s.request_id
        where r.requester_id = me.id or (r.tutor_id = me.id and (not r.needs_parent or r.parent_ok is true))), '[]'::jsonb),
      'reviews_you_wrote', coalesce((select jsonb_agg(jsonb_build_object('tutor', display_name(v.tutor_id), 'stars', v.stars, 'comment', v.comment, 'at', v.created_at) order by v.created_at)
        from tutor_reviews v where v.author_id = me.id), '[]'::jsonb),
      'your_tutor_profile', (select to_jsonb(t) - 'user_id' - 'reviewed_by' from tutor_profiles t where t.user_id = me.id)),

    'payments', jsonb_build_object(
      'for_you_or_by_you', coalesce((select jsonb_agg(jsonb_build_object('for', p.course_title, 'amount_birr', p.amount_minor / 100.0, 'currency', p.currency, 'paid_with', p.provider, 'status', p.status,
          'you_paid', p.payer_id = me.id, 'note', p.note, 'said_paid', p.claimed_at, 'confirmed', p.paid_at, 'made', p.created_at) order by p.created_at)
        from payments p where p.payer_id = me.id or p.user_id = me.id), '[]'::jsonb),
      'paid_to_you_as_a_tutor', coalesce((select jsonb_agg(jsonb_build_object('for', p.course_title, 'amount_birr', p.amount_minor / 100.0, 'currency', p.currency, 'status', p.status, 'confirmed', p.paid_at, 'made', p.created_at) order by p.created_at)
        from payments p where p.tutor_id = me.id and p.payer_id <> me.id and p.user_id <> me.id), '[]'::jsonb)),

    'notifications', jsonb_build_object(
      'settings', coalesce((select jsonb_agg(jsonb_build_object('group', n.grp, 'in_app', n.in_app, 'push', n.push) order by n.grp) from notification_prefs n where n.user_id = me.id), '[]'::jsonb),
      'phones_and_browsers_that_get_push', coalesce((select jsonb_agg(jsonb_build_object('platform', d.platform, 'last_seen', d.seen_at) order by d.seen_at) from device_tokens d where d.user_id = me.id), '[]'::jsonb),
      'telegram', tg,
      'school_notices_opened', coalesce((select jsonb_agg(jsonb_build_object('notice', w.title, 'at', x.read_at) order by x.read_at)
        from notice_reads x join news w on w.id = x.news_id where x.user_id = me.id), '[]'::jsonb),
      -- the words only for kinds that are about your own work or account: the others may name another person
      'received', coalesce((select jsonb_agg(jsonb_strip_nulls(jsonb_build_object('kind', n.kind, 'at', n.created_at, 'read', n.read_at,
            'title', case when w.words then n.title end, 'text', case when w.words then n.body end)) order by n.created_at)
        from notifications n cross join lateral (select n.kind in ('assignment.marked', 'challenge.marked', 'account.approved', 'report.closed', 'school.ready', 'competition.judged',
            'competition.certificate', 'competition.advanced', 'lecture.answer', 'classroom.started', 'tutor.approved', 'tutor.rejected', 'tutor.suspended', 'community.joined',
            'handoff.computer', 'payment.claimed', 'payment.paid', 'payment.failed', 'payment.refunded', 'payment.return') or (n.kind = 'report.published' and me.role = 'student') as words) w
        where n.user_id = me.id), '[]'::jsonb)),

    'account_deletion_requests', coalesce((select jsonb_agg(jsonb_build_object('your_reason', d.note, 'status', d.status, 'asked', d.created_at, 'closed', d.closed_at) order by d.created_at)
      from deletion_requests d where d.user_id = me.id), '[]'::jsonb),

    'school_requests', coalesce((select jsonb_agg(jsonb_build_object('school_name', r.school_name, 'city', r.city, 'region', r.region, 'country', r.country, 'students', r.students,
        'contact_name', r.contact_name, 'contact_role', r.contact_role, 'phone', r.phone, 'email', r.email, 'message', r.message, 'status', r.status, 'asked', r.created_at) order by r.created_at)
      from school_requests r where r.user_id = me.id), '[]'::jsonb),

    'ai_tutor_use', coalesce((select jsonb_agg(jsonb_build_object('day', u.day, 'questions', u.count) order by u.day) from ai_usage u where u.user_id = me.id), '[]'::jsonb),

    'things_you_made', jsonb_build_object(
      'courses', coalesce((select jsonb_agg(jsonb_build_object('title', c.title, 'published', c.published, 'made', c.created_at) order by c.created_at) from courses c where c.created_by = me.id or c.tutor_id = me.id), '[]'::jsonb),
      'classes', coalesce((select jsonb_agg(jsonb_build_object('name', c.name, 'archived', c.archived, 'made', c.created_at) order by c.created_at) from classes c where c.owner_id = me.id), '[]'::jsonb),
      'homeroom_sections', coalesce((select jsonb_agg(jsonb_build_object('section', x.name, 'grade', x.grade) order by x.name) from school_sections x where x.homeroom_teacher = me.id), '[]'::jsonb),
      'gradebook_items', coalesce((select jsonb_agg(jsonb_build_object('title', a.title, 'made', a.created_at) order by a.created_at) from assessments a where a.created_by = me.id), '[]'::jsonb),
      'exams', coalesce((select jsonb_agg(jsonb_build_object('title', e.title, 'made', e.created_at) order by e.created_at) from exams e where e.created_by = me.id), '[]'::jsonb),
      'challenges', coalesce((select jsonb_agg(jsonb_build_object('title', h.title, 'made', h.created_at) order by h.created_at) from challenges h where h.created_by = me.id), '[]'::jsonb),
      'competitions', coalesce((select jsonb_agg(jsonb_build_object('title', c.title, 'made', c.created_at) order by c.created_at) from competitions c where c.created_by = me.id), '[]'::jsonb),
      'school_events', coalesce((select jsonb_agg(jsonb_build_object('title', e.title, 'on', e.starts_on) order by e.starts_on) from school_events e where e.created_by = me.id), '[]'::jsonb),
      'school_pages', coalesce((select jsonb_agg(jsonb_build_object('title', p.title, 'made', p.created_at) order by p.created_at) from school_pages p where p.created_by = me.id), '[]'::jsonb),
      'notices', coalesce((select jsonb_agg(jsonb_build_object('title', n.title, 'on', n.date) order by n.date) from news n where n.created_by = me.id), '[]'::jsonb),
      'studio_files', coalesce((select jsonb_agg(jsonb_build_object('title', f.title, 'kind', f.kind, 'bytes', f.size_bytes, 'made', f.created_at) order by f.created_at) from studio_files f where f.owner_id = me.id), '[]'::jsonb),
      'whiteboards_you_saved', coalesce((select jsonb_agg(jsonb_build_object('lesson', l.title, 'saved', b.saved_at) order by b.saved_at) from lesson_boards b join lessons l on l.id = b.lesson_id where b.saved_by = me.id), '[]'::jsonb),
      'library_books', coalesce((select jsonb_agg(jsonb_build_object('title', b.title, 'kind', b.kind, 'status', b.status, 'added', b.created_at) order by b.created_at) from library_books b where b.added_by = me.id), '[]'::jsonb),
      'background_jobs_you_started', coalesce((select jsonb_agg(jsonb_build_object('kind', j.kind, 'status', j.status, 'at', j.created_at) order by j.created_at) from jobs j where j.requested_by = me.id), '[]'::jsonb)),

    'activity_record', coalesce((select jsonb_agg(jsonb_build_object('at', l.at, 'action', l.action, 'on', l.target_type) order by l.at) from audit_log l where l.actor_id = me.id), '[]'::jsonb));
end $$;
revoke execute on function public.my_data() from public, anon;
grant execute on function public.my_data() to authenticated, service_role;

notify pgrst, 'reload schema';

-- >>> 20270119120000_askolar_two_labs.sql
-- Askolar: two new built-in labs.
--   calculus-steps   take any function apart, rule by rule: derivatives and integrals
--   breathing-lab    breathing and gas exchange
-- Only adds the two rows to the public list of labs. An admin who has already added, renamed or hidden one keeps their version.
-- Safe to run again.
insert into public.labs (id, subject_id, kind, title, level, blurb, position, branch) values
  ('calculus-steps', 'math',    'builtin', 'Take a function apart: derivatives and integrals', 'Grade 11–12', 'Type any function and break it down one rule at a time: you choose the rule, the lab shows what each part becomes and how the parts join. Then slide along the curve, or stretch the area under it, and see the answer drawn.', 1, 'Calculus'),
  ('breathing-lab',  'biology', 'builtin', 'Breathing and gas exchange', 'Grade 9–12', 'Pull the diaphragm down yourself and feel how the chest draws air in. Then run, climb to Addis Ababa and Ras Dashen, or see what asthma and smoking do, and follow the oxygen into the blood.', 1, 'Human body')
on conflict (id) do nothing;

-- >>> 20270120120000_askolar_human_body_lab.sql
-- Askolar: the Human body explorer and the virtual dissection are one lab now (dissection-lab): explore a living body, then dissect it.
-- 1. The merged lab gets its new title, words and place in the list, but only where an admin has not written their own.
-- 2. What people already have under the old name (progress, lessons, class work, challenges, reports, results, ratings) moves to the merged lab.
-- 3. The old row stays in the list, hidden: old links open the merged lab.
-- Competitions keep the name they were made with (their challenge may have begun); their link opens the merged lab as well.
-- No access rule changes. Safe to run again.

update public.labs set title = 'The human body: explore and dissect' where id = 'dissection-lab' and title = 'Virtual dissection: organ to molecule';
update public.labs set blurb = 'A living body in 3D. Turn it, switch on its systems, make it run and give it a meal. Then start the dissection: take the scalpel, lift the organs out, and zoom from an organ to its cells and molecules.'
 where id = 'dissection-lab' and blurb = 'Peel back skin and muscle, pick an organ, and zoom in level by level: organ, tissue, cell and molecule, with what each part does.';
update public.labs set position = 0 where id = 'dissection-lab' and position = 10;
update public.labs set published = false where id = 'body-explorer' and published;

-- progress: one row per person and lab, so time and actions are added together, and "finished" stays finished
insert into public.lab_progress as p (user_id, lab_id, subject_id, seconds, interactions, completed, first_at, last_at)
select user_id, 'dissection-lab', subject_id, seconds, interactions, completed, first_at, last_at from public.lab_progress where lab_id = 'body-explorer'
on conflict (user_id, lab_id) do update set
  seconds      = p.seconds + excluded.seconds,
  interactions = p.interactions + excluded.interactions,
  completed    = p.completed or excluded.completed,
  first_at     = least(p.first_at, excluded.first_at),
  last_at      = greatest(p.last_at, excluded.last_at);
delete from public.lab_progress where lab_id = 'body-explorer';

update public.lessons     set lab_id = 'dissection-lab' where lab_id = 'body-explorer';
update public.class_posts set ref_id = 'dissection-lab' where kind = 'lab' and ref_id = 'body-explorer';
update public.challenges  set lab_id = 'dissection-lab' where lab_id = 'body-explorer';
update public.lab_reports set lab_id = 'dissection-lab' where lab_id = 'body-explorer';
update public.lab_results set lab_id = 'dissection-lab' where lab_id = 'body-explorer';
update public.assignments a set steps = (
    select jsonb_agg(case when s.step->>'lab_id' = 'body-explorer' then jsonb_set(s.step, '{lab_id}', '"dissection-lab"') else s.step end order by s.n)
      from jsonb_array_elements(a.steps) with ordinality as s(step, n))
 where jsonb_typeof(a.steps) = 'array' and a.steps @> '[{"lab_id": "body-explorer"}]';

-- ratings: a person rates a lab once, so a rating of the old lab moves only where they have not rated the merged one
update public.ratings r set target_id = 'dissection-lab'
 where r.target_type = 'lab' and r.target_id = 'body-explorer'
   and not exists (select 1 from public.ratings n where n.target_type = 'lab' and n.target_id = 'dissection-lab' and n.user_id = r.user_id);

-- >>> 20270121120000_askolar_book_reader.sql
-- Askolar 3.4: the book reader. An Askolar admin gives a library book the address of its PDF, and it opens in the reader (#read/<book>).
-- The PDF stays with its publisher: only the address is kept. Rerunnable; changes no existing row.
-- Needs 20261231130000_askolar_library_shared.sql first.
alter table public.library_books add column if not exists read_url text not null default '';
alter table public.library_books drop constraint if exists library_books_read_url_check;
alter table public.library_books add constraint library_books_read_url_check check (read_url = '' or (read_url ~ '^https://[^[:space:]]+$' and length(read_url) <= 500));

create or replace function public.library_set_reader(p_id text, p_url text, p_rights boolean) returns void
language plpgsql security definer set search_path = public as $$
declare link text := trim(coalesce(p_url, ''));
begin
  if not public.is_admin() then raise exception 'Only the Askolar team can set the PDF of a book'; end if;
  if link <> '' and p_rights is not true then raise exception 'Confirm that Askolar may show this PDF'; end if;
  if link <> '' and (link !~ '^https://[^[:space:]]+$' or length(link) > 500) then raise exception 'The link must start with https://'; end if;
  update public.library_books set read_url = link where id = p_id;
  if not found then raise exception 'That book is not in the library'; end if;
end $$;
revoke execute on function public.library_set_reader(text, text, boolean) from public, anon;
grant execute on function public.library_set_reader(text, text, boolean) to authenticated;
notify pgrst, 'reload schema';

-- >>> 20270122120000_askolar_nerve_lab.sql
-- Askolar: one new built-in lab.
--   nerve-muscle   nerve signals and muscles: the reflex, the signal along a nerve, the gap, and the muscle's pull
-- Only adds the row to the public list of labs. An admin who has already added, renamed or hidden it keeps their version.
-- Safe to run again.
insert into public.labs (id, subject_id, kind, title, level, blurb, position, branch) values
  ('nerve-muscle', 'biology', 'builtin', 'Nerve signals and muscles', 'Grade 10–12', 'Touch a hot coffee pot and time the reflex. Then follow the signal down the nerve ion by ion, across the gap, and into the muscle, and find out what insulation, cold, a numbing injection and insect killer do to it.', 2, 'Human body')
on conflict (id) do nothing;

-- >>> 20270123120000_askolar_library_desk.sql
-- Askolar 3.4: the library desk. An Askolar admin gives a listed book its PDF: a link, or a file kept in the site's own storage.
-- Replaces library_set_reader (20270121120000), which knew only links. Rerunnable; changes no existing row of the library. One rule on stored
-- files is added: their uploader and the Askolar team also see a file that no book uses, so that it can be removed.
-- Needs 20261231130000_askolar_library_shared.sql and 20270121120000_askolar_book_reader.sql first.
drop function if exists public.library_set_reader(text, text, boolean);

-- p_url or p_file_path, never both; neither takes the PDF away. Returns the file it replaced ('' for none): the caller removes that one
-- through the Storage API, because the database may not delete stored files itself.
create or replace function public.library_set_pdf(p_id text, p_url text, p_file_path text, p_rights boolean) returns text
language plpgsql security definer set search_path = public as $$
declare link text := trim(coalesce(p_url, '')); fp text := trim(coalesce(p_file_path, '')); old text;
begin
  if not public.is_admin() then raise exception 'Only the Askolar team can set the PDF of a book'; end if;
  if (link <> '' or fp <> '') and p_rights is not true then raise exception 'Confirm that Askolar may show this PDF'; end if;
  if link <> '' and fp <> '' then raise exception 'Give either a link or a PDF file, not both'; end if;
  if link <> '' and (link !~ '^https://[^[:space:]]+$' or length(link) > 500) then raise exception 'The link must start with https://'; end if;
  if fp <> '' and (fp !~ '^[0-9a-f-]{36}/[A-Za-z0-9._-]{1,120}\.pdf$' or split_part(fp, '/', 1) <> auth.uid()::text) then raise exception 'The file must be a PDF uploaded to your own folder'; end if;
  -- a book a teacher shared has its own link or file, and its own rules
  select file_path into old from public.library_books where id = p_id and added_by is null for update;
  if not found then raise exception 'That book is not in the library'; end if;
  update public.library_books set read_url = link, file_path = fp where id = p_id;
  return case when old <> fp then old else '' end;
end $$;
revoke execute on function public.library_set_pdf(text, text, text, boolean) from public, anon;
grant execute on function public.library_set_pdf(text, text, text, boolean) to authenticated;

-- a whole textbook is larger than a teacher's notes: 50 MB, the most Supabase's free plan takes for one file
do $$ begin
  if to_regclass('storage.buckets') is null then return; end if;
  update storage.buckets set file_size_limit = 52428800 where id = 'library-files';
  -- Storage removes only a file the person can also see. A replaced file, or one whose book was not saved, belongs to no book, so the older rule
  -- ("library files read") hides it from everyone and it would stay for good. Its uploader and the Askolar team may see it, to remove it.
  drop policy if exists "library files unused" on storage.objects;
  create policy "library files unused" on storage.objects for select to authenticated
    using (bucket_id = 'library-files' and ((storage.foldername(name))[1] = auth.uid()::text or public.is_admin()));
end $$;
notify pgrst, 'reload schema';

-- >>> 20270124120000_askolar_lab_projects.sql
-- Askolar: a project in any lab.
--   * projects.lab_id  the lab it was made in, so the lab can show it again; filled in for the five studios' existing projects
--   * projects.listed  the owner's own choice, off by default: people of their school find it on that lab's page
--   * lab_projects()   what a signed-in person sees on a lab: their own projects, and those their school has listed there;
--                      a teacher also sees the drafts of students they may already see (the rule "projects read" has always had)
--   * unlist_project() a student's teacher takes a project off the school's list
--   * public_project() now shows a student's first name and initial, except to themselves, their teachers and their parent,
--                      and lets a teacher open only the private projects of students they may see, as "projects read" does
-- Safe to run again.
alter table public.projects add column if not exists lab_id text references public.labs on delete set null;
alter table public.projects add column if not exists listed boolean not null default false;
alter table public.projects drop constraint if exists projects_kind_check;
alter table public.projects add constraint projects_kind_check check (kind in ('circuit','cad','molecule','dissection','math','lab','other'));
create index if not exists projects_lab on public.projects (lab_id, updated_at desc);

-- a studio's project belongs to its studio, also when an older app or page saves it without saying so
create or replace function public.project_lab() returns trigger
language plpgsql set search_path = public as $$
begin
  if new.lab_id is null then
    select l.id into new.lab_id from labs l where l.id = case new.kind when 'circuit' then 'circuit-studio' when 'cad' then 'cad-studio'
      when 'molecule' then 'molecule-studio' when 'dissection' then 'dissection-lab' when 'math' then 'math-studio' end;
  end if;
  if new.lab_id is null then new.listed := false; end if;   -- nowhere to list it
  return new;
end $$;
drop trigger if exists project_lab on public.projects;
create trigger project_lab before insert or update on public.projects for each row execute function public.project_lab();
update public.projects set lab_id = null where lab_id is null and kind in ('circuit','cad','molecule','dissection','math');

-- Whose project it is: a student's full name only for themselves, their teachers and their parent; first name and initial for everyone else, classmates included
create or replace function public.project_owner(p_user uuid) returns text
language sql stable security definer set search_path = public as $$
  select case when p.id = auth.uid() or (p.role not in ('student','pending') and not is_minor(p.id)) or staff_sees_user(p.id) or is_guardian_of(p.id) then p.full_name
    else trim(split_part(trim(p.full_name), ' ', 1) || case when split_part(trim(p.full_name), ' ', 2) <> '' then ' ' || left(split_part(trim(p.full_name), ' ', 2), 1) || '.' else '' end) end
  from profiles p where p.id = p_user
$$;

create or replace function public.lab_projects(p_lab text, p_limit int default 24) returns jsonb
language sql stable security definer set search_path = public as $$
  with me as (select id, role, school_id from profiles where id = auth.uid() and role in ('student','teacher','admin','educator')),
  seen as (
    select x.id, x.title, x.user_id, x.is_public, x.listed, x.updated_at, x.user_id = me.id as mine
    from me, projects x join profiles o on o.id = x.user_id
    where x.lab_id = p_lab and (x.user_id = me.id
      or (x.listed and me.school_id is not null and o.school_id = me.school_id)
      or (me.role in ('teacher','admin','educator') and staff_sees_user(x.user_id)))
    order by (x.user_id = me.id) desc, x.updated_at desc limit least(greatest(coalesce(p_limit, 24), 1), 60))
  select coalesce(jsonb_agg(jsonb_build_object('id', s.id, 'title', s.title, 'owner', case when s.mine then null else project_owner(s.user_id) end,
    'mine', s.mine, 'is_public', s.is_public, 'listed', s.listed, 'updated_at', s.updated_at) order by s.mine desc, s.updated_at desc), '[]'::jsonb) from seen s
$$;

create or replace function public.unlist_project(p_id uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  update projects set listed = false where id = p_id and (user_id = auth.uid() or staff_sees_user(user_id));
  if not found then raise exception 'Only the owner or their teacher can do this'; end if;
end $$;

create or replace function public.public_project(p_id uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', x.id, 'kind', x.kind, 'title', x.title, 'notes', x.notes, 'data', x.data, 'is_public', x.is_public,
    'lab_id', x.lab_id, 'listed', x.listed, 'updated_at', x.updated_at, 'owner', project_owner(p.id), 'username', p.username, 'mine', x.user_id is not distinct from auth.uid(),
    'can_unlist', x.listed and x.user_id is distinct from auth.uid() and staff_sees_user(x.user_id))
  from projects x join profiles p on p.id = x.user_id
  where x.id = p_id and (x.is_public or x.user_id = auth.uid() or staff_sees_user(x.user_id)
    or (x.listed and exists (select 1 from profiles me where me.id = auth.uid() and me.role in ('student','teacher','admin') and me.school_id = p.school_id)))
$$;

revoke all on function public.lab_projects(text, int), public.unlist_project(uuid), public.project_owner(uuid) from public, anon, authenticated;
grant execute on function public.lab_projects(text, int), public.unlist_project(uuid) to authenticated, service_role;
grant execute on function public.public_project(uuid) to anon, authenticated, service_role;
notify pgrst, 'reload schema';

-- >>> 20270125120000_askolar_tutor_videos.sql
-- Askolar 3.4: a tutor's YouTube on their own page: the address of the channel, and up to six videos.
-- Needs 20261203130000_askolar_tutors.sql first. Safe to run again. Who may read and change a tutor profile stays as it is:
-- everyone reads a listed tutor's profile, and only the tutor and the Askolar team change it. Only YouTube's own ids and addresses fit.
create or replace function public.video_list_ok(v jsonb) returns boolean
language sql immutable set search_path = public as $$
  select case when jsonb_typeof(v) is distinct from 'array' then false when jsonb_array_length(v) > 6 then false
    else not exists (select 1 from jsonb_array_elements(v) x
      where jsonb_typeof(x) is distinct from 'object' or coalesce(x->>'id', '') !~ '^[A-Za-z0-9_-]{11}$'
         or length(coalesce(x->>'title', '')) > 160 or (x - 'id' - 'title') <> '{}'::jsonb) end
$$;
alter table public.tutor_profiles add column if not exists channel_url text not null default '';
alter table public.tutor_profiles add column if not exists videos jsonb not null default '[]'::jsonb;
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'tutor_profiles_channel') then
    alter table public.tutor_profiles add constraint tutor_profiles_channel check (channel_url = ''
      or (length(channel_url) <= 160 and channel_url ~ '^https://www\.youtube\.com/(@[A-Za-z0-9._-]{3,60}|(channel|c|user)/[A-Za-z0-9._-]{2,80})$'));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'tutor_profiles_videos') then
    alter table public.tutor_profiles add constraint tutor_profiles_videos check (public.video_list_ok(videos));
  end if;
end $$;
notify pgrst, 'reload schema';

-- >>> 20270127120000_askolar_person_blocks.sql
-- =====================================================================
-- Askolar 3.4: blocking a person. Run after 20270125120000_askolar_tutor_videos.sql. Safe to run again. Never deletes data.
--  • Anyone logged in can block the writer of a club post, a club reply or a comment in a class. From then on they do not see what that
--    person writes in clubs and under class posts, and get no notification about it. The other person is not told.
--  • What still shows: announcements and events by the school's staff, so that nobody misses a notice; and, for people who look after a
--    club or a class, everything in it, because they must be able to act on it. They hide the post or remove the person instead.
--  • The apps never get the other person's id: a block has an id of its own, and a short name (a student is first name and initial).
-- =====================================================================

create table if not exists public.person_blocks (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references public.profiles on delete cascade default auth.uid(),
  blocked_id uuid not null references public.profiles on delete cascade,
  created_at timestamptz not null default now(),
  unique (user_id, blocked_id),
  check (user_id <> blocked_id)
);
create index if not exists person_blocks_blocked on public.person_blocks (blocked_id);
alter table public.person_blocks enable row level security;
-- no policies: everything goes through the functions below
revoke all on public.person_blocks from public, anon, authenticated;
grant all on public.person_blocks to service_role;

-- Did the person who asks block this one? Tells only about oneself.
create or replace function public.i_blocked(p_user uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from person_blocks b where b.user_id = auth.uid() and b.blocked_id = p_user)
$$;

-- The name kept beside a block. A student is always first name and initial, also inside one school: a class shows no more than that.
create or replace function public.block_name(p_user uuid) returns text
language sql stable security definer set search_path = public as $$
  select case when p.role in ('student', 'pending') then split_part(trim(p.full_name), ' ', 1) || case when position(' ' in trim(p.full_name)) > 0 then ' ' || left(split_part(trim(p.full_name), ' ', 2), 1) || '.' else '' end
    else p.full_name end from profiles p where p.id = p_user
$$;
revoke all on function public.block_name(uuid) from public, anon, authenticated;

create or replace function public.block_author(p_type text, p_id uuid) returns text
language plpgsql security definer set search_path = public as $$
declare who uuid; may int; cls uuid;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  if p_type = 'community_post' then
    select p.author_id, public.community_post_access(p.id) into who, may from community_posts p where p.id = p_id;
  elsif p_type = 'community_comment' then
    -- a reply shows only to people who may read the whole thread, and a hidden one only to its leaders
    select x.author_id, case when public.community_post_access(x.post_id) < 2 or (x.hidden and public.community_post_access(x.post_id) < 3) then 0 else public.community_post_access(x.post_id) end
      into who, may from community_comments x where x.id = p_id;
  elsif p_type = 'post_comment' then
    select x.author_id, p.class_id into who, cls from post_comments x join class_posts p on p.id = x.post_id where x.id = p_id;
    may := case when public.staff_of_class(cls) then 3 when public.is_class_member(cls) then 2 else 0 end;
  else raise exception 'Nobody can be blocked from here'; end if;
  if who is null or coalesce(may, 0) = 0 then raise exception 'That post no longer exists'; end if;
  if who = auth.uid() then raise exception 'You cannot block yourself'; end if;
  if may = 3 then raise exception 'You look after this group. Hide what was written or remove the person instead'; end if;
  if (select count(*) from person_blocks where user_id = auth.uid()) >= 500 then raise exception 'You have blocked too many people. Unblock somebody first'; end if;
  insert into person_blocks (user_id, blocked_id) values (auth.uid(), who) on conflict (user_id, blocked_id) do nothing;
  return public.block_name(who);
end $$;

create or replace function public.my_blocks() returns table (id uuid, name text, since timestamptz)
language sql stable security definer set search_path = public as $$
  select b.id, public.block_name(b.blocked_id), b.created_at from person_blocks b where b.user_id = auth.uid() order by b.created_at desc limit 500
$$;
create or replace function public.unblock_person(p_id uuid) returns void
language sql security definer set search_path = public as $$
  delete from person_blocks where id = p_id and user_id = auth.uid()
$$;

revoke execute on function public.i_blocked(uuid), public.block_author(text, uuid), public.my_blocks(), public.unblock_person(uuid) from public, anon;
grant execute on function public.i_blocked(uuid), public.block_author(text, uuid), public.my_blocks(), public.unblock_person(uuid) to authenticated, service_role;

-- ---------- The feed and the replies, as in 20261221120000_askolar_community.sql, without what a blocked person wrote ----------
create or replace function public.community_feed(p_community uuid default null, p_kinds text[] default null, p_post uuid default null, p_before timestamptz default null, p_limit int default 30)
returns table (id uuid, community_id uuid, club text, slug text, kind text, title text, body text, starts_at timestamptz, ends_at timestamptz, place text, is_public boolean, pinned boolean, locked boolean,
  hidden boolean, created_at timestamptz, edited_at timestamptz, author text, author_staff boolean, mine boolean, likes int, liked boolean, comments int, access int)
language sql stable security definer set search_path = public as $$
  with c as materialized (select k.id, k.name, k.slug, public.community_access(k.id) a from communities k
      where k.status = 'active' and (k.id = p_community or (p_community is null and (p_post is not null or k.school_id = public.my_school() or public.is_community_member(k.id)))))
  select p.id, c.id, c.name, c.slug, p.kind, p.title, p.body, p.starts_at, p.ends_at, p.place, p.is_public, p.pinned, p.locked, p.hidden, p.created_at, p.edited_at,
    display_name(p.author_id), coalesce(u.role in ('teacher', 'admin', 'educator'), false), p.author_id = auth.uid(),
    (select count(*)::int from community_likes l where l.post_id = p.id), exists (select 1 from community_likes l where l.post_id = p.id and l.user_id = auth.uid()),
    case when c.a >= 2 then (select count(*)::int from community_comments x where x.post_id = p.id and not x.hidden
      and (c.a = 3 or not exists (select 1 from person_blocks b where b.user_id = auth.uid() and b.blocked_id = x.author_id))) else 0 end, c.a
  from community_posts p join c on c.id = p.community_id and c.a > 0 left join profiles u on u.id = p.author_id
  where auth.uid() is not null and (p_kinds is null or p.kind = any(p_kinds)) and (p_post is null or p.id = p_post) and (p_before is null or p.created_at < p_before)
    and (c.a >= 2 or p.kind in ('announcement', 'event')) and (not p.hidden or c.a = 3 or p.author_id = auth.uid())
    and (c.a = 3 or (p.kind in ('announcement', 'event') and u.role in ('teacher', 'admin', 'educator'))
      or not exists (select 1 from person_blocks b where b.user_id = auth.uid() and b.blocked_id = p.author_id))
  order by (p_community is not null and p.pinned) desc, p.created_at desc limit least(greatest(coalesce(p_limit, 30), 1), 100)
$$;
create or replace function public.community_thread(p_post uuid)
returns table (id uuid, body text, created_at timestamptz, hidden boolean, author text, author_staff boolean, mine boolean)
language sql stable security definer set search_path = public as $$
  select x.id, x.body, x.created_at, x.hidden, display_name(x.author_id), coalesce(u.role in ('teacher', 'admin', 'educator'), false), x.author_id = auth.uid()
  from community_comments x left join profiles u on u.id = x.author_id
  where x.post_id = p_post and public.community_post_access(p_post) >= 2 and (not x.hidden or x.author_id = auth.uid() or public.community_post_access(p_post) = 3)
    and (public.community_post_access(p_post) = 3 or not exists (select 1 from person_blocks b where b.user_id = auth.uid() and b.blocked_id = x.author_id))
  order by x.created_at limit 500
$$;

-- Comments under a class post: the same rule as in 20261203120000_askolar_schools.sql, and not what a blocked person wrote
drop policy if exists "comments read" on public.post_comments;
create policy "comments read" on public.post_comments for select
  using (exists (select 1 from class_posts p where p.id = post_id and (public.staff_of_class(p.class_id) or (public.is_class_member(p.class_id) and not public.i_blocked(post_comments.author_id)))));

-- ---------- No notification about what a blocked person wrote ----------
create or replace function public.notify_community_post() returns trigger
language plpgsql security definer set search_path = public as $$
declare c communities; staff boolean;
begin
  if new.kind not in ('announcement', 'event') or auth.uid() is null then return new; end if;
  select * into c from communities where id = new.community_id;
  staff := coalesce((select u.role in ('teacher', 'admin', 'educator') from profiles u where u.id = new.author_id), false);
  insert into notifications (user_id, kind, title, body, link)
  select m.user_id, 'community.' || new.kind, left(c.name || ': ' || coalesce(nullif(new.title, ''), new.kind), 200), left(regexp_replace(new.body, '\s+', ' ', 'g'), 1000), '#community/' || c.slug || '/' || new.id
  from community_members m where m.community_id = new.community_id and m.user_id is distinct from new.author_id
    and (staff or not exists (select 1 from person_blocks b where b.user_id = m.user_id and b.blocked_id = new.author_id)) limit 5000;
  return new;
end $$;
create or replace function public.notify_community_comment() returns trigger
language plpgsql security definer set search_path = public as $$
declare p community_posts; c communities;
begin
  if auth.uid() is null then return new; end if;
  select * into p from community_posts where id = new.post_id;
  select * into c from communities where id = p.community_id;
  if p.author_id is distinct from new.author_id and not exists (select 1 from person_blocks b where b.user_id = p.author_id and b.blocked_id = new.author_id) then
    perform notify(p.author_id, 'community.comment', 'New reply in ' || left(c.name, 150), left(new.body, 140), '#community/' || c.slug || '/' || p.id);
  end if;
  return new;
end $$;

notify pgrst, 'reload schema';

-- >>> 20270128120000_askolar_exam_question_ids.sql
-- =====================================================================
-- Askolar 3.5: a question keeps its id when its exam is edited. Run after 20270127120000_askolar_person_blocks.sql. Safe to run again.
-- Before this, saving an exam deleted all of its questions and wrote them again with new ids. An attempt remembers its answers by question id,
-- so after any edit "Question analysis" on the results page forgot everyone who had already taken the exam.
--  • A question sent with its id is changed in place. One sent without an id (an older copy of the website or app) is matched by its words.
--  • An id that is not a question of this exam is treated as a new question, so a copied exam never touches the original.
--  • Questions that are no longer in the list are removed, as before. Who may save an exam does not change (staff_of_exam, as since the schools migration), and no attempt is changed.
-- Answers forgotten before this ran are not brought back.
-- =====================================================================
create or replace function public.save_exam(p_exam jsonb, p_questions jsonb) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  v_id uuid; v_q uuid; keep uuid[] := '{}'; named uuid[]; r record;
  is_id constant text := '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$';
begin
  if not (is_staff() or is_educator()) then raise exception 'Only teachers can save exams'; end if;
  v_id := nullif(p_exam->>'id', '')::uuid;
  if v_id is not null and not staff_of_exam(v_id) then raise exception 'You can only change your own exams'; end if;
  if v_id is null then
    insert into exams (title, subject_id, grade, description, time_limit, pass_mark, max_attempts, published, created_by)
    values (p_exam->>'title', coalesce(p_exam->>'subject_id', ''), coalesce(p_exam->>'grade', ''),
            coalesce(p_exam->>'description', ''), coalesce((p_exam->>'time_limit')::int, 20),
            coalesce((p_exam->>'pass_mark')::int, 60), coalesce((p_exam->>'max_attempts')::int, 1),
            coalesce((p_exam->>'published')::boolean, false), auth.uid())
    returning id into v_id;
  else
    update exams set
      title = p_exam->>'title', subject_id = coalesce(p_exam->>'subject_id', ''), grade = coalesce(p_exam->>'grade', ''),
      description = coalesce(p_exam->>'description', ''), time_limit = coalesce((p_exam->>'time_limit')::int, 20),
      pass_mark = coalesce((p_exam->>'pass_mark')::int, 60), max_attempts = coalesce((p_exam->>'max_attempts')::int, 1),
      published = coalesce((p_exam->>'published')::boolean, false), updated_at = now()
    where id = v_id;
  end if;

  -- the questions of this exam that the list names by id: no other question may be matched to them by its words
  select coalesce(array_agg(x.id), '{}') into named from exam_questions x
   where x.exam_id = v_id and x.id::text in (select lower(v->>'id') from jsonb_array_elements(coalesce(p_questions, '[]'::jsonb)) v);

  for r in
    select (q.ord - 1)::int as pos, lower(coalesce(q.val->>'id', '')) as given, q.val->>'question' as question, coalesce(q.val->'options', '[]'::jsonb) as options,
           coalesce((q.val->>'answer')::int, 0) as answer, greatest(coalesce((q.val->>'points')::int, 1), 0) as points
    from jsonb_array_elements(coalesce(p_questions, '[]'::jsonb)) with ordinality as q(val, ord) order by q.ord
  loop
    v_q := null;
    if r.given ~ is_id then
      select x.id into v_q from exam_questions x where x.exam_id = v_id and x.id = r.given::uuid and x.id <> all (keep);
    else
      select x.id into v_q from exam_questions x where x.exam_id = v_id and x.question = r.question and x.id <> all (keep) and x.id <> all (named)
       order by (x.options = r.options) desc, x.position limit 1;
    end if;
    if v_q is null then
      insert into exam_questions (exam_id, position, question, options, answer, points)
      values (v_id, r.pos, r.question, r.options, r.answer, r.points) returning id into v_q;
    else
      update exam_questions set position = r.pos, question = r.question, options = r.options, answer = r.answer, points = r.points where id = v_q;
    end if;
    keep := keep || v_q;
  end loop;
  delete from exam_questions where exam_id = v_id and id <> all (keep);
  return v_id;
end $$;

-- >>> 20270129120000_askolar_project_studios.sql
-- Askolar: the four project studios for advanced students.
--   * a new biology lab, the investigation studio
--   * the circuit, design and chemistry studios have new names and descriptions, because they now do more
-- An admin's own title, description, place or "hidden" is never changed. No tables, functions or policies change. Safe to run again.
insert into public.labs (id, subject_id, kind, title, level, blurb, position, branch)
select 'bio-studio', 'biology', 'builtin', 'Investigation studio: design an experiment and analyse it', 'Grade 10–12',
  'Work the way a biologist does. Choose a living system, pick the one thing you will change and what you will hold still, decide how many levels and how many repeats, then run it. The studio gives you raw data with the variation life really has, means with error bars, a line of best fit and a t-test that says whether a difference is real. Save the design and download the data for your project.', 1, 'Investigations'
where exists (select 1 from public.subjects where id = 'biology')
on conflict (id) do nothing;
update public.labs set title = 'Electronics bench: design and test a circuit' where id = 'circuit-studio' and title in ('Circuit designer studio');
update public.labs set blurb = 'Design and test a real circuit: batteries and a signal generator, resistors and a potentiometer, capacitors, coils, diodes, LEDs, transistors, switches and meters. Wire them on the grid, watch every current and voltage, put a probe on the oscilloscope and export the netlist. Save it as a project.'
  where id = 'circuit-studio' and blurb in ('Design your own circuit like an engineer: place batteries, resistors, bulbs, LEDs, switches and meters on a breadboard grid, wire them, and see every current and voltage. Save it as a project.');
update public.labs set title = 'Engineering design studio: design a part in 3D' where id = 'cad-studio' and title in ('Mini CAD: design a 3D part');
update public.labs set blurb = 'Design a real part: boxes, cylinders, sketches you extrude and profiles you turn on a wheel; cut holes; repeat a feature in a line or round a circle; mirror it. Get its mass, centre of mass, a bill of materials and a strength check, then an engineering drawing and an STL file to print.'
  where id = 'cad-studio' and blurb in ('Build a part from boxes, cylinders and extruded sketches, turn it in 3D, choose a material and get its volume and mass. Save it as a project.');
update public.labs set title = 'Synthesis studio: plan a route and work out the amounts' where id = 'molecule-studio' and title in ('Hydrocarbon and reaction builder');
update public.labs set blurb = 'Build chains and rings, alkenes, alkynes, alcohols and acids; get the IUPAC name, formula and mass. Then work like a chemist: follow a reaction to its product, build a synthesis route step by step, and work out the amounts — moles, the limiting reagent, the yield you could get and the atom economy. Save the route as a project and download the lab plan.'
  where id = 'molecule-studio' and blurb in ('Build alkanes, alkenes and alkynes with branches and halogens. Get the name, formula and mass, then brainstorm reactions: combustion, addition and substitution, balanced for you.', 'Build chains and rings (cyclohexane), alkenes, alkynes, alcohols and carboxylic acids, with branches and halogens. Get the IUPAC name, formula and mass, then brainstorm reactions, balanced for you.');

-- >>> 20270201120000_askolar_tutor_match.sql
-- =====================================================================
-- Askolar: ask every matching tutor at once, and sell a course that opens at once. Safe to run again.
-- Needs 20270127120000_askolar_person_blocks.sql and everything before it.
--
--  • A family writes ONE request (subject, how, when). Every listed tutor who teaches it sees it, and the first to accept
--    gets it. From there it is an ordinary tutor request: messages, sessions, fees and reviews work as before.
--  • Safety is as strict as for a request to one tutor. A child's request waits for a linked parent, and no tutor sees it
--    before the yes. In person is asked for by a parent only. Until a tutor accepts, tutors see no name at all, only the
--    grade, the subject, the area and what was written. A linked parent may end it at any time, also after it was accepted.
--  • Only tutors the Askolar team checked and listed can see or accept a request.
--  • A tutor may say "available now" for some hours. Families see it, and it ends by itself.
--  • A tutor may let a course open at once: whoever asks gets a place without waiting for a yes. A fee still has to be paid
--    before the lectures open (course_fee_met), and linked parents are told, as before.
-- =====================================================================

-- ---------- Available now ----------
alter table public.tutor_profiles add column if not exists available_until timestamptz;
create or replace function public.set_tutor_available(p_hours int) returns timestamptz
language plpgsql security definer set search_path = public as $$
declare u timestamptz := case when coalesce(p_hours, 0) > 0 then now() + make_interval(hours => least(p_hours, 12)) end;
begin
  if not is_tutor() or not tutor_not_paused() or not tutor_is_open(auth.uid()) then raise exception 'You can take requests once the Askolar team lists your tutor profile'; end if;
  update tutor_profiles set available_until = u where user_id = auth.uid();
  return u;
end $$;

-- ---------- One request to every matching tutor ----------
create table if not exists public.tutor_calls (
  id                 uuid primary key default gen_random_uuid(),
  requester_id       uuid not null references public.profiles on delete cascade,
  subject_id         text not null check (length(subject_id) between 2 and 40),     -- matches tutor_profiles.subjects
  subject            text not null check (length(trim(subject)) between 2 and 60),  -- its name, as in tutor_requests
  mode               text not null check (mode in ('online', 'in_person')),
  area               text not null default '' check (length(area) <= 120),          -- town or sub-city, never an address
  learner_name       text not null default '' check (length(learner_name) <= 40),
  learner_grade      text not null default '' check (length(learner_grade) <= 20),
  times              text not null default '' check (length(times) <= 300),
  message            text not null default '' check (length(message) <= 1000),
  budget             int check (budget is null or budget between 0 and 100000),     -- birr an hour the family has in mind
  status             text not null default 'open' check (status in ('waiting_parent', 'parent_declined', 'open', 'taken', 'cancelled')),
  needs_parent       boolean not null default false,
  parent_ok          boolean,
  parent_id          uuid references public.profiles on delete set null,
  parent_answered_at timestamptz,
  tutor_id           uuid references public.profiles on delete set null,            -- who accepted
  request_id         uuid references public.tutor_requests on delete set null,      -- the ordinary request it became
  agreed_at          timestamptz not null,
  expires_at         timestamptz not null,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now()
);
create index if not exists tutor_calls_open on public.tutor_calls (subject_id, expires_at) where status = 'open';
create index if not exists tutor_calls_requester on public.tutor_calls (requester_id, created_at desc);
create index if not exists tutor_calls_parent on public.tutor_calls (parent_id);
create index if not exists tutor_calls_tutor on public.tutor_calls (tutor_id);
create index if not exists tutor_calls_request on public.tutor_calls (request_id);
drop trigger if exists tutor_calls_touch on public.tutor_calls;
create trigger tutor_calls_touch before update on public.tutor_calls for each row execute function public.touch_updated_at();
alter table public.tutor_calls enable row level security;
-- the family and the Askolar team read the rows. Tutors read open requests only through open_tutor_calls(), without a name.
drop policy if exists "tutor calls read" on public.tutor_calls;
create policy "tutor calls read" on public.tutor_calls for select to authenticated
  using (requester_id = (select auth.uid()) or requester_id in (select public.my_ward_ids()) or (select public.is_platform_admin()));
revoke all on public.tutor_calls from anon, authenticated;       -- every change goes through the functions below
grant select on public.tutor_calls to authenticated;
grant all on public.tutor_calls to service_role;

-- May this tutor take this request? (listed, teaches the subject and that way, and not blocked by the family)
create or replace function public.tutor_fits_call(p_tutor uuid, c public.tutor_calls) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from tutor_profiles t join profiles p on p.id = t.user_id
    where t.user_id = p_tutor and t.status = 'approved' and t.listed and p.role = 'tutor' and c.subject_id = any(t.subjects)
      and case c.mode when 'online' then t.online else t.in_person end)
    and p_tutor <> c.requester_id
    and not exists (select 1 from person_blocks b where b.blocked_id = p_tutor and (b.user_id = c.requester_id or b.user_id = c.parent_id))
$$;

-- Tells the tutors who fit, those available now first (50 at most)
create or replace function public.announce_tutor_call(p_id uuid) returns int
language plpgsql security definer set search_path = public as $$
declare c tutor_calls; t record; n int := 0;
begin
  select * into c from tutor_calls where id = p_id and status = 'open';
  if c.id is null then return 0; end if;
  for t in select tp.user_id from tutor_profiles tp where tp.status = 'approved' and tp.listed and public.tutor_fits_call(tp.user_id, c)
           order by (tp.available_until > now()) desc nulls last, tp.reviewed_at desc nulls last limit 50 loop
    perform public.notify_t(t.user_id, 'tutor.call', 'tutor_call', jsonb_build_object('subject', c.subject, 'grade', c.learner_grade), '#my/tutors/requests');
    n := n + 1;
  end loop;
  return n;
end $$;

create or replace function public.call_tutors(p_subject_id text, p_subject text, p_mode text, p_area text default '', p_times text default '', p_message text default '',
  p_learner_name text default '', p_learner_grade text default '', p_budget int default null, p_agree boolean default false) returns uuid
language plpgsql security definer set search_path = public as $$
declare me profiles; waits boolean; cid uuid; g record;
begin
  select * into me from profiles where id = auth.uid();
  if me.id is null then raise exception 'Please log in'; end if;
  if me.role not in ('student', 'parent') then raise exception 'Only students and parents can ask a tutor for sessions'; end if;
  if not coalesce(p_agree, false) then raise exception 'Read and accept the safety rules first'; end if;
  if p_mode is null or p_mode not in ('online', 'in_person') then raise exception 'Choose online or in person'; end if;
  if p_mode = 'in_person' and me.role <> 'parent' then raise exception 'In-person sessions are asked for by a parent. Ask a parent to make an Askolar account, or choose online.'; end if;
  if length(trim(coalesce(p_subject_id, ''))) < 2 or length(trim(coalesce(p_subject, ''))) < 2 then raise exception 'Choose a subject'; end if;
  if p_budget is not null and p_budget not between 0 and 100000 then raise exception 'Check the price'; end if;
  perform pg_advisory_xact_lock(hashtext('tutor-call-' || me.id::text));
  if (select count(*) from tutor_calls where requester_id = me.id and status in ('waiting_parent', 'open') and expires_at > now()) >= 2 then
    raise exception 'You already have 2 open requests. Cancel one, or wait for a tutor.';
  end if;
  if (select count(*) from tutor_calls where requester_id = me.id and created_at > now() - interval '1 day') >= 6 then
    raise exception 'You asked many times today. Try again tomorrow.';
  end if;
  waits := me.role = 'student' and public.is_minor(me.id);
  insert into tutor_calls (requester_id, subject_id, subject, mode, area, learner_name, learner_grade, times, message, budget, status, needs_parent, agreed_at, expires_at)
  values (me.id, left(trim(p_subject_id), 40), left(trim(p_subject), 60), p_mode, case when p_mode = 'in_person' then left(trim(coalesce(p_area, '')), 120) else '' end,
    left(trim(coalesce(p_learner_name, '')), 40), left(trim(coalesce(p_learner_grade, '')), 20), left(trim(coalesce(p_times, '')), 300), left(trim(coalesce(p_message, '')), 1000), p_budget,
    case when waits then 'waiting_parent' else 'open' end, waits, now(), now() + interval '3 days')
  returning id into cid;
  if waits then
    for g in select gs.guardian_id from guardianships gs where gs.student_id = me.id and gs.status = 'active' and not public.is_minor(gs.guardian_id) loop
      perform public.notify_t(g.guardian_id, 'tutor.approval', 'tutor_call_approval', jsonb_build_object('child', me.full_name, 'subject', left(trim(p_subject), 60)), '#my/tutors/mine');
    end loop;
  else
    perform public.announce_tutor_call(cid);
  end if;
  return cid;
end $$;

-- A linked parent answers their child's request: only a yes shows it to tutors
create or replace function public.answer_child_tutor_call(p_id uuid, p_ok boolean) returns void
language plpgsql security definer set search_path = public as $$
declare c tutor_calls;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  if p_ok is null then raise exception 'Choose yes or no'; end if;
  select * into c from tutor_calls where id = p_id for update;
  if c.id is null or not c.needs_parent or auth.uid() = c.requester_id or not public.is_guardian_of(c.requester_id) or public.is_minor(auth.uid()) then
    raise exception 'Request not found';
  end if;
  if c.status <> 'waiting_parent' then raise exception 'That request was already answered'; end if;
  update tutor_calls set status = case when p_ok then 'open' else 'parent_declined' end, parent_ok = p_ok, parent_id = auth.uid(), parent_answered_at = now(),
    expires_at = case when p_ok then now() + interval '3 days' else expires_at end where id = p_id;
  perform public.notify_t(c.requester_id, case when p_ok then 'tutor.approval.yes' else 'tutor.approval.no' end, case when p_ok then 'tutor_call_yes' else 'tutor_call_no' end,
    jsonb_build_object('subject', c.subject), '#my/tutors/mine');
  if p_ok then perform public.announce_tutor_call(p_id); end if;
end $$;

-- What a tutor sees: open requests that fit them, without a name
create or replace function public.open_tutor_calls() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'subject_id', c.subject_id, 'subject', c.subject, 'mode', c.mode, 'area', c.area, 'learner_grade', c.learner_grade,
      'times', c.times, 'message', c.message, 'budget', c.budget, 'from', case when c.needs_parent then 'student' else (select role from profiles where id = c.requester_id) end,
      'created_at', c.created_at, 'expires_at', c.expires_at) order by c.created_at desc), '[]'::jsonb)
  from (select * from tutor_calls x where x.status = 'open' and x.expires_at > now() and public.tutor_not_paused() and public.tutor_fits_call(auth.uid(), x) order by x.created_at desc limit 50) c
$$;

-- The first tutor to accept gets it. It becomes an accepted tutor request.
create or replace function public.take_tutor_call(p_id uuid) returns uuid
language plpgsql security definer set search_path = public as $$
declare c tutor_calls; rid uuid; g record; tname text;
begin
  if not is_tutor() or not tutor_not_paused() then raise exception 'Only tutors can do this'; end if;
  select * into c from tutor_calls where id = p_id for update;           -- two tutors at once: the second waits here, then reads "taken"
  if c.id is null or not public.tutor_fits_call(auth.uid(), c) then raise exception 'Request not found'; end if;
  if c.status = 'taken' then raise exception 'Another tutor was faster'; end if;
  if c.status <> 'open' or c.expires_at <= now() then raise exception 'This request is no longer open'; end if;
  if c.needs_parent and c.parent_ok is not true then raise exception 'Request not found'; end if;
  if exists (select 1 from tutor_requests where tutor_id = auth.uid() and requester_id = c.requester_id and status in ('waiting_parent', 'requested', 'accepted')) then
    raise exception 'You already have an open request from this family';
  end if;
  insert into tutor_requests (tutor_id, requester_id, learner_name, learner_grade, subject, mode, area, times, message, status, agreed_at, responded_at, needs_parent, parent_ok, parent_id, parent_answered_at)
  values (auth.uid(), c.requester_id, c.learner_name, c.learner_grade, c.subject, c.mode, c.area, c.times, c.message, 'accepted', c.agreed_at, now(), c.needs_parent, c.parent_ok, c.parent_id, c.parent_answered_at)
  returning id into rid;
  update tutor_calls set status = 'taken', tutor_id = auth.uid(), request_id = rid where id = p_id;
  select full_name into tname from profiles where id = auth.uid();
  perform public.notify_t(c.requester_id, 'tutor.request.accepted', 'tutor_call_taken', jsonb_build_object('tutor', coalesce(tname, ''), 'subject', c.subject), '#my/tutors/mine');
  if c.needs_parent then
    for g in select gs.guardian_id from guardianships gs where gs.student_id = c.requester_id and gs.status = 'active' loop
      perform public.notify_t(g.guardian_id, 'tutor.approval', 'tutor_call_taken', jsonb_build_object('tutor', coalesce(tname, ''), 'subject', c.subject), '#my/tutors/mine');
    end loop;
  end if;
  return rid;
end $$;

-- The family ends it: the person who asked, or a linked parent. After a tutor accepted, this ends the sessions too.
create or replace function public.cancel_tutor_call(p_id uuid) returns void
language plpgsql security definer set search_path = public as $$
declare c tutor_calls; r tutor_requests;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into c from tutor_calls where id = p_id for update;
  if c.id is null or not (c.requester_id = auth.uid() or public.is_guardian_of(c.requester_id)) then raise exception 'Request not found'; end if;
  if c.status = 'taken' then select * into r from tutor_requests where id = c.request_id for update; end if;
  if not (c.status in ('waiting_parent', 'open') or coalesce(r.status = 'accepted', false)) then raise exception 'That change is not possible now'; end if;
  update tutor_calls set status = 'cancelled' where id = p_id;
  if r.id is not null then
    update tutor_requests set status = 'cancelled' where id = r.id;       -- its coming sessions close with it (close_request_sessions)
    perform notify(r.tutor_id, 'tutor.request.cancelled', 'A tutor request was cancelled', r.subject, '#my/tutors/requests');
  end if;
end $$;

-- The family's own list: their requests, and those of linked children
create or replace function public.my_tutor_calls() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'subject', c.subject, 'mode', c.mode, 'area', c.area, 'learner_name', c.learner_name, 'learner_grade', c.learner_grade, 'times', c.times,
      'message', c.message, 'budget', c.budget, 'status', case when c.status in ('open', 'waiting_parent') and c.expires_at <= now() then 'expired' else c.status end,
      'mine', c.requester_id = auth.uid(), 'child', case when c.requester_id <> auth.uid() then (select full_name from profiles where id = c.requester_id) end,
      'tutor', case when c.status = 'taken' then (select jsonb_build_object('name', p.full_name, 'username', p.username) from profiles p where p.id = c.tutor_id) end,
      'request_id', c.request_id, 'request_status', (select status from tutor_requests where id = c.request_id), 'created_at', c.created_at, 'expires_at', c.expires_at) order by c.created_at desc), '[]'::jsonb)
  from (select * from tutor_calls x where x.requester_id = auth.uid() or x.requester_id in (select public.my_ward_ids()) order by x.created_at desc limit 50) c
$$;

revoke execute on function public.tutor_fits_call(uuid, public.tutor_calls), public.announce_tutor_call(uuid) from public, anon, authenticated;
revoke execute on function public.set_tutor_available(int), public.call_tutors(text, text, text, text, text, text, text, text, int, boolean), public.answer_child_tutor_call(uuid, boolean),
  public.open_tutor_calls(), public.take_tutor_call(uuid), public.cancel_tutor_call(uuid), public.my_tutor_calls() from public, anon;
grant execute on function public.set_tutor_available(int), public.call_tutors(text, text, text, text, text, text, text, text, int, boolean), public.answer_child_tutor_call(uuid, boolean),
  public.open_tutor_calls(), public.take_tutor_call(uuid), public.cancel_tutor_call(uuid), public.my_tutor_calls() to authenticated, service_role;

insert into public.notification_templates (template, lang, title, body) values
  ('tutor_call', 'en', 'A family needs a tutor: {subject}', '{grade} The first tutor to accept gets it.'),
  ('tutor_call', 'am', 'አስጠኚ የሚፈልግ ቤተሰብ አለ፦ {subject}', '{grade} መጀመሪያ የተቀበለ አስጠኚ ያገኘዋል።'),
  ('tutor_call', 'om', 'Maatiin tokko barsiisaa barbaada: {subject}', '{grade} Barsiisaan jalqaba fudhate argata.'),
  ('tutor_call_approval', 'en', '{child} asks for a tutor', '{subject}. Tutors see nothing until you say yes.'),
  ('tutor_call_approval', 'am', '{child} አስጠኚ ይፈልጋል', '{subject}። እርስዎ እስኪፈቅዱ ድረስ አስጠኚዎች ምንም አያዩም።'),
  ('tutor_call_approval', 'om', '{child} barsiisaa gaafateera', '{subject}. Hanga isin eeyyamtanitti barsiisonni homaa hin argan.'),
  ('tutor_call_yes', 'en', 'Your parent said yes', 'Tutors of {subject} can see your request now.'),
  ('tutor_call_yes', 'am', 'ወላጅዎ ፈቅደዋል', 'የ{subject} አስጠኚዎች አሁን ጥያቄዎን ማየት ይችላሉ።'),
  ('tutor_call_yes', 'om', 'Maatiin kee eeyyamaniiru', 'Barsiisonni {subject} amma gaaffii kee arguu danda''u.'),
  ('tutor_call_no', 'en', 'Your parent said no', 'Your request for {subject} was not sent.'),
  ('tutor_call_no', 'am', 'ወላጅዎ አልፈቀዱም', 'የ{subject} ጥያቄዎ አልተላከም።'),
  ('tutor_call_no', 'om', 'Maatiin kee hin eeyyamne', 'Gaaffiin kee kan {subject} hin ergamne.'),
  ('tutor_call_taken', 'en', '{tutor} accepted', '{subject}. You can now write to each other and agree on the first session.'),
  ('tutor_call_taken', 'am', '{tutor} ተቀብለዋል', '{subject}። አሁን መልእክት መጻጻፍና የመጀመሪያውን ክፍለ ጊዜ መወሰን ትችላላችሁ።'),
  ('tutor_call_taken', 'om', '{tutor} fudhateera', '{subject}. Amma walii barreessuu fi yeroo jalqabaa murteessuu dandeessu.')
on conflict (template, lang) do update set title = excluded.title, body = excluded.body;

-- ---------- A course that opens at once ----------
alter table public.courses add column if not exists instant boolean not null default false;
create or replace function public.set_course_instant(p_course uuid, p_on boolean) returns void
language plpgsql security definer set search_path = public as $$
declare c courses;
begin
  select * into c from courses where id = p_course and tutor_id = auth.uid();
  if c.id is null or not tutor_not_paused() then raise exception 'Course not found'; end if;
  update courses set instant = coalesce(p_on, false) where id = c.id;
end $$;
revoke execute on function public.set_course_instant(uuid, boolean) from public, anon;
grant execute on function public.set_course_instant(uuid, boolean) to authenticated, service_role;

-- the public card, as in 20261224120000, plus "instant"
create or replace function public.tutor_course_card(c public.courses) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', c.id, 'title', c.title, 'subject_id', c.subject_id, 'grade', c.grade, 'description', c.description, 'color', c.color, 'logo', to_jsonb(c)->'logo',
    'meets', c.meets, 'published', c.published, 'tutor_id', c.tutor_id, 'tutor_username', p.username, 'tutor_name', p.full_name,
    'open', c.published and public.tutor_is_open(c.tutor_id), 'instant', c.instant,
    'weeks', (select count(*) from course_units u where u.course_id = c.id), 'lectures', (select count(*) from lessons l where l.course_id = c.id),
    'students', (select count(*) from course_members m where m.course_id = c.id and m.status = 'active'),
    'price', (select jsonb_build_object('amount_minor', x.amount_minor, 'currency', x.currency) from course_prices x where x.course_id = c.id))
  from profiles p where p.id = c.tutor_id
$$;

-- asking for a place, as in 20261223120000. New: in an "instant" course the place is active at once, unless the tutor said no before.
create or replace function public.ask_tutor_course(p_course uuid, p_agree boolean default false, p_note text default '', p_student uuid default null) returns text
language plpgsql security definer set search_path = public as $$
declare c courses; m course_members; s uuid := coalesce(p_student, auth.uid()); by_parent boolean; st text;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  by_parent := s <> auth.uid();
  if by_parent and not is_guardian_of(s) then raise exception 'You can ask only for yourself or a child linked to your account'; end if;
  if not exists (select 1 from profiles where id = s and role = 'student') then raise exception 'Courses are for students. A parent asks for a linked child.'; end if;
  if not coalesce(p_agree, false) then raise exception 'Read and accept the safety rules first'; end if;
  perform pg_advisory_xact_lock(hashtext('tutor-place-' || s::text));
  select * into c from courses where id = p_course and published and tutor_id is not null;
  select * into m from course_members where course_id = p_course and user_id = s;
  -- a tutor who hides their profile takes no new requests, but an invitation still counts
  if c.id is null or not tutor_is_open(c.tutor_id) or (m.status is distinct from 'invited' and not exists (select 1 from tutor_profiles where user_id = c.tutor_id and listed)) then
    raise exception 'This course is not open';
  end if;
  if m.status = 'active' then raise exception 'This student already has a place'; end if;
  if m.status = 'requested' and not c.instant then raise exception 'You already asked. Wait for the tutor to answer.'; end if;
  if m.status = 'removed' then raise exception 'The tutor ended this place. Ask the tutor to invite you again.'; end if;
  if m.status = 'stopped' and not by_parent then raise exception 'A parent ended this place, so a parent has to ask again'; end if;
  st := case when m.status = 'invited' then 'active'                                -- an invitation is the tutor's yes
             when c.instant and not (m.status is not distinct from 'declined' and m.changed_by is not distinct from c.tutor_id) then 'active' else 'requested' end;
  if st = 'requested' and (select count(*) from course_members where user_id = s and status = 'requested') >= 5 then
    raise exception 'You have 5 requests waiting for an answer. Wait for a tutor to reply first.';
  end if;
  insert into course_members (course_id, user_id, status, note, agreed_at, changed_by) values (c.id, s, st, left(trim(coalesce(p_note, '')), 500), now(), auth.uid())
  on conflict (course_id, user_id) do update set status = excluded.status, note = excluded.note, agreed_at = now(), changed_by = auth.uid(), updated_at = now();
  perform notify(c.tutor_id, case st when 'active' then 'tutor.course.joined' else 'tutor.course.request' end,
    case when st = 'requested' then 'A student asks for a place in your course' when m.status is not distinct from 'invited' then 'A student accepted your invitation' else 'A new student joined your course' end, c.title, '#my/tutors/courses/' || c.id);
  perform tell_guardians(s, 'tutor.course.guardian', case st when 'active' then 'Your child joined a tutor course' else 'Your child asked for a place in a tutor course' end, c.title);
  if by_parent then perform notify(s, 'tutor.course.asked', case st when 'active' then 'A parent got you a place in a course' else 'A parent asked for a place for you' end, c.title, '#my/tutors/places'); end if;
  return st;
end $$;

-- "Download my data" also holds the requests to every tutor
do $patch$
declare d text := pg_get_functiondef('public.my_data()'::regprocedure); mark text := '''requests_to_you'', coalesce(';
begin
  if position('requests_to_every_tutor' in d) > 0 then return; end if;
  if position(mark in d) = 0 then raise exception 'my_data() has changed: add tutor_calls to it by hand'; end if;
  execute replace(d, mark, $new$'requests_to_every_tutor', coalesce((select jsonb_agg(jsonb_build_object('subject', c.subject, 'mode', c.mode, 'area', c.area, 'learner_name', c.learner_name, 'learner_grade', c.learner_grade,
          'times', c.times, 'your_message', c.message, 'budget_birr', c.budget, 'status', c.status, 'parent_said_yes', c.parent_ok, 'asked', c.created_at) order by c.created_at)
        from tutor_calls c where c.requester_id = me.id), '[]'::jsonb),
      $new$ || mark);
end $patch$;
notify pgrst, 'reload schema';

-- >>> 20270202120000_askolar_pay_ways.sql
-- =====================================================================
-- Askolar: Telebirr and the other ways to pay a tutor, and what a tutor earned. Safe to run again.
-- Needs 20270201120000_askolar_tutor_match.sql and everything before it.
--
--  • A tutor saves once how families pay them: Telebirr, CBE Birr, M-Pesa, a bank account or cash. It counts for every
--    course and every session. The words written with a course's fee ("how to pay") still work, and may be left empty.
--  • These are the tutor's own account details, so they are not public. Only someone with a fee to pay that tutor right now
--    sees them: the student with a place or their linked parent, and for a child's session the parent, not the child.
--  • "I have paid" may carry the way used and the payment number from the bank's or Telebirr's message, so the tutor finds the
--    money quickly. A number that was already used for another payment to the same tutor is marked for the tutor.
--  • As before, Askolar holds no money and moves none, and the tutor alone says whether the money arrived.
--  • A change of these details is written to the audit list, without the number, and the tutor is told.
-- =====================================================================

-- ---------- How a tutor is paid ----------
create table if not exists public.tutor_pay_ways (
  id           uuid primary key default gen_random_uuid(),
  tutor_id     uuid not null references public.profiles on delete cascade,
  way          text not null check (way in ('telebirr', 'cbebirr', 'mpesa', 'cbe', 'awash', 'dashen', 'abyssinia', 'coop', 'bank', 'cash')),
  bank         text not null default '' check (length(bank) <= 60),                 -- the bank's name, for 'bank' only
  account_name text not null default '' check (length(account_name) <= 80),         -- the name a family sees before it sends
  account_no   text not null default '' check (account_no ~ '^[0-9]{0,20}$'),
  created_at   timestamptz not null default clock_timestamp(),
  updated_at   timestamptz not null default now()
);
create unique index if not exists tutor_pay_ways_once on public.tutor_pay_ways (tutor_id, way, account_no);
drop trigger if exists tutor_pay_ways_touch on public.tutor_pay_ways;
create trigger tutor_pay_ways_touch before update on public.tutor_pay_ways for each row execute function public.touch_updated_at();
alter table public.tutor_pay_ways enable row level security;
drop policy if exists "tutor pay ways own" on public.tutor_pay_ways;
create policy "tutor pay ways own" on public.tutor_pay_ways for select to authenticated using (tutor_id = (select auth.uid()));
revoke all on public.tutor_pay_ways from anon, authenticated;       -- every change goes through the functions below
grant select on public.tutor_pay_ways to authenticated;
grant all on public.tutor_pay_ways to service_role;

alter table public.payments add column if not exists pay_way text not null default '' check (length(pay_way) <= 20);
alter table public.payments add column if not exists pay_ref text not null default '' check (length(pay_ref) <= 40);
create index if not exists payments_tutor on public.payments (tutor_id, created_at desc);
create index if not exists payments_ref on public.payments (tutor_id, pay_ref) where pay_ref <> '';

insert into public.notification_templates (template, lang, title, body) values
  ('pay_ways_changed', 'en', 'How families pay you was changed', 'If this was not you, change your password now and check the numbers.'),
  ('pay_ways_changed', 'am', 'ቤተሰቦች ለእርስዎ የሚከፍሉበት መንገድ ተቀይሯል', 'እርስዎ ካልቀየሩት አሁኑኑ የይለፍ ቃልዎን ይቀይሩና ቁጥሮቹን ያረጋግጡ።'),
  ('pay_ways_changed', 'om', 'Karaan maatiin ittiin siif kaffalan jijjiirameera', 'Yoo si hin taane ta''e, amma jecha icciitii kee jijjiiriitii lakkoofsota mirkaneessi.')
on conflict (template, lang) do update set title = excluded.title, body = excluded.body;

create or replace function public.pay_ways_of(p_tutor uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', w.id, 'way', w.way, 'bank', w.bank, 'account_name', w.account_name, 'account_no', w.account_no) order by w.created_at, w.id), '[]'::jsonb)
  from tutor_pay_ways w where w.tutor_id = p_tutor
$$;

create or replace function public.my_pay_ways() returns jsonb
language sql stable security definer set search_path = public as $$ select public.pay_ways_of(auth.uid()) $$;

create or replace function public.save_pay_way(p_id uuid, p_way text, p_account_name text default '', p_account_no text default '', p_bank text default '') returns uuid
language plpgsql security definer set search_path = public as $$
declare no text := regexp_replace(coalesce(p_account_no, ''), '[\s().-]', '', 'g'); nm text := trim(regexp_replace(coalesce(p_account_name, ''), '\s+', ' ', 'g'));
  bk text := trim(coalesce(p_bank, '')); w text := coalesce(p_way, ''); got uuid;
begin
  if not tutor_not_paused() then raise exception 'Only a tutor can set how families pay them'; end if;
  if w not in ('telebirr', 'cbebirr', 'mpesa', 'cbe', 'awash', 'dashen', 'abyssinia', 'coop', 'bank', 'cash') then raise exception 'Choose how families pay you'; end if;
  if w <> 'bank' then bk := ''; elsif length(bk) not between 2 and 60 then raise exception 'Write the name of the bank'; end if;
  if w = 'cash' then no := ''; nm := '';
  else
    if length(nm) not between 2 and 80 then raise exception 'Write the name on the account'; end if;
    if w in ('telebirr', 'cbebirr', 'mpesa') then
      no := regexp_replace(no, '^(\+?251|0)?([79][0-9]{8})$', '0\2');
      if no !~ '^0[79][0-9]{8}$' then raise exception 'Check the phone number. It looks like 09 or 07 and eight more digits.'; end if;
    elsif no !~ '^[0-9]{6,20}$' then raise exception 'Check the account number. Write its digits only.'; end if;
  end if;
  perform pg_advisory_xact_lock(hashtext('pay-ways-' || auth.uid()::text));
  if exists (select 1 from tutor_pay_ways where tutor_id = auth.uid() and way = w and account_no = no and id is distinct from p_id) then raise exception 'You already added this one'; end if;
  if p_id is null then
    if (select count(*) from tutor_pay_ways where tutor_id = auth.uid()) >= 6 then raise exception 'You can keep up to 6 ways. Remove one first.'; end if;
    insert into tutor_pay_ways (tutor_id, way, bank, account_name, account_no) values (auth.uid(), w, bk, nm, no) returning id into got;
  else
    update tutor_pay_ways set way = w, bank = bk, account_name = nm, account_no = no where id = p_id and tutor_id = auth.uid() returning id into got;
    if got is null then raise exception 'This way to pay was not found'; end if;
  end if;
  perform audit('tutor.pay_way.saved', 'tutor', auth.uid()::text, jsonb_build_object('way', w), null);
  perform notify_t(auth.uid(), 'payment.ways', 'pay_ways_changed', '{}'::jsonb, '#my/tutors/payments');
  return got;
end $$;

create or replace function public.delete_pay_way(p_id uuid) returns void
language plpgsql security definer set search_path = public as $$
declare w text;
begin
  delete from tutor_pay_ways where id = p_id and tutor_id = auth.uid() returning way into w;
  if w is null then raise exception 'This way to pay was not found'; end if;
  perform audit('tutor.pay_way.removed', 'tutor', auth.uid()::text, jsonb_build_object('way', w), null);
end $$;

-- ---------- What a family with a fee to pay sees ----------
-- The tutor this person may pay now for this course place or this session; null when there is nothing for them to pay.
create or replace function public.tutor_to_pay(p_course uuid, p_student uuid, p_session uuid) returns uuid
language sql stable security definer set search_path = public as $$
  select case when auth.uid() is null or (p_course is null) = (p_session is null) then null
    when p_course is not null then (
      select c.tutor_id from courses c join course_prices x on x.course_id = c.id
        join course_members m on m.course_id = c.id and m.user_id = coalesce(p_student, auth.uid()) and m.status = 'active'
      where c.id = p_course and c.published and c.tutor_id is not null and public.tutor_is_open(c.tutor_id)
        and (m.user_id = auth.uid() or public.is_guardian_of(m.user_id)) and not public.course_fee_met(c.id, m.user_id))
    else (
      select r.tutor_id from tutor_sessions s join tutor_requests r on r.id = s.request_id
      where s.id = p_session and s.fee_minor > 0 and s.status <> 'cancelled'
        and case when r.needs_parent then public.is_guardian_of(r.requester_id) and not public.is_minor(auth.uid()) else r.requester_id = auth.uid() end
        and not exists (select 1 from tutor_profiles t where t.user_id = r.tutor_id and t.status = 'suspended')
        and not exists (select 1 from payments p where p.session_id = s.id and p.status = 'paid')) end
$$;

create or replace function public.pay_ways(p_course uuid default null, p_student uuid default null, p_session uuid default null) returns jsonb
language sql stable security definer set search_path = public as $$
  select public.pay_ways_of(public.tutor_to_pay(p_course, p_student, p_session))
$$;

-- As before; but a tutor who saved a way to be paid no longer has to write it with every fee
create or replace function public.start_course_payment(p_course uuid, p_student uuid default null, p_provider text default 'manual') returns jsonb
language plpgsql security definer set search_path = public as $$
declare s uuid := coalesce(p_student, auth.uid()); c courses; pr course_prices; m course_members; pay payments;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  if s <> auth.uid() and not is_guardian_of(s) then raise exception 'You can pay only for yourself or a child linked to your account'; end if;
  if p_provider not in ('manual', 'chapa') or not (to_jsonb(p_provider) in (select jsonb_array_elements(payment_providers()))) then
    raise exception 'That way of paying is not switched on';
  end if;
  perform pg_advisory_xact_lock(hashtext('course-pay-' || p_course::text || s::text));
  select * into c from courses where id = p_course and published and tutor_id is not null;
  select * into pr from course_prices where course_id = p_course;
  select * into m from course_members where course_id = p_course and user_id = s;
  if c.id is null or pr.course_id is null then raise exception 'This course has no fee'; end if;
  if m.status is distinct from 'active' then raise exception 'The tutor has to give a place first'; end if;
  if not tutor_is_open(c.tutor_id) then raise exception 'This course is not open'; end if;
  if course_fee_met(p_course, s) then raise exception 'The fee is already paid'; end if;
  if p_provider = 'manual' and pr.how_to_pay = '' and not exists (select 1 from tutor_pay_ways where tutor_id = c.tutor_id) then
    raise exception 'The tutor has not said how to pay them yet. Ask the tutor.';
  end if;
  -- a payment that was started but not finished is replaced (a late "paid" from the provider still counts, see record_payment_result)
  update payments set status = 'cancelled', updated_at = now() where course_id = p_course and user_id = s and status = 'pending';
  insert into payments (course_id, course_title, tutor_id, user_id, payer_id, amount_minor, provider)
    values (c.id, c.title, c.tutor_id, s, auth.uid(), pr.amount_minor, p_provider) returning * into pay;
  return jsonb_build_object('id', pay.id, 'tx_ref', pay.tx_ref, 'amount_minor', pay.amount_minor, 'currency', pay.currency, 'provider', pay.provider);
end $$;

-- "I have paid", in one step, with the way used and the payment number. All the older rules of paying still decide.
create or replace function public.say_paid(p_course uuid default null, p_student uuid default null, p_session uuid default null, p_way uuid default null, p_ref text default '') returns uuid
language plpgsql security definer set search_path = public as $$
declare s uuid := coalesce(p_student, auth.uid()); ref text := upper(regexp_replace(coalesce(p_ref, ''), '\s', '', 'g')); w text := ''; got uuid; told constant text := 'You already told the tutor you paid. Wait for their answer.';
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  if (p_course is null) = (p_session is null) then raise exception 'Payment not found'; end if;
  if ref <> '' and ref !~ '^[A-Z0-9/-]{4,40}$' then raise exception 'Check the payment number. It has only letters and digits.'; end if;
  if p_way is not null then
    select way into w from tutor_pay_ways where id = p_way and tutor_id = tutor_to_pay(p_course, p_student, p_session);
    if w is null then raise exception 'The tutor changed how to pay. Open this page again.'; end if;
  end if;
  if p_course is not null then
    perform pg_advisory_xact_lock(hashtext('course-pay-' || p_course::text || s::text));
    if (s = auth.uid() or is_guardian_of(s)) and exists (select 1 from payments where course_id = p_course and user_id = s and status = 'pending' and provider = 'manual' and claimed_at is not null) then raise exception '%', told; end if;
    got := (start_course_payment(p_course, p_student, 'manual')->>'id')::uuid;
    update payments set pay_way = w, pay_ref = ref where id = got;
    perform claim_manual_payment(got);
  else
    perform 1 from tutor_sessions where id = p_session for update;
    if tutor_to_pay(null, null, p_session) is not null and exists (select 1 from payments where session_id = p_session and status = 'pending' and provider = 'manual' and claimed_at is not null) then raise exception '%', told; end if;
    got := (pay_session(p_session, 'manual')->>'id')::uuid;
    update payments set pay_way = w, pay_ref = ref where id = got and payer_id = auth.uid() and pay_way = '' and pay_ref = '';
  end if;
  return got;
end $$;

-- The three lists of payments, as before, now with the way used and the payment number
create or replace function public.my_payments() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'course_id', p.course_id, 'course_title', p.course_title, 'student', display_name(p.user_id), 'amount_minor', p.amount_minor,
    'currency', p.currency, 'provider', p.provider, 'status', p.status, 'claimed_at', p.claimed_at, 'paid_at', p.paid_at, 'created_at', p.created_at, 'mine', p.payer_id = auth.uid(), 'way', p.pay_way, 'ref', p.pay_ref) order by p.created_at desc), '[]'::jsonb)
  from payments p where auth.uid() is not null and (p.payer_id = auth.uid() or p.user_id = auth.uid() or public.is_guardian_of(p.user_id))
$$;
create or replace function public.course_payments(p_course uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when public.staff_of_course(p_course) and exists (select 1 from courses where id = p_course and tutor_id is not null) then jsonb_build_object(
    'received_minor', coalesce((select sum(amount_minor) from payments where course_id = p_course and status = 'paid'), 0),
    'paid', (select count(*) from payments where course_id = p_course and status = 'paid' and provider <> 'waived'),
    'fee', (select jsonb_build_object('amount_minor', x.amount_minor, 'how_to_pay', x.how_to_pay) from course_prices x where x.course_id = p_course),
    'rows', coalesce((select jsonb_agg(jsonb_build_object('id', p.id, 'student', display_name(p.user_id), 'user_id', p.user_id, 'amount_minor', p.amount_minor, 'provider', p.provider, 'status', p.status,
      'claimed_at', p.claimed_at, 'paid_at', p.paid_at, 'created_at', p.created_at, 'note', p.note, 'way', p.pay_way, 'ref', p.pay_ref) order by p.created_at desc) from payments p where p.course_id = p_course), '[]'::jsonb)) end
$$;
create or replace function public.my_sessions() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(x.item order by x.starts_at), '[]'::jsonb) from (
    select s.starts_at, jsonb_build_object(
        'id', s.id, 'request_id', r.id, 'subject', r.subject, 'mode', r.mode,
        'starts_at', s.starts_at, 'minutes', s.minutes, 'fee_minor', s.fee_minor, 'currency', s.currency, 'status', s.status, 'note', s.note,
        'as_tutor', r.tutor_id = auth.uid(),
        -- each side sees the other's short name (a child's is first name and initial)
        'with', case when r.tutor_id = auth.uid() then public.display_name(r.requester_id) else public.display_name(r.tutor_id) end,
        'child', case when r.needs_parent and r.requester_id <> auth.uid() and r.tutor_id <> auth.uid() then public.display_name(r.requester_id) end,
        'payment', (select jsonb_build_object('id', p.id, 'status', p.status, 'provider', p.provider, 'claimed_at', p.claimed_at, 'way', p.pay_way, 'ref', p.pay_ref)
                      from payments p where p.session_id = s.id order by (p.status = 'paid') desc, (p.status = 'pending') desc, p.created_at desc limit 1),
        'online', o.online) as item
      from tutor_requests r join tutor_sessions s on s.request_id = r.id
     cross join (select public.payment_providers() ? 'chapa' as online) o
     where auth.uid() is not null and s.starts_at > now() - interval '60 days'
       and (   r.requester_id = auth.uid()
            or (r.tutor_id = auth.uid() and (not r.needs_parent or r.parent_ok is true))
            or (r.needs_parent and r.requester_id in (select public.my_ward_ids())))
     order by s.starts_at limit 200) x
$$;

-- ---------- What a tutor earned ----------
-- "Received" is money the tutor confirmed. Money paid through online checkout is with Askolar first, so it is counted apart.
-- A fee of a cancelled session is to be given back, so it is not counted. Months are those of Addis Ababa.
create or replace function public.my_earnings() returns jsonb
language sql stable security definer set search_path = public as $$
  with mine as (
    select p.*, (p.paid_at at time zone 'Africa/Addis_Ababa')::date as day, coalesce(s.status = 'cancelled', false) as dropped,
           p.pay_ref <> '' and exists (select 1 from payments q where q.tutor_id = p.tutor_id and q.pay_ref = p.pay_ref and q.id <> p.id and q.status in ('pending', 'paid', 'refunded')) as ref_seen
    from payments p left join tutor_sessions s on s.id = p.session_id
    where p.tutor_id = auth.uid() and p.provider <> 'waived'
  ), got as (select * from mine where status = 'paid' and provider = 'manual' and not dropped),
  today as (select date_trunc('month', now() at time zone 'Africa/Addis_Ababa')::date as month),
  unpaid as (
    select s.fee_minor from tutor_sessions s join tutor_requests r on r.id = s.request_id
    where r.tutor_id = auth.uid() and s.status = 'done' and s.fee_minor > 0
      and not exists (select 1 from payments p where p.session_id = s.id and (p.status in ('paid', 'refunded') or (p.status = 'pending' and p.claimed_at is not null))))
  select case when public.is_tutor() then jsonb_build_object(
    'received_minor', coalesce((select sum(amount_minor) from got), 0),
    'month_minor', coalesce((select sum(amount_minor) from got, today where day >= today.month), 0),
    'online_minor', coalesce((select sum(amount_minor) from mine where status = 'paid' and provider = 'chapa' and not dropped), 0),
    'waiting', (select count(*) from mine where status = 'pending' and claimed_at is not null),
    'waiting_minor', coalesce((select sum(amount_minor) from mine where status = 'pending' and claimed_at is not null), 0),
    'unpaid', (select count(*) from unpaid),
    'unpaid_minor', coalesce((select sum(fee_minor) from unpaid), 0),
    'months', (select jsonb_agg(jsonb_build_object('month', to_char(m, 'YYYY-MM'),
        'amount_minor', coalesce((select sum(amount_minor) from got where day >= m and day < m + interval '1 month'), 0)) order by m)
      from today, generate_series(today.month - interval '5 months', today.month, interval '1 month') m),
    'rows', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'course_id', x.course_id, 'session_id', x.session_id, 'title', x.course_title, 'student', display_name(x.user_id), 'amount_minor', x.amount_minor,
        'currency', x.currency, 'provider', x.provider, 'status', x.status, 'way', x.pay_way, 'ref', x.pay_ref, 'ref_seen', x.ref_seen, 'to_return', x.dropped and x.status = 'paid',
        'claimed_at', x.claimed_at, 'paid_at', x.paid_at, 'created_at', x.created_at) order by x.created_at desc)
      from (select * from mine where status in ('paid', 'refunded') or claimed_at is not null order by created_at desc limit 500) x), '[]'::jsonb)) end
$$;

revoke execute on function public.pay_ways_of(uuid), public.tutor_to_pay(uuid, uuid, uuid) from public, anon, authenticated;
revoke execute on function public.my_pay_ways(), public.save_pay_way(uuid, text, text, text, text), public.delete_pay_way(uuid), public.pay_ways(uuid, uuid, uuid),
  public.say_paid(uuid, uuid, uuid, uuid, text), public.my_earnings(), public.start_course_payment(uuid, uuid, text) from public, anon;
grant execute on function public.my_pay_ways(), public.save_pay_way(uuid, text, text, text, text), public.delete_pay_way(uuid), public.pay_ways(uuid, uuid, uuid),
  public.say_paid(uuid, uuid, uuid, uuid, text), public.my_earnings(), public.start_course_payment(uuid, uuid, text) to authenticated, service_role;

-- "Download my data" also holds a tutor's ways to be paid, and the way and number a family gave with a payment
do $patch$
declare d text := pg_get_functiondef('public.my_data()'::regprocedure); mark text := '''for_you_or_by_you'', coalesce('; mark2 text := '''you_paid'', p.payer_id = me.id,';
begin
  if position('how_families_pay_you' in d) > 0 then return; end if;
  if position(mark in d) = 0 or position(mark2 in d) = 0 then raise exception 'my_data() has changed: add tutor_pay_ways to it by hand'; end if;
  d := replace(d, mark2, mark2 || ' ''way'', p.pay_way, ''payment_number'', p.pay_ref,');
  execute replace(d, mark, $new$'how_families_pay_you', coalesce((select jsonb_agg(jsonb_build_object('way', w.way, 'bank', w.bank, 'account_name', w.account_name, 'account_number', w.account_no, 'added', w.created_at) order by w.created_at)
        from tutor_pay_ways w where w.tutor_id = me.id), '[]'::jsonb),
      $new$ || mark);
end $patch$;
notify pgrst, 'reload schema';

-- >>> 20270203120000_supademy_competition_money.sql
-- =====================================================================
-- Supademy: competitions that sponsors and funders can pay for. Safe to run again.
-- Needs 20270202120000_askolar_pay_ways.sql and everything before it.
--
--  • The organizer (a school or the Supademy team) says how much a public competition needs, what the money is for, and
--    which part of it, at most 30 in 100, the organizers keep for their work. Everyone sees this before anyone gives.
--  • An adult with an account (not a student) offers an amount. The organizer says yes and writes where to send it; only that
--    sponsor and the organizers see those details. The sponsor says "I have sent it", and the organizer says it arrived.
--    Then the sponsor's name goes on the competition's page, unless the sponsor asked to stay unnamed.
--  • The organizer writes down what the money was used for: prizes, costs, their own part. Every sponsor whose money arrived sees
--    that list, and everyone sees the totals. More than what arrived, or more than the organizers' part, cannot be written.
--  • Supademy holds no money and moves none. Entering a competition stays free: nobody pays to take part. A winner under 18 still
--    gets a prize through the school or a parent, as before.
-- =====================================================================

create table if not exists public.competition_funding (
  competition_id uuid primary key references public.competitions on delete cascade,   -- the first round
  is_open        boolean not null default true,
  goal           numeric(12,2) not null check (goal between 100 and 10000000),
  share          int not null default 0 check (share between 0 and 30),               -- the organizers' part, in 100
  note           text not null default '' check (length(note) <= 400),                -- what the money is for
  updated_at     timestamptz not null default now()
);
create table if not exists public.competition_funds (
  id             uuid primary key default gen_random_uuid(),
  competition_id uuid not null references public.competitions on delete cascade,
  funder_id      uuid references public.profiles on delete set null,
  name           text not null check (length(trim(name)) between 2 and 80),
  url            text not null default '' check (url = '' or url ~ '^https://[^\s]{4,255}$'),
  logo_url       text not null default '' check (logo_url = '' or logo_url ~ '^https://[^\s]{4,255}$'),
  amount         numeric(12,2) not null check (amount between 50 and 10000000),
  for_what       text not null default 'any' check (for_what in ('any', 'prizes', 'costs')),
  message        text not null default '' check (length(message) <= 500),
  named          boolean not null default true,                                       -- may the name be shown?
  status         text not null default 'offered' check (status in ('offered', 'accepted', 'declined', 'withdrawn', 'sent', 'received')),
  pay_to         text not null default '' check (length(pay_to) <= 300),              -- where to send it; the sponsor and the organizers only
  answer         text not null default '' check (length(answer) <= 300),
  pay_way        text not null default '' check (length(pay_way) <= 20),
  pay_ref        text not null default '' check (length(pay_ref) <= 40),
  created_at     timestamptz not null default clock_timestamp(),
  answered_at    timestamptz,
  sent_at        timestamptz,
  received_at    timestamptz
);
create index if not exists competition_funds_c on public.competition_funds (competition_id, status);
create index if not exists competition_funds_mine on public.competition_funds (funder_id, created_at desc);
create table if not exists public.competition_spends (
  id             uuid primary key default gen_random_uuid(),
  competition_id uuid not null references public.competitions on delete cascade,
  kind           text not null check (kind in ('prize', 'cost', 'organizer')),
  what           text not null check (length(trim(what)) between 2 and 120),
  amount         numeric(12,2) not null check (amount between 1 and 10000000),
  added_by       uuid references public.profiles on delete set null,
  created_at     timestamptz not null default clock_timestamp()
);
create index if not exists competition_spends_c on public.competition_spends (competition_id, created_at);
create index if not exists competition_spends_by on public.competition_spends (added_by);

alter table public.competition_funding enable row level security;
alter table public.competition_funds   enable row level security;
alter table public.competition_spends  enable row level security;
revoke all on public.competition_funding, public.competition_funds, public.competition_spends from anon, authenticated;   -- read and changed only through the functions below
grant all on public.competition_funding, public.competition_funds, public.competition_spends to service_role;

-- ---------- Small helpers ----------
create or replace function public.competition_received(p_root uuid) returns numeric
language sql stable security definer set search_path = public as $$ select coalesce(sum(amount), 0) from competition_funds where competition_id = p_root and status = 'received' $$;

create or replace function public.tell_organizers(p_comp uuid, p_kind text, p_title text, p_body text, p_link text) returns void
language plpgsql security definer set search_path = public as $$
declare c competitions; who uuid;
begin
  select * into c from competitions where id = p_comp;
  for who in select distinct x from (select c.created_by x union select m.user_id from memberships m where m.school_id = c.school_id and m.status = 'active' and m.role = 'school_admin') q where x is not null and x is distinct from auth.uid() loop
    perform notify(who, p_kind, p_title, p_body, p_link);
  end loop;
end $$;

-- ---------- The organizer: what is needed ----------
create or replace function public.set_competition_funding(p_comp uuid, p_open boolean, p_goal numeric, p_share int default 0, p_note text default '') returns void
language plpgsql security definer set search_path = public as $$
declare root uuid := public.competition_root(p_comp); c competitions; was competition_funding;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into c from competitions where id = root;
  if c.id is null or not public.organizes_competition(root) then raise exception 'Only the organizers can do this'; end if;
  if c.visibility <> 'public' then raise exception 'Only a public competition can look for sponsors'; end if;
  if p_goal is null or p_goal < 100 or p_goal > 10000000 then raise exception 'Write how much is needed, from 100 birr'; end if;
  if coalesce(p_share, 0) not between 0 and 30 then raise exception 'The organizers can keep at most 30 in 100'; end if;
  select * into was from competition_funding where competition_id = root for update;
  if was.competition_id is not null and coalesce(p_share, 0) > was.share and exists (select 1 from competition_funds where competition_id = root and status in ('accepted', 'sent', 'received')) then
    raise exception 'Sponsors have already agreed, so the organizers'' part cannot go up'; end if;
  insert into competition_funding (competition_id, is_open, goal, share, note) values (root, coalesce(p_open, true), p_goal, coalesce(p_share, 0), left(trim(coalesce(p_note, '')), 400))
    on conflict (competition_id) do update set is_open = excluded.is_open, goal = excluded.goal, share = excluded.share, note = excluded.note, updated_at = now();
  perform audit('competition.funding', 'competition', root::text, jsonb_build_object('goal', p_goal, 'share', coalesce(p_share, 0), 'open', coalesce(p_open, true)), c.school_id);
end $$;

-- ---------- The sponsor: offer, take back, sent ----------
create or replace function public.offer_competition_fund(p_comp uuid, p_name text, p_amount numeric, p_for text default 'any', p_message text default '', p_url text default '', p_logo text default '', p_named boolean default true) returns uuid
language plpgsql security definer set search_path = public as $$
declare root uuid := public.competition_root(p_comp); c competitions; me profiles; nm text := left(trim(regexp_replace(coalesce(p_name, ''), '\s+', ' ', 'g')), 80); got uuid;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  select * into me from profiles where id = auth.uid();
  if me.id is null or me.role in ('student', 'pending') or public.is_minor(me.id) then raise exception 'Only an adult with their own account can sponsor a competition'; end if;
  select * into c from competitions where id = root;
  if c.id is null or c.status <> 'published' or c.visibility <> 'public' then raise exception 'This competition is not open'; end if;
  if not exists (select 1 from competition_funding where competition_id = root and is_open) then raise exception 'This competition is not looking for sponsors now'; end if;
  if c.created_by = auth.uid() or (c.school_id is not null and public.has_school_role(c.school_id, array['school_admin']) and me.school_id = c.school_id) then raise exception 'You run this competition, so you cannot sponsor it here'; end if;
  if length(nm) < 2 then raise exception 'Write the name of the sponsor'; end if;
  if p_amount is null or p_amount < 50 or p_amount > 10000000 then raise exception 'Write an amount from 50 birr'; end if;
  perform pg_advisory_xact_lock(hashtext('fund-' || auth.uid()::text));
  if exists (select 1 from competition_funds where competition_id = root and funder_id = auth.uid() and status = 'offered') then raise exception 'Your offer is waiting for the organizers'' answer'; end if;
  if (select count(*) from competition_funds where funder_id = auth.uid() and created_at > now() - interval '1 day') >= 10 then raise exception 'That is many offers in one day. Try again tomorrow.'; end if;
  insert into competition_funds (competition_id, funder_id, name, url, logo_url, amount, for_what, message, named)
    values (root, auth.uid(), nm, trim(coalesce(p_url, '')), trim(coalesce(p_logo, '')), p_amount, coalesce(nullif(p_for, ''), 'any'), left(trim(coalesce(p_message, '')), 500), coalesce(p_named, true)) returning id into got;
  perform tell_organizers(root, 'competition.fund', 'A sponsor offers money for your competition', c.title, '#my/challenges/organize/' || root || '/money');
  return got;
end $$;

create or replace function public.withdraw_competition_fund(p_id uuid) returns void
language plpgsql security definer set search_path = public as $$
declare f competition_funds;
begin
  select * into f from competition_funds where id = p_id and funder_id = auth.uid() for update;
  if f.id is null then raise exception 'This offer was not found'; end if;
  if f.status not in ('offered', 'accepted') then raise exception 'This offer can no longer be taken back'; end if;
  update competition_funds set status = 'withdrawn', pay_to = '' where id = p_id;
  perform tell_organizers(f.competition_id, 'competition.fund', 'A sponsor took an offer back', f.name, '#my/challenges/organize/' || f.competition_id || '/money');
end $$;

create or replace function public.sent_competition_fund(p_id uuid, p_way text default '', p_ref text default '') returns void
language plpgsql security definer set search_path = public as $$
declare f competition_funds; ref text := upper(regexp_replace(coalesce(p_ref, ''), '\s', '', 'g'));
begin
  select * into f from competition_funds where id = p_id and funder_id = auth.uid() for update;
  if f.id is null then raise exception 'This offer was not found'; end if;
  if f.status <> 'accepted' then raise exception 'The organizers have to say yes first'; end if;
  if ref <> '' and ref !~ '^[A-Z0-9/-]{4,40}$' then raise exception 'Check the payment number. It has only letters and digits.'; end if;
  if coalesce(p_way, '') not in ('', 'telebirr', 'cbebirr', 'mpesa', 'cbe', 'awash', 'dashen', 'abyssinia', 'coop', 'bank', 'cash') then raise exception 'Choose how you sent it'; end if;
  update competition_funds set status = 'sent', pay_way = coalesce(p_way, ''), pay_ref = ref, sent_at = now() where id = p_id;
  perform tell_organizers(f.competition_id, 'competition.fund', 'A sponsor says the money is sent', f.name, '#my/challenges/organize/' || f.competition_id || '/money');
end $$;

-- ---------- The organizer: yes or no, and did it arrive ----------
create or replace function public.answer_competition_fund(p_id uuid, p_yes boolean, p_pay_to text default '', p_answer text default '') returns void
language plpgsql security definer set search_path = public as $$
declare f competition_funds; c competitions;
begin
  select * into f from competition_funds where id = p_id for update;
  if f.id is null or not public.organizes_competition(f.competition_id) then raise exception 'Only the organizers can do this'; end if;
  if f.funder_id = auth.uid() then raise exception 'You cannot answer your own offer'; end if;
  if f.status <> 'offered' then raise exception 'This offer already has an answer'; end if;
  if p_yes and length(trim(coalesce(p_pay_to, ''))) < 5 then raise exception 'Write where the sponsor should send the money'; end if;
  select * into c from competitions where id = f.competition_id;
  update competition_funds set status = case when p_yes then 'accepted' else 'declined' end, pay_to = case when p_yes then left(trim(p_pay_to), 300) else '' end, answer = left(trim(coalesce(p_answer, '')), 300), answered_at = now() where id = p_id;
  if f.funder_id is not null then perform notify(f.funder_id, 'competition.fund', case when p_yes then 'The organizers said yes to your offer' else 'The organizers said no to your offer' end, c.title, '#my/challenges/sponsor'); end if;
  perform audit('competition.fund.answer', 'competition', f.competition_id::text, jsonb_build_object('yes', p_yes, 'amount', f.amount), c.school_id);
end $$;

create or replace function public.receive_competition_fund(p_id uuid, p_arrived boolean default true) returns void
language plpgsql security definer set search_path = public as $$
declare f competition_funds; c competitions;
begin
  select * into f from competition_funds where id = p_id for update;
  if f.id is null or not public.organizes_competition(f.competition_id) then raise exception 'Only the organizers can do this'; end if;
  if f.funder_id = auth.uid() then raise exception 'You cannot answer your own offer'; end if;
  if f.status <> 'sent' and not (f.status = 'accepted' and p_arrived) then raise exception 'The sponsor has not sent this money yet'; end if;
  select * into c from competitions where id = f.competition_id;
  if p_arrived then
    update competition_funds set status = 'received', received_at = now(), pay_to = '' where id = p_id;   -- the account number is no longer needed
    if f.named and not exists (select 1 from competition_sponsors s where s.competition_id = f.competition_id and lower(s.name) = lower(f.name)) then
      insert into competition_sponsors (competition_id, position, name, url, logo_url) values (f.competition_id, coalesce((select max(position) + 1 from competition_sponsors where competition_id = f.competition_id), 0), f.name, f.url, f.logo_url);
    end if;
  else update competition_funds set status = 'accepted', pay_ref = '', sent_at = null where id = p_id; end if;
  if f.funder_id is not null then perform notify(f.funder_id, 'competition.fund', case when p_arrived then 'Your money arrived. Thank you!' else 'The organizers did not find your payment' end, c.title, '#my/challenges/sponsor'); end if;
  perform audit('competition.fund.received', 'competition', f.competition_id::text, jsonb_build_object('arrived', p_arrived, 'amount', f.amount), c.school_id);
end $$;

-- ---------- What the money was used for ----------
create or replace function public.add_competition_spend(p_comp uuid, p_kind text, p_what text, p_amount numeric) returns uuid
language plpgsql security definer set search_path = public as $$
declare root uuid := public.competition_root(p_comp); got uuid; inn numeric; used numeric; own numeric; part int;
begin
  if auth.uid() is null or not public.organizes_competition(root) then raise exception 'Only the organizers can do this'; end if;
  if coalesce(p_kind, '') not in ('prize', 'cost', 'organizer') then raise exception 'Choose what the money was used for'; end if;
  if length(trim(coalesce(p_what, ''))) < 2 then raise exception 'Write what the money was used for'; end if;
  if p_amount is null or p_amount < 1 then raise exception 'Write the amount in birr'; end if;
  perform pg_advisory_xact_lock(hashtext('spend-' || root::text));
  inn := public.competition_received(root);
  select coalesce(sum(amount), 0), coalesce(sum(amount) filter (where kind = 'organizer'), 0) into used, own from competition_spends where competition_id = root;
  if used + p_amount > inn then raise exception 'That is more than the money that arrived'; end if;
  select share into part from competition_funding where competition_id = root;
  if p_kind = 'organizer' and own + p_amount > inn * coalesce(part, 0) / 100 then raise exception 'That is more than the part the organizers said they keep'; end if;
  insert into competition_spends (competition_id, kind, what, amount, added_by) values (root, p_kind, left(trim(p_what), 120), p_amount, auth.uid()) returning id into got;
  perform audit('competition.spend', 'competition', root::text, jsonb_build_object('kind', p_kind, 'amount', p_amount), (select school_id from competitions where id = root));
  return got;
end $$;

create or replace function public.remove_competition_spend(p_id uuid) returns void
language plpgsql security definer set search_path = public as $$
declare s competition_spends;
begin
  select * into s from competition_spends where id = p_id;
  if s.id is null or not public.organizes_competition(s.competition_id) then raise exception 'Only the organizers can do this'; end if;
  delete from competition_spends where id = p_id;
  perform audit('competition.spend.removed', 'competition', s.competition_id::text, jsonb_build_object('kind', s.kind, 'amount', s.amount), (select school_id from competitions where id = s.competition_id));
end $$;

-- ---------- What each person sees ----------
-- the totals: for everyone who may see the competition
create or replace function public.competition_money(p_comp uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare root uuid := public.competition_root(p_comp); g competition_funding; c competitions;
begin
  if not coalesce(public.competition_visible(p_comp), false) then return null; end if;
  select * into g from competition_funding where competition_id = root;
  if g.competition_id is null then return null; end if;
  select * into c from competitions where id = root;
  return jsonb_build_object('id', root, 'open', g.is_open and c.status = 'published' and c.visibility = 'public', 'goal', g.goal, 'share', g.share, 'note', g.note,
    'received', public.competition_received(root), 'promised', (select coalesce(sum(amount), 0) from competition_funds where competition_id = root and status in ('accepted', 'sent')),
    'sponsors', (select count(*) from competition_funds where competition_id = root and status = 'received'),
    'used', (select jsonb_build_object('prize', coalesce(sum(amount) filter (where kind = 'prize'), 0), 'cost', coalesce(sum(amount) filter (where kind = 'cost'), 0), 'organizer', coalesce(sum(amount) filter (where kind = 'organizer'), 0)) from competition_spends where competition_id = root));
end $$;

-- the organizers' desk: every offer and every line of what was used
create or replace function public.competition_money_desk(p_comp uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare root uuid := public.competition_root(p_comp);
begin
  if auth.uid() is null or not public.organizes_competition(root) then raise exception 'Only the organizers can do this'; end if;
  return jsonb_build_object('money', public.competition_money(root),
    'funds', coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'name', f.name, 'by', coalesce(p.full_name, ''), 'url', f.url, 'amount', f.amount, 'for_what', f.for_what, 'message', f.message, 'named', f.named, 'status', f.status,
        'pay_to', f.pay_to, 'answer', f.answer, 'way', f.pay_way, 'ref', f.pay_ref, 'mine', f.funder_id = auth.uid(), 'created_at', f.created_at, 'sent_at', f.sent_at, 'received_at', f.received_at) order by f.created_at desc)
      from competition_funds f left join profiles p on p.id = f.funder_id where f.competition_id = root and f.status <> 'withdrawn'), '[]'::jsonb),
    'spends', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'kind', s.kind, 'what', s.what, 'amount', s.amount, 'created_at', s.created_at) order by s.created_at) from competition_spends s where s.competition_id = root), '[]'::jsonb));
end $$;

-- the sponsor's own page: each offer, where to send it, and what the money was used for once it arrived
create or replace function public.my_competition_funds() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', f.id, 'competition_id', f.competition_id, 'title', c.title, 'host', coalesce(s.name, 'Supademy'), 'name', f.name, 'amount', f.amount, 'for_what', f.for_what, 'status', f.status,
      'pay_to', f.pay_to, 'answer', f.answer, 'way', f.pay_way, 'ref', f.pay_ref, 'created_at', f.created_at, 'received_at', f.received_at, 'results_at', c.results_at,
      'entrants', (select count(*) from competition_entries e where e.competition_id = c.id), 'schools', (select count(distinct e.school_id) from competition_entries e where e.competition_id = c.id),
      'money', case when f.status = 'received' then public.competition_money(c.id) end,
      'spends', case when f.status = 'received' then coalesce((select jsonb_agg(jsonb_build_object('kind', x.kind, 'what', x.what, 'amount', x.amount, 'created_at', x.created_at) order by x.created_at) from competition_spends x where x.competition_id = c.id), '[]'::jsonb) else '[]'::jsonb end)
    order by f.created_at desc), '[]'::jsonb)
  from (select * from competition_funds where funder_id = auth.uid() order by created_at desc limit 200) f join competitions c on c.id = f.competition_id left join schools s on s.id = c.school_id
$$;

-- competitions that look for sponsors, for the "Sponsor a competition" page
create or replace function public.competitions_to_fund(p_limit int default 30) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(x.j order by x.ends_at), '[]'::jsonb) from (
    select c.ends_at, jsonb_build_object('id', c.id, 'title', c.title, 'subject', c.subject, 'summary', c.summary, 'color', c.color, 'starts_at', c.starts_at, 'ends_at', c.ends_at, 'host', coalesce(s.name, 'Supademy'), 'host_slug', coalesce(s.slug, ''),
      'goal', g.goal, 'share', g.share, 'note', g.note, 'received', public.competition_received(c.id), 'entrants', (select count(*) from competition_entries e where e.competition_id = c.id)) j
    from competition_funding g join competitions c on c.id = g.competition_id left join schools s on s.id = c.school_id
    where g.is_open and c.status = 'published' and c.visibility = 'public' and c.results_at is null
    order by c.ends_at limit greatest(1, least(coalesce(p_limit, 30), 60))) x
$$;

revoke execute on function public.competition_received(uuid), public.tell_organizers(uuid, text, text, text, text), public.set_competition_funding(uuid, boolean, numeric, int, text),
  public.offer_competition_fund(uuid, text, numeric, text, text, text, text, boolean), public.withdraw_competition_fund(uuid), public.sent_competition_fund(uuid, text, text), public.answer_competition_fund(uuid, boolean, text, text),
  public.receive_competition_fund(uuid, boolean), public.add_competition_spend(uuid, text, text, numeric), public.remove_competition_spend(uuid), public.competition_money(uuid), public.competition_money_desk(uuid), public.my_competition_funds(), public.competitions_to_fund(int) from public, anon, authenticated;
grant execute on function public.set_competition_funding(uuid, boolean, numeric, int, text), public.offer_competition_fund(uuid, text, numeric, text, text, text, text, boolean), public.withdraw_competition_fund(uuid), public.sent_competition_fund(uuid, text, text),
  public.answer_competition_fund(uuid, boolean, text, text), public.receive_competition_fund(uuid, boolean), public.add_competition_spend(uuid, text, text, numeric), public.remove_competition_spend(uuid), public.competition_money_desk(uuid), public.my_competition_funds() to authenticated;
grant execute on function public.competition_money(uuid), public.competitions_to_fund(int) to anon, authenticated;

-- "Download my data" also holds what a person offered as a sponsor
do $patch$
declare d text := pg_get_functiondef('public.my_data()'::regprocedure); mark text := '''competitions'', jsonb_build_object(';
begin
  if position('money_you_offered' in d) > 0 then return; end if;
  if position(mark in d) = 0 then raise exception 'my_data() has changed: add competition_funds to it by hand'; end if;
  execute replace(d, mark, mark || $new$
      'money_you_offered', coalesce((select jsonb_agg(jsonb_build_object('competition', c.title, 'name', f.name, 'amount', f.amount, 'message', f.message, 'status', f.status, 'way', f.pay_way, 'payment_number', f.pay_ref, 'made', f.created_at) order by f.created_at)
        from competition_funds f join competitions c on c.id = f.competition_id where f.funder_id = me.id), '[]'::jsonb),$new$);
end $patch$;
notify pgrst, 'reload schema';

-- >>> 20270204120000_supademy_swahili.sql
-- Swahili as a fourth language: a person can keep it as theirs, and notifications come in it. Adds only; safe to run again.
begin;

alter table public.profiles drop constraint if exists profiles_lang_check;
alter table public.profiles add constraint profiles_lang_check check (lang is null or lang in ('en', 'am', 'om', 'sw'));

create or replace function public.set_my_language(p_lang text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Please log in first'; end if;
  if p_lang is null or p_lang not in ('en', 'am', 'om', 'sw') then raise exception 'Choose English (en), Amharic (am), Afaan Oromoo (om) or Swahili (sw)'; end if;
  update profiles set lang = p_lang where id = auth.uid();
end $$;
revoke execute on function public.set_my_language(text) from public, anon;
grant execute on function public.set_my_language(text) to authenticated;

alter table public.notification_templates drop constraint if exists notification_templates_lang_check;
alter table public.notification_templates add constraint notification_templates_lang_check check (lang in ('en', 'am', 'om', 'sw'));

-- the Swahili texts; a notification without one is shown in English
insert into public.notification_templates (template, lang, title, body) values
  ('assignment_marked', 'sw', 'Kazi yako imesahihishwa', '{title}'),
  ('handoff_computer', 'sw', 'Fungua hii kwenye kompyuta yako', 'Umetuma ukurasa huu kutoka kwenye simu yako. Gusa ili uufungue.'),
  ('tutor_approval', 'sw', '{child} anaomba mkufunzi', '{tutor} · {subject}. Mkufunzi haoni chochote hadi ukubali.'),
  ('tutor_approval_yes', 'sw', 'Mzazi wako amekubali', 'Ombi lako kwa {tutor} limetumwa.'),
  ('tutor_approval_no', 'sw', 'Mzazi wako amekataa', 'Ombi lako kwa {tutor} halikutumwa.'),
  ('child_marked', 'sw', '{name}: kazi imesahihishwa', '{title}'),
  ('school_notice', 'sw', 'Tangazo jipya kutoka {school}', '{title}'),
  ('session_fee_claimed', 'sw', 'Familia inasema imekulipa', '{subject} · {date}. Sema kama pesa zimefika.'),
  ('session_fee_received', 'sw', 'Malipo yako yamepokelewa', '{subject} · {date}'),
  ('session_fee_missing', 'sw', 'Mkufunzi hakupokea malipo yako', '{subject} · {date}. Angalia jinsi ulivyolipa, kisha mwambie mkufunzi.'),
  ('session_fee_tutor_paid', 'sw', 'Kipindi kimelipiwa', '{subject} · {date}'),
  ('session_fee_return_tutor', 'sw', 'Rudisha ada', '{subject} · {date} kilighairiwa baada ya malipo. Rudisha pesa, kisha weka alama kuwa zimerudishwa.'),
  ('session_fee_return_family', 'sw', 'Omba kurudishiwa ada', '{subject} · {date} kilighairiwa. Mwombe mkufunzi arudishe ada.'),
  ('deletion_asked', 'sw', 'Ombi la kufuta akaunti', '{name} ameomba akaunti yake ifutwe.'),
  ('tutor_call', 'sw', 'Familia inahitaji mkufunzi: {subject}', '{grade} Mkufunzi wa kwanza kukubali ndiye anayeipata.'),
  ('tutor_call_approval', 'sw', '{child} anaomba mkufunzi', '{subject}. Wakufunzi hawaoni chochote hadi ukubali.'),
  ('tutor_call_yes', 'sw', 'Mzazi wako amekubali', 'Wakufunzi wa {subject} sasa wanaweza kuona ombi lako.'),
  ('tutor_call_no', 'sw', 'Mzazi wako amekataa', 'Ombi lako la {subject} halikutumwa.'),
  ('tutor_call_taken', 'sw', '{tutor} amekubali', '{subject}. Sasa mnaweza kuandikiana na kukubaliana kuhusu kipindi cha kwanza.'),
  ('pay_ways_changed', 'sw', 'Njia ambazo familia hukulipa zimebadilishwa', 'Kama si wewe, badilisha nenosiri lako sasa na uangalie namba.')
on conflict (template, lang) do update set title = excluded.title, body = excluded.body;

notify pgrst, 'reload schema';
commit;

-- >>> 20270205120000_supademy_three_labs.sql
-- Supademy: three built-in labs that were on the site's own list but never in the database's, so the live Labs page did not show them.
--   machines-lab        lever, pulleys, gears and engine
--   electricity-maker   magnet, dam and power line
--   geometry-hands      triangles, circles and heights
-- Only adds the rows to the public list of labs. An admin who has already added, renamed or hidden one keeps their version.
-- Safe to run again.
insert into public.labs (id, subject_id, kind, title, level, blurb, position, branch) values
  ('machines-lab', 'physics', 'builtin', 'Machine workshop: lever, pulleys, gears and engine', 'Grade 9–12', 'Lift a rock with a plank, haul a sack of teff up to the loft, crank gears with your hand, then turn an engine through its four strokes and watch the pressure.', 13, 'Mechanics'),
  ('electricity-maker', 'physics', 'builtin', 'Make electricity: magnet, dam and power line', 'Grade 10–12', 'Push a magnet through a coil with your own hand and light a bulb. Then open the gate of a dam to give a village 220 volts, and send the power to a town without losing it on the way.', 9, 'Electricity'),
  ('geometry-hands', 'math', 'builtin', 'Geometry by hand: triangles, circles and heights', 'Grade 9–10', 'Tear the corners off a triangle and see why they make 180°. Watch c² turn into a² + b², slide points round a circle to find its rules, then measure the stele at Aksum without climbing it.', 4, 'Geometry')
on conflict (id) do nothing;

-- >>> 20270206120000_supademy_school_members.sql
-- A person without a school is not a member of one.
-- The first migration of all puts every student and teacher into the default school, which was right when there was only one. Run
-- again on today's database (as happens with ALL_IN_ONE.sql), it does the same to people who learn on their own, and the school's
-- staff could then find them among their members. This takes those rows out again. It only touches memberships that follow from a
-- person's role (source 'role') and name another school than the person's own; one given by hand stays. Safe to run again.
delete from public.memberships m using public.profiles p
 where p.id = m.user_id and m.source = 'role' and m.school_id is not null and m.school_id is distinct from p.school_id;

-- >>> 20270207120000_supademy_reserved_page_names.sql
-- No school may take the address of a page of the site: supademy.com/about/, /books/, /parents/, /how-it-works/ and, later, /contact/.
-- The list is 20270117140000's with six more names; it is also in packages/contracts/rules.json, and tools/gen-db-contract.py --check
-- fails if they differ. Schools that already exist keep their address. Safe to run again.
create or replace function public.reserved_school_names() returns text[]
language sql immutable set search_path = public as $$
  select array['www', 'app', 'api', 'admin', 'mail', 'email', 'smtp', 'imap', 'pop', 'ftp', 'cdn', 'static', 'assets', 'img', 'images', 'media', 'files', 'content', 'share', 'docs', 'help', 'support', 'blog', 'news', 'status', 'staging', 'test', 'tests', 'dev', 'demo', 'askolar', 'login', 'signin', 'signup', 'join', 'account', 'accounts', 'auth', 'root', 'system', 'secure', 'pay', 'payments', 'billing', 'team', 'school', 'schools', 'mobile', 'web', 'ns1', 'ns2', 'home', 'library', 'tutors', 'compete', 'learn', 'labs', 'explore', 'privacy', 'terms', 'about', 'books', 'contact', 'parents', 'how-it-works', 'supademy']::text[]
$$;
revoke execute on function public.reserved_school_names() from public, anon;
grant execute on function public.reserved_school_names() to authenticated, service_role;
notify pgrst, 'reload schema';

-- Check: this should say 102.
select count(*) as tables_found from information_schema.tables
 where table_schema = 'public' and table_name in ('profiles', 'subjects', 'labs', 'news', 'lab_progress', 'exams', 'exam_questions', 'attempts', 'certificates', 'app_settings', 'ai_usage', 'courses', 'lessons', 'assignments', 'submissions', 'classes', 'class_members', 'class_posts', 'post_comments', 'post_likes', 'ratings', 'team_members', 'projects', 'cv_profiles', 'lab_reports', 'challenges', 'challenge_keys', 'library_books', 'challenge_submissions', 'badges', 'blog_posts', 'blog_comments', 'blog_likes', 'schools', 'memberships', 'guardianships', 'communities', 'community_members', 'audit_log', 'notifications', 'reports', 'school_requests', 'school_pages', 'school_secrets', 'tutor_profiles', 'tutor_requests', 'tutor_messages', 'tutor_reviews', 'school_terms', 'school_sections', 'section_members', 'attendance', 'assessments', 'assessment_scores', 'report_cards', 'family_codes', 'school_events', 'competitions', 'competition_questions', 'competition_keys', 'competition_entries', 'assignment_keys', 'course_units', 'course_sections', 'lecture_notes', 'lecture_questions', 'lecture_question_votes', 'course_announcements', 'course_members', 'course_prices', 'payments', 'lesson_rooms', 'classroom_visits', 'community_requests', 'community_posts', 'community_comments', 'community_likes', 'competition_teams', 'competition_lab_keys', 'competition_prizes', 'competition_sponsors', 'competition_criteria', 'competition_judges', 'competition_marks', 'competition_attempts', 'competition_awards', 'studio_files', 'lesson_boards', 'lesson_items', 'notification_templates', 'notification_prefs', 'device_tokens', 'push_outbox', 'jobs', 'rate_limits', 'idempotency_keys', 'tutor_sessions', 'tutor_calls', 'tutor_pay_ways', 'competition_funding', 'competition_funds', 'competition_spends');
