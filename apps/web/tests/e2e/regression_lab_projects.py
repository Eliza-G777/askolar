# Projects in any lab: save what is on the screen, open it again as it was, list it for the school or not, and share it by link. Demo mode, one browser for all the people.
# Run through apps/web/tests/e2e/run_all.py.
import os, asyncio
from playwright.async_api import async_playwright
from localonly import local_only
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
LAB = '#pendulum-energy'
RANGES = "[...document.querySelectorAll('#pendulum-energy .simbody input[type=range]')].map(i => i.value)"
# in every lab: what is saved now, put back after the settings moved, must read the same again
ROUND = """async () => { const out = [], wait = ms => new Promise(r => setTimeout(r, ms));
  for (const art of [...document.querySelectorAll('article.sim[id]')].filter(a => STEM.SIMS.some(s => s.id === a.id))) {
    if (art.classList.contains('shut')) STEM.labFocus.open(art); else art.scrollIntoView(); for (let i = 0; i < 120 && !art.querySelector('.labproj'); i++) await wait(50);
    const d = art.querySelector('.labproj'), say = m => out.push(art.id + ': ' + m); if (!d) { say('no projects part'); continue; }
    const studio = !!art.querySelector('.simbody .kproj'); d.open = true; await wait(10);
    if (!d.querySelector('.lpideas li')) say('no ideas'); if (document.documentElement.scrollWidth > innerWidth + 1) say('wider than the screen');
    if (studio) { if (d.querySelector('.kproj')) say('two save bars'); d.open = false; continue; }
    const box = art.querySelector('.simbody'), T = STEM.labProjects, was = T.read(box);
    box.querySelectorAll('input[type=range]').forEach(i => { i.value = +i.value > (+i.min + +i.max) / 2 ? i.min : i.max; i.dispatchEvent(new Event('input', { bubbles: true })); i.dispatchEvent(new Event('change', { bubbles: true })); });
    await wait(30); T.write(box, was); await wait(30); const now = T.read(box);
    for (const k in was.set) if (String(now.set[k]) !== String(was.set[k])) say(`${k} came back as ${now.set[k]}, not ${was.set[k]}`);
    if (JSON.stringify(now.picked) !== JSON.stringify(was.picked)) say('the chosen buttons changed');
    d.open = false; } return out; }"""


