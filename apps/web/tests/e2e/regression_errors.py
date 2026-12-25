# Error reporting (stage 4): off by default, scrubbed when on. Run through apps/web/tests/e2e/run_all.py.
import os, json, asyncio
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch(); pg = await b.new_page(); sent = []
        async def h(r):
            sent.append(r.request.post_data); await r.fulfill(status=204)
        await pg.route('**/api/report', h)
        async def arrived(n):   # a busy machine can take longer than a pause to hand the report to this script
            for _ in range(50):
                if len(sent) >= n: return
                await pg.wait_for_timeout(100)
        await pg.goto(B); await pg.wait_for_timeout(2500)
        ok(await pg.evaluate("!!(STEM.errors && STEM.errors.set)"), 'STEM.errors exists')
        await pg.evaluate("setTimeout(() => { throw new Error('first problem') }, 0)"); await pg.wait_for_timeout(500)
        ok(len(sent) == 0, 'off: nothing is sent')
        await pg.evaluate("STEM.errors.set(true)"); await arrived(1)
        ok(len(sent) == 1, 'turning it on sends the one waiting error')
        await pg.evaluate("setTimeout(() => { throw new Error('Bad value for abebe.k@example.com phone 0911223344 id 123e4567-e89b-12d3-a456-426614174000') }, 0)"); await pg.wait_for_timeout(500)
        await pg.evaluate("setTimeout(() => { throw new Error('Bad value for abebe.k@example.com phone 0911223344 id 123e4567-e89b-12d3-a456-426614174000') }, 0)"); await pg.wait_for_timeout(500)
        ok(len(sent) == 2, 'the same error is sent only once')
        body = sent[-1] if sent else ''
        ok(all(x not in body for x in ['abebe', 'example.com', '0911223344', '123e4567']), 'the message has no email, number or id')
        ok('[email]' in body and '"kind":"error"' in body, 'the report has the kind and a scrubbed message')
        await pg.evaluate("setTimeout(() => { Promise.reject(new Error('later problem')) }, 0)"); await arrived(3)
        ok(len(sent) == 3 and '"kind":"promise"' in sent[-1], 'a rejected promise is reported')
        await pg.evaluate("STEM.errors.set(false)")
        await pg.evaluate("setTimeout(() => { throw new Error('after off') }, 0)"); await pg.wait_for_timeout(500)
        ok(len(sent) == 3, 'turned off again: nothing more is sent')
        await b.close()
    print('FAILED: ' + ', '.join(fails) if fails else 'All error reporting browser checks passed')
    raise SystemExit(1 if fails else 0)
asyncio.run(main())
