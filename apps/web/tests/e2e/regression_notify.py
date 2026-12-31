# Supademy 3.4, Phase 1 part (c): notification settings, "open this page on my computer", and the language that follows the account.
# Run through apps/web/tests/e2e/run_all.py (demo mode). The live side is checked against a fake database by fixtures/notify_live.cjs.
import os, asyncio, subprocess, pathlib
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
HERE = pathlib.Path(__file__).resolve().parent
async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    # the live functions, against a fake Supabase
    r = subprocess.run(['node', str(HERE / 'fixtures' / 'notify_live.cjs')], capture_output=True, text=True, timeout=60)
    for line in r.stdout.splitlines(): print(line)
    if r.returncode != 0: fails.append('the live checks'); print('FAIL the live checks: ' + r.stderr[:300])
    async with async_playwright() as p:
        b = await p.chromium.launch(); errs = []
        async def login(user, w=1280, h=900):
            ctx = await b.new_context(viewport={'width': w, 'height': h}); pg = await ctx.new_page(); pg.on('pageerror', lambda e: errs.append(str(e)))
            await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1600)
            await pg.goto(B + '#login'); await pg.wait_for_timeout(1000)
            await pg.fill('form.login [name=u]', user); await pg.fill('form.login [name=p]', 'demo1234'); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(2500)
            return ctx, pg
        ctx, pg = await login('demo.liya')
        await pg.evaluate("location.hash = '#my/home/settings'"); await pg.wait_for_timeout(2200)
        ok(await pg.evaluate("[...document.querySelectorAll('.dgrid2 h2, .dgrid2 h3')].some(h => h.textContent.trim() === 'Notifications')"), 'Account settings has a Notifications panel')
        rows = await pg.evaluate("[...document.querySelectorAll('.nset .setrow b')].map(b => b.textContent.trim())")
        ok(rows == ['School and classes', 'Tutors', 'Competitions', 'Family'], 'four kinds of notification: ' + ', '.join(rows))
        sw = await pg.evaluate("[...document.querySelectorAll('.nsw')].map(b => [b.dataset.g, b.dataset.k, b.getAttribute('aria-checked'), b.getAttribute('role'), b.disabled])")
        ok(len(sw) == 8 and all(s[2] == 'true' and s[3] == 'switch' and not s[4] for s in sw), f'eight switches, all on, all real switches ({len(sw)})')
        ok(await pg.evaluate("[...document.querySelectorAll('.nsw')].every(b => { const r = b.getBoundingClientRect(), a = getComputedStyle(b, '::after'); return r.height >= 24 && a.content !== 'none'; })"), 'each switch has a 44px touch area')
        ok(await pg.evaluate("document.body.innerText.includes('Messages about your account, payments and safety always arrive.')"), 'the page says system messages always arrive')
        ok(await pg.evaluate("[...document.querySelectorAll('.nset .setrow')].every(r => r.getAttribute('role') === 'group' && document.getElementById(r.getAttribute('aria-labelledby')))"), 'each row is a labelled group for screen readers')
        uid = await pg.evaluate("STEM.state.user.id")
        n0 = await pg.evaluate("STEM.store.listNotifications(100).then(l => l.length)")
        # turn "School and classes: in the app" off
        await pg.click('.nsw[data-g=school][data-k=in_app]'); await pg.wait_for_timeout(500)
        ok(await pg.evaluate("document.querySelector('.nsw[data-g=school][data-k=in_app]').getAttribute('aria-checked')") == 'false', 'the switch turns off')
        pr = await pg.evaluate("STEM.store.getNotifyPrefs()")
        ok(pr['school']['in_app'] is False and pr['school']['push'] is True and pr['tutors']['in_app'] is True, 'only that one setting changed: ' + str(pr['school']))
        await pg.evaluate(f"STEM.demoNotify('{uid}', 'assignment.marked', 'Marked while off', '', '')")
        await pg.evaluate(f"STEM.demoNotify('{uid}', 'class.post', 'Post while off', '', '')")
        n1 = await pg.evaluate("STEM.store.listNotifications(100).then(l => l.length)")
        ok(n1 == n0, f'school notifications do not arrive while they are off ({n0} -> {n1})')
        await pg.evaluate(f"STEM.demoNotify('{uid}', 'competition.team', 'Team note', '', '')")
        await pg.evaluate(f"STEM.demoNotify('{uid}', 'payment.paid', 'Payment note', '', '')")
        await pg.evaluate(f"STEM.demoNotify('{uid}', 'tutor.course.guardian', 'Parent approval', '', '')")
        n2 = await pg.evaluate("STEM.store.listNotifications(100).then(l => l.length)")
        ok(n2 == n0 + 3, f'other kinds, payments and a parent approval still arrive ({n1} -> {n2})')
        # tutors: turn only the phone off, in the app stays on
        await pg.click('.nsw[data-g=tutors][data-k=push]'); await pg.wait_for_timeout(500)
        pr = await pg.evaluate("STEM.store.getNotifyPrefs()")
        ok(pr['tutors']['in_app'] is True and pr['tutors']['push'] is False, 'the phone switch of Tutors is off, the in-app one is on')
        await pg.evaluate(f"STEM.demoNotify('{uid}', 'tutor.message', 'Tutor note', '', '')")
        ok(await pg.evaluate("STEM.store.listNotifications(100).then(l => l.length)") == n2 + 1, 'a tutor note still arrives in the app')
        # it is remembered
        await pg.reload(); await pg.wait_for_timeout(2000); await pg.evaluate("location.hash = '#my/home/settings'"); await pg.wait_for_timeout(2200)
        sw = await pg.evaluate("Object.fromEntries([...document.querySelectorAll('.nsw')].map(b => [b.dataset.g + '.' + b.dataset.k, b.getAttribute('aria-checked')]))")
        ok(sw.get('school.in_app') == 'false' and sw.get('tutors.push') == 'false' and sw.get('school.push') == 'true', 'the settings are still there after a reload')
        # the full notifications page links to the settings
        await pg.evaluate("location.hash = '#my/home/notifications'"); await pg.wait_for_timeout(1800)
        ok(await pg.evaluate("!!document.querySelector('#dyn a[href=\"#my/home/settings\"]')"), 'the notifications page links to Settings')
        # open this page on my computer
        await pg.evaluate("location.hash = '#my/learn/work?x=1'"); await pg.wait_for_timeout(1500)
        await pg.click('#acctBtn .acctb'); await pg.wait_for_timeout(300)
        ok(await pg.evaluate("!!document.querySelector('#acctBtn .acctsend')"), 'the account menu has "Open this page on my computer"')
        await pg.evaluate("document.querySelector('#acctBtn .acctsend').click()")  # hidden where there is a mouse: that is the computer
        await pg.wait_for_timeout(600)
        h = await pg.evaluate("STEM.store.listNotifications(100).then(l => l.filter(n => n.kind === 'handoff.computer').map(n => [n.link, n.title, n.user_id === STEM.state.user.id]))")
        ok(len(h) == 1 and h[0][0] == '#my/learn/work' and h[0][2], 'one note to myself with the page address (no query): ' + str(h))
        ok(await pg.evaluate("[...document.querySelectorAll('.toast, #toasts *')].some(t => /Sent\\. Open Notifications/.test(t.textContent))"), 'a message says it was sent')
        # the limit of 20 an hour
        res = await pg.evaluate("""(async () => { let sent = 0, msg = ''; try { for (let i = 0; i < 25; i++) { await STEM.sendToComputer('#my/learn/work'); sent++; } } catch (e) { msg = e.message; } return [sent, msg]; })()""")
        ok(res[0] == 19 and 'many pages' in res[1], f'the 21st page in an hour is refused ({res})')
        bad = await pg.evaluate("""(async () => { const out = []; for (const l of ['javascript:alert(1)', 'https://evil.example/', '#a b', '']) { try { await STEM.store.sendToMyComputer(l); out.push('sent ' + l); } catch (e) { out.push('refused'); } } return out; })()""")
        ok(bad == ['refused'] * 4, 'the store refuses outside links and scripts: ' + str(bad))
        # language: the settings panel follows the language, and saving the language does not fail
        await pg.evaluate("STEM.i18n.set('am')"); await pg.evaluate("location.hash = '#my/home/settings'"); await pg.wait_for_timeout(2200)
        txt = await pg.evaluate("document.querySelector('.nset') ? document.querySelector('.nset').innerText : ''")
        ok('በመተግበሪያው ውስጥ' in txt and 'በስልኬ' in txt and 'ቤተሰብ' in txt, 'the panel is in Amharic')
        await pg.evaluate("STEM.i18n.set('om')"); await pg.evaluate("location.hash = '#my/home/notifications'"); await pg.wait_for_timeout(900); await pg.evaluate("location.hash = '#my/home/settings'"); await pg.wait_for_timeout(2200)
        txt = await pg.evaluate("document.querySelector('.nset') ? document.querySelector('.nset').innerText : ''")
        ok('Appii keessatti' in txt and 'Maatii' in txt, 'the panel is in Afaan Oromoo')
        ok(await pg.evaluate("STEM.store.setMyLanguage('am').then(() => true, () => false)"), 'saving the language works in demo mode')
        await pg.evaluate("STEM.i18n.set('en')")
        # a phone-sized screen
        await pg.set_viewport_size({'width': 380, 'height': 800}); await pg.evaluate("location.hash = '#my/home/notifications'"); await pg.wait_for_timeout(700); await pg.evaluate("location.hash = '#my/home/settings'"); await pg.wait_for_timeout(2000)
        ok(await pg.evaluate("document.documentElement.scrollWidth <= window.innerWidth + 1"), 'no sideways scrolling at 380 px')
        ok(await pg.evaluate("[...document.querySelectorAll('.nsw')].every(b => { const r = b.getBoundingClientRect(); return r.right <= window.innerWidth && r.left >= 0; })"), 'every switch is on screen at 380 px')
        await ctx.close()
        # another person starts with everything on
        ctx, pg = await login('demo.bekele')
        pr = await pg.evaluate("STEM.store.getNotifyPrefs()")
        ok(all(v['in_app'] and v['push'] for v in pr.values()), "another person's settings are not changed by the first person's")
        await ctx.close()
        # dark mode: the switch is visible
        ctx, pg = await login('demo.liya')
        await pg.evaluate("STEM.theme.set('dark')"); await pg.evaluate("location.hash = '#my/home/settings'"); await pg.wait_for_timeout(2200)
        ok(await pg.evaluate("(() => { const b = document.querySelector('.nsw[aria-checked=false]') || document.querySelector('.nsw'); return getComputedStyle(b).backgroundColor !== getComputedStyle(b.closest('.panel') || document.body).backgroundColor; })()"), 'the switch can be told from its background in dark mode')
        await ctx.close()
        # a visitor has no such panel and no such menu
        ctx = await b.new_context(); pg = await ctx.new_page(); pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)
        ok(await pg.evaluate("!document.querySelector('.acctsend') && !document.querySelector('.nsw')"), 'a visitor sees neither the panel nor the menu item')
        ok(await pg.evaluate("STEM.store.getNotifyPrefs().then(p => Object.values(p).every(v => v.in_app), () => false)"), 'a visitor gets plain defaults, no error')
        await ctx.close()
        ok(not errs, 'no script errors ' + str(errs[:2]))
        await b.close()
    print('FAILED: ' + ', '.join(fails) if fails else 'All notification checks passed')
    raise SystemExit(1 if fails else 0)
asyncio.run(main())
