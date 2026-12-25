"""Live updates without a subscription to everything (demo store, with a stand-in for Supabase Realtime).
    python3 apps/web/tests/e2e/regression_rooms.py
A page listens to one thing only while it is on screen (a class's posts, a chat); everything else arrives as a
notification, which the bell asks for every two minutes, more slowly while nothing is new."""
import asyncio, os, sys
from playwright.async_api import async_playwright
sys.path.insert(0, os.path.dirname(__file__))
from localonly import local_only

B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
fails = []
def ok(c, m):
    print(('ok   ' if c else 'FAIL ') + m)
    if not c: fails.append(m)

# a stand-in for supabase-js Realtime: it only records what is opened and closed
FAKE = """() => {
  window.__rooms = [];
  const fake = {
    channel(name) { const c = { name, ons: [], removed: false, on(kind, cfg, fn) { c.ons.push({ kind, cfg, fn }); return c; },
      subscribe(cb) { if (cb) cb('SUBSCRIBED'); return c; } }; window.__rooms.push(c); return c; },
    removeChannel(c) { c.removed = true; }
  };
  STEM.store.mode = 'live';
  STEM.store._space = Object.assign({}, STEM.store._space, { sb: () => fake });
}"""
OPEN = "window.__rooms.filter(c => !c.removed).map(c => c.name)"

async def main():
    async with async_playwright() as p:
        br = await p.chromium.launch()
        ctx = await br.new_context(viewport={'width': 1280, 'height': 900})
        await local_only(ctx, B)
        pg = await ctx.new_page()
        errs = []
        pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.clock.install()
        await pg.goto(B); await pg.evaluate("localStorage.clear(); sessionStorage.clear()"); await pg.reload(); await pg.wait_for_timeout(1500)
        await pg.evaluate(FAKE)

        async def go(route, wait=1200):
            await pg.evaluate("r => { location.hash = '#' + r }", route); await pg.wait_for_timeout(wait)

        # signing in opens no standing subscription
        await go('login', 800)
        await pg.fill('form.login [name=u]', 'demo.liya'); await pg.fill('form.login [name=p]', 'demo1234')
        await pg.click('form.login button[type=submit]'); await pg.wait_for_timeout(2500)
        ok(await pg.evaluate("window.__rooms.length") == 0, 'signing in subscribes to nothing')
        await go('dashboard')
        ok(await pg.evaluate("window.__rooms.length") == 0, 'nor does the dashboard')

        # a class page listens to its own posts and comments, and stops when you leave
        cid = await pg.evaluate("STEM.store.listClasses().then(l => l[0] && l[0].id)")
        ok(bool(cid), 'the demo student has a class')
        await go('class-' + str(cid), 2000)
        rooms = await pg.evaluate(OPEN)
        ok(len(rooms) == 1 and rooms[0].startswith('room:class:' + str(cid)), 'the class page opens one room: ' + str(rooms))
        watch = await pg.evaluate("window.__rooms[0].ons.map(o => o.cfg.table + ' ' + o.cfg.event + ' ' + o.cfg.filter.split('.')[0])")
        ok(watch and all(w in ('class_posts INSERT class_id=eq', 'class_posts UPDATE class_id=eq', 'post_comments INSERT post_id=in', 'post_comments UPDATE post_id=in') for w in watch)
           and 'class_posts INSERT class_id=eq' in watch, 'only this class: ' + str(sorted(set(watch))))
        await pg.evaluate("document.querySelector('#dyn > div').dataset.mark = 'old'; window.__rooms[0].ons[0].fn()"); await pg.wait_for_timeout(2000)
        ok(await pg.locator('#dyn > div[data-mark]').count() == 0, 'something new in the room draws the page again')
        ok(len(await pg.evaluate(OPEN)) == 1 and await pg.evaluate("window.__rooms.length") == 1, 'the same room is kept, not opened again')
        await go('dashboard')
        ok(await pg.evaluate(OPEN) == [], 'leaving the page leaves the room')

        # the bell asks every two minutes, not every minute, and slower while nothing is new.
        # The page adds a random 15% either way to each wait; hold it at the middle, or the times below are sometimes wrong.
        await pg.evaluate("""() => { Math.random = () => 0.5; window.__asks = []; window.__unread = 0; window.__drawn = [];
          const count = STEM.store.unreadCount.bind(STEM.store);
          STEM.store.unreadCount = async () => { window.__asks.push(Date.now()); return window.__unread; };
          const r = STEM.live.refresh; STEM.live.refresh = why => { window.__drawn.push(why); return r(why); };
          STEM.renderBell(); }""")
        await pg.wait_for_timeout(500)
        start = len(await pg.evaluate("window.__asks"))
        await pg.clock.run_for(95000)
        ok(len(await pg.evaluate("window.__asks")) == start, 'nothing is asked in the first minute and a half')
        await pg.clock.run_for(60000)
        ok(len(await pg.evaluate("window.__asks")) == start + 1, 'it asks after about two minutes')
        await pg.clock.run_for(130000)
        ok(len(await pg.evaluate("window.__asks")) == start + 1, 'and then waits longer, as nothing was new')
        await pg.clock.run_for(100000)
        ok(len(await pg.evaluate("window.__asks")) == start + 2, 'about three minutes the second time')
        ok('bell' not in await pg.evaluate("window.__drawn"), 'with nothing new the page is not drawn again for it')
        await pg.evaluate("window.__unread = 3")
        await pg.clock.run_for(620000)
        ok('bell' in await pg.evaluate("window.__drawn"), 'a new notification draws the page again')
        ok(await pg.locator('#bellBtn .count').inner_text() == '3', 'and the bell shows the number')

        ok(not errs, 'no page errors: ' + '; '.join(errs[:3]))
        await br.close()
    if fails: print(f'\n{len(fails)} FAILED'); sys.exit(1)
    print('\nall passed')

asyncio.run(main())
