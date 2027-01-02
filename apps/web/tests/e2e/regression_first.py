# Supademy 1.1, item 7: the first minute on the front page (space/first-minute.js). Run through run_all.py.
# The swing tells the truth, every door has a piece that works, the four "Why Supademy" lines show what they say, and the time a visitor spends here
# is offered to the account they make. About a minute, most of it swinging.
import asyncio, os
from playwright.async_api import async_playwright
from localonly import local_only
B = os.environ.get('BRANA_URL', 'http://localhost:8770/'); FAILS = []
def ok(c, m):
    print(('ok   ' if c else 'FAIL ') + m, flush=True)
    if not c: FAILS.append(m)
async def front(b, w=1280, lang='', **k):
    c = await b.new_context(viewport={'width': w, 'height': 850}, **k)
    if lang: await c.add_init_script(f"if(!localStorage.dscLang)localStorage.setItem('dscLang','{lang}')")
    pg = await c.new_page(); await local_only(pg, B); pg.errs = []; pg.on('pageerror', lambda e: pg.errs.append(str(e)))
    await pg.goto(B); await pg.wait_for_function("!!(window.STEM && STEM.firstMinute && document.querySelector('[data-view=home]').__first)", timeout=60000); return c, pg
MARKS = "[...document.querySelectorAll('.fmmarks')].map(g => [...g.children].map(l => +l.getAttribute('x1')))"

async def swing(b):
    c, pg = await front(b)
    for n, (guess, right, word) in enumerate([(2, True, 'same time'), (0, False, 'shorter string'), (0, True, 'Moon pulls less')]):
        await pg.click(f'[data-g="{guess}"]'); await pg.wait_for_selector('.fmopts :is([data-next],[data-over])', timeout=25000)
        said, (a, z) = await pg.inner_text('.fmsay'), await pg.evaluate(MARKS)
        ok(('You were right' if right else 'Surprised') in said and word in said, f'question {n + 1} answers what was said: {said[:60]}')
        if n == 0: ok(len(a) == len(z) >= 3 and all(abs(x - y) < 1 for x, y in zip(a, z)), f'a heavy and a light bob leave their marks at the same places {a} {z}')
        if n == 1: ok(len(z) > len(a), f'the shorter string makes more marks {len(z)} to {len(a)}')
        if n == 2: ok(len(a) > len(z), f'on the Moon there are fewer {len(z)} to {len(a)}')
        if n < 2: await pg.click('[data-next]')
    ok(await pg.get_attribute('.fmopts a', 'href') == '#pendulum-energy' and 'comes with you' in said, 'at the end: the whole lab, and that the time can be kept')
    await pg.click('[data-over]')
    box = await pg.locator('.fmbob circle').first.bounding_box(); x, y = box['x'] + box['width'] / 2, box['y'] + box['height'] / 2
    await pg.mouse.move(x, y); await pg.mouse.down(); await pg.mouse.move(x - 90, y - 20, steps=4); pulled = await pg.evaluate("document.querySelector('.fmbob').getAttribute('transform')")
    await pg.mouse.up(); await pg.wait_for_timeout(2600); got = await pg.evaluate(MARKS)
    ok('rotate(0' not in pulled and len(got[0]) >= 1 and not got[1], f'a bob can be pulled by hand, and only that one swings {pulled} {got}')
    kept = await pg.evaluate("JSON.parse(sessionStorage.getItem('supademyCarry') || '[]')")
    ok(len(kept) == 3 and all(k['lab'] == 'pendulum-energy' and 5 <= k['secs'] <= 60 and k['inter'] >= 1 for k in kept), f'the time is kept for the account {kept}')
    await pg.evaluate("STEM.store.signIn('abebe', 'student123')"); await pg.wait_for_selector('.yes', timeout=15000)
    ok(await pg.get_by_text('Keep this in your account?').count() == 1, 'after signing in the person is asked about it')
    before = await pg.evaluate("STEM.store.myProgress().then(r => (r.find(x => x.lab_id === 'pendulum-energy') || {}).seconds || 0)"); await pg.click('.yes'); await pg.wait_for_timeout(900)
    after = await pg.evaluate("STEM.store.myProgress().then(r => (r.find(x => x.lab_id === 'pendulum-energy') || {}).seconds || 0)")
    ok(after == before + sum(k['secs'] for k in kept), f'yes puts it there: {before} to {after} seconds'); ok(not pg.errs, f'no page errors {pg.errs[:2]}'); await c.close()

