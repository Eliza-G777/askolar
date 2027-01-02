#!/usr/bin/env python3
"""tools/starter/content.py -> backend/supabase/content/supademy_starter.sql and remove_supademy_starter.sql
    python3 tools/starter/build.py [--check]      --check only says whether the two files are up to date
    python3 tools/starter/build.py --answers FILE     FILE (json, outside this repository) -> FILE's folder/supademy_rounds.sql, which adds the questions and
                                                      their answers to the competition rounds and opens them. tests/tools/round_keys_test.mjs keeps them out of here.
The files are NOT migrations: nothing runs them by itself. The owner runs them by hand in the SQL Editor."""
import json, pathlib, sys
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from content import CLASS, CLUB, COURSES, CUP, NEWS, SPRINT, TUTOR

OUT = pathlib.Path(__file__).resolve().parents[2] / 'backend' / 'supabase' / 'content'
q = lambda s: 'null' if s is None else str(s) if isinstance(s, (int, float)) and not isinstance(s, bool) else str(s).lower() if isinstance(s, bool) else "'" + str(s).replace("'", "''") + "'"
arr = lambda xs: 'array[' + ', '.join(q(x) for x in xs) + ']::text[]'
KINDS = ['course', 'unit', 'lesson', 'exam', 'question', 'work', 'class', 'post', 'challenge', 'club', 'clubpost', 'news', 'cup', 'cupq']
uid = lambda kind, n: "50ade300-%04d-4000-8000-%012d" % (KINDS.index(kind) + 1, n)
made = {}   # table -> ids, for the remover
out = []


def row(table, vals, conflict='(id)'):
    cols = ', '.join(vals)
    out.append(f"  insert into public.{table} ({cols}) values ({', '.join(v if isinstance(v, Raw) else q(v) for v in vals.values())}){(' on conflict ' + conflict).rstrip()} do nothing;")
    if 'id' in vals: made.setdefault(table, []).append(vals['id'])


class Raw(str): pass


NONE, ADM, DAYS = Raw('null'), Raw('adm'), lambda n: Raw(f"day0 + interval '{n} days'")


def course(c, tutor=False):
    n = int(c['key']); cid = uid('course', n); exam = uid('exam', n) if c.get('test') else None
    if exam:
        row('exams', dict(id=exam, title=f"Practice test: {c['title']}", subject_id=c['subject'], grade=c['grade'], description=f"{len(c['test'])} questions. Take it as many times as you like.",
                          time_limit=15, pass_mark=60, max_attempts=0, published=True, created_by=ADM, school_id=NONE))
        for i, (ask, opts, right) in enumerate(c['test'], 1):
            assert len(opts) == 4 and 0 <= right < 4 and len(set(opts)) == 4, ask
            row('exam_questions', dict(id=uid('question', n * 100 + i), exam_id=exam, position=i, question=ask, options=Raw(q(json.dumps(opts, ensure_ascii=False)) + '::jsonb'), answer=right, points=1))
    who = Raw('tut') if tutor else NONE
    row('courses', dict(id=cid, title=c['title'], subject_id=c['subject'], grade=c['grade'], description=c['about'], color=c['color'], published=Raw('public.tutor_is_open(tut)') if tutor else True,
                        position=n, created_by=who if tutor else ADM, school_id=NONE, tutor_id=who, instructor_id=who, instant=bool(tutor)))
    row('course_units', dict(id=uid('unit', n), course_id=cid, position=1, title='Lessons', summary=''))
    for i, (title, lab, mins, body, keep) in enumerate(c['lessons'], 1):
        row('lessons', dict(id=uid('lesson', n * 100 + i), course_id=cid, unit_id=uid('unit', n), position=i, kind='lesson', title=title, body=body, takeaways=keep, lab_id=lab, minutes=mins,
                            exam_id=exam if i == len(c['lessons']) else None, free_preview=bool(tutor and i == 1)))
    if c.get('work'):
        t, pts, text = c['work']
        row('assignments', dict(id=uid('work', n), course_id=cid, position=1, title=t, instructions=text, points=pts, published=True))


