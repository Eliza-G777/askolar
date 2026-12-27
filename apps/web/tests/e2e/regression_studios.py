# The four project studios: their numbers against theory, saved work opened again, and the files they hand out. Demo mode.
import asyncio, math, os, re, sys
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8080/')
bad = []
def check(ok, label, *more):
    print('ok  ' if ok else 'FAIL', label, *more)
    if not ok: bad.append(label)
near = lambda a, b, tol: abs(a - b) <= tol
num = lambda s: float(re.search(r'-?\d+(?:\.\d+)?', s).group())

async def page(br, errs, width=1280):
    pg = await (await br.new_context(viewport={'width': width, 'height': 950})).new_page()
    pg.on('pageerror', lambda e: errs.append(str(e)))
    await pg.goto(B + '#home'); await pg.wait_for_function('window.STEM && STEM.store && STEM.state.labs.length')
    await pg.evaluate("STEM.ui.download = (name, text) => { window.__file = { name, text }; }")
    return pg
async def studio(pg, lab, kind=None, data=None):
    if kind: await pg.evaluate("w => sessionStorage.setItem('branaOpenProject', JSON.stringify(w))", {'kind': kind, 'lab_id': lab, 'data': data, 'id': 'x', 'title': 'Kept', 'notes': '', 'mine': True})
    await pg.goto(B + '#' + lab); await pg.wait_for_selector(f'#{lab} .kproj button', timeout=30000, state='attached')
    await pg.evaluate("i => { const a = document.getElementById(i); if (a.classList.contains('shut')) STEM.labFocus.open(a); }", lab)
    await pg.wait_for_timeout(300); return pg.locator('#' + lab)
done = lambda a: a.locator('.kmis li.done').count()

async def circuit(br, errs):
    pg = await page(br, errs); a = await studio(pg, 'circuit-studio'); cv = a.locator('.fig canvas')
    async def bench(k):
        await a.locator(f'.tpl [data-k={k}]').click(); await a.locator('.kviews button').first.click()
        await a.locator('.tools [data-t=select]').click(); await pg.wait_for_timeout(150)
    async def pick(x, y):
        z = float(await cv.get_attribute('data-zoom')); await cv.scroll_into_view_if_needed(); await cv.click(position={'x': x * 40 * z, 'y': y * 40 * z}); await pg.wait_for_timeout(120)
        return await a.locator('.props .live').inner_text()
    # RC: 9 V, 10 kilo-ohm, 100 microfarad, so one second to 63%
    await bench('rc'); await pg.wait_for_timeout(1500); await a.locator('.run').click(); await pg.wait_for_timeout(100)
    live, clock = await pick(10, 5), await a.locator('.o-t').inner_text(); t = num(clock) / (1000 if 'ms' in clock else 1)
    check(t > .3 and near(num(live), 9 * (1 - math.exp(-t)), .06), 'a capacitor charges as 1 - e^(-t/RC)', live[:22], clock)
    await pg.wait_for_timeout(500); check(await a.locator('.props .live').inner_text() == live and await a.locator('.o-t').inner_text() == clock, 'Pause stops the bench exactly where it is')
    # low-pass filter: the peak across the capacitor is 5 / sqrt(1 + (2 pi f RC)^2)
    await bench('filter'); await pick(7, 5)
    await pg.wait_for_function("() => /Peak/.test(document.querySelector('#circuit-studio .props .live').textContent)", timeout=20000)
    live = await a.locator('.props .live').inner_text(); check(near(num(live), 5 / math.sqrt(1 + (2 * math.pi * .1) ** 2), .12), 'the filter passes what theory says at 100 Hz', live[:18])
    await pick(2, 5); await a.locator('.pf2').fill('105'); await a.locator('.pf2').blur(); await pg.wait_for_timeout(2600)
    check(await done(a) == 0, 'a filter that hardly cuts earns no mission, not even at the start')
    await a.locator('.pf2').fill('1000'); await a.locator('.pf2').blur()
    await pg.wait_for_function("() => document.querySelectorAll('#circuit-studio .kmis li.done').length === 1", timeout=15000); check(True, 'one that cuts to under a third does')
    # transistor switch: base (9 - .65) / 60 kilo-ohm, collector as much as 470 ohm and the LED allow
    await bench('amp'); live = await pick(12, 8.5); m = [float(x) for x in re.findall(r'(\d+\.\d+) mA', live)]
    check('saturated' in live and near(m[0], .139, .004) and near(m[1], 13.8, .2), 'the transistor switches the LED on', live[:80])
    await a.locator('.net').click(); f = (await pg.evaluate('__file'))['text']; names = [l.split()[0] for l in f.split('\n') if l and l[0] not in '*.']
    check(len(names) == len(set(names)) and 'Q1' in names and '.model BC547' in f, 'every part in the netlist has its own name', names)
    q = next(l for l in f.split('\n') if l.startswith('Q1')).split(); check(q[3] == '0' and q[1] != q[2], 'collector, base and emitter are the right way round', q)
    await bench('series'); await a.locator('.net').click(); f = (await pg.evaluate('__file'))['text']
    check(len(re.findall(r'^RL\d', f, re.M)) == 2 and not re.search(r'^L', f, re.M), 'a bulb is a resistor in the netlist')
    await a.locator('.bomcsv').click(); check('RL1,Bulb,20' in (await pg.evaluate('__file'))['text'], 'the parts list names each part')
    for k in ('rectify', 'filter'):
        await a.locator(f'.tpl [data-k={k}]').click(); await pg.wait_for_timeout(700)
        ink = await cv.evaluate("c => { const d = c.getContext('2d').getImageData(0, 0, c.width, c.height).data; let n = 0; for (let i = 0; i < d.length; i += 4) if (d[i] > 200 && d[i + 1] > 140 && d[i + 2] < 60) n++; return n; }")
        check(ink > 60, f'{k}: the oscilloscope draws a trace', ink)
    await pg.close()

