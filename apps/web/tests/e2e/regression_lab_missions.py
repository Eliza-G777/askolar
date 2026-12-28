# The missions of the older labs: each one can be earned by doing the work, and none is earned just by opening the lab. Demo mode.
# Name a lab to run it alone.
import asyncio, os, re, sys
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8080/')
bad = []
def check(ok, label, *more):
    print('ok  ' if ok else 'FAIL', label, *more)
    if not ok: bad.append(label)

class Lab:
    def __init__(s, pg, id): s.pg, s.id, s.a = pg, id, pg.locator('#' + id)
    async def put(s, **v):
        for k, x in v.items(): await s.pg.evaluate("([i, k, x]) => { const e = document.querySelector(`#${i} .${k}`); if (e.type === 'checkbox') e.checked = x; else e.value = x; e.dispatchEvent(new Event(e.type === 'range' ? 'input' : 'change', { bubbles: true })); }", [s.id, k, x])
    async def tap(s, sel, n=1): await s.pg.evaluate("([i, q, n]) => { const e = document.querySelector(`#${i} ${q}`); for (let k = 0; k < n; k++) e.click(); }", [s.id, sel, n])
    async def text(s, sel): return await s.a.locator(sel).first.inner_text()
    async def has(s, n, wait):
        try: await s.pg.wait_for_function("([i, n]) => document.querySelectorAll(`#${i} .kmis li`)[n].classList.contains('done')", arg=[s.id, n], timeout=wait * 1000); return True
        except Exception: return False
    async def won(s, n, label, wait=15):   # a busy computer draws few pictures a second: waiting longer costs nothing when all is well
        try: await s.pg.wait_for_function("([i, n]) => document.querySelectorAll(`#${i} .kmis li`)[n].classList.contains('done')", arg=[s.id, n], timeout=wait * 1000); ok = True
        except Exception: ok = False
        check(ok, f'{s.id}: {label}')
    async def box(s, cv):   # where the picture is, once the page has stopped moving: other labs and the guide arrive late and push it about
        was = None
        for _ in range(40):
            await cv.scroll_into_view_if_needed(); now = await cv.bounding_box()
            if now == was: break
            was = now; await s.pg.wait_for_timeout(250)
        return now
    async def spot(s, fx, fy, hold=0):
        cv = s.a.locator('.fig canvas').first; b = await s.box(cv); m = s.pg.mouse
        await m.move(b['x'] + b['width'] * fx, b['y'] + b['height'] * fy); await m.down(); await s.pg.wait_for_timeout(hold); await m.up()

async def ohms(l):
    for v in (2, 4, 6, 8, 10): await l.put(v=v); await l.tap('.rec')
    await l.won(0, 'five readings')
    await l.put(r=4, v=12); await l.won(1, 'a current of 3 A')
    await l.tap('.hide')
    check(await l.a.locator('.r').is_hidden() and '?' in await l.text('.rv') , 'ohms-law: the mystery resistor is out of sight')
    for v in (4, 8, 12): await l.put(v=v); await l.tap('.rec')
    check('type your answer' in await l.text('.res'), 'ohms-law: the graph does not give the answer away')
    r = 1 / float(re.search(r'Gradient = ([\d.]+)', await l.text('.res')).group(1))
    await l.a.locator('.ans').fill(f'{r * .7:.1f}'); await l.a.locator('.guess button').click(); check('Not yet' in await l.text('.said'), 'ohms-law: a wrong answer is not accepted')
    await l.a.locator('.ans').fill(f'{r:.1f}'); await l.a.locator('.guess button').click(); await l.won(2, 'the mystery resistor from the gradient')
async def pendulum(l):
    async def measured(): await l.pg.wait_for_function("() => /s$/.test(document.querySelector('#pendulum-energy .pm').textContent)", timeout=20000)
    await l.put(len=.4, amp=20); await measured(); await l.put(mass=3); await measured(); await l.won(0, 'mass makes no difference')
    await l.put(pl='3.7'); await measured(); await l.put(pl='24.8'); await measured(); await l.won(2, 'three worlds')
    await l.put(pl='9.8', len=2.2); await l.won(1, 'a 3 second swing', 12)
async def forces(l):
    await l.put(f=0, m=50); await l.tap('.stop'); await l.put(f=40); await l.won(0, 'static friction holds')
    await l.put(m=10, f=50); await l.won(1, '2 m/s²')
    for push in (700, 1200, 2000):   # on a slow computer the same push gives less speed: push a little longer, as a person would
        await l.tap('.stop'); await l.put(f=100); await l.pg.wait_for_timeout(push); await l.put(f=30)
        if await l.has(2, 4): break
    await l.won(2, 'steady speed', 1)
async def circuit(l):
    await l.put(v=6, r1=6, r2=6); await l.won(0, '0.5 A in series')
    await l.tap('[data-m=p]'); await l.put(r1=24, r2=12); await l.won(1, '8 ohms in parallel')
    await l.put(v=12, r2=5); await l.won(2, 'one bulb burnt, one shining')
