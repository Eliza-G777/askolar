# Theatre view: every built-in lab fills the screen, its picture stays in sight, one tab at a time beside it, and closing gives the page back. Demo mode.
# Run through apps/web/tests/e2e/run_all.py.
import os, asyncio
from playwright.async_api import async_playwright
from localonly import local_only
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
# opens each lab of the page in turn and measures it: a lab without a picture (balancing equations, dice) keeps one scrolling page
WALK = """async phone => { const out = [], wait = ms => new Promise(r => setTimeout(r, ms));
  for (const art of [...document.querySelectorAll('article.sim[id]')].filter(a => STEM.SIMS.some(s => s.id === a.id))) {
    STEM.labFocus.open(art);
    for (let i = 0; i < 80 && !(art.querySelector('.labtools') && (art.querySelector('.ftabs') || !art.querySelector('.fig'))); i++) await wait(50);
    await wait(60);
    const id = art.id, say = m => out.push(id + ': ' + m), st = art.querySelector('.fstage'); if (!st) { if (art.querySelector('.fig')) say('no picture found'); if (document.documentElement.scrollWidth > innerWidth) say('wider than the screen'); continue; }
    const p = st.getBoundingClientRect(), side = art.getBoundingClientRect(), fig = [...st.querySelectorAll('.fig'), st].filter(f => f.classList.contains('fig')).map(f => f.getBoundingClientRect()).sort((a, b) => b.height - a.height)[0];
    if (phone ? p.bottom > side.top + 1 : p.right > side.left + 1) say('the picture lies under the panel');
    if (side.bottom > innerHeight + 1) say('the panel runs below the screen');
    if (p.width < innerWidth * (phone ? .98 : .68) || p.height < innerHeight * (phone ? .44 : .8)) say(`the picture is small: ${Math.round(p.width)} x ${Math.round(p.height)}`);
    if (fig.height < p.height * .4 || fig.bottom > p.bottom + 1) say(`the drawing does not fit its place: ${Math.round(fig.height)} of ${Math.round(p.height)}`);
    if (art.scrollWidth > art.clientWidth + 1) say(`the panel is ${art.scrollWidth - art.clientWidth}px too wide`);
    const tools = art.querySelector('.labtools'); if (phone && tools.scrollWidth > tools.clientWidth + 1) say('a tool is cut off');
    for (const b of art.querySelectorAll('.ftabs button')) { b.click(); await wait(10); if (![...art.querySelectorAll('.panel, .kmis, .klog, .coach, .labproj')].some(x => x.offsetParent || x.getClientRects().length)) say(b.textContent + ' is empty'); if (art.scrollWidth > art.clientWidth + 1) say(b.textContent + ' is too wide'); }
    const run = STEM.activeSims.find(s => art.contains(s.__el)); if (run && run.__vis === false) say('it stopped');
  } STEM.labFocus.close(); return out; }"""


