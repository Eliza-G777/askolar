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
# Tools wait in the bench's drawers and menus: open the right one, then press the button as a person does
async def tap(a, sel):
    b = a.locator(sel); await b.evaluate('n => STEM.kit.reveal(n)'); await b.click()
done = lambda a: a.locator('.kmis li.done').count()
# What the chosen part reads. The bench writes it with its next picture, which a busy computer draws late, so wait for the number
async def reading(pg, a):
    await pg.wait_for_function("() => /\\d/.test((document.querySelector('#circuit-studio .props .live') || {}).textContent)", timeout=15000)
    return await a.locator('.props .live').inner_text()

async def circuit(br, errs):
    pg = await page(br, errs); a = await studio(pg, 'circuit-studio'); cv = a.locator('.fig canvas')
    async def bench(k):
        await tap(a, f'.tpl [data-k={k}]'); await a.locator('.kviews button').first.click()
        await a.locator('.tools [data-t=select]').click(); await pg.wait_for_timeout(150)
    async def pick(x, y):
        z = float(await cv.get_attribute('data-zoom')); await cv.scroll_into_view_if_needed(); await cv.click(position={'x': x * 40 * z, 'y': y * 40 * z}); await pg.wait_for_timeout(120)
        return await reading(pg, a)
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
    await tap(a, '.net'); f = (await pg.evaluate('__file'))['text']; names = [l.split()[0] for l in f.split('\n') if l and l[0] not in '*.']
    check(len(names) == len(set(names)) and 'Q1' in names and '.model BC547' in f, 'every part in the netlist has its own name', names)
    q = next(l for l in f.split('\n') if l.startswith('Q1')).split(); check(q[3] == '0' and q[1] != q[2], 'collector, base and emitter are the right way round', q)
    await bench('series'); await tap(a, '.net'); f = (await pg.evaluate('__file'))['text']
    check(len(re.findall(r'^RL\d', f, re.M)) == 2 and not re.search(r'^L', f, re.M), 'a bulb is a resistor in the netlist')
    await tap(a, '.bomcsv'); check('RL1,Bulb,20' in (await pg.evaluate('__file'))['text'], 'the parts list names each part')
    for k in ('rectify', 'filter'):
        await tap(a, f'.tpl [data-k={k}]'); await pg.wait_for_timeout(700)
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
    async def vol(a):   # the figure appears once the part is drawn, which a slow computer takes a while over
        for _ in range(60):
            v = await a.locator('.o-v').inner_text()
            if re.search(r'\d', v): break
            await pg.wait_for_timeout(250)
        return v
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
    await tap(a, '.bomcsv'); f = (await pg.evaluate('__file'))['text']; check('Steel,20.00' in f and 'Total' in f, 'the parts list', f.split('\n')[1])
    await a.locator('.kviews button').nth(1).click(); await pg.wait_for_timeout(300)
    await tap(a, '[data-a=revolve]'); await pg.wait_for_timeout(300); check(await pg.locator('.modal, dialog').count() > 0, 'turning a profile opens the sketch')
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
    await tap(a, '.presets [data-m=ethene]'); c = a.locator('.rcard', has=pg.locator('summary b', has_text='Hydration')).first; await c.evaluate('d => d.open = true')
    d = c.locator('.calcbox'); await d.evaluate('x => x.open = true'); await pg.wait_for_function("() => document.querySelectorAll('#molecule-studio .kmis li.done').length === 1", timeout=10000); check('100% atom economy' in await c.locator('summary').first.inner_text(), 'an addition reaction shows an atom economy of 100%')
    await d.locator('.cm').fill('28.054'); await d.locator('.co').fill('9.0075'); await d.locator('.cy').fill('50'); out = ' '.join((await d.locator('.cout').inner_text()).split())
    check('Limiting reagent H₂O' in out and '= 23 g' in out and '11.5 g' in out, 'limiting reagent, most product and real yield', out[-230:])
    await follow('Hydration'); await follow('Dehydration'); check(await a.locator('.routebox li').count() == 2, 'a route of two steps')
    await a.locator('.rback').click(); check(await a.locator('.o-name').inner_text() == 'ethanol' and await a.locator('.routebox li').count() == 1, 'undoing a step brings its molecule back')
    await tap(a, '.presets [data-m=octane]'); await follow('Cracking'); check(await a.locator('.routebox li').count() == 1 and 'octane' in await a.locator('.routebox h4').inner_text(), 'a molecule from elsewhere starts a new route')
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
    # The lab's rule errs in 1 to 2 runs of 100, measured over 1000 runs, so 25 runs with numbers of their own would fail by chance now and then.
    # The same seed gives the same 25 scatters each time; one step, so that no animation takes a number in between
    await a.locator('.sys').select_option('photo'); await a.locator('.reps').evaluate("i => { i.value = 3; i.dispatchEvent(new Event('input')); }")
    runs = await a.evaluate("""a => { let s = 2027, wrong = 0; const old = Math.random, seen = new Set();
      Math.random = () => { s = (s + 0x6D2B79F5) >>> 0; let t = Math.imul(s ^ s >>> 15, 1 | s); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
      try { for (let i = 0; i < 25; i++) { a.querySelector('.run').click(); seen.add(a.querySelector('.analysis').textContent); wrong += a.querySelector('.writeup').textContent.includes('highest value'); } } finally { Math.random = old; }
      return { wrong, different: seen.size }; }"""); wrong = runs['wrong']
    check(runs['different'] == 25, 'each run has scatter of its own', runs['different'])
    check(wrong <= 2, 'scatter is not taken for an optimum', wrong, 'of 25')
    for s in ('osmosis', 'growth', 'transpiration'):
        await a.locator('.sys').select_option(s); await a.locator('.run').click(); check(await a.locator('.analysis tbody tr').count() == 9 and 'NaN' not in await a.inner_text(), s + ' runs')
    await pg.close()