BOX = lambda n, x, w=10, d=10, h=10, op='add', **k: {'type': 'box', 'op': op, 'x': x, 'y': 0, 'z': 0, 'w': w, 'd': d, 'h': h, 'rot': 0, 'color': '#7c93b8', 'name': n, **k}
async def cad(br, errs):
    pg = await page(br, errs)
    async def part(feats, **k):
        await pg.goto(B + '#help'); await pg.reload(); await pg.wait_for_function('window.STEM && STEM.store && STEM.state.labs.length')
        await pg.evaluate("STEM.ui.download = (name, text) => { window.__file = { name, text }; }")
        a = await studio(pg, 'cad-studio', 'cad', {'material': 'steel', 'feats': feats, **k}); await pg.wait_for_timeout(700); return a
    vol = lambda a: a.locator('.o-v').inner_text()
    a = await part([BOX('A', 0), BOX('B', 5)]); check(near(num(await vol(a)), 1.5, .01), 'two boxes that overlap are not counted twice', await vol(a))
    check((await a.locator('.o-c').inner_text()).startswith(('3', '2')), 'and the centre of mass sits between them', await a.locator('.o-c').inner_text())
    a = await part([BOX('A', 0), BOX('Hole', 5, op='cut')]); check(near(num(await vol(a)), .5, .01), 'a cut takes away only what was there', await vol(a))
    a = await part([BOX('A', 0, 4, 4, 4, rep={'type': 'line', 'n': 5, 'dx': 10, 'dy': 0, 'dz': 0})]) ; v5 = await vol(a); size = await a.locator('.o-s').inner_text()
    check(near(num(v5), .32, .01) and size.startswith('44'), 'five copies in a line are five parts', v5, size)
    disc = {**BOX('Disc', 0), 'type': 'cyl', 'r': 30, 'h': 8}; hole = {**BOX('Holes', 18, op='cut'), 'type': 'cyl', 'r': 4, 'h': 8, 'rep': {'type': 'ring', 'n': 6, 'cx': 0, 'cy': 0, 'ang': 360}}
    a = await part([disc, hole]); want = math.pi * 8 * (900 - 6 * 16) / 1000
    check(near(num(await vol(a)), want, .03) and (await a.locator('.o-c').inner_text()).startswith('0, 0'), 'a ring of six holes', await vol(a), round(want, 2))
    # a bar 100 x 10 x 20 held at one end with 500 N: 500*100*10 / (10*20^3/12) = 75 MPa, and mild steel gives way at 250
    a = await part([BOX('Bar', 0, 100, 10, 20)], load=500, hold='cant', axis='0'); await a.locator('.strength').evaluate('d => d.open = true'); await pg.wait_for_timeout(200)
    out = await a.locator('.sout').inner_text(); check('75.00 MPa' in out and '3.3×' in out, 'bending stress and safety factor', ' '.join(out.split())[:110])
    await a.locator('.bomcsv').click(); f = (await pg.evaluate('__file'))['text']; check('Steel,20.00' in f and 'Total' in f, 'the parts list', f.split('\n')[1])
    await a.locator('.kviews button').nth(1).click(); await pg.wait_for_timeout(300)
    await a.locator('.adds [data-a=revolve]').click(); await pg.wait_for_timeout(300); check(await pg.locator('.modal, dialog').count() > 0, 'turning a profile opens the sketch')
    await pg.close()

