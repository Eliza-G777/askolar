# Supademy 3.4, Phase 1: the phone bar is the same five places for each kind of person, in the same order
# (Home first, Me last), with badges for waiting work. Run through apps/web/tests/e2e/run_all.py.
import os, re, asyncio, pathlib
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
BARS = {
    'visitor': (None, ['Home', 'Learn', 'Labs', 'Tutors', 'Sign in']),
    'student': ('demo.liya', ['Home', 'Learn', 'Labs', 'Tutors', 'Me']),
    'parent': ('demo.tigist', ['Home', 'Family', 'Tutors', 'School', 'Me']),
    'teacher': ('demo.bekele', ['Home', 'Classes', 'Marking', 'School', 'Me']),
    'tutor': ('demo.tutor', ['Home', 'Requests', 'Schedule', 'Messages', 'Me']),
    'school admin': ('demo.almaz', ['Home', 'People', 'Notices', 'Reports', 'Me']),
}
async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch(); errs = []
        async def open_as(user):
            ctx = await b.new_context(viewport={'width': 380, 'height': 800}); pg = await ctx.new_page(); pg.on('pageerror', lambda e: errs.append(str(e)))
            await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1600)
            if user:
                await pg.goto(B + '#login'); await pg.wait_for_timeout(1000)
                await pg.fill('form.login [name=u]', user); await pg.fill('form.login [name=p]', 'demo1234'); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(2600)
                await pg.evaluate("location.hash = '#dashboard'")
            else:
                await pg.goto(B + '#home')
            await pg.wait_for_timeout(1800)
            return ctx, pg
        for role, (user, want) in BARS.items():
            ctx, pg = await open_as(user)
            tabs = await pg.evaluate("[...document.querySelectorAll('#tabbar a span')].map(a => a.textContent.trim())")
            ok(tabs == want, f'{role}: the phone bar is {", ".join(want)} (got {", ".join(tabs)})')
            ok(await pg.locator('#tabbar a').count() == 5, f'{role}: five places')
            ok(tabs[0] == 'Home' and (tabs[-1] in ('Me', 'Sign in') if role != 'visitor' else tabs[-1] == 'Sign in'), f'{role}: Home is first and Me is last')
            hrefs = await pg.evaluate("[...document.querySelectorAll('#tabbar a')].map(a => a.getAttribute('href'))")
            ok(all(h and h.startswith('#') for h in hrefs), f'{role}: every place is a real link: ' + ', '.join(hrefs))
            ok(await pg.evaluate("document.documentElement.scrollWidth <= window.innerWidth + 1"), f'{role}: nothing scrolls sideways at 380 px')
            small = await pg.evaluate("[...document.querySelectorAll('#tabbar a')].filter(a => a.getBoundingClientRect().height < 44).length")
            ok(small == 0, f'{role}: every place is at least 44 px tall')
            names = await pg.evaluate("[...document.querySelectorAll('#tabbar a span')].map(a => a.textContent.trim().split(/\\s+/).length)")
            ok(max(names) <= 2, f'{role}: every label is one short word (two at most for "Sign in")')
            bell = await pg.evaluate("(() => { const b = document.querySelector('#bellBtn, header.top .bell'); return !!b && b.getBoundingClientRect().width > 0 })()")
            ok(bell == (user is not None), f'{role}: the bell is in the top bar' + ('' if user else ' only after signing in (visitors have none)'))
            cur = await pg.evaluate("(document.querySelector('#tabbar [aria-current=page] span')||{}).textContent||''")
            ok(cur.strip() == 'Home', f'{role}: Home is marked on the landing page ({cur.strip()})')
            if role == 'student':
                badge = await pg.evaluate("(document.querySelector('#tabbar a[data-key=academy] .tbadge, #tabbar a:nth-child(2) .tbadge')||{}).textContent||''")
                ok(badge.strip().isdigit() and int(badge) >= 1, f'student: the Learn place shows how many pieces of work are waiting ({badge})')
                lab = await pg.evaluate("(document.querySelector('#tabbar a:nth-child(2)')||{}).getAttribute('aria-label')")
                ok(lab and 'waiting' in lab, f'student: the badge is read out for screen readers ({lab})')
            if role == 'teacher':
                badge = await pg.evaluate("(document.querySelector('#tabbar a:nth-child(3) .tbadge')||{}).textContent||''")
                ok(badge.strip().isdigit() and int(badge) >= 1, f'teacher: Marking shows how much is waiting to be marked ({badge})')
            if role == 'tutor':
                badge = await pg.evaluate("(document.querySelector('#tabbar a:nth-child(2) .tbadge')||{}).textContent||''")
                ok(badge.strip().isdigit() and int(badge) >= 1, f'tutor: Requests shows how many are waiting ({badge})')
                lit = "(document.querySelector('#tabbar [aria-current=page] span')||{}).textContent||''"
                await pg.click('#tabbar a:nth-child(4)'); await pg.wait_for_selector('.tchats .tsend textarea')
                await pg.fill('.tchats .tsend textarea', 'See you on Tuesday'); await pg.click('.tchats .tsend button'); await pg.wait_for_function("() => document.querySelector('.tthread')?.innerText.includes('See you on Tuesday')")
                ok(await pg.evaluate(lit) == 'Messages', 'tutor: Messages opens the conversations, ready to write')
                await pg.evaluate("location.hash = 'my/tutors/courses'"); await pg.wait_for_timeout(700); ok(await pg.evaluate(lit) == '', 'tutor: My courses lights no other place')
            if role in ('parent', 'school admin', 'visitor'):
                ok(await pg.locator('#tabbar .tbadge').count() == 0, f'{role}: no badge when nothing is waiting')
            # the same five places in Amharic and Afaan Oromoo: one word each, from the phone bar's own table
            table = await pg.evaluate("STEM.tabLabels")
            for lang, i in (('am', 1), ('om', 2)):
                await pg.evaluate(f"STEM.i18n.set('{lang}')"); await pg.wait_for_timeout(500)
                tabs = await pg.evaluate("[...document.querySelectorAll('#tabbar a span')].map(a => a.textContent.trim())")
                exp = [table[en][i] for en in want]
                ok(tabs == exp and all(t and not re.search(r'\s', t) for t in tabs), f'{role}, {lang}: five one-word labels ({", ".join(tabs)})')
                ok(await pg.evaluate("document.documentElement.scrollWidth <= window.innerWidth + 1"), f'{role}, {lang}: nothing scrolls sideways')
            await pg.evaluate("STEM.i18n.set('en')")
            await ctx.close()
        # tapping a place goes there
        ctx, pg = await open_as('demo.liya')
        await pg.click('#tabbar a:nth-child(4)'); await pg.wait_for_timeout(1400)
        ok('tutors' in pg.url.lower(), 'student: the Tutors place opens Tutors: ' + pg.url.split('#')[-1])
        cur = await pg.evaluate("(document.querySelector('#tabbar [aria-current=page] span')||{}).textContent||''")
        ok(cur.strip() == 'Tutors', f'student: and marks it ({cur.strip()})')
        await pg.click('#tabbar a:nth-child(4)'); await pg.wait_for_timeout(700)
        ok(await pg.evaluate("document.body.classList.contains('sideopen')"), 'student: tapping the place you are already in opens its menu')
        await ctx.close()
        # the app's labels are the same words (apps/mobile/lib/i18n.dart, the `bar...` keys)
        ctx, pg = await open_as(None)
        table = await pg.evaluate("STEM.tabLabels"); waiting = await pg.evaluate("STEM.tabWaiting")
        dart = (pathlib.Path(__file__).resolve().parents[4] / 'apps' / 'mobile' / 'lib' / 'i18n.dart').read_text(encoding='utf-8')
        rows = re.findall(r"'bar(?!Waiting)([A-Za-z]+)': \{Lang\.en: '([^']*)', Lang\.am: '([^']*)', Lang\.om: [\"']([^\"']*)[\"']\}", dart)
        ok(len(rows) == len(table) == 16, f'the app and the website both have 16 phone bar labels ({len(rows)}, {len(table)})')
        ok(all((table.get(en) or [])[:3] == [en, am, om] for _, en, am, om in rows), 'every label is the same word in the app and on the website: ' + ', '.join(en for _, en, am, om in rows if (table.get(en) or [])[:3] != [en, am, om]))
        swahili = dict(re.findall(r"^  '([^']*)': '([^']*)',$", (pathlib.Path(__file__).resolve().parents[4] / 'apps' / 'mobile' / 'lib' / 'words_sw.dart').read_text(encoding='utf-8'), re.M))
        differ = [en for en, row in list(table.items()) + [(waiting[0], waiting)] if swahili.get(en) != row[3]]
        ok(not differ, f'and in Swahili too {differ}')
        w = re.search(r"'barWaiting': \{Lang\.en: '([^']*)', Lang\.am: '([^']*)', Lang\.om: '([^']*)'\}", dart)
        ok(bool(w) and list(w.groups()) == waiting[:3], 'and so is the word "waiting" read out with a badge')
        await ctx.close()
        await b.close()
        ok(not errs, 'no script errors' + ('' if not errs else ': ' + errs[0][:120]))
    print(('\nFAILED: ' + str(len(fails))) if fails else '\nall phone bar checks pass')
    raise SystemExit(1 if fails else 0)
asyncio.run(main())
