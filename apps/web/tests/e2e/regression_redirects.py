# Static check of netlify.toml's redirect rules and of the first script in index.html (no browser, no server).
# Why it exists: from 2026-12-03 to 2026-12-25 every school address (/<school>) answered "301 to itself" for ever, because Netlify
# ignores a trailing slash when it matches a rule, so the rule "/:school/" -> "/:school" also matched "/:school".
# This test runs a small copy of Netlify's matching over sample addresses and fails on a redirect that leads back to itself.
# Run through apps/web/tests/e2e/run_all.py (or on its own: python apps/web/tests/e2e/regression_redirects.py).
import json, pathlib, re, subprocess, sys

ROOT = pathlib.Path(__file__).resolve().parents[4]   # the repository: netlify.toml is here, and the published folder is named relative to it
FAILS = []


def check(ok, what):
    print(('ok    ' if ok else 'FAIL  ') + what)
    if not ok:
        FAILS.append(what)


import os
toml = pathlib.Path(os.environ.get('NETLIFY_TOML') or ROOT / 'netlify.toml').read_text(encoding='utf-8')   # NETLIFY_TOML: try another file


def parse(text):
    publish, rules, cur = '.', [], None
    for line in text.splitlines():
        s = line.split('#', 1)[0].strip() if not line.strip().startswith('#') else ''
        if not s:
            continue
        if s == '[[redirects]]':
            cur = {}
            rules.append(cur)
            continue
        if s.startswith('['):
            cur = None
            continue
        m = re.match(r'(\w+)\s*=\s*(.+)$', s)
        if not m:
            continue
        k, v = m.group(1), m.group(2).strip()
        v = v.strip('"') if v.startswith('"') else (v == 'true' if v in ('true', 'false') else (int(v) if v.isdigit() else v))
        if cur is not None:
            cur[k] = v
        elif k == 'publish':
            publish = v
    return publish, rules


PUBLISH, RULES = parse(toml)
# the built site if it is there (node tools/build-web.mjs), else its source: the files these checks look at are the same
SITE = ROOT / PUBLISH if (ROOT / PUBLISH / 'index.html').is_file() else ROOT / 'apps' / 'web'
segs = lambda p: [x for x in p.strip('/').split('/') if x != '']


def match(pattern, path):
    """Netlify ignores a trailing slash on both sides. ':name' is one segment, a trailing '*' is the rest."""
    ps, xs, params = segs(pattern), segs(path), {}
    for i, p in enumerate(ps):
        if p == '*':
            params['splat'] = '/'.join(xs[i:])
            return params
        if i >= len(xs):
            return None
        if p.startswith(':'):
            params[p[1:]] = xs[i]
        elif p != xs[i]:
            return None
    return params if len(ps) == len(xs) else None


def file_exists(path):
    f = (SITE / path.lstrip('/')).resolve()
    return path not in ('', '/') and f.is_file()


def resolve(path, hops=6):
    """-> (final status, final path, list of redirect hops)"""
    seen, steps = [], []
    for _ in range(hops):
        for r in RULES:
            p = match(r.get('from', ''), path)
            if p is None:
                continue
            if not r.get('force') and file_exists(path):
                continue                                   # a real file wins over a rule that is not forced
            to = r['to']
            for k, v in p.items():
                to = to.replace(':' + k, v)
            st = int(r.get('status', 301))
            if st in (301, 302, 303, 307, 308):
                steps.append((st, path, to))
                if segs(to) == segs(path) or to in seen:
                    return 'LOOP', path, steps
                seen.append(path)
                path = to
                break
            return st, to, steps
        else:
            return ('file' if file_exists(path) or path == '/' else 404), path, steps
    return 'LOOP', path, steps


# 1. a school's address, with and without a trailing slash, never redirects to itself
for p in ('/tana-demo', '/tana-demo/', '/entoto-demo-academy', '/askolar', '/a1b'):
    st, to, steps = resolve(p)
    check(st != 'LOOP', f'{p} does not redirect to itself ({steps[:1] if steps else "no redirect"})')
    check(st in (200, 301) and (st == 200 and to == '/index.html' or steps), f'{p} opens the app (status {st}, {to})')

