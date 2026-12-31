-- The school office: who holds which office (director, principal, head of department), departments, a pause for a member of staff,
-- one picture of the whole school for its leaders, a page for each section, and results opened with a code from a printed slip.
-- Only adds. No existing rule changes: what a teacher or a school admin may write stays as it was, and an office gives a view, never more power.
-- Safe to run again.

/* ---------- Departments and offices ---------- */
create table if not exists public.school_departments (
  id         uuid primary key default gen_random_uuid(),
  school_id  uuid not null references public.schools on delete cascade,
  name       text not null check (length(trim(name)) between 2 and 60),
  head_id    uuid references public.profiles on delete set null,
  created_at timestamptz not null default now(),
  unique (school_id, name)
);
create table if not exists public.school_staff (
  school_id     uuid not null references public.schools on delete cascade,
  user_id       uuid not null references public.profiles on delete cascade,
  office        text not null default 'teacher' check (office in ('director','principal','vice_principal','registrar','teacher','other')),
  title         text not null default '' check (length(title) <= 80),
  department_id uuid references public.school_departments on delete set null,
  status        text not null default 'active' check (status in ('active','leave','paused')),
  updated_by    uuid references public.profiles on delete set null,
  updated_at    timestamptz not null default now(),
  primary key (school_id, user_id)
);
create index if not exists school_staff_user on public.school_staff (user_id);
create index if not exists school_staff_department on public.school_staff (department_id);
create index if not exists school_departments_head on public.school_departments (head_id);
create index if not exists school_staff_updated_by on public.school_staff (updated_by);
alter table public.school_departments enable row level security;
alter table public.school_staff enable row level security;
-- colleagues read both; nobody writes to them directly, only through the functions below
drop policy if exists "departments read" on public.school_departments;
create policy "departments read" on public.school_departments for select using (school_id = (select public.my_staff_school()) or (select public.is_admin()));
drop policy if exists "school staff read" on public.school_staff;
create policy "school staff read" on public.school_staff for select using (school_id = (select public.my_staff_school()) or (select public.is_admin()));
revoke all on public.school_departments, public.school_staff from anon, authenticated;
grant select on public.school_departments, public.school_staff to authenticated;

-- somebody who leaves a school leaves their office there too, so they do not get it back by joining again
create or replace function public.leave_school_office() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.school_id is distinct from old.school_id then
    delete from school_staff where user_id = new.id and school_id is distinct from new.school_id;
    update school_departments set head_id = null where head_id = new.id and school_id is distinct from new.school_id;
  elsif old.role = 'pending' and new.role = 'teacher' then   -- approved again, by whichever button
    update school_staff set status = 'active', updated_at = now() where user_id = new.id and status = 'paused';
  end if;
  return new;
end $$;
drop trigger if exists profiles_leave_office on public.profiles;
create trigger profiles_leave_office after update of school_id, role on public.profiles for each row execute function public.leave_school_office();

