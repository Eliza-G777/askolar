"""Draws every icon of Supademy from one logo: apps/web/assets/icons/logo.svg.
    python3 tools/make_icons.py        (needs: pip install playwright pillow; playwright install chromium)
Each picture keeps the size it has, so a new one is added by saving any picture of the right size and running this again.
The vector files of the Android app (drawable/ic_mark*.xml, launch_logo.xml, ic_notify.xml) are written here too."""
import io, pathlib, re

from PIL import Image
from playwright.sync_api import sync_playwright

ROOT = pathlib.Path(__file__).resolve().parent.parent
APP = ROOT / 'apps' / 'mobile'
CAP = ROOT / 'apps' / 'capacitor'
RES = APP / 'android' / 'app' / 'src' / 'main' / 'res'
SVG = (ROOT / 'apps' / 'web' / 'assets' / 'icons' / 'logo.svg').read_text(encoding='utf-8')
START, END = re.findall(r'stop-color="(#\w+)"', SVG)
STOP = re.findall(r'offset="([\d.]+)"', SVG)[1]      # how far down the corner-to-corner line the second colour is reached
MARK, = re.findall(r'<path d="([^"]+)"', SVG)
INNER = SVG[SVG.index('<path'):SVG.index('</svg>')]
MIDDLE = '#%02X%02X%02X' % tuple(round(int(START[i:i + 2], 16) + (int(END[i:i + 2], 16) - int(START[i:i + 2], 16)) * min(1, .5 / float(STOP))) for i in (1, 3, 5))
GRAD = SVG[SVG.index('<defs>'):SVG.index('</defs>') + 7]


def draw(kind):
    """rounded: the logo itself. full: colour to the edges (the phone cuts its own shape). mark: only the letter. back: only the colour."""
    # inside a full square the mark is smaller, so a round cut never touches it
    fit = {'full': 1.06, 'safe': .84, 'mark': .74}.get(kind, 1)
    move = 20 * (1 - fit)
    inner = '' if kind == 'back' else f'<g transform="translate({move} {move}) scale({fit})">{INNER}</g>'
    if kind == 'rounded':
        return SVG
    square = '' if kind == 'mark' else '<rect width="40" height="40" fill="url(#ag)"/>'
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 40 40">{GRAD}{square}{inner}</svg>'


def vectors():
    head = '<?xml version="1.0" encoding="utf-8"?>\n'
    ns = 'xmlns:android="http://schemas.android.com/apk/res/android"'

    def path(pad):
        return f'{pad}<path android:pathData="{MARK}" android:fillColor="#FFFFFF"/>\n'

    def icon(note, dp, scale, x, y):
        return (f'{head}<!-- {note} -->\n<vector {ns} android:width="{dp}dp" android:height="{dp}dp" android:viewportWidth="{dp}" android:viewportHeight="{dp}">\n'
                f'    <group android:scaleX="{scale}" android:scaleY="{scale}" android:translateX="{x}" android:translateY="{y}">\n{path(" " * 8)}    </group>\n</vector>\n')
    out = {
        'ic_mark': icon('The Supademy mark (apps/web/assets/icons/logo.svg) inside the part of an adaptive icon every phone shows.', 108, 1.95, 15, 15),
        'ic_mark_plain': icon('The mark in one colour, for phones that tint icons to match the wallpaper.', 108, 1.95, 15, 15),
        'ic_notify': icon('The small picture beside an alert. Android shows only its shape, in white.', 24, .8, -4, -4),
        'ic_mark_back': f'{head}<shape {ns} android:shape="rectangle">\n    <gradient android:angle="315" android:startColor="{START.upper()}" android:centerColor="{MIDDLE}" android:endColor="{END.upper()}"/>\n</shape>\n',
        'launch_logo': (f'{head}<vector {ns} xmlns:aapt="http://schemas.android.com/aapt" android:width="96dp" android:height="96dp" android:viewportWidth="40" android:viewportHeight="40">\n'
                        '    <path android:pathData="M10,0h20a10,10 0 0 1 10,10v20a10,10 0 0 1 -10,10h-20a10,10 0 0 1 -10,-10v-20a10,10 0 0 1 10,-10z">\n        <aapt:attr name="android:fillColor">\n'
                        f'            <gradient android:type="linear" android:startX="0" android:startY="0" android:endX="40" android:endY="40">\n'
                        f'                <item android:offset="0" android:color="{START.upper()}"/>\n                <item android:offset="{STOP}" android:color="{END.upper()}"/>\n            </gradient>\n'
                        '        </aapt:attr>\n    </path>\n' + path(' ' * 4) + '</vector>\n'),
    }
    for name, text in out.items():
        (RES / 'drawable' / f'{name}.xml').write_text(text, encoding='utf-8', newline='\n')


def kind_of(f):
    n = f.name.lower()
    if 'splash' in n or 'default@' in n: return 'splash'
    if n.endswith('background.png'): return 'back'
    if n.endswith('foreground.png'): return 'mark'
    if 'maskable' in n: return 'safe'
    if 'appicon' in str(f).lower() or 'apple-touch' in n or n == 'icon-only.png': return 'full'
    if n == 'ic_launcher_round.png': return 'round'
    return 'rounded'


def main():
    vectors()
    files = [*(ROOT / 'apps/web/assets/icons').glob('*.png'), *(APP / 'web').rglob('*.png'), *(APP / 'ios/Runner/Assets.xcassets').rglob('*.png'), *RES.rglob('*.png'),
             *(CAP / 'assets').glob('*.png'), *(CAP / 'android/app/src/main/res').rglob('*.png'), *(CAP / 'ios/App/App/Assets.xcassets').rglob('*.png')]
    with sync_playwright() as p:
        b = p.chromium.launch()
        pg = b.new_page(viewport={'width': 1024, 'height': 1024})
        big = {}
        for k in ('rounded', 'full', 'safe', 'mark', 'back'):
            pg.set_content('<style>*{margin:0}svg{display:block;width:1024px;height:1024px}</style>' + draw(k))
            big[k] = Image.open(io.BytesIO(pg.screenshot(omit_background=True))).convert('RGBA')
        b.close()
    from PIL import ImageDraw
    mask = Image.new('L', (1024, 1024), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, 1023, 1023), fill=255)
    big['round'] = big['safe'].copy()
    big['round'].putalpha(mask)
    for f in files:
        old = Image.open(f)
        (w, h), mode, k = old.size, old.mode, kind_of(f)
        old.close()
        if k == 'splash':
            s = min(w, h) // 5
            new = Image.new('RGB', (w, h), '#0b1024' if re.search('dark|night', str(f)) else '#f8f9fd')
            logo = big['rounded'].resize((s, s), Image.LANCZOS)
            new.paste(logo, ((w - s) // 2, (h - s) // 2), logo)
        else:
            new = big[k].resize((w, h), Image.LANCZOS)
            if mode != 'RGBA': new = new.convert('RGB')
        new.save(f, optimize=True)
    print('drew', len(files), 'pictures and 5 vector files')


if __name__ == '__main__':
    main()