async def main():
    fails = []

    def check(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c:
            fails.append(m)

    async with async_playwright() as p:
        br = await p.chromium.launch()
        errs = []

        async def start(w, h, route):
            pg = await (await br.new_context(viewport={'width': w, 'height': h}, has_touch=w < 700, is_mobile=w < 700)).new_page()
            await local_only(pg, B)
            pg.on('pageerror', lambda e: errs.append(str(e)))
            await pg.goto(B + '#' + route)
            await pg.wait_for_selector('.labtools, .shut .labopen' if route in ('physics', 'chemistry', 'biology', 'math') else '.labtools', timeout=40000, state='attached')
            return pg

        for w, h in ((1366, 768), (390, 844)):
            pages = await asyncio.gather(*(start(w, h, s) for s in ('physics', 'chemistry', 'biology', 'math')))
            for s, pg in zip(('physics', 'chemistry', 'biology', 'math'), pages):
                bad = await pg.evaluate(WALK, w < 700)
                check(not bad, f'every {s} lab fits at {w} px{": " + "; ".join(bad) if bad else ""}')
                await pg.context.close()

        # ---------- the buttons, on a computer ----------
        pg = await start(1280, 800, 'nerve-muscle')
        art = pg.locator('#nerve-muscle')
        await art.locator('.focusBtn').click()
        check([await b.inner_text() for b in await art.locator('.ftabs button').all()] == ['Controls', 'Missions', 'Investigate', 'Data', 'Projects'], 'the tabs are the parts this lab has')
        check(await art.locator('.panel').is_visible() and not await art.locator('.kmis').is_visible() and not await art.locator('.klog').is_visible(), 'it opens on the controls alone')
        await art.locator('.ftabs [data-k=missions]').click()
        check(await art.locator('.kmis').is_visible() and await art.locator('.panel').is_visible() and not await art.locator('.klog').is_visible(), 'missions come with the controls they need')
        await pg.keyboard.press('ArrowRight')
        check(await art.locator('.coach').is_visible() and await art.locator('[data-k=investigate]').get_attribute('aria-selected') == 'true', 'the arrow keys move between tabs')
        await art.locator('.ftabs [data-k=data]').click()
        check(await art.locator('.klog').is_visible() and not await art.locator('.panel').is_visible() and not await art.locator('.coach').is_visible(), 'data shows the notebook alone')
        await pg.click('.fpic')
        box = await art.locator('.fstage').bounding_box()
        check(box['width'] >= 1279 and not await art.locator('.klog').is_visible() and await art.locator('.labtools .lc-pause').is_visible(), 'picture only: the picture is as wide as the screen, with its tools')
        await pg.click('.focusbar .fnext')
        await pg.wait_for_selector('article.focused .fstage')
        check(await pg.evaluate("document.body.classList.contains('labpic') && document.querySelector('article.focused').id !== 'nerve-muscle'"), 'the next lab keeps picture only')
        await pg.keyboard.press('Escape')
        check(await pg.evaluate("!document.querySelector('.focusbar, .ftabs, .fstage, .staged, .focused') && !document.body.matches('.labfocus, .labpic')"), 'Escape gives the whole page back')
        check(await art.locator('.klog').count() == 1 and await art.locator('header h3').is_visible(), 'and the lab is as it was')

        # ---------- a subject on a phone: a list, where nothing starts before it is asked for ----------
        pg = await start(390, 844, 'physics')
        await pg.wait_for_timeout(1200)
        n = await pg.evaluate("[document.querySelectorAll('.shut .labopen').length, STEM.state.labs.filter(l => l.subject_id === 'physics' && l.kind === 'builtin' && l.published).length, STEM.activeSims.length, document.querySelectorAll('.simbody canvas, .simbody svg').length]")
        check(n[0] == n[1] > 5 and n[2:] == [0, 0], f'a phone lists the labs of a subject and starts none of them {n}')
        last = pg.locator('.shut .labopen').last
        await last.scroll_into_view_if_needed(); await pg.wait_for_timeout(200); was, lab = await pg.evaluate('scrollY'), (await last.get_attribute('href'))[1:]
        await last.click(); await pg.wait_for_selector('article.focused .labtools', timeout=40000)
        check(await pg.evaluate("document.querySelector('article.focused').id") == lab and await pg.evaluate("location.hash") == '#' + lab, 'a tap opens that lab as its own screen')
        await pg.click('.focusbar .fexit'); await pg.wait_for_timeout(300)
        check(await pg.locator('#' + lab + ' .labopen').is_visible() and not await pg.locator('#' + lab + ' .simbody').is_visible(), 'closing it shows the list')
        await pg.locator('#' + lab + ' .labopen').click(); check(await pg.locator('article.focused .labtools').is_visible(), 'and the same lab opens again')
        await pg.go_back(); await pg.wait_for_timeout(1500); now = await pg.evaluate('scrollY')
        check(await pg.evaluate("location.hash") == '#physics' and not await pg.evaluate("document.body.classList.contains('labfocus')") and abs(now - was) < 900, f'Back returns to the place in the list ({was} and {now})')
        await pg.context.close()

        # ---------- a phone held sideways ----------
        pg = await start(844, 390, 'nerve-muscle')
        await pg.evaluate("STEM.labFocus.open(document.getElementById('nerve-muscle'))")
        box, side = await pg.locator('.fstage').bounding_box(), await pg.locator('#nerve-muscle').bounding_box()
        check(box['x'] + box['width'] <= side['x'] + 1 and box['height'] > 250, 'on a phone held sideways the panel is beside the picture')
        check(not errs, 'no page errors: ' + '; '.join(errs[:3]))
        await br.close()
    print(f'{len(fails)} problem(s)')
    raise SystemExit(1 if fails else 0)

asyncio.run(main())
