"""Builds assets/css/askolar.css: the site's looks ("skins"). An admin picks one in Admin → Site and branding; it is saved with the branding
(no database change) and set as <html data-skin="...">. Only colours, type and shadows change; layout and behaviour are the same in every skin.
    python3 tools/build_skins.py       (then python3 tools/build.py)
Each value is (light, dark). The first skin is the default."""
import pathlib
ROOT = pathlib.Path(__file__).resolve().parent.parent
SERIF = '"Literata","Iowan Old Style",Georgia,"Noto Serif","Noto Sans Ethiopic",serif'
DISPLAY = '"Bricolage","Noto Sans Ethiopic",var(--font)'
# the flag's green, yellow and red, as one thread under the top bar, along the blue cards and over the footer
FLAG = 'linear-gradient(90deg,#4a9068 0 33.34%,#e4c566 33.34% 66.67%,#c4655c 66.67%)'
# the woven tibeb edge of Ethiopian cotton cloth: gold diamonds with clay half-diamonds on forest green (a 20 by 5 tile)
TIBEB = ('url("data:image/svg+xml,%3Csvg xmlns=%27http://www.w3.org/2000/svg%27 width=%2720%27 height=%275%27%3E%3Cpath fill=%27%23e5a62b%27 d=%27M10 0l2.5 2.5L10 5 7.5 2.5z%27/%3E'
         '%3Cpath fill=%27%23b8432e%27 d=%27M0 .5l2 2-2 2zM20 .5l-2 2 2 2z%27/%3E%3Cpath fill=%27%23fff%27 d=%27M10 1.6l.9.9-.9.9-.9-.9z%27/%3E%3C/svg%3E") 0 0/20px 5px,#0f5a3d')