-- may this person see the picture of the whole school? Its admins, and a director, principal or vice principal who is not paused.
create or replace function public.school_leader_of(p_school uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select public.school_admin_of(p_school) or exists (
    select 1 from school_staff s join profiles p on p.id = s.user_id
     where s.user_id = auth.uid() and s.school_id = p_school and s.status <> 'paused' and s.office in ('director','principal','vice_principal')
       and p.school_id = p_school and p.role in ('teacher','admin'))
$$;
create or replace function public.department_head_of(p_department uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from school_departments d join profiles p on p.id = d.head_id
    where d.id = p_department and d.head_id = auth.uid() and p.school_id = d.school_id and p.role in ('teacher','admin'))
$$;

create or replace function public.save_department(p_school uuid, p_id uuid, p_name text, p_head uuid) returns uuid
language plpgsql security definer set search_path = public as $$
declare d uuid := p_id; n text := trim(coalesce(p_name, ''));
begin
  if not school_admin_of(p_school) then raise exception 'Only the school''s admins can change departments'; end if;
  if length(n) < 2 or length(n) > 60 then raise exception 'Give the department a name'; end if;
  if p_head is not null and not exists (select 1 from profiles where id = p_head and school_id = p_school and role in ('teacher','admin')) then
    raise exception 'The head must be a teacher of this school'; end if;
  if exists (select 1 from school_departments where school_id = p_school and lower(name) = lower(n) and id is distinct from p_id) then
    raise exception 'Another department has that name'; end if;
  if d is null then insert into school_departments (school_id, name, head_id) values (p_school, n, p_head) returning id into d;
  else update school_departments set name = n, head_id = p_head where id = d and school_id = p_school;
    if not found then raise exception 'Department not found'; end if; end if;
  perform audit('department.save', 'department', d::text, jsonb_build_object('name', n), p_school);
  return d;
end $$;
create or replace function public.delete_department(p_id uuid) returns void
language plpgsql security definer set search_path = public as $$
declare d school_departments;
begin
  select * into d from school_departments where id = p_id;
  if d.id is null or not school_admin_of(d.school_id) then raise exception 'Only the school''s admins can change departments'; end if;
  delete from school_departments where id = p_id;
  perform audit('department.delete', 'department', p_id::text, jsonb_build_object('name', d.name), d.school_id);
end $$;

-- an office, a title, a department, and whether the person is on leave
create or replace function public.save_school_staff(p_user uuid, p_office text, p_title text, p_department uuid, p_on_leave boolean) returns void
language plpgsql security definer set search_path = public as $$
declare t profiles;
begin
  select * into t from profiles where id = p_user;
  if t.id is null or t.school_id is null or not school_admin_of(t.school_id) then raise exception 'Only the school''s admins can do this'; end if;
  if t.role not in ('teacher','admin') then raise exception 'Only staff of the school can hold an office'; end if;
  if coalesce(p_office, '') not in ('director','principal','vice_principal','registrar','teacher','other') then raise exception 'Choose an office from the list'; end if;
  if p_department is not null and not exists (select 1 from school_departments where id = p_department and school_id = t.school_id) then
    raise exception 'That department belongs to another school'; end if;
  insert into school_staff (school_id, user_id, office, title, department_id, status, updated_by, updated_at)
  values (t.school_id, p_user, p_office, left(trim(coalesce(p_title, '')), 80), p_department, case when p_on_leave then 'leave' else 'active' end, auth.uid(), now())
  on conflict (school_id, user_id) do update set office = excluded.office, title = excluded.title, department_id = excluded.department_id,
    status = excluded.status, updated_by = excluded.updated_by, updated_at = now();
  perform audit('staff.office', 'user', p_user::text, jsonb_build_object('office', p_office, 'name', t.full_name), t.school_id);
end $$;

-- pause: the account waits, as before it was approved, so every rule for staff refuses it at once. Their classes and marks stay.
create or replace function public.pause_school_staff(p_user uuid, p_pause boolean) returns void
language plpgsql security definer set search_path = public as $$
declare t profiles;
begin
  select * into t from profiles where id = p_user for update;
  if t.id is null or t.school_id is null or not school_admin_of(t.school_id) then raise exception 'Only the school''s admins can do this'; end if;
  if t.role = 'admin' then raise exception 'This account is managed by the Askolar team'; end if;   -- the words the other school functions use
  if p_user = auth.uid() then raise exception 'You cannot pause your own account'; end if;
  perform set_config('brana.role_ok', '1', true);
  if p_pause then
    if t.role <> 'teacher' then raise exception 'Only a teacher of the school can be paused'; end if;
    if exists (select 1 from memberships where user_id = p_user and school_id = t.school_id and role = 'school_admin' and status = 'active') then
      raise exception 'Stop their admin rights first, then pause the account'; end if;
    insert into school_staff (school_id, user_id, status, updated_by) values (t.school_id, p_user, 'paused', auth.uid())
    on conflict (school_id, user_id) do update set status = 'paused', updated_by = auth.uid(), updated_at = now();
    update profiles set role = 'pending' where id = p_user;
  else
    if t.role <> 'pending' or not exists (select 1 from school_staff where user_id = p_user and school_id = t.school_id and status = 'paused') then
      raise exception 'This account is not paused'; end if;
    update profiles set role = 'teacher', independent = false where id = p_user;
    update school_staff set status = 'active', updated_by = auth.uid(), updated_at = now() where user_id = p_user and school_id = t.school_id;
  end if;
  perform audit(case when p_pause then 'staff.pause' else 'staff.resume' end, 'user', p_user::text, jsonb_build_object('name', t.full_name), t.school_id);
end $$;

/* ---------- One picture of the school, or of one department ---------- */
create or replace function public.school_office(p_school uuid, p_department uuid default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare t school_terms; leader boolean := school_leader_of(p_school); r jsonb;
begin
  if p_department is null then
    if not leader then raise exception 'Only the school''s leaders can see this'; end if;
  elsif not exists (select 1 from school_departments where id = p_department and school_id = p_school) or not (leader or department_head_of(p_department)) then
    raise exception 'Only the head of the department and the school''s leaders can see this'; end if;
  select * into t from school_terms where school_id = p_school order by is_current desc, (current_date between starts_on and ends_on) desc, starts_on desc limit 1;
  with staff as (
    select p.id, p.full_name, coalesce(s.office, 'teacher') as office, coalesce(s.title, '') as title, s.department_id, coalesce(s.status, 'active') as status
      from profiles p left join school_staff s on s.user_id = p.id and s.school_id = p_school
     where p.school_id = p_school and p.role in ('teacher','admin') and (p_department is null or s.department_id = p_department)),
  cls as (
    select c.id, c.name, c.subject_id, c.owner_id,
           (select count(*) from class_members m where m.class_id = c.id and m.role = 'student') as students
      from classes c where c.school_id = p_school and not c.archived and (p_department is null or c.owner_id in (select id from staff))),
  marks as (
    select c.id, count(distinct a.id) as tasks, count(s.score) as entered, max(s.updated_at)::date as last_mark,
           round(100 * sum(a.weight * s.score / a.max_points) / nullif(sum(a.weight) filter (where s.score is not null), 0), 1) as average
      from cls c join assessments a on a.class_id = c.id and a.published and (t.id is null or a.term_id = t.id)
      left join assessment_scores s on s.assessment_id = a.id group by c.id),
  rows as (
    select c.*, coalesce(m.tasks, 0) as tasks, coalesce(m.entered, 0) as entered, coalesce(m.tasks, 0) * c.students as expected, m.last_mark, m.average
      from cls c left join marks m on m.id = c.id)
  select jsonb_build_object(
    'term', case when t.id is null then null else jsonb_build_object('id', t.id, 'name', t.name, 'ends_on', t.ends_on) end,
    'staff', coalesce((select jsonb_agg(jsonb_build_object('id', x.id, 'full_name', x.full_name, 'office', x.office, 'title', x.title, 'department_id', x.department_id, 'status', x.status,
        'classes', (select count(*) from rows where owner_id = x.id), 'tasks', (select coalesce(sum(tasks), 0) from rows where owner_id = x.id),
        'entered', (select coalesce(sum(entered), 0) from rows where owner_id = x.id), 'expected', (select coalesce(sum(expected), 0) from rows where owner_id = x.id),
        'last_mark', (select max(last_mark) from rows where owner_id = x.id)) order by x.full_name) from staff x), '[]'),
    'classes', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'name', name, 'teacher_id', owner_id, 'students', students, 'tasks', tasks, 'entered', entered, 'expected', expected, 'average', average) order by name) from rows), '[]'),
    'departments', coalesce((select jsonb_agg(jsonb_build_object('id', d.id, 'name', d.name, 'head_id', d.head_id, 'staff', (select count(*) from staff where department_id = d.id)) order by d.name)
        from school_departments d where d.school_id = p_school and (p_department is null or d.id = p_department)), '[]')) into r;
  if p_department is null then
    r := r || jsonb_build_object(
      'students', (select count(*) from profiles where school_id = p_school and role = 'student'),
      'waiting', (select count(*) from profiles p where p.school_id = p_school and p.role = 'pending' and not exists (select 1 from school_staff s where s.user_id = p.id and s.school_id = p_school and s.status = 'paused')),
      'sections', coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'name', s.name, 'grade', s.grade, 'homeroom', (select full_name from profiles where id = s.homeroom_teacher),
          'students', (select count(*) from section_members m where m.section_id = s.id),
          'marked', a.marked, 'here', a.here, 'absent', a.absent,
          'published', (select count(*) from report_cards rc join section_members m on m.user_id = rc.user_id where m.section_id = s.id and rc.term_id = t.id and rc.published)) order by s.grade, s.name)
        from school_sections s cross join lateral (
          select count(*) as marked, count(*) filter (where status in ('present','late')) as here, count(*) filter (where status = 'absent') as absent
            from attendance where section_id = s.id and day = current_date) a
        where s.school_id = p_school and not s.archived), '[]'));
  end if;
  return r;
