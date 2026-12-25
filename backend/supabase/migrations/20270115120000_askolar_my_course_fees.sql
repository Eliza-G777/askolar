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
