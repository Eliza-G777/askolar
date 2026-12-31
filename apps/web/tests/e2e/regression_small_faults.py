"""Faults found by opening every page as every kind of person (27 December 2026), so that they stay fixed:
the exam editor keeps the tick on the right answer and a question its id; #learn opens for parents and tutors; coloured words can be read;
and a wide table on a phone scrolls inside its own frame. Run through apps/web/tests/e2e/run_all.py."""
import asyncio, os
from playwright.async_api import async_playwright
from localonly import local_only
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
fails = []
def check(c, m, extra=''):
    print(('ok   ' if c else 'FAIL ') + m + (f'  {extra}' if extra and not c else ''))
    if not c: fails.append(m)
# the contrast of the first visible element that matches, on the nearest plain colour behind it (the browser itself turns any colour into numbers)
RATIO = """s => { const k = document.createElement('canvas').getContext('2d', { willReadFrequently: true }), px = v => { k.clearRect(0, 0, 1, 1); k.fillStyle = v; k.fillRect(0, 0, 1, 1); return k.getImageData(0, 0, 1, 1).data; };
  const lum = d => [.2126, .7152, .0722].reduce((t, w, i) => { const x = d[i] / 255; return t + w * (x <= .03928 ? x / 12.92 : ((x + .055) / 1.055) ** 2.4); }, 0);
  const e = [...document.querySelectorAll(s)].find(e => e.getClientRects().length && e.innerText.trim()); if (!e) return 'nothing matches ' + s; let b = e; while (b && px(getComputedStyle(b).backgroundColor)[3] < 250) b = b.parentElement;
  const x = lum(px(getComputedStyle(e).color)), y = lum(px(b ? getComputedStyle(b).backgroundColor : '#fff')); return (Math.max(x, y) + .05) / (Math.min(x, y) + .05); }"""

async def main():
    errs = []
    async with async_playwright() as p:
        b = await p.chromium.launch()
        async def page(theme='light', w=1280, h=860):
            cx = await b.new_context(viewport={'width': w, 'height': h}, service_workers='block', reduced_motion='reduce'); await local_only(cx, B)
            await cx.add_init_script(f"try {{ localStorage.setItem('dscTheme', '{theme}') }} catch (e) {{}}")
            g = await cx.new_page(); g.set_default_timeout(15000); g.on('pageerror', lambda e: errs.append(str(e)))
            await g.goto(B); await g.wait_for_function('window.STEM && STEM.store && STEM.state && STEM.state.labs && !!STEM.renderNav'); return g
        async def sign(g, who): await g.wait_for_function("n => (localStorage.dscDemoDB_v8 || '').includes(n)", arg=who); await g.evaluate("n => { location.hash = 'help'; return STEM.store.signIn(n, 'demo1234') }", who); await g.wait_for_function('n => STEM.state.user && STEM.state.user.username === n', arg=who)
        async def go(g, h, sel): await g.evaluate('h => { location.hash = h }', h); await g.wait_for_selector(sel)

        g = await page(); await sign(g, 'demo.bekele'); await go(g, 'edit-new', '#dyn .oo')
        await g.fill('#dyn [name=title]', 'Which letter?'); await g.locator('#dyn .ao').first.click()
        q = "[...document.querySelectorAll('#dyn .oo')].map((o, i) => [o.value, document.querySelectorAll('#dyn li input[type=radio]')[i].checked])"
        n = await g.locator('#dyn .oo').count()
        for i in range(n): await g.locator('#dyn .oo').nth(i).fill('ABCDEF'[i])
        await g.locator('#dyn li input[type=radio]').nth(n - 1).check(); await g.locator('#dyn .ro').first.click()
        left = await g.evaluate(q); check([v for v, on in left if on] == ['ABCDEF'[n - 1]], 'taking an option out keeps the tick on the right answer', str(left))
        ids = await g.evaluate("""async () => { const s = STEM.store, Q = (question, id) => ({ ...(id ? { id } : {}), question, options: ['1', '2'], answer: 0, points: 1 });
          const exam = await s.saveExam({ title: 'Ids', subject_id: 'physics', grade: '', description: '', time_limit: 5, pass_mark: 50, max_attempts: 1, published: false }, [Q('A?'), Q('B?')]);
          const was = (await s.getExamForEdit(exam)).questions; await s.saveExam({ ...(await s.getExamForEdit(exam)).exam }, [Q('B again?', was[1].id), Q('C?')]); const now = (await s.getExamForEdit(exam)).questions;
          const copy = await s.saveExam({ ...(await s.getExamForEdit(exam)).exam, id: null }, now), its = (await s.getExamForEdit(copy)).questions; return [now[0].id === was[1].id, now[1].id !== was[0].id, its.every(x => !now.some(y => y.id === x.id)), (await s.getExamForEdit(exam)).questions.length]; }""")
        check(ids == [True, True, True, 2], 'an edited question keeps its id, and a copy has its own', str(ids))

        for who in ('demo.tigist', 'demo.tutor'):
            await sign(g, who); await go(g, 'learn', '#dyn h1, #dyn h2'); await g.wait_for_timeout(400); t = await g.inner_text('#dyn')
            check('Not available' not in t and 'Learn' in t, f'{who}: Learn opens', t[:80])
        await sign(g, 'demo.liya'); await go(g, 'learn', '.ccard'); check(True, 'a student still gets the list of courses'); await g.context.close()

        async def colours(theme):   # the two themes at the same time: each lab takes a moment to start
            g = await page(theme); await sign(g, 'demo.liya')
            course = await g.evaluate("STEM.store.listCourses().then(l => l.filter(c => c.subject_id === 'physics').map(c => c.id))")
            jobs = [('coding', '.subhero a.btn.y'), ('ohms-law', '#ohms-law .askBtn'), ('ph-scale', '#ph-scale .chips button.on'),
                    ('competition/cup-2026-r1', '.cpstub .alabel'), ('poster/tutors', '.pkick')] + [('course-' + c, '.lhst') for c in course[:1]]
            for h, sel in jobs:
                try: await go(g, h, sel); await g.wait_for_timeout(250); r = await g.evaluate(RATIO, sel)
                except Exception as e: r = str(e).splitlines()[0][:90]
                check(isinstance(r, (int, float)) and r >= 4.5, f'{theme}: {sel} on #{h.split("-")[0]} can be read', str(r))
            await g.context.close()
        await asyncio.gather(colours('light'), colours('dark'))

        g = await page('light', 360, 740); await sign(g, 'demo.platform'); await go(g, 'my/admin/ai', '.mtable table')
        r = await g.evaluate("[document.documentElement.scrollWidth <= innerWidth + 1, (w => w.scrollWidth > w.clientWidth)(document.querySelector('.mtable .tablewrap'))]"); check(r == [True, True], 'the AI models table scrolls inside its frame on a phone', str(r))
        check(not errs, 'no page errors', '; '.join(errs[:3])); await b.close()
    print(f'{len(fails)} problem(s)'); raise SystemExit(1 if fails else 0)
asyncio.run(main())
