# Supademy 3.4, Phase 1 part (a): the shared route table (packages/contracts/routes.json) matches the website's real pages.
# The phone app reads a copy of this table, so a link in a notification, a poster or a message opens the same place in both.
# Run through apps/web/tests/e2e/run_all.py.
import os, re, json, asyncio, pathlib
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
ROOT = pathlib.Path(__file__).resolve().parents[4]   # the repository
TABLE = json.loads((ROOT / 'packages' / 'contracts' / 'routes.json').read_text(encoding='utf-8'))
APPCOPY = ROOT / 'apps' / 'mobile' / 'assets' / 'routes.json'
R = TABLE['routes']

async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)

    # 1. the table itself
    ok(TABLE.get('version') == 1 and len(R) > 60, f'the table has {len(R)} entries')
    bad = [e['page'] for e in R if not all(k in e for k in ('page', 'pattern', 'sample'))]
    ok(not bad, 'every entry has a page, a pattern and a sample ' + str(bad[:3]))
    py_bad = []
    for e in R:
        try:
            if not re.search(e['pattern'], e['sample']): py_bad.append(e['page'] + ' (sample does not match its own pattern)')
        except re.error as x: py_bad.append(e['page'] + ' (' + str(x) + ')')
    ok(not py_bad, 'every pattern compiles and matches its own sample ' + str(py_bad[:3]))
    ok(all(e.get('app') in TABLE['native'] for e in R if e.get('app')), 'every native screen named in the table is one the app lists')
    ok(all(e.get('view') in TABLE['views'] for e in R if e.get('view')), 'every view named in the table is one the app lists')
    ok(all(e['pattern'].startswith('^') and e['pattern'].endswith('$') for e in R), 'every pattern is anchored (^ and $)')
    first = {}
    for i, e in enumerate(R):
        j = next(k for k, f in enumerate(R) if re.search(f['pattern'], e['sample']))
        if j != i: first[e['sample']] = R[j]['page']
    ok(not first, 'no earlier entry swallows a later entry\'s sample ' + str(list(first.items())[:3]))
    ok(R[-1]['page'] == 'subject', 'the catch-all for a subject or lab id comes last')
    if APPCOPY.exists():
        ok(json.loads(APPCOPY.read_text(encoding='utf-8')) == TABLE, 'the phone app\'s copy is identical (run: python tools/build_mobile_assets.py)')
    else:
        ok(True, 'the phone app has no copy yet')

    # 2. against the running website
    async with async_playwright() as p:
        b = await p.chromium.launch(); errs = []
        ctx = await b.new_context(viewport={'width': 1280, 'height': 900}); pg = await ctx.new_page(); pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload()
        await pg.wait_for_function("window.STEM && STEM.pages && STEM.pages.length > 0 && STEM.state && (STEM.state.labs || []).length > 0", timeout=30000)
        await pg.evaluate('STEM.inside.load()')   # the pages of signed-in people come in a second part of the built site
        await pg.wait_for_timeout(800)
        # each sample opens the page the table says it opens
        wrong = await pg.evaluate("""(entries) => entries.filter(e => !e.builtin).map(e => {
          const p = STEM.pages.find(x => { try { return x.match(e.sample); } catch (er) { return false; } });
          return (p && p.name) === e.page ? null : e.sample + ' -> ' + ((p && p.name) || 'nothing') + ' (table says ' + e.page + ')'; }).filter(Boolean)""", R)
        ok(not wrong, f'on the website, each of the {len(R) - 1} samples opens the page the table names ' + str(wrong[:4]))
        js_bad = await pg.evaluate("(entries) => entries.filter(e => !new RegExp(e.pattern).test(e.sample)).map(e => e.page)", R)
        ok(not js_bad, 'every pattern also works as a JavaScript expression ' + str(js_bad[:3]))
        # every page the website registers is in the table (or named as hidden behind another page)
        names = await pg.evaluate("[...new Set(STEM.pages.map(p => p.name))]")
        listed = {e['page'] for e in R} | set(TABLE['shadowed'])
        missing = [n for n in names if n not in listed]
        ok(not missing, f'all {len(names)} registered pages are in the table ' + str(missing[:5]))
        ok(all(v in names for v in TABLE['shadowed'].values()) and all(k in names for k in TABLE['shadowed']), 'each hidden page names a page that exists')
        # the home page is not a registered page, so the table marks it built in
        ok(await pg.evaluate("!STEM.pages.some(p => { try { return p.match('home'); } catch (e) { return false; } })"), '#home is handled outside the page list, as the table says')
        # a #my/<product>/<section> address points at a section the website really has
        secs = await pg.evaluate("Object.fromEntries(Object.entries(STEM.appPages || {}).map(([k, v]) => [k, Object.keys(v)]))")
        my_bad = []
        for e in R:
            if e['page'] == 'my' and e['sample'].count('/') >= 2:
                parts = e['sample'].split('/')[1:]
                app = 'studio' if parts[0] == 'labs' else parts[0]
                if parts[1] not in secs.get(app, []): my_bad.append(e['sample'])
        ok(not my_bad, 'every #my/... sample in the table is a real section ' + str(my_bad))
        await ctx.close(); await b.close()

    # 3. every link a notification can carry opens a known place (not just the catch-all)
    links = set()
    for f in sorted((ROOT / 'backend' / 'supabase' / 'migrations').glob('*.sql')):
        for m in re.finditer(r"'(#[A-Za-z0-9/_.-]+)'", f.read_text(encoding='utf-8')):
            t = m.group(1)
            if re.fullmatch(r'#[0-9a-fA-F]{3}|#[0-9a-fA-F]{6}', t) or t[-1] in '-/': continue   # colours; prefixes are handled below
            links.add(t)
    prefixes = set()
    for f in sorted((ROOT / 'backend' / 'supabase' / 'migrations').glob('*.sql')):
        for m in re.finditer(r"'(#[a-z][A-Za-z0-9/_.-]*[-/])'\s*\|\|", f.read_text(encoding='utf-8')):
            prefixes.add(m.group(1))
    UID = '0b9f6a52-1111-4222-8333-444455556666'
    def fill(p):   # a notification adds an id after the prefix; use the shape the database really puts there
        if p == '#lesson-': return p[1:] + UID + '-' + UID
        if p == '#community/': return p[1:] + 'robotics-club'
        if p == '#lectures/': return p[1:] + '2026-01-05'   # "Next up" links to a day of lectures, by date
        return p[1:] + UID
    samples = {l[1:] for l in links} | {fill(p) for p in prefixes}
    unknown = []
    for s in sorted(samples):
        e = next((x for x in R if re.search(x['pattern'], s)), None)
        if e is None or (e['page'] == 'subject' and not s.endswith('-lab')): unknown.append(s)
    ok(not unknown, f'all {len(samples)} link shapes used by notifications are in the table ' + str(unknown[:6]))
    ok(not errs, 'no script errors ' + str(errs[:2]))
    print('FAILED: ' + ', '.join(fails) if fails else 'All route checks passed')
    raise SystemExit(1 if fails else 0)
asyncio.run(main())
