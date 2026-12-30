"""Supademy Phase 1 in demo mode: product menus and pages, old links, Amharic, labs loading on first use,
notifications, reports and moderation, the audit log, product switches and age groups.
Run through apps/web/tests/e2e/run_all.py (it starts a local server), or set BRANA_URL and run this file."""
import asyncio, os, sys
from playwright.async_api import async_playwright
from localonly import local_only

B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
FAILS = []
def check(ok, what):
    print(('ok   ' if ok else 'FAIL ') + what)
    if not ok: FAILS.append(what)

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch()
        pg = await b.new_page(viewport={'width': 1366, 'height': 900})
        await local_only(pg, B)
        errs = []
        pg.on('pageerror', lambda e: errs.append('PAGEERROR ' + str(e)))
        pg.on('response', lambda r: errs.append(f'HTTP {r.status} {r.url}') if r.status >= 400 and '/api/' not in r.url and r.url.startswith(B) else None)
        pg.on('dialog', lambda d: asyncio.ensure_future(d.accept()))
        async def go(r, t=900):
            if r == 'admin': await pg.goto(B + '#home'); await pg.wait_for_timeout(200)
            await pg.goto(B + '#' + r); await pg.wait_for_timeout(t)
        async def login(u, pw='student123'):
            await go('login', 600); await pg.fill('input[name=u]', u); await pg.fill('input[name=p]', pw); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(1200)
        async def logout(): await pg.evaluate("STEM.store.signOut()"); await pg.wait_for_timeout(500)
        # product landing pages name the product in the hero's label (the h1 is its headline); other pages in their first h2
        heading = lambda: pg.locator('#dyn .lkicker, #dyn h2, .view.on h2').first.inner_text()

        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)
        check((await pg.title()).startswith('Supademy'), 'the site is called Supademy')
        nav = (await pg.inner_text('#nav')).replace('\n', ' ')
        check(all(w in nav for w in ['Labs', 'Learn', 'Tutors', 'Compete', 'Schools', 'More']) and 'Studio' not in nav and 'Supademy' not in nav, 'the top menu lists the products: Labs, Learn, Tutors, Compete, Schools, More')
        check(await pg.locator('.places a').count() == 6 and await pg.locator('.who a').count() == 5, 'the home page leads to all six places and to five kinds of people')
        check(await pg.locator('.phsub label').count() == 3, 'the phone on the home page shows a lab of three subjects')
        check(await pg.locator('#bellBtn .bell').count() == 0, 'no bell for visitors')

        # product pages and old links
        for r, h, cur in [('studio', 'Labs', 'studio'), ('labs', 'Labs', 'studio'), ('tutors', 'Tutors', 'tutors'), ('projects', 'Labs', 'studio'), ('explore', 'Explore', ''),
                          ('academy', 'Learn', 'academy'), ('academy/dangila-gss', 'Dangila General Secondary School', 'school'),
                          ('challenges', 'Compete', 'challenges'), ('community', 'Community', ''),
                          ('community/brana-stem-club', 'Brana STEM Club', ''), ('about', 'About Supademy', ''), ('schools', 'Schools', 'school'),
                          ('blog', 'Blog', ''), ('physics', 'Physics lab', 'studio'), ('library', 'Simulation library', 'studio'),
                          ('verify', 'Check a certificate', ''), ('club', 'Notices and ideas', '')]:
            await go(r)
            got = await heading()
            mark = await pg.evaluate("(() => { const a = document.querySelector('#nav .ddlink[data-p][aria-current=page]'); return a ? a.dataset.p : (document.querySelector('#nav .navdd[data-p=studio].cur') ? 'studio' : ''); })()")
            check(got.startswith(h) and mark == cur, f'#{r} opens "{h}" with {cur or "no product"} marked (got "{got[:40]}", {mark})')
        check('switched off' not in await pg.inner_text('#dyn'), 'no product is switched off by default')

        # a lab is downloaded and started when it comes near the screen; by the end of the page all of them have
        await go('chemistry', 2000)
        check(await pg.evaluate("STEM.SIMS.some(s => s.subject === 'chemistry' && s.lazy)"), 'labs far down the page are not downloaded yet')
        await pg.evaluate("""async () => { for (const a of document.querySelectorAll('#dyn article.sim')) { a.scrollIntoView({ block: 'start', behavior: 'instant' }); await new Promise(r => setTimeout(r, 250)); } }""")
        await pg.wait_for_timeout(1500)
        n = await pg.evaluate("STEM.SIMS.filter(s => !s.lazy && s.subject === 'chemistry').length")
        check(n == await pg.evaluate("STEM.SIMS.filter(s => s.subject === 'chemistry').length"), 'going down the Chemistry page loads all its labs')
        check(await pg.evaluate("STEM.SIMS.some(s => s.subject === 'math' && s.lazy)"), 'other subjects are not downloaded yet')
        check(await pg.locator('.simfail').count() == 0, 'no lab failed to load')

        # Amharic
        await go('home'); await pg.click('header .langbtn'); await pg.wait_for_timeout(200); await pg.click('.langmenu [data-setlang=am]'); await pg.wait_for_timeout(700)
        check('ቤተ ሙከራዎች' in await pg.inner_text('#nav'), 'the product menu switches to Amharic')
        check(await pg.inner_text('.view.on h1') == 'አንድ ቦታ። ብዙ የመማሪያ መንገዶች።', 'the tagline switches to Amharic')
        await pg.click('header .langbtn'); await pg.wait_for_timeout(200); await pg.click('.langmenu [data-setlang=om]'); await pg.wait_for_timeout(600)
        check(await pg.inner_text('.view.on h1') == 'Bakka Tokko. Karaa Barumsaa Hedduu.' and 'Laaboraatorii' in await pg.inner_text('#nav'), 'Afaan Oromoo can be chosen too')
        await pg.click('header .langbtn'); await pg.wait_for_timeout(200); await pg.click('.langmenu [data-setlang=en]'); await pg.wait_for_timeout(500)
        check('Labs' in await pg.inner_text('#nav') and await pg.inner_text('.view.on h1') == 'One Space. Many Ways to Learn.', 'back to English')

        # teacher actions create notifications
        await login('teacher', 'teacher123')
        pid = await pg.evaluate("STEM.store.blogSave({ title: 'Our first circuit', body: 'We built a circuit with two bulbs.', published: true })")
        pid = pid if isinstance(pid, str) else (pid or {}).get('id')
        cid = await pg.evaluate("(() => { const d = JSON.parse(localStorage.getItem('dscDemoDB_v8')); const abebe = d.users.find(u => u.username === 'abebe'); return d.class_members.find(m => m.user_id === abebe.id).class_id; })()")
        await pg.evaluate(f"STEM.store.savePost({{ class_id: '{cid}', kind: 'announcement', title: 'Lab on Saturday', body: 'Bring a notebook' }})")
        await logout()
        await login('abebe')
        check(await pg.locator('#bellBtn .count:not([hidden])').count() == 1, 'the student sees a new notification count')
        await pg.click('#bellBtn .bell'); await pg.wait_for_timeout(600)
        check('Lab on Saturday' in await pg.inner_text('.bellpanel'), 'the class post is in the notification list')
        await pg.keyboard.press('Escape'); await pg.wait_for_timeout(300)
        check(await pg.locator('#bellBtn .count:not([hidden])').count() == 0, 'opening the list marks it read')
        # report the teacher's post
        await go('post-' + pid, 1200)
        await pg.click('.pacts .reportlink'); await pg.wait_for_timeout(400)
        await pg.check('input[name=reason][value=inappropriate]'); await pg.fill('.rform textarea', 'Test report'); await pg.click('.rform .btn.y'); await pg.wait_for_timeout(700)
        check('Thank you' in await pg.inner_text('#toast'), 'a student can send a report')
        await go('admin'); check((await heading()).startswith('Not available'), 'a student cannot open Admin')
        await logout()
        # the teacher handles it
        await login('teacher', 'teacher123'); await pg.evaluate("sessionStorage.setItem('dscAdminTab','reports')"); await go('admin', 1200)
        check((await pg.inner_text('.tabs')).replace('\n', '|') == 'Notices|Reports', 'teachers see Notices and Reports only')
        check(await pg.locator('.ritem').count() == 1, 'the report reaches the teacher')
        await pg.click('.ritem .rs'); await pg.wait_for_timeout(400); await pg.fill('.nf textarea', 'Talked to the class'); await pg.click('.nf .btn.y'); await pg.wait_for_timeout(900)
        check(await pg.locator('.ritem').count() == 0, 'the teacher closes the report')
        await logout()
        # the admin: audit log, product switches, age group
        await login('elizabeth', 'admin123'); await pg.evaluate("sessionStorage.setItem('dscAdminTab','products')"); await go('admin', 1200)
        await pg.select_option('select[name=tutors]', 'off'); await pg.click('.pform .btn.y'); await pg.wait_for_timeout(800)
        check('Tutors' not in await pg.inner_text('#nav'), 'switching Tutors off hides it from the menu')
        await go('tutors'); check('switched off' in await pg.inner_text('#dyn'), 'a switched-off product page says so')
        await pg.evaluate("sessionStorage.setItem('dscAdminTab','users')"); await go('admin', 1200)
        await pg.locator('select.ageb:not([disabled])').first.select_option('adult'); await pg.wait_for_timeout(600)
        await pg.evaluate("sessionStorage.setItem('dscAdminTab','audit')"); await go('admin', 1000)
        acts = await pg.evaluate("[...document.querySelectorAll('table.audit tbody tr td:nth-child(3)')].map(t => t.textContent)")
        check({'Resolved a report', 'Changed a setting', 'Changed an age group'} <= set(acts), f'the audit log records the report, the switch and the age group ({acts})')
        await pg.evaluate("STEM.store.saveProducts(STEM.DEFAULT_PRODUCT_SWITCHES)")

        # phone width: no sideways scrolling on the new pages
        await pg.set_viewport_size({'width': 380, 'height': 800})
        for r in ['home', 'studio', 'academy', 'tutors', 'community']:
            await go(r, 700)
            w = await pg.evaluate("document.documentElement.scrollWidth")
            check(w <= 382, f'#{r} fits a 380 px phone screen (width {w})')
        check(not errs, f'no page errors or missing files ({errs})')
        await b.close()

asyncio.run(main())
print('FAILED: ' + '; '.join(FAILS) if FAILS else 'All Phase 1 browser checks passed')
sys.exit(1 if FAILS else 0)
