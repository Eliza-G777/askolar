"""One competition's page: the entry pass, the four tabs, the warm-up, the calendar file, sharing, a school's own competition and a draft,
a phone 360 px wide, and the list (what closes first comes first, and the search)."""
import asyncio, os, sys
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8080/'); fails = []; errs = []
def check(ok, what, more=''):
    print(('ok    ' if ok else 'FAIL  ') + what + ('' if ok else f'  [{str(more)[:300]}]'))
    if not ok: fails.append(what)

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(); c = await b.new_context(viewport={'width': 1280, 'height': 900}, accept_downloads=True); g = await c.new_page()
        g.on('pageerror', lambda e: errs.append(str(e)[:200]))
        async def go(r, sel):
            await g.goto(B + '#' + r); await g.wait_for_selector(sel, state='attached', timeout=20000); await g.wait_for_timeout(250)
        async def as_(u):
            await g.evaluate(f"STEM.store.signIn('{u}', 'demo1234')"); await g.reload(); await g.wait_for_function('()=>window.STEM&&STEM.current&&STEM.state.user')
        text = lambda s: g.evaluate("s => (document.querySelector(s) || {}).innerText || ''", s)
        await g.goto(B); await g.wait_for_function('()=>window.STEM&&STEM.current')
        check(await g.evaluate("!STEM.competePage"), 'the page\'s code is not part of the first visit')

        # ---------- a visitor ----------
        CUP = 'competition/cup-2026-r1'; await go(CUP, '.cptabs')
        check(await g.locator('.acount .abox').count() == 4 and 'Ends in' in await text('.cpstub'), 'the pass counts down')
        box = await g.evaluate("(() => { const a = document.querySelector('.cptop').getBoundingClientRect(), b = document.querySelector('.cpass').getBoundingClientRect(); return [a.right <= b.left, b.top < 300, b.bottom < innerHeight + 60]; })()")
        check(all(box), 'on a computer the pass is beside the title, whole on the first screen', box)
        shown = lambda: g.evaluate("[...document.querySelectorAll('.cppane')].filter(x => !x.hidden).map(x => x.id.slice(4)).join()")
        check(await shown() == 'overview' and 'Who can enter' in await text('#cpp-overview'), 'it opens on the overview')
        await g.click('#cpt-prizes'); check(await shown() == 'prizes' and await g.locator('.aprizes li').count() == 3, 'the prizes have a tab', await shown())
        await g.keyboard.press('ArrowRight'); check(await shown() == 'rules' and await g.evaluate("document.activeElement.id") == 'cpt-rules', 'the arrow keys move between the tabs')
        await g.keyboard.press('End'); check(await shown() == 'board' and await g.locator('.cb[data-b=people] .kboard li').count() > 2, 'the last one is the leaderboard')
        await g.keyboard.press('ArrowRight'); check(await shown() == 'overview', 'and they go round')
        await g.click('#cpt-rules'); await g.evaluate("STEM.route({ keepScroll: true })"); await g.wait_for_timeout(900); check(await shown() == 'rules', 'the tab stays when the page is drawn again')
        check(await g.locator('.cpshare .apic').is_visible() is False, 'the share choices are folded away')
        await g.click('.cpshare summary'); check(await g.locator('.cpshare .apic').is_visible() and await g.locator('.cpshare a[href="#poster/competition/cup-2026-r1"]').is_visible(), 'and open together: link, picture, poster')
        async with g.expect_download() as d: await g.click('.cpcal')
        ics = open(await (await d.value).path(), encoding='utf-8').read()
        check('BEGIN:VEVENT' in ics and 'SUMMARY:Supademy Schools Cup 2026' in ics and 'DTEND:' in ics and '/cup-2026-r1' in ics, 'the calendar file has the name, the dates and the address', ics)

        # ---------- the warm-up ----------
        await g.click('#cpt-overview'); await g.locator('.cpwarm').scroll_into_view_if_needed(); await g.wait_for_selector('.wopt', timeout=6000); check(True, 'the first question is there as soon as you reach it')
        for i in range(3):
            q = await text('.cpwarm h3'); r = await g.evaluate("q => Object.values(STEM.LESSONS).find(l => l.q === q).r", q)
            await g.click(f'.wopt[data-n="{r if i < 2 else (r + 1) % 3}"]')
            check(('Right!' if i < 2 else 'Not this time.') in await text('.wwhy') and await g.locator('.wopt.right').count() == 1 and len(await text('.wwhy p')) > 20, f'question {i + 1} says so at once, with the reason')
            await g.click('.wwhy button')
        check('You got 2 of 3' in await text('.cpwarm') and await g.locator('.wlabs a').count() == 3, 'it ends with the score and three labs to try')
        await go('competitions', '.kcard'); hist = await g.evaluate("STEM.store.listCompetitions().then(l => l.find(c => c.subject === 'History').id)")
        await go('competition/' + hist, '.cptabs'); check(await g.locator('.cpwarm').count() == 0 and 'Starts in' in await text('.cpstub'), 'a history quiz offers no science questions')

        # ---------- the list ----------
        await go('competitions', '.clist .kcard'); order = await g.evaluate("(async () => { const l = await STEM.store.listCompetitions(), T = [...document.querySelectorAll('.clist .cctitle')].map(x => x.textContent); return T.map(t => l.find(c => c.title === t).ends_at); })()")
        check(len(order) > 2 and order == sorted(order) and await g.locator('.clist .kcard.feat').count() == 1, 'what closes first comes first, and large', order)

        # ---------- a competition for one school, and a draft ----------
        await as_('demo.almaz')
        ids = await g.evaluate("""(async () => { const s = STEM.store, sc = STEM.state.mySchool.id, base = { subject: 'Physics', kind: 'quiz', summary: 'For us', details: 'Read the <b>rules</b> first.', visibility: 'school', school_id: sc, for_schools: true, starts_at: new Date(Date.now() - 36e5).toISOString(), ends_at: new Date(Date.now() + 864e5).toISOString(), minutes: 5 };
          const id = r => (r && r.id) || r; return [id(await s.saveCompetition({ ...base, title: 'Our own quiz', status: 'published' })), id(await s.saveCompetition({ ...base, title: 'Half ready', status: 'draft' }))]; })()""")
        await go('competition/' + ids[1], '.cptabs'); check('draft' in (await text('.cact')).lower() and await g.locator('.cpass a[href*="organize"], .cptop a[href*="organize"]').count() == 1, 'a draft says so, and links to where it is managed', await text('.cact'))
        await as_('demo.liya'); await go('competition/' + ids[0], '.cptabs'); o = await text('#cpp-overview')
        check('Only for Tana Demo Secondary School' in o and 'How it works' in o and await g.locator('.cpshare').count() == 0, 'a competition for one school has the same page, and no public link', o)
        check('<b>' in o, 'what the organizer typed is shown as text')
        await g.click('.cjoin'); await g.wait_for_function("() => /You are in/.test((document.querySelector('.cact') || {}).innerText || '')", timeout=8000); check(await g.locator('.cact a[href$="/play"]').count() == 1, 'its student joins and can start')
        await go('competitions', '.clist .kcard')
        if await g.locator('.clist input[type=search]').count():
            await g.fill('.clist input[type=search]', 'hackathon'); check(await g.locator('.clist .kcard').count() == 1 and await g.evaluate("document.activeElement.type") == 'search', 'the search narrows the list as you type')
            await g.fill('.clist input[type=search]', 'zzzz'); check('No competition matches' in await text('.clist'), 'and says when nothing matches')
        else: check(False, 'a longer list has a search')
        await go('competition/' + ids[0], '.cleave')
        await g.click('.cleave'); await g.click('dialog .btn.danger, .modal .btn.danger, .btn.danger'); await g.wait_for_selector('.cjoin', timeout=8000); check(True, 'and can leave again')
        await g.evaluate('STEM.store.signOut().then(() => 1)'); await g.reload(); await g.wait_for_function('()=>window.STEM&&STEM.current')
        await g.goto(B + '#competition/' + ids[0]); await g.wait_for_timeout(1200); check('Our own quiz' not in await text('#dyn') and 'not found' in (await text('#dyn')).lower(), 'a visitor cannot open it', await text('#dyn'))

        # ---------- on a phone, in four languages ----------
        await g.set_viewport_size({'width': 360, 'height': 780})
        for lang, word in (('en', 'Dates'), ('am', 'ቀናት'), ('om', 'Guyyoota'), ('sw', 'Tarehe')):
            await g.evaluate(f"STEM.i18n.set('{lang}')"); await go(CUP, '.cptabs')
            try: await g.wait_for_function("w => document.querySelector('#cpp-overview').innerText.includes(w)", arg=word, timeout=15000); ok = True
            except Exception: ok = False
            check(ok, f'the words are there in {lang}', await text('#cpp-overview'))
            for t in ('overview', 'prizes', 'rules', 'board'):
                await g.click('#cpt-' + t); w = await g.evaluate("[document.documentElement.scrollWidth, innerWidth]"); check(w[0] <= w[1], f'{lang}, {t}: nothing is wider than the phone', w)
        await g.evaluate("STEM.i18n.set('en')"); await go(CUP, '.cptabs')
        small = await g.evaluate("[...document.querySelectorAll('.cpass button, .cpass a, .cpass summary, .cptabs button')].filter(x => x.offsetParent && x.getBoundingClientRect().height < 43.5).map(x => x.textContent.trim() + ' ' + Math.round(x.getBoundingClientRect().height))")
        check(not small, 'every button is big enough for a thumb', small)
        over = await g.evaluate("(() => { const a = document.querySelector('.cptop').getBoundingClientRect(), b = document.querySelector('.cpass').getBoundingClientRect(), c = document.querySelector('.cprest').getBoundingClientRect(); return a.bottom <= b.top && b.bottom <= c.top; })()")
        check(over, 'the pass is right under the title')
        await b.close()
    if errs: print('PAGEERR', errs); fails.extend(errs)
    print(f'FAILED: {len(fails)}' if fails else 'all checks passed'); sys.exit(1 if fails else 0)
asyncio.run(main())
