# Privacy and account deletion: the privacy page in the three languages and the links to it, asking for an account to be
# deleted from account settings (both app stores require this inside the app), taking it back, and the team's list.
# Run through apps/web/tests/e2e/run_all.py.
import os, asyncio
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')

async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch(); errs = []
        ctx = await b.new_context(viewport={'width': 380, 'height': 800}); pg = await ctx.new_page(); pg.on('pageerror', lambda e: errs.append(str(e)))
        async def go(h, t=900):
            await pg.evaluate("h => { if (location.hash === h) STEM.route(); else location.hash = h; }", h); await pg.wait_for_timeout(t)
        async def login(u, pw):
            await pg.evaluate("async ([u, p]) => { await STEM.store.signOut(); await STEM.store.signIn(u, p); }", [u, pw]); await pg.wait_for_timeout(700)
        async def shown(sel): return await pg.evaluate("s => [...document.querySelectorAll(s)].some(e => e.offsetWidth || e.offsetHeight)", sel)
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload()
        await pg.wait_for_function("window.STEM && STEM.store && STEM.pages.length && STEM.state.labs.length", timeout=30000)

        # the page, for a visitor
        ok(await pg.locator('footer.site a[href="#privacy"]').count() == 1, 'the footer links to the privacy page')
        await go('#privacy', 1500)
        body = await pg.inner_text('#dyn')
        ok('We do not sell your information' in body and 'first name and an initial' in body, 'a visitor can read what is kept and who sees it')
        ok(await shown('.pv [data-l=en]') and not await shown('.pv [data-l=am]'), 'it is in the language in use')
        ok(await pg.evaluate("document.documentElement.scrollWidth <= window.innerWidth + 1"), 'no sideways scrolling on a small phone')
        await pg.evaluate("STEM.i18n.set('am')"); await pg.wait_for_timeout(1500)
        ok(await shown('.pv [data-l=am]') and not await shown('.pv [data-l=en]') and 'ግላዊነት' in await pg.inner_text('#dyn h2'), 'Amharic shows the Amharic text and title')
        await pg.evaluate("STEM.i18n.set('om')"); await pg.wait_for_timeout(1500)
        ok(await shown('.pv [data-l=om]') and not await shown('.pv [data-l=am]') and 'Iccitii' in await pg.inner_text('#dyn h2'), 'so does Afaan Oromoo')
        await pg.evaluate("STEM.i18n.set('en')"); await pg.wait_for_timeout(500)
        await go('#signup-student', 900)
        ok(await pg.locator('.signform a[href="#privacy"]').count() == 1, 'the sign-up form links to it')

        # a student asks, changes their mind, asks again
        await login('abebe', 'student123'); await go('#my/home/settings', 1500)
        panel = pg.locator('.panel', has_text='Privacy and your account')
        ok(await panel.count() == 1 and await panel.locator('a[href="#privacy"]').count() == 1, 'account settings has the privacy panel')
        await panel.locator('.pdask').click(); await pg.wait_for_timeout(300)
        ok('cannot be undone' in await pg.inner_text('.modal'), 'it says what will be deleted before anything is sent')
        await pg.locator('.modal .cancel').click(); await pg.wait_for_timeout(300)
        ok(await pg.evaluate("STEM.store.myDeletionRequest()") is None, 'Cancel sends nothing')
        await panel.locator('.pdask').click(); await pg.locator('.modal textarea').fill('We are moving away'); await pg.locator('.modal .btn.danger').click(); await pg.wait_for_timeout(900)
        ok('You have asked for your account to be deleted' in await panel.inner_text() and await panel.locator('.pdkeep').count() == 1, 'after sending, the panel says it was asked')
        await panel.locator('.pdkeep').click(); await pg.wait_for_timeout(900)
        ok(await panel.locator('.pdask').count() == 1 and await pg.evaluate("STEM.store.myDeletionRequest()") is None, 'the person can take it back')
        await panel.locator('.pdask').click(); await pg.locator('.modal textarea').fill('We are moving away'); await pg.locator('.modal .btn.danger').click(); await pg.wait_for_timeout(900)
        refused = await pg.evaluate("STEM.store.deletionRequests().then(() => false, () => true)")
        ok(refused, 'a student cannot read the team list')
        await login('teacher', 'teacher123')
        ok(await pg.evaluate("STEM.store.deletionRequests().then(() => false, () => true)"), 'a teacher cannot either')
        ok(await pg.evaluate("STEM.store.myDeletionRequest()") is None, 'and sees no request of their own')

        # the Supademy team sees it and marks it done
        await login('elizabeth', 'admin123')
        note = await pg.evaluate("STEM.store.listNotifications().then(n => n.filter(x => x.kind === 'account.deletion').length)")
        ok(note == 1, f'the team was told once ({note})')
        await go('#admin', 900); await pg.locator('.tabs button[data-t=deletions]').click(); await pg.wait_for_timeout(1200)
        tab = await pg.inner_text('.tabbody')
        ok('We are moving away' in tab and 'Under 18' in tab and 'Abebe' in tab, 'the team sees who asked, their note, and that they are under 18')
        ok(await pg.evaluate("document.documentElement.scrollWidth <= window.innerWidth + 1"), 'the list fits a small phone')
        await pg.locator('.pddone').first.click(); await pg.wait_for_timeout(300); await pg.locator('.modal .yes').click(); await pg.wait_for_timeout(1200)
        ok('No open requests' in await pg.inner_text('.tabbody'), 'marking it done takes it off the list')

        ok(not errs, 'no page errors ' + str(errs[:3]))
        await b.close()
    print('FAILED' if fails else 'PASSED', len(fails)); raise SystemExit(1 if fails else 0)

asyncio.run(main())