async def chemistry(br, errs):
    pg = await page(br, errs); a = await studio(pg, 'molecule-studio')
    r = await pg.evaluate("""() => { const { analyse, reactions, readEq } = STEM.chem, out = { n: 0, bad: [], shut: {} };
      const mols = []; for (let n = 1; n <= 8; n++) { mols.push({ n, bond: { t: 1, pos: 1 }, subs: [] }); if (n > 1) mols.push({ n, bond: { t: 2, pos: 1 }, subs: [] }, { n, bond: { t: 3, pos: 1 }, subs: [] });
        mols.push({ n, bond: { t: 1, pos: 1 }, subs: [{ pos: 1, g: 'OH' }] }, { n, acid: true, bond: { t: 1, pos: 1 }, subs: [] }, { n, bond: { t: 1, pos: 1 }, subs: [{ pos: 1, g: 'Cl' }] }); if (n > 2) mols.push({ n, ring: true, bond: { t: 1, pos: 1 }, subs: [] }, { n, ring: true, bond: { t: 1, pos: 1 }, subs: [{ pos: 1, g: 'OH' }] }); }
      mols.forEach(m => { const an = analyse(m); if (an.errs.length) return; reactions(m, an).forEach(x => { out.n++; const q = readEq(x.eq); if (!q) out.shut[x.id] = x.eq; else if (!q.balanced) out.bad.push(an.name + ': ' + x.eq); }); }); return out; }""")
    check(r['n'] > 100 and not r['bad'], 'every equation that can be read balances', r['n'], r['bad'][:6]); print('     no calculator for:', r['shut'])
    async def follow(name):
        c = a.locator('.rcard', has=pg.locator('summary b', has_text=name)).first; await c.evaluate('d => d.open = true'); await c.locator('.use').click(); await pg.wait_for_timeout(200)
    # 28.05 g of ethene is one mole; 9.0075 g of water is half a mole, so water runs out and half a mole of ethanol is the most
    await a.locator('.presets [data-m=ethene]').click(); c = a.locator('.rcard', has=pg.locator('summary b', has_text='Hydration')).first; await c.evaluate('d => d.open = true')
    d = c.locator('.calcbox'); await d.evaluate('x => x.open = true'); await pg.wait_for_function("() => document.querySelectorAll('#molecule-studio .kmis li.done').length === 1", timeout=10000); check('100% atom economy' in await c.locator('summary').first.inner_text(), 'an addition reaction shows an atom economy of 100%')
    await d.locator('.cm').fill('28.054'); await d.locator('.co').fill('9.0075'); await d.locator('.cy').fill('50'); out = ' '.join((await d.locator('.cout').inner_text()).split())
    check('Limiting reagent H₂O' in out and '= 23 g' in out and '11.5 g' in out, 'limiting reagent, most product and real yield', out[-230:])
    await follow('Hydration'); await follow('Dehydration'); check(await a.locator('.routebox li').count() == 2, 'a route of two steps')
    await a.locator('.rback').click(); check(await a.locator('.o-name').inner_text() == 'ethanol' and await a.locator('.routebox li').count() == 1, 'undoing a step brings its molecule back')
    await a.locator('.presets [data-m=octane]').click(); await follow('Cracking'); check(await a.locator('.routebox li').count() == 1 and 'octane' in await a.locator('.routebox h4').inner_text(), 'a molecule from elsewhere starts a new route')
    await pg.close()

