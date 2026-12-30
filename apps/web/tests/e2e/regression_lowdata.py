"""Low-data mode in demo mode: it follows the phone's data saver, it can be chosen on the settings page and in the menu,
a lecture's recording waits for a tap, self-refreshing screens refresh less often, and the offline list leaves out
what nobody needs saved in advance. Run through apps/web/tests/e2e/run_all.py, or set BRANA_URL and run this file."""
import asyncio, os
from playwright.async_api import async_playwright
from localonly import local_only

B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
FAILS = []
def ok(cond, msg):
    print(('ok   ' if cond else 'FAIL ') + msg)
    if not cond: FAILS.append(msg)

SAVER = "Object.defineProperty(Navigator.prototype, 'connection', {configurable: true, get: () => ({saveData: true, effectiveType: '4g'})})"

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch()

        async def visit(saver=False):
            ctx = await b.new_context(viewport={'width': 380, 'height': 760})
            pg = await ctx.new_page()
            await local_only(pg, B)
            errs = []
            pg.on('pageerror', lambda e: errs.append(str(e)))
            await ctx.route('**/*youtube*/**', lambda r: r.fulfill(status=200, content_type='text/html', body='<p>player</p>'))
            if saver: await pg.add_init_script(SAVER)
            await pg.goto(B); await pg.wait_for_timeout(1500)
            return ctx, pg, errs

        ctx, pg, errs = await visit()
        ok(await pg.evaluate("STEM.lowData.setting()") == 'auto' and not await pg.evaluate("STEM.lowData.on()"), 'a normal phone: automatic, and off')
        await pg.evaluate("STEM.lowData.set('on')")
        ok(await pg.evaluate("STEM.lowData.on() && document.documentElement.classList.contains('lowdata')"), 'switched on by hand')
        ok(await pg.evaluate("STEM.lowData.every(1000)") == 3000, 'timers run three times less often')
        ok(await pg.evaluate("[1,2,3,4,5,6].map(() => STEM.lowData.due('t'))") == [False, False, True, False, False, True], 'a timer with its own pace runs every third time')
        ok(await pg.evaluate("[STEM.lowData.skip('https://x.example/a.png'), STEM.lowData.skip('assets/a.png'), STEM.lowData.skip('data:image/png;base64,AA')]") == [True, False, False],
           'only pictures from other addresses are held back')
        await pg.reload(); await pg.wait_for_timeout(1500)
        ok(await pg.evaluate("STEM.lowData.setting() === 'on'"), 'the choice is kept after a reload')
        await pg.evaluate("STEM.lowData.set('auto')")
        ok(not errs, f'no page errors: {errs[:3]}')
        await ctx.close()

        ctx, pg, errs = await visit(saver=True)
        ok(await pg.evaluate("STEM.lowData.on()"), "it follows the phone's data saver")
        await pg.click('.menubtn'); await pg.wait_for_timeout(500); await pg.click('.drawer .dmore summary')
        ok(await pg.get_attribute('.drawer [data-setdata="auto"]', 'aria-pressed') == 'true', 'the menu shows the choice, to visitors too')
        await pg.click('.drawer [data-setdata="off"]'); await pg.wait_for_timeout(200)
        ok(not await pg.evaluate("STEM.lowData.on()") and await pg.get_attribute('.drawer [data-setdata="off"]', 'aria-pressed') == 'true', 'Off in the menu beats the data saver')
        await pg.evaluate("STEM.lowData.set('auto')"); await pg.evaluate("STEM.closeMenu()")
        ok(not errs, f'no page errors: {errs[:3]}')
        await ctx.close()

        ctx, pg, errs = await visit(saver=True)
        await pg.evaluate("STEM.store.signIn('abebe', 'student123')"); await pg.wait_for_timeout(800)
        await pg.goto(B + '#my/home/settings'); await pg.wait_for_timeout(900)
        ok(await pg.locator('main [data-setdata]').count() == 3, 'the settings page offers Auto, On and Off')
        # give one released lecture a recording, the way a teacher would
        where = await pg.evaluate("""async () => {
          const real = STEM.store.getCourse.bind(STEM.store);
          for (const c of await STEM.store.listCourses()) {
            const d = await real(c.id), o = d.outline.find(x => x.open && d.lessons.some(l => l.id === x.id));
            if (!o) continue;
            STEM.store.getCourse = async id => { const r = await real(id); r.lessons.forEach(l => { if (l.id === o.id) l.video_url = 'https://www.youtube.com/watch?v=abc123DEF45'; }); return r; };
            return 'lesson-' + c.id + '-' + o.id;
          }
          return ''; }""")
        ok(bool(where), 'a released lecture is found')
        await pg.evaluate(f"location.hash = '{where}'"); await pg.wait_for_timeout(1500)
        pane = '.lhpane[data-k="video"]'
        ok(await pg.locator(pane + ' iframe').count() == 0 and await pg.locator(pane + ' .ld-hold').count() == 1, 'the recording waits for a tap')
        await pg.click('.lhstabs button[data-k="video"]'); await pg.click(pane + ' .ld-hold'); await pg.wait_for_timeout(500)
        src = await pg.get_attribute(pane + ' iframe', 'src') if await pg.locator(pane + ' iframe').count() else ''
        ok('youtube' in (src or '') and 'abc123DEF45' in src and await pg.locator(pane + ' .ld-hold').count() == 0, f'a tap puts the player there ({src})')
        for lang in ('am', 'om'):
            await pg.evaluate(f"STEM.i18n.load && STEM.i18n.load('{lang}')")   # the built site fetches each language on its own
            await pg.wait_for_timeout(600)
            ok(await pg.evaluate(f"['Save data', 'Play video', 'Show picture'].every(k => !!STEM.i18n.dicts.{lang}[k])"), f'the new labels are translated ({lang})')
        ok(not errs, f'no page errors: {errs[:3]}')
        await ctx.close()

        sw = await (await (await b.new_context()).request.get(B + 'sw.js')).text()
        files = sw.split('const FILES = ', 1)[1].split(';', 1)[0]
        ok('icon-512' not in files and 'assets/share/' not in files and 'icon-192' in files, 'the offline list leaves out the large install icons and the link-preview pictures')
        ok('saveData' in sw and '/assets/js/sims/' in sw, 'on data saver the labs are not downloaded in advance')

        await b.close()
    if FAILS: raise SystemExit(f'{len(FAILS)} LOW-DATA CHECK(S) FAILED')
    print('ALL LOW-DATA CHECKS PASSED')

asyncio.run(main())
