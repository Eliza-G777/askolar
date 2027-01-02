"""Lab quests (demo store): every version of every quest is checked against its real lab, the organizer makes versions, two people get different numbers,
readings and words are needed, and the score follows the answer.
    BRANA_URL=http://localhost:8080/ python apps/web/tests/e2e/regression_quests.py [folder for pictures]"""
import asyncio, os, sys
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8080/'); OUT = sys.argv[1] if len(sys.argv) > 1 else os.environ.get('SHOTS', ''); fails = []; errs = []
def check(ok, what, more=''):
    print(('ok    ' if ok else 'FAIL  ') + what + ('' if ok else f'  [{str(more)[:500]}]'), flush=True)
    if not ok: fails.append(what)
NOTE = 'I took readings at four voltages and worked out where the line crosses the goal.'

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch()
        async def page(w=1280, h=900, **k):
            c = await b.new_context(viewport={'width': w, 'height': h}, **k); g = await c.new_page(); g.on('pageerror', lambda e: errs.append(str(e)[:300])); await g.goto(B); await g.wait_for_function('()=>window.STEM&&STEM.current', timeout=40000); return g
        async def go(g, r, sel): await g.evaluate("r => { STEM.at.hash = r; }", r); await g.wait_for_selector(sel, state='attached', timeout=25000); await g.wait_for_timeout(250)
        async def as_(g, u, pw='demo1234'): await g.evaluate("a => STEM.store.signIn(a[0], a[1])", [u, pw]); await g.reload(); await g.wait_for_function('()=>window.STEM&&STEM.current&&STEM.state.user', timeout=40000)
        T = lambda g, s='#dyn': g.evaluate("s => [...document.querySelectorAll(s)].map(x => x.innerText).join(' | ')", s)
        async def shot(g, n):
            if OUT: os.makedirs(OUT, exist_ok=True); await g.screenshot(path=os.path.join(OUT, n + '.png'), full_page=True)

        async def formulas():
            g = await page(); await g.evaluate("STEM.arenaKit().then(() => STEM.loadScript('assets/js/space/arena-quests.js'))"); await g.wait_for_function('()=>window.STEM.arenaQuests', timeout=20000)
            r = await g.evaluate("""async () => { const out = {}; for (const lab of Object.keys(STEM.arenaQuests.QUESTS)) { const sim = await STEM.loadSim(lab); out[lab] = [];
                for (let i = 0; i < 4; i++) { const v = STEM.arenaQuests.make(lab, i + 1), g = v.given, box = document.createElement('div'); box.style.cssText = 'position:fixed;inset:0;z-index:9;background:#fff;overflow:auto'; document.body.append(box); const api = sim.mount(box) || {}; api.__el = box; STEM.activeSims = [api]; STEM.watchSims(STEM.activeSims);
                  g.locked.forEach(([s, x]) => { const e = box.querySelector(s); e.value = String(x); e.dispatchEvent(new Event('input', { bubbles: true })); e.dispatchEvent(new Event('change', { bubbles: true })); });
                  const f = box.querySelector(g.free.sel); f.step = 'any'; f.min = g.free.min; f.max = g.free.max; f.value = v.answer; f.dispatchEvent(new Event('input', { bubbles: true }));
                  if (lab === 'pendulum-energy') { box.querySelector('.rel').click(); for (let k = 0; k < 140 && !/\\d/.test(box.querySelector(g.read.sel).textContent); k++) await new Promise(r => setTimeout(r, 100)); }
                  else await new Promise(r => setTimeout(r, 1200));
                  out[lab].push({ goal: g.goal, answer: v.answer, tol: v.tolerance, shown: box.querySelector(g.read.sel).textContent, onstep: Math.abs(v.answer / g.free.step - Math.round(v.answer / g.free.step)) < .2 }); if (api.destroy) api.destroy(); box.remove(); } } return out; }""")
            for lab, rows in r.items():
                check(len(rows) == 4 and not any(x['onstep'] for x in rows), f'{lab}: the answer lies between two steps of the slider', rows)
                for x in rows:
                    import re
                    shown = float(re.search(r'-?\d+(?:\.\d+)?', x['shown'].replace(',', '.')).group(0)) if re.search(r'\d', x['shown']) else None
                    goal = [float(n) for n in re.findall(r'\d+(?:\.\d+)?', x['goal'])]
                    want = {'pendulum-energy': goal[1] if 'Moon' not in x['goal'] else goal[1], 'ohms-law': goal[1], 'forces-motion': goal[-1], 'optics-bench': goal[-1]}[lab]
                    ok = shown is not None and abs(shown - want) <= max(.1 * want, .05)
                    check(ok, f'{lab}: the lab shows what the goal says at the answer (shows {x["shown"]}, goal {want})', x)

        async def round_():
            g = await page(); await as_(g, 'elizabeth', 'admin123'); await go(g, 'my/challenges/organize/new', '.cedit'); await g.check('.cedit input[value=quest]')
            check(await g.locator('.cedit [name=lab_target]').is_hidden(), 'a quest asks for no target number')
            await g.fill('.cedit [name=title]', 'Lab quest week'); await g.select_option('.cedit [name=lab_id]', 'ohms-law'); await g.click('.cedit .btn.y'); await g.wait_for_selector('.aqmake', timeout=15000); cid = (await g.evaluate('STEM.at.hash')).split('/')[3]
            r = await g.evaluate("id => STEM.store.openRound(id).then(() => 'open', e => e.message)", cid); check('versions' in r.lower() or 'choose' in r.lower(), 'a quest without versions does not open', r)
            await g.fill('.aqn', '12'); await g.click('.aqmake'); await g.wait_for_function("() => /12 versions/.test(document.querySelector('.aebox .formmsg').textContent)"); await shot(g, 'quest-organizer-pc')
            r = await g.evaluate("id => STEM.store.openRound(id).then(() => 'open', e => e.message)", cid); check(r == 'open', 'then it opens', r)
            got = []
            for who in ('demo.liya', 'demo.biruk'):
                await as_(g, who); await go(g, 'competition/' + cid, '.cpband, .band'); await g.wait_for_timeout(1500); print('PAGE', (await T(g, '.cact'))[:300], (await T(g, '#dyn'))[:500].replace(chr(10), ' / '), flush=True); await g.click('.cjoin'); await g.wait_for_selector('.cact a[href$="/quest"]'); await g.click('.cact a[href$="/quest"]'); await g.wait_for_selector('.aqlab .split', timeout=30000)
                goal = await T(g, '.aqgoal'); got.append(goal); free = await g.evaluate("() => { const f = document.querySelector('.aqlab .v'); return [f.min, f.max, f.step, document.querySelector('.aqlab .r').disabled]; }")
                check(free[2] == '0.5' and free[3] is True, 'the free slider moves in steps and the mystery setting is locked', free)
                if who == 'demo.liya':
                    await g.click('.aqtake'); check('does not show' not in await T(g, '.aqmsg'), 'a reading is taken from the lab', await T(g, '.aqmsg'))
                    await g.fill('.aqsend [name=v]', '5'); await g.fill('.aqsend [name=note]', NOTE); await g.click('.aqsend .btn.y'); await g.wait_for_function("() => document.querySelector('.aqres').textContent.length > 12"); check('three readings' in await T(g, '.aqres'), 'one reading is not enough', await T(g, '.aqres'))
                    for v in ('2', '5', '8'):
                        await g.evaluate("v => { const f = document.querySelector('.aqlab .v'); f.value = v; f.dispatchEvent(new Event('input', { bubbles: true })); }", v); await g.click('.aqtake')
                    await g.fill('.aqsend [name=note]', 'short'); await g.click('.aqsend .btn.y'); await g.wait_for_function("() => /two sentences/.test(document.querySelector('.aqres').textContent)"); check(True, 'two sentences are needed')
                    await g.fill('.aqsend [name=note]', NOTE); await g.fill('.aqsend [name=v]', '9999'); await g.click('.aqsend .btn.y'); await g.wait_for_timeout(2500); print('RES', repr(await T(g, '.aqres')), repr(await T(g, '.aqmsg')), flush=True); await g.wait_for_function("() => /This try|Wait|tries|Take|Write|Type/.test(document.querySelector('.aqres').textContent)", timeout=8000); check('Not close' in await T(g, '.aqres'), 'a number far away scores nothing', await T(g, '.aqres'))
                    await shot(g, 'quest-pc')
                    await g.evaluate("async id => { const d = STEM.store._arena.S.db(); d.quest_answers.forEach(a => a.at = new Date(Date.now() - 6e4).toISOString()); STEM.store._arena.S.save(); }", cid)
                    mine = await g.evaluate("id => STEM.store.questMine(id).then(m => m.given.goal)", cid); check(mine == goal, 'the same person gets the same numbers again')
                    ans = await g.evaluate("id => { const d = STEM.store._arena.S.db(), g = d.quest_given[0]; return d.quest_versions.find(v => v.n === g.n).answer; }", cid)
                    await g.fill('.aqsend [name=v]', str(ans)); await g.click('.aqsend .btn.y'); await g.wait_for_function("() => /Right/.test(document.querySelector('.aqres').textContent)", timeout=8000); check('100 / 100' in await T(g, '.aqres'), 'the right number scores 100', await T(g, '.aqres'))
            check(got[0] != got[1], 'two people get different numbers', got)
            await g.set_viewport_size({'width': 360, 'height': 740}); await as_(g, 'demo.liya'); await go(g, 'competition/' + cid + '/quest', '.aqlab .split'); await g.wait_for_timeout(600)
            check(await g.evaluate("document.documentElement.scrollWidth - innerWidth") <= 0, 'the quest fits a phone'); await shot(g, 'quest-ph'); await g.context.close()
        names = [formulas, round_]; only = os.environ.get('ONLY', '').split(',') if os.environ.get('ONLY') else None
        for r, f in zip(await asyncio.gather(*[f() for f in names if not only or f.__name__ in only], return_exceptions=True), [f for f in names if not only or f.__name__ in only]):
            if isinstance(r, Exception): check(False, f.__name__ + ' stopped', str(r)[:900])
        await b.close()
    print('ERRORS', errs); print('FAILED: ' + '; '.join(fails) if fails else 'LAB QUEST PAGES PASSED'); sys.exit(1 if fails or errs else 0)
asyncio.run(main())
