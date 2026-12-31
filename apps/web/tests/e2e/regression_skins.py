# The looks of the site (skins): an admin picks one in Site and branding; everyone sees it; a bad value falls back. Run through apps/web/tests/e2e/run_all.py.
import os, asyncio
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
def lum(c):
    r, g, b = [int(x) / 255 for x in c]; f = lambda v: v / 12.92 if v <= .03928 else ((v + .055) / 1.055) ** 2.4
    return .2126 * f(r) + .7152 * f(g) + .0722 * f(b)
def ratio(a, b):
    la, lb = lum(a), lum(b); hi, lo = max(la, lb), min(la, lb); return (hi + .05) / (lo + .05)
async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch(); pg = await b.new_page(viewport={'width': 1280, 'height': 860}); errs = []
        pg.on('pageerror', lambda e: errs.append(str(e)))
        async def go(r, ms=1200):
            await pg.evaluate("r => { location.hash = r }", '#' + r); await pg.wait_for_timeout(ms)
        css = lambda sel, prop: pg.evaluate("([s, p]) => getComputedStyle(document.querySelector(s))[p]", [sel, prop])
        rgb = lambda s: [int(x) for x in __import__('re').findall(r'\d+', s)[:3]]
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(2000)
        ok(await pg.evaluate("document.documentElement.dataset.skin") == 'askolar', 'the default look is Supademy')
        names = await pg.evaluate("Object.values(STEM.SKINS).map(s => s.name)")
        brand = await pg.evaluate("getComputedStyle(document.documentElement).getPropertyValue('--brand')")
        ok(len(names) >= 8 and '#2c4674' in brand, 'eight looks are offered, and the main one is the calm blue: ' + ', '.join(names))
        # every look: a readable button, text on paper, and its own colours
        seen = {}
        for k in await pg.evaluate("Object.keys(STEM.SKINS)"):
            await pg.evaluate("k => { document.documentElement.dataset.skin = k }", k); await pg.wait_for_timeout(150)
            bg = rgb(await css('body', 'backgroundColor')); ink = rgb(await css('body', 'color'))
            seen[k] = tuple(bg)
            ok(ratio(bg, ink) >= 7, f'{k}: body text has strong contrast ({ratio(bg, ink):.1f})')
            for theme in ('light', 'dark'):
                await pg.evaluate("t => { document.documentElement.dataset.theme = t }", theme); await pg.wait_for_timeout(100)
                await pg.evaluate("() => { document.querySelector('header.top .btn.y, .btn.y') }")
                y = await pg.evaluate("() => { const e = document.createElement('button'); e.className = 'btn y'; document.body.appendChild(e); const s = getComputedStyle(e); const r = [s.backgroundColor, s.color]; e.remove(); return r; }")
                ok(ratio(rgb(y[0]), rgb(y[1])) >= 4.5, f'{k} ({theme}): the main button text is readable ({ratio(rgb(y[0]), rgb(y[1])):.1f})')
                bd = await pg.evaluate("() => { const e = document.createElement('button'); e.className = 'btn'; document.body.appendChild(e); const s = getComputedStyle(e); const r = [s.backgroundColor, s.color]; e.remove(); return r; }")
                ok(ratio(rgb(bd[0]), rgb(bd[1])) >= 4.5, f'{k} ({theme}): the normal button text is readable ({ratio(rgb(bd[0]), rgb(bd[1])):.1f})')
            await pg.evaluate("() => { document.documentElement.dataset.theme = 'light' }")
        ok(len(set(seen.values())) == len(seen), 'every look has its own paper colour')
        # the admin chooses
        await go('login', 800); await pg.fill('input[name=u]', 'elizabeth'); await pg.fill('input[name=p]', 'admin123'); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(2500)
        await go('my/admin/brand', 1500)
        ok(await pg.locator('.skinopt').count() >= 4, 'Site and branding shows the looks')
        await pg.click('.skinopt[data-skin=lake]'); await pg.wait_for_timeout(300)
        ok(await pg.evaluate("document.documentElement.dataset.skin") == 'lake', 'choosing one previews it at once')
        await pg.click('form.brandform button.y'); await pg.wait_for_timeout(1000)
        ok((await pg.evaluate("STEM.store.getBrand().then(b => b.skin)")) == 'lake', 'saving keeps it in the branding')
        await pg.reload(); await pg.wait_for_timeout(2000)
        ok(await pg.evaluate("document.documentElement.dataset.skin") == 'lake', 'it is still there after a reload')
        await pg.evaluate("STEM.store.signOut()"); await pg.wait_for_timeout(600); await go('home', 800)
        ok(await pg.evaluate("document.documentElement.dataset.skin") == 'lake', 'a visitor sees the chosen look')
        await pg.set_viewport_size({'width': 380, 'height': 800}); await go('books', 900)
        ok(await pg.evaluate("document.documentElement.scrollWidth <= window.innerWidth + 1"), 'it fits a 380 px phone in the new look')
        # a person's own look lies over the site's, on this device only
        await pg.set_viewport_size({'width': 1280, 'height': 860}); await go('look', 900)
        ok(await pg.locator('.lkskins button').count() >= 9, 'anybody can choose a look, also without an account')
        await pg.click('.lkskins [data-v=violet]'); ok(await pg.evaluate("document.documentElement.dataset.skin") == 'violet', 'their choice shows at once')
        await pg.click('[data-set=color] [data-v="#b3380a"]'); await pg.click('[data-set=size] [data-v=large]'); await pg.click('[data-set=corners] [data-v=round]'); await pg.check('[data-k=easy]')
        now = await pg.evaluate("(() => { const d = document.documentElement; return [d.dataset.size, d.dataset.corners, d.dataset.easy, d.style.getPropertyValue('--brand')] })()")
        ok(now[:3] == ['large', 'round', '1'] and 'b3380a' in now[3], f'colour, text size, corners and spacing too {now}')
        await pg.reload(); await pg.wait_for_timeout(1500)
        ok(await pg.evaluate("document.documentElement.dataset.skin + document.documentElement.dataset.size") == 'violetlarge', 'and they stay after a reload')
        # any colour is made readable: a pale one gets darker by day and stays light by night
        for c in ('#ffe600', '#ffffff', '#000000', '#7fd4ff'):
            t = await pg.evaluate("c => STEM.tones(c)", c); h = lambda x: [int(x[i:i + 2], 16) for i in (1, 3, 5)]
            ok(ratio(h(t['day']), (255, 255, 255)) >= 4.5 and ratio(h(t['night']), (26, 30, 42)) >= 4.5, f'{c} becomes a readable button colour {t["day"]}, {t["night"]}')
        await pg.click('.lkreset'); ok(await pg.evaluate("document.documentElement.dataset.skin") == 'lake', 'going back to normal gives the site\'s look again')
        # a bad saved value falls back to the default
        await pg.evaluate("localStorage.clear(); localStorage.setItem('branaBrand', JSON.stringify({ skin: 'nonsense' }))"); await pg.reload(); await pg.wait_for_timeout(1800)
        ok(await pg.evaluate("document.documentElement.dataset.skin") == 'askolar', 'an unknown look falls back to Supademy')
        ok(not errs, 'no script errors ' + str(errs[:2]))
        await b.close()
    print('FAILED: ' + ', '.join(fails) if fails else 'All look checks passed')
    raise SystemExit(1 if fails else 0)
asyncio.run(main())
