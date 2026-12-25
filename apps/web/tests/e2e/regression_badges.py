# The numbers on the phone bar are counted without downloading the rows: a teacher's submissions carry every answer in full.
# Checks the demo badges for a teacher and a tutor, and the exact queries the live store sends (against a recording fake).
# Run through apps/web/tests/e2e/run_all.py.
import os, asyncio, json
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')

# A stand-in for supabase-js: records each query and answers with what the test needs.
FAKE = """
window.__calls = [];
const builder = table => { const rec = { table, ops: [] }; window.__calls.push(rec);
  const answer = () => table === 'profiles' ? { data: [{ id: 'u1', role: 'tutor', username: 'fake.tutor', name: 'Fake Tutor' }], error: null }
    : table === 'rpc:my_ungraded_count' ? (window.__oldDb ? { data: null, error: { code: 'PGRST202', message: 'Could not find the function public.my_ungraded_count in the schema cache' } } : { data: 5, error: null })
    : { data: [], error: null, count: table === 'submissions' ? 3 : table === 'tutor_requests' ? 2 : 0 };
  const b = new Proxy({}, { get(_, k) {
    if (k === 'then') return (res, rej) => Promise.resolve(answer()).then(res, rej);
    return (...args) => { rec.ops.push([k, ...args]); return b; };
  } });
  return b;
};
window.supabase = { createClient: () => ({
  from: builder, rpc: fn => builder('rpc:' + fn),
  auth: { getSession: async () => ({ data: { session: { user: { id: 'u1' } } } }), onAuthStateChange: () => ({ data: { subscription: { unsubscribe() {} } } }) },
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

        async def demo_as(user):
            ctx = await b.new_context(viewport={'width': 380, 'height': 800}); pg = await ctx.new_page(); pg.on('pageerror', lambda e: errs.append(str(e)))
            await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)
            await pg.goto(B + '#login'); await pg.wait_for_timeout(900)
            await pg.fill('form.login [name=u]', user); await pg.fill('form.login [name=p]', 'demo1234'); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(2400)
            await pg.evaluate("location.hash = '#dashboard'"); await pg.wait_for_timeout(1500)
            return ctx, pg

        async def badge(pg, key):
            return await pg.evaluate(f"(document.querySelector('#tabbar a[data-key={key}] .tbadge')||{{}}).textContent||''")

        # ---------- a teacher ----------
        ctx, pg = await demo_as('demo.bekele')
        waiting = await pg.evaluate("STEM.store.allSubmissions().then(r => r.filter(s => s.grade == null).map(s => s.id))")
        ok(len(waiting) >= 1, f'teacher: the demo has work waiting to be marked ({len(waiting)})')
        await pg.evaluate("window.__full = 0; const f = STEM.store.allSubmissions.bind(STEM.store); STEM.store.allSubmissions = (...a) => { window.__full++; return f(...a); }; void 0")
        await pg.evaluate("STEM.refreshTabBadges(true)")
        ok(await badge(pg, 'marking') == str(len(waiting)), f'teacher: Marking shows {len(waiting)} (got {await badge(pg, "marking")})')
        ok(await pg.evaluate("window.__full") == 0, 'teacher: the badge downloads no submissions')
        await pg.evaluate(f"STEM.store.gradeSubmission('{waiting[0]}', 5, 'ok')")
        await pg.evaluate("STEM.refreshTabBadges(true)")
        left = len(waiting) - 1
        ok(await badge(pg, 'marking') == (str(left) if left else ''), f'teacher: after marking one, {left} are left (got "{await badge(pg, "marking")}")')
        await ctx.close()

        # ---------- a tutor ----------
        ctx, pg = await demo_as('demo.tutor')
        asked = await pg.evaluate("STEM.store.incomingTutorRequests().then(r => r.filter(x => x.status === 'requested').length)")
        await pg.evaluate("window.__full = 0; const f = STEM.store.incomingTutorRequests.bind(STEM.store); STEM.store.incomingTutorRequests = (...a) => { window.__full++; return f(...a); }; void 0")
        await pg.evaluate("STEM.refreshTabBadges(true)")
        ok(asked >= 1 and await badge(pg, 'requests') == str(asked), f'tutor: Requests shows {asked} (got {await badge(pg, "requests")})')
        ok(await pg.evaluate("window.__full") == 0, 'tutor: the badge downloads no requests')
        await ctx.close()

        # ---------- the live queries ----------
        ctx = await b.new_context(service_workers='block'); pg = await ctx.new_page()
        await pg.add_init_script(FAKE)
        await pg.route('**/api/config', lambda r: r.fulfill(status=200, content_type='application/json', body=json.dumps({'supabaseUrl': 'https://fake.supabase.co', 'supabaseAnonKey': 'anon'})))
        await pg.route(lambda u: not u.startswith(B), lambda r: r.abort())
        await pg.goto(B); await pg.wait_for_timeout(2500)
        ok(await pg.evaluate("STEM.store && STEM.store.mode") == 'live', 'live: the site runs the live store with server settings')
        await pg.evaluate("window.__calls.length = 0")
        n = await pg.evaluate("STEM.store.countUngraded()")
        calls = await pg.evaluate("window.__calls.map(c => c.table)")
        ok(n == 5, f'live: the count comes back from the server ({n})')
        ok(calls == ['rpc:my_ungraded_count'], f'live: one database function counts my own courses\' unmarked work ({calls})')
        # a database that does not have the function yet: the old head-only count, still downloading nothing
        await pg.evaluate("window.__oldDb = true; window.__calls.length = 0")
        n = await pg.evaluate("STEM.store.countUngraded()")
        calls = await pg.evaluate("window.__calls.filter(c => c.table === 'submissions').map(c => c.ops)")
        ok(n == 3, f'live: before the database update the count still comes ({n})')
        ok(calls == [[['select', 'id', {'count': 'exact', 'head': True}], ['is', 'grade', None]]], f'live: and it is a head-only count of unmarked work ({calls})')
        await pg.evaluate("window.__calls.length = 0")
        n = await pg.evaluate("STEM.store.countNewTutorRequests()")
        calls = await pg.evaluate("window.__calls.filter(c => c.table === 'tutor_requests').map(c => c.ops)")
        ok(n == 2, f'live: the tutor count comes back ({n})')
        ok(calls == [[['select', 'id', {'count': 'exact', 'head': True}], ['eq', 'tutor_id', 'u1'], ['eq', 'status', 'requested']]], f'live: one head-only count of my new requests ({calls})')
        await ctx.close()

        ok(not errs, 'no page errors in the demo runs: ' + '; '.join(errs[:3]))
        await b.close()
    print('ALL BADGE CHECKS PASSED' if not fails else f'{len(fails)} BADGE CHECK(S) FAILED')
    raise SystemExit(1 if fails else 0)

asyncio.run(main())