SKINS = {
 # the main look. One pattern on every page: one blue for what you press, its pale tint for banners, tiles and what is chosen, navy for words,
 # dark blocks and the footer, white and cool grey for the rest. Green, amber and red (--ok, --warn, --bad in style.css) only say right, soon and wrong.
 'askolar': dict(name='Supademy', blurb='The navy of the logo for words and buttons, on white with a pale blue tint.', theme='#ffffff', serif=False, display=True, r='12px',
   # everything stands on the logo's own navy, #101a3a: words, dark blocks and night; what you press is the same hue one step lighter
   bg=('#fcfdff','#090e20'), ink=('#101a3a','#e9ecf8'), mut=('#4c5674','#a9b2d0'), surface=('#f1f5fb','#10172f'), card=('#f6f9fd','#151d3a'), line=('#cdd6e6','#2d3860'), glass=('#ffffff','#171f40'),
   brand=('#1b2c66','#aebcf5'), brandink=('#131f4b','#cbd4fa'), ac=('#1b2c66','#aebcf5'), soft=('#f5f8fc','#0d1329'), panel=('#ffffff','#131a36'), line2=('#dde4f0','#242d52'),
   tint=('#1f56b8','#8fb0f5'), fresh=('#00798c','#36aebf'),
   yel='#e3bd6a', gold='#86601f', red='#b5443b', navy='#101a3a', navy2='#22357a', hero='#1b2c66', foot='#0c1430', onyel='#101a3a',
   stripe='#1b2c66 0 100%', weave='none', warm='16,26,58', glow='27,44,102'),
 # three cooler looks for the owner to choose from (1.1). To make one of them the look of the site, write its name in DEFAULT below; then take the other two out.
 'deepsea': dict(name='Deep sea', blurb='Navy words, deep teal for what you press, on white with a breath of sea water.', theme='#ffffff', serif=False, display=True, r='12px',
   bg=('#eef5f6','#071419'), ink=('#0c2233','#e6f1f3'), mut=('#485f6b','#a3bac1'), surface=('#e3eef0','#0d1f26'), card=('#ffffff','#10262e'), line=('#b9cdd2','#2b4750'), glass=('#ffffff','#12282f'),
   brand=('#0b4f5e','#7fd0da'), brandink=('#083c48','#aee4ea'), ac=('#0b4f5e','#7fd0da'), soft=('#f3f9fa','#0b1a20'), panel=('#ffffff','#10262e'), line2=('#d3e1e4','#213b43'),
   ok=('#2b6a34','#9bd6a2'), warn=('#7a5312','#e6c27c'), bad=('#a33a34','#f2a79f'), tint=('#0d7387','#6cc6d3'), fresh=('#0d7387','#4fb9c8'),
   yel='#e7b95c', gold='#86601f', red='#b5443b', navy='#0c2233', navy2='#12475a', hero='#0b4f5e', foot='#0a1c2a', onyel='#0c2233', stripe='#0b4f5e 0 100%', weave='none', warm='10,40,55', glow='13,115,135'),
 'glacier': dict(name='Glacier', blurb='Slate blue and ice. Clear and quiet, like a page of a good atlas.', theme='#ffffff', serif=False, display=True, r='12px',
   bg=('#eff4f8','#0b1219'), ink=('#182838','#e7eef5'), mut=('#4c5f71','#a7b7c6'), surface=('#e4ecf3','#121c26'), card=('#ffffff','#17232f'), line=('#bccad7','#33465a'), glass=('#ffffff','#19262f'),
   brand=('#2a5278','#a3c9ec'), brandink=('#1f3f5e','#c6def4'), ac=('#2a5278','#a3c9ec'), soft=('#f4f8fb','#0f1821'), panel=('#ffffff','#17232f'), line2=('#d6e0e9','#283a4b'),
   ok=('#27684c','#94d4b4'), warn=('#77551a','#e4c483'), bad=('#9c3a3c','#f0a6a4'), tint=('#3776ad','#86b8e4'), fresh=('#2f7fa8','#6bb9dc'),
   yel='#e5c07a', gold='#86601f', red='#b04642', navy='#182838', navy2='#2a4f73', hero='#2a5278', foot='#131f2c', onyel='#182838', stripe='#2a5278 0 100%', weave='none', warm='24,40,56', glow='55,118,173'),
 'evening': dict(name='Evening', blurb='Indigo with a soft violet, the sky just after sunset.', theme='#ffffff', serif=False, display=True, r='12px',
   bg=('#f2f2fa','#0e0d1e'), ink=('#1d1b3a','#ebeaf8'), mut=('#575475','#b0add0'), surface=('#e8e8f5','#17162c'), card=('#ffffff','#1d1b37'), line=('#c6c5dd','#3d3a5f'), glass=('#ffffff','#1f1d3b'),
   brand=('#383092','#b9b4fb'), brandink=('#2b2474','#d3d0fd'), ac=('#383092','#b9b4fb'), soft=('#f7f7fc','#131226'), panel=('#ffffff','#1d1b37'), line2=('#dddcec','#302e50'),
   ok=('#256a4b','#93d3b3'), warn=('#7a5217','#e6c285'), bad=('#a0353f','#f3a5ab'), tint=('#6a57c2','#a99df2'), fresh=('#6a57c2','#9d90ee'),
   yel='#e9bd7c', gold='#8a5f23', red='#b23f48', navy='#1d1b3a', navy2='#3b348a', hero='#383092', foot='#171530', onyel='#1d1b3a', stripe='#383092 0 100%', weave='none', warm='29,27,58', glow='106,87,194'),
 'classroom': dict(name='Classroom green', blurb='Deep green, gold and clay red on warm paper. A friendly serif for headings.', theme='#0c2a1f', serif=True,
   bg=('#f7f6f1','#0c1310'), ink=('#15231c','#e8eee9'), mut=('#55645b','#a2b1a8'), surface=('#eeede6','#111a16'), card=('#ffffff','#151f1a'), line=('#e2e1d8','#243229'), glass=('#ffffff','#18231e'),
   brand=('#0f5a3d','#62c79a'), brandink=('#0f5a3d','#93deba'), ac=('#0f5a3d','#6fcb9e'), soft=('#f1f0ea','#101814'), panel=('#ffffff','#151f1a'), line2=('#eae9e1','#1f2b25'),
   yel='#e5a62b', gold='#a8720f', red='#b8432e', navy='#0c2a1f', navy2='#123d2c', hero='#1b7a52', foot='#0c2a1f', onyel='#1d2a22',
   stripe='#0f5a3d 0 34%,#e3a72f 34% 67%,#b5452f 67%', weave=TIBEB, warm='20,40,30', glow='227,167,47'),
 'lake': dict(name='Lake Tana', blurb='Calm teal and sand with a coral spark. Clean and scientific, no serif.', theme='#072f33', serif=False,
   bg=('#f6fbfa','#0a1517'), ink=('#14302f','#e4f0ee'), mut=('#566e6c','#9bb3b0'), surface=('#e9f3f1','#0f1d20'), card=('#eef6f4','#112428'), line=('#d3e4e1','#223a3e'), glass=('#fcfffe','#142a2e'),
   brand=('#0b6e75','#4fc3cb'), brandink=('#0b6e75','#8adde2'), ac=('#0e7c86','#5fd0d6'), soft=('#edf6f4','#0c1a1c'), panel=('#fcfffe','#102226'), line2=('#d9e9e6','#213639'),
   yel='#e8b04a', gold='#b88428', red='#d9593d', navy='#072f33', navy2='#0b4a50', hero='#0e7c86', foot='#072f33', onyel='#14302f',
   stripe='#0b6e75 0 34%,#e8b04a 34% 67%,#d9593d 67%', weave='none', warm='10,60,60', glow='95,208,214'),
 'sunrise': dict(name='Sunrise', blurb='Bright orange, magenta and plum. Bold and playful, for younger learners.', theme='#3b0d2b', serif=False, round=True,
   bg=('#fffaf5','#1a1113'), ink=('#2b1a1f','#f6e9ea'), mut=('#6e5a5f','#c0a9ae'), surface=('#fdf0e6','#22171a'), card=('#fff3ea','#2a1b1f'), line=('#f0dccd','#3d292f'), glass=('#ffffff','#2d1d22'),
   brand=('#c2410c','#fb923c'), brandink=('#b3380a','#fdba74'), ac=('#be185d','#f472b6'), soft=('#fff1e6','#1f1417'), panel=('#ffffff','#25181c'), line2=('#f4e1d3','#3b282d'),
   yel='#fbbf24', gold='#d97706', red='#e11d48', navy='#3b0d2b', navy2='#5b1a3f', hero='#be185d', foot='#3b0d2b', onyel='#2b1a1f',
   stripe='#c2410c 0 34%,#fbbf24 34% 67%,#be185d 67%', weave='repeating-linear-gradient(90deg,#fbbf24 0 14px,#be185d 14px 28px,#c2410c 28px 42px)', warm='120,40,20', glow='251,146,60'),
 'coffee': dict(name='Buna', blurb='Roasted coffee, cream and a green leaf. Warm and quiet, good for long reading.', theme='#2e1c12', serif=True,
   bg=('#fbf7f1','#15100c'), ink=('#2a1c13','#f1e8de'), mut=('#665448','#b7a596'), surface=('#f3ebe0','#1e1712'), card=('#ffffff','#241b15'), line=('#e6d9c9','#3a2d24'), glass=('#ffffff','#281e18'),
   brand=('#7a4523','#dba679'), brandink=('#66381b','#ecc3a0'), ac=('#7a4523','#dba679'), soft=('#f6efe6','#1a130f'), panel=('#fffdfa','#211913'), line2=('#ece2d5','#33271f'),
   yel='#d9a441', gold='#8f6212', red='#b23a2a', navy='#2e1c12', navy2='#46301f', hero='#7a4523', foot='#2e1c12', onyel='#2a1c13',
   stripe='#7a4523 0 100%', weave='none', warm='60,35,20', glow='219,166,121'),
 'meskel': dict(name='Meskel', blurb='The yellow daisy of September on fresh green. Bright and cheerful.', theme='#17401f', serif=False, round=True,
   bg=('#fdfcf3','#10140b'), ink=('#1c2614','#edf2e2'), mut=('#58634b','#a9b596'), surface=('#f4f3de','#181d11'), card=('#ffffff','#1c2314'), line=('#e3e3c6','#2e3821'), glass=('#ffffff','#1f2717'),
   brand=('#2f6b1f','#a8d672'), brandink=('#265819','#c3e598'), ac=('#2f6b1f','#a8d672'), soft=('#f8f7e6','#141a0d'), panel=('#ffffff','#1a2112'), line2=('#ebebd3','#29331d'),
   yel='#f6c915', gold='#8a6a00', red='#c0451d', navy='#17401f', navy2='#22552b', hero='#2f6b1f', foot='#17401f', onyel='#1c2614',
   stripe='#2f6b1f 0 50%,#f6c915 50%', weave='none', warm='40,60,20', glow='246,201,21'),
 'violet': dict(name='Night sky', blurb='Deep violet with a little pink. Calm by day, striking in the dark.', theme='#241a4d', serif=False,
   bg=('#faf9fe','#100d1c'), ink=('#1f1a38','#ebe8f8'), mut=('#5c5678','#aaa3c8'), surface=('#f1eefb','#181428'), card=('#ffffff','#1d1830'), line=('#e2ddf3','#302947'), glass=('#ffffff','#201b35'),
   brand=('#5b3fc4','#b9a6ff'), brandink=('#4a31a8','#cfc2ff'), ac=('#5b3fc4','#b9a6ff'), soft=('#f5f3fc','#141022'), panel=('#ffffff','#1b162c'), line2=('#e9e5f6','#2a243f'),
   yel='#ff9ec4', gold='#a03a73', red='#c5304f', navy='#241a4d', navy2='#35286b', hero='#5b3fc4', foot='#241a4d', onyel='#33122a',
   stripe='#5b3fc4 0 100%', weave='none', warm='40,30,80', glow='185,166,255'),
 'contrast': dict(name='High contrast', blurb='Black on white, with strong lines. The easiest to see in sunlight or with weak eyes.', theme='#000000', serif=False,
   bg=('#ffffff','#000000'), ink=('#000000','#ffffff'), mut=('#2b2b2b','#e2e2e2'), surface=('#f2f2f2','#121212'), card=('#ffffff','#0b0b0b'), line=('#6b6b6b','#9a9a9a'), glass=('#ffffff','#0b0b0b'),
   brand=('#00309c','#ffe04a'), brandink=('#00236f','#ffea85'), ac=('#00309c','#ffe04a'), soft=('#f7f7f7','#0a0a0a'), panel=('#ffffff','#0a0a0a'), line2=('#858585','#7d7d7d'),
   yel='#ffd400', gold='#6b4e00', red='#a80000', navy='#000000', navy2='#1a1a1a', hero='#00309c', foot='#000000', onyel='#000000',
   stripe='#00309c 0 100%', weave='none', warm='0,0,0', glow='255,212,0'),
}
ORDER = list(SKINS)
DEFAULT = 'askolar'   # the look of the site until an admin or a person chooses another
ORDER.sort(key=lambda k: k != DEFAULT)
SKINS = {k: SKINS[k] for k in ORDER}
# What everybody must be able to see, worked out here so that every look has it: the edge of a card (--line, 2 to 1 on the card), a quiet line inside a card
# (--line2, 1.45), the edge of a field you write in (--field, 3 to 1), quiet words (5 to 1 on the page), and a clear step between the page and a card.
def rgb(c): return [int(c[i:i+2], 16) for i in (1, 3, 5)]
def hexa(a): return '#' + ''.join(f'{round(v):02x}' for v in a)
def lum(c): f = lambda v: v / 12.92 if v <= .03928 else ((v + .055) / 1.055) ** 2.4; r, g, b = [f(v / 255) for v in rgb(c)]; return .2126 * r + .7152 * g + .0722 * b
def ratio(a, b): x, y = lum(a), lum(b); return (max(x, y) + .05) / (min(x, y) + .05)
def until(c, to, papers, want):
    """c, moved towards another colour only as far as needed to stand out from every paper"""
    a, b = rgb(c), rgb(to)
    for i in range(101):
        x = hexa([p + (q - p) * i / 100 for p, q in zip(a, b)])
        if min(ratio(x, p) for p in papers) >= want: return x
    return to
