"""Do the access rules still let every person read and write exactly the same rows?

    python tools/check_rls_equivalence.py 20270105120000

builds a database with the migrations before that file, loads backend/tests/rls_equivalence/data.sql (every kind of
person, and courses, classes and exams in every combination), and copies it. To the copy it applies the file and every
later one. Then, in both, for every person and for a signed-out visitor, it records
  - which rows can be read, in every table that has access rules,
  - what an UPDATE and a DELETE of every row does, and what a set of new rows does when inserted
    (each attempt is rolled back),
and fails on any difference. Use it whenever a migration rewrites access rules for speed, not to change them.
Needs psql and a Postgres you can create databases on (PG* variables); it only ever makes databases named askolar_eq*."""
import os, pathlib, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

ROOT = pathlib.Path(__file__).resolve().parent.parent
BACKEND = ROOT / 'backend'
ENV = {**os.environ, 'PGOPTIONS': (os.environ.get('PGOPTIONS', '') + ' -c client_min_messages=warning').strip()}
BEFORE, AFTER = 'askolar_eq', 'askolar_eq_after'

def psql(db, *args, script=None):
    r = subprocess.run(['psql', '-v', 'ON_ERROR_STOP=1', '-q', '-At', '-d', db, *args], cwd=BACKEND, env=ENV,
                       input=script, capture_output=True, text=True, encoding='utf-8')
    if r.returncode:
        sys.exit(f'psql failed on {db}: {r.stderr.strip()[:1500]}')
    return r.stdout

