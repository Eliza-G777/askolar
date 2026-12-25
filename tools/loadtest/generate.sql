-- Data at the size Plan C designs for, to measure the database with (never for a real database).
--   psql -d askolar_load -v schools=1000 -v students=500000 -f tools/loadtest/generate.sql
-- The database must already have every migration (tools/loadtest/run.sh builds it). It refuses any database whose
-- name does not start with "askolar_load". Ids are md5 of a readable key, so the measurements can name people.
\set ON_ERROR_STOP on
do $$ begin
  if current_database() not like 'askolar\_load%' then raise exception 'generate.sql only runs on a database named askolar_load*'; end if;
end $$;
set session_replication_role = replica;   -- no triggers or foreign-key checks while loading (a superuser on a local copy)
set work_mem = '256MB';
set maintenance_work_mem = '256MB';
\timing on

-- schools, 30 teachers each (the first is also the school admin), students spread evenly over schools and grades 9-12
insert into schools (id, slug, name, status, listed, is_demo)
  select md5('sch'||s)::uuid, 'load-s'||s, 'Load School '||s, 'active', true, false from generate_series(1, :schools) s;
insert into profiles (id, username, full_name, role, school_id)
  select md5('tea'||s||'-'||t)::uuid, 'lt'||s||'x'||t, 'Teacher '||s||' '||t, 'teacher', md5('sch'||s)::uuid
  from generate_series(1, :schools) s, generate_series(1, 30) t;
insert into profiles (id, username, full_name, role, grade, school_id)
  select md5('stu'||i)::uuid, 'ls'||i, 'Student '||i, 'student', (9 + ((i-1)/:schools) % 4)::text, md5('sch'||(1+(i-1)%:schools))::uuid
  from generate_series(1, :students) i;
insert into memberships (user_id, school_id, role, status)
  select id, school_id, case when role = 'student' then 'student' when username like '%x1' then 'school_admin' else 'teacher' end, 'active'
  from profiles where username like 'lt%' or username like 'ls%';

-- 12 sections per school (grades 9-12, A-C) with every student in one; 20 classes per school, 3 per student
insert into school_sections (id, school_id, grade, name)
  select md5('sec'||s||'-'||k)::uuid, md5('sch'||s)::uuid, (9+(k-1)%4)::text, (9+(k-1)%4)::text || chr(65+(k-1)/4)
  from generate_series(1, :schools) s, generate_series(1, 12) k;
insert into section_members (section_id, user_id)
  select md5('sec'||(1+(i-1)%:schools)||'-'||(1+((i-1)/:schools)%12))::uuid, md5('stu'||i)::uuid from generate_series(1, :students) i;
insert into classes (id, name, code, owner_id, school_id, archived, grade)
  select md5('cls'||s||'-'||c)::uuid, 'Class '||c, upper(substr(md5('code'||s||'-'||c), 1, 10)), md5('tea'||s||'-'||(1+c%30))::uuid, md5('sch'||s)::uuid, false, (9+c%4)::text
  from generate_series(1, :schools) s, generate_series(1, 20) c;
insert into class_members (class_id, user_id, role)
  select md5('cls'||(1+(i-1)%:schools)||'-'||(1+((i-1)/:schools + k*7) % 20))::uuid, md5('stu'||i)::uuid, 'student'
  from generate_series(1, :students) i, generate_series(0, 2) k;

-- 15 courses per school (every other one limited to two sections), 10 lessons and 5 assignments each
insert into courses (id, title, published, school_id, created_by, position, subject_id, grade)
  select md5('crs'||s||'-'||c)::uuid, 'Course '||c, true, md5('sch'||s)::uuid, md5('tea'||s||'-'||(1+c%30))::uuid, c,
         (array['physics','math','coding','biology','chemistry'])[1+c%5], (9+c%4)::text
  from generate_series(1, :schools) s, generate_series(1, 15) c;
insert into course_sections (course_id, section_id)
  select md5('crs'||s||'-'||c)::uuid, md5('sec'||s||'-'||(1+(c+k)%12))::uuid
  from generate_series(1, :schools) s, generate_series(2, 15, 2) c, generate_series(0, 1) k;
insert into lessons (id, course_id, position, title, body, release_at)
  select md5('les'||s||'-'||c||'-'||l)::uuid, md5('crs'||s||'-'||c)::uuid, l, 'Lesson '||l, repeat('Notes. ', 40), now() - interval '10 days'
  from generate_series(1, :schools) s, generate_series(1, 15) c, generate_series(1, 10) l;
