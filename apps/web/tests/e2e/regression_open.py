"""A smoother start, the right products for each person, the school's website and open competitions (demo store).
    python3 apps/web/tests/e2e/regression_open.py
"""
import asyncio, os, sys, json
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
            if OUT: await pg.screenshot(path=os.path.join(OUT, name + '.png'), full_page=False)
        text = lambda sel='#dyn': pg.evaluate(f"(document.querySelector('{sel}')||{{}}).innerText||''")
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)

        # ---------- Guests: competitions invite them in ----------
        await go('competitions')
        check(await pg.locator('.kcard').count() >= 1 and await pg.locator('#dyn .ahome a[href="#signup-school"]').count() == 1, 'guests see open competitions on a promotional page')
        await pg.select_option('.fbar select[data-t]', 'soon'); await pg.wait_for_timeout(150)
        check('History and Amharic bee' in await text('.clist'), 'choosing Coming lists what opens later')
        await pg.select_option('.fbar select[data-t]', 'open'); await pg.wait_for_timeout(150)
        await pg.locator('.kcard', has_text='Supademy Science Cup').click(); await pg.wait_for_timeout(1200)
        check(await pg.locator('.cact a[href="#signup"]').count() == 1, 'a guest is asked to create an account to join')
        await shot('competition_guest')
        await go('challenges', 1400)
        check(await pg.locator('.lcomp .kcard').count() >= 1, 'the product page shows live competitions')
        await go('login', 700)
        check(await pg.locator('.lkind[href="#signup-school"]').count() == 1 and await pg.locator('.whoami').count() == 0, 'one login for everyone, and a School account to create')

        # ---------- A student competes for the school ----------
        await login('abebe', 'student123')
        nav = await pg.evaluate("[...document.querySelectorAll('#nav .ddlink[data-p]')].map(a => a.dataset.p)")
        check('tutors' in nav and 'challenges' in nav, 'Tutors and Compete are products of their own in the top bar')
        check(await pg.locator('#nav .navdd[data-p="challenges"]').count() == 1 and await pg.locator('#nav .navdd[data-p="explore"]').count() == 0, 'Compete is in the top bar and Community and clubs are under More')
        url = await pg.evaluate("location.hash")
        cid = await pg.evaluate("STEM.store.listCompetitions().then(l => l.find(c => c.title === 'Supademy Science Cup').id)")
        await go('competition/' + cid, 1300)
        check(await pg.locator('.centry input[value=school]').is_enabled(), 'a student can compete for their school')
        await pg.check('.centry input[value=school]'); await pg.click('.cjoin'); await pg.wait_for_timeout(1300)
        await pg.click('.cact a[href$="/play"]'); await pg.wait_for_timeout(1400)
        check(await pg.locator('.qopt').count() >= 2 and 'left' in await text('.qtime'), 'the quiz shows one question at a time with a timer')
        qn = await pg.locator('.qdots button').count()
        for i in range(qn):
            await pg.locator('.qopt').nth(1).click(); await pg.wait_for_timeout(120)
        await pg.click('.qsend'); await pg.wait_for_timeout(1300)
        check(await pg.locator('.qresult').count() == 1 and 'You scored' in await text('.qresult'), 'handing in shows the score and the rank')
        await shot('competition_result')
        await go('competition/' + cid, 1300)
        check(await pg.locator('.kboard li.me').count() == 1 and 'Your score' in await text('.cact'), 'the student is on the board')
        await pg.click('#cpt-board'); await pg.click('button[data-b="schools"]'); await pg.wait_for_timeout(150)
        check(await pg.locator('.cb[data-b="schools"] .kboard li').count() == 1, 'the school board counts the school')
        await go('my/challenges/entries')
        check('Supademy Science Cup' in await text(), 'My entries lists the competition')
        await go('my/home/settings', 1300)
        check(await pg.locator('.ppcard').count() >= 4, 'Account settings has My products')
        await pg.click('.ppcard[data-p="tutors"]'); await pg.click('.ssave'); await pg.wait_for_timeout(700)
        check(await pg.locator('#nav .navdd[data-p="tutors"]').count() == 0 and 'Tutors' in await pg.evaluate("document.querySelector('#nav .navdd[data-p=more] .ddmenu').textContent"), 'a product left out moves under More')
        await pg.click('.ppcard[data-p="tutors"]'); await pg.click('.ssave'); await pg.wait_for_timeout(700)
        nav = await pg.evaluate("[...document.querySelectorAll('#nav .ddlink[data-p]')].map(a => a.dataset.p)")
        check('tutors' in nav, 'choosing a product adds it back to the top bar')
        await pg.click('.pswitch'); await pg.wait_for_timeout(300)
        check(await pg.locator('.ppanel .pgrid2 a[href="#my/school"]').count() == 1, 'the switcher has the school as a product')
        await pg.keyboard.press('Escape')

        # ---------- The school's own website ----------
        slug = await pg.evaluate("STEM.state.mySchool.slug")
        await go('s/' + slug, 1500)
        check(await pg.locator('.smember nav a').count() == 4, 'school members get their own shortcuts on the school site')
        await go('s/' + slug + '/compete', 1500)
        check(await pg.locator('.scomp .kcard').count() >= 1, 'the school site lists competitions')
        await go('s/' + slug + '/calendar', 1200)
        check(await pg.locator('.scal').count() == 1, 'the school site has a calendar page')
        await logout()
        await go('s/' + slug, 1300)
        check(await pg.locator('.sctas a[href$="/login"]').count() == 1, 'guests get a clear log-in button on the school site')
        await shot('school_site_guest')

        # ---------- The Supademy team organizes a public quiz; a parent enters ----------
        await login('elizabeth', 'admin123')
        nav = await pg.evaluate("[...document.querySelectorAll('#nav .ddlink[data-p]')].map(a => a.dataset.p)")
        check('academy' not in nav, 'the Supademy team does not get Academy (classes) unless they choose it')
        await go('my/challenges/organize/new', 1300)
        await pg.fill('.cedit [name=title]', 'Coding sprint'); await pg.fill('.cedit [name=subject]', 'Coding')
        await pg.fill('.qblock .qp', 'What does print(2+3) show?')
        await pg.locator('.qblock .qo').nth(0).fill('23'); await pg.locator('.qblock .qo').nth(1).fill('5')
        await pg.locator('.qblock .qc').nth(1).check()
        await pg.select_option('.cedit [name=status]', 'published')
        await pg.click('.cedit button.btn.y'); await pg.wait_for_timeout(1300)
        check('/organize/' in pg.url and 'Coding sprint' in await pg.evaluate("STEM.store.listCompetitions().then(l => l.map(c => c.title).join(','))"), 'the admin publishes a competition in any subject')
        await logout()
        await login('mekdes', 'tutor123')
        cid2 = await pg.evaluate("STEM.store.listCompetitions().then(l => l.find(c => c.title === 'Coding sprint').id)")
        await go('competition/' + cid2, 1200)
        check(await pg.locator('.cjoin').count() == 1 and await pg.locator('.centry input[value=school]').is_disabled(), 'anyone with an account can join, with no school to compete for')
        await logout()

        # ---------- A Google account chooses what it is, then its products ----------
        await pg.evaluate("""(() => { const k = Object.keys(localStorage).find(x => x.startsWith('dscDemoDB')); const d = JSON.parse(localStorage.getItem(k));
          d.users.push({ id: 'g-1', username: 'hana.g', password: 'google-only-123', full_name: 'Hana Girma', role: 'pending', via: 'google', interests: null, created_at: new Date().toISOString() });
          localStorage.setItem(k, JSON.stringify(d)); })()""")
        await pg.reload(); await pg.wait_for_timeout(1200)
        await login('hana.g', 'google-only-123', 2000)
        check('#welcome' in pg.url and await pg.locator('.wkind').count() == 6, 'a new Google account is asked who they are')
        await pg.click('.wkind[data-k="student"]'); await pg.wait_for_timeout(200)
        await pg.click('.wform button.btn.y'); await pg.wait_for_timeout(1500)
        check(await pg.locator('.ppcard').count() == 0 and '#welcome' not in pg.url, 'then their space opens, set up for their role')
        role = await pg.evaluate("STEM.state.user.role")
        check(role == 'student' and '#welcome' not in pg.url, 'and they land in their own space as a student')
        await shot('welcome_done')

        check(not errs, 'no script errors' + (': ' + '; '.join(errs[:3]) if errs else ''))
        await br.close()
    if fails: print(f'\n{len(fails)} failed'); sys.exit(1)
    print('\nAll passed')

asyncio.run(main())
