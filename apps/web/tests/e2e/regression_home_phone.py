"""The phone on the home page: its Labs screen shows one lab for each of physics, chemistry, biology and maths,
every screen gets its turn, a tap on Labs keeps the slides going, and it stands still for people who ask for less motion."""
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
  d.getAnimations({ subtree: true }).forEach(a => { if (/^(scr|scrl|lab|pk.)$/.test(a.animationName)) { a.pause(); a.currentTime = t; } });
  const see = s => [...d.querySelectorAll(s)].filter(e => getComputedStyle(e).visibility === 'visible' && +getComputedStyle(e).opacity > .95);
  return { screens: see('.phscr').map(e => e.className.replace('phscr ', '')), slides: see('.phsl').map(e => e.querySelector('b').textContent),
    named: see('.phsub i').map(e => e.parentNode.textContent) }; }"""

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch()
        for w, h in ((1280, 800), (390, 800)):
            c = await b.new_context(viewport={'width': w, 'height': h}); pg = await c.new_page(); await local_only(pg, B)
            errs = []; pg.on('pageerror', lambda e: errs.append(str(e)))
            await pg.goto(B); await pg.wait_for_selector('.phsub')
            seen = [await pg.evaluate(AT, t) for t in (1500, 4500, 7500, 10500)]
            check([s['named'] for s in seen] == [['Physics'], ['Chemistry'], ['Biology'], ['Maths']] and all(len(s['slides']) == 1 and s['screens'] == ['s1'] for s in seen)
                  and len({s['slides'][0] for s in seen}) == 4, f'at {w} px Labs shows physics, chemistry, biology and maths, one after the other')
            rest = [(await pg.evaluate(AT, t))['screens'] for t in (14400, 19200, 24000, 28800, 33600, 37500)]
            check(rest == [['s2'], ['s3'], ['s4'], ['s5'], ['s6'], ['s1']], f'at {w} px each other screen has its turn and Labs opens the next round')
            fits = await pg.evaluate("[...document.querySelectorAll('.phlab, .phsub, .phsl')].every(e => e.scrollWidth <= e.clientWidth + 1)")
            check(fits and not errs, f'at {w} px nothing sticks out of the slides')
            await c.close()
        c = await b.new_context(viewport={'width': 1280, 'height': 800}); pg = await c.new_page(); await local_only(pg, B)
        await pg.goto(B); await pg.wait_for_selector('.phsub')
        state = "() => document.querySelector('.phsl').getAnimations()[0].playState"
        await pg.locator('.device').hover(); check(await pg.evaluate(state) == 'paused', 'pointing at the phone holds the slide')
        await pg.locator('.phscr.s1 .phtabs label.on, .phscr.s2 label[for=ps1]').first.evaluate('e => e.click()')
        check(await pg.locator('#ps1').is_checked() and await pg.evaluate(state) == 'running', 'choosing Labs keeps its slides going')
        await c.close()
        c = await b.new_context(viewport={'width': 1280, 'height': 800}, reduced_motion='reduce'); pg = await c.new_page(); await local_only(pg, B)
        await pg.goto(B); await pg.wait_for_selector('.phsub')
        still = await pg.evaluate("""() => ({ moving: document.querySelector('.device').getAnimations({ subtree: true }).length, subjects: document.querySelector('.phsub').innerText.split(/\\s+/).join(' '),
          slides: [...document.querySelectorAll('.phsl')].filter(e => +getComputedStyle(e).opacity > .95).length, labs: getComputedStyle(document.querySelector('.s1')).visibility })""")
        check(still == {'moving': 0, 'subjects': 'Physics Chemistry Biology Maths', 'slides': 1, 'labs': 'visible'}, f'with less motion it stands still and still names the four subjects {still}')
        await b.close()
    print('\n' + ('FAILED: ' + str(len(FAILS)) if FAILS else 'All checks passed.'))
    raise SystemExit(1 if FAILS else 0)

asyncio.run(main())
