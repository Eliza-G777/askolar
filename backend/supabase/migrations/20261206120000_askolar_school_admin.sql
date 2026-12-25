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