async def gadgets(br, errs):
    """Parts that act: sensors, a chip and a programmed board, and what an opened project may not do."""
    pg = await page(br, errs); a = await studio(pg, 'circuit-studio'); cv = a.locator('.fig canvas')
    async def start(k): await tap(a, f'.tpl [data-k={k}]'); await a.locator('.tools [data-t=select]').click(); await pg.wait_for_timeout(200)
    async def pick(x, y):
        z = float(await cv.get_attribute('data-zoom')); await cv.scroll_into_view_if_needed(); await cv.click(position={'x': x * 40 * z, 'y': y * 40 * z}); await pg.wait_for_timeout(150)
        return await reading(pg, a)
    async def world(k, v): await a.locator('.' + k).evaluate("(e, v) => { e.value = v; e.dispatchEvent(new Event('input', { bubbles: true })); }", v); await pg.wait_for_timeout(600)
    mA = lambda t: float(re.search(r'(-?[\d.]+) mA', t).group(1))
    await start('night'); await world('lx', 90); day = mA(await pick(12, 5)); await world('lx', 5); night = mA(await a.locator('.props .live').inner_text())
    check(day < 1 and night > 8, 'the night light is off by day and on in the dark', day, night)
    await start('alarm'); await world('tc', 20); await pick(6.5, 6); cold = await a.locator('.props .live').inner_text(); await world('tc', 60); hot = await a.locator('.props .live').inner_text()
    a0 = lambda t: float(re.search(r'A0 ([\d.]+)', t).group(1)); check(a0(hot) > a0(cold) + .5, 'the board reads the temperature sensor', cold[-24:], hot[-24:])
    check(await pg.evaluate("(() => { const b = [...document.querySelectorAll('#circuit-studio button')].find(b => /arduino/i.test(b.textContent)); b.click(); return /void setup\\(\\)/.test(__file.text) && /void loop\\(\\)/.test(__file.text) && /analogRead\\(A0\\)/.test(__file.text); })()"), 'the program comes out as Arduino code')
    n = await a.locator('.o-t').inner_text(); await a.locator('.undo').click(); check('-0.0' not in cold + hot, 'no minus nought on the pins', n)
    bad_x = '<img src=x onerror=window.__hit=1>'
    await pg.goto(B + '#help'); await pg.reload(); await pg.wait_for_function('window.STEM && STEM.store && STEM.state.labs.length')
    a = await studio(pg, 'circuit-studio', 'circuit', {'parts': [{'t': 'board', 'a': [3, 3], 'b': [3, 3], 'prog': [{'k': bad_x, 'p': bad_x, 'n': bad_x}], 'name': bad_x}, {'t': bad_x}, None, 5, ['resistor', [bad_x, 1], [2, 2], bad_x], ['board', [4, 4], [4, 4], 0, {'prog': [{'do': 'show', 'text': bad_x}]}]], 'world': {'light': bad_x, 'temp': bad_x}, 'speed': bad_x})
    await pg.wait_for_timeout(500); check(not await pg.evaluate('window.__hit') and await a.locator('img[src=x]').count() == 0, 'a circuit made to do harm does none')
    await pg.close()

