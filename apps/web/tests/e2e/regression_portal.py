"""Every school equal, the schools list, the school portal for students, the interactive Labs menu,
side menus with categories that open and close, wide pages and lab focus mode (demo store).
    python3 apps/web/tests/e2e/regression_portal.py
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
        async def login(u, pw):
            await pg.mouse.move(5, 500); await go('login', 700); await pg.fill('form.login [name=u]', u); await pg.fill('form.login [name=p]', pw); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(1800)
        async def shot(name):
            if OUT: await pg.screenshot(path=os.path.join(OUT, name + '.png'), full_page=False)
        async def open_labs():
            await pg.mouse.move(5, 500); await pg.wait_for_timeout(250)
            await pg.hover('#nav .navdd[data-p=studio] .ddbtn'); await pg.wait_for_timeout(500)
        text = lambda sel='#dyn': pg.evaluate(f"(document.querySelector('{sel}')||{{}}).innerText||''")
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)

        # ---------- Visitors: every school, every club, every lab ----------
        await go('schools')
        n = await pg.locator('.schcard').count()
        check(n >= 1 and 'Schools on Askolar' in await text(), 'visitors see the list of schools')
        await pg.fill('.sq', 'zzzz'); await pg.wait_for_timeout(100)
        check(await pg.locator('.schcard:not([hidden])').count() == 0 and not await pg.locator('.snone').is_hidden(), 'searching for a school that is not there says so')
        await pg.fill('.sq', ''); await pg.locator('.schcard').first.click(); await pg.wait_for_timeout(1200)
        check('#s/' in pg.url and await pg.locator('.ssite').count() == 1, 'each school has its own page')
        await go('about')
        check((await text('#dyn h2')).startswith('About Askolar') and 'Brana STEM' not in await text('.abouthero'), 'About is about Askolar, not one club')
        await go('community/brana-stem-club')
        check('Brana STEM Club' in await text('#dyn h2') and await pg.locator('#dyn .eyebrow a[href^="#s/"]').count() == 1, 'the club has a normal club page that links to its school')
        footer = await pg.evaluate("[...document.querySelectorAll('footer.site a')].map(a => a.getAttribute('href'))")
        check('#schools' in footer and '#community/brana-stem-club' not in footer, 'the footer links to Schools, not to one club')
        await go('home', 800); await open_labs()
        check(await pg.locator('.ddmenu .lmask').count() == 0 and await pg.locator('.ddmenu .lmq2').is_visible(), 'visitors get the Labs menu with search, and no question')
        await pg.fill('.lmq2', 'ohm'); await pg.wait_for_timeout(150)
        check(await pg.locator('.lmres a[href="#ohms-law"]').count() == 1, 'searching the Labs menu finds a lab')
        await pg.fill('.lmq2', ''); await pg.click('.lmgrades button[data-g="9"]'); await pg.wait_for_timeout(100)
        await pg.fill('.lmq2', 'calculus'); await pg.wait_for_timeout(100)
        check(await pg.locator('.lmres > a[href^="#"]:not(.ddall)').count() == 0, 'the grade filter leaves out labs for other grades')
        await pg.fill('.lmq2', '')
        await shot('labs_menu_guest')

        # ---------- A student of a school lands in the school portal ----------
        await login('abebe', 'student123')
        check(pg.url.endswith('#dashboard') and await pg.locator('.hhero').count() == 1, 'a student of a school lands on their own home')
        await pg.goto(B + '#my/school'); await pg.wait_for_timeout(1500)
        sname = await pg.evaluate("STEM.state.mySchool.name")
        check(sname in await text('.shhero') and 'Abebe' in await text('.shhero h2'), 'the portal shows the school and greets the student')
        check(await pg.locator('#acctBtn .schip').count() == 1 and await pg.locator('#acctBtn .schip').get_attribute('title') == sname, 'the top bar shows the student\'s school')
        check(await pg.locator('.sthome .ring').count() >= 3 and await pg.locator('.shtiles a').count() >= 8, 'the portal has progress rings and quick links')
        groups = await pg.evaluate("[...document.querySelectorAll('#appSide .sgroup')].map(x => x.textContent.trim())")
        check(groups == ['My school'], 'the portal menu has one group, My school')
        await shot('portal')
        await go('dashboard', 1300)
        check(sname.upper() in (await text('.hhero')).upper(), 'the student home names the school')
        await go('my/school/notices', 900)
        check((await text('#dyn h2')).startswith('Notices'), 'students read their school\'s notices')
        await go('home', 800); await open_labs()
        check('What would you like to do today?' in await text('.ddmenu .lmask'), 'after logging in, the Labs menu asks what you want to do')
        tall = await pg.evaluate("[...document.querySelectorAll('.ddmenu .lmtab')].map(b => b.getBoundingClientRect()).map(r => [Math.round(r.width), Math.round(r.height)])")
        check(len(tall) >= 5 and len({w for w, h in tall}) == 1 and all(44 <= h < 60 for w, h in tall), f'the subjects stand in one even column, each easy to tap ({tall[:3]})')
        check(await pg.locator('.ddmenu .ddsubs .lmtab[title*=" done"]').count() >= 1, 'the Labs menu shows the student\'s progress in each subject')
        await pg.click('.lmchip[data-i=project]'); await pg.wait_for_timeout(200)
        check('You chose' in await text('.ddmenu .lmask') and 'project studios' in (await text('.ddmenu .lmside')).lower(), 'choosing "Build a project" shows the project studios')
        await pg.mouse.move(5, 500); await pg.wait_for_timeout(300); await open_labs()
        check('You chose' in await text('.ddmenu .lmask') and await pg.locator('.lmchip[data-i=project][aria-pressed=true]').count() == 1, 'the menu remembers the answer while logged in')
        await shot('labs_menu_student')
        await go('physics', 2300)
        await pg.locator('.focusBtn').first.click(); await pg.wait_for_timeout(400)
        check(await pg.evaluate("document.body.classList.contains('labfocus')") and await pg.locator('.focusbar').count() == 1 and await pg.locator('article.sim.focused').count() == 1, 'Focus shows one lab with a focus bar')
        first = await pg.evaluate("document.querySelector('article.sim.focused').id")
        await pg.click('.focusbar .fnext'); await pg.wait_for_timeout(300)
        check(await pg.evaluate("document.querySelector('article.sim.focused').id") != first, 'the next button moves to the next lab')
        await shot('lab_focus')
        await pg.keyboard.press('Escape'); await pg.wait_for_timeout(300)
        check(not await pg.evaluate("document.body.classList.contains('labfocus')") and await pg.locator('.focusbar').count() == 0, 'Escape leaves focus mode')
        await logout()
        await login('abebe', 'student123'); await go('home', 800); await open_labs()
        check('What would you like to do today?' in await text('.ddmenu .lmask'), 'a new login asks again')
        await logout()

        # ---------- Teachers: the Labs menu offers class actions; work pages are wide ----------
        await login('teacher', 'teacher123')
        await go('home', 800); await open_labs()
        chips = await pg.evaluate("[...document.querySelectorAll('.ddmenu .lmchip')].map(x => x.textContent.trim())")
        check('Show a lab in class' in chips and 'Assign to a class' in chips and 'Set a challenge' in chips, 'teachers are asked about class actions')
        await pg.mouse.move(5, 500)
        await go('my/academy/gradebook', 1300)
        check(await pg.evaluate("document.body.dataset.layout") == 'wide', 'the gradebook uses the whole width')
        await go('my/academy', 1000)
        check(await pg.evaluate("document.body.dataset.layout") == '', 'other pages keep the normal width')
        await pg.click('.sidebtn'); await pg.wait_for_timeout(300)
        check(await pg.evaluate("document.body.classList.contains('sidemini')"), 'on a large screen the menu button makes the side menu narrow')
        await pg.click('.sidebtn'); await pg.wait_for_timeout(300)
        check(not await pg.evaluate("document.body.classList.contains('sidemini')"), 'and wide again')
        await logout()

        # ---------- The Askolar team belongs to no school, and can manage any school ----------
        await login('elizabeth', 'admin123')
        check(await pg.evaluate("STEM.state.mySchool === null") and await pg.locator('#acctBtn .schip').count() == 0, 'the platform admin belongs to no school')
        await go('my/school', 1500)
        check(pg.url.endswith('#my/admin/schools') and await pg.locator('.mng').count() >= 1, 'My school takes the platform admin to the list of schools to manage')
        people = await pg.evaluate("STEM.store.schoolPeople(STEM.DEMO_SCHOOL.id).then(l => l.map(p => p.username))")
        check('elizabeth' not in people and 'teacher' in people, 'the platform admin is not listed among a school\'s people')
        await go('my/admin/schools', 1500)
        await pg.locator('.mng').first.click(); await pg.wait_for_timeout(1500)
        check(pg.url.endswith('#my/school') and await pg.locator('#manageBar:not([hidden])').count() == 1, 'Manage opens the school\'s dashboard with a "managing" bar')
        await go('my/school/year', 1000)
        check(await pg.locator('.addt').count() >= 1, 'the platform admin can change the managed school')
        await shot('admin_managing')
        await pg.click('#manageBar .mstop'); await pg.wait_for_timeout(1200)
        check(await pg.evaluate("STEM.state.mySchool === null") and 'my/admin/schools' in pg.url, 'Stop managing leaves the school')

        # ---------- Categories in the side menu open and close ----------
        await go('my/admin', 1300)
        closed = await pg.locator('#appSide .sgrp:not(.open)').count()
        check(closed >= 4, 'the admin menu shows its categories closed, like drop-downs')
        safety = pg.locator('#appSide .sgrp[data-g="Safety"]')
        await safety.locator('.sgroup').click(); await pg.wait_for_timeout(200)
        check(await safety.get_attribute('class') == 'sgrp open' and await safety.locator('.sgitems a').first.is_visible(), 'a category opens with a click')
        await go('my/admin/news', 1100); await go('my/admin', 1100)
        check('open' in (await pg.locator('#appSide .sgrp[data-g="Safety"]').get_attribute('class')), 'an opened category stays open')
        await go('my/admin/users', 1300)
        check('open' in await pg.locator('#appSide .sgrp[data-g="People"]').get_attribute('class'), 'the category of the page you are on is always open')
        await shot('admin_menu')

        # ---------- Phone ----------
        await logout(); await pg.set_viewport_size({'width': 390, 'height': 820})
        await login('abebe', 'student123'); await pg.wait_for_timeout(500)
        await pg.goto(B + '#my/school'); await pg.wait_for_timeout(1500)
        check(await pg.locator('.shhero').is_visible(), 'the portal works on a phone')
        await shot('portal_phone')

        check(not errs, 'no script errors' + ('' if not errs else ': ' + ' | '.join(errs[:3])))
        await br.close()
    print(f'\n{len(fails)} failed' if fails else '\nall passed')
    sys.exit(1 if fails else 0)

asyncio.run(main())
