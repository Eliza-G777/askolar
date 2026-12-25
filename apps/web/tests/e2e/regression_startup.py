# Starting up with a real server (here a stand-in for supabase-js):
#  - a screen asks the database for each thing once, however many of its parts need it;
#  - a database that has my_school_work gives a student's classes and courses in one call, and the screen reads the same without it;
#  - a slow start must not lose a sign-in made while it is still loading, or a saved login that arrives late;
#  - the database library comes from another server: a page opened before it has arrived waits for it, and a failed download is tried again.
# Run through apps/web/tests/e2e/run_all.py.
import os, asyncio, json
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')

# Every query that is run is noted in window.__calls, with its filters, so that a repeated one can be told apart from a different one.
# __slow: how long the library takes to find the saved login (a slow connection). __saved: whether there is one when the page opens.
FAKE = """
const KEY = 'sb-fake-auth-token', SLOW = %(slow)d;
if (!sessionStorage.getItem('seeded')) { localStorage.clear(); if (%(saved)d) localStorage.setItem(KEY, '1'); sessionStorage.setItem('seeded', '1'); }
window.__calls = [];
const ME = { id: 'u1', role: 'student', username: 'fake.student', full_name: 'Fake Student', school_id: null, lang: 'en' };
const ROWS = {
  profiles: [ME],
  classes: [{ id: 'c1', name: 'Physics 11A', color: '#123456', subject_id: null, code: 'ABCD12', owner_id: 't1', archived: false, created_at: '2026-01-01' }],
  courses: [{ id: 'k1', title: 'Motion', published: true, position: 1, owner_id: 't1' }],
  class_posts: [{ id: 'p1', class_id: 'c1', kind: 'course', title: 'Study motion', ref_id: 'k1', created_at: '2026-02-01' }],
  assignments: [{ id: 'a1', course_id: 'k1', title: 'Free fall sheet', published: true, points: 10, position: 1 }],
  lessons: [1, 2, 3].map(n => ({ id: 'l' + n, course_id: 'k1', title: 'Lesson ' + n, position: n })),
  schools: [{ id: 's1', slug: 'fake-school', name: 'Fake Slow School', city: 'Bahir Dar', status: 'active', listed: true }],
};
// __work: whether the database has my_school_work
const WORK = %(work)d, GONE = { message: 'Could not find the function public.my_school_work in the schema cache', code: 'PGRST202' };
const answer = what => {
  if (what.startsWith('rpc:my_school_work')) return WORK ? { data: { classes: ROWS.classes, posts: ROWS.class_posts, courses: ROWS.courses,
    assignments: ROWS.assignments, lessons: { k1: 3 } }, error: null } : { data: null, error: GONE };
  return { data: what.startsWith('rpc:') ? [] : (ROWS[what] || []), error: null, count: 0 };
};
const builder = what => {
  const steps = [what];
  const b = new Proxy({}, { get(_, k) {
    if (k === 'then') return (res, rej) => { const sig = steps.join(' '); window.__calls.push(sig);
      return Promise.resolve(answer(what)).then(res, rej); };
    return (...a) => { steps.push(String(k) + JSON.stringify(a)); return b; };
  } });
  return b;
};
const session = () => localStorage.getItem(KEY) ? { user: { id: 'u1' } } : null;
window.supabase = { createClient: () => ({
  from: builder, rpc: (fn, args) => builder('rpc:' + fn + JSON.stringify(args || {})),
  auth: { storageKey: KEY,
    getSession: async () => { await new Promise(r => setTimeout(r, SLOW)); return { data: { session: session() } }; },
    signInWithPassword: async () => { localStorage.setItem(KEY, '1'); return { data: { session: session() }, error: null }; },
    signOut: async () => { localStorage.removeItem(KEY); return { error: null }; },
    onAuthStateChange: () => ({ data: { subscription: { unsubscribe() {} } } }) },
  channel: () => { const c = { on: () => c, subscribe: () => c }; return c; }, removeChannel() {}, storage: { from: () => ({}) },
}) };
"""

