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
 # the main look: Classic blue (bright royal blue and gold) with the flag's thread, letter tiles and Bricolage headings
 'askolar': dict(name='Askolar', blurb='Soft chalk blue and gentle gold, easy on the eyes, with a green, yellow and red thread.', theme='#f8f9fb', serif=False, display=True, r='12px',
   bg=('#f8f9fb','#12161f'), ink=('#23304a','#e3e8f0'), mut=('#59657a','#9ca7b9'), surface=('#f0f3f8','#171d28'), card=('#f0f3f8','#1b2230'), line=('#dfe4ec','#2b3445'), glass=('#ffffff','#1d2533'),
   brand=('#35558a','#8faadb'), brandink=('#2f4b7c','#b3c6ea'), ac=('#4a6aa5','#9fb6e2'), soft=('#f3f5f9','#151b25'), panel=('#ffffff','#1a202c'), line2=('#e6eaf1','#262f3e'),
   yel='#e9be62', gold='#a8802c', red='#b8514a', navy='#2a3652', navy2='#374668', hero='#4a6aa5', foot='#232d42', onyel='#23293a',
   stripe='#4a9068 0 34%,#e4c566 34% 67%,#c4655c 67%', weave=FLAG, warm='35,48,74', glow='53,85,138'),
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
}
ORDER = list(SKINS)
def sel(k, extra=''): return f':root[data-skin={k}]{extra}'
def vars_(s, mode):
    i = 0 if mode == 'light' else 1
    v = {'bg': s['bg'][i], 'ink': s['ink'][i], 'mut': s['mut'][i], 'surface': s['surface'][i], 'card': s['card'][i], 'line': s['line'][i], 'glass': s['glass'][i], 'brand': s['brand'][i], 'brand-ink': s['brandink'][i],
         'ac': s['ac'][i], 'soft': s['soft'][i], 'panel': s['panel'][i], 'line2': s['line2'][i]}
    return ''.join(f'--{k}:{x};' for k, x in v.items())
out = ['/* Made by tools/build_skins.py: do not edit by hand. The looks of the site (skins), loaded last. The default is "askolar".',
       '   Only colours, type, corners and shadows change; layout and behaviour are the same in every skin. Amharic keeps its own sans-serif font.',
       '   Older phones without light-dark() get plain colours. */']
