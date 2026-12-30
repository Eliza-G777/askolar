-- A person without a school is not a member of one.
-- The first migration of all puts every student and teacher into the default school, which was right when there was only one. Run
-- again on today's database (as happens with ALL_IN_ONE.sql), it does the same to people who learn on their own, and the school's
-- staff could then find them among their members. This takes those rows out again. It only touches memberships that follow from a
-- person's role (source 'role') and name another school than the person's own; one given by hand stays. Safe to run again.
delete from public.memberships m using public.profiles p
 where p.id = m.user_id and m.source = 'role' and m.school_id is not null and m.school_id is distinct from p.school_id;
