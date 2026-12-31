"""Supademy: sponsors and funders of competitions, and the playground, in the browser demo (it copies the rules that
backend/tests/sql/competition_money_test.sql checks): start from an idea, look for sponsors, an offer, the answer, the money, what it was used for.
    python3 apps/web/tests/e2e/regression_competition_money.py
"""
import asyncio, os, sys
from playwright.async_api import async_playwright
sys.path.insert(0, os.path.dirname(__file__))
from localonly import local_only

B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
fails = []
def check(ok, label, more=''):
    print(('ok   ' if ok else 'FAIL ') + label + ('' if ok else ' ' + str(more)))
    if not ok: fails.append(label)

async def main():
    async with async_playwright() as p:
        br = await p.chromium.launch(); pg = await (await br.new_context(viewport={'width': 1280, 'height': 900})).new_page(); await local_only(pg, B)
        errs = []; pg.on('pageerror', lambda e: errs.append(str(e)))
        async def go(r, at):
            await pg.goto(B + '#home'); await pg.goto(B + '#' + r)
            if r.startswith('competition/'): await pg.click('#cpt-prizes')   # the money is with the prizes
            await pg.wait_for_selector(at)
        async def as_(u, pw='demo1234'): await pg.evaluate("([u, w]) => STEM.store.signOut().then(() => STEM.store.signIn(u, w)).then(() => 1)", [u, pw]); await pg.wait_for_timeout(400)
        text = lambda sel='#dyn': pg.evaluate("s => (document.querySelector(s) || {}).innerText || ''", sel)
        call = lambda js: pg.evaluate(f"Promise.resolve().then(() => {js}).then(r => r === undefined ? 'done' : r, e => 'ERR ' + e.message)")
        await pg.goto(B); await pg.wait_for_function('window.STEM && STEM.state && STEM.state.labs')

        # ---------- a visitor ----------
        await go('sponsor', '.spcard'); t = await text(); check('18,000' in t and '60,000' in t, 'a visitor sees how much a competition needs and has', t[:300])
        check(await pg.locator('.fgive[href="#login"]').count() == 1, 'a visitor is asked to log in before supporting')
        await go('competition/cup-2026-r1', '.cfund'); t = await text('.cfund'); check('7,500' in t and '1,200' in t and '10%' in t, 'the competition page shows what the money was used for and the organizers’ part', t)

        # ---------- the playground ----------
        await as_('elizabeth', 'admin123'); await go('my/challenges/organize/start', '.pgposter')
        await pg.click('.pgideas button:has-text("Invention fair")'); check('Invention fair' in await text('.pgposter') and 'Tool box' in await text('.pgposter'), 'an idea fills the form and the poster')
        check(await pg.is_visible('.tsize'), 'a hackathon asks for the team size')
        await pg.fill('.cstart [name=title]', 'Invention day'); check('Invention day' in await text('.pgposter'), 'the poster changes while typing')
        await pg.fill('.cstart [name=goal]', '5000'); await pg.click('.cstart .btn.y'); await pg.wait_for_selector('.cedit'); cid = pg.url.split('/')[-1]
        c = await call(f"STEM.store.competitionPublic('{cid}').then(() => STEM.store.getCompetition('{cid}'))"); check(c['title'] == 'Invention day' and c['status'] == 'draft' and c['color'] == '#b45309' and c['subject'] == 'Engineering', 'it makes a draft with the chosen colour and subject', c)
        check((await call(f"STEM.store.listPrizes('{cid}')"))[0]['title'] == 'Tool box', 'the prizes are saved')
        check(await pg.locator('.otabs a').count() == 4 and await pg.locator('.otabs [aria-current=page]').inner_text() == 'Details', 'the four steps are one row of buttons on every page')
        check((await call('STEM.store.competitionsToFund()')).__len__() == 1, 'a draft is not shown to sponsors')
        check('at most 30' in str(await call(f"STEM.store.setCompetitionFunding('{cid}', {{ goal: 5000, share: 40 }})")), 'the organizers cannot keep more than 30 in 100')
        await call(f"STEM.store.openRound('{cid}')")
        await go(f'my/challenges/organize/{cid}/money', '.fset'); await pg.fill('.fset [name=note]', 'Tools for ten teams'); await pg.select_option('.fset [name=share]', '10'); await pg.click('.fset .btn.y'); await pg.wait_for_timeout(500)
        m = await call(f"STEM.store.competitionMoney('{cid}')"); check(m['share'] == 10 and m['note'] == 'Tools for ten teams' and m['open'], 'the organizer says what is needed', m)

        # ---------- who may give ----------
        await as_('demo.liya'); check('Only an adult' in str(await call(f"STEM.store.offerCompetitionFund('{cid}', {{ name: 'Liya', amount: 100 }})")), 'a student cannot sponsor')
        await go(f'competition/{cid}', '.cfund'); check(await pg.locator('.cfund button.fgive').count() == 0 and 'An adult' in await text('.cfund'), 'a student gets no button, only the reason')
        parent = await pg.evaluate("() => (JSON.parse(localStorage.dscDemoDB_v8).users.find(u => u.role === 'parent' && u.password) || {})"); await as_(parent['username'], parent['password'])
        await go('my/challenges/sponsor', '.spcard'); await pg.click('.spcard:has-text("Invention day") .fgive'); await pg.wait_for_selector('.foform')
        await pg.fill('.foform [name=name]', 'Tana Hardware'); await pg.click('.foform .fquick [data-n="5000"]'); check(await pg.input_value('.foform [name=amount]') == '5000', 'an amount can be chosen with one tap')
        await pg.click('.foform .btn.y'); await pg.wait_for_selector('.foffer'); check('Waiting for an answer' in await text('.fmine'), 'the offer waits for an answer')
        check('waiting for the organizers' in str(await call(f"STEM.store.offerCompetitionFund('{cid}', {{ name: 'Again', amount: 100 }})")), 'a second offer waits for the first answer')

        # ---------- the organizer answers ----------
        await as_('elizabeth', 'admin123'); await go(f'my/challenges/organize/{cid}/money', '.fans'); check('Tana Hardware' in await text('.foffer'), 'the organizer sees the offer')
        await pg.click('.fans .btn.y'); await pg.wait_for_timeout(300); check('Write where' in await text('.fans .formmsg'), 'yes needs the place to send the money')
        await pg.fill('.fans [name=to]', 'Telebirr 0911 000000, Supademy'); await pg.click('.fans .btn.y'); await pg.wait_for_timeout(500); check('Waiting for the money' in await text('.foffer'), 'the offer is accepted')
        check('money that arrived' in str(await call(f"STEM.store.addCompetitionSpend('{cid}', {{ kind: 'prize', what: 'Tools', amount: 10 }})")), 'nothing can be used before money arrives')

        await as_(parent['username'], parent['password']); await go('my/challenges/sponsor', '.fsent'); check('0911 000000' in await text('.fmine'), 'the sponsor sees where to send it')
        await pg.fill('.fsent [name=ref]', 'ch7 abc12'); await pg.click('.fsent .btn.y'); await pg.wait_for_timeout(500); check('Sent' in await text('.fmine'), 'the sponsor says it is sent')

        await as_('elizabeth', 'admin123'); await go(f'my/challenges/organize/{cid}/money', '.fgot'); check('CH7ABC12' in await text('.foffer'), 'the organizer sees the payment number')
        await pg.click('.fgot'); await pg.click('.modal .yes'); await pg.wait_for_selector('.fspend'); check('5,000' in await text('.fnums'), 'the money arrived')
        await pg.fill('.fspend [name=what]', 'Ten tool boxes'); await pg.fill('.fspend [name=amount]', '4000'); await pg.click('.fspend .btn'); await pg.wait_for_selector('.fuse'); check('1,000' in await text('.dgrid2') and 'Ten tool boxes' in await text('.fuse'), 'what it was used for is written down')
        check('part the organizers' in str(await call(f"STEM.store.addCompetitionSpend('{cid}', {{ kind: 'organizer', what: 'Our work', amount: 501 }})")), 'the organizers keep no more than they said')

        await as_(parent['username'], parent['password']); await go('my/challenges/sponsor', '.fmine .fuse'); check('Ten tool boxes' in await text('.fmine') and 'people took part' in await text('.fmine'), 'the sponsor sees what the money did')
        await pg.evaluate("STEM.store.signOut().then(() => 1)"); await go(f'competition/{cid}', '.cfund'); check('Tana Hardware' in await text('.asponsors') and '0911' not in await text(), 'the name is on the public page, the account number is not')

        # ---------- a phone ----------
        await pg.set_viewport_size({'width': 390, 'height': 800})
        for r, at in (('sponsor', '.spcard'), (f'competition/{cid}', '.cfund')):
            await go(r, at); check(await pg.evaluate('document.documentElement.scrollWidth <= innerWidth + 1'), f'#{r} fits a phone')
        await as_('elizabeth', 'admin123')
        for r, at in ((f'my/challenges/organize/{cid}/money', '.fset'), ('my/challenges/organize/start', '.pgposter')):
            await go(r, at); check(await pg.evaluate('document.documentElement.scrollWidth <= innerWidth + 1'), f'#{r} fits a phone')
        check(not errs, 'no page errors', errs[:3]); await br.close()

asyncio.run(main())
print('FAILED: ' + ', '.join(fails) if fails else 'Competition money: all good')
sys.exit(1 if fails else 0)
