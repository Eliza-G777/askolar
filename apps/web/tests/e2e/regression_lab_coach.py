# The investigation beside every lab (predict, test, explain, data notebook, classroom tools). Demo mode.
# Run through apps/web/tests/e2e/run_all.py.
import os, asyncio
from playwright.async_api import async_playwright
from localonly import local_only
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
OUT = os.environ.get('SHOTS')


async def investigate(lab):
    # on a phone a linked lab opens in the theatre view, where Investigate is a tab
    tab = lab.locator('.ftabs [data-k=investigate]')
    await (tab if await tab.count() else lab.locator('.lc-go')).click()


async def main():
    fails = []

    def check(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c:
            fails.append(m)

    async with async_playwright() as p:
        br = await p.chromium.launch()
        errs = []

        async def new(width):
            pg = await br.new_page(viewport={'width': width, 'height': 800})
            await local_only(pg, B)
            pg.on('pageerror', lambda e: errs.append(str(e)))
            return pg

        # ---------- every lab has a lesson and the tools ----------
        pg = await new(1280)
        total, missing = 0, []
        for subject in ['physics', 'chemistry', 'biology', 'math']:
            await pg.goto(B + '#' + subject)
            await pg.wait_for_function("document.querySelectorAll('#dyn article.sim .simbody').length > 0 && document.querySelector('#dyn .labtools')", timeout=40000)
            await pg.evaluate("""async () => { for (const a of document.querySelectorAll('#dyn article.sim')) { a.scrollIntoView({ block: 'start', behavior: 'instant' }); await new Promise(r => setTimeout(r, 250)); } }""")   # a lab starts when it comes near the screen
            await pg.wait_for_timeout(800)
            n, bare = await pg.evaluate("""() => { const all = [...document.querySelectorAll('#dyn article.sim')].filter(a => a.querySelector('.simbody'));
                return [all.length, all.filter(a => !a.querySelector('.labtools .lc-go')).map(a => a.id)]; }""")
            total += n
            missing += bare
        check(total >= 29 and not missing, f'all {total} built-in labs offer the investigation {missing}')
        complete = await pg.evaluate("""() => STEM.SIMS.filter(s => { const l = STEM.LESSONS[s.id];
            return !l || l.a.length !== 3 || !(l.r >= 0 && l.r < 3) || l.steps.length < 3 || !l.q || !l.why || !l.ask || !l.life; }).map(s => s.id)""")
        check(not complete, f'every lab has a full lesson {complete}')
        await pg.close()

        # ---------- predict, test, explain on a phone ----------
        pg = await new(380)
        await pg.goto(B + '#ohms-law')
        await pg.wait_for_selector('#ohms-law .labtools', timeout=40000, state='attached')
        lab = pg.locator('#ohms-law')

        async def volts(v):
            await lab.locator('input[type=range]').nth(1).evaluate('(i, v) => { i.value = v; i.dispatchEvent(new Event("input", {bubbles: true})) }', v)
            await pg.wait_for_timeout(250)

        await investigate(lab)
        check(await lab.locator('.coach').is_visible(), 'Investigate opens the guide')
        check(await lab.locator('.lc-lock').is_disabled(), 'a prediction cannot be locked before choosing')
        await lab.locator('.lc-opts label').nth(0).click()
        await lab.locator('.lc-lock').click()
        check(await lab.locator('.lc-rec').is_visible(), 'locking the prediction moves on to the test')
        await volts('2')
        await lab.locator('.lc-rec').click()
        await volts('8')
        await lab.locator('.lc-note').fill('=four times')
        await lab.locator('.lc-rec').click()
        check(await lab.locator('.lc-table tbody tr').count() == 2, 'two readings are in the notebook')
        head = await lab.locator('.lc-table thead').inner_text()
        check('Voltage' in head and 'Ammeter reading' in head, 'the columns come from the lab itself: ' + ' | '.join(head.split()))
        check(await lab.locator('.lc-graph').is_visible(), 'and the graph is drawn')
        for _ in range(40):   # it is drawn on the next frame, which can be late on a busy machine
            if await lab.locator('.lc-graph').evaluate("c => c.width && c.getContext('2d').getImageData(0, 0, c.width, c.height).data.some((v, i) => i % 4 === 3 && v)"): break
            await pg.wait_for_timeout(250)
        drawn = await lab.locator('.lc-graph').evaluate("c => { const d = c.getContext('2d').getImageData(0, 0, c.width, c.height).data; let n = 0; for (let i = 3; i < d.length; i += 4) if (d[i]) n++; return n; }")
        check(drawn > 500, 'with something on it')
        async with pg.expect_download() as dl:
            await lab.locator('.lc-csv').click()
        text = open(await (await dl.value).path(), encoding='utf-8-sig').read()
        check(text.count('\n') >= 2 and "\"'=four times\"" in text, 'the table downloads, and a note cannot become a formula in a spreadsheet')
        # the best straight line: its gradient, and a third reading to test it
        await lab.locator('.lc-fitb').click()
        said = await lab.locator('.lc-fit').inner_text()
        check('Gradient' in said and 'Record a third' in said, 'two readings give a line, and say it is not yet a test: ' + ' | '.join(said.split('\n')))
        await volts('5')
        await lab.locator('.lc-rec').click()
        await lab.locator('.lc-fit b').first.wait_for()   # the graph is drawn a frame after the table
        said = await lab.locator('.lc-fit').inner_text()
        check('1.000' in said and 'A / V' in said, 'three readings on a line say how close they are, with the units: ' + ' | '.join(said.split('\n')))
        await lab.locator('.lc-tx').select_option('sq')
        bent = await lab.locator('.lc-fit').inner_text()
        check('1.000' not in bent and 'V²' in bent, 'against the square the same readings no longer make a line: ' + ' | '.join(bent.split('\n')))
        if OUT:
            await lab.locator('.lc-tx').select_option('v')
            await lab.locator('.lc-graph').scroll_into_view_if_needed()
            await pg.screenshot(path=os.path.join(OUT, 'lab_fit_phone.png'), full_page=False)
        await lab.locator('.lc-next').click()
        await lab.locator('.lc-text').fill('Current follows voltage.')
        await lab.locator('.lc-check').click()
        verdict = await lab.locator('.lc-verdict').inner_text()
        check('Your prediction was right' in verdict and 'straight line' in verdict, 'the explanation follows the prediction')
        check(await lab.locator('.lc-tabs button.done').count() == 3, 'the three steps are ticked')
        check(await pg.evaluate('document.documentElement.scrollWidth <= innerWidth'), 'nothing is wider than the phone')
        small = await lab.locator('.labtools button, .lc-tabs button, .lc-body .btn').evaluate_all("els => els.filter(e => e.offsetParent && e.getBoundingClientRect().height < 43.5).map(e => e.textContent)")
        check(not small, f'everything to press is large enough {small}')
        if OUT:
            await pg.screenshot(path=os.path.join(OUT, 'lab_coach_phone.png'), full_page=False)

        # a visitor prints the whole investigation as a lab report
        await pg.evaluate("() => { window.print = () => { window.__printed = document.querySelector('.printsheet').textContent; }; }")
        await lab.locator('.lc-print').click()
        await pg.wait_for_function('window.__printed', timeout=8000)
        printed = await pg.evaluate('window.__printed')
        check('Current follows voltage.' in printed and 'four times' in printed and 'It doubles' in printed, 'the printed report has the prediction, the readings and the explanation')

        # ---------- kept on this device, and in the chosen language ----------
        await pg.reload()
        await pg.wait_for_selector('#ohms-law .labtools', timeout=40000, state='attached')
        await investigate(lab)
        await lab.locator('.lc-tabs button').nth(1).click()
        check(await lab.locator('.lc-table tbody tr').count() == 3, 'the notebook is still there after a reload')
        await pg.evaluate("STEM.i18n.set('am')")
        try: await pg.wait_for_function("(document.querySelector('#ohms-law .lc-tabs') || { innerText: '' }).innerText.includes('ሞክር')", timeout=15000)
        except Exception: pass   # the check below says so
        check('መርምር' in await lab.locator('.ftabs').inner_text() and 'ሞክር' in await lab.locator('.lc-tabs').inner_text(), 'the guide is in Amharic')
        await pg.evaluate("STEM.i18n.set('om')")
        await pg.wait_for_timeout(1500)
        check('Qoradhu' in await lab.locator('.ftabs').inner_text(), 'and in Afaan Oromoo')
        await pg.evaluate("STEM.i18n.set('en')")
        await pg.close()

        # ---------- a lab of words and one number: a table, and no call for a graph ----------
        pg = await new(380)
        await pg.goto(B + '#ph-scale')
        await pg.wait_for_selector('#ph-scale .labtools', timeout=40000, state='attached')
        lab = pg.locator('#ph-scale')
        await investigate(lab)
        await lab.locator('.lc-tabs button').nth(1).click()
        await lab.locator('.lc-rec').click()
        await lab.locator('.chips button', has_text='Vinegar').click()
        await lab.locator('.lc-rec').click()
        table = await lab.locator('.lc-table').inner_text()
        check('Neutral' in table and 'Acidic' in table and 'green' in table and 'red' in table, 'each reading keeps what the indicator showed')
        check(await lab.locator('.lc-graph').count() == 0 and 'graph' not in await lab.locator('.lc-book').inner_text(), 'and no graph is asked for')
        await pg.close()

        # ---------- classroom tools and the lab stage ----------
        pg = await new(1280)
        await pg.goto(B + '#pendulum-energy')
        await pg.wait_for_selector('#pendulum-energy .labtools', timeout=40000, state='attached')
        lab = pg.locator('#pendulum-energy')
        picture = "document.querySelector('#pendulum-energy .fig canvas').toDataURL()"
        await lab.locator('.lc-pause').click()
        await pg.wait_for_timeout(300)
        a = await pg.evaluate(picture)
        await pg.wait_for_timeout(600)
        check(await pg.evaluate(picture) == a, 'Pause stops the swing')
        await lab.locator('.lc-pause').click()
        await pg.wait_for_timeout(700)
        check(await pg.evaluate(picture) != a, 'and Play starts it again')
        await lab.locator('.lc-hide').click()
        check('blur' in await lab.locator('.stat b').first.evaluate('e => getComputedStyle(e).filter'), 'the numbers can be hidden for a class prediction')
        await lab.locator('.lc-hide').click()
        await lab.locator('.lc-pen').click()
        await lab.locator('.labpen.on').evaluate("e => e.scrollIntoView({ block: 'center', behavior: 'instant' })")
        box = None
        for _ in range(20):   # measured once the page has stopped moving
            was, box = box, await lab.locator('.labpen').bounding_box()
            if was == box: break
            await pg.wait_for_timeout(150)
        x, y = box['x'] + box['width'] / 2, box['y'] + box['height'] / 2
        await pg.mouse.move(x - 80, y - 30); await pg.mouse.down(); await pg.mouse.move(x, y, steps=4); await pg.mouse.move(x + 80, y + 30, steps=4); await pg.mouse.up()
        ink = "c => c.getContext('2d').getImageData(0, 0, c.width, c.height).data.some((v, i) => i % 4 === 3 && v)"
        check(await lab.locator('.labpen').evaluate(ink), 'the pen draws over the lab')
        await lab.locator('.lc-wipe').click()
        check(not await lab.locator('.labpen').evaluate(ink), 'and wipes clean')
        await lab.locator('.lc-pen').click()
        await lab.locator('.focusBtn').click()
        await investigate(lab)
        await pg.wait_for_timeout(400)
        s, c = await lab.locator('.fstage').bounding_box(), await lab.locator('.coach').bounding_box()
        check(await lab.locator('.coach').is_visible() and c['x'] >= s['x'] + s['width'], 'in the theatre view the guide sits beside the picture')
        if OUT:
            await pg.screenshot(path=os.path.join(OUT, 'lab_stage.png'))

        await pg.close()

        # ---------- a student's notebook goes into their lab report ----------
        pg = await new(1280)
        await pg.goto(B + '#login'); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)
        await pg.fill('form.login [name=u]', 'abebe'); await pg.fill('form.login [name=p]', 'student123'); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(2000)
        await pg.goto(B + '#ohms-law')
        await pg.wait_for_selector('#ohms-law .lreport', timeout=40000, state='attached')
        await pg.wait_for_selector('#ohms-law .labtools', timeout=40000, state='attached')
        lab = pg.locator('#ohms-law')
        await investigate(lab)
        await lab.locator('.lc-opts label').nth(0).click()
        await lab.locator('.lc-lock').click()
        await lab.locator('.lc-rec').click()
        await lab.locator('input[type=range]').nth(1).evaluate('(i) => { i.value = 9; i.dispatchEvent(new Event("input", {bubbles: true})) }')
        await pg.wait_for_timeout(300)
        await lab.locator('.lc-rec').click()
        await lab.locator('.lc-next').click()
        await lab.locator('.lc-text').fill('Straight line through zero.')
        check(await lab.locator('.lc-print').inner_text() == 'Add to my lab report', 'a student is offered their lab report')
        await lab.locator('.lc-tabs button').nth(0).click()
        check(await lab.locator('.lc-vote').count() == 0, 'a student is not offered the class vote')
        await lab.locator('.lc-tabs button').nth(2).click()
        await lab.locator('.lc-print').click()
        await pg.wait_for_selector('#ohms-law .lreport[open] .rc', timeout=8000)
        check(await lab.locator('.lreport .rc').input_value() == 'Straight line through zero.', 'the explanation is the conclusion')
        check('It doubles' in await lab.locator('.lreport .rh').input_value(), 'the prediction is the hypothesis')
        check(await lab.locator('.lreport .rtable tbody tr').count() == 2 and await lab.locator('.lreport .rimg img').count() == 1, 'the readings and the graph are the results')
        await lab.locator('.lreport .rh').fill('My own words.')
        await lab.locator('.lc-print').click()
        await pg.wait_for_selector('#ohms-law .lreport[open] .rc', timeout=8000)
        check(await lab.locator('.lreport .rh').input_value() == 'My own words.' and await lab.locator('.lreport .rtable').count() == 1, 'sending again keeps their words and does not double the table')
        check(await lab.locator('.lreport').count() == 1, 'there is one report drawer')

        # ---------- the avatar and star-rating styles stay off the lab controls ----------
        pg = await new(1100)
        await pg.goto(B + '#unit-circle')
        await pg.wait_for_selector('#unit-circle button.st', timeout=40000, state='attached')
        stars = await pg.evaluate("getComputedStyle(document.querySelector('#unit-circle button.st'), '::before').content")
        check(stars in ('none', 'normal'), 'the step button has no rating stars on it')
        await pg.goto(B + '#graph-transformer')
        await pg.wait_for_selector('#graph-transformer em.av', timeout=40000, state='attached')
        check(await pg.evaluate("getComputedStyle(document.querySelector('#graph-transformer em.av')).borderRadius") == '0px', 'a slider value is not drawn as an avatar')

        # ---------- class vote and worksheet ----------
        pg = await new(380)
        await pg.goto(B + '#ohms-law')
        await pg.wait_for_selector('#ohms-law .labtools', timeout=40000, state='attached')
        lab = pg.locator('#ohms-law')
        await investigate(lab)
        await lab.locator('.lc-vote').click()
        check(await lab.locator('.lc-vrow').count() == 3, 'a class can vote on the three answers')
        for _ in range(3):
            await lab.locator('.lc-more').nth(0).click()
        await lab.locator('.lc-more').nth(1).click()
        await lab.locator('.lc-less').nth(2).click()
        check([await b.inner_text() for b in await lab.locator('.lc-vrow b').all()] == ['3', '1', '0'], 'votes are counted and never go below zero')
        check(await lab.locator('.lc-vrow.right').count() == 0, 'the answer stays hidden while voting')
        await lab.locator('.lc-reveal').click()
        check(await lab.locator('.lc-vrow.right').count() == 1 and await lab.locator('.lc-verdict').count() == 1, 'the answer is shown with its reason')
        sizes = [await e.bounding_box() for e in await lab.locator('.lc-vrow button').all()]
        check(all(b['width'] >= 44 and b['height'] >= 44 for b in sizes), 'vote buttons are at least 44 px')
        check(await pg.evaluate('document.documentElement.scrollWidth <= innerWidth'), 'the vote fits a phone')
        await lab.locator('.lc-vclear').click()
        await lab.locator('.lc-vote').click()
        check(await lab.locator('.lc-opts').count() == 1, 'voting can be switched off again')
        await lab.locator('.lc-tabs button').nth(1).click()
        await pg.evaluate("() => { window.print = () => { window.__sheet = document.querySelector('.lc-sheet').innerText; window.__rows = document.querySelectorAll('.lc-sheet tbody tr').length; window.__cols = document.querySelectorAll('.lc-sheet th').length; dispatchEvent(new Event('afterprint')); }; }")
        await lab.locator('.lc-ws').click()
        sheet = await pg.evaluate("window.__sheet || ''")
        check('Name' in sheet and '☐' in sheet and await pg.evaluate('window.__rows') == 6 and await pg.evaluate('window.__cols') >= 3, 'the worksheet has the question, the boxes and an empty table with this lab\u2019s columns')
        check(await pg.evaluate("!document.querySelector('.lc-sheet') && !document.body.classList.contains('printing-report')"), 'the page is put back after printing')

        # ---------- a linked lab on a phone opens by itself ----------
        pg = await new(380)
        await pg.goto(B + '#ohms-law')
        await pg.wait_for_selector('.focusbar', timeout=40000)
        check(await pg.locator('article.sim.focused#ohms-law').count() == 1 and not await pg.locator('#circuit-builder').is_visible(), 'a phone shows the linked lab alone')
        started = await pg.evaluate("STEM.SIMS.filter(s => s.subject === 'physics' && !s.lazy).length")
        check(started == 1, f'and downloads only that lab ({started})')
        await pg.evaluate("STEM.labFocus.open(document.querySelector('#circuit-builder'))")
        await pg.wait_for_selector('article.sim.focused .labtools', timeout=20000)
        check(await pg.locator('article.sim.focused .simbody *').count() > 3, 'another lab starts when it is opened')
        await pg.evaluate("STEM.labFocus.open(document.querySelector('#ohms-law'))")
        bar = [await e.bounding_box() for e in await pg.locator('.focusbar button:visible').all()]
        check(len(bar) == 5 and all(b['height'] >= 44 and b['x'] + b['width'] <= 380 for b in bar), 'previous, next, picture only, full screen and close fit the phone')
        await pg.locator('.focusbar .fexit').click()
        check(await pg.locator('.focusbar').count() == 0 and await pg.locator('#circuit-builder').count() == 1, 'exit gives the whole subject back')
        pg = await new(1280)
        await pg.goto(B + '#ohms-law')
        await pg.wait_for_selector('#ohms-law .labtools', timeout=40000, state='attached')
        await pg.wait_for_timeout(800)
        check(await pg.locator('.focusbar').count() == 0, 'a wide screen keeps the subject page')

        check(not errs, 'no page errors: ' + '; '.join(errs[:3]))
        await br.close()
    print(f'{len(fails)} problem(s)')
    raise SystemExit(1 if fails else 0)

asyncio.run(main())
