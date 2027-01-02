"""What everybody must be able to read, measured on a real page. Used by regression_readable_people.py, _places.py and _looks.py.
   words: 4.5 to 1 against what is behind them (3 to 1 for large letters), faded words counted as they look; letters: 13 px or more; page: no wider than the screen."""
import asyncio, os
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8765/index.html').split('#')[0]
LOOK = r"""()=>{const cv=document.createElement('canvas').getContext('2d',{willReadFrequently:true}),memo={};
const rgb=c=>memo[c]||(cv.clearRect(0,0,1,1),cv.fillStyle=c,cv.fillRect(0,0,1,1),memo[c]=(d=>[d[0],d[1],d[2],d[3]/255])([...cv.getImageData(0,0,1,1).data]));
const lum=c=>{const f=v=>(v/=255)<=.03928?v/12.92:((v+.055)/1.055)**2.4;return .2126*f(c[0])+.7152*f(c[1])+.0722*f(c[2])},over=(a,b)=>[0,1,2].map(i=>a[i]*a[3]+b[i]*(1-a[3])).concat(1),low=new Set(),tiny=new Set();
document.querySelectorAll('body *').forEach(e=>{const w=[...e.childNodes].filter(n=>n.nodeType===3).map(n=>n.textContent.trim()).join('');if(w.length<1||e.closest('canvas,svg,iframe,[aria-hidden=true],[disabled],.sim .stage,.sr,option,.certificate'))return;
const r=e.getBoundingClientRect(),s=getComputedStyle(e);if(r.width<4||r.height<4||s.visibility==='hidden'||s.clipPath==='inset(50%)')return;
const name=e.tagName.toLowerCase()+'.'+String(e.className).split(' ').slice(0,2).join('.')+' in '+String((e.parentElement||{}).className||'').split(' ').slice(0,2).join('.')+' "'+w.slice(0,22)+'"',px=parseFloat(s.fontSize);
if(px>1&&px<12.99)tiny.add(px.toFixed(1)+' '+name);if(w.length<2)return;
let L=[],x=e,op=1;while(x){const c=getComputedStyle(x);op*=+c.opacity;if(/url\(/.test(c.backgroundImage))return;const g=(c.backgroundImage.match(/(rgba?|oklab|color)\([^()]*\)/g)||[]).map(rgb).filter(q=>q[3]>.9);if(g.length){L.push(g[0]);break}const b=rgb(c.backgroundColor);if(b[3]>0)L.push(b);if(b[3]>.98)break;x=x.parentElement}
if(op<.15)return;let b=[255,255,255,1];L.reverse().forEach(q=>b=over(q,b));const fc=rgb(s.color),f=over([fc[0],fc[1],fc[2],fc[3]*op],b),p=lum(f),q=lum(b),k=(Math.max(p,q)+.05)/(Math.min(p,q)+.05),big=px>=24||(px>=18.6&&+s.fontWeight>=700);
if(k<(big?3:4.5)-.04)low.add(k.toFixed(1)+' '+name)});
const wide=document.documentElement.scrollWidth-innerWidth;let who='';if(wide>1)document.querySelectorAll('.view.on *').forEach(e=>{const r=e.getBoundingClientRect();if(!who&&r.width&&r.right>innerWidth+1&&!e.closest('.scroll,[style*=overflow]'))who=e.tagName+'.'+e.className});
return {low:[...low].sort(),tiny:[...tiny].sort(),wide:wide>1?wide+' px too wide: '+who:''}}"""
fails = []
def check(name, bad):
    print(('FAIL  ' if bad else 'ok    ') + name + (f'  {bad}' if bad else ''))
    if bad: fails.append(name)
async def start(b, who, width, **kw):
    c = await b.new_context(viewport={'width': width, 'height': 880 if width > 500 else 780}, service_workers='block', reduced_motion='reduce', **kw); g = await c.new_page(); g.errs = []
    g.on('pageerror', lambda e: g.errs.append(str(e)[:160])); await g.goto(B); await g.wait_for_function('window.STEM&&STEM.store&&STEM.current&&STEM.state.labs', timeout=30000)
    if who: await g.evaluate("w=>STEM.store.signIn(w,'demo1234')", who); await g.wait_for_function('w=>STEM.state.user&&STEM.state.user.username===w', arg=who, timeout=20000)
    return g
async def go(g, r):
    """opens a page and waits until it stops changing"""
    await g.evaluate('r=>{location.hash=r}', r)
    try: await g.wait_for_function("()=>{const t=document.body.innerText.length+'/'+document.querySelectorAll('.view.on .skel').length,w=window;if(w.__rt===t&&/\\/0$/.test(t))w.__rn=(w.__rn||0)+1;else{w.__rt=t;w.__rn=0}return w.__rn>3}", polling=70, timeout=6000)
    except Exception: pass
async def pages(people):
    """people: [(who, label, [pages])], each on a phone of 360 px and on a computer, by day and at night"""
    async with async_playwright() as p:
        b = await p.chromium.launch(); S = asyncio.Semaphore(3)
        async def one(who, label, routes, width):
            async with S:
                g = await start(b, who, width); at = f'{label}, {width} px'
                for r in routes:
                    await g.evaluate("STEM.theme.set('light')"); await go(g, r); d = await g.evaluate(LOOK)
                    await g.evaluate("STEM.theme.set('dark')"); await g.wait_for_timeout(60); n = await g.evaluate(LOOK)
                    check(f'{at}: #{r} can be read by day', d['low'][:5]); check(f'{at}: #{r} can be read at night', n['low'][:5]); check(f'{at}: #{r} has no letters under 13 px', d['tiny'][:5]); check(f'{at}: #{r} fits the screen', d['wide'])
                check(f'{at}: no page errors', g.errs[:3]); await g.context.close()
        for x in await asyncio.gather(*(one(w, l, r, px) for w, l, r in people for px in (1280, 360)), return_exceptions=True):
            if x: check('the pages open', str(x)[:300])
        await b.close()
def end(): print('FAILED: ' + ', '.join(fails) if fails else 'Everything can be read'); raise SystemExit(1 if fails else 0)
