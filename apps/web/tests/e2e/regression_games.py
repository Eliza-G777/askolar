"""Mind games (demo store): the list, each of the six games plays five rounds with an answer and a reason, the daily five is the same for two people and ends with That is all for today, and the switches for sound and celebration work.
    BRANA_URL=http://localhost:8080/ python apps/web/tests/e2e/regression_games.py [folder for pictures]"""
import asyncio, os, sys
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8080/'); OUT = sys.argv[1] if len(sys.argv) > 1 else os.environ.get('SHOTS', ''); fails = []; errs = []
def check(ok, what, more=''):
    print(('ok    ' if ok else 'FAIL  ') + what + ('' if ok else f'  [{str(more)[:500]}]'), flush=True)
    if not ok: fails.append(what)
STORY = 'I built a small water filter from sand, gravel and charcoal, and tested it with muddy water.'
CODE = '<h1 id=x>Hello</h1><script>document.getElementById("x").textContent = "Ran: " + (typeof localStorage) ; try { parent.document.title = "hacked"; } catch (e) {}; fetch("https://example.org/").catch(() => {});</script>'

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(); c = await b.new_context(viewport={'width': 1280, 'height': 900}); g = await c.new_page(); g.on('pageerror', lambda e: errs.append(str(e)[:300]))
        await g.goto(B); await g.wait_for_function('()=>window.STEM&&STEM.current', timeout=40000)
        async def go(r, sel): await g.evaluate("r => { STEM.at.hash = r; }", r); await g.wait_for_selector(sel, state='attached', timeout=25000); await g.wait_for_timeout(300)
        async def as_(u, pw='demo1234'): await g.evaluate("a => STEM.store.signIn(a[0], a[1]).catch(() => STEM.store.signIn(a[0], 'student123'))", [u, pw]); await g.reload(); await g.wait_for_function('()=>window.STEM&&STEM.current&&STEM.state.user', timeout=40000)
        T = lambda s='#dyn': g.evaluate("s => [...document.querySelectorAll(s)].map(x => x.innerText).join(' | ')", s)
        async def shot(n):
            if OUT: os.makedirs(OUT, exist_ok=True); await g.screenshot(path=os.path.join(OUT, n + '.png'), full_page=True)
        await as_('elizabeth', 'admin123'); await go('my/challenges/organize/new', '.cedit'); await g.check('.cedit input[value=project]'); await g.fill('.cedit [name=title]', 'Talk week'); await g.click('.cedit .btn.y'); await g.wait_for_function("() => /organize\\/[0-9a-z-]{8,}/.test(STEM.at.hash)", timeout=15000)
        await go('games', '.gpage'); await g.wait_for_selector('.glist li', timeout=15000); check(await g.locator('.glist li').count() == 6, 'six games are listed'); check('smarter' in await T('.gpage') and 'do not say so' in await T('.gpage'), 'the page says what the research says', await T('.gpage'))
        for gid in ['reach', 'balance', 'estimate', 'graphs', 'prints', 'grid']:
            await go('games/' + gid, '.gplay'); ok = 0
            for k in range(5):
                await g.wait_for_selector('.gplay', timeout=10000)
                if gid == 'estimate': await g.wait_for_selector('.gplay input.gi', timeout=8000)
                await g.wait_for_selector('.gplay select[data-i], .gplay .gnums, .gplay button[data-k], .gplay input', timeout=8000); await g.evaluate("""() => { const P = document.querySelector('.gplay'); if (P.querySelector('select[data-i]')) { P.querySelectorAll('select').forEach((x, i) => { x.value = String(i); }); P.querySelector('.gcheck').click(); } else if (P.querySelector('.gnums')) { P.querySelectorAll('.gnums button')[0].click(); P.querySelector('.gops button').click(); const n = [...P.querySelectorAll('.gnums button')].find(b => !b.disabled); if (n) n.click(); P.querySelector('.gcheck').click(); } else if (P.querySelector('button[data-k]')) P.querySelector('button[data-k]').click(); else { const i = P.querySelector('input'); i.value = '1'; (i.form || P.querySelector('form')).requestSubmit(); } }""")
                await g.wait_for_selector('.gfb', timeout=8000); check('The answer is' in await T('.gfb') or 'Yes!' in await T('.gfb'), f'{gid} round {k + 1} answers with a reason', await T('.gfb')) if k == 0 else None
                await g.click('.gnext'); 
            await g.wait_for_selector('.gagain', timeout=8000); check('of 5' in await T('.gbig'), f'{gid}: five rounds and a result', await T('.gbig'))
        # the daily five: the same for two people, ends with That is all for today
        first = await g.evaluate("() => STEM.games.dailySpecs('2027-03-05').map(s => s.id + ':' + s.seed).join()"); await as_('demo.liya'); second = await g.evaluate("() => STEM.games.dailySpecs('2027-03-05').map(s => s.id + ':' + s.seed).join()"); check(first == second, 'the daily five is the same for everybody on a day', first)
        await go('games', '.gdaily'); await g.click('.gdaily')
        for k in range(5):
            await g.wait_for_selector('.gplay', timeout=8000); await g.wait_for_timeout(300)
            r = await g.evaluate("""() => { const P = document.querySelector('.gplay'); const s = P.querySelector('select[data-i]'); if (s) { P.querySelectorAll('select').forEach((x, i) => { x.value = String(i); }); P.querySelector('.gcheck').click(); return 'grid'; } if (P.querySelector('.gnums')) { P.querySelectorAll('.gnums button')[0].click(); P.querySelector('.gops button').click(); [...P.querySelectorAll('.gnums button')].find(b => !b.disabled).click(); P.querySelector('.gcheck').click(); return 'reach'; } if (P.querySelector('button[data-k]')) { P.querySelector('button[data-k]').click(); return 'graphs'; } const f = P.querySelector('form'); if (f) { P.querySelector('input').value = '1'; f.requestSubmit(); return 'form'; } return 'wait'; }""")
            if r == 'wait': await g.wait_for_selector('.gplay input.gi', timeout=8000); await g.evaluate("() => { const P = document.querySelector('.gplay'); P.querySelector('input').value = '1'; P.querySelector('form').requestSubmit(); }")
            await g.wait_for_selector('.gnext', timeout=8000); await g.click('.gnext')
        await g.wait_for_selector('.gcard h2', timeout=8000); check('That is all for today' in await T('.gm'), 'the daily five ends with That is all for today', await T('.gm'))
        await go('games', '.gpage'); await g.reload(); await g.wait_for_selector('.gpage', timeout=15000); check('That is all for today' in await T('.gpage'), 'and it stays done on this device today', await T('.gpage'))
        await g.check('.gsnd'); check(await g.evaluate("() => STEM.sound.on"), 'the sound switch turns sound on'); await g.uncheck('.gsnd'); await g.uncheck('.gcel'); check(await g.evaluate("() => STEM.games.fx.cele") is False, 'the celebration switch turns it off')
        await g.set_viewport_size({'width': 360, 'height': 740}); await go('games/reach', '.gplay'); check(await g.evaluate("document.documentElement.scrollWidth - innerWidth") <= 0, 'a game fits a phone'); await shot('game-ph')

        # class against class
        await g.evaluate("""() => STEM.arenaKit().then(() => { const S = STEM.store._arena.S, d = S.db(), u = n => d.users.find(x => x.username === n); const sid = (d.schools[0] || {}).id || null; d.classes = d.classes || []; d.class_members = d.class_members || [];
          d.classes.push({ id: 'cls-games', name: 'Grade 7B', owner_id: u('demo.almaz').id, school_id: sid, archived: false }); d.class_members.push({ class_id: 'cls-games', user_id: u('demo.almaz').id, role: 'teacher' });
          const kids = d.users.filter(x => x.role === 'student').slice(0, 5); window.__kids = kids.map(k => k.username); kids.forEach(k => d.class_members.push({ class_id: 'cls-games', user_id: k.id, role: 'student' })); S.save(); })""")
        kids = await g.evaluate("() => window.__kids"); check(len(kids) == 5, 'five pupils are in the class', kids)
        await as_('demo.liya'); r = await g.evaluate("() => STEM.arenaKit().then(() => STEM.arenaCodeStore().startClassRound('cls-games')).then(() => 'started', e => e.message)"); check('teacher' in r, 'a pupil cannot start a round', r)
        await as_('demo.almaz'); await go('games/class', '.gcls'); await g.select_option('.gcls [name=c]', 'cls-games'); await g.click('.gcls .btn.y'); await g.wait_for_selector('.gboard .gbig', timeout=8000); code = (await T('.gboard [data-noi18n]')).strip(); check(len(code) == 6, 'the teacher gets a code for the board', code)
        for k in kids[:4]:
            await as_(k); r = await g.evaluate("c => STEM.arenaKit().then(() => STEM.arenaCodeStore().sendClassScore(c, 60)).then(() => 'sent', e => e.message)", code); check(r == 'sent', 'a pupil sends points: ' + k, r)
        await as_(kids[4]); await go('games/join', '.gpage form'); await g.fill('.gpage [name=code]', code); await g.click('.gpage form .btn.y')
        for i in range(5):
            await g.wait_for_selector('.gplay', timeout=8000); await g.wait_for_timeout(300)
            await g.wait_for_selector('.gplay select[data-i], .gplay .gnums, .gplay button[data-k], .gplay input', timeout=8000); await g.evaluate("""() => { const P = document.querySelector('.gplay'); if (P.querySelector('select[data-i]')) { P.querySelectorAll('select').forEach((x, i) => { x.value = String(i); }); P.querySelector('.gcheck').click(); return; } if (P.querySelector('.gnums')) { P.querySelectorAll('.gnums button')[0].click(); P.querySelector('.gops button').click(); [...P.querySelectorAll('.gnums button')].find(b => !b.disabled).click(); P.querySelector('.gcheck').click(); return; } if (P.querySelector('button[data-k]')) { P.querySelector('button[data-k]').click(); return; } P.querySelector('input').value = '1'; P.querySelector('form').requestSubmit(); }""")
            await g.wait_for_selector('.gnext', timeout=8000); await g.click('.gnext')
        await g.wait_for_selector('.gcard h2', timeout=8000); await g.wait_for_timeout(500)
        await as_('demo.almaz'); await go('games/class', '.gcls'); r = await g.evaluate("c => STEM.arenaCodeStore().classRoundBoard(c)", code); check(r and r['players'] == 5 and r['total'] >= 240 and 'user' not in str(r).lower(), 'the board has five players and a class total, no names', r)
        await g.evaluate("""() => { const S = STEM.store._arena.S, d = S.db(); d.class_rounds.forEach(r => { r.starts_at = new Date(Date.now() - 3600e3).toISOString(); r.ends_at = new Date(Date.now() - 3000e3).toISOString(); }); S.save(); }""")
        await go('games/cup', '.gpage'); await g.wait_for_timeout(600); t = await T('.gpage'); check('Schools this season' in t and ('Grade 7B' in t or 'No class has played' in t), 'the cups page opens', t[:300])
        await go('games', '.glist'); await shot('games-ph')
        await b.close()
    print('ERRORS', errs); print('FAILED: ' + '; '.join(fails) if fails else 'GAMES PASSED'); sys.exit(1 if fails or errs else 0)
asyncio.run(main())