def quiz(cup, first, items):
    for i, (ask, opts, right) in enumerate(items):
        assert len(set(opts)) == len(opts) == 4 and 0 <= right < 4, ask
        k = uid('cupq', first + i)
        row('competition_questions', dict(id=k, competition_id=cup, position=i + 1, prompt=ask, options=Raw(arr(opts)), points=1))
        row('competition_keys', dict(question_id=k, correct=right), '(question_id)')


HEAD = """-- =====================================================================
-- Supademy's own starter content. Made by tools/starter/build.py from tools/starter/content.py: change it there.
-- NOT a migration, and nothing runs it by itself. IT ADDS CONTENT TO THE DATABASE YOU RUN IT ON.
--
-- Everything here is Supademy's own work: %d free courses (%d lessons, %d practice tests), a class with three lab challenges,
-- a club, a competition with three rounds and a maths quiz (as drafts), and a news item. There are no invented people, schools, scores or reviews.
--  * It belongs to the first admin account of the site. That account judges the project round and marks the course work.
--  * Running it again adds only what is missing. It never changes or overwrites what is there, also not what you edited.
--  * The competition rounds are drafts without questions. The questions are in a private file, outside this public repository: see README.md beside this file.
--  * The class has a random code (Admin account → Classes). Members see each other's name and grade: give the code only to students you know.
--  * The tutor page is added only if an account with the username %s exists, signed up as a tutor (see README.md beside this file).
--  * All or nothing: if anything fails, nothing is kept.
-- =====================================================================
"""