end $$;

/* ---------- A student's own section ---------- */
create or replace function public.my_section() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('id', s.id, 'name', s.name, 'grade', s.grade, 'homeroom', (select full_name from profiles where id = s.homeroom_teacher),
    'students', (select count(*) from section_members x where x.section_id = s.id),
    'today', (select status from attendance where section_id = s.id and user_id = auth.uid() and day = current_date),
    'term', (select name from school_terms where id = t.id),
    'classes', coalesce((select jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'teacher', (select full_name from profiles where id = c.owner_id),
        'percent', public.class_percent(c.id, auth.uid(), t.id),
        'marked', (select count(*) from assessments a join assessment_scores v on v.assessment_id = a.id and v.user_id = auth.uid() and v.score is not null where a.class_id = c.id and a.published and (t.id is null or a.term_id = t.id)),
        'total', (select count(*) from assessments a where a.class_id = c.id and a.published and (t.id is null or a.term_id = t.id))) order by c.name)
      from classes c join class_members m on m.class_id = c.id and m.user_id = auth.uid() and m.role = 'student' where c.school_id = s.school_id and not c.archived), '[]'))
  from section_members me join school_sections s on s.id = me.section_id
  left join lateral (select id from school_terms where school_id = s.school_id order by is_current desc, (current_date between starts_on and ends_on) desc, starts_on desc limit 1) t on true
  where me.user_id = auth.uid()
