"""Supademy 3.2 stage 1: products of their own (demo store, browser).
Every product dropdown for a visitor, a student, a teacher, a tutor, a parent and a school admin: the group names and their order,
the size limits, plain words, one name for one page, and that every link opens a real page. Then the six front doors, the share pages,
the poster and its QR code, signing up from a door, products that work alone, the account menu and the phone bar.
    python3 apps/web/tests/e2e/regression_products.py
"""
import asyncio, json, os, re, sys, urllib.request
from playwright.async_api import async_playwright
sys.path.insert(0, os.path.dirname(__file__))
from localonly import local_only

B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
OUT = os.environ.get('BRANA_SHOTS', '')
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
fails = []
def check(ok, label):
    print(('ok   ' if ok else 'FAIL ') + label)
    if not ok: fails.append(label)

MENUS = """[...document.querySelectorAll('#nav > .navdd')].map(d => ({ p: d.dataset.p,
  top: ((d.querySelector('.ddlink') || d.querySelector('.ddbtn')).childNodes[0] || {}).textContent.trim(),
  groups: [...d.querySelectorAll('.ddmenu .pmgrp')].map(g => ({ title: ((g.querySelector('.pmgt') || {}).textContent || '').trim(),
    links: [...g.querySelectorAll('a.pmrow')].map(a => ({ label: ((a.querySelector('b') || a).textContent || '').trim(), href: a.getAttribute('href') })) })),
  sign: [...d.querySelectorAll('.ddmenu a.pmsign')].map(a => ({ label: a.textContent.trim(), href: a.getAttribute('href'), last: a === [...d.querySelectorAll('.ddmenu .pmlist a')].pop() })),
  count: d.querySelectorAll('.ddmenu .pmgrp a.pmrow').length }))"""

TOP = ['Labs', 'Learn', 'Tutors', 'Compete', 'Schools']
GROUP3 = ['Teach', 'Tutor', 'Organize', 'Run the school']
CAPS_OK = {'AI', 'Supademy'}
BAD_WORDS = re.compile(r'\b(manage|hub|center|centre)\b', re.I)