async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch(); errs = []

        async def open_site(address, slow=0, saved=1, work=0):
            ctx = await b.new_context(service_workers='block', viewport={'width': 380, 'height': 800}); pg = await ctx.new_page()
            pg.on('pageerror', lambda e: errs.append(str(e)))
            await pg.add_init_script(FAKE % {'slow': slow, 'saved': saved, 'work': work})
            await pg.route('**/api/config', lambda r: r.fulfill(status=200, content_type='application/json', body=json.dumps({'supabaseUrl': 'https://fake.supabase.co', 'supabaseAnonKey': 'anon'})))
            await pg.route(lambda u: not u.startswith(B), lambda r: r.abort())
            await pg.goto(B + address)
            return ctx, pg

        # 1. a signed-in student opens the home
        ctx, pg = await open_site('#dashboard')
        await pg.wait_for_timeout(3500)
        calls = await pg.evaluate('window.__calls')
        again = sorted({c for c in calls if calls.count(c) > 1})
        ok(len([c for c in calls if c.startswith('classes select["*"] order')]) == 1 and 'Fake' in await pg.inner_text('#dyn'),
           'the home is drawn for the person, and asks for the classes once')
        ok(not again, f'the home asks nothing twice ({[c[:60] for c in again]})')
        # 2. shared reads: each caller has its own copy, and a write is followed by a fresh read
        counts = await pg.evaluate("""async () => {
          const n = () => window.__calls.filter(c => c.startsWith('classes select["*"] order')).length, start = n();
          const a = await STEM.store.listClasses(); a.length = 0;
          const b = await STEM.store.listClasses(); const shared = n() - start;
          await STEM.store.markNotificationsRead(null);
          await STEM.store.listClasses();
          return { shared, own: b.length, after: n() - start - shared };
        }""")
        ok(counts['own'] == 1, f'what one part changes in its copy the others do not see ({counts})')
        ok(counts['shared'] <= 1 and counts['after'] == 1, f'the list is asked again after a write, and not before ({counts})')
        await ctx.close()

        # 3. school work in one call where the database has it, one thing at a time where it does not: the same screen either way
        seen = {}
        for work in (1, 0):
            ctx, pg = await open_site('#my/academy', work=work)
            await pg.wait_for_timeout(3500)
            calls = await pg.evaluate('window.__calls')
            singly = [c for c in calls if c.startswith(('courses select["*"] eq', 'class_posts ', 'rpc:class_people'))]
            seen[work] = await pg.inner_text('#dyn')
            if work:
                ok(not singly and len([c for c in calls if c.startswith('rpc:my_school_work')]) == 1, f'one call gives the school work ({[c[:50] for c in singly]})')
            else:
                ok(bool(singly), 'a database without it is asked the old way')
            await ctx.close()
        ok('Free fall sheet' in seen[1] and 'Study motion' in seen[1], f'the work is listed ({seen[1][:300]!r})')
        ok(seen[1] == seen[0], f'and reads the same both ways ({seen[0][:300]!r})')

        # 4. someone signs in while the start is still loading (the saved-login check takes 12 s, longer than the site waits)
        ctx, pg = await open_site('#login', slow=12000, saved=0)
        await pg.wait_for_selector('button.lsubmit')
        await pg.fill('input[name="u"]', 'fake.student'); await pg.fill('input[name="p"]', 'secret-word'); await pg.click('button.lsubmit')
        await pg.wait_for_timeout(13500)
        state = await pg.evaluate("({ user: STEM.state.user && STEM.state.user.username, hash: location.hash })")
        ok(state['user'] == 'fake.student' and state['hash'] != '#login', f'a sign-in made during a slow start is kept ({state})')
        await ctx.close()

        # 5. a saved login on a slow link arrives after the site has given up waiting
        ctx, pg = await open_site('#home', slow=11000, saved=1)
        await pg.wait_for_timeout(13500)
        who = await pg.evaluate("STEM.state.user && STEM.state.user.username")
        ok(who == 'fake.student', f'a saved login that arrives late still signs the person in ({who})')
        await ctx.close()

        # 6. the library is not there when the site starts: it is downloaded, late or not at all
        async def open_late(address, delay=0, down=None):
            ctx = await b.new_context(service_workers='block', viewport={'width': 380, 'height': 800}); pg = await ctx.new_page()
            pg.on('pageerror', lambda e: errs.append('late library: ' + str(e)))
            library = '(() => {' + FAKE % {'slow': 0, 'saved': 0, 'work': 0} + '})();'
            async def download(route):
                if down and down['still']: return await route.abort()
                await asyncio.sleep(delay)
                await route.fulfill(status=200, content_type='application/javascript', body=library)
            await pg.route(lambda u: not u.startswith(B), lambda r: r.abort())
            await pg.route('**/supabase.min.js', download)
            await pg.route('**/api/config', lambda r: r.fulfill(status=200, content_type='application/json', body=json.dumps({'supabaseUrl': 'https://fake.supabase.co', 'supabaseAnonKey': 'anon'})))
            await pg.goto(B + address, wait_until='domcontentloaded')
            return ctx, pg

        # a link to a public page, first with a short wait, then with one longer than the site waits at start-up
        for delay in (2, 11):
            ctx, pg = await open_late('#schools', delay=delay)
            await pg.wait_for_timeout((delay + 3) * 1000)
            text = await pg.inner_text('#dyn')
            ok('Fake Slow School' in text, f'a page opened before the library arrives shows its list once it does (library after {delay} s: {text[-120:]!r})')
            await ctx.close()

        # the download fails; logging in says why, and works once the library can be fetched
        down = {'still': True}
        ctx, pg = await open_late('#login', down=down)
        await pg.wait_for_selector('button.lsubmit')
        await pg.fill('input[name="u"]', 'fake.student'); await pg.fill('input[name="p"]', 'secret-word'); await pg.click('button.lsubmit')
        await pg.wait_for_timeout(1500)
        said = await pg.inner_text('#dyn')
        ok('server cannot be reached' in said, 'with no library, logging in says the server cannot be reached')
        down['still'] = False
        await pg.click('button.lsubmit')
        await pg.wait_for_timeout(2500)
        who = await pg.evaluate("STEM.state.user && STEM.state.user.username")
        ok(who == 'fake.student', f'and the next try fetches it and signs in ({who})')
        await ctx.close()
        await b.close()
    print('ERRORS', errs)
    if fails or errs: raise SystemExit(1)

asyncio.run(main())
