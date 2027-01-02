"""3.1.1 polish: every icon draws, every label reads, in English, Amharic and Afaan Oromoo; buttons are readable; the header name never spills;
maths shows clean f, f', f'' and polynomials; loading screens are skeletons; the Site Admin hub; the demo sample data.
    python3 apps/web/tests/e2e/regression_polish.py
"""
import asyncio, os, sys
from playwright.async_api import async_playwright
sys.path.insert(0, os.path.dirname(__file__))
from localonly import local_only

B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
fails = []
def check(ok, label):
    print(('ok   ' if ok else 'FAIL ') + label)
    if not ok: fails.append(label)

# An icon "draws" when its path has real geometry: the fallback dot is 'M12 12h.01' (10 characters)
PROBE = """(root) => [...root.querySelectorAll('svg.ico, svg.picon')].filter(s => !s.closest('[hidden]')).map(s => {
  const d = (s.querySelector('path') || {getAttribute: () => ''}).getAttribute('d') || '';
  const host = s.closest('a, button, .pmrow, .pcard, .sitem') || s.parentElement;
  const label = ((host && host.innerText) || '').trim().split('\\n')[0];
  return {d, label, w: s.getBoundingClientRect().width};
})"""

def bad_icons(rows):
    return [r['label'] or '(no label)' for r in rows if len(r['d']) < 12 or r['w'] < 10]

