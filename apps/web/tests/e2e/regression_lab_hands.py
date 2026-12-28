# Labs worked by hand (STEM.kit.grab), the calculus breakdown, the breathing chest and the beating heart. Demo mode.
# Run through apps/web/tests/e2e/run_all.py.
import os, asyncio
from playwright.async_api import async_playwright
from localonly import local_only
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')

# lab: what to take hold of, how far to move it, and the slider it must change
DRAG = [('pendulum-energy', 'bob', -70, 0, 'amp'), ('forces-motion', 'push', 60, 0, 'f'), ('graph-transformer', 'origin', 70, -40, 'h'), ('ohms-law', 'point', 80, 0, 'v'),
        ('projectile-motion', 'aim', 40, -10, 'spd'), ('projectile-motion', 'flag', -90, 0, 'tg'), ('optics-bench', 'object', 50, -30, 'uu'), ('optics-bench', 'focus', -30, 0, 'ff'),
        ('membrane-diffusion', 'heat', 0, -40, 'temp'), ('collision-theory', 'heat', 0, -40, 'temp'), ('ph-scale', 'acid', 0, 0, 'ph'), ('calculus-steps', 'p', 60, 0, 'px'),
        ('electricity-maker', 'magnet', 80, 0, 'mx'), ('machines-lab', 'pivot', -40, 0, 'ld'), ('geometry-hands', 'C', 40, -30, 'tx')]
# integrals and derivatives whose answers are checked by numbers, not by their wording
WORK = [(0, 'x^2·sin(x)'), (0, 'sin(x^2)'), (0, 'x/(x^2+1)'), (0, 'x^x'), (0, '3^(2x)'), (1, '3x^2 - 4x + 7'), (1, 'x·exp(x)'), (1, 'x·cos(x^2)'), (1, 'ln(x)'), (1, '1/(x^2-1)'),
        (1, 'sin(x)^2'), (1, 'x^2/(x+1)'), (1, '1/(4+x^2)'), (1, 'x^2·exp(3x)')]
FIND = "([l, n]) => { const a = document.getElementById(l), c = a && [...a.querySelectorAll('canvas')].find(c => c.__hand); if (!c) return null; c.scrollIntoView({ block: 'center', behavior: 'instant' }); const r = c.getBoundingClientRect(), h = n ? c.__hand[n] : { x: r.width / 2, y: r.height * .3 }; return h ? [r.x + h.x, r.y + h.y] : null }"


