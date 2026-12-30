# The book reader as it is packed in the phone app (apps/mobile/assets/reader, built by tools/build_mobile_reader.py). The page runs at
# phone size with no network at all; this test plays the app at the other end of the channel. fixtures/reader-forces.pdf is a made-up chapter.
# Run through apps/web/tests/e2e/run_all.py. SHOTS=<folder> also saves pictures.
import os, asyncio, base64, json, pathlib
from playwright.async_api import async_playwright
HERE = pathlib.Path(__file__).resolve().parent
PACK = HERE.parents[2] / 'mobile' / 'assets' / 'reader'
PDF, PART, HOME = (HERE / 'fixtures' / 'reader-forces.pdf').read_bytes(), 524288, 'https://read.askolar.invalid/'
SHOTS = os.environ.get('SHOTS', '')
BOOK = {'id': 'et-physics-g9-student', 'title': 'Physics, Grade 9', 'subject': 'physics', 'url': 'https://books.example/', 'read_url': 'https://books.example/p.pdf', 'lang': 'en', 'status': 'approved'}
USER = {'id': 'u1', 'username': 'liya', 'full_name': 'Liya', 'role': 'student'}

class App:
    """The app's side: keeps parts and the memory, answers questions, notes everything else that was said."""
    def __init__(self): self.said, self.kept, self.net, self.memory, self.fetched, self.ai, self.voice = [], {}, True, '{}', 0, [], True
    async def told(self, page, text):
        m = json.loads(text); self.said.append(m)
        if m['t'] == 'memory': self.memory = m['text']
        if m['t'] != 'ask': return
        ok, v = True, None; a = m.get('args')
        if m['call'] == 'part':
            n = a['part']
            if n not in self.kept:
                if self.net: self.kept[n] = PDF[n * PART:(n + 1) * PART]; self.fetched += 1
            if n in self.kept: v = {'size': len(PDF), 'b64': base64.b64encode(self.kept[n]).decode()}
            else: ok, v = False, {'text': 'No internet. The parts of this book you have already read open without it.', 'offline': True}
        elif m['call'] == 'count': v = len(self.kept)
        elif m['call'] == 'names': v = []
        elif m['call'] == 'ai': self.ai.append(a); v = {'hook': 'Imagine a football at rest.', 'ask': 'What makes it move?'} if a.get('task') == 'story' else {'reply': 'A **force** is a push or a pull.'}
        elif m['call'] == 'say' and not self.voice: ok, v = False, {'text': 'This device has no voice for the language of this book.'}
        elif m['call'] == 'say': await asyncio.sleep(.02)
        try: await page.evaluate('([i, ok, v]) => STEM.appReply(i, ok, v)', [m['id'], ok, v])
        except Exception: pass
    def count(self, t): return sum(m['t'] == t for m in self.said)