async def machines(br, errs):
    pg = await page(br, errs); a = await studio(pg, 'cad-studio')
    # the crank pin is always in the foot of the rod, the rod's top is always in the piston, and 12 teeth turn 36 three times slower
    r = await pg.evaluate("""() => { const { carry, rpmOf } = STEM.cadMove, d = (a, b) => Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]), p = [{ id: 1, how: 'spin', axis: 'y', p: [0, 0, 40], rpm: 45 }, { id: 2, how: 'rod', axis: 'z', p: [0, 0, 0], from: 1, r: 14, L: 50 }, { id: 3, how: 'piston', axis: 'z', p: [0, 0, 0], from: 1, r: 14, L: 50 }], by = Object.fromEntries(p.map(m => [m.id, m]));
      let foot = 0, top = 0, lo = 1e9, hi = -1e9; for (let t = 0; t < 2; t += .01) { const at = (k, q) => carry(k, q, by, [], t); foot = Math.max(foot, d(at(1, [0, 0, 54]), at(2, [0, 0, 54]))); top = Math.max(top, d(at(2, [0, 0, 104]), at(3, [0, 0, 104]))); const z = at(3, [0, 0, 104])[2]; lo = Math.min(lo, z); hi = Math.max(hi, z); }
      const g = [{ id: 1, how: 'spin', axis: 'z', p: [0, 0, 0], rpm: 30 }, { id: 2, how: 'gear', axis: 'z', p: [72, 0, 0], from: 1 }], gb = { 1: g[0], 2: g[1] }, f = [{ type: 'gear', part: 1, n: 12 }, { type: 'gear', part: 2, n: 36 }]; return [foot, top, hi - lo, rpmOf(g[1], gb, f)]; }""")
    check(r[0] < 1e-6 and r[1] < 1e-6 and near(r[2], 28, .05), 'the crank, the rod and the piston stay joined, and the stroke is twice the crank', r[:3]); check(near(abs(r[3]), 10, 1e-6), '12 teeth turn 36 teeth three times slower', r[3])
    for m, g in (('gears', 230.2), ('car', 158.2), ('turbine', 104.4), ('engine', 333.2), ('arm', 116.6)):
        await tap(a, f'.machines [data-m={m}]'); await pg.wait_for_timeout(700); check(near(num(await a.locator('.o-m').inner_text()), g, .5), m + ' weighs what it should', await a.locator('.o-m').inner_text())
        one = await a.locator('.fig canvas').evaluate('c => c.toDataURL()'); await pg.wait_for_timeout(250); two = await a.locator('.fig canvas').evaluate('c => c.toDataURL()'); check(one != two, m + ' moves')
    await a.locator('.runm').click(); await pg.wait_for_timeout(100); one = await a.locator('.fig canvas').evaluate('c => c.toDataURL()'); await pg.wait_for_timeout(200); check(one == await a.locator('.fig canvas').evaluate('c => c.toDataURL()'), 'and stops')
    await tap(a, '.stl'); f = (await pg.evaluate('__file'))['text']; check(f.count('facet normal') > 50 and 'NaN' not in f, 'the STL file is whole', f.count('facet normal'))
    # a hole is really seen through: the middle of a drilled plate, from the top, shows no plate
    await pg.goto(B + '#help'); await pg.reload(); await pg.wait_for_function('window.STEM && STEM.store && STEM.state.labs.length')
    a = await studio(pg, 'cad-studio', 'cad', {'material': 'pla', 'feats': [BOX('Plate', 0, 60, 60, 10, color='#ff0000'), {**BOX('Hole', 0, op='cut'), 'type': 'cyl', 'r': 10, 'h': 12, 'z': -1}]})
    await a.locator('[data-v=top]').click(); await pg.wait_for_timeout(500)
    px = await a.locator('.fig canvas').evaluate("c => { const g = c.getContext('2d'), p = (x, y) => [...g.getImageData(c.width / 2 + x, c.height / 2 + y, 1, 1).data]; return [p(9, 9), p(c.height * .2, 9)]; }")
    red = lambda p: p[0] > 90 and p[1] < 60; check(not red(px[0]) and red(px[1]), 'you can see through a drilled hole', px)
    bad_x = '<img src=x onerror=window.__hit=1>'
    await pg.goto(B + '#help'); await pg.reload(); await pg.wait_for_function('window.STEM && STEM.store && STEM.state.labs.length')
    a = await studio(pg, 'cad-studio', 'cad', {'material': bad_x, 'feats': [BOX(bad_x, bad_x, bad_x, color=bad_x), {'type': bad_x}, None], 'parts': [{'id': 1, 'name': bad_x, 'how': bad_x, 'axis': bad_x, 'p': bad_x, 'from': 1, 'on': 1}, None], 'load': bad_x, 'hold': bad_x})
    await pg.wait_for_timeout(500); check(not await pg.evaluate('window.__hit') and await a.locator('img[src=x]').count() == 0, 'a design made to do harm does none')
    await pg.close()

