"""Questions of every kind: a teacher writes them in the editor, a student answers them in an exam and in a lesson, the teacher marks what a rule cannot."""
import asyncio, base64, os, struct, zlib
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8080/')
fails = []
def check(ok, what):
    print(('ok    ' if ok else 'FAIL  ') + what)
    if not ok: fails.append(what)
def png(w=300, h=200):
    raw = b''.join(b'\0' + b'\x9f\xc5\xe8' * w for _ in range(h)); ch = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
    return b'\x89PNG\r\n\x1a\n' + ch(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)) + ch(b'IDAT', zlib.compress(raw)) + ch(b'IEND', b'')
async def login(pg, who):
    await pg.evaluate("Promise.resolve(STEM.state.user && STEM.store.signOut())"); await pg.goto(B + '#login'); await pg.reload(); await pg.wait_for_selector('form.login [name=u]')
    await pg.fill('form.login [name=u]', who); await pg.fill('form.login [name=p]', 'demo1234'); await pg.press('form.login [name=p]', 'Enter')
    await pg.wait_for_function('w => STEM.state.user && STEM.state.user.username === w', arg=who); await pg.wait_for_timeout(300)
async def narrow(pg, where):
    for w in (360, 1280):
        await pg.set_viewport_size({'width': w, 'height': 800}); await pg.wait_for_timeout(120)
        wide = await pg.evaluate("() => document.documentElement.scrollWidth - innerWidth"); check(wide <= 1, f'{where} fits at {w} px ({wide})')
    if os.environ.get('PICS'):
        for w in (360, 1280):
            await pg.set_viewport_size({'width': w, 'height': 800}); await pg.wait_for_timeout(150); await pg.screenshot(path=f"{os.environ['PICS']}/questions-{where.replace('the ', '')}-{w}.png", full_page=True)
    small = await pg.evaluate("() => [...document.querySelectorAll('#dyn .qed *, #dyn .paper *, #dyn .marklist *, #dyn .qset *')].filter(e => [...e.childNodes].some(n => n.nodeType === 3 && n.nodeValue.trim()) && e.getClientRects().length && parseFloat(getComputedStyle(e).fontSize) < 13).map(e => e.className + ':' + e.textContent.slice(0, 20)).slice(0, 5)")
    check(not small, f'{where} has no text under 13 px {small}')
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(); pg = await b.new_page(viewport={'width': 1280, 'height': 800}); errs = []; pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.goto(B); await pg.wait_for_function('() => window.STEM && STEM.store'); await login(pg, 'demo.bekele')
        # ---------- the editor ----------
        await pg.goto(B + '#edit-new'); await pg.wait_for_selector('.qitem'); await pg.fill('#dyn .editor [name=title]', 'Every kind'); await pg.select_option('#dyn .editor [name=subject_id]', 'physics')
        await pg.check('#dyn .editor [name=published]'); await pg.fill('#dyn .editor [name=max_attempts]', '1')
        it = lambda i: pg.locator('.qitem').nth(i)
        async def new(i, kind, text):
            if i: await pg.click('.addq')
            await it(i).locator('.qk-kind').select_option(kind); await it(i).locator('.qq').fill(text)
        await new(0, 'choice', 'Unit of force?')
        for j, t in enumerate(['Joule', 'Newton', 'Watt']): await it(0).locator('.oo').nth(j).fill(t)
        await it(0).locator('input[type=radio]').nth(1).check()
        await new(1, 'number', 'g on Earth?'); await it(1).locator('.s-value').fill('9.8'); await it(1).locator('.s-margin').fill('0.1'); await it(1).locator('.s-unit').fill('m/s²'); await it(1).locator('.s-units').fill('N/kg'); await it(1).locator('.qp').fill('2'); await it(1).locator('.qw').fill('Weight divided by mass')
        await new(2, 'short', 'Why does a stone fall?'); await it(2).locator('.s-model').fill('The Earth pulls it'); await it(2).locator('.qp').fill('4')
        await new(3, 'order', 'Smallest first'); await it(3).locator('.s-items').fill('mm\ncm\nm\nkm')
        await new(4, 'match', 'Quantity and unit'); 
        for j, (l, r) in enumerate([('Energy', 'J'), ('Power', 'W'), ('Force', 'N')]): await it(4).locator('.s-l').nth(j).fill(l); await it(4).locator('.s-r').nth(j).fill(r)
        await new(5, 'label', 'Name the places'); await it(5).locator('.s-img').set_input_files({'name': 'a.png', 'mimeType': 'image/png', 'buffer': png()}); await it(5).locator('.qpic img').wait_for()
        await it(5).locator('.qpic').click(position={'x': 60, 'y': 50}); await pg.keyboard.type('Top'); await it(5).locator('.qpic').click(position={'x': 200, 'y': 150}); await it(5).locator('.s-p').nth(1).fill('Bottom')
        await new(6, 'lab', 'Read the period'); check(await it(6).locator('.s-lab option').count() > 20, 'the labs can be chosen'); await it(6).locator('.s-lab').select_option(index=3); await it(6).locator('.s-value').fill('2')
        await new(7, 'code', 'Write area(w, h)'); await it(7).locator('.s-language').select_option('javascript'); await it(7).locator('.s-tests').fill('area(2, 3) === 6 // 2 by 3\narea(0, 5) === 0 // nothing'); await it(7).locator('.s-solution').fill('const area = (w, h) => w * h;')
        await it(7).locator('.s-try').click(); await pg.wait_for_function("() => /2 of 2/.test(document.querySelectorAll('.qitem')[7].querySelector('.s-said').textContent)"); check(True, 'the teacher runs the solution with the checks')
        await new(8, 'match', 'Not finished'); await it(8).locator('.s-l').nth(0).fill('Only left'); await pg.click('#dyn .save'); await pg.wait_for_timeout(200)
        check(await it(8).locator('.qbad').inner_text() == 'Give 2 to 10 pairs', 'an unfinished question says what is missing'); await it(8).locator('.rm').click()
        await it(1).locator('.try').click(); await pg.fill('.modal .qn', '9,75'); await pg.fill('.modal .qu', 'N/kg'); await pg.click('.modal .tc'); check('Right' in await pg.inner_text('.modal .ts'), 'the teacher can try a question'); await pg.keyboard.press('Escape')
        await it(3).locator('.up').focus(); await pg.keyboard.press('Enter'); check(await it(2).locator('.qk-kind').input_value() == 'order', 'a question moves with the keyboard'); await it(2).locator('.down').click()
        await narrow(pg, 'the editor'); await pg.click('#dyn .save'); await pg.wait_for_function("() => /^#edit-(?!new)/.test(location.hash)"); eid = (await pg.evaluate('location.hash'))[6:]
        await pg.wait_for_selector('.qitem'); check(await pg.locator('.qitem').count() == 8 and await it(5).locator('.qdot').count() == 2 and await it(1).locator('.qw').input_value() == 'Weight divided by mass', 'every kind is saved and comes back')
        # the AI writes other kinds
        await pg.click('.gen'); await pg.fill('.modal .tp', 'speed'); await pg.click('.modal .go'); await pg.wait_for_function("() => document.querySelectorAll('.qitem').length > 8"); kinds = await pg.evaluate("() => [...document.querySelectorAll('.qk-kind')].slice(8).map(x => x.value)")
        check(len(set(kinds)) >= 3, f'the AI drafts several kinds {kinds}')
        # ---------- a student takes it ----------
        await login(pg, 'demo.liya'); paper = await pg.evaluate("async id => { await STEM.teach('questions', 'store-questions'); return JSON.stringify((await STEM.store.getPaper(id)).questions); }", eid)
        check(all(x not in paper for x in ['9.8', 'pulls', '"items"', '"pairs"', 'Top"}', 'w * h']), 'the paper holds no answers')
        await pg.goto(B + '#exam-' + eid); await pg.wait_for_selector('.examintro .go'); await pg.click('.go'); li = lambda i: pg.locator('.paper>li').nth(i); await pg.wait_for_selector('.paper>li')
        await li(0).locator('.opt').nth(1).click(); await li(1).locator('.qn').fill('9.81'); await li(1).locator('.qu').fill('m/s'); await li(2).locator('textarea').fill('Because of gravity')
        for want in ['km', 'm', 'cm', 'mm']:      # bring each to the top, the last one ends first
            for _ in range(4):
                at = await li(3).locator('.qord li span').all_inner_texts(); k = at.index(want)
                if k == 0: break
                await li(3).locator('.qord li').nth(k).locator('.qmv').first.click()
        for n, w in [('Energy', 'J'), ('Power', 'W'), ('Force', 'J')]: await li(4).get_by_label(n, exact=True).select_option(w)
        await li(5).locator('.qdot').first.click(); check(await pg.evaluate("() => document.activeElement.tagName") == 'SELECT', 'a number on the picture leads to its name'); await li(5).locator('select').nth(0).select_option('Top'); await li(5).locator('select').nth(1).select_option('Bottom')
        await li(6).locator('.qn').fill('2'); await li(7).locator('.codebox textarea').fill('const area = (w, h) => w * h; console.log(area(2, 2));'); await li(7).locator('.run').click(); await pg.wait_for_function("() => /4/.test(document.querySelector('.paper .console').textContent)")
        check('8 of 8' in await pg.inner_text('.answered'), 'all eight are answered'); await narrow(pg, 'the exam')
        await pg.reload(); await pg.wait_for_selector('.examintro .go'); await pg.click('.go'); await pg.wait_for_selector('.paper>li'); check('8 of 8' in await pg.inner_text('.answered') and await li(1).locator('.qn').input_value() == '9.81' and await li(4).get_by_label('Power', exact=True).input_value() == 'W', 'a closed page keeps every kind of answer')
        await pg.click('.submit'); await pg.wait_for_selector('.result'); t = await pg.inner_text('#dyn')
        check('the unit is not' in t and '2 of 3 right' in t and 'Your teacher reads this answer' in t and '2 answers to be marked' in t and 'Weight divided by mass' in t, 'the result gives the reasons and says what waits'); await narrow(pg, 'the result')
        # ---------- the teacher marks ----------
        await login(pg, 'demo.bekele'); await pg.goto(B + '#results-' + eid); await pg.wait_for_selector('.marklist li'); check(await pg.locator('.marklist li').count() == 2, 'two answers wait for the teacher'); await narrow(pg, 'the marking')
        code = pg.locator('.marklist li', has_text='area'); await code.locator('.runc').click(); await pg.wait_for_function("() => /2 of 2/.test([...document.querySelectorAll('.said')].map(x => x.textContent).join())"); await code.locator('.give').click(); await pg.wait_for_function("() => document.querySelectorAll('.marklist li').length === 1")
        one = pg.locator('.marklist li').first; await one.locator('.mk').fill('9'); await one.locator('.give').click(); await pg.wait_for_timeout(200); check(await pg.locator('.marklist li').count() == 1, 'more marks than the question has are refused')
        await one.locator('.mk').fill('3'); await one.locator('.mn').fill('Name the force'); await one.locator('.give').click(); await pg.wait_for_function("() => !document.querySelector('.marklist')")
        at = await pg.evaluate("async id => (await STEM.store.allAttempts()).find(a => a.exam_id === id)", eid); check(at['waiting'] == 0 and at['score'] == 1 + 0 + 3 + 1 + 0 + 1 + 1 + 5, f"the marks add up ({at['score']} of {at['max_score']})")
        # ---------- a lesson ----------
        cid, lid = await pg.evaluate("async () => { const c = (await STEM.store.listCourses()).find(c => c.published && !c.tutor_id), d = await STEM.store.getCourse(c.id); return [c.id, d.lessons[0].id]; }"); url = f'{B}#lesson-{cid}-{lid}'
        await pg.goto(url); await pg.click('.lqbox .qedit1'); await pg.wait_for_selector('.lqbox .qitem'); await pg.locator('.lqbox .qk-kind').select_option('number'); await pg.fill('.lqbox .qq', '2 + 3?'); await pg.fill('.lqbox .s-value', '5'); await pg.fill('.lqbox .qw', 'Count on from 2')
        await pg.click('.lqbox .addq'); await pg.locator('.lqbox .qk-kind').nth(1).select_option('short'); await pg.locator('.lqbox .qq').nth(1).fill('Say why'); await pg.click('.lqbox .qsave'); await pg.wait_for_selector('.lqbox .q1'); check(await pg.locator('.lqbox .q1').count() == 2, 'a lesson has its own questions')
        await login(pg, 'demo.liya'); await pg.goto(url); await pg.wait_for_selector('.lqbox .q1'); q = pg.locator('.lqbox .q1').first
        await q.locator('.qgo').click(); check('Answer first' in await q.inner_text(), 'an empty answer is not sent'); await q.locator('.qn').fill('6'); await q.locator('.qgo').click(); await pg.wait_for_timeout(250); t = await q.inner_text(); check('Not right' in t and 'Try once more' in t and 'Count on' not in t, 'the first mistake does not show the answer')
        await q.locator('.qn').fill('7'); await q.locator('.qgo').click(); await pg.wait_for_timeout(250); check('Count on from 2' in await q.inner_text(), 'the second shows the answer and the reason'); await q.locator('.qn').fill('5'); await q.locator('.qgo').click(); await pg.wait_for_timeout(250)
        check('1 of 2 done' in await pg.inner_text('.lqbox'), 'the lesson counts what is done'); q2 = pg.locator('.lqbox .q1').nth(1); await q2.locator('textarea').fill('Two and three make five'); await q2.locator('.qgo').click(); await pg.wait_for_timeout(250); await narrow(pg, 'the lesson')
        await login(pg, 'demo.bekele'); await pg.goto(url); await pg.click('.lqbox .qres'); await pg.wait_for_selector('.lqbox .qans li'); await pg.fill('.lqbox .mk', '1'); await pg.fill('.lqbox .mn', 'Good'); await pg.click('.lqbox .give'); await pg.wait_for_timeout(300); check(await pg.locator('.lqbox .qans li').count() == 0, 'the teacher marks the short answer of the lesson')
        # ---------- another language ----------
        await login(pg, 'demo.liya'); await pg.evaluate("localStorage.setItem('dscLang', 'sw')"); await pg.evaluate("() => STEM.i18n.set && STEM.i18n.set('sw')"); await pg.goto(url); await pg.reload(); await pg.wait_for_selector('.lqbox .q1'); await pg.wait_for_timeout(400); t = await pg.inner_text('.lqbox'); check('2 + 3?' in t and 'Good' in t and 'Right' not in t and 'done' not in t, 'the words are in Swahili, the questions stay as they were written')
        check(not errs, f'no errors {errs}'); await b.close()
    print('FAIL' if fails else 'all passed'); raise SystemExit(bool(fails))
asyncio.run(main())
