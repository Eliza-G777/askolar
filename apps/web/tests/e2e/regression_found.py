"""What search engines and chat apps read: the home page's tags, robots.txt, sitemap.xml, and the pages that must stay out of a search.
The tags are put in by the build, so those checks look at the built site (apps/web/dist) if it is there; the titles are checked in the browser."""
import asyncio, html, json, os, pathlib, re, struct, sys, xml.etree.ElementTree as ET
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8080/')
WEB = pathlib.Path(__file__).resolve().parents[2]; DIST = WEB / 'dist'
fails = []
def check(ok, what):
    print(('ok    ' if ok else 'FAIL  ') + what)
    if not ok: fails.append(what)

def built():
    head = (DIST / 'index.html').read_text(encoding='utf-8').split('</head>')[0]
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
    for at in ('index.html', 'labs/index.html'):   # Google shows a square icon of 48 pixels or more, and looks for /favicon.ico too
        icons = re.findall(r'<link rel="icon" href="([^"]+)"', (DIST / at).read_text(encoding='utf-8')); sizes = [struct.unpack('>II', (DIST / i.lstrip('/')).read_bytes()[16:24]) for i in icons if i.endswith('.png')]
        check(icons[0] == '/favicon.ico' and (DIST / 'favicon.ico').is_file() and all((DIST / i.lstrip('/')).is_file() for i in icons) and sizes and all(w == h and w % 48 == 0 for w, h in sizes), f'{at} has an icon a search can show: {sizes}')
    logo = DIST / data['@graph'][0]['logo'].replace('https://supademy.com/', ''); check(logo.is_file(), 'the logo in the facts is there')
    robots = (DIST / 'robots.txt').read_text(encoding='utf-8')
    check('Sitemap: https://supademy.com/sitemap.xml\n' in robots and 'Sitemap: https://supademy.com/sitemap-live.xml\n' in robots and 'Allow: /api/config' in robots and 'Disallow: /\n' not in robots, 'robots.txt lets the site be read and names the sitemap')
    check(re.fullmatch(r'[0-9a-f]{32}\n', (DIST / 'indexnow.txt').read_text(encoding='utf-8')) is not None, 'indexnow.txt holds the key Bing reads back')
    urls = [x.text for x in ET.parse(DIST / 'sitemap.xml').iter('{http://www.sitemaps.org/schemas/sitemap/0.9}loc')]
    check(len(urls) == len(set(urls)) > 0 and all(u.startswith('https://supademy.com/') and '#' not in u and (DIST / u[21:].lstrip('/') / 'index.html').is_file() for u in urls), f'every address in the sitemap is a real page: {len(urls)}')
    for p in [DIST / '404.html', DIST / 'speedtest.html', *sorted((DIST / 'share').glob('*.html'))]:
        check('content="noindex"' in p.read_text(encoding='utf-8'), f'{p.name} is kept out of a search')

