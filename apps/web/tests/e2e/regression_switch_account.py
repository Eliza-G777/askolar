# Switching between one person's accounts: only names are kept, only after "Switch account", and each can be removed.
import os, asyncio, json
from playwright.async_api import async_playwright
from localonly import local_only
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')

async def main():
    fails = []
    def check(m, c, more=''):
        print(('ok   ' if c else 'FAIL ') + m + ('' if c else f'  {more}'))
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch(); c = await b.new_context(viewport={'width': 1280, 'height': 800}); g = await c.new_page(); g.set_default_timeout(9000); await local_only(g, B)
        errs = []; g.on('pageerror', lambda e: errs.append(str(e)))
        kept = "localStorage.getItem('askolarAccounts')"
        async def login(u, pw):
            await g.fill('form.login [name=u]', u); await g.fill('form.login [name=p]', pw); await g.click('.lsubmit'); await g.wait_for_selector('#acctBtn .acctb')
        await g.goto(B + '#login'); await g.wait_for_selector('form.login')
        check('nothing is listed on a new device', not await g.is_visible('.herebox'))
        await login('abebe', 'student123')
        await g.click('.acctb'); await g.click('.acctout'); await g.wait_for_selector('#acctBtn a[href="#login"]')
        check('logging out keeps no name', await g.evaluate(kept) is None, await g.evaluate(kept))
        await g.evaluate("location.hash='login'"); await g.wait_for_selector('form.login'); await login('abebe', 'student123')
        await g.click('.acctb'); look = await g.evaluate("[...document.querySelectorAll('.acctpanel>button')].filter(b=>b.offsetParent).map(b=>{const s=getComputedStyle(b);return [s.borderTopWidth,s.display,b.offsetHeight>=44].join()})")
        check('every row of the account menu looks alike', len(look) == 2 and set(look) == {'0px,flex,true'}, look)   # Switch account and Log out; "on my computer" is for touch screens
        await g.click('.acctswap'); await g.wait_for_selector('.herebox .pick')
        check('switching signs out', await g.evaluate('!STEM.state.user'))
        rec = json.loads(await g.evaluate(kept))
        check('only a username, a name and a role are kept', len(rec) == 1 and set(rec[0]) == {'u', 'n', 'r'} and rec[0]['u'] == 'abebe', rec)
        await login('mekdes', 'tutor123'); await g.click('.acctb'); await g.click('.acctswap'); await g.wait_for_selector('.herebox .pick')
        check('the account just left comes first', [r['u'] for r in json.loads(await g.evaluate(kept))] == ['mekdes', 'abebe'])
        await g.locator('.herebox .pick').nth(1).click()
        check('a press fills in the username and waits for the password', await g.input_value('form.login [name=u]') == 'abebe' and await g.evaluate("document.activeElement.name") == 'p' and await g.evaluate('!STEM.state.user'))
        await g.fill('form.login [name=p]', 'student123'); await g.keyboard.press('Enter'); await g.wait_for_selector('#acctBtn .acctb')
        check('its password opens it', await g.evaluate('STEM.state.user.username') == 'abebe')
        await g.set_viewport_size({'width': 360, 'height': 740}); await g.evaluate("location.hash='my/home/settings'"); await g.click('.swapa'); await g.wait_for_selector('.herebox .pick')
        check('it is in Settings on a phone, and the list fits', await g.evaluate('document.documentElement.scrollWidth<=innerWidth') and [r['u'] for r in json.loads(await g.evaluate(kept))] == ['abebe', 'mekdes'])
        check('the button says whom it removes', (await g.locator('.herebox .drop').first.get_attribute('aria-labelledby')) == 'hd0 hn0')
        await g.locator('.herebox .drop').first.click(); await g.locator('.herebox .drop').first.click()
        check('removed names are gone, and the box with them', not await g.is_visible('.herebox') and await g.evaluate(kept) is None)
        await g.evaluate("localStorage.setItem('askolarAccounts','[{\"u\":\"x\",\"n\":\"<img src=x onerror=window.bad=1>\",\"r\":\"student\"},7,null]');location.hash='home'"); await g.wait_for_timeout(300)
        await g.evaluate("location.hash='login'"); await g.wait_for_selector('.herebox .pick'); await g.wait_for_timeout(300)
        check('a name is shown as text, and broken entries are skipped', await g.evaluate('!window.bad') and await g.locator('.herebox .pick').count() == 1)
        check('no page errors', not errs, errs[:3]); await b.close()
    print('FAILED: ' + ', '.join(fails) if fails else 'All switch account checks passed'); raise SystemExit(1 if fails else 0)
asyncio.run(main())
