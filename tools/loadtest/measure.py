"""Times the queries the apps send, as a signed-in student and teacher, with every security policy applied.
    python tools/loadtest/measure.py askolar_load [--students 500000] [--schools 1000] [--json out.json]
The database is one that generate.sql filled. Each query runs three times; the middle time is shown (database work
only: no network, no API server). A query that passes 20 s is stopped and reported."""
import hashlib, json, os, re, statistics, subprocess, sys, uuid

args = sys.argv[1:]
DB = args[0]
opt = lambda name, default: int(args[args.index(name) + 1]) if name in args else default
STUDENTS, SCHOOLS = opt('--students', 500000), opt('--schools', 1000)
assert DB.startswith('askolar_load'), 'measure.py reads only the generated database'
ENV = {**os.environ, 'PGOPTIONS': '-c client_min_messages=warning -c statement_timeout=20000'}

mid = lambda key: str(uuid.UUID(hashlib.md5(key.encode()).hexdigest()))
i = 1234
school = 1 + (i - 1) % SCHOOLS
STUDENT, TEACHER = mid(f'stu{i}'), mid(f'tea{school}-2')
COURSE, CUP = mid(f'crs{school}-3'), mid('cup1')

# what the website and the app send (PostgREST turns these into one SELECT each; a page of at most 1,000 rows)
QUERIES = {
    'student': [
        ('courses (every visit to Learn)', 'select * from courses order by position limit 1000'),
        ('one course: lessons', f"select * from lessons where course_id = '{COURSE}' order by position"),
        ('one course: assignments', f"select * from assignments where course_id = '{COURSE}' order by position"),
        ('my hand-ins', f"select * from submissions where user_id = '{STUDENT}'"),
        ('unread badge', 'select count(*) from notifications where read_at is null'),
        ('notifications list', 'select * from notifications order by created_at desc limit 50'),
        ('my attendance', f"select * from attendance where user_id = '{STUDENT}' order by day desc limit 60"),
        ('exams', 'select * from exams order by created_at desc limit 1000'),
        ('exam question counts', 'select exam_id from exam_questions limit 1000'),
        ('my attempts', f"select * from attempts where user_id = '{STUDENT}'"),
        ('my lab progress', f"select * from lab_progress where user_id = '{STUDENT}'"),
        ('classes', 'select * from classes limit 1000'),
        ('news', 'select * from news order by date desc limit 50'),
        ('next up', 'select * from next_up()'),
        ('school work in one read', 'select my_school_work()'),
        ('competition list', 'select * from competition_list()'),
        ('national cup leaderboard', f"select * from competition_boards('{CUP}')"),
        ('public competition page', f"select competition_public('{CUP}')"),
        ('search', "select * from search_all('Course 3', null, 20)"),
    ],
    'teacher': [
        ('courses', 'select * from courses order by position limit 1000'),
        ('classes', 'select * from classes limit 1000'),
        ('people (first 1,000)', 'select id, username, full_name, role, grade, created_at, age_band, independent, school_id from profiles order by full_name limit 1000'),
        ('ungraded count (old badge)', 'select count(id) from submissions where grade is null'),
        ('ungraded count (badge)', 'select my_ungraded_count()'),
        ('marking list (phone app)', 'select * from my_ungraded(40)'),
        ('report cards of a section', f"select report_cards_for(md5('term{school}')::uuid, md5('sec{school}-1')::uuid)"),
        ('hand-ins (first 1,000)', 'select * from submissions limit 1000'),
        ('lab progress of my school', 'select * from lab_progress limit 1000'),
        ('exams', 'select * from exams order by created_at desc limit 1000'),
        ('next up', 'select * from next_up()'),
    ],
}

def run(user, sql):
    script = (f"set role authenticated;\nselect set_config('request.jwt.claims', '{{\"sub\":\"{user}\",\"role\":\"authenticated\"}}', false);\n"
              f"explain (analyze, format json) {sql};\n")
    r = subprocess.run(['psql', '-v', 'ON_ERROR_STOP=1', '-q', '-At', '-d', DB], input=script, env=ENV, capture_output=True, text=True, encoding='utf-8')
    if r.returncode:
        err = r.stderr.strip().splitlines()[0] if r.stderr.strip() else 'failed'
        return None, None, 'timeout (20 s)' if 'statement timeout' in err else err[:120]
    plan = json.loads(r.stdout[r.stdout.index('['):])[0]
    return plan['Execution Time'], plan['Plan'].get('Actual Rows'), None

results = []
for who, user in (('student', STUDENT), ('teacher', TEACHER)):
    print(f'--- as a {who}')
    for name, sql in QUERIES[who]:
        times, rows, error = [], None, None
        for _ in range(3):
            t, rows, error = run(user, sql)
            if error:
                break
            times.append(t)
        ms = statistics.median(times) if times else None
        results.append({'who': who, 'query': name, 'ms': ms, 'rows': rows, 'error': error})
        print(f"{'  ' if ms is not None and ms < 50 else '! '}{name:32s} {'' if ms is None else f'{ms:10.1f} ms'} {'' if rows is None else f'{rows:>7} rows'} {error or ''}", flush=True)
if '--json' in args:
    open(args[args.index('--json') + 1], 'w', encoding='utf-8').write(json.dumps(results, indent=1))
