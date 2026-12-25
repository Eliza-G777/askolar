-- A small, deliberately awkward world for tools/check_rls_equivalence.py: every kind of person, and courses,
-- classes and exams in every combination of owner, school, publication and section. Loaded without triggers, so it
-- holds odd rows too (a student who owns a class): the rules must treat them the same before and after.
-- Only ever loaded into the checker's own database (askolar_eq*).
do $$ begin
  if current_database() not like 'askolar\_eq%' then raise exception 'data.sql only runs on the equivalence checker''s database'; end if;
end $$;
set session_replication_role = replica;

create table eq_ids (name text primary key, id uuid not null);
create function eq(p_name text) returns uuid language sql immutable as $$ select md5('eq:' || p_name)::uuid $$;

insert into schools (id, slug, name, status, listed, is_demo) values
  (eq('A'), 'eq-school-a', 'School A', 'active', true, false),
  (eq('B'), 'eq-school-b', 'School B', 'active', true, false);

insert into profiles (id, username, full_name, role, school_id)
select eq(u.name), 'eq_' || u.name, 'Person ' || u.name, u.role, case when u.school = '' then null else eq(u.school) end
from (values
  ('padmin','admin',''), ('sadmin','admin','A'), ('pmember','teacher','A'),
  ('aadmin','teacher','A'), ('at1','teacher','A'), ('at2','teacher','A'),
  ('as1','student','A'), ('as2','student','A'), ('as3','student','A'), ('pend','pending','A'),
  ('badmin','teacher','B'), ('bt1','teacher','B'), ('bs1','student','B'), ('bs2','student','B'),
  ('aparent','parent',''), ('ed1','educator',''), ('ed2','educator',''), ('edA','educator','A'), ('tn','teacher',''),
  ('tutok','tutor',''), ('tutsus','tutor',''), ('tutsub','tutor',''), ('faketut','student',''), ('loose','student',''),
  ('nobody','student','')) as u(name, role, school);
insert into eq_ids select replace(username, 'eq_', ''), id from profiles where username like 'eq\_%';

insert into memberships (user_id, school_id, role, status, source)
select eq(m.u), case when m.s = '' then null else eq(m.s) end, m.r, m.st, 'manual'
from (values ('aadmin','A','school_admin','active'), ('at1','A','teacher','active'), ('badmin','B','school_admin','active'),
             ('bt1','B','teacher','active'), ('as1','A','student','active'), ('pmember','','platform_admin','active'),
             ('at2','A','school_admin','ended'), ('aparent','','parent','active')) as m(u, s, r, st);

insert into tutor_profiles (user_id, status, listed) values
  (eq('tutok'), 'approved', true), (eq('tutsus'), 'suspended', true), (eq('tutsub'), 'submitted', false), (eq('faketut'), 'approved', true);

insert into guardianships (guardian_id, student_id, relation, status) values
  (eq('aparent'), eq('as1'), 'parent', 'active'), (eq('aparent'), eq('as2'), 'parent', 'pending'),
  (eq('aparent'), eq('bs1'), 'parent', 'revoked'), (eq('aparent'), eq('loose'), 'guardian', 'active');

insert into school_terms (id, school_id, name, starts_on, ends_on) values
  (eq('termA'), eq('A'), 'T1', '2026-09-01', '2027-01-31'), (eq('termB'), eq('B'), 'T1', '2026-09-01', '2027-01-31');
insert into school_sections (id, school_id, grade, name) values
  (eq('secA1'), eq('A'), '9', '9A'), (eq('secA2'), eq('A'), '10', '10A'), (eq('secB1'), eq('B'), '9', '9A');
insert into section_members (section_id, user_id)
select eq(s), eq(u) from (values ('secA1','as1'), ('secA2','as2'), ('secB1','bs1'), ('secA1','loose'), ('secB1','as3')) as x(s, u);

insert into classes (id, name, code, owner_id, school_id)
select eq(c), c, upper(substr(md5(c), 1, 8)), eq(o), case when s = '' then null else eq(s) end
from (values ('cA1','at1','A'), ('cA2','aadmin','A'), ('cB1','bt1','B'), ('cE1','ed1',''), ('cT','tn',''), ('cS','as1','A'), ('cN','ed1','A')) as x(c, o, s);
insert into class_members (class_id, user_id, role)
select eq(c), eq(u), r from (values ('cA1','as1','student'), ('cA1','as2','student'), ('cA1','at2','teacher'), ('cA2','as3','student'),
  ('cB1','bs1','student'), ('cE1','loose','student'), ('cE1','as1','student'), ('cT','loose','student'), ('cS','as2','student'),
  ('cN','bs2','student'), ('cB1','as2','teacher')) as x(c, u, r);

-- courses: school x published x section limit x creator x tutor
create temp table eq_courses as
select eq('course:' || s.v || p.v || v.v || cr.v || t.v) as id, s.v as school, p.v as published, v.v as variant, cr.v as creator, t.v as tutor,
       row_number() over (order by s.v, p.v, v.v, cr.v, t.v) as n
from (values ('A'), ('B'), ('')) s(v), (values ('t'), ('f')) p(v), (values ('open'), ('secA1'), ('secB1')) v(v),
     (values ('at1'), ('ed1'), ('tn'), ('tutok'), ('aadmin')) cr(v), (values (''), ('tutok'), ('tutsus'), ('tutsub'), ('faketut')) t(v);
insert into courses (id, title, subject_id, published, school_id, created_by, tutor_id, position)
select id, 'Course ' || n, 'math', published = 't', case when school = '' then null else eq(school) end, eq(creator),
       case when tutor = '' then null else eq(tutor) end, n