async def collision(l):
    async def timed(): await l.tap('.rs'); await l.pg.wait_for_function("() => /s$/.test(document.querySelector('#collision-theory .hf').textContent)", timeout=45000); return await l.text('.hf')
    # the particles move by chance: at 50 °C a catalysed run comes in behind a plain one 1 time in 40, at 30 °C never in 400 (7.8 s against 1.3 s)
    await l.put(n=60, temp=30); cold = await timed(); await l.won(0, 'time to half')
    await l.put(temp=100); hot = await timed(); await l.won(1, f'hotter is faster ({cold}, {hot})')
    await l.put(temp=30, cat=True); cat = await timed(); await l.won(2, f'a catalyst is faster ({cold}, {cat})')
    await l.tap('.rs'); await l.put(temp=95); await l.pg.wait_for_function("() => document.querySelector('#collision-theory .hf').textContent !== '–'", timeout=30000)
    check(await l.text('.hf') == 'conditions changed', 'collision-theory: a run whose conditions changed is not timed')
async def ph(l):
    n = await l.a.locator('.chips button').count()
    for i in range(n): await l.a.locator('.chips button').nth(i).click()
    await l.won(0, 'six colours'); await l.put(ph=4); await l.won(1, '1,000 times more H⁺')
    await l.a.locator('.chips button', has_text='Lemon').click(); await l.pg.wait_for_timeout(200)
    cv = l.a.locator('.fig canvas').first; b = await l.box(cv); bw = min(b['width'] * .62, 300)
    await l.pg.mouse.move(b['x'] + b['width'] / 2 + bw * .3, b['y'] + 26); await l.pg.mouse.down(); await l.won(2, 'lemon juice made neutral by hand', 12); await l.pg.mouse.up()
async def mixer(l):
    async def mix(a, b): await l.put(a=a, b=b); await l.tap('.go')
    for p in (('hcl', 'zn'), ('hcl', 'soda'), ('vin', 'soda')): await mix(*p)
    await l.won(0, 'three gases'); await mix('agno3', 'nacl'); await mix('agno3', 'hcl')
    check(await l.a.locator('.kmis li').nth(1).evaluate("e => !e.classList.contains('done')"), 'reaction-mixer: silver chloride twice is one precipitate')
    await mix('cuso4', 'naoh'); await l.won(1, 'two precipitates'); await mix('nacl', 'ki'); await l.won(2, 'a pair that does not react')
async def balance(l):
    A = [[2, 1, 2], [1, 3, 2], [1, 2, 1, 2], [2, 1, 2], [1, 2, 1, 1], [4, 3, 2], [1, 5, 3, 4], [4, 3, 2], [1, 1, 1], [1, 6, 6, 6]]
    for i, co in enumerate(A):
        for k, c in enumerate(co):
            for _ in range(c - 1): await l.tap(f'.up[data-k="{k}"]')
        if i == 2: await l.won(0, 'three equations'); await l.won(1, 'a fuel without a hint')
        await l.tap('.next')
    await l.won(2, 'all ten')
async def membrane(l):
    await l.put(pore=4.5, temp=60); await l.won(0, 'small spread, large kept', 120)   # 60 molecules moving by chance: up to half a minute on a quick computer
    await l.put(pore=10); await l.won(1, 'ten large across', 90)
    await l.put(pore=0); await l.tap('.rs'); await l.pg.wait_for_timeout(400); await l.spot(.8, .6); await l.won(2, 'nothing gets through')
async def prey(l):
    await l.put(a=.9, b=.1, cc=1.5, d=.04); await l.tap('.rs'); await l.won(2, 'a steady balance', 25)
    await l.tap('.ax', 14); await l.won(1, 'more than 100 antelope'); await l.put(a=2, cc=2, d=.075); await l.tap('.rs'); await l.won(0, 'three lion peaks', 40)
async def dice(l):
    await l.tap('[data-n="1000"]'); await l.won(1, 'every total')
    for _ in range(200):
        await l.tap('[data-n="1"]')
        if '= 7' in await l.text('.res'): break
    await l.won(0, 'a seven')
    for _ in range(60):
        await l.tap('[data-n="1000"]', 5)
        if await l.a.locator('.kmis li').nth(2).evaluate("e => e.classList.contains('done')"): break
    await l.won(2, 'the law of large numbers')
async def graph(l):
    await l.put(h=3, k=-2); await l.won(0, 'the vertex'); await l.put(h=0, k=4, a=1); check(await l.a.locator('.kmis li.done').count() == 1, 'graph-transformer: the wrong way up is not an arch')
    await l.put(a=-1); await l.won(1, 'the arch'); await l.tap('[data-f="sin x"]'); await l.put(a=2, b=2, k=0); await l.won(2, 'the sine wave')