for s in SKINS.values():
    day, night = [dict((k, s[k][i]) for k in ('bg', 'ink', 'mut', 'surface', 'card', 'line', 'glass', 'soft', 'panel', 'line2')) for i in (0, 1)]
    if s['theme'] != '#000000':   # the strong look keeps its pure white and black
        day['card'] = day['panel'] = day['glass'] = '#ffffff'
        day['bg'] = until(day['bg'], day['line'], ['#ffffff'], 1.11); day['soft'] = until(day['soft'], day['line'], ['#ffffff'], 1.07); day['surface'] = until(day['surface'], day['line'], ['#ffffff'], 1.17)
        for k in ('card', 'panel', 'glass'): night[k] = until(night[k], night['line'], [night['bg']], 1.2)
        night['surface'] = until(night['surface'], night['line'], [night['bg']], 1.1)
    for t in (day, night):
        page = [t['bg'], t['card'], t['panel'], t['glass'], t['surface']]
        t['mut'] = until(t['mut'], t['ink'], page, 5); t['field'] = until(t['line'], t['ink'], page, 3.02)
        t['line2'] = until(t['line2'], t['ink'], [t['card']], 1.45); t['line'] = until(t['line'], t['ink'], [t['card']], 2)
    for k in day: s[k] = (day[k], night[k])