for k, s in SKINS.items():
    sels = [sel(k)] + ([':root:not([data-skin])'] if k == ORDER[0] else [])
    both = ','.join(sels)
    ld = ''.join(f'--{n}:light-dark({s[key][0]},{s[key][1]});' for n, key in [('bg','bg'),('ink','ink'),('mut','mut'),('surface','surface'),('card','card'),('line','line'),('glass','glass'),('brand','brand'),('brand-ink','brandink'),('ac','ac'),('soft','soft'),('panel','panel'),('line2','line2')])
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
.brand b,.bname b{font-family:var(--font-head);letter-spacing:-.01em}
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
.btn.y,.btn.on{background:var(--yel);color:var(--onyel)}
.btn.y:hover{filter:brightness(1.06)}
.btn:focus-visible,select:focus-visible,input:focus-visible,a:focus-visible,button:focus-visible{outline:3px solid var(--yel);outline-offset:2px}
.tabbar a[aria-current=page]{color:var(--brand-ink)}
/* the admin's look picker */
.skinpick{display:grid;grid-template-columns:repeat(auto-fit,minmax(210px,1fr));gap:12px}
.skinopt{display:grid;gap:8px;padding:12px;border:2px solid var(--line2);border-radius:16px;background:var(--panel);text-align:start;cursor:pointer;font:inherit;color:inherit}
.skinopt[aria-pressed=true]{border-color:var(--brand);box-shadow:0 0 0 3px color-mix(in srgb,var(--brand) 20%,transparent)}
.skinsw{display:flex;height:34px;border-radius:10px;overflow:hidden;border:1px solid var(--line2)}.skinsw i{flex:1}
.skinopt b{font-size:1rem}.skinopt small{color:var(--mut)}''')
# letter tiles and the home chart: every look has them
out.append('''/* Tiles: a product is a block of its own colour with its drawn icon and its name. */
.tile{display:grid;place-items:center;flex:none;width:52px;height:52px;border-radius:calc(var(--r) - 4px);background:var(--yel);color:var(--onyel)}
.tile svg{width:30px;height:30px;stroke-width:1.8}
.lkicker .lkicon.tile{width:52px;height:52px;border:0;background:var(--yel);color:var(--onyel);border-radius:calc(var(--r) - 4px);margin-inline-end:4px}
.chartrow{padding:4px max(5vw,16px) 0}
.chartrow+.lband{margin-top:20px}
.chart{display:grid;grid-template-columns:repeat(6,minmax(0,1fr));gap:8px;width:100%}
.chart a{display:flex;flex-direction:column;justify-content:space-between;gap:10px;min-height:92px;padding:12px;border-radius:var(--r);background:var(--panel);background-image:var(--grad);box-shadow:inset 0 0 0 1px var(--edge);color:var(--ink);text-decoration:none;min-width:0}
.chart a svg{width:34px;height:34px;fill:none;color:var(--brand);stroke:currentColor;stroke-width:1.6;stroke-linecap:round;stroke-linejoin:round}
.chart a b{font-size:clamp(.82rem,1.5vw,1rem);line-height:1.2;overflow-wrap:anywhere}
.chart a[hidden]{display:none}.chart a:hover{filter:brightness(1.08)}.chart a:active{transform:translateY(2px)}
/* each tile rises while the phone above shows its part */
.chart a{animation:lift 24s infinite}.chart a:nth-child(2){animation-delay:4s}.chart a:nth-child(3){animation-delay:8s}.chart a:nth-child(4){animation-delay:12s}.chart a:nth-child(5){animation-delay:16s}.chart a:nth-child(6){animation-delay:20s}
@keyframes lift{1%,17%{transform:translateY(-7px)}19%,100%{transform:none}}
.lhero.home:has(.psr:checked)+.chartrow a{animation:none}
.lhero.home:has(.device:hover)+.chartrow a{animation-play-state:paused}
@media(prefers-reduced-motion:reduce){.chart a{animation:none}}
@media (max-width:760px){.chart{grid-template-columns:repeat(3,minmax(0,1fr))}}''')
# the Askolar look's own shapes: ink borders instead of soft shadows, a key-like main button, headings in Bricolage
HOUSE = '''& h1,& h2,& .lsh h1,& .lsec h2,& .dhead h1,& .lhero h1{font-weight:800}
&:not(:lang(am)) h1,&:not(:lang(am)) h2{letter-spacing:-.018em}
& header.top{border-bottom:0}
& header.top::after{height:4px;margin-bottom:0}
& footer.site{border-top:4px solid;border-image:var(--weave) 1}
& .panel,& .card,& .dstat,& .lcard,& .subcard,& .pcard,& .ftile,& .lfeat,& .bkrow,& .tucard,& .lhcard,& .nextup,& .htile{border:1.5px solid var(--line);box-shadow:none}
& .btn{font-weight:650}
& .btn.y{box-shadow:0 3px 0 #b07a00}
& .btn.y:active{transform:translateY(2px);box-shadow:0 1px 0 #b07a00}
& .btn.y svg.i-arrow,& .lctas svg.i-arrow,& .hbtn svg.i-arrow{display:none}
& .chip2{border-radius:4px}
& .hhero{border-radius:var(--r)}
& .htile:hover{transform:none;box-shadow:none;border-color:var(--brand)}
& .tabbar a[aria-current=page]{color:var(--onyel);background:var(--yel);border-radius:6px}
& .tabbar a[aria-current=page] svg{stroke:var(--onyel);background:none}
& .lbar i{display:none}
& .lhero.home{background:var(--bg)}
& .lhero.home::before{display:none}
& .lhero.home h1{color:var(--brand);font-size:clamp(40px,6.4vw,76px);line-height:.98;max-width:12ch}
& .lhero.home .lkicker,& .lhero.home .llead,& .lhero.home .ltrust{color:var(--mut)}
& .lhero.home .lkicker{color:var(--ink)}
& .lhero.home .lam{color:var(--brand-ink)}
& .lhero.home .ltrust span::before{color:#0f7a3e}
& .lhero.home .btn.ghost{background:transparent;color:var(--ink);box-shadow:inset 0 0 0 1.5px var(--ink)}'''
pre = ':root:is([data-skin=askolar],:not([data-skin]))'
out.append(HOUSE.replace('&', pre))
(ROOT / 'apps' / 'web' / 'assets' / 'css' / 'askolar.css').write_text('\n'.join(out) + '\n', encoding='utf-8', newline='\n')
import json
(ROOT / 'apps' / 'web' / 'assets' / 'js' / 'skins.js').write_text('/* Made by tools/build_skins.py: do not edit by hand. The looks an admin can choose (Admin → Site and branding). */\nSTEM.SKINS = ' + json.dumps(
  {k: {'name': s['name'], 'line': s['blurb'], 'theme': s['theme'], 'swatch': [s['brand'][0], s['yel'], s['navy'], s['red'] if k != 'askolar' else s['ac'][0], s['bg'][0]]} for k, s in SKINS.items()}, indent=1) + ';\nSTEM.DEFAULT_SKIN = ' + json.dumps(ORDER[0]) + ';\n', encoding='utf-8', newline='\n')
print('skins:', ', '.join(ORDER))