async def main():
    fails = []

    def check(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c:
            fails.append(m)

    async with async_playwright() as p:
        br = await p.chromium.launch()
        errs = []
        ctx = await br.new_context(viewport={'width': 1280, 'height': 900})
        await ctx.grant_permissions(['clipboard-read', 'clipboard-write'])
        pg = await ctx.new_page()
        await local_only(pg, B)
        pg.on('pageerror', lambda e: errs.append(str(e)))

        async def who(user):
            await pg.goto(B + '#home')
            await pg.wait_for_function('window.STEM && STEM.store && STEM.store.mode === "demo"', timeout=40000)
            await pg.evaluate('STEM.store.signOut()')
            if user:
                await pg.goto(B + '#login')
                await pg.fill('form.login [name=u]', user)
                await pg.fill('form.login [name=p]', 'demo1234')
                await pg.click('form.login button[type=submit]')
                await pg.wait_for_function('STEM.state.user', timeout=20000)

        async def lab(route='pendulum-energy'):
            await pg.goto(B + '#home')
            await pg.goto(B + '#' + route)
            await pg.wait_for_selector(LAB + ' .labproj', timeout=40000, state='attached')
            return pg.locator(LAB)

        # a visitor sees the ideas and is asked to log in to save
        await who(None)
        art = await lab()
        await art.locator('.projBtn').click()
        check(await art.locator('.lpideas li').count() >= 2 and await art.locator('.labproj .ksave').count() == 0 and await art.locator('.labproj a[href="#login"]').count() == 1, 'a visitor sees ideas and a way to log in')

        # a student saves the settings of an ordinary lab, first as a draft
        await who('demo.liya')
        art = await lab()
        fresh = await pg.evaluate(RANGES)
        await pg.evaluate("document.querySelectorAll('#pendulum-energy .simbody input[type=range]').forEach(i => { i.value = i.max; i.dispatchEvent(new Event('input', { bubbles: true })); })")
        mine = await pg.evaluate(RANGES)
        check(mine != fresh, 'the settings were moved')
        await art.locator('.projBtn').click()
        await art.locator('.labproj .ksave').click()
        await pg.fill('.stackform [name=title]', 'A clock from string')
        await pg.fill('.stackform [name=notes]', 'One swing takes two seconds.')
        check(not await pg.is_checked('.stackform [name=pub]') and not await pg.is_checked('.stackform [name=listed]'), 'nothing is shared unless the student chooses it')
        await pg.click('.stackform button.y')
        await art.locator('.lplists li').first.wait_for()
        check('A clock from string' in await art.locator('.lplists').inner_text() and 'Draft' in await art.locator('.lplists').inner_text(), 'the lab lists it as a draft')
        row = await pg.evaluate("STEM.store.listProjects().then(l => l.find(p => p.title === 'A clock from string'))")
        if not row:   # seen once on GitHub (27 December 2026) and never here: say what the store holds, so that the cause can be found
            print('FAIL the saved project is not in my projects:', await pg.evaluate('''async () => { const s = STEM.store, t = l => l.map(p => [p.title, p.updated_at]), read = t(await s.listProjects()); STEM.forgetReads();
              return JSON.stringify({ user: STEM.state.user && STEM.state.user.username, now: new Date().toISOString(), read, asked_again: t(await s.listProjects()), lab: t(await s.labProjects('pendulum-energy')) }); }'''))
            raise SystemExit(1)
        check(row['kind'] == 'lab' and row['lab_id'] == 'pendulum-energy' and row['data'].get('pic', '').startswith('data:image/jpeg;base64,') and len(row['data'].get('read', [])) > 0, 'it keeps its lab, a picture and the readings')
        pid = row['id']

        # its page, and back into the lab as it was
        await pg.goto(B + '#project-' + pid)
        await pg.wait_for_selector('.projview')
        check(await pg.locator('.projpic').count() == 1 and 'pendulum' in (await pg.locator('.projview .eyebrow').inner_text()).lower() and await pg.locator('.pshare').count() == 0, 'its page shows the lab and the picture; a draft has no share button')
        await pg.click('.projview .open')
        await pg.wait_for_selector(LAB + ' .labproj[open]', timeout=40000)
        check(await pg.evaluate(RANGES) == mine, 'opening it puts the settings back')
        check('A clock from string' in await art.locator('.labproj .kpinfo').inner_text(), 'and goes on with the same project')

        # a schoolmate sees nothing of a draft; once listed, the work and a first name and initial
        await who('demo.natnael')
        art = await lab()
        await art.locator('.projBtn').click()
        await art.locator('.lplists h4').first.wait_for()
        check('A clock from string' not in await art.locator('.lplists').inner_text() and await pg.evaluate(f"STEM.store.getProject('{pid}')") is None, 'a schoolmate cannot see a draft')
        await who('demo.liya')
        await pg.evaluate(f"STEM.store.getProject('{pid}').then(p => STEM.store.saveProject({{ id: p.id, kind: p.kind, title: p.title, notes: p.notes, data: p.data, is_public: false, lab_id: p.lab_id, listed: true }}))")
        full = await pg.evaluate('STEM.state.user.full_name')
        await who('demo.natnael')
        art = await lab()
        await art.locator('.projBtn').click()
        await art.locator('.lplists li').first.wait_for()
        seen = await art.locator('.lplists').inner_text()
        short = full.split()[0] + ' ' + full.split()[1][0] + '.'
        check('A clock from string' in seen and short in seen and full not in seen, f'listed, a schoolmate sees it by first name and initial: {short}')
        await pg.goto(B + '#project-' + pid)
        await pg.wait_for_selector('.projview')
        text = await pg.locator('.projview').inner_text()
        check(short in text and full not in text and await pg.locator('.punlist').count() == 0, 'so does its page, and a schoolmate cannot take it off')
        await who('demo.bethel')
        check(await pg.evaluate(f"STEM.store.getProject('{pid}')") is None and await pg.evaluate("STEM.store.labProjects('pendulum-energy').then(l => l.length)") == 0, 'another school sees nothing')
        await who(None)
        check(await pg.evaluate(f"STEM.store.getProject('{pid}')") is None, 'nor does a visitor')

        # the teacher can take it off the list, and only off the list
        await who('demo.bekele')
        await pg.goto(B + '#project-' + pid)
        await pg.wait_for_selector('.punlist')
        await pg.click('.punlist')
        await pg.wait_for_selector('.punlist', state='detached')
        await who('demo.natnael')
        check(await pg.evaluate(f"STEM.store.getProject('{pid}')") is None, 'the teacher can take it off the school list')
        await who('demo.liya')
        check(await pg.evaluate(f"STEM.store.getProject('{pid}').then(p => !!p && !p.listed)"), 'the student still has it')

        # shared by link: anyone may open it, still without the full name
        await pg.evaluate(f"STEM.store.getProject('{pid}').then(p => STEM.store.saveProject({{ id: p.id, kind: p.kind, title: p.title, notes: p.notes, data: p.data, is_public: true, lab_id: p.lab_id, listed: false }}))")
        await pg.goto(B + '#my/labs/allprojects')
        await pg.wait_for_selector('table')
        check('A clock from string' in await pg.locator('table').first.inner_text(), 'My projects lists it with its lab')
        await who(None)
        await pg.goto(B + '#project-' + pid)
        await pg.wait_for_selector('.projview')
        text = await pg.locator('.projview').inner_text()
        check(short in text and full not in text and await pg.locator('.pshare').count() == 1, 'a visitor with the link sees the work, a short name and a share button')

        # every lab: ideas, one save bar, and settings that come back; on a phone it fits
        for w, h, route in ((1280, 900, 'physics'), (1280, 900, 'chemistry'), (1280, 900, 'biology'), (1280, 900, 'math'), (380, 760, 'physics')):
            page = await (await br.new_context(viewport={'width': w, 'height': h})).new_page()
            await local_only(page, B)
            page.on('pageerror', lambda e: errs.append(str(e)))
            await page.goto(B + '#' + route)
            await page.wait_for_selector('.labproj' if w > 700 else '.labopen', timeout=40000, state='attached')   # on a phone each lab opens as its own screen
            bad = await page.evaluate(ROUND)
            check(not bad, f'{route} at {w}: every lab keeps its settings' + (': ' + '; '.join(bad) if bad else ''))
            await page.context.close()
        check(not errs, 'no script errors' + (': ' + '; '.join(errs[:4]) if errs else ''))
        await br.close()
    print(f'{len(fails)} problems')
    raise SystemExit(1 if fails else 0)

asyncio.run(main())