async def main():
    async with async_playwright() as p:
        br = await p.chromium.launch()
        pg = await br.new_page(viewport={'width': 1366, 'height': 900})
        await local_only(pg, B)
        errs = []
        pg.on('pageerror', lambda e: errs.append(str(e)))
        async def go(r, t=1000): await pg.goto(B + '#' + r); await pg.wait_for_timeout(t)
        async def logout(): await pg.evaluate("STEM.store.signOut()"); await pg.wait_for_timeout(600)
        async def login(u, pw, t=1800):
            await go('login', 700); await pg.fill('form.login [name=u]', u); await pg.fill('form.login [name=p]', pw); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(t)
        async def shot(name):
            if OUT: await pg.screenshot(path=os.path.join(OUT, name + '.png'))
        async def menus():
            # the Labs menu is one more file, which arrives once the page stands
            await pg.wait_for_function("()=>!document.querySelector('#nav .navdd[data-p=\"studio\"]') || window.STEM.labsMenu")
            return await pg.evaluate(MENUS)
        async def hash_(): return await pg.evaluate("location.hash")
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)

        # ---------- one checker for every dropdown ----------
        async def audit(who, expect_top=None, own_first=None):
            m = await menus()
            tops = [x['top'] for x in m]
            check(len(m) <= 7, f'{who}: at most 7 items in the top bar ({len(m)}): ' + ', '.join(tops))
            check(tops[-1] == 'More', f'{who}: More is last')
            if expect_top is not None: check(tops == expect_top, f'{who}: top bar is {expect_top}, got {tops}')
            if own_first: check(tops[0] == own_first, f'{who}: {own_first} comes first, got {tops[0]}')
            seen = {}
            for d in m:
                if d['p'] == 'more':
                    labels = [l['label'] for g in d['groups'] for l in g['links']]
                    check(all(x in labels for x in ['Community and clubs', 'Blog', 'About Supademy', 'Help']), f'{who}: More has Community and clubs, Blog, About Supademy, Help')
                    continue
                g = d['groups']; name = d['top']
                check(1 <= len(g) <= 3, f'{who}: {name} has {len(g)} groups (1 to 3)')
                if g: check(g[0]['title'] == name, f'{who}: {name}: the first group is headed by the product')
                shape = ['My' if x['title'].startswith('My ') else 'ROLE' if x['title'] in GROUP3 else x['title'] for x in g[1:]]
                check(shape in ([], ['My'], ['ROLE'], ['My', 'ROLE']), f'{who}: {name}: groups follow the order untitled, "My …", role tools ({[x["title"] for x in g]})')
                check(d['count'] <= 8, f'{who}: {name} has {d["count"]} links (8 at most)')
                for grp in g:
                    for l in grp['links']:
                        w = l['label'].split()
                        check(len(w) <= 3, f'{who}: "{l["label"]}" is 3 words or fewer')
                        check(l['label'][:1].isupper() and all(not x[:1].isupper() or x in CAPS_OK for x in w[1:]), f'{who}: "{l["label"]}" is in sentence case')
                        check(not BAD_WORDS.search(l['label']), f'{who}: "{l["label"]}" has no Manage/Hub/Center')
                        if l['label'] in seen and seen[l['label']] != l['href']:
                            check(False, f'{who}: "{l["label"]}" opens two pages: {seen[l["label"]]} and {l["href"]}')
                        seen[l['label']] = l['href']
                if not (await pg.evaluate("!!STEM.state.user")) and d['p'] in ('tutors', 'challenges', 'school'):
                    check(len(d['sign']) == 1 and d['sign'][0]['last'], f'{who}: {name} ends with a sign-up link ({[s["label"] for s in d["sign"]]})')
            return m

        # every link opens a real page (once per address)
        opened = set()
        async def open_all(who, m):
            for d in m:
                for g in d['groups']:
                    for l in g['links']:
                        h = l['href']
                        if h in opened or not h.startswith('#'): continue
                        want_login = h == '#login'
                        opened.add(h)
                        before = len(errs)
                        await go(h[1:], 650)
                        body = await pg.inner_text('#dyn') if await pg.locator('#dyn.on').count() else await pg.inner_text('body')
                        bad = re.search(r'Page not found|Something went wrong|Not available|Your account does not have access', body)
                        landed = await hash_()
                        check(not bad and len(errs) == before and (want_login or not landed.startswith('#login')), f'{who}: "{l["label"]}" ({h}) opens a page' + (f' [{bad.group(0)}]' if bad else '') + (f' [landed {landed}]' if landed.startswith('#login') else '') + (f' [{errs[-1][:80]}]' if len(errs) > before else ''))

        # ---------- a visitor ----------
        await go('home', 1200)
        m = await audit('visitor', TOP + ['More'])
        n = await pg.evaluate("[...document.querySelectorAll('#acctBtn a')].map(a => a.textContent.trim())")
        check(n == ['Log in', 'Sign up'], 'a visitor sees Log in and Sign up: ' + ', '.join(n))
        await open_all('visitor', m)
        await go('home', 900)
        await pg.click('#nav .navdd[data-p=studio] .ddbtn'); await pg.wait_for_timeout(250)
        check(await pg.locator('#nav .navdd[data-p=studio] .ddmenu .lmnav .pmgrp').count() >= 1 and 'By grade' in await pg.inner_text('#nav .navdd[data-p=studio] .ddmenu'), 'the Labs menu keeps its subject search and ends with the same links')
        await pg.keyboard.press('Escape')
        await pg.click('#nav .navdd[data-p=tutors] .ddchev'); await pg.wait_for_timeout(250)
        check(await pg.locator('#nav .navdd[data-p=tutors] .ddmenu').is_visible(), 'a dropdown opens with a click')
        await pg.keyboard.press('Escape'); await pg.wait_for_timeout(250)
        check(not await pg.locator('#nav .navdd[data-p=tutors] .ddmenu').is_visible(), 'Escape closes it')
        await pg.focus('#nav .navdd[data-p=tutors] .ddchev'); await pg.keyboard.press('Enter'); await pg.wait_for_timeout(250)
        check(await pg.locator('#nav .navdd[data-p=tutors] .ddmenu').is_visible(), 'a dropdown opens from the keyboard')
        await pg.keyboard.press('Escape')

        # ---------- front doors ----------
        doors = {'labs': 'Try a lab', 'learn': 'Start learning', 'tutors': 'Find a tutor', 'schools': 'Find your school'}
        for route, label in doors.items():
            await go(route, 1300)
            main = pg.locator('#dyn .doorcta .btn.y')
            check(await pg.locator('#dyn h1, #dyn h2').count() > 0 and await main.count() == 1 and (await main.inner_text()).strip() == label, f'#{route}: a headline and one main button "{label}"')
            check(await pg.locator('#dyn .doorlinks a[href^="#poster/"]').count() == 1 and await pg.locator('#dyn .doorlinks [data-share]').count() == 1, f'#{route}: a share link and a poster link')
            check(await pg.locator('#dyn .doorcan li').count() == 3, f'#{route}: says what you can do (three lines)')
            await shot('door_' + route)
            check(await hash_() == '#' + route, f'#{route}: stays on its own address without an account')
        await go('competitions', 1300)
        check(await pg.locator('#dyn h1').count() == 1 and await pg.locator('#dyn .ahday .btn.y').count() == 1, '#competitions: the front door of the arena, with one problem to start')
        check(await pg.locator('#dyn .doorlinks a[href^="#poster/"]').count() == 1 and await pg.locator('#dyn .doorlinks [data-share]').count() == 1, '#competitions: a share link and a poster link')
        await shot('door_competitions')
        # the share pages and pictures exist, carry og tags and send people to the door
        await go('studio', 1200); check(await hash_() == '#labs', 'the old #studio door opens Labs')
        for pid, route in [('studio', 'labs'), ('academy', 'learn'), ('tutors', 'tutors'), ('challenges', 'competitions'), ('school', 'schools')]:
            f = os.path.join(ROOT, 'share', pid + '.html'); png = os.path.join(ROOT, 'assets', 'share', pid + '.png')
            t = open(f, encoding='utf-8').read() if os.path.exists(f) else ''
            check('og:image' in t and 'og:title' in t and f'?from={pid}#{route}' in t and os.path.exists(png) and os.path.getsize(png) > 2000, f'share/{pid}.html has its picture and opens #{route}')
            r = await pg.request.get(B + f'share/{pid}.html'); check(r.ok, f'share/{pid}.html is served')
        # the poster: a QR code that reads back to the share address
        await go('poster/tutors', 1100)
        check(await pg.locator('.poster h1').count() == 1 and await pg.locator('.poster .pqr svg[aria-label*="QR"]').count() == 1, 'the poster has a headline and a QR code')
        txt = await pg.inner_text('.poster')
        check('share/tutors.html' in txt, 'the poster prints the short address')
        url = await pg.evaluate("STEM.doorUrl('tutors')"); m = await pg.evaluate("STEM.qr.matrix(STEM.doorUrl('tutors'))")
        check(len(m) >= 21 and all(len(r) == len(m) for r in m), 'the QR code is a square grid')
        try:
            import cv2, numpy as np
            img = np.full(((len(m) + 8) * 10,) * 2, 255, np.uint8)
            for y, row in enumerate(m):
                for x, v in enumerate(row):
                    if v: img[(y + 4) * 10:(y + 5) * 10, (x + 4) * 10:(x + 5) * 10] = 0
            got, _, _ = cv2.QRCodeDetector().detectAndDecode(img)
            if got != url:   # the older OpenCV reader fails on a few valid codes (for example the port 8817 address); the newer one reads them
                got, _, _ = cv2.QRCodeDetectorAruco().detectAndDecode(img)
            check(got == url, 'a QR reader decodes the poster code back to the share address')
        except ImportError:
            print('skip a QR reader is not installed (pip install opencv-python-headless): the code was not decoded here')
        await shot('poster_tutors')
        await pg.emulate_media(media='print'); await pg.wait_for_timeout(200)
        check(not await pg.locator('header.top').is_visible() and await pg.locator('.poster').is_visible(), 'printing shows the poster without the site header')
        await pg.emulate_media(media='screen')

        # ---------- ?from= keeps the product ----------
        await pg.goto(B + '?from=challenges', wait_until='domcontentloaded'); await pg.wait_for_timeout(1300)
        check((await hash_()) == '#competitions' and await pg.evaluate("sessionStorage.getItem('askolarFrom')") == 'challenges', '?from=challenges opens the Compete door and remembers it')
        await pg.evaluate("sessionStorage.clear()")

        # ---------- sign up from a door: the product becomes the first product ----------
        await go('tutors', 1200)
        await pg.click('#dyn .doorcta .btn.y'); await pg.wait_for_timeout(700)
        check((await hash_()) == '#signup-parent' and await pg.evaluate("sessionStorage.getItem('askolarFrom')") == 'tutors', 'the Tutors button goes to sign-up and remembers Tutors')
        for k, v in {'full_name': 'Selam Tadesse', 'username': 'selamt1', 'password': 'parent-2026', 'password2': 'parent-2026'}.items(): await pg.fill(f'form.signform [name={k}]', v)
        await pg.click('form.signform button.y'); await pg.wait_for_timeout(2200)
        tops = [x['top'] for x in await menus()]
        check((await hash_()).startswith('#my/tutors'), 'after sign-up they land in Tutors: ' + await hash_())
        check(tops == ['Tutors', 'More'], 'the top bar shows only Tutors and More: ' + ', '.join(tops))
        check(await pg.evaluate("STEM.state.user.interests") == ['tutors'], 'their first product is saved: Tutors')
        check(await pg.evaluate("sessionStorage.getItem('askolarFrom')") is None, 'the remembered product is cleared')
        m = await audit('new parent (from Tutors)', None, 'Tutors')
        mt = [x for x in m if x['p'] == 'more'][0]
        more_text = await pg.inner_text('#nav .navdd[data-p=more] .ddmenu'); await pg.evaluate("document.querySelector('#nav .navdd[data-p=more] .ddmenu').hidden=false")
        more_text = await pg.inner_text('#nav .navdd[data-p=more] .ddmenu')
        check('Labs' in more_text and 'Compete' in more_text and 'Schools' in more_text, 'the other products sit under More')
        await shot('menu_new_parent')
        await logout()

        # a competitor with no class and no school; a Labs-only visitor
        await pg.goto(B + '?from=challenges', wait_until='domcontentloaded'); await pg.wait_for_timeout(1300)
        await go('signup-student', 900)
        await pg.click('form.signform label:has-text("on my own") input') if await pg.locator('form.signform label:has-text("on my own") input').count() else None
        for k, v in {'full_name': 'Beza Alemu', 'username': 'bezaa1', 'password': 'student-2026', 'password2': 'student-2026'}.items():
            if await pg.locator(f'form.signform [name={k}]').count(): await pg.fill(f'form.signform [name={k}]', v)
        await pg.click('form.signform button.y'); await pg.wait_for_timeout(2200)
        body = await pg.inner_text('body')
        check((await hash_()) == '#competitions' and [x['top'] for x in await menus()] == ['Compete', 'More'], 'a competitor with no class or school lands on Compete with only Compete in the bar: ' + await hash_() + ' ' + ', '.join(x['top'] for x in await menus()))
        check(not re.search(r'join a school|join your class|waiting for approval', body, re.I), 'no school wall for a competitor')
        await go('my/challenges/entries', 1100)
        side = await pg.inner_text('#appSide')
        check('My competitions' in side and not re.search(r'Portal|Gradebook|My classes', side), 'Compete opens its own space, with no school or class links')
        await go('my/challenges/entries/team', 1000); check('My team' in await pg.inner_text('#dyn'), 'My team opens for a competitor')
        await logout()
        await go('physics', 1300)
        check(not re.search(r'join a school|school login', await pg.inner_text('#dyn'), re.I) and (await hash_()) == '#physics', 'a Labs-only visitor never meets a school page or a join-a-school wall')

        # ---------- a student ----------
        await login('abebe', 'student123')
        m = await audit('student', None, 'Learn')
        await open_all('student', m)
        # the side menu and the dropdown agree
        await go('my/academy', 1300)
        side = await pg.evaluate("document.querySelector('#appSide').textContent")   # some are under More
        lab = [l['label'] for d in await menus() if d['p'] == 'academy' for g in d['groups'][:2] for l in g['links']]
        miss = [x for x in lab if x not in side]
        check(not miss, 'the Learn side menu has every link of the Learn dropdown' + (f' (missing {miss})' if miss else ''))
        # the account menu
        await pg.click('#acctBtn .acctb'); await pg.wait_for_timeout(250)
        out = await pg.evaluate("(() => { const p = document.querySelector('#acctBtn .acctpanel'), r = p.getBoundingClientRect(); return [...p.querySelectorAll('*')].filter(e => { const x = e.getBoundingClientRect(); return x.width && (x.right > r.right + 1 || x.left < r.left - 1); }).length; })()")
        check(out == 0, f'nothing sticks out of the account menu ({out})')
        tall = await pg.evaluate("document.querySelector('#acctBtn .acctpanel').scrollHeight")
        check(tall <= 550, f'the account menu fits a small laptop without scrolling ({tall} px)')
        items = await pg.evaluate("[...document.querySelectorAll('#acctBtn .acctpanel > a:not(.acctsch), #acctBtn .acctpanel .acctset > span:first-child, #acctBtn .acctpanel .acctout')].map(x => x.textContent.trim())")
        check(items == ['My Supademy', 'My profile', 'Settings', 'Colours and text', 'Privacy', 'Language', 'Dark mode', 'Log out'], 'the account menu: ' + ', '.join(items))
        await shot('account_menu')
        await pg.click('#acctBtn .acctdark'); await pg.wait_for_timeout(300)
        check(await pg.evaluate("document.documentElement.dataset.theme") == 'dark', 'Dark mode switches from the account menu')
        await pg.click('#acctBtn .acctdark'); await pg.keyboard.press('Escape'); await pg.wait_for_timeout(200)
        await pg.click('#acctBtn .acctb'); await pg.click('#acctBtn .acctpanel a:has-text("Settings")'); await pg.wait_for_timeout(1300)
        check('My products' in await pg.inner_text('#dyn'), 'Settings opens the product choice')
        await logout()

        # ---------- a teacher ----------
        await login('teacher', 'teacher123')
        m = await audit('teacher')
        await open_all('teacher', m)
        await logout()

        # ---------- a tutor with no school ----------
        await login('mekdes', 'tutor123')
        m = await audit('tutor', None, 'Tutors')
        tops = [x['top'] for x in m]
        check('Schools' not in tops, 'a tutor with no school has no Schools in the bar')
        tu = [x for x in m if x['p'] == 'tutors'][0]
        check([g['title'] for g in tu['groups']] == ['Tutors', 'Tutor'] and [l['label'] for l in tu['groups'][1]['links']] == ['My profile', 'My courses', 'Live classes', 'Students', 'Messages'], 'the Tutors menu (at most eight links, Earnings is behind More in Tutors): Find a tutor… and Tutor: ' + str([l['label'] for g in tu['groups'] for l in g['links']]))
        await open_all('tutor', m)
        await go('my/tutors', 1200)
        check(not re.search(r'join a school|school code|waiting for approval', await pg.inner_text('#dyn'), re.I), 'the tutor home has no school wall')
        # a tutor who also teaches at a school sees both
        await logout()
        # ---------- a school admin ----------
        await login('elizabeth', 'admin123')
        uid = await pg.evaluate("(JSON.parse(localStorage.getItem('dscDemoDB_v8')).users.find(u => u.username === 'teacher') || {}).id")
        r = await pg.evaluate(f"STEM.store.setSchoolMember('{uid}', 'admin').then(() => 'ok', e => e.message)")
        check(r == 'ok', 'the Supademy team makes the demo teacher a school admin')
        await logout()
        await login('teacher', 'teacher123')
        m = await audit('school admin')
        sc = [x for x in m if x['p'] == 'school']
        check(bool(sc) and [g['title'] for g in sc[0]['groups']] == ['Schools', 'My school', 'Run the school'], 'the Schools menu of a school admin has Run the school: ' + str([g['title'] for g in sc[0]['groups']] if sc else None))
        await open_all('school admin', m)
        await shot('menu_school_admin')
        await logout()

        # ---------- a parent ----------
        await login('selamt1', 'parent-2026')
        m = await audit('parent')
        await go('my/home/settings', 1200)
        check('My products' in await pg.inner_text('#dyn'), 'a person can change their products in settings')
        await logout()

        # ---------- phone ----------
        ph = await br.new_page(viewport={'width': 380, 'height': 800}); await local_only(ph, B)
        await ph.goto(B); await ph.wait_for_timeout(1500)
        tabs = await ph.evaluate("[...document.querySelectorAll('#tabbar a span')].map(a => a.textContent.trim())")
        check(tabs == ['Home', 'Learn', 'Labs', 'Tutors', 'Sign in'], 'phone, visitor: ' + ', '.join(tabs))
        await ph.goto(B + '#tutors'); await ph.wait_for_timeout(1200)
        cur = await ph.evaluate("(document.querySelector('#tabbar [aria-current=page] span')||{}).textContent||''")
        check(cur == 'Tutors', 'phone: the bar marks the product you are in: ' + cur)
        check(await ph.evaluate("document.documentElement.scrollWidth <= innerWidth + 1"), 'phone: the Tutors door fits 380 px')
        if OUT: await ph.screenshot(path=os.path.join(OUT, 'phone_door_tutors.png'))
        await ph.evaluate("STEM.store.signIn('abebe', 'student123')"); await ph.wait_for_timeout(1800)
        await ph.evaluate("location.hash = 'my/academy'"); await ph.wait_for_timeout(1300)
        tabs = await ph.evaluate("[...document.querySelectorAll('#tabbar a span')].map(a => a.textContent.trim())")
        check(tabs == ['Home', 'Learn', 'Labs', 'Tutors', 'Me'], 'phone, student: ' + ', '.join(tabs))
        await ph.click('#tabbar a[data-product]'); await ph.wait_for_timeout(500)
        check(await ph.evaluate("document.body.classList.contains('sideopen')"), 'phone: tapping the product name opens its full menu')
        if OUT: await ph.screenshot(path=os.path.join(OUT, 'phone_menu_student.png'))
        check(await ph.evaluate("document.documentElement.scrollWidth <= innerWidth + 1"), 'phone: the app fits 380 px')

        check(not errs, 'no script errors' + (': ' + errs[0][:120] if errs else ''))
        await br.close()
    print(); print('FAILED: ' + ', '.join(fails) if fails else 'All product tests passed')
    sys.exit(1 if fails else 0)

asyncio.run(main())
