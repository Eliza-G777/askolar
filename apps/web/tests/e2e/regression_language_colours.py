# Colours by language: each language shows its own band and accents, buttons keep the brand colour, only the admin can turn them on or off,
# and a school's or a person's own colours come first. Run through apps/web/tests/e2e/run_all.py.
import os, re, asyncio
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
def lum(c):
    f = lambda v: v / 12.92 if v <= .03928 else ((v + .055) / 1.055) ** 2.4
    return .2126 * f(c[0]) + .7152 * f(c[1]) + .0722 * f(c[2])
def ratio(a, b):
    x, y = lum(a), lum(b); return (max(x, y) + .05) / (min(x, y) + .05)
async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch(); pg = await b.new_page(viewport={'width': 1280, 'height': 860}); errs = []
        pg.on('pageerror', lambda e: errs.append(str(e)))
        ready = lambda: pg.wait_for_function("window.STEM && STEM.look && STEM.i18n && STEM.i18n.set && document.querySelector('header.top a.brand')")
        # numbers from 0 to 1, whichever way the browser writes a colour
        rgb = lambda s: [float(x) for x in re.findall(r'[\d.]+', s)[:3]] if s.startswith('color(') else [float(x) / 255 for x in re.findall(r'[\d.]+', s)[:3]]
        band = lambda: pg.evaluate("getComputedStyle(document.querySelector('header.top'), '::after').backgroundImage")
        async def tone(v):
            return rgb(await pg.evaluate("v => { const e = document.createElement('i'); e.style.color = `var(${v})`; document.body.appendChild(e); const c = getComputedStyle(e).color; e.remove(); return c }", v))
        async def lang(l):
            await pg.evaluate("l => STEM.i18n.set(l)", l); await pg.wait_for_timeout(250)
        async def signin(u, w):
            await pg.evaluate("([u, w]) => STEM.store.signIn(u, w)", [u, w]); await pg.reload(); await ready(); await pg.wait_for_timeout(900)
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await ready()
        ok(await band() == 'none', 'English keeps the plain midnight blue look')
        base = await tone('--brand'); seen = set()
        want = {'am': ['rgb(47, 138, 87)', 'rgb(237, 194, 60)', 'rgb(204, 66, 54)'], 'om': ['rgb(23, 23, 27)', 'rgb(200, 36, 47)', 'rgb(255, 255, 255)'], 'sw': ['rgb(200, 36, 47)', 'rgb(23, 23, 27)', 'rgb(29, 138, 74)', 'rgb(233, 181, 48)']}
        for l, cs in want.items():
            await lang(l); g = await band(); seen.add(g)
            ok(all(c in g for c in cs), f'{l}: its own colours stand under the top bar')
            ok(await tone('--brand') == base, f'{l}: buttons keep the brand colour')
            for t in ('light', 'dark'):
                await pg.evaluate("t => { document.documentElement.dataset.theme = t }", t)
                r = ratio(await tone('--tint'), await tone('--bg')); ok(r >= 4.5, f'{l} ({t}): the accent is readable on the page ({r:.1f})')
            await pg.evaluate("() => { document.documentElement.dataset.theme = 'light' }")
        ok(len(seen) == 3, 'the three bands differ')
        await pg.reload(); await ready(); ok('repeating' in await band(), 'Swahili: still there after a reload')
        await lang('en'); ok(await band() == 'none', 'back in English the band is gone')
        # a person cannot choose it; their own look comes first
        await lang('am'); await pg.evaluate("location.hash = '#look'"); await pg.wait_for_selector('.lkskins button')
        ok(await pg.locator('[name=tongue]').count() == 0, 'a visitor has no switch for it')
        await pg.evaluate("STEM.look.set({ skin: 'lake' })"); ok('rgb(47, 138, 87)' not in await band(), 'another look brings its own colours')
        await pg.evaluate("STEM.look.set({ skin: '', color: '#7a4523' })"); ok(await band() == 'none', 'so does a colour of one’s own')
        await pg.evaluate("STEM.look.clear()"); ok('rgb(47, 138, 87)' in await band(), 'and without them the language’s colours are back')
        # the admin
        await lang('en'); await signin('elizabeth', 'admin123'); await pg.evaluate("location.hash = '#my/admin/brand'"); await pg.wait_for_selector('[name=tongue]')
        ok(await pg.locator('[name=tongue]:checked').count() == 3, 'Site and branding: a switch for each language, all on')
        await pg.uncheck('[name=tongue][value=om]'); await pg.click('form.brandform .btn.y'); await pg.wait_for_function("STEM.brand.get().tongues.length === 2")
        ok(await pg.evaluate("STEM.store.getBrand().then(b => b.tongues.join())") == 'am,sw', 'it is saved with the branding')
        await lang('om'); ok(await band() == 'none', 'the one turned off is plain')
        await lang('am'); ok('rgb(47, 138, 87)' in await band(), 'the others stay')
        # an older saved branding (another blue, no choice about languages) keeps its colour and gets the bands
        await pg.evaluate("STEM.brand.apply({ name: 'Supademy', color: '#132f7c' })"); ok('rgb(47, 138, 87)' in await band(), 'a brand colour of the admin’s own does not hide them')
        await pg.set_viewport_size({'width': 360, 'height': 740}); await lang('om'); ok(await pg.evaluate("document.documentElement.scrollWidth <= innerWidth + 1"), 'it fits a small phone')
        ok(not errs, 'no errors: ' + '; '.join(errs)[:200]); await b.close()
    print('fails', len(fails)); raise SystemExit(1 if fails else 0)
asyncio.run(main())
