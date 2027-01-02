"""Packs the website's labs into the phone app, so every lab opens at once and with no internet.
    python3 tools/build_mobile_labs.py        (tools/build_mobile_assets.py runs it too)
Nothing is rewritten: the website's own files are joined, in the order the website loads them, with apps/mobile/labs/host.js around
them. The app joins the page and one lab's files when the lab is opened (apps/mobile/lib/lab_pack.dart).
  apps/mobile/assets/labs/page.html   the page, its styles, its letters and the shared code
  apps/mobile/assets/labs/am.js, om.js, sw.js   the other languages, used only when chosen
  apps/mobile/assets/labs/<file>.js   one lab each
  apps/mobile/assets/labs/labs.json   which files each lab needs"""
import base64, json, pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
WEB, APP = ROOT / 'apps' / 'web', ROOT / 'apps' / 'mobile'
JS, OUT = WEB / 'assets' / 'js', APP / 'assets' / 'labs'
sys.path.insert(0, str(ROOT / 'tools'))
from site_words import words

# before the lab's own file, in index.html's order, then what a lab page fetches by itself
CORE = ['core.js', 'config.js', 'i18n.js', 'skins.js', 'sound.js', 'sims/index.js', 'ui.js', 'pages/labs.js', 'labkit.js', 'lab-bench.js', 'lab-lessons.js', 'lab-coach.js', 'space/lab-projects.js']
WORDS = {'am': ['lang/am.js', 'lang/am-space.js', 'lang/am-more.js', 'lang/lab-words-am.js'], 'om': ['lang/om.js', 'lang/om-more.js', 'lang/lab-words-om.js'], 'sw': ['lang/sw.js', 'lang/lab-words-sw.js']}
STYLES = ['style.css', 'space.css', 'askolar.css']
LETTERS = [('Inter', '400 700', 'inter-latin'), ('Bricolage', '800', 'bricolage-latin')]


def read(p):
    return p.read_text(encoding='utf-8').replace('\r\n', '\n')


def script(text):
    # inside a <script> block these three would end it or confuse it
    return re.sub(r'<(/script|!--|script)', lambda m: '\\x3C' + m[1], text, flags=re.I) if re.search(r'<(/script|!--|script)', text, re.I) else text


def write(name, text):
    (OUT / name).write_text(text, encoding='utf-8', newline='\n')


OUT.mkdir(parents=True, exist_ok=True)
listing = read(JS / 'sims' / 'index.js')
sims = json.loads(listing[listing.index('push(...') + len('push(...'): listing.rindex(']);') + 1])
needs, wanted = {}, set()
for x in sims:
    files, todo = [], ['sims/' + x['file']]
    while todo:   # a lab may ask for another file while it runs: it goes first
        f = todo.pop()
        if f in files:
            files.remove(f)
        files.insert(0, f)
        todo += [m for m in re.findall(r"loadScript\('assets/js/([\w./-]+\.js)'\)", read(JS / f)) if m not in files and m not in CORE]
    needs[x['id']] = [f.split('/')[-1] for f in files]
    wanted |= set(files)
for f in sorted(wanted):
    write(f.split('/')[-1], script(read(JS / f)))
# the language's own list, then those everyday words of the site (lang/site-words.js) that a lab page can show
shown = '\n'.join(read(JS / f) for f in [*CORE, *sorted(wanted)])
for lang, files in WORDS.items():
    more = {k: v for k, v in words(lang).items() if k in shown}
    write(lang + '.js', script('\n'.join(read(JS / f) for f in files) + '\n(() => { const d = STEM.i18n.dicts.%s, w = %s; for (const k in w) if (!(k in d)) d[k] = w[k]; })();\n' % (lang, json.dumps(more, ensure_ascii=False, sort_keys=True))))
# Mind games are not a lab: the website's games page and its six games, packed the same way (a page of its own, id mind-games)
GAME_FILES = ['lang/arena-words.js', 'space/games.js'] + ['games/%s.js' % n for n in ('reach', 'balance', 'estimate', 'graphs', 'prints', 'grid')]
for f in GAME_FILES:
    write('game-' + f.split('/')[-1], script(read(JS / f)))
needs['mind-games'] = ['game-' + f.split('/')[-1] for f in GAME_FILES]
write('labs.json', json.dumps(needs, indent=1, sort_keys=True) + '\n')

faces = ''.join("@font-face{font-family:'%s';font-weight:%s;src:url(data:font/woff2;base64,%s) format('woff2')}\n" % (
    n, w, base64.b64encode((WEB / 'assets' / 'fonts' / (f + '.woff2')).read_bytes()).decode()) for n, w, f in LETTERS)
# pictures the styles name live on the website; a lab page shows none of them
css = faces + '\n'.join(re.sub(r'url\((?![\'"]?(?:data:|#))[^)]*\)', 'none', read(WEB / 'assets' / 'css' / f)) for f in STYLES) + '\n' + read(APP / 'labs' / 'host.css')
css = css.replace('</style', '<\\/style')
host = script(read(APP / 'labs' / 'host.js'))
body = '\n'.join('<script>\n%s\n</script>' % script(read(JS / f)) for f in CORE)
write('page.html', f'''<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>Supademy lab</title>
<!--LAB-->
<script>/* light or dark as the app is: the site's own scripts read the choice from here (lang/theme code in i18n.js) */
try {{ localStorage.setItem('dscTheme', LAB.theme); }} catch (e) {{}}</script>
<style>
{css}
</style>
</head>
<body>
<span id="probe" style="color:var(--mut);display:none"></span>
<main><section class="view on" data-view="subject"></section></main>
<div class="toast" id="toast" role="status" aria-live="polite"></div>
{body}
<!--FILES-->
<script>
{host}
</script>
</body>
</html>
''')
have = {p.name for p in OUT.iterdir()}
for old in have - {f.split('/')[-1] for f in wanted} - set(needs['mind-games']) - {'am.js', 'om.js', 'sw.js', 'labs.json', 'page.html'}:
    (OUT / old).unlink()
print('apps/mobile/assets/labs:', len(sims), 'labs,', sum(p.stat().st_size for p in OUT.iterdir()) // 1024, 'KB')
