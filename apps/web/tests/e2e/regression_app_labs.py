# The labs packed inside the phone app (apps/mobile/assets/labs) start without asking the network for anything.
# The page is put together here as apps/mobile/lib/lab_pack.dart does it. Run through run_all.py.
import asyncio, json, pathlib
from playwright.async_api import async_playwright
LABS = pathlib.Path(__file__).resolve().parents[4] / 'apps' / 'mobile' / 'assets' / 'labs'
HOME = 'https://lab.askolar.invalid/'
read = lambda f: (LABS / f).read_text(encoding='utf-8')

async def main():
    fails, needs = [], json.loads(read('labs.json'))
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    def page(lab, lang):
        files = ([f'{lang}.js'] if lang != 'en' else []) + needs[lab]
        settings = json.dumps({'id': lab, 'lang': lang, 'theme': 'light', 'site': 'https://example.org', 'user': None, 'progress': None})
        return read('page.html').replace('<!--LAB-->', f'<script>window.LAB={settings};</script>', 1).replace('<!--FILES-->', '\n'.join(f'<script>\n{read(f)}\n</script>' for f in files), 1)
    async with async_playwright() as p:
        b = await p.chromium.launch()
        for lab, lang in [*[(x, 'en') for x in sorted(needs) if x.endswith('-studio')], ('pendulum-energy', 'sw'), ('titration-lab', 'am')]:
            pg = await (await b.new_context(viewport={'width': 390, 'height': 800})).new_page(); asked, said = [], []
            async def answer(route, *, html=page(lab, lang), asked=asked):
                if route.request.url == HOME: return await route.fulfill(body=html, content_type='text/html; charset=utf-8')
                asked.append(route.request.url); await route.abort()
            await pg.route('**/*', answer)
            await pg.expose_function('told', lambda m, said=said: said.append(json.loads(m)))
            await pg.add_init_script('window.SupademyLab = { postMessage: m => told(m) }')
            await pg.goto(HOME)
            for _ in range(75):
                if any(m['t'] == 'ready' for m in said): break
                await pg.wait_for_timeout(200)
            await pg.wait_for_timeout(300)
            ok(any(m['t'] == 'ready' for m in said) and await pg.locator('.simbody canvas, .simbody svg').count() > 0, f'{lab} ({lang}) starts')
            asked = [u for u in asked if not u.endswith('/favicon.ico')]
            ok(not asked, f'{lab} asks the network for nothing {asked[:3]}')
            bad = [m['text'] for m in said if m['t'] == 'error']; ok(not bad, f'{lab} has no errors {bad[:2]}')
            await pg.context.close()
        await b.close()
    if fails: raise SystemExit(1)
asyncio.run(main())
