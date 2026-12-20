"""Builds the demo (pilot) schools from tools/pilot/pilot.json. Run after changing that file:
    python3 tools/build_pilot.py
1. supabase/demo/load_demo_schools.sql: puts the demo schools in a live database. Never runs by itself: someone
   pastes it into the Supabase SQL Editor (see supabase/demo/README.md). Safe to run again.
2. assets/js/space/pilot-data.js: the same schools for demo mode (this browser only).
Every row has a fixed id made from its key, so running the loader twice changes the same rows instead of adding new ones.
"""
import json, pathlib, re, sys, uuid

ROOT = pathlib.Path(__file__).resolve().parent.parent
SPACE = uuid.UUID('a5c01a2d-0000-4000-8000-00000000de70')   # only used to make the fixed ids
pid = lambda *k: str(uuid.uuid5(SPACE, '/'.join(k)))
SYLLABUS = ('objectives', 'grading', 'textbook', 'office_hours', 'policies')
LIMITS = {'title': 120, 'summary': 1000, 'meets': 160, 'code': 20, 'room': 60}

def build():
    src = json.loads((ROOT / 'tools' / 'pilot' / 'pilot.json').read_text(encoding='utf-8'))
    bad = []
    def check(ok, msg):
        if not ok:
            bad.append(msg)
    labs = set(re.findall(r'"id": "([a-z0-9-]+)"', (ROOT / 'assets/js/sims/index.js').read_text(encoding='utf-8')))
    names = []
    for s in src['schools']:
        sk = s['key']
        s['id'] = pid(sk)
        check(s['slug'].startswith('demo-'), f'{sk}: the address must start with demo-')
        check('Demo' in s['name'], f'{sk}: the name must say Demo')
        people = {p['key']: p for p in s['people']}
        for t in s['terms']:
            t['id'] = pid(sk, 'term', t['key'])
        sections = {x['name']: x for x in s['sections']}
        for x in s['sections']:
            x['id'] = pid(sk, 'section', x['name'])
            check(people[x['homeroom']]['role'] == 'teacher', f"{sk} {x['name']}: the homeroom teacher must be a teacher")
        for p in s['people']:
            p['id'], p['ref'] = pid(sk, 'person', p['key']), f"{sk}/{p['key']}"
            names.append(p['username'])
            check(p['username'].startswith('demo.') and 'Demo-' in p['name'], f"{p['ref']}: a demo account must say so in its username and name")
            check(p.get('section') is None or p['section'] in sections, f"{p['ref']}: unknown section")
        for e in s['events']:
            e['id'] = pid(sk, 'event', e['key'])
        for n in s['news']:
            n['id'] = pid(sk, 'news', n['key'])
        for c in s['clubs']:
            c['id'] = pid(sk, 'club', c['key'])
            check(c['slug'].startswith('demo-') and 'Demo' in c['name'], f"{sk}/{c['key']}: a demo club must say so in its address and name")
            check(people[c['leader']]['role'] == 'teacher', f"{sk}/{c['key']}: a teacher leads the club")
            for o in c['posts']:
                o['id'] = pid(sk, 'club', c['key'], o['key'])
                check(o['by'] == c['leader'] or (o['by'] in c['members'] and o['kind'] in ('post', 'question')), f"{sk}/{c['key']}/{o['key']}: {o['by']} may not post this")
                for r in o.get('replies', []):
                    r['id'] = pid(sk, 'club', c['key'], o['key'], r['key'])
                    check(r['by'] == c['leader'] or r['by'] in c['members'], f"{sk}/{c['key']}/{o['key']}: {r['by']} is not a member")
        for c in s['courses']:
            ck, at = (sk, 'course', c['key']), f"{sk}/{c['key']}"
            c['id'] = pid(*ck)
            c['section_ids'] = [sections[n]['id'] for n in c['sections']]
            c['term_id'] = next(t['id'] for t in s['terms'] if t['key'] == c['term'])
            check(all(len(c['syllabus'].get(k, '')) > 20 for k in SYLLABUS), f'{at}: the syllabus is not complete')
            check(len(c['units']) >= 2 and len(c['lessons']) >= 2 and c['assignments'] and c['announcements'], f'{at}: not a complete course')
            check(people[c['teacher']]['role'] == 'teacher', f'{at}: the teacher must be a teacher')
            units = {}
            for u in c['units']:
                u['id'] = units[u['key']] = pid(*ck, 'unit', u['key'])
                check(u['day'] % 7 == 0, f"{at}/{u['key']}: a week starts on a Monday")
            for l in c['lessons']:
                l['id'], l['unit_id'] = pid(*ck, 'lesson', l['key']), units[l['unit']]
                check(not l.get('lab') or l['lab'] in labs, f"{at}/{l['key']}: unknown lab {l.get('lab')}")
                check(l['day'] % 7 < 5, f"{at}/{l['key']}: on a weekend")
            for a in c['assignments']:
                a['id'] = pid(*ck, 'assignment', a['key'])
                check(a['day'] % 7 < 5, f"{at}/{a['key']}: due on a weekend")
            for a in c['announcements']:
                a['id'] = pid(*ck, 'announcement', a['key'])
            for row in [c, *c['units'], *c['lessons'], *c['assignments'], *c['announcements']]:
                for k, n in LIMITS.items():
                    check(len(row.get(k, '')) <= n, f'{at}: {k} is too long')
    check(len(names) == len(set(names)), 'two demo accounts have the same username')
    text = json.dumps(src, ensure_ascii=False)
    check(not re.search(r'lorem|ipsum|todo|\bxxx\b', text, re.I), 'placeholder text found')
    check('$pilot$' not in text, 'the text must not contain $pilot$')
    if bad:
        sys.exit('tools/pilot/pilot.json:\n  ' + '\n  '.join(bad))
    return src['schools']

def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(text.encode('utf-8'))   # the same bytes on every system
    print(path.relative_to(ROOT).as_posix(), len(text))

if __name__ == '__main__':
    schools = build()
    tpl = (ROOT / 'tools' / 'pilot' / 'load.template.sql').read_text(encoding='utf-8')
    write(ROOT / 'supabase/demo/load_demo_schools.sql', tpl.replace('__PILOT__', json.dumps(schools, ensure_ascii=False, indent=1)))
    write(ROOT / 'assets/js/space/pilot-data.js', '/* Made by tools/build_pilot.py from tools/pilot/pilot.json: do not edit by hand.\n'
          '   The demo schools, for demo mode only (store-pilot.js loads this file). */\nSTEM.PILOT = ' + json.dumps(schools, ensure_ascii=False, separators=(',', ':')) + ';\n')
