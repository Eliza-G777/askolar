"""Makes the share pages and share pictures for the six front doors (Supademy 3.2).
    python3 tools/make_share.py            writes apps/web/share/<product>.html (small pages that carry the share picture and open the door)
    python3 tools/make_share.py --png      also draws apps/web/assets/share/<product>.png (1200x630) with Playwright (pip install playwright; playwright install chromium)
Set SUPADEMY_SITE to the site's address if it is not https://supademy.com (it goes into og:image and og:url).
A chat app or social site reads the og: tags of /share/<product>.html; people who open the page are sent on to the door.
The single-page app cannot give each address its own tags, so this is the way each product gets its own picture."""
import html, os, pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
WEB = ROOT / 'apps' / 'web'          # the website: the folder Netlify publishes
ABOUT = (ROOT / 'netlify' / 'lib' / 'site.mjs').read_text(encoding='utf-8')   # the site's name and address are kept there
BRAND, ADDRESS = (re.search(rf"export const {k} = '([^']+)'", ABOUT).group(1) for k in ('BRAND', 'SITE'))
SITE = os.environ.get('SUPADEMY_SITE', ADDRESS).rstrip('/')
# id, route, name, colour, headline, line
DOORS = [
    ('studio', 'labs', 'Labs', '#101a3a', 'Do the experiment, not just read about it.', 'Real labs in your browser, free. Works offline once installed.'),
    ('academy', 'learn', 'Learn', '#4338ca', 'Your lessons, assignments and marks in one place.', 'Join your class with a code. Exams and certificates.'),
    ('tutors', 'tutors', 'Tutors', '#059669', 'A checked tutor, online or at home.', 'Tutors checked by the Supademy team. Parents see and agree to everything.'),
    ('challenges', 'competitions', 'Compete', '#e11d48', 'Compete. Learn. Represent your school.', 'Quizzes and hackathons in every subject. Alone, in a team, or for your school.'),
    ('school', 'schools', 'Schools', '#7c3aed', 'Every school has its own page.', 'Find a school, read its notices, log in to its portal.'),
    ('create', 'studio', 'Studio', '#d97706', 'Learn it. Then build it.', 'Code in four languages, save projects, show your portfolio.'),
]

def page(d):
    i, route, name, color, head, line = d
    t = f'{BRAND} {name}: {head}'
    line = line.replace('Supademy', BRAND)
    img = f'{SITE}/assets/share/{i}.png'
    return f'''<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>{html.escape(t)}</title><meta name="description" content="{html.escape(line)}">
<meta property="og:type" content="website"><meta property="og:site_name" content="{BRAND}"><meta property="og:title" content="{html.escape(t)}">
<meta property="og:description" content="{html.escape(line)}"><meta property="og:url" content="{SITE}/share/{i}.html"><meta property="og:image" content="{img}">
<meta property="og:image:width" content="1200"><meta property="og:image:height" content="630"><meta property="og:image:alt" content="{BRAND} {name}">
<meta name="twitter:card" content="summary_large_image"><meta name="twitter:image" content="{img}">
<meta http-equiv="refresh" content="0;url=../?from={i}#{route}"><meta name="robots" content="noindex">
<script>location.replace('../?from={i}#{route}');</script></head>
<body><p><a href="../?from={i}#{route}">Open {BRAND} {html.escape(name)}</a></p></body></html>
'''

CARD = '''<!DOCTYPE html><meta charset="utf-8"><style>
body{margin:0;width:1200px;height:630px;font-family:Inter,"Segoe UI",system-ui,sans-serif;background:%(c)s;color:#fff;display:flex;flex-direction:column;justify-content:center;padding:0 90px;box-sizing:border-box;position:relative;overflow:hidden}
body:after{content:"";position:absolute;right:-120px;top:-120px;width:520px;height:520px;border-radius:50%%;background:rgba(255,255,255,.12)}
.k{font-size:30px;font-weight:700;letter-spacing:.04em;opacity:.9;margin:0 0 24px}h1{font-size:80px;line-height:1.05;margin:0 0 26px;max-width:900px}p{font-size:34px;margin:0;max-width:860px;opacity:.95}
.f{position:absolute;left:90px;bottom:48px;font-size:28px;font-weight:600;opacity:.9}</style>
<p class="k">%(b)s · %(n)s</p><h1>%(h)s</h1><p>%(l)s</p><div class="f">English · አማርኛ · Afaan Oromoo · Kiswahili</div>'''

# the picture of the site itself (a link to the home page)
HOME = '''<!DOCTYPE html><meta charset="utf-8"><style>
body{margin:0;width:1200px;height:630px;font-family:Inter,"Segoe UI",system-ui,sans-serif;background:#101a3a;color:#fff;box-sizing:border-box;padding:76px 90px;display:flex;flex-direction:column;justify-content:space-between}
.k{display:flex;align-items:center;gap:22px;font-size:46px;font-weight:700}.k svg{width:84px;height:84px}h1{font-size:82px;line-height:1.08;margin:0 0 24px;max-width:1000px;letter-spacing:-.02em}p{font-size:35px;line-height:1.35;margin:0;max-width:980px;color:#d5dcf5}
.f{font-size:28px;color:#d5dcf5}</style><div class="k">%(logo)s%(b)s</div><div><h1>Science labs, classes and tutors in one place</h1><p>For students, teachers, parents and schools in Ethiopia.</p></div><div class="f">English, አማርኛ, Afaan Oromoo, Kiswahili</div>'''

def main():
    (WEB / 'share').mkdir(exist_ok=True)
    for d in DOORS:
        (WEB / 'share' / f'{d[0]}.html').write_text(page(d), encoding='utf-8', newline='\n')
    print('wrote', len(DOORS), 'share pages in apps/web/share/')
    if '--png' in sys.argv:
        from playwright.sync_api import sync_playwright
        (WEB / 'assets' / 'share').mkdir(parents=True, exist_ok=True)
        with sync_playwright() as p:
            b = p.chromium.launch(); pg = b.new_page(viewport={'width': 1200, 'height': 630})
            for i, route, name, color, head, line in DOORS:
                pg.set_content(CARD % {'b': BRAND.upper(), 'c': color, 'n': html.escape(name.upper()), 'h': html.escape(head), 'l': html.escape(line)})
                pg.screenshot(path=str(WEB / 'assets' / 'share' / f'{i}.png'))
            pg.set_content(HOME % {'b': html.escape(BRAND), 'logo': (WEB / 'assets' / 'icons' / 'logo.svg').read_text(encoding='utf-8')})
            pg.screenshot(path=str(WEB / 'assets' / 'share' / 'home.png'))
            b.close()
        print('wrote', len(DOORS), 'pictures, and the home page\'s, in apps/web/assets/share/')

if __name__ == '__main__':
    main()
