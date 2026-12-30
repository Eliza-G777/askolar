"""The phone on the home page shows one lab for each of physics, maths and biology, one after the other; a tap on a subject
holds its lab, every slide opens that lab, and it stands still for people who ask for less motion."""
import asyncio, os
from playwright.async_api import async_playwright
from localonly import local_only

B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
FAILS = []
def check(ok, what):
    print(('ok   ' if ok else 'FAIL ') + what)
    if not ok: FAILS.append(what)

# holds the film at one moment and says what can be seen
AT = """t => { const d = document.querySelector('.device');
  d.getAnimations({ subtree: true }).forEach(a => { a.pause(); a.currentTime = t; });
  return [...d.querySelectorAll('.phsl')].filter(e => getComputedStyle(e).visibility === 'visible' && +getComputedStyle(e).opacity > .95).map(e => e.getAttribute('href')); }"""
SHOWN = "() => [...document.querySelectorAll('.phsl')].filter(e => getComputedStyle(e).visibility === 'visible' && +getComputedStyle(e).opacity > .95).map(e => e.getAttribute('href'))"

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch()
        for w, h in ((1280, 800), (390, 800)):
            c = await b.new_context(viewport={'width': w, 'height': h}); pg = await c.new_page(); await local_only(pg, B)
            errs = []; pg.on('pageerror', lambda e: errs.append(str(e)))
            await pg.goto(B); await pg.wait_for_selector('.phsub')
            seen = [await pg.evaluate(AT, t) for t in (2500, 7500, 12500, 17500)]
            check(seen == [['#pendulum-energy'], ['#unit-circle'], ['#dissection-lab'], ['#pendulum-energy']], f'at {w} px the phone shows physics, maths and biology in turn, and starts again {seen}')
            fits = await pg.evaluate("[...document.querySelectorAll('.phlab, .phsub, .phsl')].every(e => e.scrollWidth <= e.clientWidth + 1)")
            check(fits and not errs, f'at {w} px nothing sticks out of the slides')
            ids = await pg.evaluate("[...document.querySelectorAll('.phsl')].map(a => a.getAttribute('href').slice(1)).filter(id => STEM.state.labs.some(l => l.id === id))")
            check(len(ids) == 3, 'every slide opens a lab that is really there'); await c.close()
        c = await b.new_context(viewport={'width': 1280, 'height': 800}); pg = await c.new_page(); await local_only(pg, B)
        await pg.goto(B); await pg.wait_for_selector('.phsub')
        for n, lab in ((2, '#unit-circle'), (3, '#dissection-lab'), (1, '#pendulum-energy')):
            await pg.click(f'.phsub label[for=ps{n}]'); await pg.wait_for_timeout(500); got = await pg.evaluate(SHOWN)
            check(got == [lab], f'a tap on subject {n} shows its lab {got}')
        # the page sends people on: every place and every kind of person has a way in, and each way in opens something
        ways = await pg.evaluate("[...document.querySelectorAll('.places a, .who a')].map(a => a.getAttribute('href'))")
        check(await pg.locator('.places a').count() == 6 and len(ways) >= 11 and all(x and x.startswith('#') and len(x) > 1 for x in ways), f'the home page leads to six places and five kinds of people {ways}')
        await c.close()
        c = await b.new_context(viewport={'width': 1280, 'height': 800}, reduced_motion='reduce'); pg = await c.new_page(); await local_only(pg, B)
        await pg.goto(B); await pg.wait_for_selector('.phsub')
        still = await pg.evaluate("""() => ({ moving: document.querySelector('.device').getAnimations({ subtree: true }).length, subjects: document.querySelector('.phsub').innerText.split(/\\s+/).join(' '),
          slides: [...document.querySelectorAll('.phsl')].filter(e => +getComputedStyle(e).opacity > .95).length })""")
        check(still == {'moving': 0, 'subjects': 'Physics Maths Biology', 'slides': 1}, f'with less motion it stands still and still names the three subjects {still}')
        await b.close()
    print('\n' + ('FAILED: ' + str(len(FAILS)) if FAILS else 'All checks passed.'))
    raise SystemExit(1 if FAILS else 0)

asyncio.run(main())