async def products(br, errs):
    pg = await page(br, errs); a = await studio(pg, 'molecule-studio')
    r = await pg.evaluate("""() => { const P = STEM.labProducts, v = k => Object.fromEntries(P[k].f.map(f => [f[0], Array.isArray(f[3]) ? f[4] : f[6]])), g = (r, k) => r.use.concat(r.out, [['main', r.main]]).find(x => x[0].startsWith(k))[1];
      const soap = P.soap.work(v('soap')), sc = P.scent.work(v('scent')), pl = P.plate.work({ i: 1, min: 60, ar: 100 }); return [g(soap, 'Sodium'), g(soap, 'main'), g(sc, 'Share'), g(pl, 'main'), g(pl, 'The copper layer')]; }""")
    # 150 g of coconut and 350 g of sunflower oil less 6%: (27.45 + 47.25) x 0.94 = 70.2 g. K = 4 with equal moles gives two thirds. 1 A for an hour leaves 1.186 g.
    check(r[0] == '70.2 g' and r[1] == '7 bars', 'the soap sums', r[:2]); check(r[2] == '67%', 'an ester stops at two thirds', r[2]); check(r[3].startswith('1,186') and r[4].startswith('13.2'), "copper by Faraday's law", r[3:])
    await a.locator('.kviews button').nth(2).click(); await a.locator('.pn').fill('Selam soap'); await a.locator('[data-k=oOlive]').fill('200'); await a.locator('.psheet').click(); f = (await pg.evaluate('__file'))['text']
    check('SELAM SOAP' in f and 'Olive oil: 200 g' in f and 'STAY SAFE' in f, 'the lab sheet'); await a.locator('.kviews button').first.click(); await a.locator('.wbshelf').wait_for(timeout=5000); check(True, 'and back to the molecule')   # the cabinet returns with the next picture
    bad_x = '<img src=x onerror=window.__hit=1>'
    await pg.goto(B + '#help'); await pg.reload(); await pg.wait_for_function('window.STEM && STEM.store && STEM.state.labs.length')
    a = await studio(pg, 'molecule-studio', 'molecule', {'m': {'n': 3, 'bond': {'t': 1, 'pos': bad_x}, 'subs': [{'pos': bad_x, 'g': 'OH'}, {'pos': 1, 'g': 'constructor'}, {'pos': 2, 'g': 'OH'}]}, 'pins': [{'title': bad_x, 'eq': {'a': 1}, 'note': bad_x}, None], 'route': [{'title': bad_x, 'from': bad_x, 'to': bad_x}], 'product': {'kind': 'soap', 'name': bad_x, 'v': {'oOlive': bad_x}}, 'view': 2})
    await pg.wait_for_timeout(400); check(not await pg.evaluate('window.__hit') and await a.locator('img[src=x]').count() == 0 and await a.locator('.ppart').is_visible(), 'a product made to do harm does none, and still opens'); check('Kept' in await a.locator('.kpinfo').inner_text(), 'an opened project keeps its name, so saving does not make a copy')
    await pg.close()

