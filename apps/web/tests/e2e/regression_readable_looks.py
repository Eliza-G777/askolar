"""Every look can be read on two pages, by day and at night; cards and fields have an edge that can be seen."""
import asyncio
from playwright.async_api import async_playwright
from readable import LOOK, check, end, go, start
EDGE = r"""()=>{const s=getComputedStyle(document.documentElement),cv=document.createElement('canvas').getContext('2d'),probe=document.body.appendChild(document.createElement('i'));
const c=n=>{probe.style.color='var(--'+n+')';cv.fillStyle=getComputedStyle(probe).color;cv.fillRect(0,0,1,1);return [...cv.getImageData(0,0,1,1).data]},L=n=>{const f=v=>(v/=255)<=.03928?v/12.92:((v+.055)/1.055)**2.4,a=c(n);return .2126*f(a[0])+.7152*f(a[1])+.0722*f(a[2])};
const k=(a,b)=>{const x=L(a),y=L(b);return (Math.max(x,y)+.05)/(Math.min(x,y)+.05)},out=[];
for(const [a,b,w] of [['line','card',1.97],['field','card',2.97],['field','bg',2.97],['mut','bg',4.9],['mut','card',4.9],['ink','bg',7],['ok','card',4.5],['warn','card',4.5],['bad','card',4.5],['brand','card',4.5]])if(k(a,b)<w)out.push(a+' on '+b+' '+k(a,b).toFixed(2));
if(document.documentElement.dataset.skin!=='contrast'&&k('bg','card')<1.1)out.push('page and card '+k('bg','card').toFixed(2));probe.remove();return out}"""
async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch()
        async def one(who, route, width):
            g = await start(b, who, width); await go(g, route)
            for k in await g.evaluate('Object.keys(STEM.SKINS)'):
                await g.evaluate('k=>STEM.look.set({skin:k})', k)
                for t in ('light', 'dark'):
                    await g.evaluate('t=>STEM.theme.set(t)', t); await g.wait_for_timeout(80); d = await g.evaluate(LOOK); name = f'{k}, {"day" if t == "light" else "night"}'
                    check(f'{name}: #{route} can be read', d['low'][:5])
                    if who: check(f'{name}: the edges can be seen', await g.evaluate(EDGE))
            check(f'#{route}: no page errors', g.errs[:3]); await g.context.close()
        for x in await asyncio.gather(one('demo.liya', 'dashboard', 1280), one(None, 'tutors', 1280), return_exceptions=True):
            if x: check('the pages open', str(x)[:300])
        await b.close()
asyncio.run(main()); end()