for p in ('/app/my/school', '/app/competition/demo-cup-2026', '/app/', '/app'):
    st, to, steps = resolve(p)
    check((st, to, steps) == (200, '/app.html', []), f'{p} opens the app, and is not taken for a school (status {st}, {to})')

# 2. no rule leads back to itself: try each rule with an address it matches, with and without a trailing slash
for r in RULES:
    sample = re.sub(r':\w+', 'abc', r.get('from', '')).replace('*', 'x/y')
    for p in (sample, sample.rstrip('/') + '/'):
        st, to, steps = resolve(p)
        check(st != 'LOOP', f'the rule {r.get("from")} ({r.get("status")}) does not send {p} back to itself')

# 3. real files are still served as files
for p in ('/sw.js', '/index.html', '/404.html', '/assets/js/app.js'):
    if file_exists(p):
        st, to, steps = resolve(p)
        check(st == 'file' and not steps, f'{p} is served as the file it is')

# 4. the first script in index.html takes the trailing slash off before any relative file is asked for
html = (SITE / 'index.html').read_text(encoding='utf-8')
head = html.split('</head>')[0]
m = re.search(r'<script>([^<]*location\.replace[^<]*)</script>', head)
check(bool(m), 'index.html has the trailing-slash script in its head')
if m:
    rel = re.search(r'(?:src|href)="(?!https?:|data:|#|/)[^"]+"', head)   # none in the built site: its files are asked for from the top
    check(rel is None or m.start() < rel.start(), 'the script comes before the first relative file in the head')
    js = f'''
const run = (path) => {{ let to = null; const location = {{ pathname: path, search: '?a=1', hash: '#h', replace: u => to = u }}; new Function('location', {json.dumps(m.group(1))})(location); return to; }};
console.log(JSON.stringify([run('/tana-demo/'), run('/tana-demo'), run('/'), run('/index.html'), run('/assets/')]));'''
    try:
        out = subprocess.run(['node', '-e', js], capture_output=True, text=True, timeout=20)
        got = json.loads(out.stdout.strip() or '[]')
        check(got == ['/tana-demo?a=1#h', None, None, None, '/assets?a=1#h'], f'the script takes a trailing slash off a one-word address and leaves the others alone ({got})')
    except FileNotFoundError:
        print('skip  node is not installed: the script itself was not run')

# 5. the published folder is the built site, which holds the website and nothing else of the repository
allowed = {'index.html', '404.html', 'favicon.ico', 'manifest.webmanifest', 'sw.js', 'speedtest.html', 'app.html', 'try.html', 'assets', 'content', 'share', 'b', 'robots.txt', 'sitemap.xml', 'indexnow.txt'}
allowed |= {p.strip('/').split('/')[0] for p in re.findall(r"path: '(/[^']+)'", (ROOT / 'netlify' / 'lib' / 'site.mjs').read_text(encoding='utf-8'))}   # and the pages with an address of their own
builder = (ROOT / 'tools' / 'build-web.mjs').read_text(encoding='utf-8')
copied = set(re.findall(r"'([^']+)'", (re.search(r'const COPIED = \[([^\]]*)\]', builder) or [None, ''])[1]))
check(PUBLISH == 'apps/web/dist' and 'tools/build-web.mjs' in toml, f'Netlify builds the site and publishes the result ({PUBLISH})')
check(bool(copied) and copied <= allowed, f'the build copies only website files ({sorted(copied)})')
if (ROOT / PUBLISH).is_dir():
    top = {p.name for p in (ROOT / PUBLISH).iterdir() if not p.name.startswith('.')}
    check(top <= allowed, f'the built folder holds only website files (others: {sorted(top - allowed)})')
for p in ('/sw.template.js', '/tests/e2e/run_all.py', '/README.md', '/package.json', '/CHANGELOG.md'):
    st, to, steps = resolve(p)
    check(st == 404, f'{p} is never served (status {st})')

print('FAILED: %d' % len(FAILS) if FAILS else 'all checks passed')
sys.exit(1 if FAILS else 0)