async def share(br, errs):
    """A student does a real experiment from a template, tells its story and shares it; another makes their own version."""
    pg = await page(br, errs)
    async def login(who):
        await pg.goto(B + '#login'); await pg.fill('form.login [name=u]', who); await pg.fill('form.login [name=p]', 'demo1234'); await pg.click('form.login button[type=submit]'); await pg.wait_for_function('STEM.state.user'); await pg.wait_for_timeout(300)
    await login('demo.liya'); await pg.evaluate("STEM.startTemplate('salt-seeds')"); await pg.wait_for_selector('#bio-studio .ownpart [data-i="4"]'); a = pg.locator('#bio-studio'); await pg.wait_for_timeout(400)
    check(await a.locator('.ox').input_value() == 'Salt in the water' and await a.locator('.simpart').is_hidden(), 'a real experiment opens ready to fill in')
    for i, t in enumerate(('9 10 8', '9, 8, 9', '6 7 7', '3 4 2', '0 1 0')): await a.locator(f'[data-i="{i}"][data-c="1"]').fill(t)
    await pg.wait_for_timeout(200); t = await a.locator('.rboard').inner_text(); check('15 readings' in t and '-1.15x + 10.1' in t, 'the readings are worked out as they are typed')
    pid = await pg.evaluate("(async () => (await STEM.store.listProjects()).find(p => p.title.startsWith('Does salt')).id)()")
    await a.locator('.ksave').click(); d = pg.locator('.modal, dialog').last; await d.locator('details summary').click(); await d.locator('[name=st_why]').fill('Farmers near me have salty soil'); await d.locator('[name=pub]').check(); await d.locator('form .btn.y').click(); await pg.wait_for_timeout(500)
    await pg.goto(B + '#project-' + pid); await pg.wait_for_selector('.projview .open'); t = await pg.locator('.projview').inner_text()
    check('What is it for?' in t and 'Farmers near me' in t and 'Open in the lab' in t and await pg.locator('.projpic').count() == 1, 'the project page tells its story, with a picture')
    await pg.evaluate("STEM.store.logout ? STEM.store.logout() : STEM.store.signOut()"); await pg.reload(); await pg.wait_for_function('window.STEM && STEM.store && STEM.state.labs.length'); await login('demo.almaz')
    await pg.goto(B + '#project-' + pid); await pg.wait_for_selector('.projview .open'); check('make your own version' in await pg.locator('.projview .open').inner_text(), 'someone else can try it'); await pg.click('.projview .open')
    await pg.wait_for_selector('#bio-studio .analysis table'); await a.locator('.ksave').click(); d = pg.locator('.modal, dialog').last; await d.locator('[name=title]').fill('My turn with salt'); await d.locator('form .btn.y').click(); await pg.wait_for_timeout(500)
    r = await pg.evaluate("(async () => { const p = (await STEM.store.listProjects()).find(p => p.title === 'My turn with salt'); return [p.id, (await STEM.store.getProject(p.id)).data.from]; })()")
    check(r[0] != pid and r[1] and r[1]['id'] == pid, 'their version is their own and says where it came from', r); await pg.goto(B + '#project-' + r[0]); await pg.wait_for_selector('.projview .open'); check('Made from another project' in await pg.locator('.projview').inner_text(), 'and its page links back')
    # groups, not numbers, and pasting from a spreadsheet
    await pg.evaluate("sessionStorage.clear()"); a = await studio(pg, 'bio-studio'); await a.locator('.sys').select_option('own'); await a.locator('.oclr').click(); await a.locator('.idea').select_option('compost')
    await a.locator('[data-i="0"][data-c="0"]').evaluate("e => { const d = new DataTransfer(); d.setData('text', 'Soil only\\t11\\t12.5\\t10\\t13\\t12\\nWith compost\\t15\\t17\\t14.5\\t16\\t18'); e.dispatchEvent(new ClipboardEvent('paste', { clipboardData: d, bubbles: true, cancelable: true })); }"); await pg.wait_for_timeout(300)
    t = await a.locator('.rboard').inner_text(); check('separate groups' in t and '10 readings' in t and 'With compost' in t, 'groups pasted from a spreadsheet', t[:90].replace('\n', ' '))
    await pg.close()

