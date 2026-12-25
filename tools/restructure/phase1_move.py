"""Plan C, Phase 1: where every tracked file goes. This is the record of the move (docs/restructure/2-inventory.md has the reasons).

    python3 tools/restructure/phase1_move.py --plan [file-map.csv]    prints the rules with their counts, writes the full old -> new list
    python3 tools/restructure/phase1_move.py --do                      moves the files (git mv); nothing else changes in them

First match wins; a rule ending in "/" matches a whole folder, any other rule matches one file.
Left where they are on purpose (decision X1 in docs/restructure/4-decisions.md): netlify/functions, netlify/lib and the root package.json
(they move in Phase 5 with the api), tests/tools (they test those functions), tools/ and tools_build_sw.py, docs/, .github/, the root notes.
"""
import collections, csv, os, subprocess, sys

RULES = [
    ('R01', 'index.html', 'apps/web/index.html', 'the website entry page'),
    ('R01', '404.html', 'apps/web/404.html', 'the website error page'),
    ('R01', 'manifest.webmanifest', 'apps/web/manifest.webmanifest', 'the website manifest'),
    ('R01', 'sw.template.js', 'apps/web/sw.template.js', 'offline helper template (tools/build.py writes sw.js from it)'),
    ('R01', 'sw.js', 'apps/web/sw.js', 'generated offline helper (Phase 2 writes it into dist/ instead of committing it)'),
    ('R02', 'assets/', 'apps/web/assets/', 'website scripts, styles, images, icons'),
    ('R03', 'content/', 'apps/web/content/', 'website content files (quizzes, notices)'),
    ('R03', 'share/', 'apps/web/share/', 'pre-built share pages'),
    ('R05', 'supabase/', 'backend/supabase/', 'migrations, edge functions, config, demo scripts and ALL_IN_ONE.sql stay together in a folder named supabase/ (the Supabase CLI needs that name), so every path inside the SQL tests stays valid'),
    ('R06', 'tests/sql/', 'backend/tests/sql/', 'SQL tests belong with the database'),
    ('R06', 'tests/run_sql_tests.sh', 'backend/tests/run_sql_tests.sh', 'runner of the SQL tests (it works from backend/)'),
    ('R07', 'tests/e2e/', 'apps/web/tests/e2e/', 'browser tests of the website'),
    ('R09', 'mobile/', 'apps/mobile/', 'the Flutter phone app'),
    ('R10', 'capacitor/', 'apps/capacitor/', 'kept as a fallback, never shipped (decision D13)'),
    ('R11', 'tools/routes.json', 'packages/contracts/routes.json', 'the route table is a contract used by the website, the app and the tests'),
]

def tracked():
    out = subprocess.run(['git', 'ls-files', '-z'], capture_output=True, check=True).stdout.decode('utf-8')
    return [f for f in out.split('\0') if f]

def target(f):
    for rid, old, new, why in RULES:
        if old.endswith('/'):
            if f.startswith(old): return rid, new + f[len(old):], why
        elif f == old: return rid, new, why
    return None

def main():
    files = tracked()
    rows, stay = [], []
    for f in files:
        t = target(f)
        (rows if t else stay).append((f,) + (t if t else (None, f, 'stays')))
    clash = [k for k, v in collections.Counter(r[2] for r in rows).items() if v > 1]
    assert not clash, clash
    assert not [r for r in rows if r[2] in set(files)], 'a target is also an existing file'
    if '--plan' in sys.argv:
        cnt = collections.Counter(r[1] for r in rows)
        for rid, old, new, why in RULES: print('%s | %-24s -> %-34s | %4d' % (rid, old, new, sum(1 for r in rows if r[1] == rid and (r[0].startswith(old) if old.endswith('/') else r[0] == old))))
        print('tracked', len(files), '| moved', len(rows), '| stay', len(stay))
        path = next((a for a in sys.argv[2:] if not a.startswith('--')), None)
        if path:
            with open(path, 'w', encoding='utf-8', newline='') as fh:
                w = csv.writer(fh, lineterminator='\n'); w.writerow(['old_path', 'new_path', 'rule', 'why'])
                for f, rid, new, why in rows: w.writerow([f, new, rid, why])
                for f, rid, new, why in stay: w.writerow([f, f, 'stay', why])
            print('wrote', path)
    if '--do' in sys.argv:
        by_dir = collections.defaultdict(list)
        for f, rid, new, why in rows: by_dir[os.path.dirname(new)].append((f, new))
        for d, pairs in sorted(by_dir.items()):
            os.makedirs(d, exist_ok=True)
        for d, pairs in sorted(by_dir.items()):
            # files that keep their name go in one command per folder pair; a renamed file (the route table, none else) is moved alone
            same = [(a, b) for a, b in pairs if os.path.basename(a) == os.path.basename(b)]
            other = [(a, b) for a, b in pairs if os.path.basename(a) != os.path.basename(b)]
            groups = collections.defaultdict(list)
            for a, b in same: groups[os.path.dirname(a)].append(a)
            for src_dir, names in groups.items():
                for i in range(0, len(names), 60):
                    subprocess.run(['git', 'mv', '--'] + names[i:i + 60] + [d + '/'], check=True)
            for a, b in other: subprocess.run(['git', 'mv', '--', a, b], check=True)
        print('moved', len(rows), 'files')

if __name__ == '__main__':
    main()
