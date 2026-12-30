"""Supademy UI foundation in demo mode: the app shell (sidebar, product switcher, search, breadcrumbs),
the menus for each role, every dashboard section, the five product landing pages and the home page.
Run through apps/web/tests/e2e/run_all.py, or set BRANA_URL and run this file."""
import asyncio, os
from playwright.async_api import async_playwright
from localonly import local_only

B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
FAILS = []
def check(ok, what):
    print(('ok   ' if ok else 'FAIL ') + what)
    if not ok: FAILS.append(what)

SECTIONS = {
  'abebe': ['dashboard', 'my/home/notifications', 'my/home/settings', 'my/labs', 'my/labs/labs', 'my/labs/subjects', 'my/labs/mylabs', 'my/labs/studios',
            'my/labs/projects', 'my/labs/allprojects', 'my/labs/create', 'my/labs/templates', 'my/labs/drafts', 'my/labs/published',
            'my/academy', 'my/academy/assignments', 'my/academy/grades', 'my/academy/feedback', 'my/academy/calendar',
            'my/challenges', 'my/challenges/available', 'my/challenges/active', 'my/challenges/submissions', 'my/challenges/results', 'my/challenges/leaderboards', 'my/challenges/achievements',
            'my/community', 'my/community/clubs', 'my/community/mine', 'my/community/notifications', 'my/tutors'],
  'teacher': ['my/academy', 'my/academy/questions', 'my/academy/marking', 'my/academy/reports', 'my/challenges', 'my/challenges/create', 'my/challenges/review',
              'my/community/moderation', 'my/community/notices', 'my/labs', 'my/labs/teach', 'my/labs/labs'],
  'elizabeth': ['my/admin/users', 'my/admin/schools', 'my/admin/products', 'my/admin/reports', 'my/admin/audit', 'my/admin/labs', 'my/admin', 'my/school']}