async def typing(br, errs):
    """The guide of a lab comes later than the lab, on a slow line much later. Somebody already typing must not lose a letter."""
    for lab, ready, box in (('bio-studio', '.guess', '.guess'), ('molecule-studio', '.cn', '.cn')):
        pg = await page(br, errs, 390 if lab == 'bio-studio' else 1280); come = asyncio.Event()
        async def later(r): await come.wait(); await r.continue_()
        await pg.route('**/lab-coach*.js*', later)
        await pg.goto(B + '#' + lab); a = pg.locator('#' + lab); await a.locator(ready).wait_for(state='attached', timeout=30000)
        await pg.evaluate("i => { const a = document.getElementById(i); if (!a.classList.contains('focused')) STEM.labFocus.open(a); }", lab); f = a.locator(box); await f.scroll_into_view_if_needed(); await f.click(); await f.press('Control+a')
        await pg.keyboard.type('I think' if lab == 'bio-studio' else '1'); come.set(); await pg.wait_for_function("i => document.getElementById(i).__coach", arg=lab, timeout=20000)
        await pg.keyboard.type(' warm' if lab == 'bio-studio' else '0'); v = await f.input_value(); check(v == ('I think warm' if lab == 'bio-studio' else '10'), lab + ': typing goes on while the guide arrives', v); await pg.close()

async def menus(br, errs):
    """The guide moves the bench when it comes. A menu somebody has just opened must stay open, and its button must work."""
    pg = await page(br, errs); come = asyncio.Event()
    async def later(r): await come.wait(); await r.continue_()
    await pg.route('**/lab-coach*.js*', later)
    await pg.goto(B + '#molecule-studio'); a = pg.locator('#molecule-studio'); x = a.locator('.presets [data-m=octane]'); await x.wait_for(state='attached', timeout=30000)
    await pg.evaluate("() => { const a = document.getElementById('molecule-studio'); if (!a.classList.contains('focused')) STEM.labFocus.open(a); }"); await pg.wait_for_timeout(300)
    await x.evaluate('n => STEM.kit.reveal(n)'); check(await x.is_visible(), 'the menu opens before the guide is there')
    come.set(); await pg.wait_for_function("() => document.getElementById('molecule-studio').__coach", timeout=20000); await pg.wait_for_timeout(300)
    seen = await x.is_visible(); check(seen, 'and is still open when the guide has arrived')
    if seen: await x.click(); await pg.wait_for_timeout(300)
    await pg.evaluate("() => document.dispatchEvent(new Event('scroll'))"); await pg.wait_for_timeout(200)
    check(not await x.is_visible(), 'a choice closes it, and scrolling does not open it again'); await pg.close()

async def templates(br, errs):
    """Every template opens in its studio with something to start from, and nothing breaks."""
    pg = await page(br, errs); ids = await pg.evaluate("STEM.loadSpace ? 0 : 0"); await pg.goto(B + '#login'); await pg.fill('form.login [name=u]', 'demo.liya'); await pg.fill('form.login [name=p]', 'demo1234'); await pg.click('form.login button[type=submit]'); await pg.wait_for_function('STEM.state.user')
    await pg.goto(B + '#my/labs/templates'); await pg.wait_for_selector('.tplgrid .tpl'); want = await pg.evaluate("STEM.PROJECT_TEMPLATES.filter(t => t.data && (t.data.start || t.data.product)).map(t => [t.id, { circuit: 'circuit-studio', cad: 'cad-studio', molecule: 'molecule-studio', investigation: 'bio-studio' }[t.kind]])")
    check(len(want) == 10, 'ten templates start from something real', len(want)); look = {'circuit-studio': '.props', 'cad-studio': '.runm', 'molecule-studio': '.psheet', 'bio-studio': '.ownpart .ox'}
    for t, lab in want:
        await pg.evaluate("t => { location.hash = 'help'; return STEM.startTemplate(t); }", t); ok = True
        try: await pg.locator('#' + lab + ' ' + look[lab]).first.wait_for(state='visible', timeout=25000)
        except Exception: ok = False
        check(ok, t + ' opens')
    # one project opened just before another must not take the second one's place away: the note it leaves is cleared after 4 seconds
    await pg.evaluate("""async () => { const put = t => sessionStorage.setItem('branaOpenProject', t); put(JSON.stringify({ kind: 'cad', data: { start: 'car' }, id: 'a', title: 'A' })); location.hash = 'help'; await new Promise(r => setTimeout(r, 200)); location.hash = 'cad-studio'; await new Promise(r => setTimeout(r, 1500)); put('{"kind":"later"}'); await new Promise(r => setTimeout(r, 4500)); }""")
    check(await pg.evaluate("sessionStorage.getItem('branaOpenProject')") == '{"kind":"later"}', 'opening one project does not forget the next')
    await pg.close()

