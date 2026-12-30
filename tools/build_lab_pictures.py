"""Takes the picture on each lab's card in the phone app: the lab itself, running, in light and dark.
    python3 tools/build_lab_pictures.py [lab-id ...]        (all of them without a name)
Run it by hand after a lab is added or redrawn, after tools/build_mobile_labs.py. It needs Playwright and Pillow, as the browser
tests do. The moment a picture is taken differs from run to run, so GitHub checks that every lab has one, not that it is the same."""
import asyncio, json, pathlib, sys
from io import BytesIO
from PIL import Image
from playwright.async_api import async_playwright

ROOT = pathlib.Path(__file__).resolve().parent.parent
PACK, OUT = ROOT / 'apps/mobile/assets/labs', ROOT / 'apps/mobile/assets/lab_pics'
HOME = 'https://lab.askolar.invalid/'
# what somebody would do first, where a lab starts empty
START = {'bio-studio': "(() => { const v = document.querySelector('.iv'); v.value = 'temp'; v.dispatchEvent(new Event('change')); const l = document.querySelector('.lv'); l.value = 9; l.dispatchEvent(new Event('change')); document.querySelector('.run').click(); })()",
         'circuit-studio': "(() => { document.querySelector('.tpl [data-k=traffic]').click(); document.querySelector('.tools [data-t=select]').click(); })()",
         'cad-studio': "document.querySelector('.machines [data-m=car]').click()",
         'dice-probability': "[...document.querySelectorAll('[data-n=\"1000\"]')].forEach(b => b.click())",
         'reaction-mixer': "[...document.querySelectorAll('.panel button')].filter(b => b.textContent.trim() === 'Mix').forEach(b => b.click())",
         'balance-equations': "document.querySelector('.up').click()"}
PLAIN = '.wbbar,.wbshelf,.wbfloat{display:none!important}.labtools,.dragbar,.ksound,.kviews,.grabtip,.kwarn,.legend,.ph-big,article.focused{visibility:hidden!important}.fstage{visibility:visible!important;inset:0!important;padding:0!important}.fstage .fig{visibility:visible!important}.kviews,.legend,.ph-big,.toast,.toasts,#toast{display:none!important}'
HOLD = "window.SupademyLab={postMessage(){}};const _r=requestAnimationFrame.bind(window);window.requestAnimationFrame=f=>window.__stop?0:_r(f)"


def page(lab, theme, needs):
    read = lambda f: (PACK / f).read_text(encoding='utf-8')
    settings = json.dumps({'id': lab, 'lang': 'en', 'theme': theme, 'site': HOME, 'user': None, 'progress': None})
    return (read('page.html').replace('<!--LAB-->', f"<script>window.LAB={settings};</script>", 1)
            .replace('<!--FILES-->', '\n'.join(f'<script>\n{read(f)}\n</script>' for f in needs[lab]), 1))


async def take(browser, lab, theme, needs, gate):
    async with gate:
        context = await browser.new_context(viewport={'width': 660, 'height': 440})
        try:
            p = await context.new_page()
            await p.add_init_script(HOLD)
            html = page(lab, theme, needs)
            await p.route(HOME + '**', lambda r: r.fulfill(body=html, content_type='text/html; charset=utf-8'))
            await p.goto(HOME)
            await p.wait_for_selector('.fstage', state='attached', timeout=30000)
            await p.add_style_tag(content=PLAIN)
            await p.evaluate("document.body.classList.add('labpic'); dispatchEvent(new Event('resize'))")
            if lab in START:
                await p.evaluate(START[lab])
            await p.wait_for_timeout(2600)
            await p.evaluate('window.__stop = 1')
            await p.wait_for_timeout(150)
            shot = Image.open(BytesIO(await p.screenshot(timeout=60000))).convert('RGB').resize((480, 320), Image.LANCZOS)
            shot.save(OUT / f'{lab}-{theme}.webp', quality=74, method=6)
        finally:
            await context.close()


async def main():
    needs = json.loads((PACK / 'labs.json').read_text(encoding='utf-8'))
    labs = sys.argv[1:] or sorted(needs)
    OUT.mkdir(exist_ok=True)
    gate = asyncio.Semaphore(4)
    jobs, done = [(lab, theme) for lab in labs for theme in ('light', 'dark')], []
    async with async_playwright() as pw:
        for i in range(0, len(jobs), 12):   # a new browser now and then: one that has drawn many labs runs out of memory
            browser = await pw.chromium.launch(args=['--use-angle=swiftshader', '--enable-unsafe-swiftshader'])
            done += await asyncio.gather(*[take(browser, lab, theme, needs, gate) for lab, theme in jobs[i:i + 12]], return_exceptions=True)
            await browser.close()
    failed = [(j, str(e)[:120]) for j, e in zip(jobs, done) if e]
    for old in OUT.glob('*.webp'):
        if old.stem.rsplit('-', 1)[0] not in needs:
            old.unlink()
    print(len(jobs) - len(failed), 'pictures,', sum(f.stat().st_size for f in OUT.glob('*.webp')) // 1024, 'KB')
    if failed:
        sys.exit(f'not taken: {failed}')

asyncio.run(main())
