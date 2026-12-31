# The human body lab (Explore and Dissect): the old "Human body explorer" address, the vital signs, the notebook picture, the fit on a phone,
# and the 3D body itself (drawn without a graphics chip here, so small). Demo mode. Run through apps/web/tests/e2e/run_all.py.
import os, asyncio
from playwright.async_api import async_playwright
from localonly import local_only
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
L = '#dissection-lab '
NUM = "k => parseFloat(document.querySelector('#dissection-lab .v-' + k).textContent)"


async def main():
    fails = []

    def check(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c:
            fails.append(m)

    async with async_playwright() as p:
        errs = []

        async def new(br, w=1280, h=900, phone=False, before=None):
            cx = await br.new_context(viewport={'width': w, 'height': h}, has_touch=phone, is_mobile=phone)
            pg = await cx.new_page()
            await local_only(pg, B)
            pg.on('pageerror', lambda e: errs.append(str(e)))
            if before:
                await pg.add_init_script(before)
            return pg

        async def soon(pg, what, arg=None, secs=15):
            try:
                await pg.wait_for_function(what, arg=arg, timeout=secs * 1000)
                return True
            except Exception:
                return False

        async def start(pg, name='dissection-lab'):
            await pg.goto(B + '#' + name)
            return await soon(pg, "() => { const b = document.querySelector('#dissection-lab .v-bp'); return !!b && /\\d/.test(b.textContent) }", secs=40)

        br = await p.chromium.launch()
        # ---------- the old address opens the merged lab ----------
        pg = await new(br)
        check(await start(pg, 'body-explorer'), 'the old Human body explorer link opens the merged lab')
        check((await pg.evaluate('location.hash')) == '#dissection-lab', 'and the address shows its new name')
        old = await pg.evaluate("STEM.state.labs.filter(l => l.id === 'body-explorer').map(l => [l.title, l.published])")
        check(old == [['The human body: explore and dissect', False]], f'work saved under the old name still has a title ({old})')
        check(await pg.evaluate("!STEM.ui.labsOf('biology', true).some(l => l.id === 'body-explorer')"), 'and the old lab is in no list')

        # ---------- the vital signs answer to what the body does ----------
        async def now():
            return {k: await pg.evaluate(NUM, k) for k in ('bp', 'o2', 'co2', 'co', 'air', 'temp', 'sugar')}
        rest = await now()
        check(105 <= rest['bp'] <= 130 and rest['o2'] >= 95 and 36 <= rest['co2'] <= 44 and 80 <= rest['sugar'] <= 100, f'a healthy body at rest ({rest})')
        await pg.click(L + '.run')
        hard = await soon(pg, "a => { const v = k => parseFloat(document.querySelector('#dissection-lab .v-' + k).textContent); return v('bp') > a.bp + 25 && v('co') > a.co * 1.8 && v('air') > a.air * 3 }", rest)
        check(hard and await pg.evaluate(NUM, 'o2') >= 94, f'exercise: pressure, blood and air go up, blood oxygen holds ({await now()})')
        await pg.click(L + '.eat')
        check(await soon(pg, "a => parseFloat(document.querySelector('#dissection-lab .v-sugar').textContent) > a + 15", rest['sugar'], 40), 'a meal raises the blood sugar')
        await pg.click(L + '[data-m=sugar]')
        check('nsulin' in await pg.inner_text(L + '.vwhy'), 'a number explains itself')
        await pg.click(L + '.place [data-p]:last-child')
        check(await soon(pg, "() => parseFloat(document.querySelector('#dissection-lab .v-o2').textContent) < 90", secs=25), f'less oxygen on Ras Dashen ({await now()})')
        check(await pg.locator(L + '[data-m=o2] i').is_visible(), 'and the low number is marked')

        # ---------- the picture for the lab report has the body on it ----------
        colours = await pg.evaluate("() => { const c = [...document.querySelectorAll('#dissection-lab canvas')].find(c => c.__snap).__snap(), d = c.getContext('2d').getImageData(0, 0, c.width, c.height).data, s = new Set(); for (let i = 0; i < d.length; i += 400) s.add((d[i] >> 4) + ',' + (d[i + 1] >> 4) + ',' + (d[i + 2] >> 4)); return s.size }")
        check(colours > 40, f'the report picture shows the body ({colours} colours)')
        await pg.context.close()

        # ---------- in Amharic, and on a phone ----------
        pg = await new(br, 380, 800, True)
        check(await start(pg), 'the lab opens on a phone')
        for v in (0, 1):
            await pg.click(L + f'.kviews [data-v="{v}"]')
            await pg.wait_for_timeout(300)
            over = await pg.evaluate('document.documentElement.scrollWidth - innerWidth')
            small = await pg.evaluate("() => [...document.querySelectorAll('#dissection-lab .klab button')].filter(b => b.offsetParent && b.getBoundingClientRect().height < 40).map(b => b.innerText || b.className).slice(0, 5)")
            check(over <= 0, f'view {v} fits a phone ({over}px over)')
            check(not small, f'view {v}: every button is big enough for a finger ({small})')
        await pg.evaluate("STEM.i18n.set('am')")
        await pg.click(L + '.kviews [data-v="0"]')
        check(await soon(pg, "() => /የደም ግፊት/.test(document.querySelector('#dissection-lab .vitals').innerText)"), 'the vital signs are in Amharic')
        await pg.context.close()

        # ---------- on a laptop: the whole picture is in the window, and a lab in the middle of the list opens at the top ----------
        pg = await new(br, 1366, 700)
        await start(pg); await pg.wait_for_timeout(1600)
        r = await pg.evaluate("() => { const f = document.querySelector('#dissection-lab .kfigwrap .fig').getBoundingClientRect(); return [Math.round(f.top), Math.round(f.bottom), innerHeight]; }")
        check(r[0] > 60 and r[1] <= r[2] and r[1] - r[0] >= 320, f'the whole body fits in a laptop window {r}')
        await pg.goto(B + '#home'); await pg.goto(B + '#optics-bench'); await soon(pg, "() => !!document.querySelector('#optics-bench canvas')", secs=40); await pg.wait_for_timeout(2500)
        top = await pg.evaluate("() => Math.round(document.getElementById('optics-bench').getBoundingClientRect().top)"); check(60 <= top <= 110, f'a lab in the middle of the page opens at the top ({top} px)')
        await br.close()

        # ---------- the 3D body (software drawing, so at a third of the size) ----------
        br = await p.chromium.launch(args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
        pg = await new(br, 800, 700, before='window.SOFT3D = .3')
        await start(pg)
        built = await soon(pg, "() => (document.querySelector('#dissection-lab canvas.solid') || { dataset: {} }).dataset.ready === '100'", secs=90)
        check(built, 'the 3D body is built')
        if built:
            check(await pg.locator(L + '.bview').first.is_visible(), 'the 3D body can be turned: Front, Side and Behind')
            seen = await pg.evaluate("() => { const c = [...document.querySelectorAll('#dissection-lab canvas')].find(c => c.__snap).__snap(), d = c.getContext('2d').getImageData(0, 0, c.width, c.height).data; let red = 0; for (let i = 0; i < d.length; i += 40) if (d[i] > 110 && d[i] > d[i + 1] * 1.6 && d[i] > d[i + 2] * 1.6) red++; return red }")
            check(seen > 50, f'and its organs are drawn ({seen} red points)')
            RED = "() => { const c = [...document.querySelectorAll('#dissection-lab canvas')].find(c => c.__snap).__snap(), d = c.getContext('2d').getImageData(0, 0, c.width, c.height).data; let red = 0; for (let i = 0; i < d.length; i += 40) if (d[i] > 110 && d[i] > d[i + 1] * 1.6 && d[i] > d[i + 2] * 1.6) red++; return red; }"
            check((await pg.locator(L + '.bview button').first.inner_text()) == '3D', 'the first view is from a corner above, and a button brings it back')
            await pg.evaluate("document.querySelector('#dissection-lab .orgs [data-o=heart]').click()")
            check(await soon(pg, "was => (" + RED + ")() > was * 1.5", seen, 40), 'tapping the heart flies in to it')
            await pg.evaluate("document.querySelector('#dissection-lab .in').click()"); check(await soon(pg, "() => /Heart/.test(document.querySelector('#dissection-lab .zoomtrail').innerText)"), 'and Look inside goes on into it')
        await br.close()
        check(not errs, 'no page errors: ' + '; '.join(errs[:3]))
    print(f'{len(fails)} problem(s)')
    raise SystemExit(1 if fails else 0)

asyncio.run(main())
