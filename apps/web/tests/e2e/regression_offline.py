# Earlier phase test, kept as a regression check for Supademy. Run through apps/web/tests/e2e/run_all.py.
import os
B=os.environ.get('BRANA_URL','http://localhost:8770/')
import asyncio, time
from playwright.async_api import async_playwright
from localonly import local_only
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch()
        ctx=await b.new_context(viewport={'width':1320,'height':920}); pg=await ctx.new_page(); errs=[]
        pg.on('pageerror',lambda e:errs.append('PAGEERR '+str(e)[:200]))
        await pg.goto(B); await pg.wait_for_timeout(4000)
        await pg.evaluate("navigator.serviceWorker.ready.then(()=>1)")
        # visit each subject once
        for h in ['chemistry','physics','biology','mathematics']:
            await pg.goto(B+'#'+h); await pg.wait_for_timeout(1200)
        await ctx.set_offline(True)
        for h in ['home','physics','chemistry','biology']:
            t=time.time(); await pg.goto(B+'#'+h); await pg.wait_for_timeout(1500)
            print('OFFLINE', h, 'nav:', (await pg.locator('#nav').inner_text()).replace('\n',' '), '| canvases:', await pg.locator('canvas').count(), '| offbar:', await pg.locator('#offbar').count(), f'| {time.time()-t:.1f}s')
        # a page with its own address (built site only): without internet the same page of the app stands in for it
        if '"/labs/ohms-law/"' in await pg.evaluate("caches.keys().then(async ks => { for (const k of ks) { const r = await (await caches.open(k)).match('/index.html'); if (r) return fetch('/sw.js').then(x => x.text()).catch(() => ''); } return ''; })") or os.path.isdir(os.path.join(os.path.dirname(__file__), '..', '..', 'dist', 'labs')):
            for path, hash_ in [('labs/ohms-law/', '#ohms-law'), ('tutors/', '#tutors')]:
                await pg.goto(B + path); await pg.wait_for_function('h => window.STEM && STEM.current && "#" + STEM.current.r === h', arg=hash_, timeout=15000); print('ok    offline,', path, 'opens', hash_)
        print(errs[:5]); await b.close()
asyncio.run(main())