async def phone(br, errs):
    for lab in ('circuit-studio', 'cad-studio', 'molecule-studio', 'bio-studio'):
        pg = await page(br, errs, 360); a = await studio(pg, lab)
        w = await pg.evaluate("document.documentElement.scrollWidth"); check(w <= 361, lab + ' fits a small phone', w)
        v, s = await a.locator('.kviews').bounding_box(), await a.locator('.wbmore').bounding_box()
        check(v['x'] + v['width'] <= s['x'] and v['height'] < 60, lab + ': the views are one line, clear of the menu the sound switch is in', v, s); await pg.close()
    # two fingers on the part bring it nearer; they neither turn it nor select a face
    cx = await br.new_context(viewport={'width': 390, 'height': 780}, is_mobile=True, has_touch=True); pg = await cx.new_page(); pg.on('pageerror', lambda e: errs.append(str(e))); await pg.goto(B); await pg.wait_for_function("window.STEM && STEM.labFocus")
    a = await studio(pg, 'cad-studio', 'cad', {'material': 'pla', 'feats': [BOX('Red', 0, 30, 30, 20, color='#ff0000')]}); cv = a.locator('.fig canvas'); b = await cv.bounding_box()
    red = lambda: cv.evaluate("c => { const d = c.getContext('2d').getImageData(0, 0, c.width, c.height).data; let n = 0; for (let i = 0; i < d.length; i += 4) if (d[i] > 90 && d[i + 1] < 60 && d[i + 2] < 60) n++; return n; }")
    x, y = b['x'] + b['width'] / 2, b['y'] + b['height'] / 2; cdp = await cx.new_cdp_session(pg)
    touch = lambda kind, *ds: cdp.send('Input.dispatchTouchEvent', {'type': kind, 'touchPoints': [{'x': x + d, 'y': y, 'id': i} for i, d in enumerate(ds)]})
    await pg.wait_for_timeout(500); was = await red(); await touch('touchStart', -30); await touch('touchStart', -30, 30)
    for d in (40, 50, 60): await touch('touchMove', -d, d)
    await touch('touchEnd'); await pg.wait_for_timeout(500); now = await red(); check(was > 0 and 2.5 < now / was < 5.5, 'two fingers twice as far apart make the part twice as big', was, now)
    check(await a.locator('[aria-label*="pinch to zoom"]').count() == 1, 'a phone is told to pinch'); await cx.close()

async def main():
    errs, run = [], [f for f in (circuit, cad, chemistry, biology, gadgets, machines, products, share, typing, menus, templates, phone) if not sys.argv[1:] or f.__name__ in sys.argv[1:]]   # name a part to run it alone
    async with async_playwright() as p:
        br = await p.chromium.launch()
        res = await asyncio.gather(*[f(br, errs) for f in run], return_exceptions=True)
        for f, r in zip(run, res):
            if isinstance(r, BaseException): check(False, f.__name__ + ' stopped', str(r)[:300])
        await br.close()
    check(not errs, 'no page errors', errs[:3]); print(len(bad), 'problem(s)'); sys.exit(1 if bad else 0)
asyncio.run(main())
