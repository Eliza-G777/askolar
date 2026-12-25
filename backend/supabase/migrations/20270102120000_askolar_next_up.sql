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
