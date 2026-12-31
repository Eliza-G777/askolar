"""Supademy 2.0 extras: open-source labs in every subject, subject pages with their own look, product menus,
the tutor marketplace (price per hour, sort) and one login for everyone (demo store).
    python3 apps/web/tests/e2e/regression_v2_extras.py
"""
import asyncio, os, sys
from playwright.async_api import async_playwright
sys.path.insert(0, os.path.dirname(__file__))
from localonly import local_only

B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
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
        async def go(r, t=1500): await pg.goto(B + '#' + r); await pg.wait_for_timeout(t)
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)

        # open-source labs, inside their subjects
        n = await pg.evaluate("STEM.state.labs.filter(l => l.open).length")
        check(n >= 80, f'the open-source library joins the subjects ({n} labs)')
        await go('physics', 2500)
        check(await pg.locator('.subhero.s-physics .subart').count() == 1 and await pg.locator('.substats span').count() >= 3, 'the Physics page has its own hero and numbers')
        check(await pg.locator('.oscover').count() >= 20 and await pg.locator('.oslab iframe[src]').count() == 0, 'open-source labs wait behind a cover (nothing loads until asked)')
        await pg.locator('.osgo').first.click(); await pg.wait_for_timeout(300)
        src = await pg.locator('.oslab iframe').first.get_attribute('src')
        check(bool(src) and src.startswith('https://phet.colorado.edu/sims/html/'), 'Start loads the simulation from PhET')
        check('CC BY 4.0' in await pg.locator('.oscredit').first.inner_text(), 'each one credits its authors and licence')
        dup = await pg.evaluate("STEM.state.labs.filter(l => /circuit-construction-kit-dc\\//.test(l.embed_url || '')).length")
        check(dup == 1, 'a lab already added by hand is not added twice')
        await go('chemistry', 2000)
        check(await pg.locator('.subhero.s-chemistry').count() == 1, 'Chemistry has its own look')

        # product menus
        await go('home', 1200)
        for pid, word in [('academy', 'Courses'), ('challenges', 'Open now'), ('tutors', 'Find a tutor'), ('school', 'Find your school')]:
            await pg.hover(f'#nav .pdd[data-p="{pid}"]'); await pg.wait_for_timeout(500)
            t = await pg.inner_text(f'#nav .pdd[data-p="{pid}"] .ddmenu')
            check(word in t, f'the {pid} menu shows what is inside')
            await pg.mouse.move(5, 800); await pg.wait_for_timeout(300)
        t = await pg.evaluate("() => STEM.productGroupsHTML('studio')"); check('Code playground' in t, 'the Labs menu holds the code playground (Studio was merged in)')
        await pg.hover('#nav .pdd[data-p="challenges"]'); await pg.wait_for_timeout(900)
        check(await pg.locator('#nav .pdd[data-p="challenges"] .pmcomp').count() >= 1, 'the Compete menu shows live competitions')
        rows = await pg.evaluate("[...document.querySelectorAll('#nav .pdd[data-p=\"challenges\"] .pmcomp')].map(a => [a.dataset.ph, a.getAttribute('href'), a.querySelector('small span').textContent])")
        check(len(rows) >= 3 and all(h.startswith('#competition/') and w.startswith({'open': 'Ends in', 'soon': 'Starts in', 'past': 'Finished'}[k]) for k, h, w in rows), f'each competition in the menu opens its page and says when: {rows}')
        check([k for k, _, _ in rows] == sorted((k for k, _, _ in rows), key=['open', 'soon', 'past'].index), 'open ones first, then the coming ones, then results')
        await pg.mouse.move(5, 800); await pg.wait_for_timeout(300)
        await pg.hover('#nav .navdd[data-p="studio"]'); await pg.wait_for_timeout(500)
        check(await pg.locator('#nav .navdd[data-p="studio"] .ddmenu:not([hidden]) .lmq2, #nav .navdd[data-p="studio"] .ddmenu:not([hidden]) input').count() >= 1, 'the Labs menu still works')

        # tutor marketplace
        await go('tutors', 1800)
        check(await pg.locator('.tfilters ~ .tgrid .tcard2 .tprice b').count() >= 1, 'tutor cards show the price per hour')
        await pg.select_option('.tfilters .to', 'cheap'); await pg.wait_for_timeout(200)
        prices = await pg.evaluate("[...document.querySelectorAll('.tfilters ~ .tgrid .tprice b')].map(b => +b.textContent.replace(/[^0-9]/g, ''))")
        check(len(prices) > 1 and prices == sorted(prices), 'sorting by lowest price works')

        # one login for everyone
        await go('login', 900)
        check(await pg.locator('.whoami').count() == 0 and await pg.locator('.lkind').count() == 5, 'one login form; account kinds only for creating an account')
        await pg.click('.lsubmit'); await pg.wait_for_timeout(300)
        check('Type your username' in await pg.inner_text('form.login .formmsg'), 'an empty form says what is missing')
        await pg.fill('[name=p]', 'secret'); await pg.click('.lpeek')
        check(await pg.get_attribute('[name=p]', 'type') == 'text', 'the eye shows the password')
        await pg.fill('[name=u]', 'abebe'); await pg.fill('[name=p]', 'student123'); await pg.click('.lpeek'); await pg.click('.lsubmit'); await pg.wait_for_timeout(2000)
        check(pg.url.endswith('#dashboard'), 'a student logs in from the one form')
        check(not errs, 'no script errors' + (': ' + '; '.join(errs[:3]) if errs else ''))
        await br.close()
    if fails: print(f'\n{len(fails)} failed'); sys.exit(1)
    print('\nAll passed')

asyncio.run(main())
