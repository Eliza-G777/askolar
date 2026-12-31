-- Marks go up the school: a teacher hands in the marks of a class for a term, the homeroom teachers of its students see that, the head of the
-- department approves them or sends them back with a note, and the head reports to the director. One call gives each person what waits for them.
-- Only adds. It locks nothing: who may write a mark is decided by the existing rules, and marks changed after they were handed in are shown as changed.
-- Needs 20270208120000_supademy_school_office.sql. Safe to run again.

create table if not exists public.mark_reports (
  class_id     uuid not null references public.classes on delete cascade,
  term_id      uuid not null references public.school_terms on delete cascade,
  status       text not null default 'open' check (status in ('open','submitted','approved','returned')),
  note         text not null default '' check (length(note) <= 500),
  submitted_by uuid references public.profiles on delete set null,
  submitted_at timestamptz,
  review_note  text not null default '' check (length(review_note) <= 500),
  reviewed_by  uuid references public.profiles on delete set null,
  reviewed_at  timestamptz,
  reminded_at  timestamptz,
  primary key (class_id, term_id)
);
create table if not exists public.department_reports (
  department_id uuid not null references public.school_departments on delete cascade,
  term_id       uuid not null references public.school_terms on delete cascade,
  note          text not null default '' check (length(note) <= 1000),
  sent_by       uuid references public.profiles on delete set null,
  sent_at       timestamptz not null default now(),
  read_by       uuid references public.profiles on delete set null,
  read_at       timestamptz,
  primary key (department_id, term_id)
);
create index if not exists mark_reports_term on public.mark_reports (term_id);
create index if not exists mark_reports_submitted_by on public.mark_reports (submitted_by);
create index if not exists mark_reports_reviewed_by on public.mark_reports (reviewed_by);
create index if not exists department_reports_term on public.department_reports (term_id);
create index if not exists department_reports_sent_by on public.department_reports (sent_by);
create index if not exists department_reports_read_by on public.department_reports (read_by);
alter table public.mark_reports enable row level security;         -- no policy: only the functions below reach them
alter table public.department_reports enable row level security;
revoke all on public.mark_reports, public.department_reports from anon, authenticated;

/* ---------- Who is above whom ---------- */
-- the department of the class's own teacher, if it has a head
create or replace function public.class_department(p_class uuid) returns uuid
language sql stable security definer set search_path = public as $$
  select d.id from classes c join school_staff s on s.user_id = c.owner_id and s.school_id = c.school_id
    join school_departments d on d.id = s.department_id and d.head_id is not null where c.id = p_class
$$;
-- the head of that department (never for their own class), or a leader of the school
create or replace function public.can_review_marks(p_class uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from classes c where c.id = p_class and c.school_id is not null
    and (public.school_leader_of(c.school_id) or (c.owner_id is distinct from auth.uid() and public.department_head_of(public.class_department(c.id)))))
$$;
create or replace function public.homeroom_of_class(p_class uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from classes c join school_sections s on s.school_id = c.school_id and s.homeroom_teacher = auth.uid() and not s.archived
    join section_members sm on sm.section_id = s.id join class_members m on m.class_id = c.id and m.user_id = sm.user_id and m.role = 'student'
    where c.id = p_class and public.staff_in(c.school_id))
$$;
-- the director, principal and vice principals; a school that has not set them: its admins
create or replace function public.tell_school_leaders(p_school uuid, p_kind text, p_title text, p_body text, p_link text) returns void
language plpgsql security definer set search_path = public as $$
declare u uuid; n int := 0;
begin
  for u in select s.user_id from school_staff s join profiles p on p.id = s.user_id and p.school_id = p_school and p.role in ('teacher','admin')
            where s.school_id = p_school and s.office in ('director','principal','vice_principal') and s.status <> 'paused' loop
    n := n + 1; if u is distinct from auth.uid() then perform notify(u, p_kind, p_title, p_body, p_link); end if;
  end loop;
  if n = 0 then
    for u in select user_id from memberships where school_id = p_school and role = 'school_admin' and status = 'active' and user_id is distinct from auth.uid() loop
      perform notify(u, p_kind, p_title, p_body, p_link); end loop;
  end if;
end $$;

