# No page sends a person to a page they cannot open. For each kind of person: open the pages where dead links were found,
# follow every address in them that starts with #my/ (and a student's coursework), and expect a real page each time.
# Run through apps/web/tests/e2e/run_all.py.
import os, asyncio
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
PEOPLE = {'demo.liya': ['dashboard', 'my/labs', 'tutors', 'tutors/how', 'my/school'], 'demo.tigist': ['my/labs', 'tutors', 'tutors/how'],
          'demo.bekele': ['my/labs', 'tutors', 'tutors/how'], 'demo.tutor': ['my/labs', 'tutors', 'tutors/how']}

async def main():
    fails, errs = [], []
    def check(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch()
        async def person(who, pages):
            cx = await b.new_context(viewport={'width': 1280, 'height': 900}, service_workers='block', reduced_motion='reduce')
            pg = await cx.new_page(); pg.set_default_timeout(30000); pg.on('pageerror', lambda e: errs.append(f'{who}: {e}'))
            await cx.route(lambda u: not u.startswith(B) and u.startswith('http'), lambda r: r.abort())
            await pg.goto(B); await pg.wait_for_function('window.STEM && STEM.store && !!STEM.renderNav'); await pg.wait_for_timeout(600)
            await pg.evaluate("n => STEM.store.signIn(n, 'demo1234')", who); await pg.wait_for_function("n => STEM.state.user && STEM.state.user.username === n", arg=who)
            async def go(h):
                await pg.evaluate("h => { location.hash = h }", h)
                await pg.wait_for_timeout(350)
                try: await pg.wait_for_function("!document.querySelector('#dyn .loading, #dyn .spin, #dyn .skel')", timeout=8000)
                except Exception: pass
                return await pg.inner_text('#dyn')
            links = {}
            for h in pages:
                await go(h)
                for l in await pg.evaluate("[...document.querySelectorAll('#dyn a[href^=\"#my/\"], #dyn a[href^=\"#assignment-\"]')].map(a => a.getAttribute('href').slice(1))"): links.setdefault(l, h)
            bad = []
            for l, frm in links.items():
                t = await go(l)
                if 'not part of your' in t or 'Not available' in t or 'not found' in t.lower(): bad.append(f'{l} (from {frm})')
                if l.startswith('assignment-'):
                    c = await pg.evaluate("(document.querySelector('#dyn a[href^=\"#course-\"]') || { getAttribute: () => '' }).getAttribute('href')")
                    if c and 'not found' in (await go(c[1:])).lower(): bad.append(f'the course of {l}')
            check(len(links) > 1 and not bad, f'{who}: all {len(links)} links open {bad}')
            if who == 'demo.liya':   # Grade 11: a course for Grade 9 sections is not theirs, whatever address they type
                r = await pg.evaluate("""async () => { const k = Object.keys(localStorage).find(k => { try { return JSON.parse(localStorage[k]).course_sections; } catch (e) { return false; } }), d = JSON.parse(localStorage[k]), u = STEM.state.user;
                  const mine = new Set((d.section_members || []).filter(m => m.user_id === u.id).map(m => m.section_id)), other = d.courses.find(c => { const s = d.course_sections.filter(x => x.course_id === c.id); return c.published && !c.tutor_id && c.school_id === u.school_id && s.length && !s.some(x => mine.has(x.section_id)); });
                  if (!other) return ['no such course in the demo']; const a = d.assignments.find(a => a.course_id === other.id && a.published), out = [];
                  for (const f of [() => STEM.store.getCourse(other.id), () => STEM.store.getAssignment(a.id)]) { try { await f(); out.push('open'); } catch (e) { out.push('closed'); } } return out; }""")
                check(r == ['closed', 'closed'], f'a course for another section, and its work, stay closed {r}')
            await cx.close()
        people = list(PEOPLE.items())
        for i in (0, 2): await asyncio.gather(*[person(*x) for x in people[i:i + 2]])
        check(not errs, 'no page errors: ' + '; '.join(errs[:3])); await b.close()
    print(f'{len(fails)} problem(s)')
    raise SystemExit(1 if fails else 0)

asyncio.run(main())
