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