$$;

/* ---------- Results with a code ----------
   A slip of paper with 12 characters opens one student's published results for one term, without an account. The code has about 59 bits
   (31 letters and digits, 12 places), so it cannot be guessed; only its fingerprint is kept, so nobody can read a code out of the database.
   A new code for the same student and term cancels the old one. The page shows the first name and an initial, never the full name. */
create table if not exists public.result_codes (
  code_hash  text primary key,
  school_id  uuid not null references public.schools on delete cascade,
  term_id    uuid not null references public.school_terms on delete cascade,
  user_id    uuid not null references public.profiles on delete cascade,
  created_by uuid references public.profiles on delete set null,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '120 days',
  opened_at  timestamptz,
  unique (term_id, user_id)
);
create index if not exists result_codes_user on public.result_codes (user_id);
create index if not exists result_codes_school on public.result_codes (school_id);
create index if not exists result_codes_created_by on public.result_codes (created_by);
alter table public.result_codes enable row level security;   -- no policy: only the functions below reach it
revoke all on public.result_codes from anon, authenticated;

create or replace function public.result_code_hash(p_code text) returns text
language sql immutable set search_path = public as $$
  select encode(sha256(convert_to('result:' || regexp_replace(upper(coalesce(p_code, '')), '[^A-Z0-9]', '', 'g'), 'UTF8')), 'hex')
