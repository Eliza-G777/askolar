# Earlier phase test, kept as a regression check for Supademy. Run through apps/web/tests/e2e/run_all.py.
import os
import asyncio
from playwright.async_api import async_playwright
from localonly import local_only
from localonly import local_only
B=os.environ.get('BRANA_URL','http://localhost:8770/')
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch(); ctx=await b.new_context(viewport={'width':1400,'height':950}, service_workers='block'); await local_only(ctx, B); pg=await ctx.new_page(); errs=[]
        pg.on('pageerror',lambda e:errs.append('PAGEERR '+str(e)))
        async def go(h,w=1200): await pg.evaluate(f"location.hash='{h}'"); await pg.wait_for_timeout(w)
        async def login(u,pw='student123'):
            await go('login',600); await pg.fill('input[name=u]',u); await pg.fill('input[name=p]',pw); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(1200)
        await pg.goto(B); await pg.wait_for_timeout(300); await pg.evaluate("localStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)
        # --- profile
        await login('abebe'); await go('profile',1500)
        async with pg.expect_file_chooser() as fc: await pg.click('.pick')
        await (await fc.value).set_files(os.path.join(os.path.dirname(__file__),'fixtures','face.jpg')); await pg.wait_for_timeout(800)
        await pg.fill('input[name=headline]','Future electrical engineer'); await pg.fill('input[name=skills]','Python, Circuits, CAD'); await pg.fill('.linkrows .ll >> nth=0','GitHub'); await pg.fill('.linkrows .lu >> nth=0','https://github.com/abebe')
        await pg.click('.cvform button.y'); await pg.wait_for_timeout(800)
        # --- save a circuit project
        await go('circuit-studio',2500); a=pg.locator('#circuit-studio'); await a.scroll_into_view_if_needed(); t = a.locator('.tpl [data-k=parallel]'); await t.evaluate('n => STEM.kit.reveal(n)'); await t.click(); await a.locator('.ksave').click(); await pg.wait_for_timeout(400)
        await pg.fill('.modal input[name=title]','Parallel bulbs test'); await pg.click('.modal form button.y'); await pg.wait_for_timeout(800)
        print('project bar:', (await a.locator('.kpinfo').inner_text()).replace('\n',' | '))
        await go('u-abebe',1500); await pg.screenshot(path='/tmp/p7_cv.png', full_page=True)
        print('cv:', (await pg.inner_text('.cvhead')).replace('\n',' | ')[:160]); print('cv projects:', await pg.locator('.cvproj').count(), '| nums', (await pg.inner_text('.cvnums')).replace('\n',' '))
        pid=await pg.evaluate("STEM.store.listProjects().then(p=>p[0].id)")
        await go('project-'+pid,1200); print('project page:', (await pg.inner_text('.projview')).replace('\n',' | ')[:200])
        await pg.click('.projview .open'); await pg.wait_for_timeout(2500); print('opened in studio ->', await pg.evaluate("location.hash"), '|', (await pg.locator('#circuit-studio .kpinfo').inner_text()).replace('\n',' | '))
        # --- guest sees public CV
        await pg.evaluate("STEM.store.signOut()"); await pg.wait_for_timeout(500); await go('u-abebe',1200); print('guest cv:', (await pg.inner_text('.cvhead h1')) if await pg.locator('.cvhead h1').count() else 'NOT VISIBLE')
        await go('u-hana',1000); print('private cv:', await pg.inner_text('#dyn h2'))
        # --- admin team with photo
        await login('elizabeth','admin123'); await go('admin',800); await pg.evaluate("sessionStorage.setItem('dscAdminTab','about')"); await go('home',300); await go('admin',1500)
        await pg.click('.addm'); await pg.wait_for_timeout(300)
        async with pg.expect_file_chooser() as fc: await pg.click('.modal .pick')
        await (await fc.value).set_files(os.path.join(os.path.dirname(__file__),'fixtures','face.jpg')); await pg.wait_for_timeout(600)
        await pg.fill('.modal input[name=name]','Tigist Alemu'); await pg.fill('.modal input[name=title]','Robotics lead'); await pg.select_option('.modal select[name=grp]','leader'); await pg.click('.modal form button.y'); await pg.wait_for_timeout(800)
        await pg.fill('.aboutform input[name=place]','Bahir Dar, Ethiopia'); await pg.fill('.aboutform input[name=email]','hello@example.com'); await pg.click('.aboutform button.y'); await pg.wait_for_timeout(600)
        await go('about',1500); print('leaders:', [ (await x.inner_text()).replace('\n',' ') for x in await pg.locator('.aboutgroup >> nth=0 >> .person').all()])
        # the footer is Supademy's now (the club's contact and team are on the club page)
        print('footer columns:', await pg.locator('footer.site .fcol h4').all_inner_texts())
        await pg.screenshot(path='/tmp/p7_about.png', full_page=True)
        # --- classes logo + courses classification
        await pg.evaluate("STEM.store.signOut()"); await login('teacher','teacher123'); await go('classes',1200)
        await pg.click('.newc'); await pg.wait_for_timeout(300); await pg.fill('.modal input[name=name]','Robotics Club A'); await pg.click('.modal .licons [data-i=rocket]'); await pg.click('.modal .lsw button >> nth=4'); await pg.click('.modal form button.y'); await pg.wait_for_timeout(1500)
        await go('classes',1200); await pg.locator('#dyn .band:last-child').screenshot(path='/tmp/p7_classes.png')
        await go('learn',1500); print('course groups:', [ (await x.inner_text()).replace('\n',' ') for x in await pg.locator('.cgh').all()]); await pg.locator('#dyn .band:last-child').screenshot(path='/tmp/p7_courses.png')
        await pg.click('.cchips button[data-s=physics]'); await pg.wait_for_timeout(300); print('physics only:', await pg.locator('.cgroup').count())
        print('ERRORS', errs[:6]); await b.close()
asyncio.run(main())
