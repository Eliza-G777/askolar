# Supademy 1.1, item 8: /try. The normal site holds no sample school in use; only try.html starts it. Run through run_all.py (built site, see below).
import os, asyncio, re, urllib.parse
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
PORT = urllib.parse.urlparse(B).port or 80
async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        # a real-looking address: the name points at this computer, but it is not localhost
        b = await p.chromium.launch(args=['--host-resolver-rules=MAP live.example 127.0.0.1'])
        LIVE = f'http://live.example:{PORT}/'
        ctx = await b.new_context(); pg = await ctx.new_page(); asked = []; errs = []
        pg.on('request', lambda r: asked.append(r.url)); pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.goto(LIVE); await pg.wait_for_function('window.STEM && STEM.store', timeout=20000); await pg.wait_for_timeout(1500)
        ok(await pg.evaluate("STEM.store.mode") == 'unavailable', 'the normal site on a real address has no sample school: ' + str(await pg.evaluate("STEM.store.mode")))
        ok(await pg.evaluate("!window.STEM_TRY"), 'it is not in try mode')
        await pg.goto(LIVE + '#try'); await pg.wait_for_timeout(1500)
        ok(await pg.locator('.trywho').count() == 0 and await pg.locator('#tryBar').count() == 0, 'the normal site shows no try page')
        await ctx.close()
        # /try itself
        ctx = await b.new_context(viewport={'width': 1100, 'height': 900}); pg = await ctx.new_page(); asked = []; pg.on('request', lambda r: asked.append(r.url)); pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.goto(LIVE + 'try.html'); await pg.wait_for_function('window.STEM && STEM.store', timeout=20000); await pg.wait_for_timeout(2500)
        ok(await pg.evaluate("STEM.store.mode") == 'demo', 'the try page runs the sample school')
        ok(not any('/api/' in u and 'config' not in u for u in asked) and not any('supabase' in u for u in asked), 'nothing is asked of a server')
        ok('Sample school, nothing is saved' in await pg.locator('#tryBar').inner_text(), 'the bar says so')
        ok(await pg.locator('[data-who]').count() == 5, 'five people to look around as')
        await pg.click('[data-who=student]'); await pg.wait_for_timeout(3000)
        ok('Step 1 of 5' in await pg.locator('#tryBar').inner_text(), 'the student has five steps')
        ok(await pg.evaluate("STEM.state.user && STEM.state.user.username") == 'demo.liya', 'the sample student is signed in')
        ok(await pg.evaluate("!location.hash.startsWith('#try')") and await pg.evaluate("location.pathname") == '/try.html', 'the address stays the try page')
        await pg.click('#tryBar [data-next]'); await pg.wait_for_timeout(2000)
        ok('Step 2 of 5' in await pg.locator('#tryBar').inner_text(), 'Next step moves on')
        ok(await pg.locator('#tryBar .own').count() == 1, 'Make my own account is there')
        ok(not errs, 'no page errors: ' + '; '.join(errs[:2]))
        # the visitor's own keys are never touched by /try, and the normal site afterwards shows no sample data
        ctx = await b.new_context(); pg = await ctx.new_page()
        await pg.goto(LIVE + 'robots.txt')
        await pg.evaluate("['dscCfg','branaPending','dscDemoDB_v8','dscDemoSession','supademyCarry'].forEach(k=>localStorage.setItem(k,'KEEP-'+k))")
        await pg.goto(LIVE + 'try.html'); await pg.wait_for_function('window.STEM && STEM.store', timeout=20000); await pg.wait_for_timeout(2500)
        await pg.click('[data-who=student]'); await pg.wait_for_timeout(2500)
        await pg.evaluate("STEM.carry.add({lab:'x',subject:'y',kind:'builtin',secs:5,inter:1}); STEM.offline.queue({lab:'z',subject:'y',kind:'builtin',secs:5,inter:1})")
        kept = await pg.evaluate("['dscCfg','branaPending','dscDemoDB_v8','dscDemoSession','supademyCarry'].map(k=>localStorage.getItem(k)===('KEEP-'+k))")
        ok(all(kept), 'try does not read or write the keys of the real site: ' + str(kept))
        ok(await pg.evaluate("localStorage.getItem('tryDemoDB_v8')!==null && localStorage.getItem('tryPending')!==null"), 'it keeps its own keys')
        ok(await pg.evaluate("sessionStorage.getItem('supademyCarry')===null"), 'sample work is never carried to an account')
        await pg.goto(LIVE); await pg.wait_for_function('window.STEM && STEM.state', timeout=20000); await pg.wait_for_timeout(1500)
        ok(await pg.evaluate("!STEM.state.user && !window.STEM_TRY"), 'the normal site afterwards is not signed in to a sample person')
        await ctx.close()
        # the service worker
        sw = open(os.path.join(os.path.dirname(__file__), '..', '..', 'sw.template.js'), encoding='utf8').read()
        ok("try(\\.html|\\/)?$" in sw.replace('\\\\', '\\') or 'try' in sw and 'Response.redirect(\'/\'' in sw, 'the service worker sends /try to the network and never answers it with the app')
        # a visitor's lab work is asked about, and kept for the session only
        ctx = await b.new_context(); pg = await ctx.new_page()
        await pg.goto(f'http://localhost:{PORT}/'); await pg.wait_for_function('!!(window.STEM && STEM.store && STEM.store.signIn)', timeout=20000); await pg.wait_for_timeout(1500)
        await pg.evaluate("sessionStorage.setItem('supademyCarry', JSON.stringify([{lab:'x',subject:'y',kind:'builtin',secs:5,inter:1}]))")
        await pg.evaluate("STEM.store.signIn('abebe','student123')"); await pg.wait_for_timeout(2500)
        ok('Keep this in your account?' in await pg.locator('.modal, dialog, [role=dialog]').first.inner_text(), 'after signing in the visitor is asked before anything is taken')
        await pg.click('.no'); await pg.wait_for_timeout(500)
        ok(await pg.evaluate("sessionStorage.getItem('supademyCarry')===null"), 'saying no forgets it')
        await ctx.close()
        await b.close()
    if fails: raise SystemExit(1)
asyncio.run(main())
