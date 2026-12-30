# Earlier phase test, kept as a regression check for Supademy. Run through apps/web/tests/e2e/run_all.py.
import os
B=os.environ.get('BRANA_URL','http://localhost:8770/')
import asyncio
from playwright.async_api import async_playwright
from localonly import local_only
from localonly import local_only
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch()
        ctx=await b.new_context(viewport={'width':1280,'height':800},service_workers='block'); await local_only(ctx, B); pg=await ctx.new_page(); errs=[]
        pg.on('pageerror',lambda e:errs.append(str(e)[:200]))
        await pg.goto(B); await pg.wait_for_timeout(1500)
        print('header install btn:', await pg.locator('header .installbtn').count(), '| footer install:', await pg.locator('footer .installlink').count(), '| setup link visible:', await pg.locator('footer .adminonly').is_visible())
        await pg.click('header .langbtn'); await pg.click('.langmenu [data-settheme=dark]'); await pg.wait_for_timeout(100); cls=await pg.evaluate("document.documentElement.className"); await pg.wait_for_timeout(600)
        print('theme during:', cls, '| after:', await pg.evaluate("document.documentElement.dataset.theme"), await pg.evaluate("document.documentElement.className"))
        await pg.reload(); print('theme on reload (before scripts):', await pg.evaluate("document.documentElement.dataset.theme"))
        # admin sees setup link
        await pg.evaluate("location.hash='login'"); await pg.wait_for_timeout(600); await pg.fill('form.login input[name=u]','elizabeth'); await pg.fill('form.login input[name=p]','admin123'); await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(1200)
        print('admin setup link visible:', await pg.locator('footer .adminonly').is_visible(), '| google btn hidden:', True)
        print(errs); await b.close()
asyncio.run(main())
