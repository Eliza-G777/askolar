# Supademy 3.3, part 4: screen fixes found in the review (challenge card padding, readable avatars, one school badge, calendar rows, settings text).
# Run through apps/web/tests/e2e/run_all.py.
import os, asyncio
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch(); errs = []
        async def login(user, w=1280):
            ctx = await b.new_context(viewport={'width': w, 'height': 900}); pg = await ctx.new_page(); pg.on('pageerror', lambda e: errs.append(str(e)))
            await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)
            await pg.goto(B + '#login'); await pg.wait_for_timeout(1000)
            await pg.fill('form.login [name=u]', user); await pg.fill('form.login [name=p]', 'demo1234'); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(2600)
            return ctx, pg
        # a student: the challenge card keeps its padding, avatars are readable
        ctx, pg = await login('demo.liya')
        await pg.evaluate("location.hash = '#my/challenges'"); await pg.wait_for_timeout(2200)
        pad = await pg.evaluate("(() => { const e = document.querySelector('.cdhero'); if (!e) return null; const c = getComputedStyle(e); return [parseFloat(c.paddingLeft), parseFloat(c.paddingRight)]; })()")
        ok(pad and pad[0] >= 20 and pad[1] >= 20, f'the "Ready for the next one" card has side padding {pad}')
        st = await pg.evaluate("(() => { const e = document.querySelector('.cdstats'); if (!e) return null; const card = e.closest('.cdhero').getBoundingClientRect(), r = e.getBoundingClientRect(); return card.right - r.right; })()")
        ok(st is not None and st >= 16, f'the stat tiles stay inside the card (gap {st})')
        lum = await pg.evaluate("""(() => { const e = document.querySelector('.board .avatar'); if (!e) return null;
          const col = s => { const m = s.match(/[\\d.]+/g).map(Number).slice(0, 3); return s.startsWith('color(') ? m.map(v => v * 255) : m; };
          const L = ([r, g, b]) => { const f = v => { v /= 255; return v <= .03928 ? v / 12.92 : Math.pow((v + .055) / 1.055, 2.4); }; return .2126 * f(r) + .7152 * f(g) + .0722 * f(b); };
          const c = getComputedStyle(e); const fg = L(col(c.color)); const bgm = c.backgroundImage === 'none' ? c.backgroundColor : null;
          return { bgImage: c.backgroundImage.slice(0, 30), fg, bg: bgm ? L(col(bgm)) : null }; })()""")
        if lum and lum['bg'] is not None:
            a, b2 = sorted([lum['fg'], lum['bg']], reverse=True); ratio = (a + .05) / (b2 + .05)
            ok(ratio >= 3.0, f'leaderboard initials are readable (contrast {ratio:.1f}:1)')
        else:
            ok(bool(lum) and 'gradient' not in (lum.get('bgImage') or ''), f'the leaderboard avatar is not the green-gold gradient ({lum})')
        # settings: the theme label and its hint are on separate lines
        await pg.evaluate("location.hash = '#my/home/settings'"); await pg.wait_for_timeout(2000)
        sep = await pg.evaluate("(() => { const r = document.querySelector('.setrow'); if (!r) return null; const b = r.querySelector('b'), s = r.querySelector('small'); return s.getBoundingClientRect().top >= b.getBoundingClientRect().bottom - 1; })()")
        ok(sep is True, 'settings: a label and its hint sit on two lines')
        # the school badge shows outside the school product, not inside it
        chip = await pg.evaluate("(() => { const e = document.querySelector('#acctBtn .schip'); return e ? e.offsetParent !== null : false; })()")
        ok(chip, 'outside the school product the school badge is shown')
        rad = await pg.evaluate("(() => { const e = document.querySelector('#acctBtn .schipl, #acctBtn .schip img'); return e ? getComputedStyle(e).borderRadius : ''; })()")
        ok(rad and '50%' not in rad, f'the school badge is a rounded square, not a second round avatar ({rad})')
        await ctx.close()
        # a teacher inside the school product: one school name, calendar rows wrap
        ctx, pg = await login('demo.bekele')
        await pg.evaluate("location.hash = '#my/school'"); await pg.wait_for_timeout(2400)
        ok(await pg.evaluate("document.body.dataset.app") == 'school', 'the page knows it is inside the school product')
        chip = await pg.evaluate("(() => { const e = document.querySelector('#acctBtn .schip'); return e ? e.offsetParent !== null : false; })()")
        ok(not chip, 'inside the school product the school name is not repeated as a badge')
        title = await pg.evaluate("(() => { const e = document.querySelector('.evlist .rtext b'); return e ? e.getBoundingClientRect().width : null; })()")
        ok(title is not None and title >= 120, f'a calendar title keeps a readable width ({title}px)')
        await pg.evaluate("location.hash = '#privacy'"); await pg.wait_for_timeout(1500)
        ok(await pg.evaluate("document.body.dataset.app") is None, 'on a plain page (privacy) it is cleared again')
        await ctx.close()
        # a phone: the panel link does not wrap
        ctx, pg = await login('demo.liya', 380)
        await pg.evaluate("location.hash = '#my/challenges'"); await pg.wait_for_timeout(2200)
        h = await pg.evaluate("(() => { const a = [...document.querySelectorAll('.dash .panel>header a')]; return a.length ? Math.max(...a.map(x => x.getBoundingClientRect().height)) : null; })()")
        ok(h is not None and h < 26, f'"All →" stays on one line on a phone ({h}px high)')
        sw = await pg.evaluate("document.documentElement.scrollWidth <= innerWidth + 1")
        ok(sw, 'no sideways scrolling at 380 px')
        await ctx.close()
        ok(not errs, f'no script errors {errs[:2]}')
        await b.close()
    print('All part 4 checks passed' if not fails else f'{len(fails)} FAILED')
    raise SystemExit(1 if fails else 0)
asyncio.run(main())