/* ---------- What each step does ---------- */
create or replace function public.hand_in_marks(p_class uuid, p_term uuid, p_note text default '') returns void
language plpgsql security definer set search_path = public as $$
declare c classes; h uuid; who text; dep uuid := class_department(p_class);
begin
  select * into c from classes where id = p_class;
  if c.id is null or c.school_id is null or c.owner_id is distinct from auth.uid() or not staff_in(c.school_id) then raise exception 'Only the teacher of the class can hand in its marks'; end if;
  if not exists (select 1 from school_terms where id = p_term and school_id = c.school_id) then raise exception 'That term belongs to another school'; end if;
  if not exists (select 1 from assessments where class_id = p_class and term_id = p_term and published) then raise exception 'Add at least one test or task for this term first'; end if;
  insert into mark_reports (class_id, term_id, status, note, submitted_by, submitted_at) values (p_class, p_term, 'submitted', left(trim(coalesce(p_note, '')), 500), auth.uid(), now())
  on conflict (class_id, term_id) do update set status = 'submitted', note = excluded.note, submitted_by = excluded.submitted_by, submitted_at = now(), review_note = '', reviewed_by = null, reviewed_at = null;
  select full_name into who from profiles where id = auth.uid();
  select head_id into h from school_departments where id = dep;
  if h is not null and h <> auth.uid() then perform notify(h, 'marks.handed_in', 'Marks to check', c.name || ', ' || who, '#my/school/reports');
  else perform tell_school_leaders(c.school_id, 'marks.handed_in', 'Marks to check', c.name || ', ' || who, '#my/school/reports'); end if;
  for h in select distinct s.homeroom_teacher from school_sections s join section_members sm on sm.section_id = s.id join class_members m on m.user_id = sm.user_id and m.class_id = p_class and m.role = 'student'
            where s.school_id = c.school_id and not s.archived and s.homeroom_teacher is not null and s.homeroom_teacher <> auth.uid() loop
    perform notify(h, 'marks.handed_in', 'Marks handed in for your section', c.name || ', ' || who, '#my/school/reports'); end loop;
  perform audit('marks.hand_in', 'class', p_class::text, jsonb_build_object('name', c.name), c.school_id);
end $$;

create or replace function public.review_marks(p_class uuid, p_term uuid, p_ok boolean, p_note text default '') returns void
language plpgsql security definer set search_path = public as $$
declare c classes; r mark_reports; n text := left(trim(coalesce(p_note, '')), 500);
begin
  if not can_review_marks(p_class) then raise exception 'Only the head of the department and the school''s leaders can check these marks'; end if;
  select * into c from classes where id = p_class;
  select * into r from mark_reports where class_id = p_class and term_id = p_term for update;
  if r.class_id is null or r.status <> 'submitted' then raise exception 'These marks are not handed in'; end if;
  if not coalesce(p_ok, false) and n = '' then raise exception 'Write what needs to change'; end if;
  update mark_reports set status = case when p_ok then 'approved' else 'returned' end, review_note = n, reviewed_by = auth.uid(), reviewed_at = now() where class_id = p_class and term_id = p_term;
  if r.submitted_by is distinct from auth.uid() then
    perform notify(r.submitted_by, 'marks.reviewed', case when p_ok then 'Your marks are approved' else 'Your marks came back' end, c.name || case when n = '' then '' else ': ' || n end, '#my/school/reports'); end if;
  perform audit(case when p_ok then 'marks.approve' else 'marks.return' end, 'class', p_class::text, jsonb_build_object('name', c.name), c.school_id);
end $$;

-- one press, at most once a day for each class
create or replace function public.remind_marks(p_class uuid, p_term uuid) returns void
language plpgsql security definer set search_path = public as $$
declare c classes; r mark_reports;
begin
  if not (can_review_marks(p_class) or homeroom_of_class(p_class)) then raise exception 'Only the homeroom teacher, the head of the department and the school''s leaders can remind a teacher'; end if;
  select * into c from classes where id = p_class;
  if not exists (select 1 from school_terms where id = p_term and school_id = c.school_id) then raise exception 'That term belongs to another school'; end if;
  insert into mark_reports (class_id, term_id) values (p_class, p_term) on conflict do nothing;
  select * into r from mark_reports where class_id = p_class and term_id = p_term for update;
  if r.status in ('submitted','approved') then raise exception 'These marks are already handed in'; end if;
  if r.reminded_at > now() - interval '20 hours' then raise exception 'This teacher was already reminded today'; end if;
  update mark_reports set reminded_at = now() where class_id = p_class and term_id = p_term;
  perform notify(c.owner_id, 'marks.reminder', 'Please hand in the marks', c.name, '#my/school/reports');
end $$;