def build():
    out.append('begin;\nset local time zone \'Africa/Addis_Ababa\';\n')
    out.append("""do $supademy$
declare adm uuid := (select id from public.profiles where role = 'admin' order by created_at limit 1);
  tut uuid := (select id from public.profiles where lower(username) = %s and role = 'tutor');
  day0 timestamptz := now();
begin
  if to_regclass('public.competition_funding') is null then raise exception 'This database is not up to date. Run the Supademy updates first. Nothing was changed.'; end if;
  if adm is null then raise exception 'This project has no admin account, so it may be the wrong project. Nothing was changed.'; end if;
  day0 := coalesce((select starts_at from public.competitions where id = %s), day0);   -- a second run keeps the first dates
""" % (q(TUTOR['username']), q(uid('cup', 1))))
    out.append('  -- free courses, for everyone who is logged in')
    for c in COURSES: course(c)
    out.append('  -- the class: its code is made by the database, and only the owner sees it')
    cl = uid('class', 1)
    row('classes', dict(id=cl, name=CLASS['name'], subject_id=CLASS['subject'], grade=CLASS['grade'], description=CLASS['about'], color=CLASS['color'], owner_id=ADM, school_id=NONE, leaderboard=False), '')
    for i, (kind, title, body) in enumerate(CLASS['posts'], 1):
        row('class_posts', dict(id=uid('post', i), class_id=cl, author_id=ADM, kind=kind, title=title, body=body))
    for i, (title, lab, text, unit, pts, ans, tol) in enumerate(CLASS['challenges'], 1):
        ch = uid('challenge', i)
        row('challenges', dict(id=ch, class_id=cl, lab_id=lab, title=title, instructions=text, kind='number', unit=unit, points=pts, created_by=ADM, school_id=NONE))
        row('challenge_keys', dict(challenge_id=ch, answer=ans, tolerance=tol), '(challenge_id)')
    out.append('  -- the club')
    cb = uid('club', 1)
    row('communities', dict(id=cb, slug=CLUB['slug'], name=CLUB['name'], name_am=CLUB['name_am'], kind='club', school_id=NONE, description=CLUB['about'], visibility='public', join_rule='open'))
    row('community_members', dict(community_id=cb, user_id=ADM, role='leader'), '')
    for i, (kind, title, body, public, pin) in enumerate(CLUB['posts'], 1):
        row('community_posts', dict(id=uid('clubpost', i), community_id=cb, author_id=ADM, kind=kind, title=title, body=body, is_public=public, pinned=pin))
    out.append('  -- the competition: three rounds, then a quiz of its own. They are drafts: their questions come from a private file, which also opens them')
    prev = None
    for i, r in enumerate(CUP['rounds'], 1):
        cp = uid('cup', i)
        row('competitions', dict(id=cp, title=CUP['title'] if i == 1 else f"{CUP['title']}: {r['name']}", subject='Science', kind=r['kind'], summary=r['summary'], details=r['details'], color=CUP['color'], starts_at=DAYS(r['start']), ends_at=DAYS(r['end']),
                                 minutes=r['minutes'], visibility='public', for_schools=True, status='draft', created_by=ADM, team_min=1, team_max=3, eligibility='Students of any school, and learners without a school.', previous_id=prev,
                                 lab_id=r.get('lab', ''), lab_goal='', lab_unit=r.get('unit', ''), lab_tries=r.get('tries', 3)))
        if r['kind'] == 'project':
            out.append(f"  if not exists (select 1 from public.competition_criteria where competition_id = '{cp}') then")
            for k, (n, d, p) in enumerate(CUP['rubric'], 1): out.append(f"    insert into public.competition_criteria (competition_id, position, name, details, points) values ('{cp}', {k}, {q(n)}, {q(d)}, {p});")
            out.append('  end if;')
        prev = cp
    for place, title in CUP['prizes']: row('competition_prizes', dict(competition_id=uid('cup', 1), place=place, title=title), '(competition_id, place)')
    row('competitions', dict(id=uid('cup', 9), title=SPRINT['title'], subject='Mathematics', kind='quiz', summary=SPRINT['summary'], details=SPRINT['details'], color=SPRINT['color'], starts_at=DAYS(SPRINT['start']), ends_at=DAYS(SPRINT['end']),
                             minutes=SPRINT['minutes'], visibility='public', for_schools=True, status='draft', created_by=ADM, team_min=1, team_max=1, eligibility='Everyone.'))
    out.append('  -- news')
    for i, (tag, title, body, link, text) in enumerate(NEWS, 1):
        if link == '#competitions': made.setdefault('news', []).append(uid('news', i)); continue   # told when the rounds open
        row('news', dict(id=uid('news', i), tag=tag, title=title, body=body, link=link, link_text=text, created_by=ADM, school_id=NONE))
    out.append("  -- the team's tutor page: only for an account that exists, and it is listed only after the usual checks in Admin → Tutors")
    out.append("  if tut is not null then")
    row('tutor_profiles', dict(user_id=Raw('tut'), headline=TUTOR['headline'], bio=TUTOR['bio'], subjects=Raw(arr(TUTOR['subjects'])), grades=Raw(arr(TUTOR['grades'])), languages=Raw(arr(TUTOR['languages'])), online=True, in_person=False), '(user_id)')
    out.append(f"  update public.tutor_profiles set headline = {q(TUTOR['headline'])}, bio = {q(TUTOR['bio'])}, subjects = {arr(TUTOR['subjects'])}, grades = {arr(TUTOR['grades'])}, languages = {arr(TUTOR['languages'])} where user_id = tut and headline = '' and bio = '';")
    course(TUTOR['course'], True)
    out.append(f"  update public.courses set published = true where id = '{uid('course', 6)}' and not published and public.tutor_is_open(tut);   -- a second run, after the page was approved")
    out.append('  end if;\nend $supademy$;')
    seen = ' + '.join(f"(select count(*) from public.{t} where id in ({', '.join(q(i) for i in made[t] if t not in ('courses',) or i != uid('course', 6))}))" for t in ('courses', 'exams', 'competitions'))
    out.append(f"commit;\n\n-- The last result must say 13: five courses, four tests and four competition rounds.\nselect {seen} as \"must be 13\";\n")
    n = sum(len(c['lessons']) for c in COURSES)
    text = HEAD % (len(COURSES), n, sum(1 for c in COURSES if c.get('test')), TUTOR['username']) + '\n'.join(out)
    rem = ["-- Takes Supademy's starter content out again (made by tools/starter/build.py).",
           '-- CAREFUL: it also deletes what people did in it: their progress in these courses, test results, class work, club posts and competition entries.',
           '-- Accounts, certificates and everything else stay. All or nothing.', 'begin;']
    for t in ('competitions', 'news', 'communities', 'classes', 'courses', 'exams'):
        order = made[t][::-1] if t == 'competitions' else made[t]
        rem.append(f"delete from public.{t} where id in ({', '.join(q(i) for i in order)});")
    rem += ['commit;', '']
    return {'supademy_starter.sql': text, 'remove_supademy_starter.sql': '\n'.join(rem)}