async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    raw = (PACK / 'page.html').read_text(encoding='utf-8')
    async with async_playwright() as p:
        b = await p.chromium.launch()
        async def open_(app, lang='en', dark=False, user=USER, book=BOOK, size=(390, 760)):
            ctx = await b.new_context(viewport={'width': size[0], 'height': size[1]}, device_scale_factor=2, is_mobile=True, has_touch=True, reduced_motion='reduce')
            pg = await ctx.new_page(); pg.set_default_timeout(15000); pg.errs, pg.asked = [], []
            pg.on('pageerror', lambda e: pg.errs.append(str(e)[:200])); pg.on('console', lambda m: pg.errs.append(m.text[:200]) if m.type == 'error' else None)
            head = '<script>window.READ=' + json.dumps({'book': book, 'lang': lang, 'dark': dark, 'user': user, 'memory': app.memory, 'voice': True}).replace('<', '\\u003c') + '</script>'
            html = raw.replace('<!--READ-->', head, 1).replace('<!--WORDS-->', '' if lang == 'en' else '<script>' + (PACK / (lang + '.js')).read_text(encoding='utf-8') + '</script>', 1)
            async def route(r):
                if r.request.url.split('#')[0] == HOME: return await r.fulfill(body=html, content_type='text/html; charset=utf-8')
                pg.asked.append(r.request.url[:120]); await r.abort()
            await ctx.route('**/*', route)
            await pg.expose_function('toApp', lambda t: asyncio.ensure_future(app.told(pg, t)) and None)
            await pg.add_init_script('window.SupademyReader = { postMessage: t => { window.toApp(t); } }')
            await pg.goto(HOME)
            try: await pg.wait_for_selector('.rdscene h2, .rdmid h2', timeout=12000)
            except Exception: raise SystemExit(f'the page did not open: {pg.errs[:4]} {pg.asked[:3]} {[str(x)[:200] for x in app.said[:6]]}')
            return pg
        shot = lambda pg, n: pg.screenshot(path=str(pathlib.Path(SHOTS) / (n + '.png'))) if SHOTS else asyncio.sleep(0)

        a = App(); pg = await open_(a); await pg.wait_for_selector('.rdscene h2')
        ok(a.count('ready') == 1 and a.fetched >= 1, 'the book opens; its parts come from the app')
        ok(await pg.locator('.rdp').count() > 2 and await pg.evaluate('document.documentElement.scrollWidth <= innerWidth'), 'it reads as a story and fits a phone')
        ok(await pg.evaluate("['.x', '.toc', '[data-t=ask]'].every(s => { const i = document.querySelector('.rd ' + s + ' .ico'), c = getComputedStyle(i); return c.fill === 'none' && c.stroke !== 'none' && i.getBoundingClientRect().width >= 16; })"), 'every button shows its icon')
        await shot(pg, 'read-1')
        k = await pg.evaluate("STEM.reader.state().topic.parts.findIndex(s => s.refs.includes('figure 2.1'))")
        for _ in range(k): await pg.keyboard.press('ArrowRight'); await pg.wait_for_timeout(90)
        await pg.wait_for_selector('.rdpic.lit img'); await pg.wait_for_timeout(300); await shot(pg, 'read-2')
        ok('Figure 2.1' in await pg.inner_text('.rdpic figcaption'), 'the picture a paragraph names comes with it')
        m = json.loads(a.memory)['books']['et-physics-g9-student']
        ok(m['title'] == 'Physics, Grade 9' and m['n'] > 1 and m['on'] >= 1 and m['near'], 'the app is told where the reader is')

        # the AI, through the app
        await pg.click('[data-t=explain]'); await pg.wait_for_selector('.whside strong, .whside b')
        ok(a.ai and a.ai[0]['mode'] == 'read' and a.ai[0]['task'] == 'explain' and a.ai[0]['lang'] == 'en' and 'Written by AI' in await pg.inner_text('.whside'), 'simpler words are asked through the app, and say they are AI')
        await shot(pg, 'read-3'); await pg.evaluate('STEM.appBack()')
        ok(await pg.locator('.whside').count() == 0 and a.count('close') == 0, 'Back closes the answer first, not the book')
        # a tap on a sentence opens the helper's menu; Back closes that first too
        await pg.locator('.rdp.on [data-s]').first.click(position={'x': 12, 'y': 10}); await pg.wait_for_selector('.wh'); await pg.evaluate('STEM.appBack()')
        ok(await pg.locator('.wh').count() == 0 and a.count('close') == 0, 'Back closes the sentence menu, not the book')
        # the phone's voice
        await pg.click('[data-t=listen]'); await pg.wait_for_timeout(400)
        said = [x['args']['text'] for x in a.said if x.get('call') == 'say']
        ok(len(said) > 2 and len(set(said)) > 2, 'the phone reads on, sentence after sentence'); await pg.click('[data-t=listen]')
        ok(a.count('hush') >= 1, 'and stops when asked'); a.voice = False
        await pg.click('[data-t=listen]'); await pg.wait_for_function("/no voice/.test(document.getElementById('toast').textContent)")
        ok(await pg.get_attribute('[data-t=listen]', 'aria-pressed') == 'false', 'a phone without the voice says so')
        # the real page, contents, keeping a line
        await pg.click('[data-t=page]'); await pg.wait_for_selector('.rdpage canvas'); await shot(pg, 'read-4'); await pg.evaluate('STEM.appBack()')
        ok(await pg.locator('.rdpage').count() == 0, 'the printed page opens and closes')
        await pg.click('[data-t=keep]'); await pg.click('.toc'); await pg.wait_for_selector('.rdsheet [data-k]')
        await pg.click('.rdsheet .all'); await pg.wait_for_function("/Saved/.test(document.querySelector('.svd').textContent)")
        ok(json.loads(a.memory)['books']['et-physics-g9-student'].get('saved') is True, 'the whole book can be saved from inside it'); await shot(pg, 'read-5')
        await pg.evaluate('STEM.appBack()'); await pg.evaluate('STEM.appBack()'); await pg.wait_for_timeout(100)
        ok(a.count('close') == 1, 'then Back closes the book'); ok(not pg.errs and not pg.asked, f'no error and nothing asked of the network {pg.errs[:2]} {pg.asked[:2]}')

        # again, with no internet, where it was left
        a.net = False; was = json.loads(a.memory)['books']['et-physics-g9-student']; before = a.fetched
        pg = await open_(a, dark=True); await pg.wait_for_selector('.rdscene h2'); await pg.wait_for_timeout(500)
        now = json.loads(a.memory)['books']['et-physics-g9-student']
        ok(a.fetched == before and now['p'] == was['p'] and now['i'] == was['i'], 'it opens again with no internet, where it was left')
        ok(await pg.get_attribute('.rd', 'data-tint') == 'night', 'dark, like the phone'); await shot(pg, 'read-6')
        c = App(); c.net = False; pg = await open_(c); await pg.wait_for_selector('.rdmid h2')
        ok('No internet' in await pg.inner_text('.rdmid'), 'a book that is not on the phone says there is no internet')
        await pg.click('.own'); await pg.wait_for_timeout(60); ok(c.count('own') == 1, 'and offers a PDF from the phone, which the app picks')
        c.net = True; await pg.click('.re'); await pg.wait_for_selector('.rdscene h2'); ok(True, 'Try again opens it once the internet is back')

        # a visitor, a PDF from the phone, and the other languages on a small phone
        v = App(); pg = await open_(v, user=None); await pg.wait_for_selector('.rdscene h2'); await pg.click('[data-t=explain]'); await pg.click('.whside a[href="#login"]'); await pg.wait_for_timeout(60)
        ok(not v.ai and any(x['t'] == 'go' and x['route'] == 'login' for x in v.said), 'a visitor is asked to log in for the AI, by the app')
        o = App(); pg = await open_(o, book={'id': 'device-1abc', 'title': 'My notes', 'subject': 'all', 'url': '', 'read_url': 'device', 'lang': 'en', 'status': 'approved'}); await pg.wait_for_selector('.rdscene h2'); await pg.click('.toc'); await pg.wait_for_selector('.rdsheet [data-r]')
        ok(not await pg.locator('.rdsheet .all').is_visible(), 'a PDF from the phone has nothing to save')
        for lang, word in (('am', 'ያዳምጡ'), ('om', None)):
            x = App(); pg = await open_(x, lang=lang, size=(320, 568)); await pg.wait_for_selector('.rdscene h2'); await pg.wait_for_timeout(400); bar = await pg.inner_text('.rdbar'); await shot(pg, 'read-' + lang)
            ok((word in bar if word else 'Listen' not in bar) and await pg.evaluate("document.documentElement.scrollWidth <= innerWidth && [...document.querySelectorAll('.rdbar button')].every(b => b.getBoundingClientRect().right <= innerWidth + 1)"), f'{lang}: the tools are in that language and fit a small phone')
            ok(not pg.errs, f'{lang}: no error {pg.errs[:2]}')
        await b.close()
    print('FAILED: ' + '; '.join(fails) if fails else 'the packed reader passes')
    raise SystemExit(1 if fails else 0)
asyncio.run(main())
