"""Text can be read: login, sign-up and the main pages keep enough contrast in light and dark; everyday words are translated;
and a message that has gone leaves nothing over the menu at the bottom of a phone."""
import asyncio, os
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8765/index.html').split('#')[0]
fails = []
def check(name, ok, extra=''):
    print(('ok    ' if ok else 'FAIL  ') + name + (f'  {extra}' if extra and not ok else ''))
    if not ok: fails.append(name)

# every piece of text on a plain background, with less contrast than WCAG AA asks (4.5, or 3 for large text)
FAINT = r"""()=>{const P=c=>{const m=c.match(/[\d.]+/g).map(Number);return m.length<4?[...m,1]:m},L=c=>{const f=x=>{x/=255;return x<=.03928?x/12.92:((x+.055)/1.055)**2.4};return .2126*f(c[0])+.7152*f(c[1])+.0722*f(c[2])};
const out=new Set(),w=document.createTreeWalker(document.querySelector('.view.on')||document.body,4);let n;
while(n=w.nextNode()){const t=n.nodeValue.trim(),e=n.parentElement;if(t.length<2||!e.getClientRects().length||e.closest('svg,canvas,.fig,[disabled],[aria-hidden=true]'))continue;const cs=getComputedStyle(e);if(cs.visibility==='hidden'||+cs.opacity<.5||!cs.color.startsWith('rgb'))continue;
let x=e,skip=false;const lay=[];while(x){const c=getComputedStyle(x);if(/url\(/.test(c.backgroundImage)||!c.backgroundColor.startsWith('rgb')){skip=true;break}if(c.backgroundImage!=='none'){const g=c.backgroundImage.match(/rgba?\([^)]*\)/g);if(!g||/color\(|oklab|color-mix/.test(c.backgroundImage)){skip=true;break}lay.push(g.map(P))}const k=P(c.backgroundColor);if(k[3]>0)lay.push(k);if(k[3]===1)break;x=x.parentElement}if(skip)continue;
// on a gradient the text is tried on each of its colours, and is faint only when it is faint on all of them
const on=(k,b)=>b.map((v,i)=>v*(1-k[3])+k[i]*k[3]),f=P(cs.color),z=parseFloat(cs.fontSize);let bs=[[255,255,255]];for(const k of lay.reverse())bs=Array.isArray(k[0])?bs.flatMap(b=>k.map(q=>on(q,b))).slice(0,24):bs.map(b=>on(k,b));
const r=Math.max(...bs.map(b=>{const l1=L(on(f,b)),l2=L(b);return (Math.max(l1,l2)+.05)/(Math.min(l1,l2)+.05)}));
if(r<((z>=24||(z>=18.6&&+cs.fontWeight>=700))?3:4.5)-.05)out.add(r.toFixed(2)+' '+e.tagName+'.'+e.className+' '+t.slice(0,25))}return [...out]}"""

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch()
        for theme in ('light', 'dark'):
            c = await b.new_context(viewport={'width': 1200, 'height': 850}); await c.add_init_script(f"localStorage.setItem('dscTheme','{theme}')"); g = await c.new_page()
            await g.goto(B); await g.wait_for_function('window.STEM&&STEM.state&&STEM.state.labs')
            for r, at in (('login', '.auside h2'), ('signup', '.signhead h2'), ('signup-student', '.signform'), ('books', '.bkbox .bkpick'), ('competitions', '.view.on h2, .view.on h1'), ('sponsor', '.spcard')):
                await g.evaluate('r=>{location.hash=r}', r); await g.wait_for_selector(at); await g.wait_for_timeout(400)
                bad = await g.evaluate(FAINT); check(f'{theme}: all text on #{r} can be read', not bad, str(bad[:4]))
            for who, pages in (('demo.liya', ('my/challenges', 'my/community/clubs', 'my/school/public', 'labs/grade', 'my/academy/assignments')), ('demo.tutor', ('my/tutors/profile', 'my/tutors/requests')), ('demo.almaz', ('library', 'my/school', 'my/school/site'))):
                await g.evaluate("w=>STEM.store.signIn(w,'demo1234')", who); await g.wait_for_function('w=>STEM.state.user&&STEM.state.user.username===w', arg=who); await g.wait_for_timeout(300)
                for r in pages:
                    await g.evaluate('r=>{location.hash=r}', r); await g.wait_for_timeout(700)
                    bad = await g.evaluate(FAINT); check(f'{theme}: all text on #{r} can be read', not bad, str(bad[:4]))
            await c.close()
        for lang, tag, word in (('am', 'Amharic', 'ፈልግ'), ('om', 'Afaan Oromoo', 'Barbaadi')):
            c = await b.new_context(viewport={'width': 390, 'height': 800}); await c.add_init_script(f"localStorage.setItem('dscLang','{lang}')"); g = await c.new_page()
            await g.goto(B + '#tutors/how'); await g.wait_for_function("(document.querySelector('.view.on h1,.view.on h2')||{}).innerText")
            t = await g.inner_text('.view.on'); check(f'{tag}: how tutoring works is translated', word in t and 'How tutoring works' not in t and 'Send a request' not in t, t[:200]); await c.close()
        c = await b.new_context(viewport={'width': 390, 'height': 800}); g = await c.new_page(); asked = []; g.on('request', lambda r: asked.append(r.url))
        await g.goto(B); await g.wait_for_function('window.STEM&&STEM.state&&STEM.state.labs'); check('an English visit does not download the other languages\' words', not any('site-words' in u for u in asked))
        await g.evaluate("STEM.ui.toast('A long message. '.repeat(12))"); await g.wait_for_function("document.querySelector('#toast')&&document.querySelector('#toast').textContent.length>50")
        try: await g.wait_for_function("!document.querySelector('#toast').textContent", timeout=12000); gone = True
        except Exception: gone = False
        check('a message that has gone leaves nothing over the bottom menu', gone)
        # the Supademy team's home names what waits (it used to say that nothing did), and a greeting is not the page's name in the trail
        await g.set_viewport_size({'width': 1200, 'height': 850}); await g.evaluate("STEM.store.signIn('demo.platform', 'demo1234').then(() => { location.hash = 'dashboard' })"); await g.wait_for_selector('.nexta b')
        n = await g.evaluate("STEM.store.platformStats().then(s => (+s.reports_open || 0) + (+s.tutors_waiting || 0) + (+s.school_requests || 0) + (+s.pending || 0))"); t = await g.inner_text('.nexta b')
        check('the team\'s home agrees with Administration about what waits', (t == 'Everything is checked') == (n == 0), f'{n} waiting, says: {t}')
        check('the page trail does not end in a greeting', 'Hello' not in await g.inner_text('#crumbs')); await b.close()
    print('FAILED: ' + ', '.join(fails) if fails else 'All readable checks passed'); raise SystemExit(1 if fails else 0)
asyncio.run(main())