create or replace function public.send_department_report(p_department uuid, p_term uuid, p_note text default '') returns void
language plpgsql security definer set search_path = public as $$
declare d school_departments;
begin
  select * into d from school_departments where id = p_department;
  if d.id is null or not department_head_of(p_department) then raise exception 'Only the head of the department can send its report'; end if;
  if not exists (select 1 from school_terms where id = p_term and school_id = d.school_id) then raise exception 'That term belongs to another school'; end if;
  insert into department_reports (department_id, term_id, note, sent_by) values (p_department, p_term, left(trim(coalesce(p_note, '')), 1000), auth.uid())
  on conflict (department_id, term_id) do update set note = excluded.note, sent_by = excluded.sent_by, sent_at = now(), read_by = null, read_at = null;
  perform tell_school_leaders(d.school_id, 'report.department', 'A department sent its report', d.name, '#my/school/reports');
  perform audit('department.report', 'department', p_department::text, jsonb_build_object('name', d.name), d.school_id);
end $$;
create or replace function public.read_department_report(p_department uuid, p_term uuid) returns void
language plpgsql security definer set search_path = public as $$
declare d school_departments; r department_reports;
begin
  select * into d from school_departments where id = p_department;
  if d.id is null or not school_leader_of(d.school_id) then raise exception 'Only the school''s leaders can see this'; end if;
  update department_reports set read_by = auth.uid(), read_at = now() where department_id = p_department and term_id = p_term and read_at is null returning * into r;
  if r.department_id is not null and r.sent_by is distinct from auth.uid() then perform notify(r.sent_by, 'report.department', 'Your department''s report was read', d.name, '#my/school/reports'); end if;
end $$;

/* ---------- One call: what waits for this person ---------- */
create or replace function public.report_rows(p_classes uuid[], p_term uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  with cls as (select c.id, c.name, c.owner_id, (select count(*) from class_members m where m.class_id = c.id and m.role = 'student') as students from classes c where c.id = any(p_classes)),
  k as (select a.class_id, a.kind, count(distinct a.id) as tasks, count(s.score) as entered, sum(a.weight * s.score / a.max_points) as got, sum(a.weight) filter (where s.score is not null) as weight, max(s.updated_at) as last
          from assessments a left join assessment_scores s on s.assessment_id = a.id where a.class_id = any(p_classes) and a.published and a.term_id = p_term group by a.class_id, a.kind),
  m as (select class_id, sum(tasks) as tasks, sum(entered) as entered, round(100 * sum(got) / nullif(sum(weight), 0), 1) as average, max(last) as last, jsonb_object_agg(kind, jsonb_build_object('tasks', tasks, 'entered', entered)) as kinds from k group by class_id)
  select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'teacher_id', c.owner_id, 'teacher', p.full_name, 'students', c.students,
      'kinds', coalesce(m.kinds, '{}'), 'tasks', coalesce(m.tasks, 0), 'entered', coalesce(m.entered, 0), 'expected', coalesce(m.tasks, 0) * c.students, 'average', m.average,
      'status', coalesce(r.status, 'open'), 'note', coalesce(r.note, ''), 'review_note', coalesce(r.review_note, ''), 'submitted_at', r.submitted_at, 'reviewed_at', r.reviewed_at,
      'changed', coalesce(r.status in ('submitted','approved') and m.last > r.submitted_at, false), 'reminded', coalesce(r.reminded_at > now() - interval '20 hours', false)) order by c.name), '[]')
  from cls c left join profiles p on p.id = c.owner_id left join m on m.class_id = c.id left join mark_reports r on r.class_id = c.id and r.term_id = p_term