def pages():
    """Every page with an address of its own: finished in the file, one of a kind, and linked to real places."""
    seen = {'title': {}, 'desc': {}, 'h1': {}}; bad = []; routes = set(); words = {}
    app = (DIST / 'app.html').read_text(encoding='utf-8'); files = [f for f in DIST.rglob('index.html') if f.parent != DIST]; root = 'https://supademy.com'
    for f in files:
        at = '/' + f.parent.relative_to(DIST).as_posix() + '/'; t = f.read_text(encoding='utf-8'); head, all_ = t.split('</head>')
        body = all_.split('<div class="pgwords"')[1].split('</section>')[0]   # its own words, in the site's own page
        one = lambda pat, s: (re.findall(pat, s, re.S) or [''])
        title, desc, h1, canon = one(r'<title>(.*?)</title>', head), one(r'name="description" content="([^"]*)"', head), one(r'<h1[^>]*>(.*?)</h1>', body), one(r'rel="canonical" href="([^"]*)"', head)
        if len(title) != 1 or not 20 < len(html.unescape(title[0])) < 60: bad.append(at + ' title')
        if len(desc) != 1 or not 90 < len(html.unescape(desc[0])) < 160: bad.append(f'{at} description {len(html.unescape(desc[0]))}')
        if len(h1) != 1: bad.append(f'{at} has {len(h1)} h1')
        if canon != [root + at]: bad.append(at + ' canonical')
        if len(re.findall(r'<h2', body)) < 1: bad.append(at + ' has no h2')
        # it is the app's own page, and the home page's words wait where a search engine does not read them
        if t.split('<body>')[1].split('<main>')[0] != app.split('<body>')[1].split('<main>')[0] or t.split('</main>')[1] != app.split('</main>')[1]: bad.append(at + ' is not the site itself')
        shown = re.sub(r'<template>.*?</template>', '', all_, flags=re.S)
        if '<template>' not in all_ or 'data-view="home"' in shown or len(re.findall('<h1', shown)) != 1: bad.append(at + ' says what the home page says')
        if 'data-page="' not in t or 'data-page=""' in t or 'noindex' in head: bad.append(at + ' does not say which page it is')
        for k, v in (('title', title[0]), ('desc', desc[0]), ('h1', h1[0])):
            if v in seen[k]: bad.append(f'{at} has the {k} of {seen[k][v]}')
            seen[k][v] = at
        main_ = re.sub(r'<[^>]+>', ' ', body); words[at] = len(main_.split())
        for src in re.findall(r'(?:src|srcset)="(/[^"]+)"', t):
            if not (DIST / src.lstrip('/')).is_file(): bad.append(f'{at} is missing {src}')
        if re.search(r'<img(?![^>]*\balt=)', body): bad.append(at + ' has a picture without words')
        for to in re.findall(r'href="([^"]+)"', body):
            if to.startswith('/app/'): routes.add(to[5:])
            elif not (DIST / to.lstrip('/') / 'index.html').is_file(): bad.append(f'{at} links to {to}')
        json.loads(one(r'ld\+json">(.*?)</script>', head)[0])
    check(len(files) >= 49 and not bad, f'{len(files)} pages: one title, description, h1 and main address each, all different, each the site itself, every link and picture there {bad[:6]}')
    named = [at for at in words if '/books/ethiopia/' not in at and re.search('ethiop', ' '.join(re.findall(r'<title>.*?</title>|<meta name="description"[^>]*>|<h1.*?</h1>|<footer.*?</footer>', (DIST / at.lstrip('/') / 'index.html').read_text(encoding='utf-8'), re.S)), re.I)]
    home = (DIST / 'index.html').read_text(encoding='utf-8'); home = ' '.join(re.findall(r'<title>.*?</title>|<meta name="description"[^>]*>', home))
    check(not named and home and not re.search('ethiop|stem labs', home, re.I), f'no page is said to be for one country, except that country\'s own {named}')
    thin = {k: v for k, v in words.items() if v < 140}; check(not thin, f'none is thin: the shortest has {min(words.values())} words {thin}')   # its own words only: the descriptions of other labs are not repeated
    urls = {x.text for x in ET.parse(DIST / 'sitemap.xml').iter('{http://www.sitemaps.org/schemas/sitemap/0.9}loc')}
    check(urls == {root + '/'} | {root + a for a in words}, 'the sitemap holds exactly these pages and the home page')
    front = (DIST / 'index.html').read_text(encoding='utf-8'); linked = set(re.findall(r'href="(/[a-z/-]+/)"', front))
    check('/labs/' in linked and all((DIST / a.lstrip('/') / 'index.html').is_file() for a in linked), f'the home page links to {len(linked)} of them')
    return routes

async def main():
    routes = pages() if (DIST / 'index.html').is_file() else set()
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
        # the buttons of the public pages open pages of the app
        lost = await pg.evaluate("rs => rs.filter(r => r !== 'home' && !STEM.pages.some(p => { try { return p.match(r) } catch (e) { return false } }))", sorted(routes)) if await pg.goto(B) and await pg.wait_for_function('()=>window.STEM&&STEM.current') else []
        check(not lost, f'their {len(routes)} links into the app all open a page {lost}')
        await b.close(); print('PAGEERR ' + '; '.join(errs) if errs else 'no page errors')
    print('FAILED: %d' % len(fails) if fails else 'all checks passed'); sys.exit(1 if fails else 0)
asyncio.run(main())
