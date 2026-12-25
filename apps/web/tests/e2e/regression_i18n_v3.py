"""Amharic and Afaan Oromoo text for the v3 screens (next action, trust badges, Focus mode, tutor courses, clubs, competitions) and for v3.1 (fees and payments, the live classroom).
    python3 apps/web/tests/e2e/regression_i18n_v3.py
"""
import asyncio, os, re, sys
from playwright.async_api import async_playwright
sys.path.insert(0, os.path.dirname(__file__))
from localonly import local_only

B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
fails = []
def check(ok, label):
    print(('ok   ' if ok else 'FAIL ') + label)
    if not ok: fails.append(label)

SAMPLES = ['Next', 'Answer them', 'Open administration', 'Link a child', 'Focus', 'Leave focus', 'Ask to join', 'Join a team',
           'Hand in', 'Results are out', 'Find a club', 'My courses', 'Welcome to the club!', 'Well done!',
           'Pay the tutor directly', 'Pay online', 'Fee unpaid', 'Waive the fee', 'I have paid', 'Live now', 'Join the class', 'Start the live class', 'End the class']
PATTERN = {'1 request to answer': r'\d', '3 requests to answer': r'3', '2 tutor profiles to check': r'2', '1 linked child': r'1', '2 linked children': r'2', '1 payment to confirm': r'1', '2 payments to confirm': r'2', '3 in the room': r'3'}
ENGLISH = re.compile(r'\b(the|your|you|and|for|with|are|is|to|Answer|Check|Families|Finish|profile|Open|Link|Join|Next|Checked|School|Public|Online|Place)\b')
def english(lang, v):  # Amharic uses its own script; Afaan Oromoo uses Latin letters, so look for English words
    return bool(re.search(r'[A-Za-z]{3,}', v)) if lang == 'am' else bool(ENGLISH.search(v))

async def main():
    async with async_playwright() as p:
        br = await p.chromium.launch()
        pg = await br.new_page(viewport={'width': 1280, 'height': 900})
        await local_only(pg, B)
        errs = []
        pg.on('pageerror', lambda e: errs.append(str(e)))
        async def as_(u, pw): await pg.evaluate(f"STEM.store.signOut().then(() => STEM.store.signIn('{u}', '{pw}')).then(() => 1)"); await pg.wait_for_timeout(600)
        for lang, name in (('am', 'Amharic'), ('om', 'Afaan Oromoo')):
            await pg.goto(B); await pg.wait_for_timeout(1500); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)
            await pg.evaluate(f"STEM.i18n.set('{lang}')"); await pg.wait_for_timeout(300)  # the app writes the language once it has started, so switch after that
            t = await pg.evaluate("s => STEM.i18n.t(s)", SAMPLES[0])
            for s in SAMPLES:
                v = await pg.evaluate("s => STEM.i18n.t(s)", s)
                if v == s: print('   debug', await pg.evaluate("[STEM.i18n.lang, localStorage.getItem('dscLang'), location.href, Object.keys(STEM.i18n.dict).length, Object.keys(STEM.i18n.dicts.om).length]"))
                check(bool(v) and v != s and not english(lang, v), f'{name}: "{s}" is translated')
            for s, digit in PATTERN.items():
                v = await pg.evaluate("s => STEM.i18n.t(s)", s)
                check(v != s and re.search(digit, v) is not None and not english(lang, v), f'{name}: "{s}" keeps its number and is translated')
            await as_('mekdes', 'tutor123'); await pg.goto(B + '#home'); await pg.goto(B + '#my/tutors'); await pg.wait_for_timeout(1500)
            nx = await pg.evaluate("(document.querySelector('.nexta')||{}).innerText||''")
            check(len(nx) > 0 and not english(lang, nx), f'{name}: the tutor next action reads in the language')
            cid = await pg.evaluate("STEM.store.tutorCourses().then(l => l[0].id)")
            await pg.goto(B + '#home'); await pg.goto(B + '#tutor-course/' + cid); await pg.wait_for_timeout(1500)
            tb = await pg.evaluate("[...document.querySelectorAll('.trustb')].map(e => e.innerText).join(' ')")
            check(len(tb) > 0 and not english(lang, tb), f'{name}: trust badges read in the language')
            ov = await pg.evaluate("document.documentElement.scrollWidth - innerWidth")
            check(ov <= 0, f'{name}: no sideways scroll on a tutor course')
        check(not errs, 'no script errors' + ('' if not errs else ': ' + '; '.join(errs[:2])))
        await br.close()
    print('\n%s' % ('FAILED: ' + '; '.join(fails) if fails else 'all checks passed'))
    sys.exit(1 if fails else 0)
asyncio.run(main())
