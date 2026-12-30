"""Changing one's own password in Account settings: the current one is asked for, mistakes are explained, the old one stops
working, and with a real server (here a stand-in for supabase-js) the other devices are signed out and a Google account is not asked.
Also: on a narrow phone the switches of the settings page do not run over their own words."""
import asyncio, json, os, sys
from playwright.async_api import async_playwright
from localonly import local_only

B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
FAILS = []
def check(ok, what):
    print(('ok   ' if ok else 'FAIL ') + what)
    if not ok: FAILS.append(what)

FAKE = """
const KEY = 'sb-fake-auth-token', LOG = window.__log = []; let pw = 'right-one'; localStorage.setItem(KEY, '1');
const ME = { id: 'u1', role: 'parent', username: 'fake.parent', full_name: 'Fake Parent', school_id: null, lang: 'en' };
const builder = what => { const b = new Proxy({}, { get(_, k) { if (k === 'then') return (res, rej) => Promise.resolve({ data: what === 'profiles' ? [ME] : [], error: null, count: 0 }).then(res, rej); return () => b; } }); return b; };
const session = () => ({ user: { id: 'u1', email: 'fake.parent@users.example', app_metadata: { providers: PROVIDERS } } });
window.supabase = { createClient: () => ({ from: builder, rpc: fn => builder('rpc:' + fn),
  auth: { storageKey: KEY, getSession: async () => ({ data: { session: session() } }),
    signInWithPassword: async a => { LOG.push(['check', a.email]); return a.password === pw ? { data: { session: session() }, error: null } : { data: {}, error: { message: 'Invalid login credentials' } }; },
    updateUser: async a => { if (a.password === pw) return { error: { message: 'New password should be different from the old password.' } }; pw = a.password; LOG.push(['new', a.password]); return { data: {}, error: null }; },
    signOut: async a => { LOG.push(['out', (a || {}).scope || 'all']); return { error: null }; },
    onAuthStateChange: () => ({ data: { subscription: { unsubscribe() {} } } }) },
  channel: () => { const c = { on: () => c, subscribe: () => c }; return c; }, removeChannel() {}, storage: { from: () => ({}) } }) };
"""
OVER = """() => [...document.querySelectorAll('.setrow .seg')].flatMap(s => { const r = s.getBoundingClientRect(), t = s.parentElement.querySelector('span').getBoundingClientRect(), bs = [...s.querySelectorAll('button')].map(b => b.getBoundingClientRect());
  const out = []; if (bs.some(b => b.right > r.right + 1)) out.push('spills'); if (bs.some((b, i) => i && b.left < bs[i - 1].right - 1 && b.top < bs[i - 1].bottom - 1)) out.push('buttons overlap'); if (t.right > r.left + 1 && t.bottom > r.top + 1 && t.top < r.bottom - 1) out.push('over the words'); if (r.right > innerWidth) out.push('off screen'); return out; })"""

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch(); errs = []
        async def change(pg, cur, new, again=None):
            f = pg.locator('.pwform')
            for n, v in (('current', cur), ('next', new), ('again', again or new)): await f.locator(f'[name={n}]').fill(v)
            await f.locator('.btn.y').click(); await pg.wait_for_timeout(350)
            return await f.locator('.err').inner_text() if await f.count() else ''
        c = await b.new_context(viewport={'width': 360, 'height': 800}); pg = await c.new_page(); await local_only(pg, B); pg.on('pageerror', lambda e: errs.append(str(e)))
        await pg.goto(B + '#login'); await pg.wait_for_selector('form.login [name=u]'); await pg.fill('form.login [name=u]', 'demo.hiwot'); await pg.fill('form.login [name=p]', 'demo1234'); await pg.press('form.login [name=p]', 'Enter')
        await pg.wait_for_function('() => STEM.state.user'); await pg.wait_for_timeout(500); await pg.evaluate("location.hash = 'my/home/settings'"); await pg.wait_for_selector('.chpw')
        for w in (320, 360, 390, 768, 1280):
            await pg.set_viewport_size({'width': w, 'height': 800}); await pg.wait_for_timeout(120); bad = await pg.evaluate(OVER); check(not bad, f'the switches are clear of their words at {w} px {bad}')
        await pg.set_viewport_size({'width': 360, 'height': 800})
        if len(sys.argv) > 1: await pg.wait_for_timeout(5000); await pg.screenshot(path=sys.argv[1] + '/pw0.png', full_page=True)
        await pg.click('.chpw'); await pg.wait_for_selector('.pwform')
        if len(sys.argv) > 1: await pg.wait_for_timeout(400); await pg.screenshot(path=sys.argv[1] + '/pw1.png')
        check('not the same' in await change(pg, 'demo1234', 'brand-new-1', 'brand-new-2'), 'two different new passwords are pointed out')
        check('not right' in await change(pg, 'wrong-one', 'brand-new-1'), 'a wrong current password changes nothing')
        check('not the old one' in await change(pg, 'demo1234', 'demo1234'), 'the old password is not taken again')
        await change(pg, 'demo1234', 'brand-new-1'); check(await pg.locator('.pwform').count() == 0, 'the right one changes it')
        tries = await pg.evaluate("""async () => { await STEM.store.signOut(); const t = p => STEM.store.signIn('demo.hiwot', p).then(() => 1, () => 0); return [await t('demo1234'), await t('brand-new-1')]; }""")
        check(tries == [0, 1], f'the old password stops working and the new one works {tries}'); await c.close()

        for providers in (['email'], ['google']):
            c = await b.new_context(service_workers='block', viewport={'width': 390, 'height': 800}); pg = await c.new_page(); pg.on('pageerror', lambda e: errs.append(str(e)))
            await pg.add_init_script(FAKE.replace('PROVIDERS', json.dumps(providers)))
            await pg.route('**/api/config', lambda r: r.fulfill(status=200, content_type='application/json', body=json.dumps({'supabaseUrl': 'https://fake.supabase.co', 'supabaseAnonKey': 'anon'})))
            await pg.route(lambda u: not u.startswith(B), lambda r: r.abort()); await pg.goto(B + '#my/home/settings'); await pg.wait_for_selector('.pwrow', state='attached'); await pg.wait_for_timeout(800)
            if providers == ['google']: check(not await pg.locator('.chpw').is_visible(), 'someone who only signs in with Google is not offered it'); continue
            await pg.click('.chpw'); await pg.wait_for_selector('.pwform')
            check('not right' in await change(pg, 'wrong-one', 'brand-new-1') and await pg.evaluate("__log.every(x => x[0] === 'check')"), 'live: nothing is changed without the current password')
            check('not the old one' in await change(pg, 'right-one', 'right-one'), 'live: the server saying "same password" is put in plain words')
            await change(pg, 'right-one', 'brand-new-1'); log = await pg.evaluate('__log')
            check(log[-2:] == [['new', 'brand-new-1'], ['out', 'others']], f'live: the new one is saved and the other devices are signed out {log[-2:]}')
            check(await pg.evaluate("location.hash") == '#my/home/settings' and await pg.evaluate('!!STEM.state.user'), 'live: this device stays signed in, on the same page'); await c.close()
        check(not errs, f'no errors {errs}'); await b.close()
    print('\n' + ('FAILED: ' + str(len(FAILS)) if FAILS else 'All checks passed.')); raise SystemExit(1 if FAILS else 0)

asyncio.run(main())