PW = {'abebe': 'student123', 'teacher': 'teacher123', 'elizabeth': 'admin123'}

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch()
        pg = await b.new_page(viewport={'width': 1366, 'height': 900})
        await local_only(pg, B)
        errs = []
        pg.on('pageerror', lambda e: errs.append('PAGEERROR ' + str(e)))
        pg.on('dialog', lambda d: asyncio.ensure_future(d.accept()))
        async def go(r, t=700): await pg.goto(B + '#' + r); await pg.wait_for_timeout(t)
        async def login(u):
            await go('login', 600); await pg.fill('input[name=u]', u); await pg.fill('input[name=p]', PW[u]); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(1200)
        async def logout(): await pg.evaluate("STEM.store.signOut()"); await pg.wait_for_timeout(500)
        appmode = lambda: pg.evaluate("document.body.classList.contains('appmode')")
        h2 = lambda: pg.evaluate("(document.querySelector('#dyn h2')||{}).textContent||''")

        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)
        # Public website
        check(not await appmode(), 'visitors see the website layout, not the app shell')
        check(await pg.locator('.places a').count() == 6 and await pg.locator('.who a').count() == 5, 'the home page leads to six places and to five kinds of people')
        check(await pg.locator('.phsl').count() == 3 and await pg.locator('.phdock span').count() == 5, 'the phone shows three labs and the app\'s five places')
        heads = set()
        for prod in ['studio', 'tutors', 'academy', 'challenges', 'community']:
            await go(prod, 1300)
            h = await pg.locator('#dyn .lhero h1').first.inner_text()
            heads.add(h)
            check(await pg.locator('#dyn .lhero').count() == 1 and await pg.locator('#dyn .lsec').count() >= (2 if prod == 'studio' else 3), f'#{prod} has a hero and its own sections')
            check(await pg.locator(f'#dyn a[href^="#my/"], #dyn a[href^="#signup"]').count() >= 1 or prod == 'community', f'#{prod} leads into its app')
        check(len(heads) == 5, 'the five landing pages are all different')
        await go('projects', 900)
        check(pg.url.endswith('#labs'), 'the old #projects address opens Studio')
        await go('labs', 0); await pg.mouse.move(5, 5); seen = {}
        for _ in range(120):   # a picture for each of the three subjects, in turn
            x = await pg.evaluate("(a => a && [a.getAttribute('href'), !!a.querySelector('svg') || (i => i && i.complete && i.naturalWidth > 0)(a.querySelector('img'))])(document.querySelector('.lhero a.labpicture'))")
            if x: seen[x[0]] = seen.get(x[0]) or x[1]
            if len(seen) == 3 and all(seen.values()): break
            await pg.wait_for_timeout(250)
        check(seen == {'#dissection-lab': True, '#pendulum-energy': True, '#unit-circle': True}, f'the Labs hero shows biology, physics and maths in turn {seen}')
        await pg.locator('.dtabs button').nth(1).click(); await pg.wait_for_selector('#dyn .lhero .demo .simbody canvas, #dyn .lhero .demo .simbody svg')
        check(await pg.locator('.lhero .simfail').count() == 0, 'and its next tab runs a real lab')
        await pg.locator('.dtabs button').nth(2).click(); await pg.wait_for_timeout(1500)
        check(await pg.locator('.dtabs button[aria-selected=true]').nth(0).inner_text() == 'Unit circle' and await pg.locator('.lhero .labpicture').count() == 0 and await pg.locator('.lhero .simfail').count() == 0, 'switching the hero lab loads another one')
        await go('tutors', 1200)
        check(await pg.locator('#dyn .tgrid a.tcard').count() >= 2, 'the Tutors page lists real checked tutors')
        await go('community', 1500)
        n = await pg.evaluate("STEM.store.blogList(null).then(l => l.filter(x => x.published !== false).length)")
        check(await pg.locator('.lposts .lpost').count() == min(n, 3) and (n or await pg.locator('.lposts .lframe').count() == 1), 'the Community page shows the real stories, or says there are none yet')
        await go('my/labs', 1200)
        check(B.rstrip('/') + '/#login' in pg.url or pg.url.endswith('#login'), 'a visitor opening an app is sent to log in')

        # Student
        await login('abebe')
        await go('my/labs', 1200)
        check(await appmode(), 'logged-in pages open inside the app shell')
        check(await pg.locator('#appSide .sitem.on').count() == 1, 'the sidebar marks the current section')
        check(await pg.locator('#crumbs a').count() >= 2, 'breadcrumbs show where you are')
        check(await pg.locator('#nav').is_hidden(), 'the website menu is hidden in the app')
        await pg.click('.pswitch'); await pg.wait_for_timeout(300)
        names = await pg.locator('.ppanel .pgrid2 b').all_inner_texts()
        check(len(names) >= 6, 'the product switcher lists the products: ' + ', '.join(names))
        check(await pg.locator('.ppanel a[href="#my/admin/users"]').count() == 0, 'students do not see Administration in the switcher')
        await pg.click('.ppanel a[href="#my/academy"]'); await pg.wait_for_timeout(1000)
        check('#my/academy' in pg.url and 'Learn' in await pg.locator('.sidehead b').inner_text(), 'switching product keeps you logged in')
        check(await pg.locator('#appSide a[href="#my/academy/questions"]').count() == 0, 'students do not get the question bank in the menu')
        await go('my/academy/questions', 800)
        check('Not available' in await h2(), 'a student cannot open a teacher section by its address')
        await go('physics', 1500)
        check(await appmode() and 'By subject' in await pg.locator('#appSide .sitem.on').inner_text(), 'an existing lab page opens inside Labs with By subject marked')
        await pg.fill('#gq', 'pendul'); await pg.wait_for_timeout(300)
        check(await pg.locator('.gres a').count() >= 1, 'search finds a lab')
        await pg.keyboard.press('Enter'); await pg.wait_for_timeout(1500)
        check('pendulum' in pg.url, 'pressing Enter opens the first result')
        await pg.keyboard.press('Control+k'); await pg.wait_for_timeout(200)
        check(await pg.locator('.ssheet input').count() == 1, 'Ctrl K opens the search sheet')
        await pg.fill('.ssheet input', 'titration'); await pg.wait_for_timeout(200)
        check(await pg.locator('.ssheet .slist a').count() >= 1, 'the search sheet finds a lab'); await pg.keyboard.press('Escape')
        await go('my/labs', 1000)
        check(await pg.locator('.stiles .stile').count() >= 4 and await pg.locator('.stiles .ring').count() >= 4, 'Studio shows a tile with a progress ring for each subject')
        check(await pg.locator('.shero .cont').count() == 1 and await pg.locator('.qacts a').count() == 4, 'Studio has a continue card and quick actions')
        check(await pg.locator('.pjrow .pjnew').count() == 2, 'New project and template buttons sit with the projects')
        check([x.lower() for x in await pg.locator('#appSide .sgroup').all_inner_texts()] == ['more'] and await pg.locator('#appSide .sidenav>.sitem').count() <= 7, 'the Labs menu shows at most seven pages, the rest under More')
        await go('dashboard', 300); await pg.keyboard.press('/'); await pg.wait_for_timeout(100)
        check(await pg.evaluate("document.activeElement && document.activeElement.id") == 'gq', 'the / key jumps to search')
        for r in SECTIONS['abebe']:
            await go(r, 900); t = await h2()
            check(await appmode() and t and 'went wrong' not in t and 'Not available' not in t and 'not found' not in t.lower(), f'student: #{r} opens ({t.strip()[:40]})')
        await go('my/projects/new', 900)
        check(pg.url.endswith('#my/labs/create'), 'old project addresses open inside Labs')
        check(await pg.locator('#dyn .studcard').count() >= 3, 'Create a project lists the studios')
        await go('my/labs/labs', 1000)
        subs = await pg.locator('.lflist .lfsub').count(); check(subs >= 3, f'labs are grouped by subject ({subs})')
        await pg.fill('.lq', 'titration'); await pg.wait_for_timeout(200)
        check(await pg.locator('.lflist .lfsub').count() == 1 and 'itration' in await pg.inner_text('.lflist'), 'searching the labs narrows the groups')
        await go('my/labs/templates', 900)
        check(await pg.locator('.tpl').count() >= 8, 'the templates page lists real templates')
        await pg.locator('.tpl .use[data-id="phone-stand"]').click(); await pg.wait_for_timeout(1500)
        check('cad-studio' in pg.url, 'using a template opens its studio')
        n = await pg.evaluate("STEM.store.listProjects().then(l => l.filter(p => p.title === 'Phone stand' && /Goal:/.test(p.notes)).length)")
        check(n >= 1, 'the template is saved as a draft project with its brief')
        await go('home', 600); await pg.locator('#nav .navdd[data-p=studio] .ddbtn').click(); await pg.wait_for_timeout(250)
        check(await pg.locator('#nav .ddtile').count() >= 4 and await pg.locator('#nav .ddtile em').count() >= 4, 'the Studio menu shows subject tiles with lab counts')
        await logout()

        # Teacher
        await login('teacher')
        await go('my/academy', 1200)
        check(await pg.locator('#appSide a[href="#my/academy/questions"]').count() == 1, 'teachers get the question bank in the menu')
        for r in SECTIONS['teacher']:
            await go(r, 1000); t = await h2()
            check(await appmode() and t and 'went wrong' not in t and 'Not available' not in t, f'teacher: #{r} opens ({t.strip()[:40]})')
        await go('my/labs', 1000)
        check(await pg.locator('.ring').count() == 0 and await pg.locator('.stile').count() >= 4, 'teachers see subjects without student progress')
        await go('my/labs/teach', 1000)
        ab = pg.locator('.tlist .asg').first
        if await ab.count():
            await ab.click(); await pg.wait_for_timeout(700)
            check('Assigned' in await ab.inner_text(), 'a teacher can assign a lab to a class')
        else: check(False, 'the assign page lists labs')
        await go('my/challenges/create', 900)
        if await pg.locator('#dyn a[data-classtab]').count():
            await pg.locator('#dyn a[data-classtab]').first.click(); await pg.wait_for_timeout(1500)
            check(await pg.locator('.tabs button.on, .tabs button[aria-selected=true]').first.inner_text() in ('Challenges',), 'Set a challenge opens the class on its Challenges tab')
        await logout()

        # Admin
        await login('elizabeth')
        await go('my/admin/users', 1500)
        check(await pg.locator('#appSide .sitem.on').inner_text() == 'Users' and await pg.locator('#dyn .tabs[role=tablist]').count() == 0, 'Administration shows one section at a time from the sidebar')
        for r in SECTIONS['elizabeth']:
            await go(r, 1200); t = await h2()
            check(await appmode() and t and 'went wrong' not in t and 'Not available' not in t, f'admin: #{r} opens ({t.strip()[:40]})')
        await go('my/home/settings', 800)
        check(await pg.locator('#dyn').inner_text() != '' and 'switched off' not in await pg.locator('#dyn').inner_text(), 'account settings open')
        # Dark mode and a phone
        await pg.emulate_media(color_scheme='dark'); await go('my/labs', 900)
        bg = await pg.evaluate("getComputedStyle(document.querySelector('.dash .stat')).backgroundColor")
        check(bg != 'rgb(255, 255, 255)', 'dashboards follow dark mode')
        await pg.set_viewport_size({'width': 390, 'height': 800}); await go('my/labs', 900)
        check(await pg.locator('#appSide').evaluate("e => e.getBoundingClientRect().right <= 1"), 'on a phone the sidebar starts closed')
        check(not await pg.locator('.sidebtn').is_visible(), 'a phone has one menu button, the name of the product')
        await pg.click('.pswitch'); await pg.wait_for_timeout(400)
        check(await pg.locator('#appSide').evaluate("e => e.getBoundingClientRect().left >= 0") and await pg.locator('#appSide .sidego a').count() >= 3 and await pg.locator('.ppanel').count() == 0, 'it opens the pages of the product, then the other products')
        await pg.mouse.click(380, 400); await pg.wait_for_timeout(300)
        check(await pg.locator('#tabbar a, #tabbar button').count() == 5, 'the phone tab bar shows five places')
        await pg.click('header.top .searchbtn'); await pg.wait_for_timeout(300)
        check(await pg.locator('.ssheet').count() == 1, 'the tab bar opens search'); await pg.keyboard.press('Escape')
        await pg.evaluate('STEM.openMenu()'); await pg.wait_for_timeout(400)
        check(await pg.locator('#drawer .dprods a').count() >= 5 and await pg.locator('#drawer .dlang option').count() == await pg.evaluate('STEM.i18n.LANGS.length'), 'the phone menu has the products and every language')
        await pg.click('#drawer .dmore summary')
        await pg.click('#drawer [data-settheme=light]'); await pg.wait_for_timeout(300)
        check(await pg.evaluate("document.documentElement.dataset.theme") == 'light', 'the phone menu switches the theme')
        await pg.evaluate("STEM.closeMenu()"); await pg.wait_for_timeout(300)
        # one button in the header for language and theme; on a phone it opens a sheet from the bottom
        await pg.click('header .langbtn'); await pg.wait_for_timeout(400)
        box = await pg.evaluate("(() => { const r = document.querySelector('.langmenu').getBoundingClientRect(); return [r.left, r.width, innerHeight - r.bottom]; })()")
        check(box[0] == 0 and box[1] == 390 and abs(box[2]) <= 1, f'on a phone the language and theme panel is a sheet at the bottom {box}')
        await pg.click('.langmenu [data-settheme=dark]'); await pg.wait_for_timeout(700)
        check(await pg.evaluate("document.documentElement.dataset.theme") == 'dark' and await pg.locator('.langmenu [data-settheme=dark][aria-pressed=true]').count() == 1, 'the panel switches the theme and stays open')
        await pg.click('.langmenu [data-setlang=am]'); await pg.wait_for_timeout(1500)
        check(await pg.evaluate("document.documentElement.lang") == 'am' and await pg.locator('.langmenu').count() == 0, 'choosing a language closes the panel')
        await pg.click('header .langbtn'); await pg.click('.langmenu [data-setlang=en]'); await pg.wait_for_timeout(800)
        await pg.evaluate("STEM.theme.set('light')"); await pg.wait_for_timeout(500)
        await logout()
        await go('home', 800)
        check(not await appmode(), 'after logging out the website layout comes back')
        print('ERRORS', errs)
        await b.close()
    if FAILS: raise SystemExit(f'{len(FAILS)} checks failed')

asyncio.run(main())