$$;
create or replace function public.can_give_result_codes(p_section uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from school_sections s where s.id = p_section and (public.school_admin_of(s.school_id) or (s.homeroom_teacher = auth.uid() and public.staff_in(s.school_id))))
$$;
create or replace function public.make_result_codes(p_term uuid, p_section uuid, p_student uuid default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare s school_sections; k record; b bytea; c text; i int; r jsonb := '[]'; chars text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
begin
  select * into s from school_sections where id = p_section;
  if s.id is null or not can_give_result_codes(p_section) then raise exception 'Only the school''s admins and the homeroom teacher give result codes'; end if;
  if not exists (select 1 from school_terms where id = p_term and school_id = s.school_id) then raise exception 'That term belongs to another school'; end if;
  for k in select p.id, p.full_name from section_members m join profiles p on p.id = m.user_id
            where m.section_id = p_section and p.role = 'student' and p.school_id = s.school_id and (p_student is null or p.id = p_student) order by p.full_name loop
    b := decode(replace(gen_random_uuid()::text, '-', ''), 'hex'); c := '';
    foreach i in array array[0,1,2,3,4,5,9,10,11,12,13,14] loop c := c || substr(chars, 1 + get_byte(b, i) % 31, 1); end loop;   -- the bytes of the id that are random
    insert into result_codes (code_hash, school_id, term_id, user_id, created_by) values (result_code_hash(c), s.school_id, p_term, k.id, auth.uid())
    on conflict (term_id, user_id) do update set code_hash = excluded.code_hash, created_by = excluded.created_by, created_at = now(), expires_at = now() + interval '120 days', opened_at = null;
    r := r || jsonb_build_object('user_id', k.id, 'full_name', k.full_name, 'code', substr(c, 1, 4) || '-' || substr(c, 5, 4) || '-' || substr(c, 9, 4));
  end loop;
  perform audit('result_codes.make', 'section', p_section::text, jsonb_build_object('count', jsonb_array_length(r), 'name', s.name), s.school_id);
  return r;
end $$;
create or replace function public.cancel_result_codes(p_term uuid, p_section uuid) returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if not can_give_result_codes(p_section) then raise exception 'Only the school''s admins and the homeroom teacher give result codes'; end if;
  delete from result_codes where term_id = p_term and user_id in (select user_id from section_members where section_id = p_section);
  get diagnostics n = row_count;
  perform audit('result_codes.cancel', 'section', p_section::text, jsonb_build_object('count', n), section_school(p_section));
  return n;
end $$;
create or replace function public.result_code_state(p_term uuid, p_section uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when public.can_give_result_codes(p_section) then coalesce((select jsonb_object_agg(c.user_id, jsonb_build_object('made', c.created_at, 'opened', c.opened_at, 'expires', c.expires_at))
    from result_codes c join section_members m on m.user_id = c.user_id and m.section_id = p_section where c.term_id = p_term), '{}') end
$$;
-- for everybody, also without an account
create or replace function public.check_result(p_code text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare k result_codes; p profiles; t school_terms; n text[];
begin
  select * into k from result_codes where code_hash = result_code_hash(p_code) and expires_at > now();
  select * into p from profiles where id = k.user_id and school_id = k.school_id and role = 'student';
  if k.code_hash is null or p.id is null or not exists (select 1 from schools where id = k.school_id and status = 'active') then
    raise exception 'That code is not right, or it is no longer valid. Ask your school for a new one.'; end if;
  if not exists (select 1 from report_cards where term_id = k.term_id and user_id = k.user_id and published) then
    raise exception 'The results are not published yet. Try again after your school publishes them.'; end if;
  update result_codes set opened_at = now() where code_hash = k.code_hash;
  select * into t from school_terms where id = k.term_id;
  n := regexp_split_to_array(trim(p.full_name), '\s+');
  return jsonb_build_object(
    'student', jsonb_build_object('name', n[1] || coalesce(' ' || left(n[2], 1) || '.', ''), 'grade', p.grade, 'section', (select s.name from section_members m join school_sections s on s.id = m.section_id where m.user_id = p.id)),
    'school', (select jsonb_build_object('name', name, 'logo', logo, 'color', color, 'city', city) from schools where id = k.school_id),
    'term', jsonb_build_object('name', t.name, 'starts_on', t.starts_on, 'ends_on', t.ends_on),
    'subjects', coalesce((select jsonb_agg(jsonb_build_object('class', c.name, 'percent', class_percent(c.id, p.id, t.id)) order by c.name)
      from classes c join class_members m on m.class_id = c.id and m.user_id = p.id and m.role = 'student' where c.school_id = k.school_id and not c.archived), '[]'),
    'attendance', (select jsonb_build_object('present', count(*) filter (where status = 'present'), 'late', count(*) filter (where status = 'late'), 'absent', count(*) filter (where status = 'absent'), 'excused', count(*) filter (where status = 'excused'))
      from attendance where user_id = p.id and day between t.starts_on and t.ends_on));
end $$;

/* ---------- Who may call what ---------- */
revoke all on function public.leave_school_office(), public.school_leader_of(uuid), public.department_head_of(uuid), public.save_department(uuid, uuid, text, uuid), public.delete_department(uuid),
  public.save_school_staff(uuid, text, text, uuid, boolean), public.pause_school_staff(uuid, boolean), public.school_office(uuid, uuid), public.my_section(), public.result_code_hash(text),
  public.can_give_result_codes(uuid), public.make_result_codes(uuid, uuid, uuid), public.cancel_result_codes(uuid, uuid), public.result_code_state(uuid, uuid), public.check_result(text) from public, anon, authenticated;
grant execute on function public.school_leader_of(uuid), public.department_head_of(uuid), public.save_department(uuid, uuid, text, uuid), public.delete_department(uuid),
  public.save_school_staff(uuid, text, text, uuid, boolean), public.pause_school_staff(uuid, boolean), public.school_office(uuid, uuid), public.my_section(),
  public.can_give_result_codes(uuid), public.make_result_codes(uuid, uuid, uuid), public.cancel_result_codes(uuid, uuid), public.result_code_state(uuid, uuid) to authenticated, service_role;
grant execute on function public.check_result(text) to anon, authenticated, service_role;
