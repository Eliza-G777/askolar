# School addresses: <school>.<your domain> names a school, and no school takes a name Supademy needs. Run through apps/web/tests/e2e/run_all.py.
import os, asyncio
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/')
async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    async with async_playwright() as p:
        b = await p.chromium.launch(); pg = await b.new_page()
        errors = []; pg.on('pageerror', lambda e: errors.append(str(e)))
        await pg.goto(B); await pg.wait_for_function('!!(window.STEM && STEM.store && STEM.schoolFromHost && STEM.current)', timeout=20000); await pg.wait_for_timeout(1500)   # starting up also saves the demo data, the last time just after the page is drawn
        got = await pg.evaluate("""[['tana-demo.supademy.com', 'supademy.com'], ['Tana-Demo.SUPADEMY.com', '.supademy.com'], ['supademy.com', 'supademy.com'],
            ['www.supademy.com', 'supademy.com'], ['api.supademy.com', 'supademy.com'], ['a.tana.supademy.com', 'supademy.com'], ['tana.evil.com', 'supademy.com'],
            ['tanasupademy.com', 'supademy.com'], ['tana-demo.supademy.com', '']].map(([h, d]) => STEM.schoolFromHost(h, d))""")
        ok(got[:2] == ['tana-demo', 'tana-demo'], 'a school\'s own address names it: %s' % got[:2])
        ok(got[2:] == [None] * 7, 'the main site, kept names, other sites and no domain name no school: %s' % got[2:])
        # a new account asks for its school to be added, then the Supademy team tries to give it a kept address
        await pg.evaluate("""(() => { const k = Object.keys(localStorage).find(x => x.startsWith('dscDemoDB')); const d = JSON.parse(localStorage.getItem(k));
            d.users.push({ id: 'g-s', username: 'almaz.g', password: 'google-only-123', full_name: 'Almaz Kebede', role: 'pending', via: 'google', interests: null, created_at: new Date().toISOString() });
            localStorage.setItem(k, JSON.stringify(d)); })()""")
        await pg.reload(); await pg.wait_for_function('!!(window.STEM && STEM.store)', timeout=20000)
        said = await pg.evaluate("""(async () => { await STEM.store.signIn('almaz.g', 'google-only-123');
            await STEM.store.chooseAccount('school', '', '', { name: 'Ras Dashen School', phone: '0911223344' });
            await STEM.store.signOut(); await STEM.store.signIn('elizabeth', 'admin123');
            const r = (await STEM.store.listSchoolRequests()).find(x => x.school_name === 'Ras Dashen School'); if (!r) return 'the request was not listed';
            const out = []; for (const slug of ['api', 'ras-dashen']) { try { await STEM.store.approveSchoolRequest(r.id, slug, ''); out.push('made ' + slug); } catch (e) { out.push(e.message); } }
            return out.join(' | '); })()""")
        ok(said.startswith('That address is kept') and said.endswith('made ras-dashen'), 'the demo refuses a kept address and takes another: ' + said)
        ok(not errors, 'no page errors: %s' % errors[:2])
        await b.close()
    print('FAILED: ' + ', '.join(fails) if fails else 'All school address checks passed')
    raise SystemExit(1 if fails else 0)
asyncio.run(main())
