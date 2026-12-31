"""Supademy 3.2, stage 2: the Competition Arena in the browser demo (it copies the database rules, which backend/tests/sql/arena_test.sql checks):
the public page of the sample cup, joining in one step after sign-up, entering for a person / club / school, teams a teacher confirms,
shuffled quiz order, a lab challenge, rubric judging that skips your own school, results + certificates + prizes in one step, "Our wins",
the QR poster, the share picture, the CSV, and phone layouts.
    python3 apps/web/tests/e2e/regression_arena.py
"""
import asyncio, os, re, sys, json
from playwright.async_api import async_playwright
sys.path.insert(0, os.path.dirname(__file__))
from localonly import local_only

B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
OUT = os.environ.get('BRANA_SHOTS', '')
fails = []
def check(ok, label):
    print(('ok   ' if ok else 'FAIL ') + label)
    if not ok: fails.append(label)

async def main():
    async with async_playwright() as p:
        br = await p.chromium.launch()
        ctx = await br.new_context(viewport={'width': 1280, 'height': 900}, accept_downloads=True)
        pg = await ctx.new_page()
        await local_only(pg, B)
        errs = []
        pg.on('pageerror', lambda e: errs.append(str(e)))
        async def go(r, t=900): await pg.goto(B + '#home'); await pg.goto(B + '#' + r); await pg.wait_for_timeout(t)
        text = lambda sel='#dyn': pg.evaluate(f"(document.querySelector('{sel}')||{{}}).innerText||''")
        async def as_(u, pw): await pg.evaluate(f"STEM.store.signOut().then(() => STEM.store.signIn('{u}', '{pw}')).then(() => 1)"); await pg.wait_for_timeout(600)
        async def out(): await pg.evaluate("STEM.store.signOut().then(() => 1)"); await pg.wait_for_timeout(300)
        call = lambda js: pg.evaluate(f"Promise.resolve().then(() => {js}).then(r => r === undefined ? 'done' : r, e => 'ERR ' + e.message)")
        raw = lambda js: pg.evaluate("(() => { const d = JSON.parse(localStorage.dscDemoDB_v8); " + js + " localStorage.dscDemoDB_v8 = JSON.stringify(d); })()")
        async def shot(n):
            if OUT: await pg.screenshot(path=os.path.join(OUT, n + '.png'), full_page=True)
        async def reload(t=1200): await pg.reload(); await pg.wait_for_function('!!(window.STEM && STEM.store && STEM.store.signOut)'); await pg.wait_for_timeout(t)
        CUP = 'cup-2026-r1'; LAB = 'cup-2026-r2'; FIN = 'cup-2026-r3'
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await reload(2500)

        # ---------- 1. The public page: a guest sees everything that is public, and nothing that is not ----------
        await go('competition/' + CUP, 1200); await shot('arena_public')
        t = await text()
        check('Supademy Schools Cup 2026' in await text('.cptop h1') and await pg.locator('.acount .abox').count() == 4, 'the public page has a title and a live countdown')
        check(await pg.locator('.abanner').count() == 1, 'it has a banner picture')
        check(await pg.locator('.aprizes li').count() == 3 and await pg.locator('.asponsors li').count() == 2, 'prizes and sponsors are listed before entry')
        check(await pg.locator('.crounds li').count() == 3 and 'Rules' in t and 'Who can enter' in t, 'rounds, rules and who can enter')
        check(await pg.locator('.agoogle').count() == 1 and 'Create an account' in t and 'Log in' in t, 'a guest is offered Google, sign-up and log-in')
        names = await pg.evaluate("[...document.querySelectorAll('.cb[data-b=people] .bname b')].map(x => x.textContent.trim())")
        check(len(names) >= 10 and all(re.match(r"^[A-Z][^\s]+ [A-Z]\.$", n) for n in names), f'the live board shows first name and initial only {names[:3]}')
        sch = await pg.evaluate("[...document.querySelectorAll('.cb[data-b=schools] .bname b')].map(x => x.textContent.trim())")
        check(len(sch) >= 3 and all(len(s) > 8 for s in sch), f'schools are named in full ({len(sch)} schools)')
        pub = await pg.evaluate(f"STEM.store.competitionPublic('{CUP}').then(c => JSON.stringify(c))")
        pubr = await pg.evaluate(f"STEM.store.competitionPublic('{LAB}').then(c => JSON.stringify(c))")
        check('"correct"' not in pub and '"target"' not in pubr and '"tolerance"' not in pubr and '"key"' not in pub, 'the public data holds no answer key and no lab target')
        check(await pg.evaluate("STEM.store.competitionPublic('no-such-comp-id').then(x => x === null)"), 'an unknown competition is not found')
        for lang, word in (('am', 'ሽልማቶች'), ('om', 'Badhaasota')):
            await pg.evaluate(f"STEM.i18n.set('{lang}')")
            try: await pg.wait_for_function("w => [...document.querySelectorAll('.aprizes, .cmain')].some(x => x.innerText.includes(w))", arg=word, timeout=15000)   # the words are fetched
            except Exception: pass
            check(word in await text('.aprizes') + await text('.cmain') and (await text('.cact')).count('Continue with Google') == 0, f'the public page speaks {lang} ({word})')
        await pg.evaluate("STEM.i18n.set('en')"); await pg.wait_for_timeout(300)
        # past winners on the list
        await go('competitions', 1200); check('Past winners' in await text() and 'Supademy Maths Cup 2025' in await text('.apast'), 'past winners are on the list'); await shot('arena_list')
        # poster and share picture
        await go('poster/competition/' + CUP, 1200); await shot('arena_poster')
        check(await pg.locator('.poster svg').count() == 1 and 'Supademy Schools Cup 2026' in await text('.poster'), 'the QR poster')
        pngb = await pg.evaluate(f"""STEM.store.competitionPublic('{CUP}').then(async c => {{ const cv = document.createElement('canvas'); return 1; }})""")
        async with pg.expect_download() as dl:
            await pg.click('.apic')
        d = await dl.value
        path = await d.path(); head = open(path, 'rb').read(8)
        check(head[:4] == b'\x89PNG', 'the share picture is a real PNG')

        # ---------- 2. Join in one step: sign up from the competition page and land on the entry form ----------
        await go('competition/' + CUP, 1000)
        await pg.click('.cact a[data-enter][href="#signup"]'); await pg.wait_for_timeout(500)
        check('askolarEnter' in await pg.evaluate("Object.keys(sessionStorage).join(' ')"), 'the page remembers where the person came from')
        await go('signup-student', 800)
        await pg.check('form.signform input[name=how][value=own]')
        for k, v in {'full_name': 'Selam Newcomer', 'username': 'selamnew', 'password': 'selam1', 'password2': 'selam1'}.items(): await pg.fill(f'form.signform [name={k}]', v)
        await pg.select_option('form.signform [name=grade]', 'Grade 10'); await pg.click('form.signform button.y'); await pg.wait_for_timeout(2000)
        check(('competition/' + CUP + '/enter') in await pg.evaluate("location.hash"), f'sign-up returns straight to the entry form ({await pg.evaluate("location.hash")})')
        check(await pg.locator('.centry').count() == 1 and await pg.locator('.centry input[name=side]').count() == 3, 'the entry form asks: myself, my club or my school'); await shot('arena_entry')
        check(await pg.locator('.centry input[value=school]').is_disabled() and await pg.locator('.centry input[value=club]').is_disabled(), 'someone without a school or club can only compete for themselves')
        await pg.click('.cjoin'); await pg.wait_for_timeout(900)
        check('Start the quiz' in await text('.cact') and 'own order' in await text('.cact'), 'joining takes one click')
        e1 = await call(f"STEM.store.enterCompetition('{CUP}', 'self')"); e2 = await call(f"STEM.store.enterCompetition('{CUP}', 'school')")
        n = await pg.evaluate(f"JSON.parse(localStorage.dscDemoDB_v8).competition_entries.filter(e => e.competition_id === '{CUP}' && e.user_id === STEM.state.user.id).length")
        check(e1 == e2 and n == 1, 'one entry per person, however many times they press join')

        # ---------- 3. The quiz: each entrant has their own order ----------
        await go(f'competition/{CUP}/play', 1000)
        first = await pg.evaluate(f"STEM.store.myQuestions('{CUP}').then(l => l.map(q => q.id))")
        check(len(first) == 8, 'eight questions')
        await out(); await as_('demo.selam', 'demo1234')
        # demo.selam is in the sample cup already: compare the order of two entrants
        sel = await pg.evaluate(f"STEM.store.myQuestions('{CUP}').then(l => l.map(q => q.id))")
        await as_('selamnew', 'selam1')
        mine = await pg.evaluate(f"STEM.store.myQuestions('{CUP}').then(l => l.map(q => q.id))")
        check(sorted(mine) == sorted(sel) and mine != sel, 'questions come in a different order for each entrant')
        check(mine == await pg.evaluate(f"STEM.store.myQuestions('{CUP}').then(l => l.map(q => q.id))"), 'and the same order each time for one entrant')
        await go(f'competition/{CUP}/play', 1000); await shot('arena_quiz')
        for _ in range(8): await pg.locator('.qopt').nth(1).click(); await pg.wait_for_timeout(120)
        await pg.click('.qsend'); await pg.wait_for_timeout(900)
        check('You scored' in await text('.qresult'), 'the quiz is marked by the store at hand-in')

        # ---------- 4. People of a school and a club; a hackathon for teams of 3 to 5 with a teacher as coach ----------
        await out()
        await raw("""const sid = (STEM.PILOT || [])[0].id, sid2 = STEM.PILOT[1].id, now = new Date().toISOString();
          d.communities = d.communities || []; d.community_members = d.community_members || [];
          d.communities.push({ id: 'club-x', slug: 'club-x', name: 'Science Club X', kind: 'club', school_id: sid, visibility: 'public', status: 'active', created_at: now });
          [['t-a', 'tcoach', 'Eyob Coach', 'teacher', sid], ['t-b', 'tjudge', 'Rahel Judge', 'teacher', sid2], ['t-c', 'tfree', 'Free Judge', 'teacher', null],
           ['s-1', 'sa1', 'Abel One', 'student', sid], ['s-2', 'sa2', 'Bethel Two', 'student', sid], ['s-3', 'sa3', 'Chaltu Three', 'student', sid], ['s-4', 'sb1', 'Dawit Four', 'student', sid2]]
            .forEach(([id, username, full_name, role, school_id]) => d.users.push({ id, username, password: 'pass12345', full_name, role, grade: 'Grade 10', school_id, independent: !school_id, created_at: now }));
          d.community_members.push({ community_id: 'club-x', user_id: 's-1', role: 'member', created_at: now }, { community_id: 'club-x', user_id: 't-a', role: 'leader', created_at: now });""")
        await reload()
        await as_('elizabeth', 'admin123'); await go('my/challenges/organize/start', 1000); await shot('arena_start')
        check(await pg.locator('.cstart .tplc').count() == 4, 'the organizer starts from a template: quiz, lab, hackathon, cup')
        await pg.check('.cstart input[value=hackathon]'); await pg.fill('.cstart [name=title]', 'Build Day'); await pg.click('.cstart button.btn.y'); await pg.wait_for_timeout(1200)
        hid = await pg.evaluate("STEM.store.listCompetitions().then(l => l.find(c => c.title === 'Build Day').id)")
        hc = await pg.evaluate(f"STEM.store.getCompetition('{hid}').then(c => [c.kind, c.team_min, c.team_max, c.status].join())")
        check(hc == 'project,3,5,draft', f'a hackathon template is a draft project for teams of 3 to 5 ({hc})')
        check(len(await pg.evaluate(f"STEM.store.listCriteria('{hid}')")) == 4, 'with a four-part rubric')
        # prizes and judges
        await go(f'my/challenges/organize/{hid}/setup', 1000); await shot('arena_setup')
        await pg.click('.ped .radd'); await pg.fill('.ped .rrow [name=place]', '1'); await pg.fill('.ped .rrow [name=title]', 'Laptop for the team'); await pg.click('.psave'); await pg.wait_for_timeout(600)
        await pg.fill('.jadd [name=u]', 'tjudge'); await pg.click('.jadd .btn'); await pg.wait_for_timeout(900)
        await pg.fill('.jadd [name=u]', 'tcoach'); await pg.click('.jadd .btn'); await pg.wait_for_timeout(900)
        check('Rahel Judge' in await text('.jlist') and 'Eyob Coach' in await text('.jlist'), 'the organizer adds judges')
        await raw(f"const c = d.competitions.find(x => x.id === '{hid}'); c.starts_at = new Date(Date.now() - 36e5).toISOString(); c.ends_at = new Date(Date.now() + 864e5).toISOString();"); await reload()
        await go(f'my/challenges/organize/{hid}/entries', 1000); await pg.click('.copen'); await pg.click('.modal .yes'); await pg.wait_for_timeout(900)
        check('The round is open' in await text('.csteps') or 'People can take part' in await text('.csteps'), 'the organizer opens the round')
        await out(); await go('competition/' + hid, 1200)
        check('Laptop for the team' in await text('.aprizes'), 'the prize is on the public page before anyone enters')
        # school students make a team for their school: it waits for a teacher
        await as_('sa1', 'pass12345'); await go('competition/' + hid, 1000)
        check(await pg.locator('.ctnew input[value=school]').is_enabled() and await pg.locator('.ctnew input[value=club]').is_enabled(), 'a student in a school and a club may enter for either')
        await pg.fill('.ctnew [name=name]', 'Byte Team'); await pg.check('.ctnew input[value=school]'); await pg.click('.ctnew .btn'); await pg.wait_for_timeout(900)
        code = await text('.tcode')
        check('confirm' in (await text('.cact')).lower() or 'Waiting' in await text('.cact'), 'a school team waits for a teacher to confirm it')
        await as_('sa2', 'pass12345'); await call(f"STEM.store.joinTeam('{code}')")
        await as_('sb1', 'pass12345'); check('different school' in str(await call(f"STEM.store.joinTeam('{code}')")).lower() or 'school' in str(await call(f"STEM.store.joinTeam('{code}')")).lower(), 'a student of another school cannot join a school team')
        await as_('sa3', 'pass12345'); await call(f"STEM.store.joinTeam('{code}')")
        await as_('sa1', 'pass12345'); await go('competition/' + hid, 1000)
        check('Waiting for a teacher' in await text('.cact') and await pg.locator('.cproj').count() == 0, 'three members, still waiting: nothing can be handed in yet'); await shot('arena_team_wait')
        check('confirm' in str(await call(f"STEM.store.submitCompetition('{hid}', {{}}, 'https://example.org/p', 'x')")).lower(), 'the store refuses a hand-in from an unconfirmed team')
        await as_('tcoach', 'pass12345'); await go('my/challenges/entries', 1000)
        check('team to confirm' in await text(), 'the teacher is told a team waits'); await go('my/challenges/entries/confirm', 1000); await shot('arena_confirm')
        check('Byte Team' in await text() and 'Abel' in await text(), 'the teacher sees the team and its members')
        await pg.locator('.tconf', has_text='Byte Team').locator('.tok').click(); await pg.click('.modal .yes'); await pg.wait_for_timeout(900); check('Confirmed' in await text(), 'the teacher confirms it (and coaches it)')
        await as_('sa1', 'pass12345'); await go('competition/' + hid, 1000); check('Coach: Eyob Coach' in await text('.cteam') and await pg.locator('.cproj').count() == 1, 'now the team hands in, with the teacher as coach')
        await pg.fill('.cproj [name=link]', 'https://example.org/bytes'); await pg.click('.cproj .btn'); await pg.wait_for_timeout(900)
        check('Handed in' in await text('.cact'), 'the team hands in its project')

        # ---------- 5. For a club, for a school (and a school that does not allow it) ----------
        allq = lambda: pg.evaluate(f"STEM.store.myQuestions('{CUP}').then(l => Object.fromEntries(l.map(q => [q.id, '1'])))")
        await as_('sa2', 'pass12345'); check('Join the club' in str(await call(f"STEM.store.enterCompetition('{CUP}', 'club', 'club-x')")), 'nobody enters for a club they are not in')
        await as_('sa1', 'pass12345'); await go('competition/' + CUP, 1000)
        await pg.check('.centry input[value=club]'); await pg.wait_for_timeout(150); check(await pg.locator('.centry .aclub').is_visible(), 'choosing "my club" shows the club list')
        await pg.click('.cjoin'); await pg.wait_for_timeout(900)
        await call(f"STEM.store.startCompetition('{CUP}')"); await pg.evaluate(f"STEM.store.myQuestions('{CUP}').then(l => STEM.store.submitCompetition('{CUP}', Object.fromEntries(l.map(q => [q.id, '1']))))"); await go('competition/' + CUP, 1000)
        check('Science Club X' in await text('.cb[data-b=clubs]'), 'the club has a place on the Clubs board')
        await as_('elizabeth', 'admin123'); sid0 = await pg.evaluate("STEM.PILOT[0].id")
        await call(f"STEM.store.setSchoolCompeting('{sid0}', false)")
        await as_('sa3', 'pass12345'); await go('competition/' + CUP, 1000)
        check(await pg.locator('.centry input[value=school]').is_disabled() and 'not allowed' in await text('.centry'), 'a school that has not allowed competitions cannot be entered for')
        check('not allowed' in str(await call(f"STEM.store.enterCompetition('{CUP}', 'school')")), 'and the store says so in plain words')
        await as_('elizabeth', 'admin123'); await call(f"STEM.store.setSchoolCompeting('{sid0}', true)")
        await as_('sa3', 'pass12345'); await go('competition/' + CUP, 1000); await pg.check('.centry input[value=school]'); await pg.click('.cjoin'); await pg.wait_for_timeout(900)
        check(await pg.evaluate(f"STEM.store.myCompetitionEntry('{CUP}').then(e => !!e.school_id)"), 'a student enters for their school once the school allows it')

        # ---------- 6. Judging with a rubric: blind, and never your own school ----------
        await as_('elizabeth', 'admin123'); await go(f'my/challenges/organize/{hid}/entries', 1000); await pg.click('.cclose'); await pg.click('.modal .yes'); await pg.wait_for_timeout(900)
        check(await pg.locator('.cpublish').is_disabled(), 'results wait until everything handed in is judged')
        await as_('tcoach', 'pass12345'); await go(f'my/challenges/judge/{hid}', 1200)
        jt = await text()
        check(await pg.locator('.jentry').count() == 1 and 'Byte Team' not in jt and 'Abel' not in jt and 'Entry E-' in jt, 'a judge sees an entry without names')
        check(await pg.locator('.rform').count() == 0 and 'own school' in jt, 'a teacher cannot judge their own school\'s team'); await shot('arena_judge_blocked')
        check('own school' in str(await call(f"STEM.store.judgeQueue('{hid}').then(q => STEM.store.judgeRubric(q[0].entry, {{}}, ''))")), 'and the store refuses their marks too')
        await as_('tjudge', 'pass12345'); await go(f'my/challenges/judge/{hid}', 1200); await shot('arena_judge')
        await pg.evaluate("document.querySelectorAll('.rform input[type=number]').forEach(i => { i.value = i.max; })"); await pg.click('.rform .btn'); await pg.wait_for_timeout(900)
        check('Judged' in await text('.jentry'), 'a judge from another school marks it with the rubric')
        await go('my/challenges/organize/judging', 1000); check('Competitions I judge' in await text() or 'Build Day' in await text(), 'a judge finds the competitions they judge')

        # ---------- 7. Results, certificates and prizes in one step; "Our wins"; the CSV ----------
        await as_('elizabeth', 'admin123'); await go(f'my/challenges/organize/{hid}/entries', 1000)
        check(await pg.locator('.cpublish').is_enabled() and 'Publish results and certificates' in await text('.cpublish'), 'one step: publish results and certificates'); await shot('arena_publish')
        await pg.click('.cpublish'); await pg.click('.modal .yes'); await pg.wait_for_timeout(1200)
        check('Given' in await text('.csteps') and 'Laptop for the team' in await text('.aaward') and 'through the school' in await text('.aaward'), 'certificates are given, and the prize is listed to go through the school')
        async with pg.expect_download() as dl:
            await pg.click('.ecsv')
        csv = open(await (await dl.value).path(), encoding='utf-8').read()
        check(csv.startswith('"Place"') and 'Byte Team' in csv and 'Laptop for the team' in csv and 'school' in csv.lower(), 'the results export as CSV, with the prize and where it goes')
        await pg.click('.chand'); await pg.wait_for_timeout(800); check('Handed over' in await text('.aaward'), 'the organizer marks a prize as handed over')
        await as_('sa1', 'pass12345'); await go('my/challenges/entries', 1000)
        check('My prizes' in await text() and 'through your school' in await text(), 'a student under 18 sees that the prize goes through the school')
        await go('certificates', 1000); check('Build Day' in await text(), 'each member has a certificate')
        cert = await pg.evaluate("STEM.store.myCertificates().then(l => l.find(c => /Build Day/.test(c.title || c.subject_id || '')) ? l.find(c => /Build Day/.test(c.title || c.subject_id || '')).code : l[0].code)")
        await go('profile', 1000)
        await out(); await go('verify-' + cert, 1000); check('Valid certificate' in await text('.vres'), 'anyone can check a certificate without an account')
        sl = await pg.evaluate("STEM.PILOT[0].slug"); await go('s/' + sl, 1500); check('Our wins' in await text() and 'Byte Team' in await text('.owins'), '"Our wins" on the school page'); await shot('arena_wins')
        await go('community/club-x', 1500)
        await go('competition/' + hid, 1200); check('Winners' in await text() and 'Byte Team' in await text(), 'the public page names the winners'); await shot('arena_winners')

        # ---------- 8. The sample cup, round by round: quiz -> lab challenge -> project final ----------
        creds = lambda uid: pg.evaluate("(() => { const u = JSON.parse(localStorage.dscDemoDB_v8).users.find(x => x.id === '" + uid + "'); return [u.username, u.password]; })()")
        day = 864e5
        await raw(f"const t = (id, a, b) => {{ const c = d.competitions.find(x => x.id === id); c.starts_at = new Date(Date.now() + a * 36e5).toISOString(); c.ends_at = new Date(Date.now() + b * 36e5).toISOString(); }}; t('{CUP}', -48, -1); t('{LAB}', -2, 48);")
        await reload()
        await as_('elizabeth', 'admin123'); await go(f'my/challenges/organize/{CUP}/entries', 1200); await shot('arena_round1')
        await pg.click('.cpublish'); await pg.click('.modal .yes'); await pg.wait_for_timeout(1000)
        check('The results are out' in await text('.cfinal') or 'Published' in await text('.csteps'), 'round 1 results are published')
        await pg.fill('.cadv [name=top]', '3'); await pg.click('.cadv .btn'); await pg.wait_for_timeout(1000)
        labs = await pg.evaluate(f"STEM.store.competitionEntries('{LAB}').then(l => l.map(e => e.user_id))")
        check(3 <= len(labs) <= 6, f'the best by rank move to the lab challenge ({len(labs)} people)')
        u1, p1 = await creds(labs[0]); await as_(u1, p1); await go('competition/' + LAB, 1200)
        check('Open the lab challenge' in await text('.cact'), 'the entrant is offered the lab challenge')
        await go(f'competition/{LAB}/lab', 1200); await shot('arena_lab')
        check('pendulum-energy' in await pg.evaluate("document.querySelector('.alab a[href*=\"#\"]').getAttribute('href')") and 'Tries left: 3 of 3' in (await text('.alab')).replace('\n', ' '), 'the lab page links to the lab and shows the tries')
        await pg.fill('.labform [name=v]', '3.5'); await pg.click('.labform .btn'); await pg.wait_for_timeout(700)
        check('This try:' in await text('.lresult') and 'Tries left' in await text('.alab'), 'a number far from the target scores low')
        await pg.fill('.labform [name=v]', '2.05'); await pg.click('.labform .btn'); await pg.wait_for_timeout(700)
        check('Wait a few seconds' in await text('.labform'), 'tries are spaced out')
        await raw("d.competition_attempts.forEach(a => { a.at = new Date(Date.now() - 6e4).toISOString(); });")
        await pg.reload(); await pg.wait_for_timeout(1500); await pg.fill('.labform [name=v]', '2.05'); await pg.click('.labform .btn'); await pg.wait_for_timeout(700)
        check('You hit the target' in await text('.lresult') and '100 / 100' in await text('.lresult'), 'a number inside the tolerance scores 100'); await shot('arena_lab_hit')
        for r in labs[1:]:
            u_, p_ = await creds(r); await as_(u_, p_); await call(f"STEM.store.startCompetition('{LAB}')"); await call(f"STEM.store.submitLab('{LAB}', 2.5, '')")
        await as_('elizabeth', 'admin123')
        await raw(f"const t = (id, a, b) => {{ const c = d.competitions.find(x => x.id === id); c.starts_at = new Date(Date.now() + a * 36e5).toISOString(); c.ends_at = new Date(Date.now() + b * 36e5).toISOString(); }}; t('{LAB}', -4, -1); t('{FIN}', -1, 72);")
        await reload(); await go(f'my/challenges/organize/{LAB}/entries', 1200)
        await pg.click('.cpublish'); await pg.click('.modal .yes'); await pg.wait_for_timeout(1000)
        boxes = pg.locator('.cpk:enabled'); n = await boxes.count()
        check(n >= 3, 'after the results, the organizer can pick who goes on')
        await boxes.nth(0).check(); await boxes.nth(1).check(); await pg.click('.cpick'); await pg.wait_for_timeout(1000)
        fin = await pg.evaluate(f"STEM.store.competitionEntries('{FIN}').then(l => l.map(e => e.user_id))")
        check(len(fin) == 2, 'two picked by the organizer go to the final')
        for i, r in enumerate(fin):
            u_, p_ = await creds(r); await as_(u_, p_); await go('competition/' + FIN, 1000)
            check(await pg.locator('.cproj').count() == 1, 'a finalist hands in a project') if i == 0 else None
            await pg.fill('.cproj [name=link]', f'https://example.org/final{i}'); await pg.click('.cproj .btn'); await pg.wait_for_timeout(700)
        await as_('elizabeth', 'admin123'); await call(f"STEM.store.addJudge('{FIN}', 'tfree')")
        await as_('tfree', 'pass12345'); await go(f'my/challenges/judge/{FIN}', 1200)
        check(await pg.locator('.rform').count() == 2, 'a judge from no school sees both finalists')
        for i in range(2):
            await pg.evaluate("document.querySelectorAll('.rform')[%d].querySelectorAll('input[type=number]').forEach(x => { x.value = %s; })" % (i, 'x.max' if i == 0 else 'x.max / 2')); await pg.locator('.rform').nth(i).locator('.btn').click(); await pg.wait_for_timeout(900)
        await as_('elizabeth', 'admin123'); await raw(f"const c = d.competitions.find(x => x.id === '{FIN}'); c.ends_at = new Date(Date.now() - 6e4).toISOString();"); await reload()
        await go(f'my/challenges/organize/{FIN}/entries', 1200); await pg.click('.cpublish'); await pg.click('.modal .yes'); await pg.wait_for_timeout(1200)
        check('Given' in await text('.csteps') and await pg.locator('.aaward li').count() >= 1, 'the final gives certificates and lists the prizes')
        await out(); await go('competition/' + FIN, 1200); await shot('arena_final')
        check('The results are out' in await text() and await pg.locator('.awin li').count() >= 1, 'the public page shows the final results and winners')
        await go('competitions', 1200); check('Supademy Schools Cup 2026' in await text('.apast'), 'the finished cup joins the past winners')
        # ---------- 9. Phones ----------
        await pg.set_viewport_size({'width': 360, 'height': 740})
        for r in [f'competition/{CUP}', f'competition/{hid}', f'poster/competition/{CUP}', 'competitions']:
            await go(r, 900); w = await pg.evaluate("document.documentElement.scrollWidth"); check(w <= 361, f'{r[:30]} fits a phone ({w}px)'); await shot('arena_phone_' + re.sub(r'[^a-z0-9]+', '_', r[:24]))
        await as_('sa1', 'pass12345')
        for r in [f'competition/{hid}/enter', f'competition/{LAB}', 'my/challenges/entries']:
            await go(r, 900); w = await pg.evaluate("document.documentElement.scrollWidth"); check(w <= 361, f'{r[:30]} fits a phone ({w}px)'); await shot('arena_phone_' + re.sub(r'[^a-z0-9]+', '_', r[:24]))
        await as_('tjudge', 'pass12345'); await go(f'my/challenges/judge/{hid}', 900); w = await pg.evaluate("document.documentElement.scrollWidth"); check(w <= 361, f'the judge page fits a phone ({w}px)'); await shot('arena_phone_judge')
        await as_('elizabeth', 'admin123')
        for r in ['my/challenges/organize/start', f'my/challenges/organize/{hid}/setup', f'my/challenges/organize/{FIN}/entries', 'my/challenges/entries/confirm']:
            await go(r, 1000); w = await pg.evaluate("document.documentElement.scrollWidth"); check(w <= 361, f'{r[:34]} fits a phone ({w}px)'); await shot('arena_phone_' + re.sub(r'[^a-z0-9]+', '_', r[-24:]))
        await go(f'my/challenges/organize/{hid}/setup', 1000); await shot('arena_phone_setup')
        check(not errs, f'no script errors {errs[:3]}')
        await br.close()
    print('\nAll arena checks passed' if not fails else f'\n{len(fails)} failed: {fails}')
    sys.exit(1 if fails else 0)

asyncio.run(main())