$$;
create or replace function public.department_report(p_department uuid, p_term uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('note', r.note, 'sent_at', r.sent_at, 'by', p.full_name, 'read_at', r.read_at) from department_reports r left join profiles p on p.id = r.sent_by where r.department_id = p_department and r.term_id = p_term
$$;
create or replace function public.school_reports(p_school uuid, p_term uuid default null, p_department uuid default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare t school_terms; me uuid := auth.uid(); leader boolean; r jsonb;
begin
  if not coalesce(staff_in(p_school), false) then raise exception 'Only the staff of the school can see this'; end if;
  leader := school_leader_of(p_school);
  select * into t from school_terms where school_id = p_school and (p_term is null or id = p_term) order by is_current desc, (current_date between starts_on and ends_on) desc, starts_on desc limit 1;
  if t.id is null and p_term is not null then raise exception 'That term belongs to another school'; end if;
  if p_department is not null and not (exists (select 1 from school_departments where id = p_department and school_id = p_school) and (leader or department_head_of(p_department))) then
    raise exception 'Only the head of the department and the school''s leaders can see this'; end if;
  if t.id is null then return jsonb_build_object('term', null, 'leader', leader); end if;
  r := jsonb_build_object('term', jsonb_build_object('id', t.id, 'name', t.name, 'ends_on', t.ends_on), 'leader', leader);
  if p_department is not null then
    return r || (select jsonb_build_object('department', jsonb_build_object('id', d.id, 'name', d.name, 'head_id', d.head_id, 'report', department_report(d.id, t.id),
        'classes', report_rows(array(select c.id from classes c join school_staff s on s.user_id = c.owner_id and s.school_id = p_school and s.department_id = d.id where c.school_id = p_school and not c.archived), t.id)))
      from school_departments d where d.id = p_department);
  end if;
  r := r || jsonb_build_object(
    'mine', report_rows(array(select id from classes where school_id = p_school and owner_id = me and not archived), t.id),
    -- the homeroom teacher sees where the marks of the section stand; the notes between a teacher and the head stay with them
    'homeroom', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name, 'classes', (select coalesce(jsonb_agg(x - 'note' - 'review_note'), '[]') from jsonb_array_elements(report_rows(array(
          select distinct m.class_id from section_members sm join class_members m on m.user_id = sm.user_id and m.role = 'student' join classes c on c.id = m.class_id and c.school_id = p_school and not c.archived where sm.section_id = s.id), t.id)) x)) order by s.name)
        from school_sections s where s.school_id = p_school and s.homeroom_teacher = me and not s.archived), '[]'),
    'heads', coalesce((select jsonb_agg(jsonb_build_object('id', d.id, 'name', d.name, 'report', department_report(d.id, t.id),
          'classes', report_rows(array(select c.id from classes c join school_staff s on s.user_id = c.owner_id and s.school_id = p_school and s.department_id = d.id where c.school_id = p_school and not c.archived), t.id)) order by d.name)
        from school_departments d where d.school_id = p_school and d.head_id = me), '[]'));
  if not leader then return r; end if;
  return r || (with c as (
      select c.id, sd.id as department_id, sd.id is null or sd.head_id = c.owner_id as ours, coalesce(m.status, 'open') as status from classes c left join school_staff s on s.user_id = c.owner_id and s.school_id = p_school
        left join school_departments sd on sd.id = s.department_id and sd.head_id is not null left join mark_reports m on m.class_id = c.id and m.term_id = t.id where c.school_id = p_school and not c.archived),
    sec as (select distinct sm.section_id, m.class_id from school_sections s join section_members sm on sm.section_id = s.id join class_members m on m.user_id = sm.user_id and m.role = 'student' where s.school_id = p_school and not s.archived)
    select jsonb_build_object(
      'total', (select count(*) from c), 'handed', (select count(*) from c where status in ('submitted','approved')), 'approved', (select count(*) from c where status = 'approved'),
      'departments', coalesce((select jsonb_agg(jsonb_build_object('id', d.id, 'name', d.name, 'head', p.full_name, 'report', department_report(d.id, t.id), 'total', (select count(*) from c where department_id = d.id),
          'handed', (select count(*) from c where department_id = d.id and status in ('submitted','approved')), 'approved', (select count(*) from c where department_id = d.id and status = 'approved')) order by d.name)
        from school_departments d join profiles p on p.id = d.head_id where d.school_id = p_school), '[]'),
      'sections', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name, 'homeroom', (select full_name from profiles where id = s.homeroom_teacher), 'total', (select count(*) from sec join c on c.id = sec.class_id where sec.section_id = s.id),
          'handed', (select count(*) from sec join c on c.id = sec.class_id where sec.section_id = s.id and c.status in ('submitted','approved'))) order by s.grade, s.name) from school_sections s where s.school_id = p_school and not s.archived), '[]'),
      'others', report_rows(array(select id from c where ours), t.id)));   -- teachers without a head, and the heads' own classes: the leaders check these
end $$;

/* ---------- Who may call what ---------- */
revoke all on function public.class_department(uuid), public.can_review_marks(uuid), public.homeroom_of_class(uuid), public.tell_school_leaders(uuid, text, text, text, text), public.report_rows(uuid[], uuid),
  public.department_report(uuid, uuid), public.hand_in_marks(uuid, uuid, text), public.review_marks(uuid, uuid, boolean, text), public.remind_marks(uuid, uuid), public.send_department_report(uuid, uuid, text),
  public.read_department_report(uuid, uuid), public.school_reports(uuid, uuid, uuid) from public, anon, authenticated;
grant execute on function public.hand_in_marks(uuid, uuid, text), public.review_marks(uuid, uuid, boolean, text), public.remind_marks(uuid, uuid), public.send_department_report(uuid, uuid, text),
  public.read_department_report(uuid, uuid), public.school_reports(uuid, uuid, uuid) to authenticated, service_role;
