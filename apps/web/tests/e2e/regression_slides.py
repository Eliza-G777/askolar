"""The sliding panels of the public pages, the page for people who teach, and the progress graphs."""
import asyncio, os, sys
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8765/'); fails, errs = [], []
def check(ok, what, got=''):
    print(('ok    ' if ok else 'FAIL  ') + what + ('' if ok else f'   got: {str(got)[:300]}'))
    if not ok: fails.append(what)

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch()
        async def page(w=1280, h=900, **k):
            c = await b.new_context(viewport={'width': w, 'height': h}, **k); g = await c.new_page(); g.on('pageerror', lambda e: errs.append(str(e)[:200]))
            await g.goto(B); await g.wait_for_function('()=>window.STEM&&STEM.current&&STEM.store'); return g
        async def go(g, r, sel):
            await g.goto(B + '#' + r); await g.wait_for_selector(sel, timeout=20000); await g.wait_for_timeout(300)
        async def signed(who, pw, **k):
            g = await page(**k); await g.evaluate('([u, p]) => STEM.store.signIn(u, p)', [who, pw]); await g.reload(); await g.wait_for_function('()=>window.STEM&&STEM.current&&STEM.state.user'); return g
        T = lambda g, s: g.evaluate("s => (document.querySelector(s) || {}).innerText || ''", s)
        now = lambda g: g.evaluate("(document.querySelector('.sls [aria-selected=true]') || {dataset: {}}).dataset.sl")

        async def turning():
            g = await page(); await go(g, 'schools', '.sls [data-sl]'); await g.mouse.move(5, 5); first = await now(g)
            await g.wait_for_function("k => document.querySelector('.sls [aria-selected=true]').dataset.sl !== k", arg=first, timeout=14000); check(True, 'the slides turn by themselves')
            hs = await g.evaluate("[...document.querySelectorAll('.sls .slsb > *')].map(x => x.offsetHeight)"); check(len(set(hs)) == 1, 'every slide has the same height, so the page never jumps', hs)
            await g.click('.sls [data-sl=week]'); await g.mouse.move(5, 5); await g.wait_for_timeout(9500); check(await now(g) == 'week', 'after a press they stay where the person put them', await now(g))
            await g.click('.sls .slweek [data-l=Biology] >> nth=0'); check(await g.locator('.sls .slweek .on').count() == 2, 'a lesson shows when it comes back')
            await g.focus('.sls [data-sl=week]'); await g.keyboard.press('ArrowRight'); check(await now(g) == 'marks' and await g.evaluate("document.activeElement.dataset.sl") == 'marks', 'the arrow keys move between slides')
            check(await g.evaluate("[...document.querySelectorAll('.sls .slsb > *')].every(x => x.classList.contains('on') !== x.inert)"), 'a hidden slide cannot be reached with the keyboard')
            await g.context.close()
        async def still():
            g = await page(reduced_motion='reduce'); await go(g, 'competitions', '.sls [data-sl]'); check(await g.locator('.slstop').count() == 0, 'with reduced motion nothing turns by itself')
            await go(g, 'learn', '.sls [data-sl=class]'); await g.click('.sls [data-sl=class]'); await g.fill('.slcode input', 'x'); await g.click('.slcode button'); check('4 to 8' in await T(g, '.slmsg'), 'a wrong class code says what a code looks like')
            await g.fill('.slcode input', 'tana26'); await g.click('.slcode button'); await g.wait_for_timeout(900); check('TANA26' in await g.evaluate('STEM.at.hash') , 'a class code leads to the class', g.url)
            await go(g, 'tutors/teach', '.frearn'); check(await g.locator('#dyn a[href*="signup-tutor"]').count() >= 1, 'the teaching page leads to an account')
            await g.context.close()
        async def student():
            g = await signed('abebe', 'student123'); await go(g, 'my/academy/grades', '.gplot svg')
            check(await g.locator('.gplot >> nth=0 >> .gd').count() == 4 and 'Average 63%' in await T(g, '.gbox'), 'a student sees every mark over time, with the average', await T(g, '.gbox'))
            check(await g.locator('.gbars li').count() == 3, 'and the average in each subject'); check(await g.locator('.gb').count() >= 2, 'and the labs they finished, week by week', await g.locator('.gb').count())
            await g.focus('.gplot'); await g.keyboard.press('ArrowLeft'); t = await T(g, '.gtip'); check('%' in t and 'Circuits check' in t, 'the arrow keys read out one mark', t)
            await g.click('.gtab summary >> nth=0'); check(await g.locator('.gtab[open] tbody tr').count() == 4, 'the same marks are there as a table')
            await go(g, 'my/home/journey', '.gplot svg'); check(True, 'the graph is on the student\'s own journey too'); await g.context.close()
        async def others():
            g = await signed('teacher', 'teacher123'); await go(g, 'my/academy', '.gbars'); check('Average mark in each exam' in await T(g, '.gbox') and await g.locator('.gbars li').count() == 3, 'a teacher sees how each exam went', await T(g, '.gbox')); await g.context.close()
            g = await signed('demo.liya', 'demo1234', w=360, h=740); await go(g, 'my/academy/grades', '.gnone'); check('two marks' in await T(g, '.gnone') and await g.locator('.gplot').count() == 0, 'without marks nothing is drawn, and the box says when it starts'); check(await g.evaluate('document.documentElement.scrollWidth <= innerWidth'), 'the page fits a phone'); await g.context.close()
        for r in await asyncio.gather(turning(), still(), student(), others(), return_exceptions=True):
            if isinstance(r, Exception): check(False, 'the test ran to its end', r)
        check(not errs, 'no script errors', errs); await b.close()
asyncio.run(main())
print('\nfailed:', len(fails)); sys.exit(1 if fails else 0)
