# Signing out with no network must still sign this device out: the library keeps the saved login when the server
# cannot be told, and the next reload would be signed in again (on a shared computer, as the person who just left).
# Run through apps/web/tests/e2e/run_all.py.
import os, asyncio, json
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
KEY = 'sb-fake-auth-token'

# A stand-in for supabase-js that signs out the way 2.45.4 does with no network: says why, and keeps the saved login.
FAKE = """
const KEY = 'sb-fake-auth-token';
if (!sessionStorage.getItem('seeded')) { localStorage.clear(); localStorage.setItem(KEY, '{"refresh_token":"r"}'); localStorage.setItem(KEY + '-code-verifier', 'x'); sessionStorage.setItem('seeded', '1'); }
const builder = table => { const b = new Proxy({}, { get(_, k) {
    if (k === 'then') return (res, rej) => Promise.resolve({ data: table === 'profiles' ? [{ id: 'u1', role: 'student', username: 'fake.student', name: 'Fake Student' }] : [], error: null, count: 0 }).then(res, rej);
    return () => b;
  } }); return b; };
window.supabase = { createClient: () => ({
  from: builder, rpc: fn => builder('rpc:' + fn),
  auth: { storageKey: KEY,
    getSession: async () => ({ data: { session: localStorage.getItem(KEY) ? { user: { id: 'u1' } } : null } }),
    signOut: async () => ({ error: new Error('Failed to fetch') }),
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
        ctx = await b.new_context(service_workers='block', viewport={'width': 380, 'height': 800}); pg = await ctx.new_page()
        pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.add_init_script(FAKE)
        await pg.route('**/api/config', lambda r: r.fulfill(status=200, content_type='application/json', body=json.dumps({'supabaseUrl': 'https://fake.supabase.co', 'supabaseAnonKey': 'anon'})))
        await pg.route(lambda u: not u.startswith(B), lambda r: r.abort())
        await pg.goto(B); await pg.wait_for_timeout(2500)
        ok(await pg.evaluate("STEM.store.mode") == 'live', 'the site runs the live store')
        ok(await pg.evaluate("STEM.store.user() && STEM.store.user().username") == 'fake.student', 'a saved login signs the person in')
        await pg.evaluate("STEM.store.signOut()"); await pg.wait_for_timeout(500)
        ok(await pg.evaluate("STEM.store.user()") is None, 'sign-out: nobody is signed in')
        left = await pg.evaluate(f"[localStorage.getItem('{KEY}'), localStorage.getItem('{KEY}-code-verifier')]")
        ok(left == [None, None], f'sign-out with no network leaves no saved login on the device ({left})')
        await pg.reload(); await pg.wait_for_timeout(2500)
        ok(await pg.evaluate("STEM.store.user()") is None, 'and a reload does not sign them back in')
        await b.close()
    print('ERRORS', errs)
    if fails or errs: raise SystemExit(1)

asyncio.run(main())
