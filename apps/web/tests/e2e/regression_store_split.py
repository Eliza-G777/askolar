# The built site leaves the demo's sample data out of the first download (tools/build-web.mjs, the @demo-only marks).
# Checks that the demo still works, that a live visit gets every part of the data layer without the sample file,
# and that a visit while the server cannot be reached fetches it and still shows the labs.
# Run through apps/web/tests/e2e/run_all.py. On the unbuilt site there is no sample file, and the same checks still hold.
import os, asyncio, json
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')

# one function from each part of the data layer: a part that failed to set itself up again would lose its own
PARTS = ['onChange', 'listSchools', 'tutorDirectory', 'listTerms', 'listCompetitions', 'listBooks', 'myLabResult', 'clubStatus',
         'myTutorCourses', 'coursePaymentInfo', 'classroomState', 'competitionBoards', 'studioRole', 'submitActivity']
# a stand-in for supabase-js with an empty database, so the live visit needs no other server
LIBRARY = """(() => {
  const q = new Proxy({}, { get: (_, k) => k === 'then' ? (res, rej) => Promise.resolve({ data: [], error: null }).then(res, rej) : () => q });
  window.supabase = { createClient: () => ({ from: () => q, rpc: () => q, storage: { from: () => q }, channel: () => q, removeChannel() {},
    auth: { getSession: async () => ({ data: { session: null } }), onAuthStateChange: () => ({}), signOut: async () => ({}) } }) };
})();"""

async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch(); errs = []

        async def relay(route):
            # the same test server under another name, so the demo is not allowed there
            await route.fulfill(response=await route.fetch(url=route.request.url.replace('http://askolar.test/', B)))

        async def visit(url, live=False):
            ctx = await b.new_context(service_workers='block', viewport={'width': 380, 'height': 800}); pg = await ctx.new_page()
            asked = []
            pg.on('pageerror', lambda e: errs.append(('live: ' if live else url + ' ') + str(e) + ' @ ' + ' | '.join((e.stack or '').split(chr(10))[1:3])))
            pg.on('request', lambda r: asked.append(r.url))
            await pg.route('http://askolar.test/**', relay)
            if live:
                await pg.route('**/api/config', lambda r: r.fulfill(status=200, content_type='application/json', body=json.dumps({'supabaseUrl': 'https://fake.supabase.co', 'supabaseAnonKey': 'anon'})))
                await pg.route('**/supabase.min.js', lambda r: r.fulfill(status=200, content_type='application/javascript', body=LIBRARY))
            await pg.goto(url)
            await pg.wait_for_function('() => window.STEM && STEM.store && document.querySelector("#app, main, body").innerText.length > 100', timeout=30000)
            await pg.wait_for_timeout(1500)
            built = await pg.evaluate('!!window.STEM_DEMO')
            sample = any('/b/demo.' in u for u in asked)
            return ctx, pg, built, sample

        ctx, pg, built, sample = await visit(B)
        ok(await pg.evaluate('STEM.store.mode') == 'demo', 'on this computer the site is the demo')
        ok(sample == built, f'the demo fetches the sample file when the site is built (built {built}, fetched {sample})')
        missing = await pg.evaluate('names => names.filter(n => typeof STEM.store[n] !== "function")', PARTS)
        ok(missing == [], f'the demo has every part of the data layer (missing {missing})')
        ok(await pg.evaluate('STEM.store.listSchools().then(s => s.length)') > 0, 'the demo schools are there')
        await ctx.close()

        ctx, pg, built, sample = await visit(B, live=True)
        ok(await pg.evaluate('STEM.store.mode') == 'live', 'with server settings the site is live')
        ok(not sample, 'a live visit does not download the sample data')
        missing = await pg.evaluate('names => names.filter(n => typeof STEM.store[n] !== "function")', PARTS)
        ok(missing == [], f'the live site has every part of the data layer (missing {missing})')
        await ctx.close()

        # an address the demo is not allowed on, with no server settings: the labs still work, logging in is paused
        ctx, pg, built, sample = await visit('http://askolar.test/')
        ok(await pg.evaluate('STEM.store.mode') == 'unavailable', 'with no server settings on another address, the store says it cannot reach the server')
        ok(await pg.evaluate('STEM.store.getLabs().then(l => l.length)') > 0, 'and the labs are still listed')
        msg = await pg.evaluate('STEM.store.signIn("abebe", "x").then(() => "signed in", e => e.message)')
        ok('cannot be reached' in msg, f'and logging in is refused with the reason ({msg[:60]})')
        await ctx.close()
        await b.close()
    print('ERRORS', errs)
    if fails or errs: raise SystemExit(1)

asyncio.run(main())
