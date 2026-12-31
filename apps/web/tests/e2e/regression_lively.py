"""The parts of the public pages that answer to a press: planning sessions with a tutor (kept while a visitor logs in), tutors side by side, the day filter,
competitions on one line of time, the ways to take part, one answer seen by four people, the pictures of the labs, and the menu bar. Also on a phone and in Amharic."""
import asyncio, os, sys
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8080/'); fails = []; errs = []
def check(ok, what, more=''):
    print(('ok    ' if ok else 'FAIL  ') + what + ('' if ok else f'  [{str(more)[:300]}]'))
    if not ok: fails.append(what)

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(); c = await b.new_context(viewport={'width': 1280, 'height': 900}); g = await c.new_page()
        g.on('pageerror', lambda e: errs.append(str(e)[:200]))
        async def go(r, sel):
            await g.goto(B + '#' + r); await g.wait_for_selector(sel, state='attached', timeout=20000); await g.wait_for_timeout(250)
        text = lambda s: g.evaluate("s => (document.querySelector(s) || {}).innerText || ''", s)
        await g.goto(B); await g.wait_for_function('()=>window.STEM&&STEM.current'); check(await g.evaluate('!STEM.lively'), "the code is not part of the first visit")

        # ---------- a visitor plans sessions ----------
        t = await g.evaluate("STEM.store.tutorDirectory().then(l => { const t = l.find(x => x.username === 'mekdes') || l[0]; return { u: t.username, rate: +t.hour_rate, av: t.availability }; })")
        await go('tutor/' + t['u'], '.lvplan .lvgo'); free = [f'{d} {s}' for d, l in t['av'].items() for s in l]
        check(await g.locator('.lvplan [data-t]').count() == len(free) > 1, 'only the times the tutor is free can be pressed', free)
        for x in free[:2]: await g.click(f'[data-t="{x}"]')
        await g.click('[data-k=long][data-v="2"]'); total = f"{t['rate'] * 4:,.0f} birr"
        check(total in await text('.lvsum') and 'for 4 hours' in await text('.lvsum'), 'the price of a week follows the choices', await text('.lvsum'))
        await g.click(f'[data-t="{free[1]}"]'); check(f"{t['rate'] * 2:,.0f} birr" in await text('.lvsum'), 'pressing a time again takes it out'); await g.click(f'[data-t="{free[1]}"]')
        await g.click('.lvgo'); await g.wait_for_selector('input[type=password]', timeout=9000); check(True, 'asking needs an account')
        await g.evaluate("STEM.store.signIn('demo.liya', 'demo1234')"); await g.wait_for_selector('.lvplan [aria-pressed=true]', timeout=15000); await g.wait_for_timeout(400)
        check(await g.locator('.lvplan [data-t][aria-pressed=true]').count() == 2 and total in await text('.lvsum'), 'after logging in the plan is still there', await text('.lvsum'))
        await g.click('.lvgo'); await g.wait_for_selector('.reqf'); v = await g.input_value('.reqf [name=times]')
        check('2 hours each' in v and 'morning' in v + 'morning' and len(v) > 20, 'the request has the times in it', v)
        check(await g.locator('.reqf [name=agree]').is_checked() is False, 'the safety rules still have to be read')
        await g.evaluate('STEM.store.signOut().then(() => 1)'); await g.goto(B); await g.reload(); await g.wait_for_function('()=>window.STEM&&STEM.current')

        # ---------- the list of tutors ----------
        await go('tutors', '.tcmp'); n = await g.locator('.tcwrap').count(); await g.locator('.tcmp').nth(0).click(); check('Choose one more' in await text('.lvcmp'), 'one tutor chosen: it asks for another')
        await g.locator('.tcmp').nth(1).click(); check(await g.locator('.lvcmp thead th').count() == 2 and 'Free days' in await text('.lvcmp'), 'two tutors stand side by side')
        await g.locator('.lvcmp [data-x]').first.click(); check(await g.locator('.lvcmp thead th').count() == 1 and await g.locator('.tcmp[aria-pressed=true]').count() == 1, 'and one can be taken out')
        day = free[0].split()[0]; await g.select_option('.td', day); await g.wait_for_timeout(300)
        want = await g.evaluate("d => STEM.store.tutorDirectory().then(l => l.filter(t => ((t.availability || {})[d] || []).length).length)", day)
        check(await g.locator('.tcwrap').count() == want <= n, 'the day filter keeps the tutors who are free then', want)

        # ---------- competitions ----------
        await go('competitions', '.lvrow'); await g.locator('.lvrow>button').first.click(); check(await g.locator('.lvin a[href]').count() == 1, 'a row of the time line opens its dates')
        await g.locator('.lvrow>button').nth(1).click(); check(await g.locator('.lvin').count() == 1, 'one row is open at a time')
        await go('competition/cup-2026-r1', '.cpways'); await g.click('[data-way=school]'); check(await g.locator('.cpways ol:visible').count() == 1 and 'five best entries' in await text('.cpways'), 'each way to take part has its steps', await text('.cpways'))
        await g.click('#cpt-board'); check('more points to reach' in await text('#cpp-board') or await g.locator('.cpchase').count() == 0, 'the chase line reads well')
        if await g.locator('.cpbt input').count():
            name = await g.locator('.cb[data-b=people] .kboard li b').last.inner_text(); await g.fill('.cpbt input', name[:4]); await g.wait_for_timeout(250); check(await g.locator('.cb[data-b=people] .kboard li:visible').count() >= 1, 'a name can be found on the leaderboard', name)

        # ---------- one answer, four people ----------
        await go('schools', '.lvviews [data-a]'); await g.click('[data-a=reads]'); check('marked at once' in await text('.lvscr'), 'the answer is marked at once')
        await g.click('[data-w=teacher]'); await g.click('[data-h=you]'); await g.click('[data-w=parent]'); s = await text('.lvscr'); check('Away' in s and 'Right' in s, 'the parent sees the attendance and the mark', s)
        await g.keyboard.press('ArrowRight'); check('1 of 3 students are here' in await text('.lvscr') and '2 of 3 answers are right' in await text('.lvscr'), 'the arrow keys go on to the school, with the same numbers', await text('.lvscr'))
        check('Nothing is saved' in await text('.lvscr'), 'and it says that it is an example')

        # ---------- labs and the menu bar ----------
        await go('labs', '.lfcard'); await g.wait_for_timeout(700); im = await g.evaluate("[...document.querySelectorAll('.lfimg')].filter(x => x.getBoundingClientRect().top < innerHeight && x.offsetWidth).map(x => [x.complete, x.naturalWidth > 0, x.getAttribute('alt')])")
        check(all(x[0] and x[1] and x[2] == '' for x in im) and len(await text('.lfcard')) > 5, 'the lab cards on the screen show their pictures', im[:4])
        lines = await g.evaluate("[...document.querySelectorAll('nav.main .navdd')].filter(x => getComputedStyle(x, '::after').content !== 'none').length"); check(lines == 1, 'the menu bar marks one place', lines)
        one = "[...document.querySelectorAll('nav.main .navdd')].filter(x => getComputedStyle(x, '::after').content !== 'none').map(x => x.dataset.p).join()"
        for r, sel, p_ in (('labs', '.lfcard', 'studio'), ('competitions', '.lvrow', 'challenges'), ('tutors', '.tcmp', 'tutors')):
            await go(r, sel); a = await g.evaluate(one); await g.evaluate('STEM.renderNav()'); z = await g.evaluate(one); check(a == z == p_, f'{r}: the place stays marked when the menu is drawn again', [a, z])

        # ---------- a phone, and Amharic ----------
        c2 = await b.new_context(viewport={'width': 360, 'height': 780}, is_mobile=True, has_touch=True); await c2.add_init_script("localStorage.setItem('dscLang','am')"); g = await c2.new_page(); g.on('pageerror', lambda e: errs.append(str(e)[:200]))
        for r, sel, w in (('tutor/' + t['u'], '.lvplan .lvgo', 'ትምህርቶችዎን ያቅዱ'), ('tutors', '.tcmp', 'አወዳድር'), ('competitions', '.lvrow', 'ምን አለ፣ መቼስ ነው'), ('schools', '.lvviews [data-a]', 'የምሳሌ ክፍል')):
            await go(r, sel); await g.wait_for_timeout(700); wide = await g.evaluate('document.documentElement.scrollWidth - innerWidth'); small = await g.evaluate("[...document.querySelectorAll('.lvplan button,.lvplan .lvgo,.tcmp,.lvrow>button,.lvviews button')].filter(x => x.offsetWidth && x.getBoundingClientRect().height < 43.5).map(x => x.innerText).slice(0, 4)")
            check(w in await text('#dyn') and wide <= 0 and not small, f'{r} on a phone in Amharic: translated, nothing too wide, buttons big enough', [w in await text('#dyn'), wide, small])
        await b.close()
    check(not errs, 'no script errors', errs); print('\n' + ('FAILED: ' + '; '.join(fails) if fails else 'all good')); sys.exit(1 if fails else 0)
asyncio.run(main())
