# The speed test page (/speedtest.html), which people open on real phones to measure Supademy from where they are.
# It must load and finish with outside servers answering or not, speak the three languages, and ask the offline helper to leave its
# own timing requests alone (otherwise a phone that already has Supademy saved would be timed on its saved copy, not on the network).
# Run through apps/web/tests/e2e/run_all.py.
import os, asyncio, pathlib, re
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
WEB = pathlib.Path(__file__).resolve().parents[2]
async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    sw = (WEB / 'sw.template.js').read_text(encoding='utf-8')
    ok(re.search(r"headers\.get\('X-Supademy-Speedtest'\)\)\s*return", sw) is not None, 'the offline helper passes a speed-test request straight to the network')
    async with async_playwright() as p:
        b = await p.chromium.launch(); ctx = await b.new_context(); pg = await ctx.new_page(); errors = []; seen = []
        pg.on('pageerror', lambda e: errors.append(str(e)))
        async def outside(route):
            seen.append((route.request.url, route.request.headers.get('x-supademy-speedtest')))
            await route.fulfill(status=200, body='')                       # an outside server answers at once
        await pg.route('https://dynamodb.*.amazonaws.com/**', outside)
        async def own(route):
            seen.append((route.request.url, route.request.headers.get('x-supademy-speedtest'))); await route.continue_()
        await pg.route('**/manifest.webmanifest*', own); await pg.route('**/assets/**', own); await pg.route('**/b/**', own)
        r = await pg.goto(B + 'speedtest.html')
        ok(r.status == 200, 'speedtest.html is served')
        ok(await pg.title() == 'Supademy speed test', 'it has its own title')
        ok(await pg.evaluate("document.documentElement.scrollWidth <= innerWidth + 1"), 'no sideways scrolling at the default width')
        for code, word in (('am', 'የሱፓዴሚ'), ('om', 'Supademy')):
            await pg.select_option('#lang', code); await pg.wait_for_timeout(150)
            t = await pg.inner_text('#t-title')
            ok(bool(t) and (code == 'om' or word in t), f'the title is shown in {code} ({t})')
        await pg.select_option('#lang', 'en')
        await pg.click('#go')
        await pg.wait_for_function("document.getElementById('line').textContent.length > 20", timeout=60000)
        line = await pg.inner_text('#line')
        ok(len(line) > 20, f'the test finishes and writes a result ({line[:70]}...)')
        text = await pg.evaluate("document.getElementById('sum').textContent")
        ok('Supademy speed test' in text and 'round trip in ms' in text, 'the copyable text names the test and the round trips')
        own_urls = [u for u, h in seen if u.startswith(B)]
        ok(len(own_urls) >= 8 and all(h == '1' for u, h in seen if u.startswith(B)), f'every request to the site itself carries the speed-test header ({len(own_urls)} requests)')
        outs = [h for u, h in seen if 'amazonaws.com' in u]
        ok(len(outs) >= 10 and all(h is None for h in outs), f'requests to outside servers do not carry it ({len(outs)} requests)')
        ok(not errors, f'no page errors {errors[:2]}')
        await b.close()
    print('FAILED: ' + ', '.join(fails) if fails else 'All speed test checks passed')
    raise SystemExit(1 if fails else 0)
asyncio.run(main())
