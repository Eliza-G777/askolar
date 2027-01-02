# Files on their way (space/uploads.js), against a pretend Supabase that cuts the line, answers "already there", refuses, and keeps what it got:
# small and large files, a cut in the middle, a reload, two at once, pause, cancel, too large, the job that follows, and the sample store.
# Run through apps/web/tests/e2e/run_all.py.
import os, asyncio, json, base64, hashlib, threading, http.server
from playwright.async_api import async_playwright
B = os.environ.get('BRANA_URL', 'http://localhost:8770/'); MB = 1048576
PNG = base64.b64decode('iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAIAAABLbSncAAAAEUlEQVR4nGNQaDiAFTEMLQkAOsZYAYJCUNYAAAAASUVORK5CYII=')

class Cloud:
    """what the pretend server holds, and how it behaves"""
    done, going, log, cut_after, cuts, slow, lose_answer, n = {}, {}, [], None, 0, 0, False, 0
C = Cloud()
class H(http.server.BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'
    def log_message(self, *a): pass
    def say(self, code, body=b'', **h):
        self.send_response(code)
        for k, v in {'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-upsert, x-client-info, tus-resumable, upload-length, upload-offset, upload-metadata', 'Access-Control-Allow-Methods': 'PATCH, HEAD, POST',
                     'Access-Control-Expose-Headers': 'Location, Upload-Offset', 'Content-Length': str(len(body)), **{k.replace('_', '-'): v for k, v in h.items()}}.items(): self.send_header(k, v)
        self.end_headers()
        if self.command != 'HEAD': self.wfile.write(body)
    def do_OPTIONS(self): self.say(204)
    def read(self, cut=None):
        left = int(self.headers.get('Content-Length') or 0); got = b''
        while left:
            part = self.rfile.read(min(left, 262144)); got += part; left -= len(part)
            if C.slow: threading.Event().wait(C.slow)
            if cut is not None and len(got) >= cut: self.close_connection = True; self.connection.close(); return None
        return got
    def do_POST(self):
        who = self.headers.get('Authorization')
        if self.path.endswith('/upload/resumable'):
            self.read(); meta = dict((k, base64.b64decode(v).decode()) for k, v in (x.split(' ') for x in self.headers['Upload-Metadata'].split(','))); name = meta['bucketName'] + '/' + meta['objectName']
            if name in C.done: return self.say(409, b'{"statusCode":"409","message":"The resource already exists"}')
            C.n += 1; C.going[str(C.n)] = [name, int(self.headers['Upload-Length']), b'']; C.log.append(('create', name, who)); return self.say(201, Location=f'http://wrong.example/storage/v1/upload/resumable/{C.n}')
        name = self.path.split('/object/')[1]; cut, C.cut_after = C.cut_after, None; got = self.read(cut)
        if got is None: C.log.append(('cut', name)); return
        edge = got[:got.index(b'\r\n')]; at = got.index(b'name=""'); at = got.index(b'\r\n\r\n', at) + 4; got = got[at:got.index(b'\r\n' + edge, at)]   # a form, as supabase-js sends it
        if name in C.done: C.log.append(('twice', name)); return self.say(400, b'{"statusCode":"409","error":"Duplicate","message":"The resource already exists"}')
        C.done[name] = got; C.log.append(('whole', name, who))
        if C.lose_answer: C.lose_answer = False; self.close_connection = True; self.connection.close(); return
        self.say(200, b'{"Key":"x"}', Content_Type='application/json')
    def do_HEAD(self):
        g = C.going.get(self.path.split('/')[-1]); C.log.append(('head', g and len(g[2]))); self.say(200, Upload_Offset=str(len(g[2]))) if g else self.say(404)
    def do_PATCH(self):
        g = C.going.get(self.path.split('/')[-1]); at = int(self.headers['Upload-Offset']); cut = C.cut_after; C.cuts -= cut is not None; C.cut_after = cut if C.cuts > 0 else None; got = self.read(cut)
        if got is None: C.log.append(('cut', at)); return
        if at != len(g[2]): return self.say(409)
        g[2] += got; C.log.append(('piece', at, len(got)))
        if len(g[2]) == g[1]: C.done[g[0]] = g[2]
        self.say(204, Upload_Offset=str(len(g[2])))

# a stand-in for supabase-js: one tutor is signed in, and the database only remembers what it was asked
FAKE = """
window.supabase = { createClient: () => { const no = { data: [], error: null, count: 0 };
  const b = (t, a) => { const p = new Proxy({}, { get(_, k) { if (k === 'then') return (res, rej) => Promise.resolve(window.__db(t, a)).then(res, rej); return () => p; } }); return p; };
  window.__asked = JSON.parse(localStorage.getItem('asked') || '[]');
  window.__db = (t, a) => { if (t === 'profiles') return { data: [{ id: '00000000-0000-4000-8000-000000000001', role: 'tutor', username: 'fake.tutor', full_name: 'Fake Tutor' }], error: null };
    if (t === 'rpc:studio_role') return { data: true, error: null };
    if (t === 'rpc:register_file') { const d = window.__asked.find(x => x[1].p_path === a.p_path && x[0] === t); window.__asked.push([t, a]); localStorage.setItem('asked', JSON.stringify(window.__asked)); return d ? { data: null, error: { message: 'duplicate key value' } } : { data: 'file-' + window.__asked.length, error: null }; }
    if (t === 'rpc:my_files') return { data: window.__asked.filter(x => x[0] === 'rpc:register_file').map((x, i) => ({ id: 'file-' + (i + 1), path: x[1].p_path, kind: x[1].p_kind, title: x[1].p_title, size_bytes: x[1].p_size })), error: null };
    return no; };
  return { from: t => b(t), rpc: (f, a) => b('rpc:' + f, a), channel: () => { const c = { on: () => c, subscribe: () => c }; return c; }, removeChannel() {}, storage: { from: k => ({ remove: async p => { (window.__removed = window.__removed || []).push(...p); return {}; }, createSignedUrl: async () => ({ data: { signedUrl: 'x' } }) }) },
    auth: { getSession: async () => ({ data: { session: { access_token: 'token-1', user: { id: '00000000-0000-4000-8000-000000000001' } } } }), refreshSession: async () => ({ data: { session: { access_token: 'token-2' } } }), onAuthStateChange: () => ({ data: { subscription: { unsubscribe() {} } } }), signOut: async () => ({}) } }; } };
"""
MAKE = "window.mk = (n, type = 'video/mp4', name = 'Lesson.mp4') => { const a = new Uint8Array(n); for (let i = 0; i < n; i += 997) a[i] = i % 251; return new File([a], name, { type }); };"
def sent(n):
    a = bytearray(n)
    for i in range(0, n, 997): a[i] = i % 251
    return hashlib.sha1(a).hexdigest()

async def main():
    fails = []
    def ok(c, m):
        print(('ok   ' if c else 'FAIL ') + m)
        if not c: fails.append(m)
    srv = http.server.ThreadingHTTPServer(('127.0.0.1', 0), H); srv.daemon_threads = True; srv.handle_error = lambda *a: None; threading.Thread(target=srv.serve_forever, daemon=True).start()
    async with async_playwright() as p:
        b = await p.chromium.launch(); errs = []
        ctx = await b.new_context(service_workers='block', viewport={'width': 380, 'height': 800}); pg = await ctx.new_page(); pg.on('pageerror', lambda e: errs.append(str(e)))
        await ctx.add_init_script(FAKE + MAKE)
        await ctx.route('**/supabase.min.js', lambda r: r.fulfill(status=200, content_type='application/javascript', body=''))
        await ctx.route('**/api/config', lambda r: r.fulfill(status=200, content_type='application/json', body=json.dumps({'supabaseUrl': f'http://127.0.0.1:{srv.server_port}', 'supabaseAnonKey': 'anon', 'maxUploadMB': 20})))
        async def until(js, ms=15000):
            try: await pg.wait_for_function(js, timeout=ms, polling=50); return True
            except Exception: return False
        async def start():
            await pg.goto(B + '#my/tutors/studio'); await until("() => window.STEM && STEM.state && STEM.state.user")
        async def add(js, after="{ do: 'studio-file', kind: 'video', title: 'A' }"):
            return await pg.evaluate("async () => { await STEM.uploads.load(); STEM.uploads.backoff = [.3]; const it = STEM.uploads.add(" + js + ", { bucket: 'studio-files', kind: 'video', after: " + after + " }); return [it.id, it.state, 'studio-files/' + it.path]; }")
        state = lambda i: pg.evaluate("i => (STEM.uploads.get(i) || {}).state", i)
        is_ = lambda i, s, ms=15000: until(f"() => (STEM.uploads.get('{i}') || {{ state: 'gone' }}).state === '{s}'", ms)
        asked = lambda path: pg.evaluate("p => window.__asked.filter(x => x[0] === 'rpc:register_file' && 'studio-files/' + x[1].p_path === p).length", path)
        await start(); ok(await pg.evaluate("STEM.store.mode") == 'live', 'the site runs the live store')
        ok('up to 20 MB' in await pg.inner_text('.stlimit'), 'the studio says the limit from /api/config before a file is chosen')

        # a small file goes in one piece, and its job follows
        i, st, path = await add('mk(400000)'); ok(st == 'waiting' and path.startswith('studio-files/00000000-0000-4000-8000-000000000001/') and path.endswith('.mp4'), 'add() answers at once, with the path')
        ok(await is_(i, 'done') and hashlib.sha1(C.done.get(path, b'')).hexdigest() == sent(400000), 'a small file arrives whole'); ok(await asked(path) == 1, 'and is registered once')
        ok(C.log[-1][2] == 'Bearer token-1', 'with the log-in of the person')
        # its answer is lost: it is sent again, found there, and not doubled
        C.lose_answer = True; i, _, path = await add('mk(300000)'); ok(await is_(i, 'done') and ('twice', path) in C.log and await asked(path) == 1, 'a lost answer does not lose or double the file')

        # a large one goes in pieces of exactly 6 MB, and goes on after the cut where it stopped
        n = 14 * MB + 123; C.log.clear(); C.cut_after = None; i, _, path = await add(f'mk({n})'); await until("() => true")
        while not any(x[0] == 'piece' for x in C.log): await asyncio.sleep(.02)
        C.cut_after, C.cuts = 2 * MB, 4; ok(await is_(i, 'done', 30000), 'a large file arrives although the line was cut')
        parts = [x for x in C.log if x[0] == 'piece']
        ok(hashlib.sha1(C.done.get(path, b'')).hexdigest() == sent(n) and [x[2] for x in parts] == [6 * MB, 6 * MB, 2 * MB + 123], f'complete, in pieces of 6 MB, none sent twice ({[x[1:] for x in parts]})')
        ok(len([x for x in C.log if x[0] == 'create']) == 1 and (any(x[0] == 'head' for x in C.log) or not any(x[0] == 'cut' for x in C.log)), f'one upload was opened, and the server was asked how far it was ({C.log})')
        ok(await pg.evaluate("performance.getEntriesByType('resource').every(r => !r.name.includes('wrong.example'))"), 'the log-in is sent to our own server only')

        # a reload in the middle
        C.log.clear(); C.slow = .02; i, _, path = await add(f'mk({n})')
        while not any(x[0] == 'piece' for x in C.log): await asyncio.sleep(.02)
        await pg.reload(); C.slow = 0; await until("() => window.STEM && STEM.state && STEM.state.user"); ok(await until(f"() => STEM.uploads.get('{i}')", 12000), 'after a reload the file is known again')
        ok(await is_(i, 'done', 30000) or path in C.done, 'and goes on by itself'); ok(hashlib.sha1(C.done.get(path, b'')).hexdigest() == sent(n) and len([x for x in C.log if x[0] == 'create']) == 1 and await asked(path) == 1, 'where it had stopped, and is registered once')

        # two at once, a third waits; pause and go on; cancel
        C.slow = .2; C.log.clear(); a = await add(f'mk({8 * MB})'); c = await add(f'mk({8 * MB}, "application/pdf", "Notes.pdf")', "{ do: 'studio-file', kind: 'pdf', title: 'Notes' }"); d = await add('mk(5000000)')
        ok(await is_(a[0], 'sending') and await is_(c[0], 'sending') and await state(d[0]) == 'waiting', 'two files go at once and the third waits')
        ok(await pg.locator('.uptray').count() == 1 and '3 files uploading' in await pg.inner_text('.uptray'), 'the tray counts them'); await pg.click('.uphead')
        ok(await pg.locator('.uptray li').count() >= 3 and await pg.evaluate("document.documentElement.scrollWidth <= innerWidth && document.querySelector('.uptray').getBoundingClientRect().left >= 0"), 'it opens, and fits a narrow phone')
        ok(await pg.evaluate("[...document.querySelectorAll('.uptray button')].every(b => b.getBoundingClientRect().height >= 44 && (b.getAttribute('aria-label') || b.textContent.trim()))"), 'its buttons are large enough and have names')
        await pg.evaluate("STEM.at.hash = 'books'"); await pg.wait_for_timeout(300); ok(await pg.locator('.uptray').count() == 1, 'it stays on another page')
        await pg.click(f'.uptray li[data-id="{a[0]}"] [data-up=pause]'); ok(await is_(a[0], 'paused') and await is_(d[0], 'sending'), 'a paused file makes room for the next one')
        await pg.click(f'.uptray li[data-id="{c[0]}"] [data-up=off]'); await pg.click('.modal .yes'); ok(await is_(c[0], 'gone') and await pg.locator(f'.uptray li[data-id="{c[0]}"]').count() == 0, 'a cancelled file goes away')
        C.slow = 0; await pg.click(f'.uptray li[data-id="{a[0]}"] [data-up=go]'); ok(await is_(a[0], 'done', 30000) and await is_(d[0], 'done', 30000), 'the others arrive'); ok(c[2] not in C.done and await asked(c[2]) == 0, f'and the cancelled one is nowhere ({c[2] in C.done}, {await asked(c[2])}, {[x for x in C.log if x[0] != "head"]})')
        ok(hashlib.sha1(C.done[a[2]]).hexdigest() == sent(8 * MB), 'the paused file is complete')

        # refused, and too large
        i, _, _ = await add(f'mk({21 * MB})'); ok(await is_(i, 'failed') and 'The largest is 20 MB' in await pg.evaluate("i => STEM.uploads.get(i).why", i) and 'YouTube' in await pg.evaluate("i => STEM.uploads.get(i).why", i), 'a file over the limit is refused, with a way out')
        # a file that waits for its course: the job comes later
        i, _, path = await add('mk(200000)', 'null'); await is_(i, 'done'); ok(await asked(path) == 0, 'a file without a job only waits'); r = await pg.evaluate("i => STEM.uploads.after(i, { do: 'studio-file', kind: 'video', title: 'Later', lessonId: null })", i); ok(str(r).startswith('file-') and await asked(path) == 1, 'and is used when the page says for what')
        # offline: it waits, and goes on when the internet is back
        await ctx.set_offline(True); i, _, path = await add('mk(250000)'); ok(await until(f"() => STEM.uploads.get('{i}').why === 'Waiting for the internet'"), 'without internet it says what it waits for'); await ctx.set_offline(False); ok(await is_(i, 'done', 20000), 'and goes on when it is back')
        # a second window shows it and does not send it too
        C.slow = .05; C.log.clear(); i, _, path = await add(f'mk({8 * MB})'); two = await ctx.new_page(); await two.goto(B + '#books'); await two.wait_for_function(f"() => window.STEM && STEM.uploads && STEM.uploads.get('{i}')", timeout=15000); C.slow = 0
        ok(await is_(i, 'done', 30000) and len([x for x in C.log if x[0] == 'create']) == 1 and sum(x[2] for x in C.log if x[0] == 'piece') == 8 * MB, 'two windows send a file once'); await two.close()
        await ctx.close()

        # the sample store: a picture is made smaller, and the recording of another person is not shown
        ctx = await b.new_context(service_workers='block', viewport={'width': 1280, 'height': 800}); pg = await ctx.new_page(); pg.on('pageerror', lambda e: errs.append(str(e))); await ctx.add_init_script(MAKE)
        await pg.goto(B); await until("() => window.STEM && STEM.store && STEM.authReady && STEM.authReady.done"); await pg.evaluate("STEM.store.signIn('demo.tutor', 'demo1234')"); await until("() => STEM.state.user")
        r = await pg.evaluate("""async () => { await STEM.uploads.load(); const c = document.createElement('canvas'); c.width = 3200; c.height = 2400; const g = c.getContext('2d'); for (let i = 0; i < 12000; i++) { g.fillStyle = `hsl(${i % 360} 70% 50%)`; g.fillRect(Math.random() * 3200, Math.random() * 2400, 30, 30); }
          const f = new File([await new Promise(r => c.toBlob(r, 'image/png'))], 'page.png', { type: 'image/png' }), it = STEM.uploads.add(f, { bucket: 'hand-ins', folder: 'x' }); await STEM.uploads.wait([it]); const u = await STEM.store.fileUrl(it.path), im = new Image(); im.src = u; await im.decode(); return [it.was, it.size, im.naturalWidth, it.path.endsWith('.jpg'), document.querySelector('.uptray li small').textContent]; }""")
        ok(r[1] < r[0] and r[2] == 1600 and r[3] and 'made' in r[4], f'a picture is made smaller and the tray says so ({r})')
        await pg.evaluate("STEM.uploads.pretend = { ms: 400, cut: false }; const it = STEM.uploads.add(mk(9000), { bucket: 'studio-files', after: { do: 'studio-file', kind: 'video', title: 'Mine' } }); window.it = it.id;"); await until("() => STEM.uploads.get(it).state === 'sending'")
        await pg.evaluate("STEM.store.signOut().then(() => STEM.store.signIn('demo.liya', 'demo1234'))"); await pg.wait_for_timeout(900); ok(await pg.evaluate("STEM.uploads.list().length") == 0 and await pg.locator('.uptray').count() == 0, 'somebody else who signs in does not see it')
        await pg.evaluate("STEM.store.signOut().then(() => STEM.store.signIn('demo.tutor', 'demo1234'))"); await until("() => STEM.uploads.get(it)"); ok(await until("async () => (await STEM.store.myFiles()).some(f => f.title === 'Mine')", 12000), 'and it goes on when its owner is back')
        await b.close()
    print('ERRORS', errs)
    if fails or errs: raise SystemExit(1)
asyncio.run(main())