# Colours by language: on the Supademy look each language can bring its own band and small accents (buttons stay midnight blue).
# The admin turns each one on or off in Site and branding; look.js puts the colours of the language on screen on <html>.
# id: (name, what it looks like, [(colour, from %, to %)] of one repeat, width of a repeat ('' = the whole band once), accent by day, by night, spark)
TONGUES = {
 'am': ('Amharic', 'Green, yellow and red', ['#2f8a57', '#edc23c', '#cc4236'], '', '#18713f', '#74d3a0', '#edc23c'),
 'om': ('Afaan Oromoo', 'Black, red and white', ['#17171b', '#c8242f', '#fff'], '', '#b3262e', '#ff9d96', '#d8434c'),
 'sw': ('Swahili', 'Pan-African red, black, green and gold, woven', ['#c8242f', '#17171b', '#1d8a4a', '#e9b530', '#1d8a4a', '#17171b'], 14, '#94560a', '#f0ba55', '#1d8a4a'),
}
def band(t):
    c, w = t[2], t[3]; step = lambda i: f'{i*w}px' if w else f'{round(100*i/len(c),2):g}%'
    return ('repeating-' if w else '') + 'linear-gradient(90deg,' + ','.join(f'{x} {step(i) if i else 0} {step(i+1)}' for i, x in enumerate(c)) + ')'
