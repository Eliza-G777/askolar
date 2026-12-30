# The book reader (#read/<book>): a book read as a story. fixtures/reader-forces.pdf is a made-up physics chapter: two figures, a formula,
# an activity, and a last page that is only a photo. Demo mode; the book relay (/api/book) is played by the test.
# Run through apps/web/tests/e2e/run_all.py.
import os, asyncio, json, pathlib
from urllib.parse import urlparse, parse_qs
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
PDF = (pathlib.Path(__file__).resolve().parent / 'fixtures' / 'reader-forces.pdf').read_bytes()
PART = 524288

async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch(); errs = []; asked = []; mode = {'relay': 'on'}
        ctx = await b.new_context(viewport={'width': 1360, 'height': 860}, service_workers='block', reduced_motion='reduce'); pg = await ctx.new_page()
        pg.set_default_timeout(20000); pg.on('pageerror', lambda e: errs.append(str(e)))
        async def relay(route):
            q = parse_qs(urlparse(route.request.url).query); asked.append(q)
            if mode['relay'] == 'off': return await route.abort()
            if mode['relay'] == 'page': return await route.fulfill(status=415, content_type='application/json', body=json.dumps({'error': 'The link opens a web page, not a PDF. Use the address of the PDF file itself.'}))
            n = int(q['part'][0]); await route.fulfill(status=200, headers={'X-Book-Size': str(len(PDF)), 'Content-Type': 'application/octet-stream'}, body=PDF[n * PART:(n + 1) * PART])
        await ctx.route('**/api/book*', relay)
        await ctx.route(lambda u: not u.startswith(B) and u.startswith('http'), lambda r: r.abort())
        async def sign(name, word):
            await pg.evaluate("([n, w]) => STEM.store.signOut().catch(() => {}).then(() => STEM.store.signIn(n, w))", [name, word]); await pg.wait_for_timeout(700)
        async def books():
            await pg.evaluate("location.hash = 'home'"); await pg.wait_for_timeout(200); await pg.evaluate("location.hash = 'books'"); await pg.wait_for_selector('.bkrow')
        row = '.bkrow[data-id="et-physics-g9-student"]'

        await pg.goto(B + '#books'); await pg.wait_for_selector('.bkrow'); await pg.evaluate("localStorage.clear()"); await pg.reload(); await pg.wait_for_selector('.bkrow')
        ok(await pg.locator('.bkgo .bkown').count() == 1 and 'One topic at a time' in await pg.inner_text('.bkgo'), 'the library offers to read a PDF from this device')
        ok(await pg.locator('.bkrow[data-id="et-english-g9-student"] .bkread').count() == 1 and await pg.locator(row + ' .bkread').count() == 0, 'a book with a PDF says "Read here"; one without does not')
        ok(await pg.locator('.bklink').count() == 0, 'a visitor cannot set the PDF of a book')
        ok('Only the Supademy team' in await pg.evaluate("STEM.store.setBookPdf('et-physics-g9-student', { url: 'https://example.org/a.pdf' }, true).then(() => 'allowed', e => e.message)"), 'and the data layer refuses it')

        # the admin gives the final link
        await sign('elizabeth', 'admin123'); await books(); await pg.click(row + ' .bklink')
        await pg.fill('.bkpdf [name=url]', 'https://books.example/physics9.pdf'); await pg.click('.bkpdf button.y'); await pg.wait_for_timeout(300)
        ok('Confirm' in await pg.inner_text('.bkpdf .formmsg'), 'the admin must confirm that the book may be shown')
        await pg.check('.bkpdf [name=rights]'); await pg.click('.bkpdf button.y')
        await pg.wait_for_selector('.rdscene h2')
        ok(await pg.evaluate("location.hash") == '#read/et-physics-g9-student' and asked and asked[0]['id'] == ['et-physics-g9-student'], 'saving opens the book at once, through the relay')

        # the story
        t = await pg.evaluate("(() => { const t = STEM.reader.state().topic; return { title: t.title, n: t.parts.length, task: t.parts.filter(s => s.task).length, points: t.points.map(p => p.text) } })()")
        ok('What is a force' in t['title'] or 'Forces in daily life' in t['title'], f'it opens on the first topic ({t["title"]})')
        ok(any('A force is a push or a pull' in x for x in t['points']), f'the sentence that defines a force is a main point ({len(t["points"])})')
        ok(await pg.locator('.rdp.task').count() >= 1 and 'Your turn' in await pg.inner_text('.rdtext'), 'the activity is set apart as "Your turn"')
        ok(await pg.locator('.rdp mark').count() == len(t['points']) and await pg.locator('.rdp.met').count() == 1, 'main points wait to be reached')
        k = await pg.evaluate("STEM.reader.state().topic.parts.findIndex(s => s.refs.includes('figure 2.1'))")
        for _ in range(k): await pg.keyboard.press('ArrowRight'); await pg.wait_for_timeout(120)
        await pg.wait_for_selector('.rdpic.lit img')
        ok('Figure 2.1' in await pg.inner_text('.rdpic figcaption') and await pg.evaluate("document.querySelector('.rdpic img').naturalWidth > 200"), 'the drawing a paragraph names appears beside it')
        ok(await pg.locator('.rdthread li').count() >= 1, 'the thread of main points grows on the way')
        ok(await pg.locator('.rdref').count() >= 1, 'the name of a figure in the text can be tapped')
        await pg.click('[data-t=page]'); await pg.wait_for_selector('.rdpage canvas')
        ok(await pg.locator('.rdpage svg .dim').count() == 1 and await pg.locator('.rdpage svg .tie').count() == 1, 'the real page shows the paragraph lit and tied to its picture')
        await pg.keyboard.press('Escape'); ok(await pg.locator('.rdpage').count() == 0 and await pg.locator('.rd').count() == 1, 'Escape goes back to the story, not out of the book')
        await pg.click('[data-t=keep]'); ok(await pg.get_attribute('[data-t=keep]', 'aria-pressed') == 'true', 'a line can be kept')
        await pg.click('[data-t=explain]'); await pg.wait_for_function("(document.querySelector('.whside .in') || {}).innerText?.includes('live site')", timeout=5000)
        ok(True, 'with no AI service the reader says so and goes on')
        ok(await pg.evaluate("(() => { const p = document.querySelector('.whside').getBoundingClientRect(), t = document.querySelector('.rdscroll').getBoundingClientRect(); return p.left >= t.right - 1 })()"), 'the answer stands beside the text, not over it')
        await pg.keyboard.press('Escape'); ok(await pg.locator('.whside').count() == 0 and await pg.locator('.rd').count() == 1, 'Escape closes the helper, not the book')

        # help with one sentence, a paragraph, or the words that were chosen
        s = pg.locator('.rdp.on [data-s]').first; words = ' '.join((await s.inner_text()).split()); await s.click(position={'x': 12, 'y': 10}); await pg.wait_for_selector('.wh')
        ok(await pg.locator('.whon').count() == 1 and await pg.locator('.wh [data-m]').count() >= 6, 'a tap on a sentence lights it and offers help beside it')
        await pg.click('.wh [data-m=keep]'); ok(await pg.locator('.whkept').count() >= 1, 'a kept sentence stays underlined')
        await s.click(position={'x': 12, 'y': 10}); await pg.wait_for_selector('.wh'); ok(await pg.get_attribute('.wh [data-m=keep]', 'aria-pressed') == 'true', 'and the menu knows that it is kept')
        await pg.evaluate("window.askedAI = []; STEM.store.ai = b => { askedAI.push(b); return Promise.resolve({ reply: 'A **push** or a pull.' }) }; 0")
        await pg.click('.wh [data-m=explain]'); await pg.wait_for_selector('.whside strong, .whside b + div b')
        a = await pg.evaluate("askedAI[0]"); ok(a['mode'] == 'read' and words[:40] in a.get('question', '') and len(a['text']) >= len(words), 'the question carries the sentence and the paragraph around it')
        ok(words[:40] in ' '.join((await pg.inner_text('.whq')).split()), 'the panel shows which words it is about')
        await pg.fill('.whside input', 'Why does it matter?'); await pg.keyboard.press('Enter'); await pg.wait_for_function("document.querySelectorAll('.whturn').length === 2 && askedAI.length === 2")
        ok('Why does it matter?' in (await pg.evaluate("askedAI[1].question")), 'another question can follow in the same panel')
        await pg.keyboard.press('Escape')
        await pg.evaluate("(() => { const n = document.querySelector('.rdp.on [data-s]').firstChild, r = document.createRange(), s = getSelection(); r.setStart(n, 0); r.setEnd(n, Math.min(n.length, 9)); s.removeAllRanges(); s.addRange(r) })()"); await pg.wait_for_selector('.wh')
        await pg.click('.wh [data-m=am]'); await pg.wait_for_function("askedAI.length === 3")
        a = await pg.evaluate("askedAI[2]"); ok(a['task'] == 'translate' and a['to'] == 'am' and 0 < len(a['text']) <= 9, f'only the chosen words are translated ({a["text"]!r})')
        await pg.evaluate("getSelection().removeAllRanges()"); await pg.keyboard.press('Escape'); await pg.keyboard.press('Escape') if await pg.locator('.whside').count() else None

        # telling it back, and the next topic
        gap = pg.locator('.rdgap').first
        if await gap.count():
            await gap.click(); ok('open' in await gap.get_attribute('class'), 'a hidden word opens when tapped')
        else: ok(False, 'the end of the topic hides key words')
        ok('Friction' in await pg.inner_text('.rdnext'), 'the next topic is announced')
        await pg.click('.rdnext'); await pg.wait_for_function("document.querySelector('.rdhead h2').textContent.includes('Friction')")
        ok(await pg.locator('.rdprev').count() == 1, 'and there is a way back')
        k = await pg.evaluate("STEM.reader.state().topic.parts.findIndex(s => s.refs.includes('figure 2.2'))")
        for _ in range(k): await pg.keyboard.press('ArrowRight'); await pg.wait_for_timeout(120)
        await pg.wait_for_function("document.querySelector('.rdpic figcaption').textContent.includes('Figure 2.2')")
        ok(True, '"Fig. 2.2" in the text brings the stored picture')
        await pg.click('.rdnext'); await pg.wait_for_function("document.querySelector('.rdhead h2').textContent.includes('Calculating')")
        await pg.wait_for_function("[...document.querySelectorAll('.rdp img.print')].some(i => i.naturalWidth > 50)")
        ok(True, 'the formula is shown as it is printed')
        n = await pg.evaluate("STEM.reader.state().topic.parts.filter(s => s.print && s.p === 4).length")
        if not n:
            await pg.click('.rdnext'); await pg.wait_for_function("STEM.reader.state().topic.p === 4"); n = await pg.evaluate("STEM.reader.state().topic.parts.filter(s => s.print).length")
        ok(n >= 2, f'a photographed page is cut into its paragraphs ({n})')

        # contents, letters, leaving and coming back
        await pg.click('.toc'); await pg.wait_for_selector('.rdlist')
        ok('Lines you kept' in await pg.inner_text('.rdsheet') and 'Friction' in await pg.inner_text('.rdsheet'), 'contents lists the kept line and the topics')
        await pg.locator('.rdlist button', has_text='2.2 Friction').first.click(); await pg.wait_for_function("document.querySelector('.rdhead h2').textContent.includes('Friction')")
        await pg.keyboard.press('ArrowRight'); await pg.wait_for_timeout(200)
        before = await pg.evaluate("STEM.reader.state().topic.at"); await pg.click('.rdtop .x'); await pg.wait_for_selector('.bkon')
        ok(await pg.locator('.rd').count() == 0 and await pg.evaluate("[...document.body.children].every(x => !x.inert)"), 'closing the book gives the page back')
        ok('Physics, Grade 9' in await pg.inner_text('.bkgo'), 'the library offers to go on reading')
        await pg.click('.bkon'); await pg.wait_for_selector('.rdscene h2')
        ok('Friction' in await pg.inner_text('.rdhead h2') and await pg.evaluate("STEM.reader.state().topic.at") == before, 'the book opens again at the same paragraph')

        # with no network, what was read still opens
        await pg.click('.rdtop .x'); await pg.wait_for_selector('.bkon'); mode['relay'] = 'off'; await pg.click('.bkon'); await pg.wait_for_selector('.rdscene h2')
        ok(True, 'a book already read opens with no network')
        mode['relay'] = 'on'

        # a phone, day and night
        await pg.set_viewport_size({'width': 380, 'height': 780}); await pg.wait_for_timeout(300)
        ok(await pg.evaluate("(() => { const s = document.querySelector('.rdscroll'); return s.scrollWidth <= s.clientWidth + 1 && document.querySelector('.rdbar').scrollWidth <= innerWidth })()"), 'nothing runs off a narrow phone')
        def lum(c):
            f = lambda v: v / 12.92 if v <= .03928 else ((v + .055) / 1.055) ** 2.4
            return .2126 * f(c[0] / 255) + .7152 * f(c[1] / 255) + .0722 * f(c[2] / 255)
        await pg.click('.look')
        for tint in ('day', 'night'):
            await pg.click(f'[data-c={tint}]'); await pg.wait_for_timeout(500)
            for sel in ('.rdp:not(.on):not(.task) p', '.rdhead p', '.rdbar button span', '.rdnext span'):
                rgb = await pg.evaluate("""s => { const el = document.querySelector(s), c = document.createElement('canvas').getContext('2d', { willReadFrequently: true }); c.canvas.width = c.canvas.height = 1;
                  const px = v => { c.clearRect(0, 0, 1, 1); c.fillStyle = v; c.fillRect(0, 0, 1, 1); return [...c.getImageData(0, 0, 1, 1).data]; }; let b = el, bg; while (b && (bg = px(getComputedStyle(b).backgroundColor))[3] < 250) b = b.parentElement; return [px(getComputedStyle(el).color), bg]; }""", sel)
                hi, lo = sorted([lum(rgb[0]), lum(rgb[1])], reverse=True); r = (hi + .05) / (lo + .05); ok(r >= 4.5, f'{tint}: {sel} is easy to read ({r:.1f})')
        await pg.keyboard.press('Escape'); await pg.click('.rdtop .x'); await pg.wait_for_selector('.bkgo')

        # trouble is said in plain words; a file from this device works too
        await pg.evaluate("STEM.store.setBookPdf('et-physics-g9-student', { url: 'https://books.example/a-page' }, true)"); mode['relay'] = 'page'
        await pg.evaluate("location.hash = 'read/et-physics-g9-student'"); await pg.wait_for_selector('.rdmid h2')
        ok('not a PDF' in await pg.inner_text('.rdmid') and await pg.locator('.rdmid .own').count() == 1, 'a wrong link says what is wrong and offers another way')
        said = await pg.evaluate("['Failed to fetch', 'Load failed'].map(m => STEM.ui.err(new TypeError(m)))"); ok(all('internet' in m for m in said), 'a lost connection is said in plain words')
        async with pg.expect_file_chooser() as fc: await pg.click('.rdmid .own')
        await (await fc.value).set_files(files=[{'name': 'My forces.pdf', 'mimeType': 'application/pdf', 'buffer': PDF}])
        await pg.wait_for_selector('.rdscene h2')
        ok(await pg.evaluate("location.hash") == '#read/device' and 'My forces' in await pg.inner_text('.rdname'), 'a PDF from this device opens in the same reader')
        await pg.evaluate("history.back()"); await pg.wait_for_timeout(600); ok(await pg.evaluate("!document.querySelector('.rd') || STEM.reader.state().id0 !== 'device'"), 'the back button leaves the book')
        # an uploaded book on the live site: in parts through the relay, and whole from storage only when the relay is down
        await pg.evaluate("() => { const l = STEM.store.listBooks; STEM.store.listBooks = async () => (await l()).map(b => b.id === 'et-physics-g10-student' ? { ...b, file_path: 'u1/a.pdf', status: 'approved' } : b); STEM.store.mode = 'live'; STEM.store.bookFileUrl = async () => { window.whole = (window.whole || 0) + 1; return URL.createObjectURL(await new Promise((res, rej) => { const r = indexedDB.open('askolarReader', 1); r.onsuccess = () => { const q = r.result.transaction('files').objectStore('files').get('device'); q.onsuccess = () => { r.result.close(); res(q.result); }; }; r.onerror = rej; })); }; }")
        mode['relay'] = 'on'; asked.clear(); await pg.evaluate("location.hash = 'read/et-physics-g10-student'"); await pg.wait_for_selector('.rdscene h2')
        ok(asked and asked[0]['id'] == ['et-physics-g10-student'] and await pg.evaluate("!window.whole && !!STEM.reader.state().parts"), 'an uploaded book comes in parts, and can be saved for reading without internet')
        await pg.evaluate("caches.keys().then(l => Promise.all(l.filter(k => k.includes('et-physics-g10')).map(k => caches.delete(k))))"); mode['relay'] = 'page'
        await pg.evaluate("location.hash = 'books'"); await pg.wait_for_selector('.bkgo'); await pg.evaluate("location.hash = 'read/et-physics-g10-student'"); await pg.wait_for_selector('.rdscene h2')
        ok(await pg.evaluate("window.whole") == 1, 'if the relay is down, it still opens from storage'); await pg.evaluate("STEM.store.mode = 'demo'; location.hash = 'books'"); await pg.wait_for_selector('.bkgo')
        await pg.evaluate("location.hash = 'read/no-such-book'"); await pg.wait_for_function("document.querySelector('#dyn').innerText.includes('Book not found')"); ok(True, 'an unknown book says so')

        # Amharic: the reader's own words change, the book's do not
        await pg.evaluate("STEM.i18n.set('am')"); await pg.wait_for_timeout(900); await pg.evaluate("location.hash = 'read/device'"); await pg.wait_for_selector('.rdscene h2'); await pg.wait_for_timeout(300)
        ok(await pg.evaluate("[...document.querySelectorAll('.rdbar button span')].every(x => /[\\u1200-\\u137f]/.test(x.textContent))") and 'force' in (await pg.inner_text('.rdtext')).lower(), 'in Amharic the tools are in Amharic and the book stays as it is')
        ok(not errs, 'no script errors ' + str(errs[:3]))
        await b.close()
    print('FAILED: ' + ', '.join(fails) if fails else 'All book reader checks passed')
    raise SystemExit(1 if fails else 0)
asyncio.run(main())
