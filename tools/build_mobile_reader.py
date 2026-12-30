"""Packs the website's book reader into the phone app, so a book opens like a story there too, and with no internet once it is on the phone.
    python3 tools/build_mobile_reader.py        (tools/build_mobile_assets.py runs it too)
Nothing is rewritten: the website's own files are joined in the order the website loads them, with apps/mobile/reader/ around them.
  apps/mobile/assets/reader/page.html   the page, its styles and letters, the reader and PDF.js
  apps/mobile/assets/reader/am.js, om.js, sw.js   the reader's words in the other languages, used only when chosen"""
import base64, json, pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
WEB, APP = ROOT / 'apps' / 'web', ROOT / 'apps' / 'mobile'
JS, OUT = WEB / 'assets' / 'js', APP / 'assets' / 'reader'
sys.path.insert(0, str(ROOT / 'tools'))
from site_words import words

CORE = ['core.js', 'config.js', 'i18n.js', 'skins.js', 'sound.js', 'sims/index.js', 'ui.js', 'pages/tutor.js']   # tutor.js: how an AI answer is laid out
READER = ['space/reader-core.js', 'space/reader-look.js', 'space/pick-help.js', 'space/reader.js']
LANGS = {'am': 'lang/am.js', 'om': 'lang/om.js', 'sw': 'lang/sw.js'}
LETTERS = [('Inter', '400 700', 'inter-latin', ''), ('Literata', '600 700', 'literata-latin', ''), ('Noto Sans Ethiopic', '400 700', 'noto-ethiopic', 'unicode-range:U+1200-139F,U+2D80-2DDF,U+AB00-AB2F;')]
PDFJS = next((WEB / 'assets' / 'vendor').glob('pdfjs-*'))


def read(p):
    return p.read_text(encoding='utf-8').replace('\r\n', '\n')


def script(text):
    # inside a <script> block these three would end it or confuse it; in a string or a pattern \\x3C means the same letter
    return re.sub(r'<(/script|!--|script)', lambda m: '\\x3C' + m[1], text, flags=re.I)


def icons():
    # the site's icons stand at the head of space/shell.js; the rest of that file is the frame around the website's pages
    text = read(JS / 'space' / 'shell.js')
    a, b = text.index('const I = STEM.UI_ICONS'), text.index('\n', text.index('const ico = STEM.ico ='))
    return '(() => {\n' + text[a:b] + '\n})();'


def write(name, text):
    (OUT / name).write_text(text, encoding='utf-8', newline='\n')


OUT.mkdir(parents=True, exist_ok=True)
own = read(JS / 'lang' / 'reader-words.js')
shown = '\n'.join(read(JS / f) for f in [*CORE, *READER])
for lang, file in LANGS.items():
    more = {k: v for k, v in words(lang).items() if k in shown}
    write(lang + '.js', script(read(JS / file) + '\n' + own + '\n(() => { const d = STEM.i18n.dicts.%s, w = %s; for (const k in w) if (!(k in d)) d[k] = w[k]; })();\n' % (lang, json.dumps(more, ensure_ascii=False, sort_keys=True))))
faces = ''.join("@font-face{font-family:'%s';font-weight:%s;%ssrc:url(data:font/woff2;base64,%s) format('woff2')}\n" % (
    n, w, r, base64.b64encode((WEB / 'assets' / 'fonts' / (f + '.woff2')).read_bytes()).decode()) for n, w, f, r in LETTERS)
css = faces + '\n'.join(re.sub(r'url\((?![\'"]?(?:data:|#))[^)]*\)', 'none', read(WEB / 'assets' / 'css' / f)) for f in ['style.css', 'askolar.css']) + '\n' + read(APP / 'reader' / 'host.css')
css = css.replace('</style', '<\\/style')
tag = lambda t: '<script>\n%s\n</script>' % script(t)
write('page.html', f'''<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>Supademy book reader</title>
<!--READ-->
{tag(read(APP / 'reader' / 'before.js'))}
<style>
{css}
</style>
</head>
<body>
<span id="probe" style="color:var(--mut);display:none"></span>
<div class="toast" id="toast" role="status" aria-live="polite"></div>
<script type="text/plain" id="pdfjs">{script(read(PDFJS / 'pdf.min.js'))}</script>
<script type="text/plain" id="pdfjs-worker">{script(read(PDFJS / 'pdf.worker.min.js'))}</script>
{chr(10).join(tag(read(JS / f)) for f in CORE)}
{tag(icons())}
<!--WORDS-->
{tag(read(APP / 'reader' / 'host.js'))}
{chr(10).join(tag(read(JS / f)) for f in READER)}
<script>READ_START();</script>
</body>
</html>
''')
for old in {p.name for p in OUT.iterdir()} - {'page.html', 'am.js', 'om.js', 'sw.js'}:
    (OUT / old).unlink()
print('apps/mobile/assets/reader:', sum(p.stat().st_size for p in OUT.iterdir()) // 1024, 'KB')