# helpers that exist only in the checker's databases
PROBES = r"""
create table eq_rows (tbl text, cond text, col text);
create table eq_inserts (tbl text, name text, stmt text);
create function eq_read(t text) returns text language plpgsql as $f$
declare r text;
begin
  execute format('select count(*) || '':'' || coalesce(md5(string_agg(x::text, ''|'' order by x::text)), ''-'') from public.%I x', t) into r;
  return r;
exception when others then
  return 'ERR ' || sqlstate || ' ' || regexp_replace(sqlerrm, 'function \w+', 'function');
end $f$;
create function eq_write(stmt text) returns text language plpgsql as $f$
declare n bigint;
begin
  begin
    execute stmt;
    get diagnostics n = row_count;
    raise exception using errcode = 'EQ000', message = n::text;
  exception
    when sqlstate 'EQ000' then return 'rows ' || sqlerrm;
    when others then return 'ERR ' || sqlstate || ' ' || regexp_replace(sqlerrm, 'function \w+', 'function');
  end;
end $f$;
grant select on eq_rows, eq_inserts, eq_ids to anon, authenticated;

-- every row of the tables that people write to, by its key
insert into eq_rows
select 'courses', format('id = %L', id), 'title' from courses
union all select 'course_sections', format('course_id = %L and section_id = %L', course_id, section_id), 'section_id' from course_sections
union all select 'course_units', format('id = %L', id), 'title' from course_units
union all select 'course_announcements', format('id = %L', id), 'title' from course_announcements
union all select 'course_members', format('course_id = %L and user_id = %L', course_id, user_id), 'note' from course_members
union all select 'lessons', format('id = %L', id), 'title' from lessons
union all select 'assignments', format('id = %L', id), 'title' from assignments
union all select 'assignment_keys', format('assignment_id = %L', assignment_id), 'answers' from assignment_keys
union all select 'submissions', format('id = %L', id), 'answer' from submissions
union all select 'classes', format('id = %L', id), 'name' from classes
union all select 'class_members', format('class_id = %L and user_id = %L', class_id, user_id), 'role' from class_members
union all select 'assessments', format('id = %L', id), 'title' from assessments
union all select 'assessment_scores', format('assessment_id = %L and user_id = %L', assessment_id, user_id), 'comment' from assessment_scores
union all select 'exams', format('id = %L', id), 'title' from exams
union all select 'exam_questions', format('id = %L', id), 'question' from exam_questions
union all select 'attempts', format('id = %L', id), 'percent' from attempts
union all select 'lab_progress', format('user_id = %L and lab_id = %L', user_id, lab_id), 'seconds' from lab_progress
union all select 'lesson_progress', format('user_id = %L and lesson_id = %L', user_id, lesson_id), 'completed_at' from lesson_progress
union all select 'certificates', format('id = %L', id), 'title' from certificates
union all select 'badges', format('id = %L', id), 'name' from badges
union all select 'profiles', format('id = %L', id), 'full_name' from profiles
union all select 'section_members', format('section_id = %L and user_id = %L', section_id, user_id), 'added_at' from section_members
union all select 'attendance', format('section_id = %L and user_id = %L and day = %L', section_id, user_id, day), 'note' from attendance
union all select 'report_cards', format('id = %L', id), 'homeroom_comment' from report_cards;

-- new rows, in every ownership a person might try; auth.uid() is the person trying
insert into eq_inserts
select 'courses', s.v || cr.v || t.v, format('insert into public.courses (id, title, subject_id, school_id, created_by, tutor_id) values (md5(''new'')::uuid, ''N'', ''math'', %s, %s, %s)', s.v, cr.v, t.v)
  from (values ('eq(''A'')'), ('eq(''B'')'), ('null')) s(v), (values ('auth.uid()'), ('eq(''at1'')')) cr(v), (values ('null'), ('auth.uid()')) t(v)
union all select 'course_sections', c.id || s.v, format('insert into public.course_sections (course_id, section_id) values (%L, eq(%L))', c.id, s.v)
  from (select id, row_number() over (order by id) n from courses where id not in (select course_id from course_sections)) c, (values ('secA1'), ('secB1')) s(v) where c.n % 9 = 0
union all select 'course_units', id::text, format('insert into public.course_units (course_id, position, title) values (%L, 9, ''N'')', id) from (select id, row_number() over (order by id) n from courses) c where n % 7 = 0
union all select 'course_announcements', id::text, format('insert into public.course_announcements (course_id, author_id, title) values (%L, auth.uid(), ''N'')', id) from (select id, row_number() over (order by id) n from courses) c where n % 7 = 1
union all select 'lessons', id::text, format('insert into public.lessons (course_id, position, title) values (%L, 9, ''N'')', id) from (select id, row_number() over (order by id) n from courses) c where n % 7 = 2
union all select 'assignments', id::text, format('insert into public.assignments (course_id, position, title) values (%L, 9, ''N'')', id) from (select id, row_number() over (order by id) n from courses) c where n % 7 = 3
union all select 'assignment_keys', id::text, format('insert into public.assignment_keys (assignment_id) values (%L)', id) from (select id, row_number() over (order by id) n from assignments where id not in (select assignment_id from assignment_keys)) a where n % 9 = 0
union all select 'submissions', a.id || u.v, format('insert into public.submissions (assignment_id, user_id, answer) values (%L, %s, ''N'')', a.id, u.v)
  from (select id, row_number() over (order by id) n from assignments where id not in (select assignment_id from submissions)) a, (values ('auth.uid()'), ('eq(''nobody'')')) u(v) where a.n % 11 = 0
union all select 'classes', s.v || o.v, format('insert into public.classes (name, code, school_id, owner_id) values (''N'', ''NEWCODE1'', %s, %s)', s.v, o.v)
  from (values ('eq(''A'')'), ('eq(''B'')'), ('null')) s(v), (values ('auth.uid()'), ('eq(''at1'')')) o(v)
union all select 'class_members', c.id || u.v, format('insert into public.class_members (class_id, user_id, role) values (%L, %s, ''student'')', c.id, u.v) from classes c, (values ('auth.uid()'), ('eq(''nobody'')')) u(v)
union all select 'assessments', id::text, format('insert into public.assessments (class_id, title) values (%L, ''N'')', id) from classes
union all select 'assessment_scores', id::text, format('insert into public.assessment_scores (assessment_id, user_id, score) values (%L, eq(''nobody''), 1)', id) from assessments
union all select 'badges', coalesce(id::text, 'none'), format('insert into public.badges (user_id, name, class_id) values (eq(''nobody''), ''N'', %L)', id) from (select id from classes union all select null) c
union all select 'exams', s.v || cr.v, format('insert into public.exams (title, school_id, created_by) values (''N'', %s, %s)', s.v, cr.v)
  from (values ('eq(''A'')'), ('eq(''B'')'), ('null')) s(v), (values ('auth.uid()'), ('eq(''at1'')')) cr(v)
union all select 'exam_questions', id::text, format('insert into public.exam_questions (exam_id, position, question, options, answer) values (%L, 9, ''N'', ''["a","b"]'', 0)', id) from exams
union all select 'lesson_progress', id::text, format('insert into public.lesson_progress (user_id, lesson_id, course_id) values (auth.uid(), %L, %L)', id, course_id)
  from (select id, course_id, row_number() over (order by id) n from lessons) l where n % 13 = 0
union all select 'section_members', s.v || u.v, format('insert into public.section_members (section_id, user_id) values (eq(%L), %s)', s.v, u.v)
  from (values ('secA1'), ('secA2'), ('secB1')) s(v), (values ('auth.uid()'), ('eq(''nobody'')')) u(v)
union all select 'report_cards', s.v, format('insert into public.report_cards (school_id, term_id, user_id) values (eq(%L), eq(%L), eq(''nobody''))', s.v, 'term' || s.v) from (values ('A'), ('B')) s(v);
"""

