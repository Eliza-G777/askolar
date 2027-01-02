-- Askolar 3.4 (Phase 1, part d): next_up() lists a person's own next things, under their own access rules, and nothing else.
\set ON_ERROR_STOP on
reset role;
select null from set_config('request.jwt.claims', '{"role":"service_role"}', false);
create or replace function pg_temp.login(p text) returns void language sql security definer as $$
  select set_config('request.jwt.claims', case when p is null then '' else json_build_object('sub', (select id from public.profiles where username = p), 'role', 'authenticated')::text end, false)
$$;
insert into auth.users (email, raw_user_meta_data, raw_app_meta_data)
select n || '@test.local', jsonb_build_object('username', n, 'full_name', 'Person ' || n), '{"brana":true}'
from unnest(array['nu_stu', 'nu_stu2', 'nu_teach', 'nu_teach2', 'nu_tutor', 'nu_par', 'nu_kid', 'nu_kid2']) n;
update profiles set role = 'teacher' where username in ('nu_teach', 'nu_teach2');
update profiles set role = 'tutor' where username = 'nu_tutor';
update profiles set role = 'parent' where username = 'nu_par';
insert into guardianships (guardian_id, student_id, relation, status)
select (select id from profiles where username = 'nu_par'), id, 'parent', case username when 'nu_kid' then 'active' else 'pending' end from profiles where username in ('nu_kid', 'nu_kid2');

-- a public course by nu_teach with assignments and lessons in every situation; a second course by nu_teach2
insert into courses (title, published, created_by) select 'NU course', true, id from profiles where username = 'nu_teach';
-- the second teacher's course belongs to another school, so a student with no school cannot read it (an open public course would be visible to every student)
insert into schools (slug, name) values ('nu-other', 'NU other school');
insert into courses (title, published, created_by, school_id) select 'NU other course', true, p.id, (select id from schools where slug = 'nu-other') from profiles p where p.username = 'nu_teach2';
insert into assignments (course_id, title, due_date, published)
select c.id, v.t, v.d, v.p from courses c, (values
  ('NU due tomorrow', current_date + 1, true), ('NU overdue', current_date - 3, true), ('NU too old', current_date - 30, true),
  ('NU no date', null::date, true), ('NU draft', current_date + 1, false), ('NU handed in', current_date + 2, true)) v(t, d, p) where c.title = 'NU course';
insert into assignments (course_id, title, due_date, published) select id, 'NU other due', current_date + 1, true from courses where title = 'NU other course';
insert into lessons (course_id, title, scheduled_at, release_at)
select c.id, v.t, now() + v.s, v.r from courses c, (values
  ('NU lecture tomorrow', interval '1 day', null::timestamptz), ('NU lecture just started', interval '-1 hour', null), ('NU lecture too old', interval '-3 hours', null),
  ('NU lecture next week', interval '5 days', null), ('NU lecture not released', interval '1 day', now() + interval '3 days')) v(t, s, r) where c.title = 'NU course';
-- hand-ins: nu_stu handed in one (ungraded), nu_stu2 handed in one (ungraded) and one in the other teacher's course
insert into submissions (assignment_id, user_id, answer) select a.id, (select id from profiles where username = 'nu_stu'), 'x' from assignments a where a.title = 'NU handed in';
insert into submissions (assignment_id, user_id, answer) select a.id, (select id from profiles where username = 'nu_stu2'), 'x' from assignments a where a.title = 'NU due tomorrow';
insert into submissions (assignment_id, user_id, answer) select a.id, (select id from profiles where username = 'nu_stu2'), 'x' from assignments a where a.title = 'NU other due';
-- tutor requests: two waiting for nu_tutor, one answered, one for someone else
insert into tutor_requests (tutor_id, requester_id, subject, mode, agreed_at, status)
select (select id from profiles where username = 'nu_tutor'), (select id from profiles where username = 'nu_stu'), 'Maths', 'online', now(), v.s from (values ('requested'), ('requested'), ('accepted')) v(s);
insert into tutor_requests (tutor_id, requester_id, subject, mode, agreed_at, status)
select (select id from profiles where username = 'nu_teach2'), (select id from profiles where username = 'nu_stu'), 'Maths', 'online', now(), 'requested';
-- attendance today: nu_kid (linked) is absent, nu_kid2 (link still pending) is absent, nu_stu is absent
insert into schools (slug, name) values ('nu-school', 'NU school');
insert into school_sections (school_id, grade, name) select id, 'Grade 9', 'NU9' from schools where slug = 'nu-school';
insert into attendance (section_id, user_id, day, status) select (select id from school_sections where name = 'NU9'), id, current_date, 'absent' from profiles where username in ('nu_kid', 'nu_kid2', 'nu_stu');
insert into attendance (section_id, user_id, day, status) select (select id from school_sections where name = 'NU9'), id, current_date - 1, 'absent' from profiles where username = 'nu_kid';

