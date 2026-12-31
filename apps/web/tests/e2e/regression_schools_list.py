"""The list of schools (#schools): your own school first, the others by region, demo schools apart, and still quick to use with many schools."""
import asyncio, os, sys
from playwright.async_api import async_playwright
from localonly import local_only
B = os.environ.get('BRANA_URL', 'http://localhost:8080/'); fails = []
def check(ok, what):
    print(('ok    ' if ok else 'FAIL  ') + what)
    if not ok: fails.append(what)
MANY = """() => { const real = STEM.store.listSchools.bind(STEM.store); STEM.store.listSchools = async all => { const l = (await real(all)).map(s => ({ ...s, country: 'Ethiopia' })); if (all) return l;
  for (let i = 1; i <= 23; i++) l.push({ id: 'x' + i, slug: 'school-' + i, name: 'Lake School ' + i, name_am: '', city: 'Kisumu', region: 'Nyanza', country: 'Kenya', color: '#0f766e', tagline: '', logo: '' });
  l.push({ id: 'y', slug: 'no-region', name: 'Hill School', name_am: '', city: '', region: '', country: 'Kenya', color: 'bad', tagline: '<b>x</b>', logo: '' }); return l; }; STEM.route(); }"""
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(); errs = []
        c = await b.new_context(viewport={'width': 1280, 'height': 900}); await local_only(c, B); g = await c.new_page(); g.on('pageerror', lambda e: errs.append(str(e)))
        heads = lambda: g.evaluate("[...document.querySelectorAll('.sdgrp h3')].map(x => x.textContent)")
        await g.goto(B + '#schools'); await g.wait_for_selector('.sdrows .schcard')
        check(await heads() == ['Amhara', 'Demo schools'], 'schools stand under their region, demo schools under their own heading')
        check(await g.locator('.sdmine').count() == 0 and await g.locator('.sdgrp').last.locator('.demotag').count() == 2, 'a visitor sees no school of their own, and each demo school says so')
        check('Addis Ababa, Addis Ababa' not in await g.inner_text('.sdlist'), 'a town named like its region is written once')
        await g.goto(B + '#login'); await g.fill('form.login [name=u]', 'demo.liya'); await g.fill('form.login [name=p]', 'demo1234'); await g.press('form.login [name=p]', 'Enter'); await g.wait_for_function('()=>STEM.state.mySchool')
        await g.goto(B + '#schools'); await g.wait_for_selector('.sdmine')
        links = await g.evaluate("[...document.querySelectorAll('.sdmine a')].map(a => a.getAttribute('href'))")
        check('Tana Demo' in await g.inner_text('.sdmine h3') and links[:3] == ['#my/school', '#my/school/timetable', '#my/school/notices'], f'a student finds their own school first, with its everyday links {links}')
        # many schools, in more than one country
        await g.evaluate(MANY); await g.wait_for_function("()=>[...document.querySelectorAll('.sdgrp h3')].some(x => x.textContent === 'Nyanza, Kenya')")
        check(await heads() == ['Amhara, Ethiopia', 'Kenya', 'Nyanza, Kenya', 'Demo schools'], f'with several countries, each region says which {await heads()}')
        big = g.locator('.sdgrp', has_text='Nyanza, Kenya'); check(await big.locator('.schcard').count() == 8 and '23 schools' in await big.inner_text(), 'a long region shows its first eight and how many there are')
        await big.locator('.sdall').click(); check(await big.locator('.schcard').count() == 23 and await big.locator('.schcard').nth(8).evaluate('x => x === document.activeElement'), 'the button shows all of them and stays at the place you were reading')
        await g.fill('.sq', 'lake school 21'); check(await g.locator('.schcard').count() == 1 and '1 school' == (await g.inner_text('.scount')).strip(), 'a search looks through every school, also those not shown yet')
        await g.fill('.sq', ''); await g.select_option('.sreg', 'demo'); check(await g.locator('.schcard').count() == 2, 'the choice of region narrows the list')
        await g.fill('.sq', 'zzz'); check(await g.locator('.schcard').count() == 0 and await g.locator('.snone').is_visible(), 'nothing found says so')
        await g.fill('.sq', ''); await g.select_option('.sreg', ''); check(await g.locator('.sdlist b b').count() == 0 and '<b>x</b>' in await g.inner_text('.sdlist'), 'what a school writes is shown as text')
        for w in (380, 768):
            await g.set_viewport_size({'width': w, 'height': 800}); await g.wait_for_timeout(200)
            over = await g.evaluate('document.documentElement.scrollWidth - innerWidth'); small = await g.evaluate("[...document.querySelectorAll('.sdlist .schcard,.sdmine a,.sreg,.sdjoin a')].filter(x => x.getBoundingClientRect().height < 40).map(x => x.textContent.trim().slice(0, 20) + x.getBoundingClientRect().height)")
            check(over <= 0 and not small, f'it fits at {w} pixels and everything is easy to press {over} {small}')
        for lang, word in (('am', 'የማሳያ ትምህርት ቤቶች'), ('om', 'Manneen barnootaa agarsiisaa'), ('sw', 'Shule za majaribio')):
            await g.evaluate('l => STEM.i18n.set(l)', lang)
            try: await g.wait_for_function("w => [...document.querySelectorAll('.sdgrp h3')].some(x => x.textContent.includes(w))", arg=word, timeout=8000); check(True, f'the headings speak {lang}')
            except Exception: check(False, f'the headings speak {lang}: {await heads()}')
        await b.close(); print('PAGEERR ' + '; '.join(errs) if errs else 'no page errors'); fails.extend(errs)
    print('FAILED: %d' % len(fails) if fails else 'all checks passed'); sys.exit(1 if fails else 0)
asyncio.run(main())
