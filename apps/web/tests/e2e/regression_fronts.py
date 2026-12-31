"""The parts of the Learn, Tutors and Compete front pages that answer to a press: courses that open on the spot, tutors who match a choice,
what a tutor's hours come to, practice questions, a site without tutors, a phone 360 px wide, and the other languages."""
import asyncio, os, sys
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8080/'); fails = []; errs = []
def check(ok, what, more=''):
    print(('ok    ' if ok else 'FAIL  ') + what + ('' if ok else f'  [{str(more)[:300]}]'))
    if not ok: fails.append(what)

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch()
        async def page(w, h, **k):
            c = await b.new_context(viewport={'width': w, 'height': h}, **k); g = await c.new_page(); g.on('pageerror', lambda e: errs.append(str(e)[:200]))
            await g.goto(B); await g.wait_for_function('()=>window.STEM&&STEM.current'); return g
        async def go(g, r, sel):
            await g.goto(B + '#' + r); await g.wait_for_selector(sel, timeout=20000); await g.wait_for_timeout(300)
        T = lambda g, s: g.evaluate("s => (document.querySelector(s) || {}).innerText || ''", s)

        async def learn():
            g = await page(1280, 900); check(await g.evaluate('!STEM.fronts && !STEM.practice'), 'none of this is part of the first visit')
            await go(g, 'learn', '.frside .frsteps'); rows = await g.locator('.frrow').count()
            check(rows >= 10 and 'Forces, motion' in await T(g, '.frlist') and 'By Mekdes' in await T(g, '.frlist'), 'a visitor sees the lab courses and a tutor\'s course', rows)
            check('PHYS 1' not in await T(g, '.frcourses'), 'a school\'s own courses are not shown to visitors')
            check(await g.locator('.frside .frsteps li').count() == 5 and await g.locator('.frside details[open]').count() == 1, 'the first course is open, with its first lab')
            await g.locator('.frside summary').nth(2).click(); check('Open this lab' in await g.locator('.frside details').nth(2).inner_text(), 'each lab opens to say what it is')
            await g.click('.sls [data-sl=choose]'); await g.click('.frsubs [data-go=chemistry]'); await g.wait_for_timeout(700)
            check(await g.locator('.frrow').count() == 2 and await g.input_value('.fbar [data-f=s]') == 'chemistry' and await g.evaluate("document.querySelector('.frcsec').getBoundingClientRect().top < 200"), 'a subject beside the title goes to its courses')
            await g.click('.frrow >> nth=1'); check('Acids and bases' in await T(g, '.frside h3') and await g.get_attribute('.frrow >> nth=1', 'aria-expanded') == 'true', 'another course opens in its place')
            await g.select_option('.fbar [data-f=s]', ''); await g.select_option('.fbar [data-f=g]', '9'); nine = await g.locator('.frrow').count(); check(0 < nine < rows and 'Calculus' not in await T(g, '.frlist'), 'the grade narrows the list', nine)
            await g.select_option('.fbar [data-f=g]', ''); await g.click('.frrow:has-text("Exam physics")'); await g.wait_for_selector('.frside .frl'); check('See the course' in await T(g, '.frside'), 'a tutor\'s course shows its lectures and leads to its page')
            await g.select_option('.fbar [data-f=s]', 'physics'); await g.click('.frrow >> nth=0'); await g.click('.frside .btn.y'); await g.wait_for_function("()=>document.querySelector('#forces-motion, .simbody')", timeout=20000); check('forces-motion' in g.url, 'the course starts with its first lab', g.url)
            # a student: their own courses first, these after them, with what is finished
            await g.evaluate("STEM.store.signIn('demo.liya', 'demo1234')"); await g.reload(); await g.wait_for_function('()=>window.STEM&&STEM.current&&STEM.state.user')
            await go(g, 'learn', '.frmore .frrow'); check(await g.evaluate("!!(document.querySelector('.cresults').compareDocumentPosition(document.querySelector('.frmore')) & 4)"), 'a student finds them under the school\'s courses')
            await g.context.close()

        async def tutors():
            g = await page(1280, 900); await go(g, 'tutors', '.sls .tcard')
            check('Checked' in await T(g, '.sls .tcard') and 'ID seen in person' in await T(g, '.sls'), 'the page starts by showing parents a checked tutor'); one = await T(g, '.sls .tcard'); await g.click('[data-nt]'); check(await T(g, '.sls .tcard') != one, 'another tutor can be shown')
            await g.click('.sls [data-sl=parent]'); check('Nothing yet' in await T(g, '.slsb > .on'), 'before a parent decides the tutor sees nothing'); await g.click('.sls [data-y]'); check(await g.evaluate("document.querySelectorAll('.slsb > .on .slask')[1].innerText.includes('Grade 8')"), 'after a yes the tutor sees the request')
            await g.click('.sls [data-sl=match]')
            check('3 checked tutors' in await T(g, '.frhits') and await g.locator('.frhits .faces > *').count() == 3, 'the panel starts with every tutor')
            await g.select_option('.frmatch [data-k=s]', 'chemistry'); check('1 tutor matches' in await T(g, '.frhits') and 'Dawit' in await T(g, '.frhits'), 'a subject changes who matches at once')
            check(await g.locator('.tfind a.tcard').count() == 1 and await g.input_value('.tfind .ts') == 'chemistry', 'the list further down follows')
            await g.select_option('.frmatch [data-k=m]', 'in_person'); check('No tutor matches' in await T(g, '.frhits'), 'no match says what to do')
            await g.select_option('.frmatch [data-k=m]', ''); await g.click('.frhits .btn'); await g.wait_for_timeout(800); check('tutor/dawit' in g.url, 'one match leads to that tutor', g.url)
            await go(g, 'tutors', '.sls'); check(await g.locator('.frearn').count() == 0, 'the sums for people who teach are not on the families\' page'); await go(g, 'tutors/teach', '.frearn input'); check('Teach on Supademy' in await T(g, '#dyn h1'), 'people who teach have a page of their own'); await g.fill('.frearn .frr', '300'); await g.fill('.frearn .frh', '10'); check('13,000 birr' in await T(g, '.frearn'), 'price and hours are added up', await T(g, '.frearn'))
            # nobody is listed yet, as on a new site
            await go(g, 'tutors', '.sls [data-sl]'); await g.click('.sls [data-sl=meet]'); await g.evaluate("STEM.store.tutorDirectory = async () => []; STEM.store.tutorCourses = async () => []; STEM.route()"); await g.wait_for_selector('.sls .slex', state='attached')
            t = await T(g, '#dyn'); check('Example' in await T(g, '.slsb > .on') and 'after the Supademy team checks them' in t and 'No tutors are listed yet' in t and '0 checked' not in t and await g.locator('.sls [data-sl=match]').count() == 0, 'without tutors the card is marked as an example')
            await g.context.close()

        async def compete():
            g = await page(1280, 900); await go(g, 'competitions', '.frquiz .wopt')
            check(await g.locator('.frquiz .wopt').count() == 3 , 'a question is there at once')
            await g.click('.sls [data-sl=next]'); check('to enter' in await T(g, '.sls .sllist li') and await g.locator('.sls .on .sllist a').count() >= 3, 'the next slide lists what closes first'); await g.click('.sls [data-sl=try]')
            await g.select_option('.frquiz select', 'biology'); await g.wait_for_timeout(300); q = await T(g, '.frquiz h3'); bio = await g.evaluate("STEM.SIMS.filter(s => s.subject === 'biology').map(s => STEM.LESSONS[s.id].q)")
            check(q in bio, 'the subject decides the question', q)
            await g.click('.frquiz .wopt >> nth=0'); check(await g.locator('.frquiz .wopt.right').count() == 1 and await g.locator('.frquiz .wwhy .btn').is_visible(), 'the answer is marked at once, with the reason')
            await g.evaluate("STEM.route({ soft: true, keepScroll: true })"); await g.wait_for_timeout(900); check(await g.locator('.frquiz .wopt.right').count() == 1 and await T(g, '.frquiz h3') == q, 'a live update keeps the question')
            for i in range(3):
                if i: await g.click('.frquiz .wopt >> nth=0')
                await g.click('.frquiz .wwhy .btn')
            check('of 3' in await T(g, '.frquiz h3') and await g.locator('.frquiz .wlabs a').count() == 3, 'three answers end with a score and the labs')
            await g.evaluate("STEM.store.signIn('demo.liya', 'demo1234')"); await g.reload(); await g.wait_for_function('()=>window.STEM&&STEM.current&&STEM.state.user'); await go(g, 'competitions', '.frquiz .btn')
            await g.click('.frquiz .warea .btn'); await g.wait_for_selector('.frquiz .wopt'); check(True, 'a student can practise too'); await g.context.close()

        async def phone():
            g = await page(360, 740, has_touch=True, is_mobile=True)
            for r, sel in (('learn', '.frrow'), ('tutors', '.sls .tcard'), ('competitions', '.frquiz .wopt')):
                await go(g, r, sel); check(await g.evaluate('document.documentElement.scrollWidth <= innerWidth'), f'#{r} fits a phone', await g.evaluate("[...document.querySelectorAll('#dyn *')].filter(x => x.getBoundingClientRect().right > innerWidth + 1).slice(0, 4).map(x => x.className).join('|')"))
                small = await g.evaluate("[...document.querySelectorAll('.sls button,.sls .btn,.fbar .fcell,.frpanel button,.frpanel .btn,.frwrap button,.frwrap select')].filter(x => x.offsetParent && x.getBoundingClientRect().height < 43.5).map(x => x.innerText.slice(0, 20))"); check(not small, f'#{r}: every button is large enough for a thumb', small)
            await go(g, 'learn', '.frrow'); check(await g.locator('.frin').count() == 0, 'on a phone the courses start closed')
            await g.click('.frrow >> nth=3'); check(await g.locator('.frrow[aria-expanded=true] + .frin .frsteps li').count() == 2, 'a course opens under its own line'); await g.click('.frrow >> nth=3'); check(await g.locator('.frin').count() == 0, 'and closes again')
            for l, w in (('am', 'ምን መማር ይፈልጋሉ?'), ('om', 'Maal barachuu barbaadda?'), ('sw', 'Unataka kujifunza nini?')):
                await g.evaluate(f"STEM.i18n.set('{l}')"); await g.wait_for_timeout(1500); check(w in await T(g, '.frpick') and 'Forces, motion' not in await T(g, '.frlist'), f'the page speaks {l}', (await T(g, '.frpick'))[:80])
            await g.context.close()
        for r in await asyncio.gather(learn(), tutors(), compete(), phone(), return_exceptions=True):
            if isinstance(r, Exception): check(False, 'the test ran to its end', r)
        check(not errs, 'no script errors', errs); await b.close()
asyncio.run(main())
print('\nfailed:', len(fails)); sys.exit(1 if fails else 0)
