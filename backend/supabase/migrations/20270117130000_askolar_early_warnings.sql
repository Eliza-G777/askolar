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