def build(db, cut):
    psql('postgres', '-c', f'drop database if exists {db}', '-c', f'create database {db}')
    migrations = sorted(p.name for p in (BACKEND / 'supabase' / 'migrations').glob('*.sql'))
    psql(db, '-f', 'tests/sql/mock_supabase.sql')
    psql(db, '-f', 'supabase/migrations/20261128120000_brana_stem_base.sql')
    psql(db, '-f', 'tests/sql/seed_before_foundation.sql')
    for name in migrations:
        if name < cut:
            psql(db, '-f', f'supabase/migrations/{name}')
    return [n for n in migrations if n >= cut]

def script_for(user, tables):
    role = 'anon' if user is None else 'authenticated'
    claims = '{"role":"anon"}' if user is None else f'{{"sub":"{user}","role":"authenticated"}}'
    lines = [f'set role {role};', f"select null where set_config('request.jwt.claims', '{claims}', false) is null;"]
    lines += [f"select 'read|{t}|' || eq_read('{t}');" for t in tables]
    lines.append("select 'update|' || tbl || '|' || cond || '|' || eq_write(format('update public.%I set %I = %I where %s', tbl, col, col, cond)) from eq_rows order by tbl, cond;")
    lines.append("select 'delete|' || tbl || '|' || cond || '|' || eq_write(format('delete from public.%I where %s', tbl, cond)) from eq_rows order by tbl, cond;")
    lines.append("select 'insert|' || tbl || '|' || name || '|' || eq_write(stmt) from eq_inserts order by tbl, name;")
    lines.append("select 'insert-returning|' || tbl || '|' || name || '|' || eq_write(stmt || ' returning 1') from eq_inserts order by tbl, name;")
    return '\n'.join(lines) + '\n'

def main():
    if len(sys.argv) != 2 or not re.fullmatch(r'\d{14}', sys.argv[1]):
        sys.exit(__doc__)
    later = build(BEFORE, sys.argv[1])
    if not later:
        sys.exit(f'no migration from {sys.argv[1]} on')
    psql(BEFORE, '-f', 'tests/rls_equivalence/data.sql')
    psql(BEFORE, script=PROBES)
    psql('postgres', '-c', f'drop database if exists {AFTER}', '-c', f'create database {AFTER} template {BEFORE}')
    for name in later:
        psql(AFTER, '-f', f'supabase/migrations/{name}')
    psql(AFTER, '-c', 'analyze')
    print(f'comparing: {", ".join(later)}')

    tables = psql(BEFORE, '-c', "select distinct tablename from pg_policies where schemaname = 'public' order by 1").split()
    people = dict(line.split('|') for line in psql(BEFORE, '-c', 'select name, id from eq_ids order by name').split('\n') if line)
    people['visitor'] = None

    def snapshot(job):
        db, who = job
        return job, [l for l in psql(db, script=script_for(people[who], tables)).split('\n') if l]

    with ThreadPoolExecutor(int(os.environ.get('EQ_WORKERS', '6'))) as pool:
        results = dict(pool.map(snapshot, [(db, who) for who in people for db in (BEFORE, AFTER)]))

    differences, checks, allowed = [], 0, 0
    for who in people:
        before, after = results[(BEFORE, who)], results[(AFTER, who)]
        checks += len(before)
        allowed += sum(1 for l in before if re.search(r'\|(rows [1-9]|[1-9]\d*:)', l))
        if len(before) != len(after):
            differences.append(f'{who}: {len(before)} results before, {len(after)} after')
        differences += [f'{who}: before {a}\n{" " * len(who)}  after  {b}' for a, b in zip(before, after) if a != b]
    print(f'{len(people)} people, {len(tables)} tables, {checks} reads and write attempts compared ({allowed} of them see or change something)')
    if differences:
        print(f'{len(differences)} DIFFERENCES:')
        print('\n'.join(differences[:40]))
        sys.exit(1)
    print('the same rows for everyone, before and after')

if __name__ == '__main__':
    main()
