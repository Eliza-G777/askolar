# Share buttons hand out the address a chat app can preview. Run through apps/web/tests/e2e/run_all.py.
import os, asyncio
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch(); pg = await b.new_page()
        errors = []; pg.on('pageerror', lambda e: errors.append(str(e)))
        await pg.add_init_script("window.__shared = []; navigator.share = d => { window.__shared.push(d); return Promise.resolve(); };")
        await pg.goto(B + '#tutor/demo.tutor')
        await pg.wait_for_selector('.tpage .sharepage', timeout=15000)
        await pg.click('.tpage .sharepage')
        shared = await pg.evaluate('window.__shared')
        ok(len(shared) == 1 and shared[0]['url'].endswith('#tutor/demo.tutor'), 'in the demo the tutor page shares its own address')
        ok(shared and shared[0]['title'], 'with the tutor\'s name as the title')

        # on the live site (settings came from the site's server) the preview card is shared instead
        urls = await pg.evaluate("""(() => { STEM.served = true; const r = x => STEM.ui.shareUrl(x).replace(location.origin, '');
            return [r('tutor/meseret'), r('competition/demo-cup-2026'), r('s/tana-demo'), r('verify-BRS-PHYS-1-7C1D2E'),
                    r('tutor-course/7ec00000-0000-4000-8000-000000000001'), r('s/tana-demo/news'), r('competition/demo-cup-2026/play'), r('tutors'), r('my/family')]; })()""")
        ok(urls[:5] == ['/t/meseret', '/c/demo-cup-2026', '/s/tana-demo', '/v/BRS-PHYS-1-7C1D2E', '/k/7ec00000-0000-4000-8000-000000000001'], 'a tutor, competition, school, certificate and course share their card: %s' % urls[:5])
        ok(all('#' in u for u in urls[5:]), 'other pages share their own address: %s' % urls[5:])

        await pg.goto(B + '#s/demo-tana-secondary')
        await pg.wait_for_selector('.ssite .sharepage', timeout=15000)
        await pg.evaluate("window.__shared = []; STEM.served = false")
        await pg.click('.ssite .sharepage')
        shared = await pg.evaluate('window.__shared')
        ok(len(shared) == 1 and shared[0]['url'].endswith('#s/demo-tana-secondary') and 'Tana' in shared[0]['title'], 'a school page shares its address with the school\'s name')
        # a published course page shares its own address too
        await pg.goto(B + '#tutors/courses')
        await pg.wait_for_selector('a[href^="#tutor-course/"]', timeout=15000)
        href = await pg.get_attribute('a[href^="#tutor-course/"]', 'href')
        await pg.goto(B + href)
        await pg.wait_for_selector('.lhhero .sharepage', timeout=15000)
        await pg.evaluate("window.__shared = []; STEM.served = false")
        await pg.click('.lhhero .sharepage')
        shared = await pg.evaluate('window.__shared')
        ok(len(shared) == 1 and shared[0]['url'].endswith(href) and shared[0]['title'], 'a course page shares its address with the course\'s name')
        ok(not errors, 'no page errors: %s' % errors[:2])
        await b.close()
    print('FAILED: ' + ', '.join(fails) if fails else 'All share link checks passed')
    raise SystemExit(1 if fails else 0)
asyncio.run(main())
