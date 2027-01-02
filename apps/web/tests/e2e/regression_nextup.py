# Supademy 3.4, Phase 1 part (d): "Next up" at the top of each home. Run through apps/web/tests/e2e/run_all.py (demo mode).
# The live side of the store function is checked against a fake database by fixtures/nextup_live.cjs.
import os, asyncio, subprocess, pathlib
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
HERE = pathlib.Path(__file__).resolve().parent
async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    r = subprocess.run(['node', str(HERE / 'fixtures' / 'nextup_live.cjs')], capture_output=True, text=True, timeout=60)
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
        async def home(pg, hash_='#dashboard'):
            await pg.evaluate(f"location.hash = '{hash_}'"); await pg.wait_for_timeout(2600)

        # a visitor
        ctx = await b.new_context(); pg = await ctx.new_page(); await pg.goto(B); await pg.wait_for_timeout(1500)
        ok(await pg.evaluate("STEM.store.nextUp(6).then(l => l.length)") == 0 and await pg.locator('.nextup').count() == 0, 'a visitor has no list and no card')
        await ctx.close()

        # a student
        ctx, pg = await login('demo.liya'); await home(pg)
        ok(await pg.locator('.nextup').count() == 1, 'the student home has one Next up card')
        ok(await pg.evaluate("document.querySelector('.hmain').firstElementChild.classList.contains('nextup')"), 'it comes first in the main column')
        ok(await pg.evaluate("document.querySelector('.nextup h3 span').textContent") == 'Next up', 'it is titled Next up')
        ok(await pg.evaluate("document.querySelector('.hhero .hpick small').textContent") != 'Next on your list', 'the hero does not say the same thing the card says')
        ok(await pg.locator('.nextup .nuS').count() == 1, 'demo data says Sample')
        rows = await pg.evaluate("[...document.querySelectorAll('.nextup .nuw')].map(a => [a.tagName, a.getAttribute('href'), a.innerText.replace(/\\s+/g,' ').trim()])")
        ok(2 <= len(rows) <= 4 and all(r[0] == 'A' and r[1] and (r[1].startswith('#assignment-') or r[1].startswith('#lectures')) for r in rows), f'two to four rows, each a real link to work or a lecture: {len(rows)}')
        ok(any('Today' in r[2] or 'Tomorrow' in r[2] or 'Due' in r[2] or 'Overdue' in r[2] for r in rows), 'each row says when it is due: ' + ' | '.join(r[2][:60] for r in rows[:2]))
        items = await pg.evaluate("STEM.store.nextUp(20)")
        ok(all(i['kind'] in ('handin', 'lecture') for i in items) and items == sorted(items, key=lambda i: (i['weight'], i['due'] or '9', i['title'])), 'a student gets only hand-ins and lectures, in the same order as the database')
        ok(await pg.evaluate("document.querySelector('.nextup').getAttribute('aria-labelledby') === 'nuh' && !!document.getElementById('nuh')"), 'the card is labelled by its heading')
        first = rows[0][1]
        await pg.click('.nextup .nuw'); await pg.wait_for_timeout(1500)
        ok(await pg.evaluate("location.hash") == first, 'a tap opens the work: ' + first[:30])
        # how it looks when late, with an unsafe link, and with markup in a title
        html = await pg.evaluate("""STEM.nextUpHtml([
          { kind: 'handin', title: 'Late one', detail: 'Maths', due: new Date(Date.now() - 3 * 864e5).toISOString(), link: '#assignment-abc' },
          { kind: 'handin', title: 'Odd one', detail: '', due: null, link: 'https://evil.example/steal' },
          { kind: 'handin', title: '<img src=x onerror=window.__pwned=1>', detail: '<b>x</b>', due: null, link: '#assignment-def' },
          { kind: 'mark', n: 5, link: '#my/academy/assignments' }, { kind: 'request', n: 1, link: '#my/tutors/requests' }, { kind: 'absent', title: 'Liya T.', link: '#my/family' },
          { kind: 'absent', link: '#my/family' }, { kind: 'lecture', title: 'Forces', detail: 'Physics', due: new Date().toISOString(), link: '#lectures/2026-01-05' }, null, {}])""")
        ok('nuw late' in html and 'Overdue' in html, 'a late hand-in is marked Overdue and styled late')
        ok('evil.example' not in html and html.count('href=') == 7, f'a link that is not one of the site\'s own pages is not a link ({html.count("href=")} links of 8 rows)')
        ok('<img' not in html and '&lt;img' in html and '&lt;b&gt;' in html, 'a title or detail with markup is escaped')
        ok('5</span> <span>hand-ins to mark' in html and '1 new request' in html and 'Liya T.</span> <span>absent today' in html and 'Your child</span> <span>absent today' in html, 'teacher, tutor and parent lines read well, singular and plural')
        ok(await pg.evaluate("window.__pwned") is None, 'nothing in a title can run')
        ok(await pg.evaluate("STEM.nextUpHtml([]) === '' && STEM.nextUpHtml(null) === '' && STEM.nextUpHtml([{}]) === ''"), 'an empty list gives no card at all')

        # the same card on a phone: no sideways scroll, comfortable rows
        await ctx.close()
        ctx, pg = await login('demo.liya', 380, 800); await home(pg)
        ok(await pg.evaluate("document.documentElement.scrollWidth <= window.innerWidth + 1"), 'at 380 px nothing scrolls sideways')
        ok(await pg.evaluate("[...document.querySelectorAll('.nextup .nuw')].every(a => a.getBoundingClientRect().height >= 44)"), 'at 380 px every row is at least 44 px tall')
        await ctx.close()

        # a teacher, a tutor, a parent
        ctx, pg = await login('demo.bekele'); await home(pg)
        # the first lines of a teacher's home say it, once: no second count beside it under "Next up"
        t = await pg.evaluate("(document.querySelector('.hhero.teach')||{}).innerText || ''")
        ok('to mark' in t and await pg.evaluate("document.querySelector('.hhero.teach .hbtn').getAttribute('href')") == '#my/academy/marking' and not await pg.evaluate("/to mark/.test((document.querySelector('.hmain > .nextup')||{}).innerText || '')"), 'the teacher sees work to mark, once, linking to the marking list: ' + t.replace('\n', ' | ')[:60])
        await ctx.close()
        ctx, pg = await login('demo.tutor'); await home(pg, '#my/tutors')
        t = await pg.evaluate("(document.querySelector('.nextup')||{}).innerText || ''")
        ok('new request' in t and await pg.locator('.nexta:not(.tavail)').count() == 0, 'the tutor sees new requests, and the older Next box gives way: ' + t.replace('\n', ' | ')[:60])
        await ctx.close()
        ctx, pg = await login('demo.tigist'); await home(pg, '#my/family')
        ok(await pg.locator('.nextup').count() == 0, 'a parent with no absence today has no card')
        await pg.evaluate("""(async () => { const f = await STEM.store.myFamily(), d = STEM.store._space.db(), now = new Date(), day = now.getFullYear() + '-' + String(now.getMonth() + 1).padStart(2, '0') + '-' + String(now.getDate()).padStart(2, '0');
          d.attendance = d.attendance || []; d.attendance.push({ id: 'x1', section_id: 'x', user_id: f.children[0].id, day, status: 'absent' }); })()""")
        await home(pg, '#my/home/space'); await home(pg, '#my/family')
        t = await pg.evaluate("(document.querySelector('.nextup')||{}).innerText || ''")
        ok('absent today' in t, 'after the child is marked absent, the parent is told: ' + t.replace('\n', ' | ')[:70])
        # another person's absence is never shown: nobody else's child, and not yesterday's
        n = await pg.evaluate("""(async () => { const d = STEM.store._space.db(); d.attendance.push({ id: 'x2', section_id: 'x', user_id: 'someone-else', day: '2020-01-01', status: 'absent' }); return (await STEM.store.nextUp(20)).length; })()""")
        ok(n == 1, f'only the linked child, only today ({n} line)')
        await ctx.close()

        # the languages
        ctx, pg = await login('demo.liya'); await home(pg)
        await pg.evaluate("STEM.i18n.set('am')"); await pg.wait_for_timeout(800)
        t = await pg.evaluate("document.querySelector('.nextup').innerText")
        ok('ቀጣይ ተግባሮች' in t and 'ናሙና' in t and any(w in t for w in ('ዛሬ', 'ነገ', 'ጊዜው አልፏል', 'የሚያበቃው')), 'in Amharic: ' + t.replace('\n', ' | ')[:70])
        await pg.evaluate("STEM.i18n.set('om')"); await pg.wait_for_timeout(800)
        t = await pg.evaluate("document.querySelector('.nextup').innerText")
        ok('Kan itti aanu' in t and 'Fakkeenya' in t, 'in Afaan Oromoo: ' + t.replace('\n', ' | ')[:70])
        await pg.evaluate("STEM.i18n.set('en')")
        await ctx.close()
        ok(not errs, 'no script errors ' + str(errs[:2]))
        await b.close()
    print('\nAll next up checks passed' if not fails else f'\n{len(fails)} next up check(s) failed')
    raise SystemExit(1 if fails else 0)
asyncio.run(main())
