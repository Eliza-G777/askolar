# Earlier phase test, kept as a regression check for Supademy. Run through apps/web/tests/e2e/run_all.py.
import os
import asyncio, json
from playwright.async_api import async_playwright
from localonly import local_only
from localonly import local_only
B=os.environ.get('BRANA_URL','http://localhost:8770/')
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch()
        ctx=await b.new_context(viewport={'width':1280,'height':900},service_workers='block',accept_downloads=True); await local_only(ctx, B); pg=await ctx.new_page(); errs=[]
        pg.on('pageerror',lambda e:errs.append('PAGEERR '+str(e)[:300])); pg.on('console',lambda m: errs.append('C '+m.text[:200]) if m.type=='error' and 'Failed to load' not in m.text else None)
        async def go(h,w=900): await pg.evaluate(f"location.hash='{h}'"); await pg.wait_for_timeout(w)
        async def login(u,pw='student123'):
            await go('login',600); await pg.fill('form.login input[name=u]',u); await pg.fill('form.login input[name=p]',pw); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(1200)
        async def logout(): await pg.evaluate("STEM.store.signOut()"); await pg.wait_for_timeout(500)
        await pg.goto(B); await pg.evaluate("localStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)
        # --- teacher creates challenges
        await login('teacher','teacher123')
        cid=await pg.evaluate("STEM.store.listClasses().then(c=>c[0].id)")
        await go('class-'+cid,1500); await pg.click('.tabs button[data-t=challenges]'); await pg.wait_for_timeout(1000)
        await pg.click('.newch'); await pg.wait_for_timeout(400); await pg.click('.modal .pre[data-i="0"]'); await pg.wait_for_timeout(200); await pg.click('.modal form button.y'); await pg.wait_for_timeout(1200)
        await pg.click('.newch'); await pg.wait_for_timeout(400)
        await pg.fill('.modal input[name=title]','Show the 3:1 ratio'); await pg.select_option('.modal select[name=lab_id]','genetics-lab'); await pg.select_option('.modal select[name=kind]','mission'); await pg.wait_for_timeout(300)
        print('missions offered:', await pg.evaluate("[...document.querySelectorAll('.modal select[name=target] option')].map(o=>o.value)"))
        await pg.select_option('.modal select[name=target]','mono'); await pg.fill('.modal input[name=badge]','Mendel Master'); await pg.click('.modal form button.y'); await pg.wait_for_timeout(1200)
        await pg.click('.newch'); await pg.wait_for_timeout(400); await pg.click('.modal .pre[data-i="2"]'); await pg.wait_for_timeout(200); await pg.click('.modal form button.y'); await pg.wait_for_timeout(1200)
        print('teacher challenges:', await pg.locator('.chcard').count())
        await logout()
        # --- student: number challenge
        await login('abebe'); await go('class-'+cid,1500); await pg.click('.tabs button[data-t=challenges]'); await pg.wait_for_timeout(1000)
        card=pg.locator('.chcard',has_text='volume of revolution')
        await card.locator('.ans').fill('0.5'); await card.locator('.sub').click(); await pg.wait_for_timeout(1200)
        card=pg.locator('.chcard',has_text='volume of revolution')
        await card.locator('.ans').fill('0.63'); await card.locator('.sub').click(); await pg.wait_for_timeout(1200)
        print('after correct:', (await pg.locator('.chcard',has_text='volume of revolution').inner_text())[:140].replace('\n',' | '))
        # --- mission challenge via genetics lab
        await go('genetics-lab',2000)
        await pg.evaluate("window.R=[...document.querySelectorAll('.klab')].find(x=>x.querySelector('.dna')); R.querySelectorAll('.kviews button')[1].click()"); await pg.wait_for_timeout(2500)
        print('badges after mission:', await pg.evaluate("STEM.store.myBadges().then(b=>b.map(x=>x.name))"))
        # --- lab report with snapshot + data
        await go('advanced-calculus',2000)
        art=pg.locator('article.sim#advanced-calculus')
        await art.locator('.lreport > summary').click(); await pg.wait_for_timeout(300)
        await art.locator('.rh').fill('If I spin y = x² the volume will be π/5.'); await art.locator('.rsnap').click(); await pg.wait_for_timeout(300)
        await art.locator('button.rec').click(); await pg.wait_for_timeout(200); await art.locator('.rdata').click(); await pg.wait_for_timeout(300)
        await art.locator('.rc').fill('Correct, V = 0.628.'); await art.locator('.rshare').check(); await art.locator('.rsave').click(); await pg.wait_for_timeout(800)
        reps=await pg.evaluate("STEM.store.listReports()"); print('reports:', len(reps), reps[0]['items'] if reps else None)
        await go('report-'+reps[0]['id'],1200); print('report page imgs:', await pg.locator('.reportdoc img').count(), 'tables:', await pg.locator('.reportdoc table').count())
        # hand in report for titration challenge (any lab allowed? preset lab titration) -> test via API
        r=await pg.evaluate(f"STEM.store.listChallenges('{cid}').then(cs=>cs.find(c=>c.kind==='report')).then(c=>STEM.store.submitChallenge(c.id,{{report_id:'{reps[0]['id']}'}}))"); print('handed in:', r)
        # --- profile + blog
        await go('profile',1500); await pg.fill('.cvform input[name=profession]','Future engineer'); await pg.fill('.cvform input[name=linkedin]','https://www.linkedin.com/in/abebe'); await pg.check('.cvform input[name=pub]'); await pg.click('.cvform button.y'); await pg.wait_for_timeout(800)
        async with pg.expect_download() as dl: await pg.click('.pexp')
        d=await dl.value; print('progress file:', d.suggested_filename)
        await go('write',1200); await pg.fill('.bform input[name=title]','My first circuit'); await pg.fill('.bform textarea[name=body]','## Why\nI wanted **150 Ω**.\n- two resistors\n- one battery'); await pg.fill('.bform input[name=tags]','physics, circuits'); await pg.click('.bform button.y'); await pg.wait_for_timeout(1200)
        print('post page h1:', await pg.inner_text('.post-full h1'), '| h3:', await pg.locator('.pbody h3').count(), '| bold:', await pg.locator('.pbody b').count())
        await go('u-abebe',1500); print('CV:', (await pg.inner_text('.cvpage'))[:400].replace('\n',' | '))
        await logout()
        # --- teacher marks report + grid
        await login('teacher','teacher123'); await go('class-'+cid,1500); await pg.click('.tabs button[data-t=challenges]'); await pg.wait_for_timeout(1200)
        print('grid row abebe:', (await pg.locator('.gradesheet tr',has_text='Abebe').inner_text()).replace('\t',' | '))
        await pg.click('.gradesheet .mk'); await pg.wait_for_timeout(600); await pg.click('.modal form button.y'); await pg.wait_for_timeout(1200)
        print('after mark:', (await pg.locator('.gradesheet tr',has_text='Abebe').inner_text()).replace('\t',' | '))
        await pg.screenshot(path='/tmp/p8_teacher.png', full_page=False)
        # like + comment blog
        await go('blog',1200); await pg.click('.bcard'); await pg.wait_for_timeout(1000); await pg.click('.likebtn'); await pg.wait_for_timeout(400); await pg.fill('.cform textarea','Great work!'); await pg.click('.cform button'); await pg.wait_for_timeout(1000)
        print('likes/comments:', await pg.inner_text('.likebtn'), await pg.locator('.pcom').count())
        await logout()
        # --- admin: CSV import + library
        await login('elizabeth','admin123'); await pg.evaluate("sessionStorage.setItem('dscAdminTab','users')"); await go('home',300); await go('admin',1500)
        await pg.click('.csvimp'); await pg.wait_for_timeout(400)
        code=await pg.evaluate(f"STEM.store.listClasses().then(c=>c[0].code)")
        await pg.fill('.modal .csvt', f'full_name,username,password,grade,class_code\nSara Alemu,,,Grade 9,{code}\n"Kebede, Jr",kebede.j,Pass1234,Grade 10,\n'); await pg.dispatch_event('.modal .csvt','input'); await pg.wait_for_timeout(200)
        print('csv preview:', await pg.inner_text('.modal .csvprev')); await pg.click('.modal .go'); await pg.wait_for_timeout(1500)
        print('slips:', await pg.evaluate("[...document.querySelectorAll('.modal')].map(m=>m.innerText.slice(0,200))"))
        await pg.keyboard.press('Escape'); await pg.evaluate("document.querySelectorAll('.modal').forEach(m=>m.remove())")
        print('members now:', await pg.evaluate(f"STEM.store.getClass('{cid}').then(d=>d.people.length)"))
        await go('library',1200); print('library cards:', await pg.locator('.libcard').count()); await pg.click('.libcard .ladd'); await pg.wait_for_timeout(800)
        print('embed labs:', await pg.evaluate("STEM.state.labs.filter(l=>l.kind==='embed').map(l=>l.id)"))
        await pg.click('.langbtn'); await pg.wait_for_timeout(600); await go('blog',1000); await pg.click('.langbtn'); await pg.wait_for_timeout(300)
        print('ERRORS', errs[:8]); await b.close()
asyncio.run(main())