insert into assignments (id, course_id, position, title, due_date, points, published)
  select md5('asg'||s||'-'||c||'-'||a)::uuid, md5('crs'||s||'-'||c)::uuid, a, 'Assignment '||a, current_date + (a-3)*7, 100, true
  from generate_series(1, :schools) s, generate_series(1, 15) c, generate_series(1, 5) a;

-- four hand-ins per student (half marked), six days of attendance, six notifications (two unread)
insert into submissions (assignment_id, user_id, answer, submitted_at, grade)
  select md5('asg'||(1+(i-1)%:schools)||'-'||(1+(((i-1)/:schools)+k) % 15)||'-'||(1+k))::uuid, md5('stu'||i)::uuid, repeat('My answer. ', 10), now() - (k||' days')::interval,
         case when k < 2 then 60 + (i+k) % 40 end
  from generate_series(1, :students) i, generate_series(0, 3) k;
insert into attendance (section_id, user_id, day, status)
  select md5('sec'||(1+(i-1)%:schools)||'-'||(1+((i-1)/:schools)%12))::uuid, md5('stu'||i)::uuid, current_date - d,
         case when (i+d) % 13 = 0 then 'absent' when (i+d) % 11 = 0 then 'late' else 'present' end
  from generate_series(1, :students) i, generate_series(1, 6) d;
insert into notifications (user_id, kind, title, link, read_at, created_at)
  select md5('stu'||i)::uuid, 'assignment.marked', 'Your work was marked', '#my/academy/grades', case when k >= 2 then now() end, now() - (k||' days')::interval
  from generate_series(1, :students) i, generate_series(0, 5) k;

-- five exams per school with ten questions; two attempts per student; three labs each
insert into exams (id, title, published, school_id, created_by)
  select md5('exm'||s||'-'||e)::uuid, 'Exam '||e, true, md5('sch'||s)::uuid, md5('tea'||s||'-1')::uuid
  from generate_series(1, :schools) s, generate_series(1, 5) e;
insert into exam_questions (exam_id, position, question, options, answer, points)
  select md5('exm'||s||'-'||e)::uuid, q, 'Question '||q, '["a","b","c","d"]'::jsonb, q % 4, 1
  from generate_series(1, :schools) s, generate_series(1, 5) e, generate_series(1, 10) q;
insert into attempts (exam_id, user_id, score, max_score, percent, passed, submitted_at)
  select md5('exm'||(1+(i-1)%:schools)||'-'||(1+k))::uuid, md5('stu'||i)::uuid, 7, 10, 70, true, now() - (k||' days')::interval
  from generate_series(1, :students) i, generate_series(0, 1) k;
insert into lab_progress (user_id, lab_id, subject_id, seconds, interactions, completed, last_at)
  select md5('stu'||i)::uuid, (array['physics-pendulum','chemistry-ph-scale','math-unit-circle'])[k], (array['physics','chemistry','math'])[k], 120, 10, k < 3, now()
  from generate_series(1, :students) i, generate_series(1, 3) k;

-- one term per school (report cards are per term)
insert into school_terms (id, school_id, name, starts_on, ends_on)
  select md5('term'||s)::uuid, md5('sch'||s)::uuid, 'Term 1', current_date - 90, current_date + 30 from generate_series(1, :schools) s;

-- school news and events, and one national competition with a fifth of all students in it
insert into news (title, body, school_id, date)
  select 'News '||n, 'Body', md5('sch'||s)::uuid, current_date - n from generate_series(1, :schools) s, generate_series(1, 10) n;
insert into school_events (school_id, title, kind, starts_on)
  select md5('sch'||s)::uuid, 'Event '||n, 'event', current_date + n from generate_series(1, :schools) s, generate_series(1, 5) n;
insert into competitions (id, title, kind, status, visibility, starts_at, ends_at)
  select md5('cup'||c)::uuid, 'National cup '||c, 'quiz', 'published', 'public', now() - interval '2 days', now() + interval '5 days'
  from generate_series(1, 20) c;
insert into competition_entries (competition_id, user_id, school_id, score, max_score, status, submitted_at)
  select md5('cup1')::uuid, md5('stu'||i)::uuid, md5('sch'||(1+(i-1)%:schools))::uuid, (i::bigint*7919) % 100, 100, 'submitted', now()
  from generate_series(1, :students, 5) i;

set session_replication_role = origin;
analyze;
select pg_size_pretty(pg_database_size(current_database())) as database_size;