-- the ids, readable by every role the test switches to (a parent cannot read a child's profile row, which is the point)
create temp table nu_id as select username, id from public.profiles where username like 'nu\_%';
grant select on nu_id to public;

-- a student
select pg_temp.login('nu_stu'); set role authenticated;
do $$ declare ks text[]; ts text[]; begin
  select array_agg(kind order by weight, due nulls last, title), array_agg(title order by weight, due nulls last, title) into ks, ts from public.next_up(20);
  if ts <> array['NU overdue', 'NU due tomorrow', 'NU lecture just started', 'NU lecture tomorrow'] then raise exception 'TEST FAILED: the student list is %', ts; end if;
  if ks <> array['handin', 'handin', 'lecture', 'lecture'] then raise exception 'TEST FAILED: the student kinds are %', ks; end if;
  if exists (select 1 from public.next_up(20) where title in ('NU too old', 'NU no date', 'NU draft', 'NU handed in', 'NU other due')) then raise exception 'TEST FAILED: the student sees work that is not theirs to hand in'; end if;
  if exists (select 1 from public.next_up(20) where title in ('NU lecture too old', 'NU lecture next week', 'NU lecture not released')) then raise exception 'TEST FAILED: the student sees a lecture outside the window or not released'; end if;
  if exists (select 1 from public.next_up(20) where kind in ('mark', 'request', 'absent')) then raise exception 'TEST FAILED: a student got teacher, tutor or parent items'; end if;
  if (select count(*) from public.next_up(2)) <> 2 then raise exception 'TEST FAILED: the limit is not applied'; end if;
  if (select count(*) from public.next_up(0)) <> 1 then raise exception 'TEST FAILED: a limit below 1 should give one row'; end if;
  if (select link from public.next_up(20) where title = 'NU overdue') !~ '^#assignment-[0-9a-f-]{36}$' then raise exception 'TEST FAILED: the hand-in link'; end if;
  if (select link from public.next_up(20) where title = 'NU lecture tomorrow') !~ '^#lectures/[0-9]{4}-[0-9]{2}-[0-9]{2}$' then raise exception 'TEST FAILED: the lecture link'; end if;
  if (select detail from public.next_up(20) where title = 'NU overdue') <> 'NU course' then raise exception 'TEST FAILED: the course name is missing'; end if;
end $$;
-- another student: only what this student has handed in is left out
reset role; select pg_temp.login('nu_stu2'); set role authenticated;
do $$ declare ts text[]; begin
  select array_agg(title order by weight, due nulls last, title) into ts from public.next_up(20) where kind = 'handin';
  if ts <> array['NU overdue', 'NU handed in'] then raise exception 'TEST FAILED: the second student list is %', ts; end if;   -- handed in 'NU due tomorrow' herself; 'NU handed in' was the first student''s
end $$;

-- a teacher: one line with the number of hand-ins waiting in their own courses
reset role; select pg_temp.login('nu_teach'); set role authenticated;
do $$ declare r record; begin
  select * into r from public.next_up(20) where kind = 'mark';
  if r.n is distinct from 2 then raise exception 'TEST FAILED: the teacher should have 2 hand-ins to mark, got %', r.n; end if;
  if (select count(*) from public.next_up(20)) <> 1 then raise exception 'TEST FAILED: the teacher list has more than the mark line'; end if;
end $$;
reset role; select pg_temp.login('nu_teach2'); set role authenticated;
do $$ begin if (select n from public.next_up(20) where kind = 'mark') is distinct from 1 then raise exception 'TEST FAILED: the other teacher counts the first teacher''s work'; end if; end $$;

-- a tutor: two requests are waiting; the answered one and another tutor's request are not counted
reset role; select pg_temp.login('nu_tutor'); set role authenticated;
do $$ begin
  if (select n from public.next_up(20) where kind = 'request') is distinct from 2 then raise exception 'TEST FAILED: the tutor should have 2 requests, got %', (select n from public.next_up(20) where kind = 'request'); end if;
  if (select count(*) from public.next_up(20)) <> 1 then raise exception 'TEST FAILED: the tutor list has more than the request line'; end if;
end $$;

-- a parent: only the linked child, only today
reset role; select pg_temp.login('nu_par'); set role authenticated;
do $$ declare r record; begin
  if (select count(*) from public.next_up(20)) <> 1 then raise exception 'TEST FAILED: the parent should see exactly one absence, got %', (select count(*) from public.next_up(20)); end if;
  select * into r from public.next_up(20);
  if r.kind <> 'absent' or r.title <> 'Person nu_kid' or r.link <> '#my/family' then raise exception 'TEST FAILED: the parent item is %', r; end if;
end $$;

-- the name door: the parent gets the linked child's name; not the child whose link is still pending, not a stranger, not a visitor
do $$ begin
  if public.linked_child_name((select id from nu_id where username = 'nu_kid')) is distinct from 'Person nu_kid' then raise exception 'TEST FAILED: the linked child''s name'; end if;
  if public.linked_child_name((select id from nu_id where username = 'nu_kid2')) is not null then raise exception 'SECURITY TEST FAILED: the name of a child whose link is still pending was given'; end if;
  if public.linked_child_name((select id from nu_id where username = 'nu_stu')) is not null then raise exception 'SECURITY TEST FAILED: the name of someone else''s child was given'; end if;
end $$;
reset role; select pg_temp.login('nu_stu'); set role authenticated;
do $$ begin if public.linked_child_name((select id from nu_id where username = 'nu_kid')) is not null then raise exception 'SECURITY TEST FAILED: a student read a child''s name through the parent door'; end if; end $$;
reset role; select pg_temp.login(null); set role anon;
do $$ begin
  begin perform public.linked_child_name((select id from nu_id where username = 'nu_kid')); raise exception 'SECURITY TEST FAILED: a visitor ran linked_child_name'; exception when insufficient_privilege then null; end;
end $$;
reset role;
-- the child is not told about their own absence here, and a visitor gets nothing
reset role; select pg_temp.login('nu_kid'); set role authenticated;
do $$ begin if exists (select 1 from public.next_up(20) where kind = 'absent') then raise exception 'TEST FAILED: a child got a parent item'; end if; end $$;
reset role; select pg_temp.login(null); set role anon;
do $$ begin
  begin perform * from public.next_up(5); raise exception 'SECURITY TEST FAILED: a visitor ran next_up'; exception when insufficient_privilege then null; end;
end $$;
reset role;
-- nobody can use it to read another person's list: it has no person argument, and it runs with the caller's own rules
do $$ begin
  if (select pronargs from pg_proc where proname = 'next_up' and pronamespace = 'public'::regnamespace) <> 1 then raise exception 'TEST FAILED: next_up should take only a limit'; end if;
  if (select prosecdef from pg_proc where proname = 'next_up' and pronamespace = 'public'::regnamespace) then raise exception 'SECURITY TEST FAILED: next_up must run with the caller''s rules'; end if;
end $$;

-- running the migration again keeps it working
\i supabase/migrations/20270102120000_askolar_next_up.sql
select pg_temp.login('nu_stu'); set role authenticated;
do $$ begin if (select count(*) from public.next_up(20)) <> 4 then raise exception 'TEST FAILED: next_up changed after running the migration again'; end if; end $$;
reset role;
-- a later migration adds to next_up and others: put the newest versions back, so later tests see them
\i supabase/migrations/20270106120000_askolar_tutor_parent_ok.sql
-- a still later migration adds a third argument to answer_child_tutor_request: put that version back too
\i supabase/migrations/20270226120000_supademy_tutor_lesson_brief.sql
-- clean up
delete from public.tutor_requests where subject = 'Maths' and agreed_at > now() - interval '1 hour' and requester_id in (select id from profiles where username = 'nu_stu');
delete from public.courses where title in ('NU course', 'NU other course');
delete from public.schools where slug in ('nu-school', 'nu-other');
delete from auth.users where email like 'nu\_%@test.local';
select 'Next up tests passed' as result;
