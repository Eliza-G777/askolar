# A tutor makes a course from links in a few minutes, adds lessons later, and shows their YouTube on their page. Demo mode; YouTube itself is never asked.
# Run through apps/web/tests/e2e/run_all.py.
import os, asyncio
from playwright.async_api import async_playwright
from localonly import local_only
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
LINKS = 'Week 1: Limits\nWhat a limit is | https://www.youtube.com/watch?v=WUvTyaaNkzM\nhttps://youtu.be/9vKqVkMQHKk\nWeek 2: Derivatives\nThe power rule | https://www.youtube.com/watch?v=S0_qX4VJhMQ\nhttps://example.org/page'


async def login(pg, u):
    await pg.goto(B + '#login'); await pg.wait_for_selector('form.login [name=u]')
    await pg.fill('form.login [name=u]', u); await pg.fill('form.login [name=p]', 'demo1234'); await pg.click('form.login button[type=submit]'); await pg.wait_for_function('STEM.state.user')


async def main():
    fails = []

    def check(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        br = await p.chromium.launch(); cx = await br.new_context(viewport={'width': 1280, 'height': 900}); await local_only(cx, B); pg = await cx.new_page(); errs = []
        pg.on('pageerror', lambda e: errs.append(str(e)))
        await login(pg, 'demo.tutor')
        await pg.goto(B + '#my/tutors/courses'); link = pg.locator('a[href="#my/tutors/make"]').first; await link.wait_for(); await link.click()
        await pg.wait_for_selector('.cmaker .cmlinks')
        titles = lambda: pg.locator('.cmt').evaluate_all('a => a.map(x => x.value)')
        await pg.click('.cmadd'); check('at least one link' in await pg.inner_text('.cmsg'), 'an empty box says what to do')
        await pg.fill('.cmaker [name=title]', 'Calculus from the start'); await pg.fill('.cmaker [name=description]', 'Understand limits and find any derivative.')
        await pg.fill('.cmlinks', LINKS); await pg.click('.cmadd'); await pg.wait_for_selector('.cmweek li')
        check(await titles() == ['What a limit is', '', 'The power rule'], 'three links make three lessons, with the titles that were written')
        check(await pg.locator('.cmwt').evaluate_all('a => a.map(x => x.value)') == ['Week 1: Limits', 'Week 2: Derivatives'], 'and two weeks')
        check(await pg.input_value('.cmlinks') == 'https://example.org/page' and 'not a link to YouTube' in await pg.inner_text('.cmsg'), 'a link that does not fit stays in the box and is explained')
        await pg.fill('.cmlinks', 'https://www.youtube.com/watch?v=WUvTyaaNkzM'); await pg.click('.cmadd'); await pg.wait_for_function("/already/.test(document.querySelector('.cmsg').textContent)")
        check(await pg.locator('.cmt').count() == 3, 'the same video is not added twice')
        await pg.click('.cmsave'); check('title' in await pg.inner_text('.cmsaved') and await pg.locator('.cmt').nth(1).evaluate('e => e === document.activeElement'), 'a lesson without a title is asked for, and the cursor is there')
        await pg.locator('.cmt').nth(1).fill('Limits from a graph'); await pg.locator('li[data-i="1"] .up').click()
        check(await titles() == ['Limits from a graph', 'What a limit is', 'The power rule'], 'a lesson moves up')
        await pg.goto(B + '#my/tutors'); await pg.wait_for_selector('#dyn .dash'); await pg.goto(B + '#my/tutors/make'); await pg.wait_for_selector('.cmweek li')
        check(await titles() == ['Limits from a graph', 'What a limit is', 'The power rule'] and await pg.input_value('.cmaker [name=title]') == 'Calculus from the start', 'leaving the page loses nothing')
        await pg.check('.cmaker [name=free]'); await pg.check('.cmaker [name=published]'); await pg.click('.cmsave'); await pg.wait_for_selector('.cmdone')
        cid = (await pg.get_attribute('.cmdone a.btn.y', 'href'))[len('#course-'):]
        d = await pg.evaluate("async id => { const c = await STEM.store.getCourse(id); return { t: c.course.title, pub: c.course.published, units: c.units.map(u => u.title), ls: c.lessons.map(l => [l.title, l.video_url, !!l.free_preview]) } }", cid)
        check(d['t'] == 'Calculus from the start' and d['pub'] and d['units'] == ['Week 1: Limits', 'Week 2: Derivatives'], 'the course is saved, open, with its weeks')
        check([x[0] for x in d['ls']] == ['Limits from a graph', 'What a limit is', 'The power rule'] and d['ls'][2][1].endswith('S0_qX4VJhMQ') and [x[2] for x in d['ls']] == [True, False, False], 'its lessons are in order and only the first is free')
        check(await pg.evaluate("localStorage.getItem('askolarCourseDraft')") is None, 'the draft is gone once it is saved')
        # more lessons later: the old ones stay
        await pg.goto(B + '#my/tutors/make/' + cid); await pg.wait_for_selector('.cmaker .cmlinks'); await pg.fill('.cmlinks', 'The chain rule | https://youtu.be/YG15m2VwSjA'); await pg.click('.cmadd'); await pg.wait_for_selector('.cmweek li'); await pg.click('.cmsave'); await pg.wait_for_selector('.cmdone')
        check(await pg.evaluate("async id => (await STEM.store.getCourse(id)).lessons.map(l => l.title)", cid) == ['Limits from a graph', 'What a limit is', 'The power rule', 'The chain rule'], 'lessons are added after the old ones')
        # the tutor's own YouTube
        await pg.goto(B + '#my/tutors/profile'); await pg.wait_for_selector('[name=channel]')
        bad = await pg.evaluate("STEM.store.saveTutorProfile({ channel_url: 'https://evil.example/@me' }).then(() => 'saved', e => e.message)"); check(bad != 'saved', 'another website is not a channel: ' + bad)
        await pg.fill('[name=channel]', 'youtube.com/@demo.tutor'); await pg.fill('[name=tube]', 'My way to teach | https://youtu.be/WUvTyaaNkzM')
        await pg.evaluate("document.querySelector('[name=channel]').form.requestSubmit()"); await pg.wait_for_function("STEM.store.tutorPage(STEM.state.user.username).then(t => (t.videos || (t.tutor || {}).videos || []).length === 1)")
        await pg.goto(B + '#tutor/demo.tutor'); await pg.wait_for_selector('.ytshelf .tubev'); check(await pg.inner_text('.ytshelf .tubev b') == 'My way to teach' and await pg.locator('.ytshelf iframe').count() == 0, 'the video is on their page, and nothing of YouTube loads before it is played')
        await pg.click('.ytshelf .tubev'); check((await pg.get_attribute('.ytshelf iframe', 'src')).startswith('https://www.youtube-nocookie.com/embed/WUvTyaaNkzM'), 'a tap plays it on the page')
        # someone who is not a tutor
        other = await (await br.new_context(viewport={'width': 380, 'height': 800})).new_page(); await local_only(other.context, B); await login(other, 'demo.liya'); await other.goto(B + '#my/tutors/make'); await other.wait_for_timeout(800)
        check(await other.locator('.cmaker').count() == 0, 'a student has no course maker')
        phone = await (await br.new_context(viewport={'width': 380, 'height': 800})).new_page(); await local_only(phone.context, B); await login(phone, 'demo.tutor'); await phone.goto(B + '#my/tutors/make'); await phone.wait_for_selector('.cmlinks')
        await phone.fill('.cmlinks', LINKS); await phone.click('.cmadd'); await phone.wait_for_selector('.cmweek li')
        check(await phone.evaluate('document.documentElement.scrollWidth <= innerWidth') and await phone.locator('.cmbtn button').evaluate_all('a => a.every(b => b.offsetWidth >= 44 && b.offsetHeight >= 44)'), 'it fits a phone, with buttons big enough to tap')
        check(not errs, f'no script errors {errs[:2]}')
        await br.close()
    print(f'{len(fails)} problem(s)'); raise SystemExit(1 if fails else 0)

asyncio.run(main())