def sel(k, extra=''): return f':root[data-skin={k}]{extra}'
def vars_(s, mode):
    i = 0 if mode == 'light' else 1
    v = {'bg': s['bg'][i], 'ink': s['ink'][i], 'mut': s['mut'][i], 'surface': s['surface'][i], 'card': s['card'][i], 'line': s['line'][i], 'glass': s['glass'][i], 'brand': s['brand'][i], 'brand-ink': s['brandink'][i],
         'ac': s['ac'][i], 'soft': s['soft'][i], 'panel': s['panel'][i], 'line2': s['line2'][i], 'field': s['field'][i]}
    v.update({n: s[n][i] for n in ('ok','warn','bad','tint','fresh') if n in s})
    return ''.join(f'--{k}:{x};' for k, x in v.items())
out = ['/* Made by tools/build_skins.py: do not edit by hand. The looks of the site (skins), loaded last. The default is "askolar".',
       '   Only colours, type, corners and shadows change; layout and behaviour are the same in every skin. Amharic keeps its own sans-serif font.',
       '   Older phones without light-dark() get plain colours. */']
for k, s in SKINS.items():
    sels = [sel(k)] + ([':root:not([data-skin])'] if k == ORDER[0] else [])
    both = ','.join(sels)
    ld = ''.join(f'--{n}:light-dark({s[key][0]},{s[key][1]});' for n, key in [('bg','bg'),('ink','ink'),('mut','mut'),('surface','surface'),('card','card'),('line','line'),('glass','glass'),('brand','brand'),('brand-ink','brandink'),('ac','ac'),('soft','soft'),('panel','panel'),('line2','line2'),('field','field')])
    ld += ''.join(f'--{n}:light-dark({s[n][0]},{s[n][1]});' for n in ('ok','warn','bad','tint','fresh') if n in s)
    head = DISPLAY if s.get('display') else (SERIF if s['serif'] else ('"Trebuchet MS","Segoe UI",var(--font)' if s.get('round') else 'var(--font)'))
    out.append(f"{both}{{{ld}--yel:{s['yel']};--gold:{s['gold']};--red:{s['red']};--navy:{s['navy']};--navy2:{s['navy2']};--hero:{s['hero']};--foot:{s['foot']};--onyel:{s['onyel']};--glow:{s['glow']};"
               f"--stripe:{s['stripe']};--weave:{s['weave']};--font-head:{head};--r:{s.get('r','14px')};--shadow:0 1px 2px rgba({s['warm']},.06),0 6px 18px rgba({s['warm']},.07);--sh2:0 1px 2px rgba({s['warm']},.05),0 10px 26px -10px rgba({s['warm']},.18);--sh3:0 24px 60px -22px rgba({s['navy'] and '12,20,30'},.45)}}")
