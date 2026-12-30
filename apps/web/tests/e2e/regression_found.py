"""What search engines and chat apps read: the home page's tags, robots.txt, sitemap.xml, and the pages that must stay out of a search.
The tags are put in by the build, so those checks look at the built site (apps/web/dist) if it is there; the titles are checked in the browser."""
import asyncio, json, os, pathlib, re, struct, sys, xml.etree.ElementTree as ET
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8080/')
WEB = pathlib.Path(__file__).resolve().parents[2]; DIST = WEB / 'dist'
fails = []
def check(ok, what):
    print(('ok    ' if ok else 'FAIL  ') + what)
    if not ok: fails.append(what)

def built():
    html = (DIST / 'index.html').read_text(encoding='utf-8'); head = html.split('</head>')[0]
    title = re.findall(r'<title>([^<]*)</title>', head); desc = re.findall(r'<meta name="description" content="([^"]*)"', head)
    check(len(title) == 1 and 20 < len(title[0]) < 60, f'one title, under 60 characters: {title}')
    check(len(desc) == 1 and 50 < len(desc[0]) < 160, 'one description, under 160 characters')
    canon = re.findall(r'<link rel="canonical" href="([^"]*)"', head); check(canon == ['https://supademy.com/'], f'the main address is named once: {canon}')
    tag = lambda k: (re.search(rf'<meta (?:property|name)="{k}" content="([^"]*)"', head) or [None, ''])[1]
    check(tag('og:title') == title[0] and tag('og:description') == desc[0] and tag('og:url') == canon[0] and tag('twitter:card') == 'summary_large_image', 'a shared link has the same title and words')
    pic = tag('og:image'); f = DIST / pic.replace('https://supademy.com/', ''); check(pic == tag('twitter:image') and f.is_file() and struct.unpack('>II', f.read_bytes()[16:24]) == (1200, 630), 'its picture is there, 1200 by 630')
    data = json.loads(re.search(r'<script type="application/ld\+json">(.*?)</script>', head, re.S)[1]); kinds = [x['@type'] for x in data['@graph']]
    check(kinds == ['Organization', 'WebSite'] and not re.search(r'rating|review|address|award', json.dumps(data), re.I), f'the facts for search engines say only what is true: {kinds}')
    check('noindex' not in head, 'the home page may be listed')
    robots = (DIST / 'robots.txt').read_text(encoding='utf-8')
    check('Sitemap: https://supademy.com/sitemap.xml' in robots and 'Allow: /api/config' in robots and 'Disallow: /\n' not in robots, 'robots.txt lets the site be read and names the sitemap')
    urls = [x.text for x in ET.parse(DIST / 'sitemap.xml').iter('{http://www.sitemaps.org/schemas/sitemap/0.9}loc')]
    check(len(urls) == len(set(urls)) > 0 and all(u.startswith('https://supademy.com/') and '#' not in u and (DIST / u[21:].lstrip('/') / 'index.html').is_file() for u in urls), f'every address in the sitemap is a real page: {len(urls)}')
    for p in [DIST / '404.html', DIST / 'speedtest.html', *sorted((DIST / 'share').glob('*.html'))]:
        check('content="noindex"' in p.read_text(encoding='utf-8'), f'{p.name} is kept out of a search')

async def main():
    if (DIST / 'index.html').is_file(): built()
    else: print('skip  the site is not built: node tools/build-web.mjs')
    async with async_playwright() as p:
        b = await p.chromium.launch(); pg = await b.new_page(viewport={'width': 390, 'height': 800}); errs = []; pg.on('pageerror', lambda e: errs.append(str(e)))
        r = await pg.goto(B); own = re.search(r'<title>([^<]*)</title>', await r.text())[1]
        await pg.wait_for_function('()=>window.STEM&&STEM.current')
        check(await pg.title() == own, f'the scripts leave the home page its own title: {own}')
        await pg.goto(B + '#labs'); await pg.wait_for_function("()=>document.title.includes(' · ')"); check((await pg.title()).endswith(' · Supademy'), 'another page is named after itself')
        await pg.goto(B + '#home'); await pg.wait_for_function('t=>document.title===t', arg=own); check(True, 'and back on the home page the title is back')
        await pg.goto(B + '#login'); await pg.fill('form.login [name=u]', 'demo.liya'); await pg.fill('form.login [name=p]', 'demo1234'); await pg.press('form.login [name=p]', 'Enter')
        await pg.wait_for_function('()=>STEM.state.user'); await pg.goto(B + '#home'); await pg.wait_for_function("()=>document.title==='Supademy'"); check(True, 'a signed-in person\'s home is just called Supademy')
        # the 404 page at a school's address (a school that is not open yet) still leads to the school
        await pg.route('**/tana-demo', lambda r: r.fulfill(status=404, content_type='text/html', body=(WEB / '404.html').read_text(encoding='utf-8')))
        await pg.goto(B + 'tana-demo'); check(await pg.locator('#sch a').get_attribute('href') == '/#s/tana-demo' and await pg.locator('#sch').is_visible(), 'the 404 page offers to look for the school')
        await pg.goto(B + '404.html'); check(not await pg.locator('#sch').is_visible(), 'and offers it nowhere else')
        await b.close(); print('PAGEERR ' + '; '.join(errs) if errs else 'no page errors')
    print('FAILED: %d' % len(fails) if fails else 'all checks passed'); sys.exit(1 if fails else 0)
asyncio.run(main())
