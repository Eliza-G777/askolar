# Supademy 3.3, part 1: a visible title on every page, one id and date helper, a readable hero button. Run through apps/web/tests/e2e/run_all.py.
import os, asyncio
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
TITLE = """() => { const root = document.querySelector('#dyn'); if (!root) return 'no #dyn';
  const shown = h => !!(h.offsetWidth || h.offsetHeight);
  const t = [...root.querySelectorAll('h1,[role=heading][aria-level="1"]')].filter(shown); return t.length ? t[0].textContent.trim().slice(0, 40) : ''; }"""
ROUTES = {
  'student': ('demo.liya', ['dashboard', 'learn', 'my/academy', 'classes', 'certificates', 'competitions', 'my/tutors', 'schools', 'my/school', 'my/labs', 'exams']),
  'parent': ('demo.tigist', ['my/family', 'my/tutors', 'competitions']),
  'teacher': ('demo.bekele', ['dashboard', 'my/academy/marking', 'my/academy/gradebook', 'classes']),
  'schooladmin': ('demo.almaz', ['my/school', 'my/school/sections', 'my/school/people']),
  'tutor': ('demo.tutor', ['my/tutors', 'my/tutors/profile', 'my/tutors/courses']),
  'team': ('demo.platform', ['my/admin', 'my/admin/tutors', 'my/admin/brand']),
}
async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch(); errs = []
        async def fresh():
            ctx = await b.new_context(viewport={'width': 1280, 'height': 900}); pg = await ctx.new_page(); pg.on('pageerror', lambda e: errs.append(str(e)))
            await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1800); return ctx, pg
        ctx, pg = await fresh()
        # ids and formats
        ids = await pg.evaluate("[STEM.id(), STEM.id(), STEM.id()]")
        ok(len(set(ids)) == 3 and all(len(i) == 36 for i in ids), 'STEM.id makes distinct uuid-shaped ids')
        ok(await pg.evaluate("STEM.fmt.date('2026-12-14')") == '14 Dec 2026', 'dates read 14 Dec 2026 in English')
        ok(await pg.evaluate("STEM.fmt.time('2026-12-14T10:05:00')") in ('10:05', '10:05 AM'), 'times read 10:05')
        ok(await pg.evaluate("STEM.fmt.money(250000)") == '2,500 ETB', 'money reads 2,500 ETB')
        await pg.evaluate("STEM.i18n.set('am')"); await pg.wait_for_timeout(300)
        am = await pg.evaluate("STEM.fmt.date('2026-12-14')")
        sup = await pg.evaluate("Intl.DateTimeFormat.supportedLocalesOf(['am-ET']).length > 0")
        ok(bool(am) and (('Dec' not in am) if sup else am == '14 Dec 2026'), 'in Amharic the date follows the language where the browser knows it: ' + am)
        await pg.evaluate("STEM.i18n.set('en')")
        ok(await pg.evaluate("STEM.ui.fmtDate('2026-12-14')") == '14 Dec 2026', 'ui.fmtDate still gives 14 Dec 2026')
        # the unreadable hero button
        await pg.evaluate("location.hash = '#tutors/courses'"); await pg.wait_for_timeout(2500)
        href = await pg.evaluate("() => { const a = document.querySelector('#dyn a[href^=\"#tutor-course/\"]'); return a ? a.getAttribute('href') : '' }")
        ok(bool(href), 'a tutor course is listed')
        if href:
            await pg.evaluate("h => { location.hash = h }", href); await pg.wait_for_timeout(2500)
            c = await pg.evaluate("""() => { const a = document.querySelector('#dyn .lhhero a.btn.ghost'); if (!a) return null; const cs = getComputedStyle(a); return { bg: cs.backgroundColor, fg: cs.color }; }""")
            alpha = lambda col: float(col.split(',')[3].strip(' )')) if col.startswith('rgba') else 1.0
            ok(bool(c) and c['fg'] == 'rgb(255, 255, 255)' and alpha(c['bg']) < 0.5, f"'Create a free account' on the dark hero is white text on a see-through button, not on cream ({c})")
        await ctx.close()
        # a visible title on every page, for every kind of person
        for who, (user, routes) in ROUTES.items():
            ctx, pg = await fresh()
            await pg.goto(B + '#login'); await pg.wait_for_timeout(1200)
            await pg.fill('form.login [name=u]', user); await pg.fill('form.login [name=p]', 'demo1234'); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(2800)
            miss = []
            for r in routes:
                await pg.evaluate("r => { location.hash = '#' + r }", r); await pg.wait_for_timeout(1300)
                t = await pg.evaluate(TITLE)
                if not t: miss.append(r)
            ok(not miss, f'{who}: every page has a visible title' + (' (missing: ' + ', '.join(miss) + ')' if miss else f' ({len(routes)} checked)'))
            await ctx.close()
        ok(not errs, 'no script errors ' + str(errs[:2]))
        await b.close()
    print('FAILED: ' + ', '.join(fails) if fails else 'All foundation checks passed')
    raise SystemExit(1 if fails else 0)
asyncio.run(main())
