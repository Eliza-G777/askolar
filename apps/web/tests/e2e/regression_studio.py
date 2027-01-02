"""Supademy 3.2, stage 3: the Tutor Studio in the browser demo (it copies the database rules, which backend/tests/sql/studio_test.sql checks).
A tutor records a lesson (screen + microphone, with the red sign, pause and resume, trim marks), puts it in a course with a free preview,
adds a lab from the library, sets an introduction video, and starts a live class where "Show to class", the slides, the whiteboard and
low-bandwidth mode reach a student in a second window of the same browser. Also: the front door, the QR poster, who may open what, phone layouts.
    python3 apps/web/tests/e2e/regression_studio.py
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
        br = await p.chromium.launch(args=['--use-fake-ui-for-media-stream', '--use-fake-device-for-media-stream', '--auto-select-desktop-capture-source=Entire screen', '--auto-accept-this-tab-capture'])
        ctx = await br.new_context(viewport={'width': 1280, 'height': 900}, accept_downloads=True, permissions=['camera', 'microphone'])
        pg = await ctx.new_page()
        await local_only(pg, B)
        errs = []
        pg.on('pageerror', lambda e: errs.append(str(e)))
        async def go(r, t=900, page=None):
            q = page or pg; await q.goto(B + '#home'); await q.goto(B + '#' + r); await q.wait_for_timeout(t)
        text = lambda sel='#dyn', page=None: (page or pg).evaluate(f"(document.querySelector('{sel}')||{{}}).innerText||''")
        async def as_(u, pw, page=None):
            q = page or pg; await q.wait_for_function('window.STEM && STEM.store && STEM.state.labs.length'); await q.evaluate(f"STEM.store.signOut().then(() => STEM.store.signIn('{u}', '{pw}')).then(() => 1)"); await q.wait_for_timeout(600)
        call = lambda js, page=None: (page or pg).evaluate(f"Promise.resolve().then(() => {js}).then(r => r === undefined || r === null ? 'done' : r, e => 'ERR ' + e.message)")
        raw = lambda js: pg.evaluate("(() => { const d = JSON.parse(localStorage.dscDemoDB_v8); " + js + " localStorage.dscDemoDB_v8 = JSON.stringify(d); })()")
        over = lambda page=None: (page or pg).evaluate("document.documentElement.scrollWidth - innerWidth")
        shot = lambda n, page=None: (page or pg).screenshot(path=os.path.join(OUT, n), full_page=False) if OUT else asyncio.sleep(0)

        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear(); indexedDB.deleteDatabase('askolarStudio')"); await pg.reload(); await pg.wait_for_timeout(1500)
        await as_('mekdes', 'tutor123')
        cid = await pg.evaluate("STEM.store.tutorCourses().then(l => l[0].id)")
        lid = await pg.evaluate(f"STEM.store.getCourse('{cid}').then(d => d.lessons[0].id)")
        lid2 = await pg.evaluate(f"STEM.store.getCourse('{cid}').then(d => d.lessons[1].id)")
        await as_('abebe', 'student123'); abebe = await pg.evaluate("STEM.state.user.id")
        await call(f"STEM.store.askTutorCourse('{cid}', {{agree: true}})")
        await as_('mekdes', 'tutor123'); await call(f"STEM.store.setCoursePlace('{cid}', '{abebe}', 'active')")
        await raw(f"d.lessons.find(l => l.id === '{lid}').slides = '# Fractions\\n---\\n## Half\\n- one of two parts\\n---\\n## Quarter\\n- one of four parts'; d.lessons.find(l => l.id === '{lid}').title = 'Fractions, part 1';")
        await pg.reload(); await pg.wait_for_timeout(1200)
        lab = await pg.evaluate("STEM.state.labs[0].id"); lab2 = await pg.evaluate("STEM.state.labs[1].id")

        # ---------- who may use the studio ----------
        check(await call("STEM.store.studioRole()") is True, 'a listed tutor can use the studio')
        await as_('abebe', 'student123')
        check(await call("STEM.store.studioRole()") is False, 'a student cannot')
        check('ERR' in str(await call("STEM.store.uploadFile({kind: 'solo', blob: new Blob(['x'], {type: 'video/webm'})})")), 'a student cannot add files')
        await as_('mekdes', 'tutor123')

        # ---------- My studio ----------
        await go('my/tutors/studio', 1200); t = await text()
        check('My studio' in t and 'Record a lesson' in t and 'Add a video or PDF' in t, 'My studio opens with Record and Add')
        check('deleted after 30 days' in t, 'it says what happens to class recordings')
        check(await over() <= 0, 'no sideways scroll on My studio')
        await shot('studio_desktop_studio.png')

        # ---------- the recorder: screen + microphone, red sign, pause, resume, stop ----------
        await pg.click('.strecord'); await pg.wait_for_timeout(500)
        t = await text('.modal')
        check('Share my screen' in t and 'Record my voice' in t and 'Show my face' in t and 'red Recording sign' in t, 'the set-up asks for screen, voice and face, and says a red sign shows')
        await shot('studio_desktop_recorder.png')
        await pg.click('.recset button.y'); await pg.wait_for_timeout(2500)
        sign = await pg.evaluate("(() => { const s = document.getElementById('recsign'); return s && !s.hidden ? s.innerText : ''; })()")
        if 'Recording' not in sign:      # a browser that cannot share a screen records the camera and microphone
            print('note: screen sharing did not start here:', (await text('.modal'))[:120])
        check('Recording' in sign, 'the red Recording sign is on while recording')
        await go(lab, 1500)
        check(await pg.evaluate("!document.getElementById('recsign').hidden"), 'the sign stays while the tutor opens a lab')
        await shot('studio_desktop_recording_lab.png')
        await pg.click('#recsign .recpause'); await pg.wait_for_timeout(500)
        check('Paused' in await text('#recsign'), 'pause works')
        await pg.click('#recsign .recpause'); await pg.wait_for_timeout(1800)
        check('Recording' in await text('#recsign'), 'resume works')
        await pg.click('#recsign .recstop'); await pg.wait_for_timeout(1200)
        check(await pg.evaluate("document.getElementById('recsign').hidden"), 'the sign goes when it stops')
        t = await text('.modal')
        check('Where the lesson starts and ends' in t and 'a cut is not a delete' in t, 'after stopping: trim marks, with the honest note')
        await shot('studio_desktop_trim.png')
        secs = await pg.evaluate("+document.querySelector('.recrev [name=te]').value")
        await pg.fill('.recrev [name=ts]', '1'); await pg.fill('.recrev [name=title]', 'Fractions alone')
        await pg.select_option('.recrev [name=kind]', 'solo')
        await pg.click('.recrev button.y'); await pg.wait_for_timeout(1500)
        files = await call("STEM.store.myFiles()")
        solo = [f for f in files if f['kind'] == 'solo']
        check(len(solo) == 1 and solo[0]['title'] == 'Fractions alone' and solo[0]['trim_start'] == 1 and not solo[0]['published'] and solo[0]['size_bytes'] > 0, 'the recording is saved with its trim mark, not published')
        check(secs >= 2, 'it has a length (%ss)' % secs)

        # ---------- into a course with a free preview ----------
        fid = solo[0]['id']
        check('ERR' in str(await call(f"STEM.store.setFilePublished('{fid}', true)")), 'a file that is in no lecture cannot be published')
        await call(f"STEM.store.attachFile('{fid}', '{lid}')"); await call(f"STEM.store.setFilePublished('{fid}', true)")
        await go('course-edit-' + cid, 1800)
        li = pg.locator('.lhlec').first; await li.locator('.lhtog').click(); await pg.wait_for_timeout(500)
        check(await pg.locator('.stdtools .strecord').count() >= 1 and await pg.locator('.stdtools .stlib').count() >= 1, 'the lecture editor has Record and Add from the library')
        await li.locator('.stprev').check(); await pg.wait_for_timeout(700)
        check(await pg.evaluate(f"STEM.store.getCourse('{cid}').then(d => !!d.lessons.find(l => l.id === '{lid}').free_preview)"), 'the free preview is set')
        await li.locator('.stlib').click(); await pg.wait_for_timeout(700)
        check('Add from the library' in await text('.modal') and 'Lab or simulation' in await text('.modal'), 'the library lists labs and simulations')
        await shot('studio_desktop_library.png')
        await pg.fill('.lbq', 'a'); await pg.wait_for_timeout(500)
        await pg.locator('.stlist button[data-i]').first.click(); await pg.wait_for_timeout(700)
        await pg.keyboard.press('Escape')
        items = await call(f"STEM.store.lessonItems('{lid}')")
        check(isinstance(items, list) and len(items) == 1, 'a lab is added to the lecture from the library')
        check('ERR' in str(await call(f"STEM.store.addLessonItem('{lid}', {{kind: 'course', ref: '00000000-0000-4000-8000-000000000000'}})")), 'an unknown course cannot be added')
        # another tutor's course: only if its owner shared it
        other = await pg.evaluate("STEM.store.tutorCourses().then(l => l.length)")
        await raw(f"d.courses.push({{ id: 'c-other-1', title: 'Their algebra', published: true, tutor_id: 'someone-else', created_by: 'someone-else', shared_for_reuse: false, code: '', description: '', created_at: new Date().toISOString() }});")
        await pg.reload(); await pg.wait_for_timeout(1200)
        check('ERR' in str(await call(f"STEM.store.addLessonItem('{lid}', {{kind: 'course', ref: 'c-other-1'}})")), 'a course its owner did not share cannot be reused')
        await raw("d.courses.find(c => c.id === 'c-other-1').shared_for_reuse = true;"); await pg.reload(); await pg.wait_for_timeout(1200)
        check('ERR' not in str(await call(f"STEM.store.addLessonItem('{lid}', {{kind: 'course', ref: 'c-other-1', title: 'Their algebra'}})")), 'a shared course can')

        # ---------- front door: introduction, preview, share, poster ----------
        intro = await pg.evaluate("""(async () => { const b = new Blob([new Uint8Array(4000)], { type: 'video/webm' }); const id = await STEM.store.uploadFile({ kind: 'intro', blob: b, title: 'Hello from Mekdes', seconds: 30 }); await STEM.store.setTutorIntro(id); return id; })().then(x => x, e => 'ERR ' + e.message)""")
        check(not str(intro).startswith('ERR'), 'an introduction video is saved and set')
        await as_('mekdes', 'tutor123'); un = await pg.evaluate("STEM.state.user.username")
        await go('tutor/' + un, 1800); t = await text(); check('QR poster' in t and 'Copy the link' in t, 'the tutor finds the link and the poster on their own page')
        await pg.evaluate("STEM.store.signOut().then(() => 1)"); await pg.wait_for_timeout(300)
        await go('tutor/' + un, 1800); t = await text()
        check(await pg.locator('.tfintro').count() == 1 and await pg.locator('.tfintro video').count() == 1, 'a visitor sees the introduction video')
        check('Free preview lesson' in t and 'Fractions, part 1' in t, 'and the free preview lesson')
        check(await pg.locator('.tfprev video').count() == 1, 'with its recording')
        check(await pg.locator('.sharepage').is_visible() and 'QR poster' not in t, 'and one Share button')
        check(await over() <= 0, 'no sideways scroll on the front door')
        await shot('studio_desktop_front.png')
        await go('poster/tutor/' + un, 1200)
        check(await pg.locator('.poster svg').count() >= 1 and 'Scan to meet me' in await text(), 'the QR poster has a code')
        await shot('studio_desktop_poster.png')
        # a visitor cannot open files that are not public; a student of the course can open the published lesson file
        check(await call(f"STEM.store.fileUrl('{solo[0]['path']}')") is not None, 'the published lesson plays')
        await as_('abebe', 'student123'); await go(f'lesson-{cid}-{lid}', 1800); t = await text()
        check('Recordings and files' in t and 'Fractions alone' in t and 'In this lecture' in t, 'a student sees the recordings and files of the lecture')
        await shot('studio_desktop_lecture.png')

        # ---------- the live class: a second window ----------
        await as_('mekdes', 'tutor123'); await go(f'lesson-{cid}-{lid}', 1600)
        await pg.click('.clsstart'); await pg.wait_for_timeout(1500)
        check(await pg.locator('.stroomc').count() == 1 and await pg.locator('.stshow').count() == 1, 'the teacher\'s room has Show to class and the whiteboard')
        check('Supademy does not record the video call on its own' in await text('.clsroom'), 'the class page says what is recorded and what is not')
        st2 = await ctx.new_page(); await local_only(st2, B); st2err = []; st2.on('pageerror', lambda e: st2err.append(str(e)))
        await st2.goto(B); await st2.wait_for_timeout(1200); await as_('abebe', 'student123', st2)
        await go(f'lesson-{cid}-{lid}', 1500, st2)
        if await st2.locator('.clsjoin').count() == 0: print('DEBUG st2:', (await text('#dyn', st2))[:500], await st2.evaluate('STEM.state.user && STEM.state.user.username'), await st2.evaluate(f"STEM.store.getCourse('{cid}').then(d => 'ok', e => 'ERR ' + e.message)"), await st2.evaluate(f"JSON.stringify(JSON.parse(localStorage.dscDemoDB_v8).course_members.filter(m => m.course_id === '{cid}').map(m => [m.user_id.slice(0,5), m.status]))"), await st2.evaluate('location.hash'))
        await st2.click('.clsjoin'); await st2.wait_for_timeout(1500)
        check(await st2.locator('.stroomc').count() == 1 and await st2.locator('.stshow').count() == 0 and await st2.locator('.stbar').count() == 0, 'the student has the room but no teacher tools')
        # slides first
        await st2.wait_for_selector('.stslide', timeout=8000)
        check('Fractions' in await text('.stslide', st2), 'the student sees the teacher\'s slides')
        await pg.click('.stn'); await pg.wait_for_timeout(700)
        check('Half' in await text('.stslide', st2), 'the next slide reaches the student')
        await st2.click('.stp'); await st2.wait_for_timeout(300)
        check('Fractions' in await text('.stslide', st2) and await st2.locator('.stback').count() >= 1, 'the student can look around freely, and go back to the teacher')
        await st2.click('.stback'); await st2.wait_for_timeout(500)
        check('Half' in await text('.stslide', st2), 'and is with the teacher again')
        # show a lab
        await pg.click('.stshow'); await pg.wait_for_timeout(500)
        await pg.fill('.stq', STEM_TITLE := await pg.evaluate(f"STEM.state.labs.find(l => l.id === '{lab}').title")); await pg.wait_for_timeout(400)
        await shot('studio_desktop_show_picker.png')
        await pg.locator('.modal .stlist button').first.click(); await pg.wait_for_timeout(1500)
        src = await pg.evaluate("(document.querySelector('.stframe')||{}).src || ''")
        src2 = await st2.evaluate("(document.querySelector('.stframe')||{}).src || ''")
        check(src.endswith('#' + lab) and 'embed=1' in src, 'the teacher shows a lab on screen')
        check(src2 == src and src != '', 'Show to class opens the same lab on the student\'s screen')
        await st2.wait_for_timeout(800)
        emb = await st2.evaluate("(() => { const f = document.querySelector('.stframe'); try { return f.contentDocument.documentElement.className + '|' + getComputedStyle(f.contentDocument.querySelector('header.top')).display; } catch (e) { return 'ERR ' + e.message; } })()")
        check('embedded' in emb and emb.endswith('none'), 'the shown page has no menus around it (%s)' % emb)
        await shot('studio_desktop_show_class_student.png', st2)
        # whiteboard
        await pg.click('.stabs [data-k=board]'); await pg.wait_for_timeout(300)
        box = await pg.locator('.stboard').bounding_box()
        await pg.mouse.move(box['x'] + 100, box['y'] + 100); await pg.mouse.down(); await pg.mouse.move(box['x'] + 300, box['y'] + 160, steps=6); await pg.mouse.up()
        await pg.click('.tool[data-t=rect]'); await pg.mouse.move(box['x'] + 400, box['y'] + 200); await pg.mouse.down(); await pg.mouse.move(box['x'] + 600, box['y'] + 330, steps=4); await pg.mouse.up()
        await pg.wait_for_timeout(700)
        dark = lambda page: page.evaluate("(() => { const c = document.querySelector('.stboard'), g = c.getContext('2d'), d = g.getImageData(0, 0, c.width, c.height).data; let n = 0; for (let i = 0; i < d.length; i += 4) if (d[i] < 200) n++; return n; })()")
        check(await dark(pg) > 200, 'the teacher draws on the whiteboard')
        check(await dark(st2) > 200, 'the drawing reaches the student')
        await st2.click('.stabs [data-k=board]'); await st2.wait_for_timeout(300)
        check(await st2.locator('.stbar').count() == 0, 'the student cannot draw')
        await shot('studio_desktop_whiteboard_student.png', st2)
        await pg.click('.stclear'); await pg.wait_for_timeout(300); await pg.click('.modal .yes'); await pg.wait_for_timeout(600)
        check(await dark(st2) == 0, 'clear reaches the student')
        await pg.mouse.move(box['x'] + 50, box['y'] + 50); await pg.mouse.down(); await pg.mouse.move(box['x'] + 200, box['y'] + 90, steps=4); await pg.mouse.up(); await pg.wait_for_timeout(500)
        # low bandwidth
        await st2.check('.lowb'); await st2.wait_for_timeout(800)
        src3 = await st2.evaluate("(document.querySelector('.clsframe .clsout')||{}).href || ''")
        check('startAudioOnly=true' in src3 and 'startWithVideoMuted=true' in src3, 'low bandwidth turns the video off for that student')
        check('stframe' in await st2.evaluate("document.querySelector('.stscreen').innerHTML") , 'and the teacher\'s screen stays in step')
        await shot('studio_desktop_class_teacher.png')
        # a late student catches up by the teacher's repeated state
        st3 = await ctx.new_page(); await local_only(st3, B); await st3.goto(B); await st3.wait_for_timeout(1200); await as_('abebe', 'student123', st3)
        await go(f'lesson-{cid}-{lid}', 1400, st3); await st3.click('.clsjoin'); await st3.wait_for_timeout(6500)
        check(await st3.locator('.stframe').count() == 1 and await dark(st3) > 100, 'a student who comes late sees the lab and the whiteboard')
        await st3.close()
        # the board is saved when class ends
        await pg.click('.clsend'); await pg.wait_for_timeout(400); await pg.click('.modal .yes'); await pg.wait_for_timeout(1500)
        board = await call(f"STEM.store.lessonBoard('{lid}')")
        check(isinstance(board, list) and len(board) >= 1, 'the whiteboard is saved to the lecture when class ends (%s strokes)' % (len(board) if isinstance(board, list) else board))
        await as_('abebe', 'student123'); await go(f'lesson-{cid}-{lid}', 1500); await pg.click('.stdboard summary'); await pg.wait_for_timeout(500)
        check(await pg.locator('.stdboard canvas').count() == 1, 'and students can look at it afterwards')
        # the two windows are no longer in the same class
        await st2.close()

        # ---------- other people ----------
        await as_('hana', 'student123')
        check('ERR' in str(await call("STEM.store.uploadFile({kind: 'solo', blob: new Blob(['x'], {type: 'video/webm'})})")), 'another student cannot add files')
        check(await call(f"STEM.store.lessonBoard('{lid}')") in (None, 'done'), 'a person outside the course cannot read the whiteboard')

        # ---------- phone layouts ----------
        ph = await br.new_context(viewport={'width': 380, 'height': 800}, permissions=['camera', 'microphone']); pp = await ph.new_page(); await local_only(pp, B)
        await pp.goto(B); await pp.evaluate("localStorage.clear()"); await pp.reload(); await pp.wait_for_timeout(1200); await as_('mekdes', 'tutor123', pp)
        for r, n in [('my/tutors/studio', 'studio_phone_studio.png'), ('tutor/' + un, 'studio_phone_front.png'), (f'lesson-{cid}-{lid}', 'studio_phone_lecture.png'), ('poster/tutor/' + un, 'studio_phone_poster.png')]:
            await go(r, 1500, pp); check(await over(pp) <= 1, 'no sideways scroll on a phone: ' + r.split('/')[0]); await shot(n, pp)
        await ph.close()

        check(not errs and not st2err, 'no script errors' + (' ' + ' | '.join((errs + st2err)[:3]) if errs or st2err else ''))
        await br.close()
    print('\n%d failed' % len(fails) if fails else '\nAll studio checks passed')
    sys.exit(1 if fails else 0)

asyncio.run(main())