async def main():
    async with async_playwright() as p:
        br = await p.chromium.launch()
        pg = await br.new_page(viewport={'width': 1280, 'height': 900})
        await local_only(pg, B)
        errs = []
        pg.on('pageerror', lambda e: errs.append(str(e)))
        async def fresh():
            await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1400)
            lang = await pg.evaluate("STEM.i18n.lang")
            if lang != 'en':  # the language of an earlier part must not leak into this one
                print('   (language was still', lang, 'after a reset: set back to English)'); await pg.evaluate("STEM.i18n.set('en')"); await pg.wait_for_timeout(300)
        async def as_(u, pw):
            await pg.evaluate(f"STEM.store.signOut().then(() => STEM.store.signIn('{u}', '{pw}')).then(() => 1)"); await pg.wait_for_timeout(600)

        # ---------- 1. icons and labels on product cards, mega-menus, the switcher and the left rail, in three languages ----------
        for lang, name in (('en', 'English'), ('am', 'Amharic'), ('om', 'Afaan Oromoo')):
            await fresh()
            if lang != 'en':
                await pg.evaluate(f"STEM.i18n.set('{lang}')"); await pg.wait_for_timeout(300)
            # the home page no longer lists the product cards (they are on each product's page): draw the same six here
            await pg.evaluate("() => { let b = document.getElementById('cardProbe'); if (!b) { b = document.createElement('div'); b.id = 'cardProbe'; b.className = 'pcards'; document.body.appendChild(b); } b.innerHTML = STEM.productCards(); }")
            await pg.wait_for_timeout(200)
            cards = await pg.evaluate(PROBE, await pg.evaluate_handle("document.getElementById('cardProbe')"))
            check(len(cards) == 6 and not bad_icons(cards), f'{name}: the six product cards each draw an icon (bad: {bad_icons(cards)})')
            check(len({c['d'] for c in cards}) == 6, f'{name}: the six product cards use six different icons')
            labels = await pg.evaluate("[...document.querySelectorAll('#cardProbe .pcard b')].map(b => b.innerText.trim())")
            check(len(labels) == 6 and all(labels), f'{name}: every product card has a label {labels}')
            for who, role in ((None, 'guest'), (('abebe', 'student123'), 'student'), (('teacher', 'teacher123'), 'teacher'), (('mekdes', 'tutor123'), 'tutor'), (('elizabeth', 'admin123'), 'admin')):
                if who: await as_(*who)
                html = await pg.evaluate("() => ['academy','studio','tutors','challenges','school'].map(id => STEM.productMenu(id))")
                await pg.evaluate("h => { let b = document.getElementById('menuProbe'); if (!b) { b = document.createElement('div'); b.id = 'menuProbe'; b.style.cssText = 'position:absolute;left:0;top:0;width:700px'; document.body.appendChild(b); } b.innerHTML = h.join(''); }", html)
                rows = await pg.evaluate(PROBE, await pg.evaluate_handle("document.getElementById('menuProbe')"))
                check(len(rows) >= 10 and not bad_icons(rows), f'{name}, {role}: every mega-menu row draws an icon ({len(rows)} rows, bad: {bad_icons(rows)})')
                texts = await pg.evaluate("[...document.querySelectorAll('#menuProbe .pmrow')].map(r => [r.querySelector('b').innerText.trim(), r.querySelector('small').innerText.trim()])")
                check(texts and all(a and b for a, b in texts), f'{name}, {role}: every mega-menu row has a title and a line')
                dups = await pg.evaluate("""() => [...document.querySelectorAll('#menuProbe .pmlist')].flatMap(l => { const seen = {}, out = [];
                  l.querySelectorAll('.pmrow').forEach(r => { const d = r.querySelector('.pmi svg path').getAttribute('d'); (seen[d] = seen[d] || []).push(r.querySelector('b').innerText.trim()); });
                  Object.values(seen).forEach(v => { if (v.length > 1) out.push(v.join(' + ')); }); return out; })""")
                check(not dups, f'{name}, {role}: no two rows of one menu share an icon (shared: {dups})')
                tut = await pg.evaluate("""() => { const r = [...document.querySelectorAll('#menuProbe .pmrow')].filter(r => /Tutor|tutoring/i.test(r.querySelector('b').innerText) || r.getAttribute('href').includes('tutors'));
                  return r.map(x => x.querySelector('.pmi svg path').getAttribute('d')) }""")
                search = await pg.evaluate("STEM.UI_ICONS.search")
                check(all(d != search for d in tut), f'{name}, {role}: Tutors does not reuse the search icon')
            await pg.evaluate("(document.getElementById('menuProbe') || {remove(){}}).remove()")
            await as_('abebe', 'student123'); await pg.goto(B + '#my/academy'); await pg.wait_for_timeout(1000)
            if lang != 'en':
                await pg.evaluate(f"STEM.i18n.set('{lang}')"); await pg.wait_for_timeout(300)
            await pg.evaluate("document.querySelector('.appside .sidego').style.display = 'block'")   # shown on phones only; its icons are checked too
            rail = await pg.evaluate(PROBE, await pg.evaluate_handle("document.querySelector('.appside')"))
            check(len(rail) >= 8 and not bad_icons(rail), f'{name}: every left-rail item draws an icon ({len(rail)} items, bad: {bad_icons(rail)})')
            await pg.click('.pswitch'); await pg.wait_for_timeout(300)
            sw = await pg.evaluate(PROBE, await pg.evaluate_handle("document.querySelector('.ppanel')"))
            check(len(sw) >= 4 and not bad_icons(sw), f'{name}: every product-switcher card draws an icon ({len(sw)}, bad: {bad_icons(sw)})')
            sl = await pg.evaluate("[...document.querySelectorAll('.ppanel a')].map(a => a.innerText.trim())")
            check(sl and all(sl), f'{name}: every product-switcher card has a label')
            await pg.keyboard.press('Escape')

        # ---------- 2. contrast, the header name, menus above the page, maths ----------
        LUM = """(rgb) => { const f = c => { c /= 255; return c <= .03928 ? c / 12.92 : ((c + .055) / 1.055) ** 2.4; }; return .2126 * f(rgb[0]) + .7152 * f(rgb[1]) + .0722 * f(rgb[2]); }"""
        CONTRAST = """([a, b]) => { const L = %s; const x = L(a), y = L(b); return (Math.max(x, y) + .05) / (Math.min(x, y) + .05); }""" % LUM
        PARSE = """(c) => { const m = c.match(/rgba?\\(([^)]+)\\)/); if (m) return m[1].split(/[ ,\\/]+/).slice(0, 3).map(Number);
          const k = c.match(/color\\(srgb ([^)]+)\\)/); return k ? k[1].split(' ').slice(0, 3).map(v => Math.round(+v * 255)) : null; }"""
        await fresh()
        cta = await pg.evaluate("() => { const b = document.querySelector('#heroCtas .btn.y'); const s = getComputedStyle(b); return [s.color, s.backgroundColor]; }")
        ratio = await pg.evaluate("([pairs, parse, contrast]) => { const P = eval(parse), C = eval(contrast); return C(pairs.map(P)); }", [cta, PARSE, CONTRAST])
        check(ratio >= 4.5, f'the main call-to-action has readable text ({ratio:.1f} to 1 on {cta[1]})')
        await as_('elizabeth', 'admin123')
        pill = await pg.evaluate("() => { const b = document.querySelector('#acctBtn .btn'); const s = getComputedStyle(b); return [s.color, s.backgroundColor]; }")
        ratio = await pg.evaluate("([pairs, parse, contrast]) => { const P = eval(parse), C = eval(contrast); return C(pairs.map(P)); }", [pill, PARSE, CONTRAST])
        check(ratio >= 4.5, f'the name button in the top bar has readable text ({ratio:.1f} to 1)')
        # a long name and a school chip must fit the top bar at every common width
        await as_('teacher', 'teacher123')
        await pg.evaluate("() => { STEM.state.user.full_name = 'Elizabethanna Genetu-Wolde Haile'; STEM.renderNav(); }")
        for w in (1024, 1100, 1280, 1440):
            await pg.set_viewport_size({'width': w, 'height': 900}); await pg.wait_for_timeout(250)
            m = await pg.evaluate("""() => { const a = document.querySelector('#acctBtn'), b = a.querySelector('.btn'), h = document.querySelector('header.top');
              const r = a.getBoundingClientRect(), br = b.getBoundingClientRect(); return {right: r.right, vw: innerWidth, over: document.documentElement.scrollWidth - innerWidth, bw: br.width, bsw: b.scrollWidth, ell: getComputedStyle(b).textOverflow, title: b.getAttribute('title') || b.textContent}; }""")
            check(m['right'] <= m['vw'] + 0.5 and m['over'] <= 0, f"{w}px: the name button stays inside the top bar (right edge {m['right']:.0f} of {m['vw']})")
            check(m['ell'] == 'ellipsis', f'{w}px: a long name shortens with an ellipsis instead of being cut')
        await pg.set_viewport_size({'width': 1280, 'height': 900})
        await pg.evaluate("() => { STEM.state.user.full_name = 'Teacher Demo'; STEM.renderNav(); }")

        # the subject banners: white text on a deep colour, on every subject
        for subj in ('math', 'physics', 'chemistry', 'biology', 'coding'):
            await pg.goto(B + '#' + subj); await pg.wait_for_timeout(900)
            r = await pg.evaluate("""([parse, contrast]) => { const P = eval(parse), C = eval(contrast), b = document.querySelector('.subhero'); if (!b) return null;
              const s = getComputedStyle(b), fg = P(getComputedStyle(b.querySelector('h2')).color), muted = P(getComputedStyle(b.querySelector('.subhead p:not(.am):not(.subtag), p:not(.am):not(.subtag)')).color);
              const cols = (s.backgroundImage.match(/(?:rgb\\([^)]*\\)|color\\(srgb [^)]*\\))/g) || []).map(P).filter(Boolean);
              // a flat banner is its background colour; a layered one is checked at every stop, under a soft white glow (12 percent)
              const lift = c => c.map(v => Math.round(v * .88 + 255 * .12)), seen = cols.length ? cols.map(lift) : [P(s.backgroundColor)];
              const worst = Math.min(...seen.map(c => C([fg, c])), ...seen.map(c => C([muted, c])));
              return {worst, n: seen.filter(Boolean).length, pad: parseFloat(s.paddingLeft), left: b.querySelector('h2').getBoundingClientRect().left}; }""", [PARSE, CONTRAST])
            check(r is not None and r['n'] >= 1 and r['worst'] >= 4.5, f"{subj} banner: white text reads on every part of the colour ({r and round(r['worst'], 1)} to 1)")
            check(r is not None and r['left'] >= 14, f"{subj} banner: the text does not touch the screen edge (left {r and round(r['left'])}px)")
        chips = await pg.evaluate("""() => [...document.querySelectorAll('.subhero .branchbar button')].map(b => { const s = getComputedStyle(b); return [b.className, s.color, s.backgroundColor]; })""")
        await pg.goto(B + '#math'); await pg.wait_for_timeout(900)
        on = await pg.evaluate("() => { const b = document.querySelector('.subhero .branchbar button.on'); const s = getComputedStyle(b); return [s.color, s.backgroundColor]; }")
        ratio = await pg.evaluate("([pairs, parse, contrast]) => { const P = eval(parse), C = eval(contrast); return C(pairs.map(P)); }", [on, PARSE, CONTRAST])
        check(ratio >= 4.5, f'the chosen topic chip reads ({ratio:.1f} to 1)')

        # a menu opens above everything beside the page, at several widths
        for w in (1024, 1280, 1440):
            await pg.set_viewport_size({'width': w, 'height': 900}); await fresh()
            for pid in ('academy', 'tutors', 'challenges', 'school'):
                await pg.evaluate(r"""p => { document.querySelector('.pdd[data-p="' + p + '"] .ddchev').click(); }""", pid)
                try: await pg.wait_for_function(r"""p => { const m = document.querySelector('.pdd[data-p="' + p + '"] .ddmenu'); return m && !m.hidden && m.getBoundingClientRect().width > 100; }""", arg=pid, timeout=3000)
                except Exception: pass
                await pg.wait_for_timeout(250)
                hit = await pg.evaluate(r"""p => { const m = document.querySelector('.pdd[data-p="' + p + '"] .ddmenu'); if (!m || m.hidden) return 'not open'; const dbgx = ' expanded=' + document.querySelector('.pdd[data-p="' + p + '"] .ddchev').getAttribute('aria-expanded') + ' disp=' + getComputedStyle(m).display + ' navdisp=' + getComputedStyle(document.getElementById('nav')).display; const r = m.getBoundingClientRect();
                  const pts = [[.1, .1], [.9, .1], [.1, .9], [.9, .9], [.5, .5]].map(([x, y]) => document.elementFromPoint(r.left + r.width * x, r.top + r.height * y));
                  const bad = pts.filter(e => !e || !m.contains(e)); return bad.length ? 'covered by ' + bad.map(e => e && (e.className || e.tagName)).join(', ') + ' rect ' + [r.left, r.top, r.width, r.height].map(Math.round) + ' user ' + (STEM.state.user ? STEM.state.user.role : 'guest') + ' vw ' + innerWidth + dbgx : (r.right <= innerWidth && r.left >= 0 ? 'ok' : 'off screen'); }""", pid)
                check(hit == 'ok', f'{w}px: the {pid} menu is fully on top and on screen ({hit})')
                await pg.keyboard.press('Escape')
        await pg.set_viewport_size({'width': 1280, 'height': 900})

        # maths: one set of symbols and clean formulas
        await fresh(); await pg.goto(B + '#calculus-motion'); await pg.wait_for_timeout(1200)
        shows = await pg.evaluate("""async () => { const el = document.querySelector('.fshow'); const out = {}; const sel = document.querySelector('.fn');
          for (const k of ['poly', 'sine', 'exp', 'rat']) { sel.value = k; sel.dispatchEvent(new Event('change', { bubbles: true })); sel.dispatchEvent(new Event('input', { bubbles: true })); await new Promise(r => setTimeout(r, 250)); out[k] = el.textContent; } return out; }""")
        print('   formulas:', shows)
        import re as _re
        check(not any(_re.search(r'(^|[ (])0x|\+ 0\b|\+ -|− -|\b1x|\b1·', t) for t in shows.values()), 'no formula shows 0x, + 0, + -, 1x or 1·')
        check(all(t.startswith('f(x) = ') for t in shows.values()), 'every formula starts with f(x) =')
        sym = await pg.evaluate("document.body.innerText")
        check("f'" not in sym and 'f″' in sym and 'f′' in sym, "the calculus lab writes f′ and f″, never f' or f''")
        poly = await pg.evaluate("[[-1, 0, 3, 0], [1, 0, 0, 0], [0, 0, 0, 0], [0, 2, -1, 0.5], [0, 0, 0, 7], [-2, 1, 0, -3]].map(c => STEM.kit.poly(c))")
        check(poly == ['−x³ + 3x', 'x³', '0', '2x² − x + 0.5', '7', '−2x³ + x² − 3'], f'polynomials print cleanly: {poly}')

        # ---------- 3. loading screens are skeletons, and a slow one offers a retry ----------
        await fresh(); await as_('teacher', 'teacher123')
        await pg.goto(B + '#my/labs/teach'); await pg.wait_for_timeout(1200)
        bare = await pg.evaluate("[...document.querySelectorAll('p.empty, p.note')].filter(p => /^Loading/.test(p.textContent.trim())).map(p => p.outerHTML.slice(0, 90) + ' in ' + (p.parentElement.className || p.parentElement.tagName))")
        check(not bare, f'no bare "Loading…" paragraph is left on a loaded page {bare}')
        hold = await pg.evaluate("""async () => { // hold a page in its loading state, as a slow network would
          const orig = STEM.store.myClasses; const stall = new Promise(() => {}); STEM.store.myClasses = () => stall; STEM.store.listClasses = () => stall; STEM.store.classes = () => stall;
          const box = document.createElement('div'); box.id = 'skprobe'; box.innerHTML = STEM.ui.loading; document.body.appendChild(box);
          const s = box.querySelector('.skel'); return {role: s.getAttribute('role'), busy: s.getAttribute('aria-busy'), bars: s.querySelectorAll('.skbar').length, sr: s.querySelector('.sr').textContent, slowHidden: s.querySelector('.skslow').hidden, text: s.textContent.trim().slice(0, 20)}; }""")
        check(hold['role'] == 'status' and hold['busy'] == 'true' and hold['bars'] >= 3, f'the loading state is a skeleton with {hold["bars"]} bars, announced as a status')
        check(hold['sr'] == 'Loading…', 'a screen reader still hears "Loading…"')
        check(hold['slowHidden'], 'the retry line stays hidden at first')
        await pg.evaluate("STEM.ui.slowMs = 300"); await pg.wait_for_timeout(2600)
        shown = await pg.evaluate("() => { const s = document.querySelector('#skprobe .skslow'); return !s.hidden && !!s.querySelector('button') && s.textContent.includes('taking longer'); }")
        check(shown, 'on a slow network the skeleton says so and offers Try again')
        await pg.evaluate("document.getElementById('skprobe').remove(); STEM.ui.slowMs = 8000")
        for lang, name in (('am', 'Amharic'), ('om', 'Afaan Oromoo')):
            await pg.evaluate(f"STEM.i18n.set('{lang}')"); await pg.wait_for_timeout(300)
            t = await pg.evaluate("[STEM.i18n.t('Loading…'), STEM.i18n.t('Try again'), STEM.i18n.t('This page is taking longer than usual. The internet may be slow.')]")
            check(all(t) and t[0] != 'Loading…' and t[1] != 'Try again' and not t[2].startswith('This page'), f'{name}: the loading and retry text is translated {t[:2]}')
        await pg.evaluate("STEM.i18n.set('en')")

        # ---------- 4. the Site Admin hub, the school context, and who may reach it ----------
        await fresh(); await as_('elizabeth', 'admin123')
        await pg.goto(B + '#my/admin'); await pg.wait_for_timeout(1500)
        cards = await pg.evaluate("""() => [...document.querySelectorAll('.hubcard')].map(a => ({k: a.dataset.hub, t: a.querySelector('b').innerText.trim(), href: a.getAttribute('href'), d: (a.querySelector('svg path') || {getAttribute: () => ''}).getAttribute('d'), off: a.classList.contains('off')}))""")
        WANT = ['users', 'schools', 'tutors', 'courses', 'competitions', 'classes', 'notices', 'products', 'brand', 'setup']
        check([c['k'] for c in cards] == WANT, f"the hub lists Users, Schools, Tutors, Courses, Competitions, Classes, Notices, Products, Site and branding, Setup check ({[c['k'] for c in cards]})")
        check(all(c['t'] and c['href'] and len(c['d']) >= 12 for c in cards), 'every hub card has a title, a link and a drawn icon')
        check(len({c['d'] for c in cards}) == len(cards), 'every hub card has its own icon')
        opts = await pg.evaluate("[...document.querySelectorAll('#hubSchool option')].map(o => [o.value, o.textContent])")
        check(len(opts) >= 2 and opts[0][0] == '', f'the school context bar offers the whole site and {len(opts) - 1} schools')
        rail = await pg.evaluate("[...document.querySelectorAll('.appside .sitem')].map(a => a.innerText.trim())")
        check(all(x in rail for x in ('Courses', 'Competitions', 'Classes', 'Users', 'Schools', 'Tutors', 'Notices', 'Products', 'Site and branding', 'Setup check')), f'the Administration menu lists every hub place ({rail})')
        sid = opts[1][0] if len(opts) > 1 else None
        if sid:
            await pg.select_option('#hubSchool', sid); await pg.wait_for_timeout(1200)
            st = await pg.evaluate("""() => ({m: !!(STEM.state.mySchool && STEM.state.mySchool.managing), hash: location.hash, off: [...document.querySelectorAll('.hubcard.off')].map(a => a.dataset.hub), users: document.querySelector('[data-hub=users]').getAttribute('href'), sel: document.getElementById('hubSchool').value})""")
            check(st['m'] and st['hash'] == '#my/admin' and st['sel'] == sid, 'choosing a school sets the context and keeps you on the hub')
            check(st['users'] == '#my/school/people' and st['off'] == ['tutors', 'products', 'setup'], f"with a school chosen, cards open its pages and the site-wide ones are greyed ({st['users']}, {st['off']})")
            await pg.select_option('#hubSchool', ''); await pg.wait_for_timeout(1200)
            st = await pg.evaluate("({m: !!(STEM.state.mySchool && STEM.state.mySchool.managing), off: document.querySelectorAll('.hubcard.off').length, users: document.querySelector('[data-hub=users]').getAttribute('href')})")
            check(not st['m'] and st['off'] == 0 and st['users'] == '#my/admin/users', 'choosing "Whole site" returns to site-wide pages')
        # nobody else reaches the site-wide pages, and a non-admin cannot set a school context
        for who, role in ((('abebe', 'student123'), 'student'), (('teacher', 'teacher123'), 'teacher'), (('mekdes', 'tutor123'), 'tutor')):
            await as_(*who)
            leaks = []
            for route in ('my/admin', 'my/admin/tutors', 'my/admin/users', 'my/admin/products', 'my/admin/brand', 'my/admin/payments'):
                await pg.goto(B + '#home'); await pg.goto(B + '#' + route); await pg.wait_for_timeout(700)
                n = await pg.evaluate("document.querySelectorAll('.hubcard, #hubSchool, .agf, .alist, .treq, .tabs[role=tablist] button[data-f]').length")
                if n: leaks.append(route)
            check(not leaks, f'{role}: no site-wide control appears on the Administration pages (leaks: {leaks})')
            r = await pg.evaluate("""async () => { const id = (await STEM.store.listSchools(true))[0].id; const sc = await STEM.manageSchool(id, true); return {sc: sc, managing: !!(STEM.state.mySchool && STEM.state.mySchool.managing)}; }""")
            check(r['sc'] is None and not r['managing'], f'{role}: the school context switch does nothing for an account that is not the Supademy team')
            prods = await pg.evaluate(r"""() => [...document.querySelectorAll('#nav a, .appside a, #acct a, #appDrawer a, .drawer a')].filter(a => /#my\/admin/.test(a.getAttribute('href') || '') && a.getClientRects().length > 0).map(a => a.getAttribute('href'))""")
            check(not prods, f'{role}: no visible link to Administration ({prods})')
        await pg.evaluate("STEM.store.signOut()"); await pg.wait_for_timeout(300)
        await pg.goto(B + '#my/admin/tutors'); await pg.wait_for_timeout(900)
        check('login' in await pg.evaluate("location.hash"), 'a visitor who is not logged in is sent to the login page')

        # ---------- 5. Administration → Tutors: tabs, the official-ID rule, starter texts, a clean save ----------
        await fresh(); await as_('elizabeth', 'admin123')
        await pg.goto(B + '#my/admin/tutors'); await pg.wait_for_timeout(1500)
        tabs = await pg.evaluate("[...document.querySelectorAll('.tabs [data-f]')].map(b => b.firstChild.textContent.trim())")
        check(tabs == ['Waiting', 'Listed', 'Needs changes', 'Paused', 'Drafts'], f'the five status tabs are kept {tabs}')
        head = await pg.evaluate("document.querySelector('.phead, .dhead, h1, h2') ? document.body.innerText : ''")
        check('official ID' in head and 'Never write an ID number here' in head, 'the official-ID rule is still the first thing on the page')
        starter = await pg.evaluate("({box: !!document.querySelector('.starterbox'), li: document.querySelectorAll('.starterbox li').length, chips: [...document.querySelectorAll('.agf .tstate')].map(c => c.textContent), btn: document.querySelector('.sv2').disabled})")
        check(starter['box'] and starter['li'] == 3 and starter['chips'] == ['Starter text', 'Starter text'], f'the starter-text warning is three short lines, and each text says it is a starter ({starter})')
        await pg.evaluate("window.__ta = document.querySelector('[name=family_rules]')")
        await pg.fill('[name=family_rules]', 'Always book sessions through Supademy. A parent may be present. Report anything that worries you.')
        st = await pg.evaluate("({msg: document.querySelector('.agf .formmsg').textContent, undo: !document.querySelector('.undo').disabled, save: !document.querySelector('.sv2').disabled})")
        check(st['msg'] == 'Unsaved changes' and st['undo'] and st['save'], f'an edit shows "Unsaved changes" and turns Undo on ({st})')
        await pg.click('.undo')
        v = await pg.evaluate("document.querySelector('[name=family_rules]').value")
        check('Always book sessions' not in v, 'Undo puts the text back')
        await pg.fill('[name=family_rules]', 'Always book sessions through Supademy. A parent may be present. Report anything that worries you.')
        await pg.fill('[name=tutor_agreement]', '')
        await pg.click('.sv2'); await pg.wait_for_timeout(300)
        check('need some words' in await pg.evaluate("document.querySelector('.agf .formmsg').textContent"), 'an empty text is refused with a plain message')
        await pg.evaluate("document.querySelector('[name=tutor_agreement]').value = 'I teach honestly, keep to Supademy rules and never ask a child for private contact.'")
        await pg.click('.sv2'); await pg.wait_for_timeout(700)
        done = await pg.evaluate("""async () => ({msg: document.querySelector('.agf .formmsg').textContent, same: window.__ta === document.querySelector('[name=family_rules]'), box: !!document.querySelector('.starterbox'),
          chips: [...document.querySelectorAll('.agf .tstate')].map(c => c.textContent), save: document.querySelector('.sv2').disabled, saved: await STEM.store.tutorRules()})""")
        check(done['msg'] == 'Saved just now' and done['same'], 'a save is said next to the button and the page does not redraw')
        check(not done['box'] and done['chips'] == ['Saved by you', 'Saved by you'] and done['save'], 'the starter warning goes away after the first save, and Save waits for the next change')
        check(done['saved']['starter'] is False and 'never ask a child' in done['saved']['tutor_agreement'], 'the new texts are what the store holds')
        await pg.fill('[name=tutor_agreement]', 'I teach honestly and keep to every Supademy rule.')
        await pg.click('.sv2'); await pg.wait_for_timeout(400)
        ask = await pg.evaluate("(document.querySelector('.modal .lead') || {}).textContent || ''")
        check('every tutor to accept it again' in ask, 'changing a saved agreement asks first, because tutors must accept it again')
        await pg.click('.modal .yes'); await pg.wait_for_timeout(600)
        ver = await pg.evaluate("STEM.store.tutorRules().then(r => r.version)")
        check(ver >= 2, f'and the version goes up so they do ({ver})')

        # ---------- 6. demo sample data: loads, reloads without copies, resets, stays inside its schools, never reaches the live file ----------
        await fresh()
        COUNT = """() => { const d = STEM.store._space.db(); const ids = new Set(STEM.PILOT.map(x => x.id)); const sc = r => ids.has(r.school_id);
          const cids = new Set((d.competitions || []).filter(sc).map(c => c.id)); const k = x => (d[x] || []);
          return {users: k('users').filter(u => u.is_demo).length, classes: k('classes').filter(sc).length, comps: cids.size, q: k('competition_questions').filter(r => cids.has(r.competition_id)).length,
            keys: k('competition_keys').filter(r => k('competition_questions').some(q => q.id === r.question_id && cids.has(q.competition_id))).length, teams: k('competition_teams').filter(r => cids.has(r.competition_id)).length,
            entries: k('competition_entries').filter(r => cids.has(r.competition_id)).length, guard: k('guardianships').length, tutors: k('tutor_profiles').filter(r => (k('users').find(u => u.id === r.user_id) || {}).is_demo).length}; }"""
        c0 = await pg.evaluate(COUNT)
        # 19 = 15 school people + 4 people without a school in the sample cup
        check(c0['classes'] == 2 and c0['comps'] == 3 and c0['teams'] == 1 and c0['guard'] >= 2 and c0['users'] == 19 and c0['tutors'] == 1, f'the sample data loads with the app: {c0}')
        demo = await pg.evaluate("""() => { const d = STEM.store._space.db(); const ids = new Set(STEM.PILOT.map(x => x.id)); return {
          comps: d.competitions.filter(c => ids.has(c.school_id)).map(c => [c.title, c.visibility]), classes: d.classes.filter(c => ids.has(c.school_id)).map(c => c.name),
          people: d.users.filter(u => u.is_demo).map(u => [u.username, u.full_name, u.role]) }; }""")
        check(demo['comps'] and all(t.startswith('Demo ') and v == 'school' for t, v in demo['comps']), f"every sample competition says Demo and is for its own school only ({demo['comps']})")
        check(all(n.startswith('Demo ') for n in demo['classes']), 'every sample class says Demo')
        roles = {r for _, _, r in demo['people']}
        check({'student', 'teacher', 'parent', 'tutor', 'admin'} <= roles and all('Demo' in f for _, f, _ in demo['people']), f'the sample people cover students, teachers, parents, a tutor and the Supademy team, each marked Demo ({sorted(roles)})')
        for _ in range(2):
            await pg.evaluate("STEM.store.reloadSamples()"); await pg.wait_for_timeout(300)
        c1 = await pg.evaluate(COUNT)
        check(c1 == c0, f'loading the sample data again adds no copy ({[k for k in c0 if c0[k] != c1[k]]})')
        await pg.evaluate("STEM.store.resetDemo()"); await pg.wait_for_timeout(2500)
        c2 = await pg.evaluate(COUNT)
        check(c2 == c0, f'a demo reset puts the sample data back ({[k for k in c0 if c0[k] != c2[k]]} differ: {c2})')
        # who sees what (the app's own example tutors come back when the page loads again, as they always did after a reset)
        await pg.reload(); await pg.wait_for_timeout(1500)
        await as_('demo.liya', 'demo1234')
        seen = await pg.evaluate("STEM.store.listCompetitions().then(l => l.map(c => c.title).filter(t => t.startsWith('Demo ')))")
        check(len(seen) == 2 and all('Tana' in t for t in seen), f"a Tana student sees the two Tana rounds and no other school's ({seen})")
        await as_('demo.hermela', 'demo1234')
        seen = await pg.evaluate("STEM.store.listCompetitions().then(l => l.map(c => c.title).filter(t => t.startsWith('Demo ')))")
        check(seen == ['Demo Entoto Build-a-solution Challenge'], f"an Entoto student sees only Entoto's ({seen})")
        await as_('mekdes', 'tutor123')
        seen = await pg.evaluate("STEM.store.listCompetitions().then(l => l.map(c => c.title).filter(t => t.startsWith('Demo ')))")
        check(seen == [], 'a person outside the demo schools sees no demo competition')
        await pg.evaluate("STEM.store.signOut()"); await pg.wait_for_timeout(300)
        seen = await pg.evaluate("STEM.store.listCompetitions().then(l => l.map(c => c.title).filter(t => t.startsWith('Demo ')))")
        check(seen == [], 'a visitor sees no demo competition')
        await as_('demo.tigist', 'demo1234'); await pg.goto(B + '#home'); await pg.goto(B + '#my/family'); await pg.wait_for_timeout(1200)
        fam = await pg.evaluate("document.body.innerText")
        check('Liya' in fam and 'Natnael' not in fam, 'the demo parent sees their own child and no other')
        await as_('demo.platform', 'demo1234'); await pg.goto(B + '#home'); await pg.goto(B + '#my/admin'); await pg.wait_for_timeout(1500)
        panel = await pg.evaluate("({hub: document.querySelectorAll('.hubcard').length, sample: !!document.querySelector('.reloadsamples'), badge: !!document.querySelector('.demotag')})")
        check(panel['hub'] == 10 and panel['sample'] and panel['badge'], f'the demo Supademy-team account opens the hub, with the Demo sample data panel and its badge ({panel})')
        await pg.click('.reloadsamples'); await pg.wait_for_timeout(1000)
        check(await pg.evaluate(COUNT) == c0, 'the Reload button changes nothing when nothing has changed')
        await as_('demo.tutor', 'demo1234')
        prof = await pg.evaluate("(() => { const d = STEM.store._space.db(); const u = d.users.find(x => x.username === 'demo.tutor'); const p = d.tutor_profiles.find(t => t.user_id === u.id); return p ? [p.status, p.id_checked, u.role] : null; })()")
        own = await pg.evaluate("STEM.store.tutorCourses().then(l => l.length)")
        check(own >= 1, f"the sample tutor does not take over the app's own example tutor and its course ({own} open course)")
        check(prof == ['approved', True, 'tutor'], f'the demo tutor has a checked profile in the browser demo ({prof})')
        # the live loader gets the schools only
        import pathlib
        root = pathlib.Path(__file__).resolve().parents[4]   # the repository
        live = (root / 'backend/supabase/demo/load_demo_schools.sql').read_text(encoding='utf-8')
        check('demo.platform' not in live and 'demo.tutor' not in live and 'Meseret' not in live, 'the file for a live database leaves out the browser-only tutor and Supademy-team account')
        check(live.lstrip().startswith('-- ====') and 'Nothing runs this file by itself' in live and 'begin;' in live, 'the live file is still a hand-run, all-or-nothing script')

        check(not errs, 'no script errors' + ('' if not errs else ': ' + '; '.join(errs[:2])))
        await br.close()
    print('\n%s' % ('FAILED: ' + '; '.join(fails) if fails else 'all checks passed'))
    sys.exit(1 if fails else 0)
asyncio.run(main())
