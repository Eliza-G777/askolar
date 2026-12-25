# Starting up with a real server (here a stand-in for supabase-js):
#  - a screen asks the database for each thing once, however many of its parts need it;
#  - a slow start must not lose a sign-in made while it is still loading, or a saved login that arrives late.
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
};
const builder = what => {
  const steps = [what];
  const b = new Proxy({}, { get(_, k) {
    if (k === 'then') return (res, rej) => { const sig = steps.join(' '); window.__calls.push(sig);
      const data = what.startsWith('rpc:') ? [] : (ROWS[what] || []);
      return Promise.resolve({ data, error: null, count: 0 }).then(res, rej); };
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

        async def open_site(address, slow=0, saved=1):
            ctx = await b.new_context(service_workers='block', viewport={'width': 380, 'height': 800}); pg = await ctx.new_page()
            pg.on('pageerror', lambda e: errs.append(str(e)))
            await pg.add_init_script(FAKE % {'slow': slow, 'saved': saved})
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

        # 3. someone signs in while the start is still loading (the saved-login check takes 12 s, longer than the site waits)
        ctx, pg = await open_site('#login', slow=12000, saved=0)
        await pg.wait_for_selector('button.lsubmit')
        await pg.fill('input[name="u"]', 'fake.student'); await pg.fill('input[name="p"]', 'secret-word'); await pg.click('button.lsubmit')
        await pg.wait_for_timeout(13500)
        state = await pg.evaluate("({ user: STEM.state.user && STEM.state.user.username, hash: location.hash })")
        ok(state['user'] == 'fake.student' and state['hash'] != '#login', f'a sign-in made during a slow start is kept ({state})')
        await ctx.close()

        # 4. a saved login on a slow link arrives after the site has given up waiting
        ctx, pg = await open_site('#home', slow=11000, saved=1)
        await pg.wait_for_timeout(13500)
        who = await pg.evaluate("STEM.state.user && STEM.state.user.username")
        ok(who == 'fake.student', f'a saved login that arrives late still signs the person in ({who})')
        await ctx.close()
        await b.close()
    print('ERRORS', errs)
    if fails or errs: raise SystemExit(1)

asyncio.run(main())
