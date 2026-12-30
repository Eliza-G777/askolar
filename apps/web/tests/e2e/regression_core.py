# Earlier phase test, kept as a regression check for Supademy. Run through apps/web/tests/e2e/run_all.py.
import os
import asyncio, sys
from playwright.async_api import async_playwright
from localonly import local_only
B=os.environ.get('BRANA_URL','http://localhost:8770/')
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch()
        ctx=await b.new_context(viewport={'width':1400,'height':900})
        await local_only(ctx, B)
        pg=await ctx.new_page()
        errs=[]
        pg.on('pageerror',lambda e:errs.append('PAGEERR '+str(e)))
        pg.on('console',lambda m:errs.append('CONSOLE '+m.text) if m.type=='error' and 'TUNNEL' not in m.text and 'fonts' not in m.text else None)
        async def go(h,wait=900):
            await pg.evaluate(f"location.hash='{h}'"); await pg.wait_for_timeout(wait)
        async def shot(n): await pg.screenshot(path=f'/tmp/e_{n}.png',full_page=True)
        await pg.goto(B); await pg.wait_for_timeout(1200); await shot('home')
        # student login
        await go('login'); await pg.click('.quick[data-u=abebe]'); await pg.wait_for_timeout(1200)
        print('after login hash', await pg.evaluate('location.hash'))
        await shot('dash_student')
        await go('chemistry',1500); await shot('chem_student')
        # simulate progress via store
        await pg.evaluate("""(async()=>{for(const lab of STEM.state.labs.filter(x=>x.subject_id==='chemistry')){const l=lab.id;for(let i=0;i<3;i++) await STEM.store.trackLab(l,'chemistry',lab.kind,60,10)}})()""")
        await go('exams'); await shot('exams_student')
        # take chemistry exam: answer all correctly? we don't know; choose option idx by known demo: [2,1,1,0,0]
        ex=await pg.evaluate("(async()=>{const e=(await STEM.store.listExams()).find(x=>x.title==='Chemistry basics');return e.id})()")
        await go('exam-'+ex); await pg.click('.go'); await pg.wait_for_timeout(400)
        for i,a in enumerate([2,1,1,0,0]):
            await pg.click(f'.paper li:nth-child({i+1}) .opt:nth-child({a+1})')
        await shot('exam_taking')
        await pg.click('.submit'); await pg.wait_for_timeout(1000); await shot('exam_result')
        print('result', await pg.inner_text('.result .big'))
        await go('dashboard',1200); await shot('dash_student2')
        await go('certificates',1200); await shot('certs')
        cid=await pg.evaluate("(async()=>{const c=await STEM.store.myCertificates();return c.map(x=>x.id+'|'+x.level+'|'+x.code)})()")
        print('certs',cid)
        await go('cert-'+cid[0].split('|')[0],1000); await shot('cert_view')
        code=cid[-1].split('|')[2]
        # logout, verify
        await pg.click('#acctBtn .acctb'); await pg.click('#acctBtn .acctout'); await pg.wait_for_timeout(600)
        await go('verify'); await pg.fill('input[name=c]',code); await pg.click('#dyn form button'); await pg.wait_for_timeout(500)
        print('verify:', (await pg.inner_text('.vres'))[:80])
        # teacher
        await go('login'); await pg.click('.quick[data-u=teacher]'); await pg.wait_for_timeout(1200); await shot('dash_teacher')
        await go('students',1200); await shot('students')
        await pg.click('.add'); await pg.fill('.modal .nm','Tigist Bekele, Grade 9\nSamuel Haile'); await pg.click('.modal .go'); await pg.wait_for_timeout(800)
        await shot('slips'); print('slips', await pg.locator('.slip').count())
        await pg.keyboard.press('Escape')
        await go('edit-new',1000)
        await pg.fill('form.editor input[name=title]','Maths test'); await pg.select_option('form.editor select[name=subject_id]','math')
        await pg.click('.imp'); await pg.fill('.modal .pt','What is 2+2?\n3\n*4\n5\n\nsin 90 degrees?\n0\n*1\n-1'); await pg.click('.modal .a'); await pg.wait_for_timeout(300)
        await pg.check('form.editor input[name=published]')
        await shot('editor'); await pg.click('.save'); await pg.wait_for_timeout(900)
        print('after save', await pg.evaluate('location.hash'))
        await go('exams',1000); await shot('builder')
        await go('results-'+ex,1000); await shot('results')
        sid=await pg.evaluate("(async()=>(await STEM.store.listProfiles()).find(p=>p.username==='abebe').id)()")
        await go('student-'+sid,1200); await shot('student_report')
        await go('admin',900); await shot('teacher_admin')
        await pg.click('#acctBtn .acctb'); await pg.click('#acctBtn .acctout'); await pg.wait_for_timeout(500)
        # admin
        await go('login'); await pg.click('.quick[data-u=elizabeth]'); await pg.wait_for_timeout(1200)
        await go('admin',1000); await shot('admin_labs')
        await pg.click('.tabbody .add'); await pg.fill('.modal input[name=title]','GeoGebra sine explorer'); await pg.select_option('.modal select[name=subject_id]','math'); await pg.fill('.modal input[name=embed_url]','https://www.geogebra.org/material/iframe/id/abc'); await pg.click('.modal .btn.y'); await pg.wait_for_timeout(900)
        await pg.click('.tabs button[data-t=subjects]'); await pg.wait_for_timeout(600); await pg.click('.tabbody .add'); await pg.fill('.modal input[name=name]','Earth science'); await pg.fill('.modal textarea[name=description]','Forces, motion and energy.'); await pg.click('.modal .btn.y'); await pg.wait_for_timeout(900); await shot('admin_subjects')
        await pg.click('.tabs button[data-t=users]'); await pg.wait_for_timeout(700); await shot('admin_users')
        await pg.click('.tabs button[data-t=news]'); await pg.wait_for_timeout(600); await pg.click('.tabbody .add'); await pg.fill('.modal input[name=title]','Exam on Friday'); await pg.fill('.modal textarea[name=body]','Maths test in room 4.'); await pg.click('.modal .btn.y'); await pg.wait_for_timeout(700)
        await go('earth-science',1000); await shot('physics')
        await go('math',1500); await shot('math_admin')
        await go('home',1000); await shot('home_admin')
        print('nav', await pg.inner_text('#nav'))
        print('ERRORS', errs)
        # mobile
        m=await b.new_page(viewport={'width':380,'height':800})
        await local_only(m, B)
        await m.goto(B+'#login'); await m.wait_for_timeout(800); await m.click('.quick[data-u=abebe]'); await m.wait_for_timeout(1200)
        await m.screenshot(path='/tmp/e_m_dash.png',full_page=True)
        print('mobile width', await m.evaluate('document.documentElement.scrollWidth'))
        await b.close()
asyncio.run(main())
