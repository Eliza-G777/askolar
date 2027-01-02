-- Supademy 1.1: the progress report (one A4 page). One function gathers it, so the page needs one call, and the rule of
-- who may read it is in one place: the student, a linked parent, the student's class teacher, and a tutor they agreed lessons with.
-- A teacher or tutor may add one line to it. Safe to run again.

create table if not exists public.report_notes (
  person_id  uuid not null references public.profiles on delete cascade,
  author_id  uuid not null references public.profiles on delete cascade,
  role       text not null check (role in ('teacher', 'tutor')),
  line       text not null check (length(trim(line)) between 1 and 240),
  updated_at timestamptz not null default now(),
  primary key (person_id, author_id)
);
create index if not exists report_notes_author on public.report_notes (author_id);
alter table public.report_notes enable row level security;
revoke all on public.report_notes from public, anon, authenticated;
grant all on public.report_notes to service_role;

create or replace function public._is_tutor_of(p_person uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and exists (select 1 from tutor_requests r
    where r.tutor_id = auth.uid() and r.status in ('accepted', 'completed')
      and (r.requester_id = p_person or exists (select 1 from guardianships g where g.guardian_id = r.requester_id and g.student_id = p_person and g.status = 'active')))
$$;
create or replace function public._may_report(p_person uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and (p_person = auth.uid() or public.is_guardian_of(p_person) or public.teaches_student(p_person) or public._is_tutor_of(p_person))
$$;

create or replace function public.progress_report(p_person uuid default null, p_from date default null, p_to date default null)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  me uuid := coalesce(p_person, auth.uid());
  a timestamptz; b timestamptz; d1 date := coalesce(p_from, current_date - 30); d2 date := coalesce(p_to, current_date);
  subs jsonb; marks jsonb; att jsonb; w jsonb; note jsonb; pr profiles; sc text; out jsonb;
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  if not public._may_report(me) then raise exception 'Not allowed'; end if;
  if d2 < d1 or d2 - d1 > 400 then raise exception 'Choose a period of up to 400 days'; end if;
  a := d1::timestamptz; b := (d2 + 1)::timestamptz;
  select * into pr from profiles where id = me;
  select name into sc from schools where id = pr.school_id;
  select coalesce(jsonb_agg(x order by x->>'name'), '[]') into subs from (
    select jsonb_build_object('id', s.id, 'name', s.name,
      'labs_total', (select count(*) from labs l where l.subject_id = s.id and l.published),
      'labs_need', least((select count(*) from labs l where l.subject_id = s.id and l.published), 10),
      'labs_saved', (select count(*) from lab_progress p join labs l on l.id = p.lab_id and l.subject_id = s.id and l.published where p.user_id = me and (p.completed or p.seconds >= 60)),
      'labs_done', (select count(*) from lab_progress p join labs l on l.id = p.lab_id and l.subject_id = s.id and l.published where p.user_id = me and p.completed),
      'labs_in_period', (select count(*) from lab_progress p join labs l on l.id = p.lab_id and l.subject_id = s.id and l.published where p.user_id = me and p.last_at >= a and p.last_at < b and (p.completed or p.seconds >= 60)),
      'exams', (select coalesce(jsonb_agg(jsonb_build_object('title', e.title, 'percent', t.percent, 'passed', t.passed, 'at', t.submitted_at) order by t.submitted_at desc), '[]')
                from (select distinct on (a2.exam_id) a2.* from attempts a2 where a2.user_id = me and a2.submitted_at >= a and a2.submitted_at < b order by a2.exam_id, a2.percent desc) t
                join exams e on e.id = t.exam_id where e.subject_id = s.id)) x
    from subjects s where s.published) q
  where (x->>'labs_total')::int > 0;
  select coalesce(jsonb_agg(jsonb_build_object('title', asg.title, 'grade', su.grade, 'at', su.graded_at) order by su.graded_at desc), '[]') into marks
    from submissions su join assignments asg on asg.id = su.assignment_id
   where su.user_id = me and su.grade is not null and su.graded_at >= a and su.graded_at < b;
  select case when exists (select 1 from attendance t where t.user_id = me) then
    (select jsonb_build_object('present', count(*) filter (where status = 'present'), 'late', count(*) filter (where status = 'late'),
            'absent', count(*) filter (where status = 'absent'), 'excused', count(*) filter (where status = 'excused'))
       from attendance t where t.user_id = me and t.day between d1 and d2) end into att;
  select jsonb_build_object('unit', g.unit, 'target', g.target, 'done', public._week_done(public._week_of(me, (date_trunc('week', now() at time zone 'UTC'))::date), g.unit)) into w from weekly_goals g where g.user_id = me;
  select jsonb_build_object('text', n.line, 'role', n.role, 'at', n.updated_at) into note
    from report_notes n where n.person_id = me order by n.updated_at desc limit 1;
  out := jsonb_build_object('person', jsonb_build_object('id', me, 'name', public.display_name(me), 'grade', pr.grade, 'school', sc),
    'from', d1, 'to', d2, 'subjects', subs, 'marks', marks, 'attendance', att,
    'goal', w,
    'line', note, 'may_write_line', (me <> auth.uid() and (public.teaches_student(me) or public._is_tutor_of(me))),
    'labs_in_period', (select count(*) from lab_progress p where p.user_id = me and p.last_at >= a and p.last_at < b and (p.completed or p.seconds >= 60)),
    'minutes_in_period', (select coalesce(sum(p.seconds), 0) / 60 from lab_progress p where p.user_id = me and p.last_at >= a and p.last_at < b),
    'certificates', (select count(*) from certificates c where c.user_id = me and c.issued_at >= a and c.issued_at < b));
  return out;
end $$;

create or replace function public.set_report_line(p_person uuid, p_line text) returns void
language plpgsql security definer set search_path = public as $$
declare r text; v text := trim(coalesce(p_line, ''));
begin
  if auth.uid() is null then raise exception 'Please log in'; end if;
  if p_person = auth.uid() then raise exception 'Not allowed'; end if;
  if public.teaches_student(p_person) then r := 'teacher'; elsif public._is_tutor_of(p_person) then r := 'tutor'; else raise exception 'Not allowed'; end if;
  if v = '' then delete from report_notes where person_id = p_person and author_id = auth.uid(); return; end if;
  if length(v) > 240 then raise exception 'Keep it to one line (240 letters)'; end if;
  insert into report_notes (person_id, author_id, role, line, updated_at) values (p_person, auth.uid(), r, v, clock_timestamp())
    on conflict (person_id, author_id) do update set line = excluded.line, role = excluded.role, updated_at = clock_timestamp();
end $$;

revoke all on function public._is_tutor_of(uuid), public._may_report(uuid) from public, anon, authenticated;
grant execute on function public._is_tutor_of(uuid), public._may_report(uuid) to service_role;
revoke all on function public.progress_report(uuid, date, date), public.set_report_line(uuid, text) from public, anon;
grant execute on function public.progress_report(uuid, date, date), public.set_report_line(uuid, text) to authenticated, service_role;

notify pgrst, 'reload schema';
