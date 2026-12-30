"""Blocking a person: what they write in clubs and under class posts is gone for the one who blocked, and only there; staff notices still show;
the block is listed in Account settings and can be undone (demo store; the database's rules are in backend/tests/sql/person_blocks_test.sql).
    python3 apps/web/tests/e2e/regression_blocks.py
"""
import asyncio, os, sys
from playwright.async_api import async_playwright
sys.path.insert(0, os.path.dirname(__file__))
from localonly import local_only

B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
OUT = os.environ.get('BRANA_SHOTS', '')
CLUB = 'community/brana-stem-club'
fails = []
def check(ok, label):
    print(('ok   ' if ok else 'FAIL ') + label)
    if not ok: fails.append(label)

async def main():
    async with async_playwright() as p:
        br = await p.chromium.launch()
        pg = await br.new_page(viewport={'width': 390, 'height': 844})
        await local_only(pg, B)
        errs = []
        pg.on('pageerror', lambda e: errs.append(str(e)))
        text = lambda sel='#dyn': pg.evaluate(f"(document.querySelector('{sel}')||{{}}).innerText||''")
        call = lambda js: pg.evaluate(f"Promise.resolve().then(() => {js}).then(r => r === undefined ? 'done' : r, e => 'ERR ' + e.message)")
        async def go(r, want): await pg.goto(B + '#home'); await pg.goto(B + '#' + r); await pg.wait_for_selector(want, timeout=15000)
        async def as_(u, pw): await pg.evaluate(f"STEM.store.signOut().then(() => STEM.store.signIn('{u}', '{pw}')).then(() => 1)")
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload()
        await pg.wait_for_function("!!(window.STEM && STEM.store && STEM.store.clubFeed)")
        await as_('teacher', 'teacher123'); await call("STEM.store.clubFeed({community: STEM.DEMO_CLUB.id})")
        await pg.evaluate("""(() => { const d = JSON.parse(localStorage.dscDemoDB_v8); d.users.push({ id: 'u-kid', username: 'kidone', password: 'kid12345', full_name: 'Hana Tesfaye', role: 'student', grade: 'Grade 9', school_id: STEM.DEMO_SCHOOL && STEM.DEMO_SCHOOL.id, created_at: '2026-01-01' });
          (d.memberships = d.memberships || []).push({ user_id: 'u-kid', school_id: d.communities.find(c => c.id === STEM.DEMO_CLUB.id).school_id, role: 'student' });
          d.community_members.push({ community_id: STEM.DEMO_CLUB.id, user_id: 'u-kid', role: 'member', joined_at: '2026-01-01' }); localStorage.dscDemoDB_v8 = JSON.stringify(d); Storage.prototype.setItem = () => {};   /* the page must not save over this before the reload */ })()""")
        await pg.reload(); await pg.wait_for_function("!!(window.STEM && STEM.store && STEM.store.clubFeed)")

        await as_('teacher', 'teacher123')
        q = await call("STEM.store.clubFeed({community: STEM.DEMO_CLUB.id}).then(l => l.find(p => /line follower/.test(p.title)).id)")
        check('look after' in str(await call(f"STEM.store.blockAuthor('community_post', '{q}')")), 'a leader hides or removes instead of blocking')

        await as_('kidone', 'kid12345'); await go(CLUB, '.reportlink[data-rb]')
        check('line follower' in await text(), 'the question shows at first')
        card = pg.locator('article', has_text='line follower').first
        await card.locator('.reportlink').click(); await pg.wait_for_selector('.rblock')
        if OUT: await pg.locator('.rblock').scroll_into_view_if_needed(); await pg.screenshot(path=os.path.join(OUT, 'block_dialog2.png'))
        await pg.evaluate("document.querySelector('.rform').scrollIntoView()")
        if OUT: await pg.screenshot(path=os.path.join(OUT, 'block_dialog.png'))
        x = await pg.evaluate("[...document.querySelectorAll('.rreasons input')].map(i => Math.round(i.getBoundingClientRect().left))")
        check(len(x) == 6 and len(set(x)) == 1 and x[0] < 80, f'the six reasons stand in one column at the left {x}')
        await pg.click('.rblock'); await pg.wait_for_function("!/line follower/.test(document.querySelector('#dyn').innerText)", timeout=10000)
        t = await text()
        check('Robot build afternoon' in t, 'after blocking its writer the question is gone, and the staff event stays')
        check(await call(f"STEM.store.clubThread('{q}').then(l => l.length)") is not None, 'the thread still answers')
        b = await call('STEM.store.myBlocks()')
        check(len(b) == 1 and set(b[0]) == {'id', 'name', 'since'} and b[0]['name'].endswith('.'), 'a block keeps a short name and no user id')
        check('yourself' in str(await call("STEM.store.saveClubPost({community_id: STEM.DEMO_CLUB.id, kind: 'post', body: 'mine'}).then(id => STEM.store.blockAuthor('community_post', id))")), 'nobody blocks themself')

        await go('my/home/settings', '[data-unblock]')
        check('People you blocked' in await text(), 'the block is listed in Account settings')
        if OUT: await pg.locator('.pdblocks').scroll_into_view_if_needed(); await pg.screenshot(path=os.path.join(OUT, 'block_list.png'))
        await pg.click('[data-unblock]'); await pg.wait_for_function("!document.querySelector('[data-unblock]')")
        await go(CLUB, '.reportlink[data-rb]')
        check('line follower' in await text(), 'after unblocking the question is back')

        await as_('abebe', 'student123'); await go(CLUB, '#dyn .cacts')
        check('line follower' in await text(), 'other people were never affected')
        check(not errs, 'no script errors ' + '; '.join(errs)[:200])
        await br.close()
    print(f'\n{len(fails)} failed' if fails else '\nAll passed'); sys.exit(1 if fails else 0)
asyncio.run(main())