from eq_courses;
insert into course_sections (course_id, section_id) select id, eq(variant) from eq_courses where variant <> 'open';
insert into course_prices (course_id, amount_minor) select id, 5000 from eq_courses where tutor <> '' and creator in ('at1', 'ed1');
insert into course_members (course_id, user_id, status)
select c.id, eq(m.u), m.s from eq_courses c, (values ('as1','active'), ('as2','removed'), ('loose','requested'), ('bs1','active'), ('nobody','invited')) m(u, s)
where c.tutor <> '' and c.n % 2 = 0;
insert into payments (course_id, course_title, tutor_id, user_id, payer_id, amount_minor, provider, status, tx_ref)
select c.id, 'Course ' || c.n, eq(c.tutor), eq('as1'), eq('aparent'), 5000, 'manual', 'paid', 'eq-' || c.n
from eq_courses c where c.tutor <> '' and c.creator in ('at1', 'ed1') and c.n % 4 = 0;

insert into course_units (id, course_id, position, title) select eq('unit:' || id), id, 1, 'Unit' from eq_courses where n % 3 = 0;
insert into course_announcements (id, course_id, author_id, title) select eq('ann:' || id), id, eq(creator), 'News' from eq_courses where n % 3 = 1;
insert into lessons (id, course_id, position, title, release_at)
select eq('lesson:' || k || c.id), c.id, k, 'Lesson ' || k, case when k = 2 then now() + interval '30 days' when k = 1 and c.n % 2 = 0 then now() - interval '1 day' end
from eq_courses c, generate_series(1, 2) k where c.n % 3 <> 2;
insert into assignments (id, course_id, position, title, published)
select eq('asg:' || k || c.id), c.id, k, 'Assignment ' || k, k = 1 from eq_courses c, generate_series(1, 2) k where c.n % 3 <> 1;
insert into assignment_keys (assignment_id) select id from assignments where (hashtext(id::text) % 3) = 0;
insert into submissions (id, assignment_id, user_id, answer, grade)
select eq('sub:' || s.u || a.id), a.id, eq(s.u), 'x', case when s.u = 'as1' then 80 end
from assignments a, (values ('as1'), ('loose'), ('at1'), ('bs1')) s(u) where (hashtext(a.id::text || s.u) % 5) = 0;
insert into lesson_progress (user_id, lesson_id, course_id)
select eq(u.v), l.id, l.course_id from lessons l, (values ('as1'), ('bs1'), ('loose'), ('bs2'), ('faketut')) u(v) where (hashtext(l.id::text || u.v) % 11) = 0;

-- exams: school x published x creator
create temp table eq_exams as
select eq('exam:' || s.v || p.v || cr.v) as id, s.v as school, p.v as published, cr.v as creator
from (values ('A'), ('B'), ('')) s(v), (values ('t'), ('f')) p(v), (values ('at1'), ('ed1'), ('tn'), ('loose'), ('aadmin'), ('bt1')) cr(v);
insert into exams (id, title, published, school_id, created_by)
select id, 'Exam', published = 't', case when school = '' then null else eq(school) end, eq(creator) from eq_exams;
insert into exam_questions (id, exam_id, position, question, options, answer)
select eq('q:' || k || id), id, k, 'Q', '["a","b"]'::jsonb, 0 from eq_exams, generate_series(1, 2) k;
insert into attempts (id, exam_id, user_id, percent, submitted_at)
select eq('att:' || u.v || e.id), e.id, eq(u.v), 50, now() from eq_exams e, (values ('as1'), ('bs1'), ('loose'), ('tutok'), ('as3')) u(v)
where (hashtext(e.id::text || u.v) % 2) = 0;

insert into lab_progress (user_id, lab_id, subject_id, seconds) select id, l.v, 'physics', 10 from eq_ids, (values ('pendulum'), ('circuits')) l(v);
insert into certificates (id, user_id, subject_id, level, code) select eq('cert:' || name), id, 'math', 1, 'EQ-' || name from eq_ids;
insert into badges (id, user_id, name, class_id)
select eq('badge:' || u.v || c.v), eq(u.v), 'Badge', case when c.v = '' then null else eq(c.v) end
from (values ('as1'), ('as2'), ('bs1'), ('loose'), ('at1')) u(v), (values ('cA1'), ('cB1'), ('cE1'), ('cS'), ('')) c(v);
insert into attendance (section_id, user_id, day, status)
select eq(s.v), eq(u.v), current_date - d, 'present'
from (values ('secA1'), ('secA2'), ('secB1')) s(v), (values ('as1'), ('as2'), ('bs1'), ('loose'), ('at1'), ('nobody')) u(v), generate_series(1, 2) d;
insert into report_cards (id, school_id, term_id, user_id, published)
select eq('rc:' || s.v || u.v || p.v), eq(s.v), eq('term' || s.v), eq(u.v), p.v = 't'
from (values ('A'), ('B')) s(v), (values ('as1'), ('as2'), ('bs1'), ('loose')) u(v), (values ('t')) p(v)
union all
select eq('rc:' || s.v || u.v || 'f'), eq(s.v), eq('term' || s.v), eq(u.v), false
from (values ('A'), ('B')) s(v), (values ('as3'), ('bs2')) u(v);
insert into assessments (id, class_id, title, published)
select eq('asm:' || k || c.id), c.id, 'Test ' || k, k = 1 from classes c, generate_series(1, 2) k where c.name like 'c%';
insert into assessment_scores (assessment_id, user_id, score)
select a.id, eq(u.v), 7 from assessments a, (values ('as1'), ('as2'), ('bs1'), ('loose'), ('at1'), ('as3'), ('bs2')) u(v);

set session_replication_role = origin;
analyze;
