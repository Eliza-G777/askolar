import asyncio, os
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8080/'); OUT = os.environ.get('SHOTS', 'D:/supademy-11/work/pics/arena/eye'); bad = []
PAGES = ['arena', 'games', 'games/reach', 'games/balance', 'games/estimate', 'games/graphs', 'games/prints', 'games/grid', 'games/class', 'games/cups', 'rank', 'build']
async def main():
    os.makedirs(OUT, exist_ok=True)
    async with async_playwright() as p:
        b = await p.chromium.launch()
        for lang in ['en', 'am', 'om', 'sw']:
            c = await b.new_context(viewport={'width': 360, 'height': 740}); await c.add_init_script(f"try{{localStorage.setItem('dscLang','{lang}');localStorage.setItem('dscTheme','dark')}}catch(e){{}}")
            g = await c.new_page(); errs = []; g.on('pageerror', lambda e: errs.append(str(e)[:200]))
            await g.goto(B); await g.wait_for_function('()=>window.STEM&&STEM.current', timeout=40000)
            await g.evaluate("() => STEM.store.signIn('abebe', 'student123')"); await g.reload(); await g.wait_for_function('()=>window.STEM&&STEM.current&&STEM.state.user', timeout=40000)
            for r in PAGES:
                await g.evaluate("r => { STEM.at.hash = 'x'; }", r); await g.evaluate("r => { STEM.at.hash = r; }", r); await g.wait_for_timeout(1500)
                m = await g.evaluate("""() => { const o = document.documentElement.scrollWidth - innerWidth; const small = [...document.querySelectorAll('main *, #dyn *')].filter(e => e.children.length === 0 && e.textContent.trim() && getComputedStyle(e).fontSize && parseFloat(getComputedStyle(e).fontSize) < 13 && e.offsetParent).slice(0, 3).map(e => e.textContent.trim().slice(0, 30) + ' ' + getComputedStyle(e).fontSize); return { o, small }; }""")
                if m['o'] > 0 or m['small']: bad.append((lang, r, m))
                await g.screenshot(path=f"{OUT}/{lang}-{r.replace('/', '_')}.png")
            if errs: bad.append((lang, 'errors', errs))
            await c.close()
        await b.close()
    print('PROBLEMS', bad); print('EYE DONE' if not bad else 'EYE FOUND')
    if bad: raise SystemExit(1)
asyncio.run(main())
