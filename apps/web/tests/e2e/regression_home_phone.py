"""The phone on the home page turns through five full screens: a lab of physics, maths and biology, then Learn, then Tutors. The headline beside it
turns with it. A tap on a name holds its screen, every screen opens its page, and it stands still for people who ask for less motion."""
import asyncio, os
from playwright.async_api import async_playwright
from localonly import local_only

B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
FAILS = []
def check(ok, what):
    print(('ok   ' if ok else 'FAIL ') + what)
    if not ok: FAILS.append(what)

# holds the film at one moment and says what can be seen
AT = """t => { const d = document.querySelector('.lhero.home');
  d.getAnimations({ subtree: true }).forEach(a => { a.pause(); a.currentTime = t; });
  return NOW(); }""".replace('NOW()', 'NOWJS()')
# [the page's name, where its button leads, the headline] of what can be seen now
SHOWN = """() => { const on = e => { const s = getComputedStyle(e); return s.visibility === 'visible' && +s.opacity > .95; };
  const pages = [...document.querySelectorAll('.phpage')].filter(on), go = [...document.querySelectorAll('.phsl, .phpage > .phgo')].filter(e => on(e) && getComputedStyle(e.closest('.phpage')).visibility === 'visible');
  return [pages.map(p => p.querySelector('.phhead b').textContent).join(), go.map(e => e.getAttribute('href')).join(), [...document.querySelectorAll('.hlines > *')].filter(on).map(e => e.textContent).join()]; }"""
AT = AT.replace('NOWJS()', '(' + SHOWN + ')()')
FILM = [['Labs', '#pendulum-energy', 'One Space. Many Ways to Learn.'], ['Labs', '#unit-circle', 'Do it. See it. Understand it.'], ['Labs', '#dissection-lab', 'Look inside everything.'],
        ['Learn', '#learn', 'The super academy in your pocket.'], ['Tutors', '#tutors', 'A checked tutor when you need one.']]

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch()
        for w, h in ((1280, 800), (390, 800)):
            c = await b.new_context(viewport={'width': w, 'height': h}); pg = await c.new_page(); await local_only(pg, B)
            errs = []; pg.on('pageerror', lambda e: errs.append(str(e)))
            await pg.goto(B); await pg.wait_for_selector('.phsub')
            seen = [await pg.evaluate(AT, t) for t in (2000, 6000, 10000, 14000, 18000, 22000)]
            check(seen == FILM + FILM[:1], f'at {w} px the phone shows three labs, Learn and Tutors in turn with their headlines, and starts again {seen}')
            fits = await pg.evaluate("[...document.querySelectorAll('.phpage, .phhead, .phbody, .phrow span, .phlab, .phsub, .phsl')].every(e => e.scrollWidth <= e.clientWidth + 1)")
            check(fits and not errs, f'at {w} px nothing sticks out of the slides')
            cut = await pg.evaluate("""() => [...document.querySelectorAll('.phsl')].filter(e => { const a = e.querySelector('svg, img'), r = a.getBoundingClientRect(), t = e.querySelector('p').getBoundingClientRect();
              if (a.tagName === 'IMG') return getComputedStyle(a).objectFit !== 'contain' || r.bottom > t.top + 1;
              return [...a.querySelectorAll('circle, path')].filter(x => !x.closest('clipPath') && !x.matches('.phrun')).some(x => { const q = x.getBoundingClientRect(); return q.left < r.left - 1 || q.right > r.right + 1 || q.top < r.top - 1 || q.bottom > r.bottom + 1; }); }).map(e => e.getAttribute('href'))""")
            check(not cut, f'at {w} px every lab drawing is whole, not cut at the edges {cut}')
            await pg.wait_for_function('window.STEM && STEM.current && STEM.state.labs.length', timeout=20000)   # the phone is there before the scripts are
            ids = await pg.evaluate("[...document.querySelectorAll('.phsl')].map(a => a.getAttribute('href').slice(1)).filter(id => STEM.state.labs.some(l => l.id === id))")
            check(len(ids) == 3, 'every slide opens a lab that is really there'); await c.close()
        c = await b.new_context(viewport={'width': 1280, 'height': 800}); pg = await c.new_page(); await local_only(pg, B)
        await pg.goto(B); await pg.wait_for_selector('.phsub')
        for n in (2, 3, 4, 5, 1):
            await pg.click(f'{".phsub" if n in (2, 3) else ".phdock"} label[for=ps{n}]'); await pg.wait_for_timeout(500); got = await pg.evaluate(SHOWN)
            check(got == FILM[n - 1], f'a tap on name {n} holds its screen and its headline {got}')
        # the page sends people on: every place and every kind of person has a way in, and each way in opens something
        ways = await pg.evaluate("[...document.querySelectorAll('.places a, .who a')].map(a => a.getAttribute('href'))")
        check(await pg.locator('.places a').count() == 6 and len(ways) >= 11 and all(x and x.startswith('#') and len(x) > 1 for x in ways), f'the home page leads to six places and five kinds of people {ways}')
        await c.close()
        c = await b.new_context(viewport={'width': 1280, 'height': 800}, reduced_motion='reduce'); pg = await c.new_page(); await local_only(pg, B)
        await pg.goto(B); await pg.wait_for_selector('.phsub')
        still = await pg.evaluate("""() => ({ moving: document.querySelector('.lhvis').getAnimations({ subtree: true }).length, subjects: document.querySelector('.phsub').innerText.split(/\\s+/).join(' '),
          slides: [...document.querySelectorAll('.phsl')].filter(e => +getComputedStyle(e).opacity > .95).length })""")
        check(still == {'moving': 0, 'subjects': 'Physics Maths Biology', 'slides': 1}, f'with less motion it stands still and still names the three subjects {still}')
        # both buttons under the headline can be read, by day and by night
        for theme in ('light', 'dark'):
            seen = await pg.evaluate('''t => { document.documentElement.dataset.theme = t; const cx = Object.assign(document.createElement('canvas'), { width: 1, height: 1 }).getContext('2d', { willReadFrequently: true });
              const px = (...cs) => { cx.clearRect(0, 0, 1, 1); cs.forEach(c => { cx.fillStyle = c; cx.fillRect(0, 0, 1, 1); }); return [...cx.getImageData(0, 0, 1, 1).data].slice(0, 3); };
              const lum = a => { const f = v => (v /= 255) <= .03928 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4; return .2126 * f(a[0]) + .7152 * f(a[1]) + .0722 * f(a[2]); };
              return [...document.querySelectorAll('#heroCtas .btn')].map(e => { const s = getComputedStyle(e), paper = getComputedStyle(document.body).backgroundColor, x = lum(px(s.color)), y = lum(px(paper, s.backgroundColor)); return (Math.max(x, y) + .05) / (Math.min(x, y) + .05); }); }''', theme)
            check(len(seen) == 2 and min(seen) >= 4.5, f'{theme}: both buttons under the headline are readable {[round(x, 1) for x in seen]}')
        await b.close()
    print('\n' + ('FAILED: ' + str(len(FAILS)) if FAILS else 'All checks passed.'))
    raise SystemExit(1 if FAILS else 0)

asyncio.run(main())
