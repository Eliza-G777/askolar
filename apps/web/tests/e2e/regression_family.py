"""Supademy 2.0a: five products (Learn, Labs, Studio, Explore, School), My Space, the automatic setup and the phone bar (demo store).
    python3 apps/web/tests/e2e/regression_family.py
"""
import asyncio, os, sys
from playwright.async_api import async_playwright
sys.path.insert(0, os.path.dirname(__file__))
from localonly import local_only

B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
OUT = os.environ.get('BRANA_SHOTS', '')
fails = []
def check(ok, label):
    print(('ok   ' if ok else 'FAIL ') + label)
    if not ok: fails.append(label)

async def main():
    async with async_playwright() as p:
        br = await p.chromium.launch()
        pg = await br.new_page(viewport={'width': 1366, 'height': 900})
        await local_only(pg, B)
        errs = []
        pg.on('pageerror', lambda e: errs.append(str(e)))
        async def go(r, t=1100): await pg.goto(B + '#' + r); await pg.wait_for_timeout(t)
        async def logout(): await pg.evaluate("STEM.store.signOut()"); await pg.wait_for_timeout(600)
        async def login(u, pw, t=1800):
            await go('login', 700); await pg.fill('form.login [name=u]', u); await pg.fill('form.login [name=p]', pw); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(t)
        async def shot(name):
            if OUT: await pg.screenshot(path=os.path.join(OUT, name + '.png'))
        nav = lambda: pg.evaluate("[...document.querySelectorAll('#nav > .navdd')].map(d => (d.querySelector('.ddlink, .ddbtn').childNodes[0] || {}).textContent.trim())")
        side = lambda: pg.evaluate("(document.querySelector('.sidehead b')||{}).textContent||''")
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)

        # guests see the five products
        n = await nav()
        check(n == ['Labs', 'Learn', 'Tutors', 'Compete', 'Schools', 'More'], 'guests see Labs, Learn, Tutors, Compete, Schools, More: ' + ', '.join(n))
        await go('studio', 1200)
        check(pg.url.endswith('#labs'), 'the old public Studio address opens Labs')
        await go('explore', 1400)
        check(await pg.locator('.ftile').count() == 4, 'the public Explore page has four ways in')
        await shot('explore_public')

        # a student: everything in five products
        await login('abebe', 'student123')
        n = await nav()
        check(n[0] == 'Learn' and n[-1] == 'More' and {'Labs', 'Tutors', 'Compete', 'Schools'} <= set(n) and 'Studio' not in n, 'a student sees their own products first, then More: ' + ', '.join(n))
        await go('my/studio', 1400)
        check('#my/labs/projects' in pg.url and await side() == 'Labs', 'the old Studio home opens the projects inside Labs')
        await go('my/studio/templates', 1400)
        check('#my/labs/templates' in pg.url and await side() == 'Labs', 'old Studio pages open inside Labs')
        await go('my/labs', 1200)
        check(await side() == 'Labs' and await pg.locator('.sidenav a[href="#my/labs/projects"]').count() == 1, 'Labs holds the labs and the projects')
        await go('my/explore', 1400)
        check(await side() == 'Explore' and await pg.locator('.ftile').count() >= 2, 'Explore (clubs, stories, events) has its own home')
        await go('my/challenges/competitions', 1300)
        check(await side() == 'Compete', 'competitions are their own product, Compete')
        await go('my/tutors', 1300)
        check(await side() == 'Tutors', 'tutors are their own product, Tutors')
        await go('my/home/space', 1200)
        # 3.3: My Space was a page of links the Home menu already has, so the old address now opens the person's home
        check(pg.url.endswith('#dashboard') and await pg.locator('.spacehead').count() == 0, 'the old My Space address opens Home')
        await pg.click('.pswitch'); await pg.wait_for_timeout(300)
        names = await pg.evaluate("[...document.querySelectorAll('.ppanel .pgrid2 b')].map(b => b.textContent)")
        check(len(names) >= 6, 'the switcher lists the products: ' + ', '.join(names))
        await pg.keyboard.press('Escape')
        await shot('student_explore')

        # phone: one bar everywhere
        await pg.set_viewport_size({'width': 390, 'height': 800}); await go('my/academy', 1300)
        tabs = await pg.evaluate("[...document.querySelectorAll('#tabbar a span')].map(a => a.textContent.trim())")
        check(tabs == ['Home', 'Learn', 'Tutors', 'Compete', 'Me'], 'the phone bar for a student is Home, Learn, Tutors, Compete, Me: ' + ', '.join(tabs))
        cur = await pg.evaluate("(document.querySelector('#tabbar [aria-current=page] span')||{}).innerText||''")
        check(cur.strip() == 'Learn', 'the phone bar marks the product you are in')
        await shot('phone_bar')
        await pg.set_viewport_size({'width': 1366, 'height': 900})
        await logout()

        # a parent: School is the family space
        await go('signup-parent', 700)
        for k, v in {'full_name': 'Almaz Kebede', 'username': 'almazk2', 'password': 'parent-2026', 'password2': 'parent-2026'}.items(): await pg.fill(f'form.signform [name={k}]', v)
        await pg.click('form.signform button.y'); await pg.wait_for_timeout(1800)
        n = await nav()
        check(n == ['Schools', 'Tutors', 'More'], 'a parent starts with Schools and Tutors: ' + ', '.join(n))
        await go('my/school', 1300)
        check('#my/family' in pg.url, 'a parent\'s School opens the family space')
        await logout()

        # a linked parent is told when a child's work is marked (first name only), and not for an unchanged mark
        told = await pg.evaluate("""async () => {
          const k = Object.keys(localStorage).find(x => x.startsWith('dscDemoDB')), d = JSON.parse(localStorage.getItem(k));
          const parent = d.users.find(u => u.username === 'almazk2'), kid = d.users.find(u => u.username === 'hana');
          const sub = d.submissions.find(s => s.user_id === kid.id); if (!sub) return { none: true };
          (d.guardianships = d.guardianships || []).push({ guardian_id: parent.id, student_id: kid.id, relation: 'parent', status: 'active' });
          localStorage.setItem(k, JSON.stringify(d)); return { parent: parent.id, sub: sub.id, grade: sub.grade, first: kid.full_name.split(' ')[0] };
        }""")
        check(not told.get('none'), 'the demo has a hand-in to mark')
        if not told.get('none'):
            await pg.reload(); await pg.wait_for_timeout(1200)
            await login('teacher', 'teacher123')
            mark = (told['grade'] or 0) + 1
            await pg.evaluate(f"STEM.store.gradeSubmission('{told['sub']}', {mark}, 'Good')"); await pg.wait_for_timeout(300)
            await pg.evaluate(f"STEM.store.gradeSubmission('{told['sub']}', {mark}, 'Good')"); await pg.wait_for_timeout(300)
            got = await pg.evaluate("id => { const k = Object.keys(localStorage).find(x => x.startsWith('dscDemoDB')); return JSON.parse(localStorage.getItem(k)).notifications.filter(n => n.user_id === id && n.kind === 'family.mark').map(n => n.title); }", told['parent'])
            check(got == [f"{told['first']}: an assignment was marked"], f'the parent is told once, by first name ({got})')

            # the school posts a notice: the parent is told, and the Family page shows it with what is coming up
            await pg.evaluate("STEM.store.saveNews({ title: 'Sports day on Friday', body: 'Bring water.' })"); await pg.wait_for_timeout(300)
            got = await pg.evaluate("id => { const k = Object.keys(localStorage).find(x => x.startsWith('dscDemoDB')); return JSON.parse(localStorage.getItem(k)).notifications.filter(n => n.user_id === id && n.kind === 'school.news').map(n => n.body + ' ' + n.link); }", told['parent'])
            check(got == ['Sports day on Friday #my/family/school'], f'the parent is told of the school notice ({got})')
            await logout()
            await login('almazk2', 'parent-2026')
            await go('my/family/school', 1300)
            check(pg.url.endswith('#my/family'), 'the notice address opens the Family page')
            text = await pg.inner_text('body')
            check('School notices' in text and 'Sports day on Friday' in text and 'Coming up' in text, 'the Family page shows the school notices and what is coming up')
            await logout()

        # a new Google account: chooses a role, then lands in its space with no product picker
        await pg.evaluate("""(() => { const k = Object.keys(localStorage).find(x => x.startsWith('dscDemoDB')); const d = JSON.parse(localStorage.getItem(k));
          d.users.push({ id: 'g-2', username: 'liya.g', password: 'google-only-123', full_name: 'Liya Kebede', role: 'pending', via: 'google', interests: null, created_at: new Date().toISOString() });
          localStorage.setItem(k, JSON.stringify(d)); })()""")
        await pg.reload(); await pg.wait_for_timeout(1200)
        await login('liya.g', 'google-only-123', 2000)
        await pg.click('.wkind[data-k="student"]'); await pg.wait_for_timeout(200)
        await pg.click('.wform button.btn.y'); await pg.wait_for_timeout(1800)
        check('#welcome' not in pg.url and await pg.locator('.ppcard').count() == 0, 'the setup asks only the role, then opens the space')
        n = await nav()
        check('Learn' in n and 'Labs' in n, 'and the products are set up for a student')

        check(not errs, 'no script errors' + (': ' + '; '.join(errs[:3]) if errs else ''))
        await br.close()
    if fails: print(f'\n{len(fails)} failed'); sys.exit(1)
    print('\nAll passed')

asyncio.run(main())
