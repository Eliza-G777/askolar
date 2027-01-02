"""The code arena (demo store): the front door with today's problem, trying a problem without an account and keeping the work through the log-in,
Run and Send, hints, solutions of others, a code round with a provisional score, the judge's final check in a closed frame, and the organizer's page.
Programs are in JavaScript, which needs no download; one Python program runs too when the internet is there.
    BRANA_URL=http://localhost:8080/ python apps/web/tests/e2e/regression_code_arena.py [folder for pictures]"""
import asyncio, os, sys
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8080/'); OUT = sys.argv[1] if len(sys.argv) > 1 else os.environ.get('SHOTS', ''); fails = []; errs = []
def check(ok, what, more=''):
    print(('ok    ' if ok else 'FAIL  ') + what + ('' if ok else f'  [{str(more)[:400]}]'), flush=True)
    if not ok: fails.append(what)
STAIRS = 'const n = Number(prompt("how many?"));\nfor (let i = 1; i <= n; i++) console.log(" ".repeat(n - i) + "#".repeat(i));'

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(); pages = []
        async def page(w=1280, h=900, **k):
            c = await b.new_context(viewport={'width': w, 'height': h}, **k); g = await c.new_page(); pages.append(g); g.on('pageerror', lambda e: errs.append(str(e)[:300])); await g.goto(B); await g.wait_for_function('()=>window.STEM&&STEM.current', timeout=40000); return g
        async def go(g, r, sel): await g.evaluate("r => { STEM.at.hash = r; }", r); await g.wait_for_selector(sel, state='attached', timeout=25000); await g.wait_for_timeout(250)
        async def as_(g, u, pw='demo1234'): await g.evaluate("a => STEM.store.signIn(a[0], a[1])", [u, pw]); await g.reload(); await g.wait_for_function('()=>window.STEM&&STEM.current&&STEM.state.user', timeout=40000)
        T = lambda g, s='#dyn': g.evaluate("s => [...document.querySelectorAll(s)].map(x => x.innerText).join(' | ')", s)
        async def shot(g, n, full=True):
            if OUT: os.makedirs(OUT, exist_ok=True); await g.screenshot(path=os.path.join(OUT, n + '.png'), full_page=full)
        async def write(g, code): await g.fill('.acwrite .codebox textarea', code)
        async def run(g, btn='.acrun'): await g.click(btn); await g.wait_for_function("() => document.querySelector('.acstop').hidden && !document.querySelector('.acrun').disabled && document.querySelector('.acout').children.length", timeout=30000)
        SMALL = "[...document.querySelectorAll('#dyn *')].filter(e => e.offsetParent && [...e.childNodes].some(n => n.nodeType === 3 && n.data.trim()) && !e.closest('.vh') && parseFloat(getComputedStyle(e).fontSize) < 12.99).map(e => e.className + ': ' + e.textContent.trim().slice(0, 30))"
        WIDE = "document.documentElement.scrollWidth - innerWidth"

        async def visitor():
            g = await page(); check(await g.evaluate("!STEM.arenaCode && !STEM.ARENA_PROBLEMS && !STEM.arenaHome"), 'the arena is not part of the first visit')
            await go(g, 'competitions', '.ahome .kcard'); await g.wait_for_selector('.frquiz .btn'); check('Today’s problem' in await T(g, '.ahday') and await g.locator('.ahgo .btn[href^="#competitions/code/"]').count() == 1, 'the front door has a problem for today')
            check(await g.locator('.ahday .btn.y').count() == 1 and await g.locator('#ah-list .clist .kcard').count() >= 3 and await g.locator('.ahwins li').count() > 1, 'the open competitions and the winners are on the same page'); await shot(g, 'home-pc')
            check(await g.evaluate("(() => { const t = STEM.arenaCode.today, ids = new Set(); let ok = true; for (let i = 0; i < 70; i++) { const p = t(new Date(2027, 0, 4 + i, 12)), wd = (i % 7); ok = ok && p.level === (wd < 3 ? 1 : wd < 6 ? 2 : 3); ids.add(p.id); } return ok && ids.size; })()") >= 20, 'the problem of the day is easy on Monday, hard on Sunday, and changes')
            await go(g, 'competitions/code', '.aclist li'); check(await g.locator('.aclist li').count() == 30, 'all thirty problems are in the list'); await shot(g, 'list-pc')
            await g.select_option('[data-l]', '3'); check(await g.locator('.aclist li').count() == 7, 'the level narrows the list')
            await go(g, 'competitions/code/hash-stairs', '.acdesk'); await g.click('.aclang [data-k=javascript]'); check('prompt()' in await g.input_value('.codebox textarea'), 'the starting code reads the input')
            await write(g, 'const n = Number(prompt());\nconsole.log("#".repeat(n));'); await run(g); t = await T(g, '.acres'); check('not yet' in t and 'Expected' in t and 'Yours' in t, 'after Run each example shows what was expected and what came out', t); check('right' in t, 'and one of them is right', t)
            await write(g, 'let x = ;'); await run(g); check('SyntaxError' in await T(g, '.acerr'), 'a mistake is shown in words', await T(g, '.acout'))
            await write(g, 'console.log("a");\nfoo();'); await run(g); check('line 2' in await T(g, '.acerr'), 'with the number of the line', await T(g, '.acout'))
            await write(g, 'while (true) {}'); await g.click('.acrun'); await g.wait_for_timeout(600); await g.click('.acwrite .acstop'); await g.wait_for_function("() => document.querySelector('.acstop').hidden"); check(True, 'a program without an end can be stopped')
            await g.click('.achint'); await g.click('.achint'); check(await g.locator('.achints li').count() == 2, 'hints come one at a time')
            await write(g, STAIRS); await run(g); check('All examples are right' in await T(g, '.acout'), 'all examples are right, and the words inside prompt() do not count', await T(g, '.acout')); await shot(g, 'problem-pc')
            await g.click('.acsend'); await g.wait_for_selector('.acsay a[href="#login"]'); check('account' in await T(g, '.acsay'), 'sending asks a visitor for an account')
            await g.click('.acsay a[href="#login"]'); await g.wait_for_selector('form.login [name=u]'); await g.fill('form.login [name=u]', 'demo.selam'); await g.fill('form.login [name=p]', 'demo1234'); await g.click('form.login button[type=submit]')
            await g.wait_for_selector('.acdesk', timeout=20000); check('hash-stairs' in await g.evaluate('STEM.at.hash') and await g.input_value('.codebox textarea') == STAIRS, 'after the log-in the person is back at the problem with the program still there', await g.evaluate('STEM.at.hash'))
            await g.click('.acsend'); await g.wait_for_selector('.acsay h3'); check('Solved' in await T(g, '.acsay h3') and 'How you worked' in await T(g, '.acsay'), 'the program passes', await T(g, '.acout')); await g.wait_for_selector('.acshare')
            await g.check('.acshare'); await g.wait_for_timeout(200); check(await g.locator('.acafter .btn.y').count() == 1, 'the next problem is offered'); await shot(g, 'solved-pc')
            await as_(g, 'demo.biruk'); await go(g, 'competitions/code/hash-stairs', '.acdesk'); check(await g.locator('.acsol').count() == 0, 'nobody sees solutions before solving'); await g.click('.aclang [data-k=javascript]'); await write(g, STAIRS); await g.click('.acsend'); await g.wait_for_selector('.acsol details')
            check('Selam' in await T(g, '.acsol summary') and 'Demo-Tesfaye' not in await T(g, '.acsol'), 'a solution that was shown carries a short name', await T(g, '.acsol')); await g.click('.acsol summary'); await g.click('.acthank'); await g.wait_for_timeout(200); check('Marked as helpful' in await T(g, '.acthank'), 'and can be thanked')
            await go(g, 'competitions/code', '.aclist li'); check(await g.locator('.acmark.ok').count() == 1 and '1 solved' in await T(g, '.acmeta'), 'the list shows what is solved'); await g.context.close()

        async def rnd():
            g = await page(); await as_(g, 'demo.liya'); await go(g, 'competition/code-weekend', '.centry'); t = await T(g, '#cpp-overview'); check('No AI' in t, 'the round says what is allowed', t)
            await g.click('.cjoin'); await g.wait_for_selector('.cact a[href$="/code"]'); check('3 problems' in await T(g, '.cact'), 'the entry leads to the problems', await T(g, '.cact')); await g.click('.cact a[href$="/code"]'); await g.wait_for_selector('.acdesk')
            check(await g.locator('.acsteps a').count() == 3 and ':' in await T(g, '.acclock') and await g.locator('.achints').count() == 0, 'three problems, a clock and no hints', await T(g, '.acmeta')); await shot(g, 'round-pc')
            await g.click('.aclang [data-k=javascript]'); await write(g, 'const [a, b, c] = [1, 2, 3].map(() => +prompt());\nlet saved = "safe"; try { saved = localStorage.length + " found"; } catch (e) {}\nconsole.log(saved === "safe" ? a * b - c : saved);'); await g.click('.acsend'); await g.wait_for_selector('.acsay h3'); check('score for now: 100' in await T(g, '.acsay'), 'the score is a first result', await T(g, '.acsay'))
            await g.click('.acsteps li:nth-child(2) a'); await g.wait_for_function("() => document.querySelector('.acsteps li:nth-child(2) a[aria-current]')"); await g.click('.aclang [data-k=javascript]')
            await write(g, 'const n = +prompt(), m = prompt();\nconsole.log({ "1|5": 1, "3|9 2 1": 1, "5|1 2 3 4 5": 5 }[n + "|" + m] || 0);'); await g.click('.acsend'); await g.wait_for_selector('.acsay h3'); check('Solved' in await T(g, '.acsay h3'), 'a program that only knows some answers looks right at first', await T(g, '.acsay'))
            await go(g, 'competitions', '#ah-mine li'); check('Code Weekend' in await T(g, '#ah-mine'), 'the front door lists my entries'); await shot(g, 'home-mine-pc')
            # the end, and the judge
            await g.evaluate("(() => { const d = STEM.store._space.db(), c = d.competitions.find(x => x.id === 'code-weekend'); c.ends_at = new Date(Date.now() - 6e4).toISOString(); STEM.store._space.save(); })()")
            await as_(g, 'elizabeth', 'admin123'); r = await g.evaluate("STEM.arenaKit().then(() => STEM.store.publishCompetition('code-weekend')).then(() => 'published', e => e.message)"); check('final check first' in r, 'the results wait for the final check', r)
            await go(g, 'competition/code-weekend', '.cact a[href$="/final"]'); await g.click('.cact a[href$="/final"]'); await g.wait_for_selector('.acgo'); check('Selam' not in await T(g) and 'E-' in await T(g, '.acfin td'), 'the judge sees references, not names')
            await g.click('.acgo'); await g.wait_for_function("() => /Done|wrong|could not/i.test(document.querySelector('.acwait').textContent)", timeout=60000); t = await T(g, '.acwait'); check('Done' in t, 'every program ran again', t); await shot(g, 'final-pc')
            f = await g.evaluate("STEM.store.arenaFinalQueue('code-weekend').then(l => l.map(x => [x.problem, x.code.includes('safe') ? 'mine' : x.code.includes('1|5') ? 'cheat' : '', x.final_passed, x.final_total]))"); mine = next(x for x in f if x[1] == 'mine'); cheat = next(x for x in f if x[1] == 'cheat')
            check(mine[2] == mine[3] == 5, 'an honest program keeps its score, and found nothing of the page it could read', mine); check(cheat[2] == 3, 'one that only knew some answers loses', cheat)
            check(await g.evaluate("(() => { const f = document.querySelector('iframe[sandbox]'); return f && f.getAttribute('sandbox') === 'allow-scripts' && !f.contentDocument; })()"), 'programs of others ran in a closed frame')
            r = await g.evaluate("STEM.store.publishCompetition('code-weekend').then(() => 'published', e => e.message)"); check(r == 'published', 'then the results can be published', r); await g.context.close()

        async def organizer():
            g = await page(); await as_(g, 'elizabeth', 'admin123'); await go(g, 'my/challenges/organize/new', '.cedit'); await g.check('.cedit input[value=code]'); await g.fill('.cedit [name=title]', 'Night code'); await g.click('.cedit .btn.y'); await g.wait_for_selector('.aeq .ti', timeout=15000); cid = (await g.evaluate('STEM.at.hash')).split('/')[3]
            await g.select_option('.aerule', 'say'); r = await g.evaluate("id => STEM.store.openRound(id).then(() => 'open', e => e.message)", cid); check('at least one problem' in r, 'a round without problems does not open', r)
            await g.fill('.aeq .ti', 'Twice'); await g.fill('.aeq .st', 'Double the number.'); await g.fill('.aeq .wi', 'One number.'); await g.fill('.aeq .wo', 'The double.'); await g.fill('.aet[data-k=ex] .in', '4'); await g.fill('.aet[data-k=tests] .in', '21'); await g.click('.aesol summary'); await g.fill('.aeq .so', 'console.log(2 * prompt())'); await g.select_option('.aeq .sl', 'javascript'); await g.click('.aefill')
            await g.wait_for_function("() => document.querySelector('.aet[data-k=tests] .out').value === '42'"); check(await g.input_value('.aet[data-k=ex] .out') == '8', 'the organizer\'s own program fills in the answers'); await g.click('.aesave'); await g.wait_for_selector('.aerm'); await shot(g, 'organizer-pc')
            r = await g.evaluate("id => STEM.store.openRound(id).then(() => 'open', e => e.message)", cid); check(r == 'open', 'then it opens', r); await as_(g, 'demo.selam'); await g.evaluate("STEM.arenaKit()"); r = await g.evaluate("async id => [await STEM.store.arenaRound(id), await STEM.store.arenaProblems(id)].map(x => x.length).join()", cid); check(r == '0,0', 'nobody reads its problems before they start', r); await g.context.close()

        async def phone():
            g = await page(360, 740, is_mobile=True, has_touch=True)
            for r, sel, n in (('competitions', '.ahome .kcard', 'home-ph'), ('competitions/code', '.aclist li', 'list-ph'), ('competitions/code/warmest-day', '.acdesk', 'problem-ph')):
                await go(g, r, sel); await g.wait_for_timeout(500); check(await g.evaluate(WIDE) <= 0, f'{r}: fits a phone', await g.evaluate(WIDE)); s = await g.evaluate(SMALL); check(not s, f'{r}: no text under 13 px', s[:6]); await shot(g, n)
            await g.evaluate("STEM.i18n.set ? STEM.i18n.set('am') : 0"); await g.reload(); await g.wait_for_selector('.acdesk', timeout=20000); await g.wait_for_timeout(900)
            check('Send' not in (await T(g, '.acsend')) and 'English' not in (await T(g, '.acread .note')), 'the desk speaks Amharic', [await T(g, '.acsend'), await T(g, '.acread .note')]); await shot(g, 'problem-am-ph'); await g.context.close()

        async def python():
            g = await page(); net = await g.evaluate("fetch('https://cdn.jsdelivr.net/pyodide/v0.26.4/full/pyodide-lock.json', { method: 'HEAD' }).then(r => r.ok, () => false)")
            if not net: print('skip  Python: no internet here'); await g.context.close(); return
            await go(g, 'competitions/code/warmest-day', '.acdesk'); await write(g, 'n = int(input("days? "))\nt = list(map(int, input().split()))\nprint(max(t), t.index(max(t)) + 1)'); await g.click('.acrun'); await g.wait_for_selector('.acres, .acsay', timeout=90000); check('All examples are right' in await T(g, '.acout'), 'a Python program runs too', await T(g, '.acout'))
            await write(g, 'print(1)\nprint(nothing)'); await run(g); check('NameError' in await T(g, '.acerr') and 'line 2' in await T(g, '.acerr'), 'and its mistakes have a line', await T(g, '.acerr')); await g.context.close()

        names = [visitor, rnd, organizer, phone, python]; only = os.environ.get('ONLY', '').split(',') if os.environ.get('ONLY') else None
        for r, f in zip(await asyncio.gather(*[f() for f in names if not only or f.__name__ in only], return_exceptions=True), [f for f in names if not only or f.__name__ in only]):
            if isinstance(r, Exception): check(False, f.__name__ + ' stopped', str(r)[:900])
        if any('stopped' in x for x in fails):       # what the open pages showed, to find the reason
            for g in pages:
                try: print('PAGE', g.url, (await T(g))[-700:].replace('\n', ' / '))
                except Exception: pass
        await b.close()
    print('ERRORS', errs); print('FAILED: ' + '; '.join(fails) if fails else 'CODE ARENA PAGES PASSED'); sys.exit(1 if fails or errs else 0)
asyncio.run(main())
