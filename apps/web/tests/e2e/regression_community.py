"""Clubs and the community feed: joining, posting, replies, events, moderation, reports, and what visitors, other
schools and non-members can never see (demo store, which copies the database rules; those are in backend/tests/sql/community_test.sql).
    python3 apps/web/tests/e2e/regression_community.py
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
        pg = await br.new_page(viewport={'width': 1280, 'height': 900})
        await local_only(pg, B)
        errs = []
        pg.on('pageerror', lambda e: errs.append(str(e)))
        async def go(r, t=900): await pg.goto(B + '#home'); await pg.goto(B + '#' + r); await pg.wait_for_timeout(t)
        text = lambda sel='#dyn': pg.evaluate(f"(document.querySelector('{sel}')||{{}}).innerText||''")
        async def as_(u, pw): await pg.evaluate(f"STEM.store.signOut().then(() => STEM.store.signIn('{u}', '{pw}')).then(() => 1)"); await pg.wait_for_timeout(700)
        out = lambda: pg.evaluate("STEM.store.signOut().then(() => 1)")
        call = lambda js: pg.evaluate(f"Promise.resolve().then(() => {js}).then(r => r === undefined ? 'done' : r, e => 'ERR ' + e.message)")
        cid = "STEM.DEMO_CLUB.id"
        async def shot(n):
            if OUT: await pg.screenshot(path=os.path.join(OUT, n + '.png'), full_page=True)
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)

        # ---------- Visitors ----------
        await go(CLUB)
        t = await text()
        check('Robot build afternoon' in t and 'What we build this term' in t, 'a visitor sees the posts the club made public')
        check('line follower' not in t and 'Abebe' not in t and 'reply' not in t.lower(), 'and no question, reply or name')
        check(await pg.evaluate("STEM.store.publicClubPosts(STEM.DEMO_CLUB.id).then(l => l.every(x => !('author' in x) && !('author_id' in x) && !('likes' in x)))"), 'the data itself carries no names')
        await shot('club_visitor')
        check('ERR' in str(await call(f"STEM.store.clubFeed({{community: {cid}}})")), 'a visitor cannot read the feed')

        # ---------- A student who is not a member asks to join ----------
        await pg.evaluate("(() => { const d = JSON.parse(localStorage.dscDemoDB_v8); d.users.push({ id: 'u-kid', username: 'kidone', password: 'kid12345', full_name: 'Hana Tesfaye', role: 'student', grade: 'Grade 9', created_at: new Date().toISOString() }); localStorage.dscDemoDB_v8 = JSON.stringify(d); })()")
        await pg.reload(); await pg.wait_for_timeout(1200)
        await as_('kidone', 'kid12345'); await go(CLUB)
        t = await text()
        check('Robot build afternoon' in t and 'line follower' not in t, 'a student of the school sees events, not the discussion')
        check('Join the club' in str(await call(f"STEM.store.saveClubPost({{community_id: {cid}, kind: 'post', body: 'hi'}})")), 'and cannot post')
        await pg.click('[data-join]'); await pg.wait_for_timeout(600)
        check('You asked to join' in await text(), 'asking to join')
        check('leaders' in str(await call(f"STEM.store.setClubMember({cid}, 'u-kid', 'accept')")), 'nobody lets themself in')

        # ---------- The leader answers and posts ----------
        await as_('teacher', 'teacher123'); await go(CLUB)
        check('Hana Tesfaye' in await text('.cpeople'), 'the leader sees who asked')
        await shot('club_leader')
        await pg.click('[data-m="accept"]'); await pg.wait_for_timeout(600)
        check('Asked to join' not in await text(), 'and lets them in')
        await go('my/community'); await pg.click('.cnew')
        check(await pg.locator('.ckinds label:visible').count() == 4, 'a leader can post announcements and events too')
        await pg.check('.cform [value="event"]'); await pg.fill('.cform [name=title]', 'Star night'); await pg.fill('.cform [name=starts_at]', '2099-03-01T18:00'); await pg.fill('.cform [name=place]', 'School field')
        await shot('club_compose')
        await pg.click('.cform .btn.y'); await pg.wait_for_timeout(700)
        check('Star night' in await text('.cplist') and 'School field' in await text('.cplist'), 'the event is in the feed')

        check('ERR' not in str(await call("STEM.store.blogSave({ title: 'How our club began', body: 'It began with one lamp.', published: true })")), 'a story')

        # ---------- The member takes part ----------
        await as_('kidone', 'kid12345')
        check(await pg.evaluate("STEM.store.listNotifications(30).then(l => l.some(n => n.kind === 'community.joined') && l.some(n => n.kind === 'community.event' && /^#community\\//.test(n.link)))"), 'the member hears about joining and the event')
        await go('my/community')
        t = await text()
        check('line follower' in t and 'Story' in t, 'one feed: club posts and stories together')
        await shot('feed')
        await pg.click('.cnew'); check(await pg.locator('.ckinds label:visible').count() == 2, 'a member can write a post or a question')
        await pg.fill('.cform [name=body]', 'Call me on 0911 234 567'); await pg.click('.cform .btn.y'); await pg.wait_for_timeout(300)
        check('phone numbers' in await text('.cform .formmsg'), 'a phone number is refused')
        await pg.fill('.cform [name=title]', 'Which sensor is best?'); await pg.fill('.cform [name=body]', 'For a <b>dark</b> floor'); await pg.check('.cform [value=question]'); await pg.click('.cform .btn.y'); await pg.wait_for_timeout(700)
        check('<b>dark</b>' in await text('.cplist'), 'posts are plain text')
        await pg.click('[data-f="event"]'); await pg.wait_for_timeout(200)
        t = await text('.cplist'); check('Star night' in t and 'Which sensor' not in t, 'the filter shows events only')
        await go('my/community/events'); ev = pg.locator('.cpost', has_text='Star night')
        await ev.locator('[data-act=like]').click(); await pg.wait_for_timeout(300)
        check(await ev.locator('[data-act=like]').get_attribute('aria-pressed') == 'true', 'saying "I am going"')
        check('leaders' in str(await call(f"STEM.store.saveClubPost({{community_id: {cid}, kind: 'announcement', title: 'x'}})")), 'a member cannot post an announcement')
        q = await pg.evaluate(f"STEM.store.clubFeed({{community: {cid}}}).then(l => l.find(x => /line follower/.test(x.title)).id)")
        await go(f'{CLUB}/{q}'); await pg.fill('.creply textarea', 'Mine did that too.'); await pg.click('.creply .btn'); await pg.wait_for_timeout(700)
        check('Mine did that too.' in await text('.creplies'), 'replying to a post')
        await shot('thread')
        await pg.click('.cpost .reportlink'); await pg.check('[name=reason][value=other]'); await pg.click('.rform .btn.y'); await pg.wait_for_timeout(500)
        check('cannot change' in str(await call(f"STEM.store.deleteClubPost('{q}')")) and 'leaders' in str(await call(f"STEM.store.moderateClub('community_post', '{q}', true, '')")), 'a member cannot delete or hide someone else\'s post')

        # ---------- Moderation ----------
        await as_('teacher', 'teacher123')
        check(await pg.evaluate(f"STEM.store.listModeration('open').then(l => l.some(r => r.target_type === 'community_post' && r.target_link === '#{CLUB}/{q}'))"), 'the report reaches the school\'s moderation list')
        mine = await pg.evaluate(f"STEM.store.clubFeed({{community: {cid}}}).then(l => l.find(x => x.title === 'Which sensor is best?').id)")
        await go(f'{CLUB}/{mine}'); await pg.click('[data-act=hide]'); await pg.fill('.dlg [name=reason]', 'Please ask in class'); await pg.click('.dlg .btn.y'); await pg.wait_for_timeout(600)
        check('Hidden' in await text('.cpost'), 'a leader hides a post')
        await as_('abebe', 'student123')
        check(await pg.evaluate(f"STEM.store.clubFeed({{community: {cid}}}).then(l => l.every(x => x.id !== '{mine}'))"), 'members no longer see it')
        await as_('kidone', 'kid12345')
        check(await pg.evaluate("STEM.store.listNotifications(30).then(l => l.some(n => n.kind === 'community.hidden' && n.body === 'Please ask in class'))"), 'its author is told why')

        # ---------- Another school ----------
        await as_('demo.liya', 'demo1234')
        check(await call(f"STEM.store.clubFeed({{community: {cid}}})") == [] and await call(f"STEM.store.clubThread('{q}')") == [], 'a student of another school reads nothing of the feed')
        check('only for people of its school' in str(await call(f"STEM.store.joinClub({cid})")), 'and cannot join')
        await go(CLUB); t = await text()
        check('What we build this term' in t and 'line follower' not in t and await pg.locator('[data-join]').count() == 0, 'they see only what is public')

        # ---------- School admin makes a club; phone; menu ----------
        await as_('elizabeth', 'admin123'); await go('my/community/clubs'); await pg.click('.cadd')
        await pg.fill('.dlg [name=name]', 'Reading circle'); await pg.select_option('.dlg [name=visibility]', 'school'); await pg.click('.dlg .btn.y'); await pg.wait_for_timeout(900)
        check('Reading circle' in await text() and 'You lead this club' in await text(), 'an admin makes a club and leads it')
        check('needs a leader' in str(await call("STEM.store.listClubs().then(l => STEM.store.leaveClub(l.find(c => c.name === 'Reading circle').id))")), 'the last leader cannot leave')
        await out(); check(await pg.evaluate("STEM.store.listCommunities().then(l => l.every(c => c.name !== 'Reading circle'))"), 'visitors do not see a club for the school only')
        await as_('abebe', 'student123'); await go('my/community')
        menu = await text('#appSide'); check('Events' in menu and 'soon' not in menu.lower(), 'the menu has no "soon" entries')
        await pg.set_viewport_size({'width': 360, 'height': 740})
        for r in ['my/community', 'my/community/clubs', 'my/community/events', CLUB, f'{CLUB}/{q}']:
            await go(r, 700); w = await pg.evaluate("document.documentElement.scrollWidth"); check(w <= 361, f'{r} fits a phone ({w}px)')
            await shot('m_' + r.replace('/', '_')[:30])
        check(not errs, f'no script errors {errs[:3]}')
        await br.close()
    print('\nAll community checks passed' if not fails else f'\n{len(fails)} failed: {fails}')
    sys.exit(1 if fails else 0)

asyncio.run(main())