async def circle(l):
    await l.put(sp=0)
    async def turn(d): await l.pg.evaluate("n => { const b = document.querySelector('#unit-circle .st'); for (let i = 0; i < n; i++) b.click(); }", d)
    await l.pg.wait_for_timeout(300)
    # put the point by hand at 0 degrees, then step round
    cv = l.a.locator('.fig canvas').first; b = await l.box(cv); R = min(b['height'] * .36, b['width'] * .2); cx, cy = b['x'] + R + 24, b['y'] + b['height'] / 2
    import math; th = math.radians(float((await l.text('.th')).strip('°'))); m = l.pg.mouse
    await m.move(cx + R * math.cos(th), cy - R * math.sin(th)); await m.down(); await m.move(cx + R, cy, steps=5); await m.up(); await l.pg.wait_for_timeout(200)
    check(await l.text('.th') in ('0°', '360°'), 'unit-circle: the point goes where the hand puts it', await l.text('.th'))
    await turn(3); await l.won(1, 'sine equals cosine'); await turn(7); await l.won(0, '150 degrees'); await turn(6); await l.won(2, '240 degrees')
async def heart(l):
    await l.put(bpm=120); await l.won(2, 'ten litres a minute')
    cv = l.a.locator('.fig canvas').first; b = await l.box(cv); w, h = b['width'], b['height']; H = h * .76; s = min(w / 440, H / 352); ox, oy = (w - 440 * s) / 2 + 6 * s, (H - 352 * s) / 2 + 4 * s
    for x, y in ((134, 142), (296, 138), (172, 230), (284, 230)): await l.pg.mouse.click(b['x'] + ox + x * s, b['y'] + oy + y * s); await l.pg.wait_for_timeout(120)
    await l.won(0, 'four chambers'); y = b['y'] + H + 40; await l.pg.mouse.move(b['x'] + 14 + (w - 28) * .3, y); await l.pg.mouse.down(); await l.pg.mouse.move(b['x'] + 14 + (w - 28) * .775, y, steps=12)
    for nudge in (0, .02, -.02, .04, -.04):   # the marker may be held a little off its middle: feel for the place
        await l.pg.mouse.move(b['x'] + 14 + (w - 28) * (.775 + nudge), y, steps=3)
        if await l.has(1, 2): break
    await l.won(1, 'the highest pressure', 1); await l.pg.mouse.up()
async def cell(l):
    part = lambda p: l.pg.evaluate("p => document.querySelector(`#cell-explorer .part[data-p=${p}]`).dispatchEvent(new MouseEvent('click', { bubbles: true }))", p)
    await l.tap('[data-k=plant]')
    for i, p in enumerate(('chloro', 'nucleus', 'mito', 'wall')):
        await part(p); check('Right' in await l.text('.quizq'), f'cell-explorer: a click answers question {i + 1}'); await l.tap('.nx')
    await l.won(2, 'the quiz by clicking'); await part('vacuole'); await l.won(0, 'the plant parts')
    for p in ('ribo', 'er', 'golgi'): await part(p)
    await l.won(1, 'the path of a protein')

LABS = {'ohms-law': ohms, 'pendulum-energy': pendulum, 'forces-motion': forces, 'circuit-builder': circuit, 'collision-theory': collision, 'ph-scale': ph, 'reaction-mixer': mixer, 'balance-equations': balance,
        'membrane-diffusion': membrane, 'predator-prey': prey, 'dice-probability': dice, 'graph-transformer': graph, 'unit-circle': circle, 'heart-detail': heart, 'cell-explorer': cell}

async def one(br, id, gate, errs):
    async with gate:
        ctx = await br.new_context(viewport={'width': 1280, 'height': 950}); pg = await ctx.new_page(); pg.on('pageerror', lambda e: errs.append(f'{id}: {e}'))
        try:
            await pg.goto(B + '#home'); await pg.wait_for_function('window.STEM && STEM.store && STEM.state.labs.length')
            await pg.goto(B + '#' + id); await pg.wait_for_selector(f'#{id} .kmis li', timeout=30000, state='attached')
            await pg.evaluate("i => { const a = document.getElementById(i); if (a.classList.contains('shut')) STEM.labFocus.open(a); }", id); await pg.wait_for_function("i => document.getElementById(i).__coach", arg=id, timeout=30000); await pg.wait_for_timeout(700)
            l = Lab(pg, id); check(await l.a.locator('.kmis li').count() == 3 and await l.a.locator('.kmis li.done').count() == 0, f'{id}: three missions, none given away')
            await LABS[id](l)
        except Exception as e: check(False, f'{id}: {type(e).__name__} {str(e)[:200]}')
        await ctx.close()

async def main():
    errs, gate = [], asyncio.Semaphore(4)
    async with async_playwright() as p:
        br = await p.chromium.launch(); await asyncio.gather(*[one(br, i, gate, errs) for i in (sys.argv[1:] or LABS)]); await br.close()
    print('ERRORS', errs); sys.exit(1 if bad or errs else 0)
asyncio.run(main())