async def biology(br, errs):
    pg = await page(br, errs)
    r = await pg.evaluate("STEM.loadSim('bio-studio').then(() => [STEM.labStats.ttest([1,2,3,4,5],[2,4,6,8,10]), STEM.labStats.fitLine([1,2,3,4],[2,4,5,8])])")
    check(near(r[0]['t'], -1.8974, .001) and near(r[0]['df'], 5.882, .01) and near(r[0]['p'], .1075, .001), "Welch's t-test gives the textbook answer", r[0])
    check(near(r[1]['m'], 1.9, 1e-6) and near(r[1]['b'], 0, 1e-6) and near(r[1]['r2'], .9627, .001), 'the line of best fit too', r[1])
    await pg.goto(B + '#login'); await pg.fill('form.login [name=u]', 'demo.liya'); await pg.fill('form.login [name=p]', 'demo1234'); await pg.click('form.login button[type=submit]')
    await pg.wait_for_function('STEM.state.user'); await pg.wait_for_timeout(300)
    await pg.evaluate("STEM.startTemplate('enzyme-optimum')"); await pg.wait_for_selector('#bio-studio .run'); a = pg.locator('#bio-studio'); await pg.wait_for_timeout(500)
    check(await a.locator('.iv').input_value() == 'temp' and await a.locator('.lv').input_value() == '9' and await a.locator('.analysis table').count() == 0, 'a template opens its design, not yet run')
    await a.locator('.guess').fill('Fastest near 40 because enzymes'); await a.locator('.reps').evaluate("i => { i.value = 8; i.dispatchEvent(new Event('input')); }"); await a.locator('.run').click(); await pg.wait_for_timeout(300)
    out = await a.locator('.writeup').inner_text(); check('rose to a highest' in out and 'My prediction' in out and 'pH 7' in out, 'an optimum is found and written up', out[:150].replace('\n', ' '))
    await pg.wait_for_function("() => document.querySelectorAll('#bio-studio .kmis li.done').length >= 2", timeout=10000); check(True, 'the missions follow', await done(a))
    await a.locator('.ta').select_option('0'); await a.locator('.tb').select_option('4'); check('< 0.0001' in await a.locator('.analysis').inner_text(), 'any two levels can be compared')
    before = await a.locator('.analysis table').inner_text()
    pid = await pg.evaluate("(async () => { const l = await STEM.store.listProjects(); return l.find(p => p.title.startsWith('The best temperature')).id; })()")
    await a.locator('.ksave').click(); await pg.locator('.modal form .btn.y, dialog form .btn.y').first.click(); await pg.wait_for_timeout(400)
    row = await pg.evaluate("i => STEM.store.getProject(i)", pid); check(row['kind'] == 'lab' and row['lab_id'] == 'bio-studio', 'saved as a project of this lab, which the database accepts', row['kind'], row['lab_id'])
    await pg.goto(B + '#project-' + pid); await pg.click('.projview .open'); await pg.wait_for_selector('#bio-studio .analysis table'); await pg.wait_for_timeout(300)
    check(await a.locator('.analysis table').inner_text() == before, 'opened again, the readings are the same')
    # a rising curve with much scatter must not be called an optimum
    wrong = 0
    await a.locator('.sys').select_option('photo'); await a.locator('.reps').evaluate("i => { i.value = 3; i.dispatchEvent(new Event('input')); }")
    for _ in range(25):
        await a.locator('.run').click(); wrong += 'highest value' in await a.locator('.writeup').inner_text()
    check(wrong <= 2, 'scatter is not taken for an optimum', wrong, 'of 25')
    for s in ('osmosis', 'growth', 'transpiration'):
        await a.locator('.sys').select_option(s); await a.locator('.run').click(); check(await a.locator('.analysis tbody tr').count() == 9 and 'NaN' not in await a.inner_text(), s + ' runs')
    await pg.close()

async def phone(br, errs):
    for lab in ('circuit-studio', 'cad-studio', 'molecule-studio', 'bio-studio'):
        pg = await page(br, errs, 360); a = await studio(pg, lab)
        w = await pg.evaluate("document.documentElement.scrollWidth"); check(w <= 361, lab + ' fits a small phone', w); await pg.close()

async def main():
    errs, run = [], [f for f in (circuit, cad, chemistry, biology, phone) if not sys.argv[1:] or f.__name__ in sys.argv[1:]]   # name a part to run it alone
    async with async_playwright() as p:
        br = await p.chromium.launch()
        res = await asyncio.gather(*[f(br, errs) for f in run], return_exceptions=True)
        for f, r in zip(run, res):
            if isinstance(r, BaseException): check(False, f.__name__ + ' stopped', str(r)[:300])
        await br.close()
    check(not errs, 'no page errors', errs[:3]); print(len(bad), 'problem(s)'); sys.exit(1 if bad else 0)
asyncio.run(main())