async def main():
    fails = []

    def check(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c:
            fails.append(m)

    async with async_playwright() as p:
        br = await p.chromium.launch()
        errs = []

        async def new(phone=False):
            cx = await br.new_context(viewport={'width': 380 if phone else 1280, 'height': 800}, has_touch=phone, is_mobile=phone)
            pg = await cx.new_page()
            await local_only(pg, B)
            pg.on('pageerror', lambda e: errs.append(str(e)))
            return pg

        async def lab(pg, name):
            await pg.goto(B + '#' + name)
            await pg.wait_for_function("l => { const a = document.getElementById(l); return !!(a && [...a.querySelectorAll('canvas')].some(c => c.__hand)) }", arg=name, timeout=40000)
            await pg.wait_for_timeout(500)

        async def drag(pg, name, what, dx, dy):
            top, same = None, 0   # other labs on the page may still be starting and pushing this one down
            for _ in range(40):
                await pg.evaluate(FIND, [name, what])
                now = await pg.evaluate("l => [...document.getElementById(l).querySelectorAll('canvas')].find(c => c.__hand).getBoundingClientRect().top", name)
                same = same + 1 if now == top else 0
                top = now
                if same == 3:
                    break
                await pg.wait_for_timeout(60)
            at = await pg.evaluate(FIND, [name, what])
            if not at:
                return False
            await pg.mouse.move(*at)
            await pg.mouse.down()
            for k in range(1, 7):
                await pg.mouse.move(at[0] + dx * k / 6, at[1] + dy * k / 6)
                await pg.wait_for_timeout(20)
            if not (dx or dy):
                await pg.wait_for_timeout(600)
            await pg.mouse.up()
            await pg.wait_for_timeout(80)
            return True

        # ---------- everything that can be held moves its own slider ----------
        pg = await new()
        seen = None
        for name, what, dx, dy, slider in DRAG:
            if name != seen:
                await lab(pg, name)
                tip = await pg.locator(f'#{name} .grabtip:visible').count()
                check(tip == 1, f'{name}: says what to take hold of ({tip})')
            seen, val = name, "([l, s]) => +document.querySelector('#' + l + ' input.' + s).value"
            before = await pg.evaluate(val, [name, slider])
            ok = await drag(pg, name, what, dx, dy)
            after = await pg.evaluate(val, [name, slider])
            check(ok and before != after, f'{name}: moving “{what}” changes {slider} ({before} to {after})')
        check(await pg.locator('#geometry-hands .grabtip').count() == 0, 'the hint goes once it has been used')

        # ---------- pouring, tapping, throwing ----------
        await lab(pg, 'titration-lab')
        await drag(pg, 'titration-lab', 'tap', 0, 0)
        check('0.00 mL' not in await pg.inner_text('#titration-lab .simbody .stats'), 'holding the burette tap pours')
        await lab(pg, 'reaction-mixer')
        before = await pg.evaluate("document.querySelector('#reaction-mixer .out').textContent")
        for what, dx in (('first', 200), ('second', -200)):
            await drag(pg, 'reaction-mixer', what, dx, -70)
        check(before != await pg.evaluate("document.querySelector('#reaction-mixer .out').textContent"), 'carrying both bottles over the beaker mixes them')
        await lab(pg, 'circuit-builder')
        cur = "[...document.querySelectorAll('#circuit-builder .simbody .stat')].find(s => /Current/.test(s.textContent)).querySelector('b').textContent"
        before = await pg.evaluate(cur)
        await drag(pg, 'circuit-builder', 'key', 0, 0)
        after = await pg.evaluate(cur)
        check(before != after, f'tapping the drawn switch opens the circuit ({before} to {after})')

        # ---------- take a function apart ----------
        await lab(pg, 'calculus-steps')
        bad = await pg.evaluate("""async work => { await STEM.takeApart.ready(); const M = STEM.mathEngine, out = [], at = (n, x) => { const f = { atan: Math.atan }; const v = n => n.t === 'fn' && f[n.f] ? f[n.f](v(n.a)) : n.t === 'num' ? n.v : n.t === 'var' ? x : n.t === 'fn' ? M.ev({ t: 'fn', f: n.f, a: { t: 'num', v: v(n.a) } }, {}) : n.t === 'neg' ? -v(n.a) : M.ev({ t: n.t, a: { t: 'num', v: v(n.a) }, b: { t: 'num', v: v(n.b) } }, {}); return v(n); };
            for (const [how, src] of work) { const { f, tree } = STEM.takeApart(src, how); if (!tree) { out.push(src + ': no answer'); continue; } const [top, low] = how ? [tree.ans, f] : [f, tree.ans];
                for (const x of [.37, 1.43, 2.11]) { const slope = (at(top, x + 1e-5) - at(top, x - 1e-5)) / 2e-5; if (Math.abs(slope - at(low, x)) > 1e-3 * Math.max(1, Math.abs(slope))) { out.push(src + ' at ' + x); break; } } } return out; }""", WORK)
        check(not bad, f'{len(WORK)} derivatives and integrals agree with the numbers {bad}')
        check(await pg.evaluate("STEM.takeApart('exp(x^2)', 1).tree === null"), 'an integral with no simple answer is not given one')
        box = pg.locator('#calculus-steps')
        await box.locator('.fx').fill('sin(x^2)')
        await box.locator('.fx').press('Enter')
        await box.locator('.czp [data-r]').first.wait_for()
        wrong = [r for r in await box.locator('.czp [data-r]').evaluate_all('b => b.map(x => x.dataset.r)') if r != 'chain']
        await box.locator(f'.czp [data-r="{wrong[0]}"]').click()
        check('Not here' in await box.locator('.czp').inner_text() and await box.locator('.czr').count() == 0, 'a wrong rule gets a hint, not the answer')
        await box.locator('.czp [data-r="chain"]').click()
        check('Chain rule' in await box.locator('.czr').first.inner_text(), 'the right rule opens the part up')
        for _ in range(12):
            if await box.locator('.czp .nx').count() == 0:
                break
            await box.locator('.czp .nx').click()
        check('2xcos(x2)' in (await box.locator('.czend').inner_text()).replace(' ', '').replace('\n', ''), 'and the last line is the whole derivative')
        await box.locator('.fx').fill('2x +')
        await box.locator('.kwarn:visible').wait_for()
        check(True, 'half a function gets a message')
        await box.locator('.kviews [data-v="1"]').click()
        await box.locator('[data-f="x·exp(x)"]').click()
        await box.locator('.czp .all').click()
        await box.locator('.czp .back').click()
        check(await box.locator('.kviews [data-v="0"]').get_attribute('aria-selected') == 'true', 'an integral can be checked by differentiating it')

        # ---------- the chest and the heart ----------
        await lab(pg, 'breathing-lab')
        stat = "l => [...document.querySelectorAll(l + ' .simbody .stat b')].map(b => parseFloat(b.textContent))"
        sea = await pg.evaluate(stat, '#breathing-lab')
        await pg.locator('#breathing-lab [data-alt="2355"]').click()
        await pg.wait_for_timeout(120)
        addis = await pg.evaluate(stat, '#breathing-lab')
        await pg.locator('#breathing-lab [data-alt="4550"]').click()
        await pg.wait_for_timeout(120)
        peak = await pg.evaluate(stat, '#breathing-lab')
        check(sea[3] >= 96 and 90 <= addis[3] < sea[3] and 75 <= peak[3] < addis[3], f'less oxygen reaches the blood higher up ({sea[3]}, {addis[3]}, {peak[3]}%)')
        await drag(pg, 'breathing-lab', 'dia', 0, 70)
        check(await pg.locator('#breathing-lab .kmis li.done').count() >= 1, 'a breath can be taken by hand')
        await lab(pg, 'heart-detail')
        await drag(pg, 'heart-detail', 'beat', 0, 0)   # settle the page, then hold the marker and visit each part of the beat
        at = await pg.evaluate(FIND, ['heart-detail', 'beat'])
        await pg.mouse.move(*at)
        await pg.mouse.down()
        left, wide = await pg.evaluate("(() => { const r = document.querySelector('#heart-detail canvas').getBoundingClientRect(); return [r.x + 14, r.width - 28] })()")
        real = await pg.evaluate(FIND, ['heart-detail', 'beat'])   # the beat went on while the mouse came down
        phase = []
        for part in (.25, .53, .74, .875):
            want = str(len(phase) + 1)
            for nudge in (0, .02, -.02, .035, -.035):   # on a slow computer the marker is held a little off its middle: feel for the place, as a hand does
                await pg.mouse.move(left + (part + nudge) * wide - (real[0] - at[0]), at[1])
                try:
                    await pg.wait_for_function("n => document.querySelector('#heart-detail .phase').innerText.startsWith(n)", arg=want, timeout=2000)
                    break
                except Exception:
                    pass
            phase.append((await pg.inner_text('#heart-detail .phase'))[:1])
        await pg.mouse.up()
        check(phase == ['1', '2', '3', '4'], f'the marker moves through the beat ({phase})')

        # ---------- the dissection: cut down, fold back, lift out, look behind ----------
        async def soon(what, arg=None):   # true as soon as it happens, false if it has not after 10 seconds
            try:
                await pg.wait_for_function(what, arg=arg, timeout=10000)
                return True
            except Exception:
                return False
        HELD = "n => [...document.querySelectorAll('#dissection-lab canvas')].some(c => c.__hand && c.__hand[n])"
        await lab(pg, 'dissection-lab')
        await pg.click('#dissection-lab .kviews [data-v="1"]')
        for layer in ('skin', 'muscle', 'bone'):
            await soon(HELD, 'knife')
            await drag(pg, 'dissection-lab', 'knife', 0, 700)
            check(await soon("l => !document.querySelector(`#dissection-lab .layers button[data-l=${l}].on`)", layer), f'the scalpel opens the {layer}')
        await soon(HELD, 'intestine2')
        await drag(pg, 'dissection-lab', 'intestine2', 300, 0)
        await pg.click('#dissection-lab .orgs button[data-o=kidney]')
        check(await soon("() => [...document.querySelectorAll('#dissection-lab .kmis li.done')].some(l => /kidneys/.test(l.innerText))"), 'the intestines lift out and the kidneys are behind them')
        await pg.click('#dissection-lab .in')
        check(await soon("() => /Kidney/.test(document.querySelector('#dissection-lab .zoomtrail').innerText)"), 'the trail says where you are')
        await pg.click('#dissection-lab .zoomtrail button')
        check(await pg.locator('#dissection-lab .orgs').is_visible(), 'and the trail goes back to the body')

        # ---------- on a phone: holding something does not scroll the page, a swipe elsewhere does ----------
        pg = await new(True)
        await lab(pg, 'forces-motion')
        await pg.evaluate(FIND, ['forces-motion', 'push'])
        stopped = "([l, n]) => { const a = document.getElementById(l), c = [...a.querySelectorAll('canvas')].find(c => c.__hand), r = c.getBoundingClientRect(), h = n ? c.__hand[n] : { x: 8, y: 8 }; const t = new Touch({ identifier: 1, target: c, clientX: r.x + h.x, clientY: r.y + h.y }); return !c.dispatchEvent(new TouchEvent('touchstart', { touches: [t], targetTouches: [t], cancelable: true, bubbles: true })) }"
        check(await pg.evaluate(stopped, ['forces-motion', 'push']), 'a finger on the arrow does not scroll the page')
        check(not await pg.evaluate(stopped, ['forces-motion', None]), 'a finger anywhere else still does')
        for name in ('calculus-steps', 'breathing-lab', 'heart-detail', 'electricity-maker', 'machines-lab', 'geometry-hands'):
            await lab(pg, name)
            over = await pg.evaluate('document.documentElement.scrollWidth - innerWidth')
            check(over <= 0, f'{name} fits a phone ({over}px over)')

        check(not errs, 'no page errors: ' + '; '.join(errs[:3]))
        await br.close()
    print(f'{len(fails)} problem(s)')
    raise SystemExit(1 if fails else 0)

asyncio.run(main())
