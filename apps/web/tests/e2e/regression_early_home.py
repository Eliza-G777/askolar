# A visitor reads the home page before the scripts have arrived, and the page does not jump when they do.
# Someone signed in, another language, or another address waits: what is shown first could be the wrong page.
# Run through apps/web/tests/e2e/run_all.py.
import os, asyncio
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
HOME = "()=>{const v=document.querySelector('.view[data-view=home]');return !!v&&v.getClientRects().length>0}"
LOOK = "()=>{const g=(q,k)=>{const e=document.querySelector(q);return e?k.map(x=>getComputedStyle(e)[x]).join():''};return [g('.lhero.home',['backgroundColor','backgroundImage']),g('.hlines h1',['color','fontFamily','fontSize']),g('#heroCtas .y',['color','backgroundColor']),g('header.top',['backgroundColor'])].join(' | ')}"
bad = []
def check(ok, what):
    print('ok ' if ok else 'BAD', what)
    if not ok: bad.append(what)

async def early(b, seed, hash_=''):
    """The page with every script of the body held back, then let go."""
    cx = await b.new_context(viewport={'width': 390, 'height': 844}); go = asyncio.Event()
    await cx.add_init_script("window.__jump=0;new PerformanceObserver(l=>{for(const e of l.getEntries())if(!e.hadRecentInput)window.__jump+=e.value}).observe({type:'layout-shift',buffered:true});" + seed)
    pg = await cx.new_page()
    async def hold(r):
        if 'boot' not in r.request.url: await go.wait()
        await r.continue_()
    await pg.route('**/*.js', hold)
    await pg.goto(B + hash_, wait_until='commit'); await pg.wait_for_selector('footer.site', state='attached'); await pg.wait_for_timeout(700)
    seen = await pg.evaluate(HOME); foot = await pg.evaluate("()=>document.querySelector('footer.site').getBoundingClientRect().top")
    look = await pg.evaluate(LOOK)
    words = await pg.evaluate("()=>[...document.querySelectorAll('#heroCtas a')].map(a=>a.getAttribute('href')+a.textContent).join()")
    go.set(); await pg.wait_for_function('()=>window.STEM&&STEM.current&&!document.documentElement.hasAttribute("data-wait")'); await pg.wait_for_timeout(500)
    return cx, pg, seen, foot, words, look

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch()
        cx, pg, seen, foot, words, look = await early(b, '')
        check(seen, 'a visitor sees the home page before the scripts')
        check(words == await pg.evaluate("()=>[...document.querySelectorAll('#heroCtas a')].map(a=>a.getAttribute('href')+a.textContent).join()"), 'with the same two buttons as afterwards')
        check(await pg.evaluate(HOME) and await pg.evaluate("()=>!document.documentElement.hasAttribute('data-early')"), 'and the scripts take the page over')
        after = await pg.evaluate(LOOK); check(look == after, 'in the same colours and letters' + ('' if look == after else f': {look} THEN {after}'))
        jump = await pg.evaluate('__jump'); check(jump < .1, f'the page does not jump: {jump:.3f}, under 0.1')
        await pg.evaluate("()=>{location.hash='labs'}"); await pg.wait_for_function("()=>STEM.current.r==='labs'"); check(not await pg.evaluate(HOME), 'the home page goes away on another page'); await cx.close()
        for what, seed, h in [('another address', '', '#labs'), ('Amharic', "localStorage.setItem('dscLang','am');", ''), ('a saved sign-in', "localStorage.setItem('sb-x-auth-token','1');", ''), ('a saved demo sign-in', "localStorage.setItem('dscDemoSession','x');", '')]:
            cx, pg, seen, foot, _, _ = await early(b, seed, h)
            check(not seen and foot >= 844, f'{what}: the home page is not shown too early, and the bottom bar is out of sight'); await cx.close()
        await b.close()
    print('problems', len(bad))
    if bad: raise SystemExit(1)
asyncio.run(main())