out.append('@supports not (color:light-dark(#000,#fff)){')
for k, s in SKINS.items():
    sels = [sel(k)] + ([':root:not([data-skin])'] if k == ORDER[0] else [])
    out.append(f"  {','.join(sels)}{{{vars_(s,'light')}}}")
    out.append(f"  {sel(k,'[data-theme=dark]')}{{{vars_(s,'dark')}}}")
    if k == ORDER[0]: out.append(f"  :root:not([data-skin])[data-theme=dark]{{{vars_(s,'dark')}}}")
out.append('}')
out.append('''::selection{background:var(--yel);color:var(--onyel)}
/* headings use the skin's heading font, but Amharic keeps its own font (the serif has no Ethiopic letters) */
h1,h2,h3,.band h1,.lhero h1,.lsh h1,.lsec h2,.dhead h1{font-family:var(--font-head);letter-spacing:-.014em;font-weight:600;line-height:1.18;text-wrap:balance}
body{line-height:1.55;font-variant-numeric:tabular-nums;text-rendering:optimizeLegibility}
p,li{text-wrap:pretty}
.muted,.mut,small{letter-spacing:.005em}
:lang(am) h1,:lang(am) h2,:lang(am) h3,html[lang=am] h1,html[lang=am] h2,html[lang=am] h3{font-family:var(--font);letter-spacing:0}
.dash h3,.panel h3,.card h3,.ppcard b{font-family:var(--font);font-weight:650}
/* the name beside the mark: the plain letters of the site, set close. The mark has the colour of the name. */
.brand b,.bname b{font-family:var(--font);letter-spacing:-.035em;font-weight:700}
/* One pattern: a subject, a competition, a tutor or a level is told by its icon and its name, never by a colour of its own. Colours inside a simulation
   teach something, so they stay; so do the pickers that show a colour somebody chose, and the printed certificate. */
/* --fresh: the one gentle colour for what answers to a press (what is chosen, icon tiles, sliders, graphs). Main buttons stay the brand colour. */
:where(:root){--tint:var(--brand);--fresh:var(--ac)}
:root :is([style*="--c:"],[style*="--pc:"],[style*="--cc:"],[style*="--tc:"],[style*="--lc:"]):not(.sim,.sim *,.lkcolors *,.lpick *,.pgwrap,.pgwrap *,.certificate,.certificate *,.owncol){--c:var(--brand)!important;--pc:var(--brand)!important;--cc:var(--brand)!important;--tc:var(--brand)!important;--lc:var(--navy2)!important;--on:var(--panel)!important}
:root .oslab{--c:var(--navy2)!important}
/* a school that has not chosen a colour of its own */
:root :is([style*="--sc:#1d4ed8"],[style*="--sc:#4f46e5"]){--sc:var(--navy2)!important}
header.top .brand,.blogo{--lm:var(--ink)}
.fbrand{--lm:#fff}
header.top .brand .bname b{color:var(--ink)}.fbrand .brand .bname b{color:#fff}
/* the top bar's woven edge (looks without one keep a plain line) */
header.top{border-bottom:1px solid var(--line)}
header.top::after{content:"";display:block;height:5px;background:var(--weave);margin-bottom:-1px}
:root[data-skin=lake] header.top::after{display:none}
/* front pages: one solid field */
.lhero{background:var(--navy)}
.dtop span{background:var(--brand);color:#fff}
.lhero::before{content:"";position:absolute;left:0;right:0;bottom:0;height:5px;background:var(--weave)}
.lcta{background:var(--navy)}
footer.site{background:var(--foot)}
/* corners: large for the few hero blocks, medium for cards, small for controls */
.panel,.card,.dstat,.lcard,.subcard,.pcard,.ftile,.bkrow{border-radius:var(--r)}
.btn{border-radius:calc(var(--r) - 4px)}
/* one colour for what to press: solid for the main thing, tinted for the one beside it, a line for the rest */
:root :is(.btn.y,.btn.on,.hbtn,.installbtn){background:var(--brand)!important;color:var(--panel)!important;border-color:transparent!important;box-shadow:none}
:root :is(.btn.y,.hbtn):hover{filter:none;background:var(--brand-ink)!important}
:root :is(.btn.y~.btn,.btn:has(~.btn.y)):not(.y,.on,.ghost,.danger){background:color-mix(in srgb,var(--tint) 12%,var(--panel));color:var(--brand-ink)}
:root .btn.ghost:not(:where(.lhhero,.lhstaff,.chero,.cdhero,.sctas,.lhero,.lcta,.hero) *){background:var(--panel)}
.btn:focus-visible,select:focus-visible,input:focus-visible,a:focus-visible,button:focus-visible{outline:3px solid color-mix(in srgb,var(--brand) 55%,transparent);outline-offset:2px}
/* the admin's look picker */
.skinpick{display:grid;grid-template-columns:repeat(auto-fit,minmax(210px,1fr));gap:12px}
.skinopt{display:grid;gap:8px;padding:12px;border:2px solid var(--line2);border-radius:16px;background:var(--panel);text-align:start;cursor:pointer;font:inherit;color:inherit}
.skinopt[aria-pressed=true]{border-color:var(--brand);box-shadow:0 0 0 3px color-mix(in srgb,var(--tint) 20%,transparent)}
.skinsw{display:flex;height:34px;border-radius:10px;overflow:hidden;border:1px solid var(--line2)}.skinsw i{flex:1}
.skinopt b{font-size:1rem}.skinopt small{color:var(--mut)}''')
# icon tiles: every look has them
out.append('''/* A product is told by its drawn icon and its name; the icon stands on its own. */
.tile{display:grid;place-items:center;flex:none;color:var(--fresh)}
.tile svg{width:30px;height:30px;stroke-width:1.8}''')
# the Supademy look's own shapes: ink borders instead of soft shadows, headings in Bricolage
HOUSE = '''& h1,& h2,& .lsh h1,& .lsec h2,& .dhead h1,& .lhero h1{font-weight:800}
&:not(:lang(am)) h1,&:not(:lang(am)) h2{letter-spacing:-.018em}
& header.top{border-bottom:0}
& header.top::after{height:4px;margin-bottom:0}
& footer.site{border-top:4px solid;border-image:var(--weave) 1}
& .panel,& .card,& .dstat,& .lcard,& .subcard,& .pcard,& .ftile,& .lfeat,& .bkrow,& .tucard,& .lhcard,& .nextup,& .htile{border:1px solid var(--line);box-shadow:none}
& .btn,& .hbtn{font-weight:650;border-radius:10px}
& :is(.lhero:not(.home),.lcta) .btn.y{background:var(--brand)!important}
& .btn.y svg.i-arrow,& .lctas svg.i-arrow,& .hbtn svg.i-arrow{display:none}
& .chip2{border-radius:4px}
& .hhero{border-radius:var(--r)}
& .htile:hover{transform:none;box-shadow:none;border-color:var(--brand)}
& .lbar i{display:none}
& .lhero.home{background:var(--bg)}
& .lhero.home::before{display:none}
& .lhero.home h1{color:var(--ink);font-size:clamp(40px,6.4vw,76px);line-height:.98;max-width:12ch}
& .lhero.home .llead{color:var(--mut)}
& .lhero.home .btn.ghost{background:transparent;color:var(--ink);box-shadow:inset 0 0 0 1px var(--line)}'''
# what a person (or a school) can adjust on top of any look: assets/js/look.js sets these on <html>
out.append('''/* adjustable: corners, text size, easy reading, strong contrast, less motion */
:root[data-corners=square]{--r:5px}:root[data-corners=square] :is(.btn,.hbtn,.chip2,.tile,.lfcard,.lfstud article,.htile,.places a){border-radius:5px!important}
:root[data-corners=round]{--r:22px}:root[data-corners=round] :is(.btn,.hbtn){border-radius:99px!important}:root[data-corners=round] :is(.tile,.lfcard,.htile,.places a){border-radius:20px!important}
:root[data-size=small] .view:not(:has(.sim)){zoom:.92}:root[data-size=large] .view:not(:has(.sim)){zoom:1.12}:root[data-size=huge] .view:not(:has(.sim)){zoom:1.25}
:root[data-easy] :is(p,li,dd,td,small,label){line-height:1.8;letter-spacing:.02em;word-spacing:.1em}
:root[data-clear]{--mut:color-mix(in srgb,var(--ink) 88%,var(--bg));--line:color-mix(in srgb,var(--ink) 42%,var(--bg));--line2:color-mix(in srgb,var(--ink) 36%,var(--bg));--field:color-mix(in srgb,var(--ink) 62%,var(--bg))}
:root[data-calm] *,:root[data-calm] ::before,:root[data-calm] ::after{animation:none!important;transition:none!important;scroll-behavior:auto!important}
header.top .blet{display:grid;place-items:center;width:34px;height:34px;border-radius:9px;background:var(--brand);color:var(--panel);font-weight:750}
header.top a.brand[data-school]{min-width:0}header.top a.brand[data-school] b{max-width:min(300px,34vw);overflow:hidden;text-overflow:ellipsis;white-space:nowrap;font-size:17px}''')
pre = ':root:root'   # the same shapes in every look
out.append(HOUSE.replace('&', pre))
out.append(':root[data-tongue] header.top::after{box-shadow:0 1px var(--line)}.tband{display:block;height:6px;margin:4px 0 8px;border-radius:3px;box-shadow:0 0 0 1px var(--line)}')
(ROOT / 'apps' / 'web' / 'assets' / 'css' / 'askolar.css').write_text('\n'.join(out) + '\n', encoding='utf-8', newline='\n')
import json
(ROOT / 'apps' / 'web' / 'assets' / 'js' / 'skins.js').write_text('/* Made by tools/build_skins.py: do not edit by hand. The looks an admin can choose (Admin → Site and branding). */\nSTEM.SKINS = ' + json.dumps(
  {k: {'name': s['name'], 'line': s['blurb'], 'theme': s['theme'], 'swatch': [s['brand'][0], s['yel'], s['navy'], s['red'] if k not in (DEFAULT, 'askolar', 'deepsea', 'glacier', 'evening') else s['ac'][0], s['bg'][0]]} for k, s in SKINS.items()}, indent=1) + ';\nSTEM.DEFAULT_SKIN = ' + json.dumps(ORDER[0]) + ';\n// colours by language: [name, colours in words, the band, accent by day, by night, spark]\nSTEM.TONGUES = ' + json.dumps({k: [t[0], t[1], band(t), *t[4:]] for k, t in TONGUES.items()}, indent=1) + ';\n', encoding='utf-8', newline='\n')