def rounds(path):
    """The private part: questions, answers and the lab goal. It fills only rounds that are still drafts, so a second run changes nothing."""
    del out[:]; a = json.loads(path.read_text(encoding='utf-8'))
    c1, c2, c3, c9 = (uid('cup', n) for n in (1, 2, 3, 9))
    out.append(f"""-- PRIVATE: it holds the answers. Never put it in the repository. Made by tools/starter/build.py --answers from {path.name}.
-- Run it after supademy_starter.sql. It gives the draft rounds their questions, opens them from this moment, and tells it in the news.
begin;
do $supademy$
declare adm uuid := (select id from public.profiles where role = 'admin' order by created_at limit 1); day0 timestamptz := now(); base timestamptz := (select starts_at from public.competitions where id = {q(c1)});
begin
  if base is null then raise exception 'Run supademy_starter.sql first. Nothing was changed.'; end if;
  if exists (select 1 from public.competitions where id in ({q(c1)}, {q(c2)}, {q(c3)}, {q(c9)}) and status <> 'draft') then raise notice 'The rounds are open already. Nothing was changed.'; return; end if;
  perform set_config('askolar.compete', '1', true);   -- the dates of all rounds move together
  update public.competitions set starts_at = starts_at + (day0 - base), ends_at = ends_at + (day0 - base), status = 'published' where id in ({q(c1)}, {q(c2)}, {q(c3)}, {q(c9)});
  update public.competitions set lab_goal = {q(a['cup_lab']['goal'])} where id = {q(c2)};
  perform set_config('askolar.compete', '', true);""")
    quiz(c1, 1, a['cup_quiz']); quiz(c9, 101, a['sprint_quiz'])
    row('competition_lab_keys', dict(competition_id=c2, target=a['cup_lab']['target'], tolerance=a['cup_lab']['tolerance']), '(competition_id)')
    for i, (tag, title, body, link, text) in enumerate(NEWS, 1):
        if link == '#competitions': row('news', dict(id=uid('news', i), tag=tag, title=title, body=body, link=link, link_text=text, created_by=ADM, school_id=NONE))
    out.append(f"""end $supademy$;
commit;

-- The last result must say 4: four open rounds.
select count(*) as "must be 4" from public.competitions where id in ({q(c1)}, {q(c2)}, {q(c3)}, {q(c9)}) and status <> 'draft';
""")
    return '\n'.join(out)


if '--answers' in sys.argv:
    src = pathlib.Path(sys.argv[sys.argv.index('--answers') + 1]).resolve(); repo = pathlib.Path(__file__).resolve().parents[2]
    if repo in src.parents and 'tests' not in src.parts: sys.exit('The answers must stay outside this repository.')
    to = pathlib.Path(sys.argv[sys.argv.index('--out') + 1]) if '--out' in sys.argv else src.parent / 'supademy_rounds.sql'
    to.write_text(rounds(src), encoding='utf-8', newline='\n'); print('written:', to); sys.exit()
files = build(); EXAMPLE = OUT.parents[1] / 'tests' / 'content'
files['../../tests/content/example_rounds.sql'] = rounds(EXAMPLE / 'example_answers.json')   # made-up answers, for backend/tests/sql/starter_content_test.sql
if '--check' in sys.argv:
    old = [n for n, t in files.items() if not (OUT / n).exists() or (OUT / n).read_text(encoding='utf-8').replace('\r\n', '\n') != t]
    print('out of date: ' + ', '.join(old) if old else 'starter content is up to date'); sys.exit(1 if old else 0)
OUT.mkdir(parents=True, exist_ok=True)
for n, t in files.items(): (OUT / n).write_text(t, encoding='utf-8', newline='\n')
print({n: len(t) for n, t in files.items()})