async def pieces(b, w):
    c, pg = await front(b, w); at = f'at {w} px'
    shown = lambda: pg.evaluate("[...document.querySelectorAll('.fmpanel')].filter(e => e.getClientRects().length).map(e => e.id)")
    if w > 860: ok(await shown() == ['fmp-student'], f'{at} the student\'s phone stands beside the list')
    else: await pg.click('[data-door=student]'); ok(await shown() == ['fmp-student'] and await pg.evaluate("document.querySelector('#fmp-student').closest('li') !== null"), f'{at} a pressed row opens right below itself')
    await pg.click('[data-door=parent]'); await pg.click('.fmweek [data-d="4"]'); ok(await shown() == ['fmp-parent'] and 'Lab report handed in' in await pg.inner_text('.fmday'), f'{at} parent: a day tells what was done')
    await pg.click('#fmp-parent .fmrow button'); ok('Sent' in await pg.inner_text('#fmp-parent .fmrow'), f'{at} parent: a cheer is sent')
    await pg.click('[data-door=teacher]'); await pg.click('.fmreg [data-n="1"]'); await pg.click('.fmreg [data-n="3"]'); await pg.click('.fmreg [data-n="3"]')
    ok((await pg.inner_text('#fmp-teacher p')).split() == ['3', 'Here', '1', 'Late', '1', 'Absent'], f'{at} teacher: the register counts')
    await pg.click('[data-door=school]'); await pg.fill('.fmcode input', 'AAAA'); await pg.click('.fmcode button'); no = await pg.locator('.fmres').count()
    await pg.fill('.fmcode input', 'k7mq 2xra 9tph'); await pg.click('.fmcode button'); ok(no == 0 and await pg.locator('.fmres td').count() == 6, f'{at} school: only the right code opens the result')
    await pg.click('[data-door=tutor]'); first = await pg.inner_text('.fmtot b'); await pg.select_option('#fmp-tutor select', '2'); second = await pg.inner_text('.fmtot b'); ok(first == '7,800 ETB' and second == '520 EUR', f'{at} tutor: the sum follows the sliders and the money {first}, {second}')
    ok(await pg.evaluate("[...document.querySelectorAll('#fmp-parent,#fmp-teacher,#fmp-school,#fmp-tutor')].every(e => e.querySelector('.fmeg'))"), f'{at} every made-up piece says it is an example')
    line = pg.locator('#fmWhy summary'); await pg.click('#fmWhy .fmsw'); ok('sent when you are back' in await pg.inner_text('.fmoff'), f'{at} without internet: what goes on')
    await line.nth(2).click(); await pg.click('.fmask .ghost'); await pg.fill('.fmask input', '5'); await pg.click('.fmask .y'); ok(await pg.locator('.fmhints li').count() == 1 and 'Yes' in await pg.inner_text('#fmWhy [data-why=hints] [role=status]'), f'{at} hints come one at a time')
    await line.nth(3).click(); a = await pg.inner_text('.fmboard .me'); await pg.click('[data-why=names] [data-i="2"]'); z = await pg.inner_text('.fmboard .me'); ok('Student 4821' in a and 'Liya G.' in z, f'{at} the name on the board follows the choice')
    small = await pg.evaluate("[...document.querySelectorAll('[data-view=home] :is(.fmlab, .fmdoors, .fmwhy) :is(button, summary, .who a, select)')].filter(e => e.getClientRects().length && e.getBoundingClientRect().height < 32).map(e => e.textContent)")
    wide = await pg.evaluate("document.documentElement.scrollWidth - innerWidth"); ok(not small and wide <= 0, f'{at} everything is large enough to press and nothing sticks out {small} {wide}')
    await line.nth(1).click(); await pg.click('#fmWhy [data-setlang=sw]'); await pg.wait_for_function("document.querySelector('.whosec h2').textContent !== 'Who are you?'", timeout=15000); await pg.wait_for_timeout(800)
    ok('nzito mara sita' in await pg.inner_text('.fmsay') and 'lugha yako' in await pg.inner_text('#fmWhy') and not pg.errs, f'{at} a language button changes the page, this part too {pg.errs[:2]}'); await c.close()

async def quiet(b):
    c = await b.new_context(viewport={'width': 1280, 'height': 850}, java_script_enabled=False); pg = await c.new_page(); await pg.goto(B)
    ok(await pg.locator('.fmbob').count() == 2 and await pg.locator('.who a').count() == 5, 'the drawing and the five ways in are in the page itself'); await c.close()

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(); await quiet(b); await pieces(b, 1280); await pieces(b, 390); await swing(b); await b.close()
    print('FAILED: ' + str(len(FAILS)) if FAILS else 'All checks passed.'); raise SystemExit(1 if FAILS else 0)
asyncio.run(main())