# the same looks for the phone app
def dart(c): return '0xFF' + (c[1:] if len(c) == 7 else ''.join(x * 2 for x in c[1:])).upper()
def q(s): return "'" + s.replace("'", "\\'") + "'"
rows = []
for k, s in SKINS.items():
    tone = lambda i: 'Tone(' + ', '.join(f'{n}: Color({dart(s[key][i])})' for n, key in [('page', 'bg'), ('ink', 'ink'), ('quiet', 'mut'), ('soft', 'surface'), ('card', 'panel'), ('line', 'line'), ('brand', 'brand'), ('brandInk', 'brandink'), ('accent', 'ac')]) + ')'
    rows.append(f"  Look({q(k)}, {q(s['name'])}, {q(s['blurb'])},\n      day: {tone(0)},\n      night: {tone(1)},\n      spark: Color({dart(s['yel'])}), onSpark: Color({dart(s['onyel'])}), warn: Color({dart(s['red'])})),")
(ROOT / 'apps' / 'mobile' / 'lib' / 'looks.dart').write_text("""/// Made by tools/build_skins.py: do not edit by hand. The looks a person or a school can choose, the same as on the website.
library;

import 'package:material_ui/material_ui.dart' show Color;

/// The colours of a look by day or by night.
class Tone {
  const Tone({required this.page, required this.ink, required this.quiet, required this.soft, required this.card, required this.line, required this.brand, required this.brandInk, required this.accent});
  final Color page, ink, quiet, soft, card, line, brand, brandInk, accent;
}

class Look {
  const Look(this.id, this.name, this.line, {required this.day, required this.night, required this.spark, required this.onSpark, required this.warn});
  final String id, name, line;
  final Tone day, night;
  final Color spark, onSpark, warn;
}

/// The first one is the look of Supademy itself.
const looks = <Look>[
""" + '\n'.join(rows) + '\n];\n\n/// Colours by language (the admin turns each on or off): the band, the accent by day and by night.\nconst tongues = <String, (List<Color>, Color, Color)>{\n' + ''.join(f"  {q(k)}: ([{', '.join(f'Color({dart(c)})' for c in t[2])}], Color({dart(t[4])}), Color({dart(t[5])})),\n" for k, t in TONGUES.items()) + '};\n', encoding='utf-8', newline='\n')
print('skins:', ', '.join(ORDER))
