/* Sending files while people go on working. Loaded by name from core.js (STEM.uploads) with the first file, and at the start of a visit that still
   has files to send.
   - A file is kept in this browser's own storage (IndexedDB) until it has arrived, so a reload, a closed tab or a lost connection costs nothing.
   - Up to 6 MB it goes in one piece; above that in pieces of exactly 6 MB, which Supabase can continue where they stopped (the "tus" protocol).
   - Two files at a time. Only one tab sends a file; the others show how far it is.
   - What has to happen with the file afterwards (after: { do, … }) is kept with it and done as soon as it has arrived: STEM.uploads.when(name, fn).
   - A person sees and sends only their own files. They wait while somebody else is signed in, and are forgotten after seven days.
   The sample store has no server: a pretend one writes to this browser. STEM.uploads.pretend = { ms, cut } slows it down or cuts the line. */
(() => {
const U = STEM.uploads, { items, jobs, MB } = U, ui = STEM.ui, { E } = ui, store = () => STEM.store;
const PIECE = 6 * MB, AT_ONCE = 2, DAY = 864e5, KEEP = 7 * DAY, GIVE_UP = 10, FLAG = 'supademyUploads';
const wait = ms => new Promise(r => setTimeout(r, ms));
class Line extends Error { constructor() { super('line'); } }                       // the connection: try again by itself
class Stop extends Error { constructor() { super('stop'); } }                       // the person paused or cancelled
class No extends Error { constructor(m, last = true) { super(m); this.last = last; } }   // refused: trying again changes nothing
U.pretend = U.pretend || { ms: 30, cut: false }; U.backoff = U.backoff || [2, 5, 10, 20, 40, 60];

jobs.kept = () => null;            // for a page that has written down the path itself: the file only has to arrive

/* ---------- This browser's storage ---------- */
let base = null;
const idb = () => base || (base = new Promise((res, rej) => { const r = indexedDB.open('supademyUploads', 1); r.onupgradeneeded = () => { r.result.createObjectStore('items', { keyPath: 'id' }); r.result.createObjectStore('files'); }; r.onsuccess = () => res(r.result); r.onerror = () => rej(r.error); }));
const tx = async (names, mode, f) => { const d = await idb(); return new Promise((res, rej) => { const t = d.transaction(names, mode), q = f(t); t.oncomplete = () => res(q && q.result); t.onerror = t.onabort = () => rej(t.error || new Error('storage')); }); };
const files = new Map();            // files this tab holds itself: all of them while they are sent, and those the browser had no room for
const COLS = ['id', 'user', 'mode', 'state', 'percent', 'path', 'bucket', 'kind', 'label', 'mime', 'size', 'was', 'created', 'after', 'why', 'final', 'refused', 'there', 'offset', 'url', 'urlAt', 'result', 'done', 'tries'];
const plain = it => Object.fromEntries(COLS.filter(k => it[k] !== undefined).map(k => [k, it[k]]));
const talk = 'BroadcastChannel' in window ? new BroadcastChannel('supademy-uploads') : null;
const save = it => { if (items.get(it.id) !== it) return Promise.resolve(); if (talk) talk.postMessage({ it: plain(it) }); flag(); return tx(['items'], 'readwrite', t => t.objectStore('items').put(plain(it))).catch(() => {}); };
const flag = () => { try { const n = mine().filter(i => i.state !== 'done').length; if (n) localStorage.setItem(FLAG, '1'); } catch (e) {} };
const mode = () => store().mode, who = () => (STEM.state.user || {}).id, mine = () => [...items.values()].filter(i => i.user && i.user === who() && (!i.mode || i.mode === mode()));
let lastSaid = 0;
const say = (it, soft) => { if (soft && Date.now() - lastSaid < 150) return; lastSaid = Date.now(); dispatchEvent(new CustomEvent('uploads', { detail: it })); draw(); };
const set = (it, o) => { Object.assign(it, o); save(it); say(it); };

/* ---------- Smaller pictures ---------- */
U.small = async (file, { side = 1600, type = 'image/jpeg', quality = 0.8 } = {}) => {
  let pic; try { pic = await createImageBitmap(file, { imageOrientation: 'from-image' }); } catch (e) {
    pic = await new Promise((res, rej) => { const i = new Image(), u = URL.createObjectURL(file); i.onload = () => { URL.revokeObjectURL(u); res(i); }; i.onerror = () => { URL.revokeObjectURL(u); rej(new No('This photo could not be opened. Choose a JPG or PNG picture.')); }; i.src = u; }); }
  const w = pic.width, h = pic.height, k = Math.min(1, side / Math.max(w, h)), cv = document.createElement('canvas'); cv.width = Math.max(1, Math.round(w * k)); cv.height = Math.max(1, Math.round(h * k));
  const c = cv.getContext('2d'); if (type === 'image/jpeg') { c.fillStyle = '#fff'; c.fillRect(0, 0, cv.width, cv.height); } c.drawImage(pic, 0, 0, cv.width, cv.height);
  const blob = await new Promise(r => cv.toBlob(r, type, quality)); cv.width = cv.height = 0; if (!blob) throw new No('This photo could not be opened. Choose a JPG or PNG picture.');
  return k === 1 && blob.size >= file.size && file.type === type ? file : blob;
};
const size = n => n < MB ? Math.max(1, Math.round(n / 1024)) + ' KB' : (n / MB).toFixed(1) + ' MB';
U.size = size;

/* ---------- Beginning ---------- */
// called by add() once this file is here
U.start = async (it, file, o = {}) => {
  it.mode = mode();
  try {
    if (!it.user) throw new No('Please log in');
    if (/^image\//.test(it.mime) && o.small !== false) { if (file.size > 60 * MB) throw new No('This picture is too large.'); const b = await U.small(file, { side: o.side, type: it.mime, quality: o.quality }); it.was = file.size; it.size = b.size; file = b; }
    const most = Math.min(U.max(it.bucket), o.max || Infinity); if (o.near) near.set(it.id, o.near);
    if (o.types && !o.types.includes(it.mime)) throw new No(o.wrong || 'This kind of file cannot be added here.');
    if (!file.size) throw new No('This file is empty.');
    if (file.size > most) throw new No(tooBig(file.size, most, it.mime));
  } catch (e) { it.state = 'failed'; it.final = it.refused = true; it.why = e instanceof No ? e.message : ui.err(e); say(it); return; }
  if (!items.has(it.id)) return;    // cancelled meanwhile
  files.set(it.id, file);
  try { await tx(['items', 'files'], 'readwrite', t => { t.objectStore('files').put(file, it.id); t.objectStore('items').put(plain(it)); }); } catch (e) { it.memory = true; }   // no room: it goes up from memory, and the tab has to stay open
  if (!items.has(it.id)) return wipe(it.id);
  it.here = true; save(it); say(it); pump();   // not before: while a picture is made smaller, nothing may look for the file
};
const tooBig = (n, most, mime) => `This file is ${size(n)}. The largest is ${Math.round(most / MB)} MB.` + (/^video/.test(mime) ? ' Put a longer video on YouTube and paste its link.' : '');
U.tooBig = tooBig;
const wipe = id => { files.delete(id); if (talk) talk.postMessage({ gone: id }); return tx(['items', 'files'], 'readwrite', t => { t.objectStore('items').delete(id); t.objectStore('files').delete(id); }).catch(() => {}); };
const fileOf = async it => { const held = files.get(it.id); if (held) return held; const f = await tx(['files'], 'readonly', t => t.objectStore('files').get(it.id)).catch(() => null); if (!f) throw new No('This file is no longer on this device. Choose it again.'); files.set(it.id, f); return f; };

/* ---------- One after another ---------- */
const near = new Map();             // a file chosen in a dialog: when the dialog goes without being saved, so does the file
const active = new Map();           // id -> { stop() }
const hold = (it, f) => navigator.locks ? navigator.locks.request('supademy-upload-' + it.id, { ifAvailable: true }, l => l ? f() : 'elsewhere') : f();
const ready = it => it.here && !active.has(it.id) && (it.state === 'waiting' || it.state === 'sending') && !(it.later > Date.now());
const pump = () => {
  if (!who() || mode() === 'unavailable') return;
  for (const it of mine().sort((a, b) => a.created - b.created)) { if (active.size >= AT_ONCE) break; if (ready(it)) run(it); }
};
const run = async it => {
  const ctl = { stopped: false, x: null, stop() { ctl.stopped = true; if (ctl.x) ctl.x.abort(); } }; active.set(it.id, ctl);
  try {
    const r = await hold(it, async () => {
      if (!it.there) {
        const file = await fileOf(it); set(it, { state: 'sending', why: '' });
        await (it.mode === 'demo' ? pretend : file.size > PIECE ? pieces : whole)(it, file, ctl);
        if (ctl.stopped) throw new Stop();
        it.there = true; it.percent = 100; await save(it); files.delete(it.id); tx(['files'], 'readwrite', t => t.objectStore('files').delete(it.id)).catch(() => {});
      }
      await then(it, ctl);
    });
    if (r === 'elsewhere') it.later = Date.now() + 4000;
  } catch (e) {
    if (e instanceof Stop || ctl.stopped || !items.has(it.id)) { /* paused, cancelled or signed out: said there */ }
    else if (e instanceof Line || /offline|could not be reached|Failed to fetch|NetworkError|Load failed|took too long/i.test(e.message || '')) {
      it.tries = (it.tries || 0) + 1;
      if (navigator.onLine !== false && it.tries >= GIVE_UP) set(it, { state: 'failed', why: 'The connection was lost too often. Try again.' });
      else { it.later = Date.now() + 1000 * U.backoff[Math.min(it.tries, U.backoff.length) - 1]; set(it, { state: 'waiting', why: 'Waiting for the internet' }); setTimeout(pump, it.later - Date.now() + 50); }
    } else set(it, { state: 'failed', refused: true, final: e instanceof No && e.last && !it.there, why: e instanceof No ? e.message : ui.err(e) });
  }
  if (active.get(it.id) === ctl) active.delete(it.id);
  pump();
};
// the file is there: now the thing it was sent for. Each job can be done twice without harm, because its answer may get lost too.
const then = async (it, ctl) => {
  if (it.after && !('result' in it)) { const f = jobs[it.after.do]; if (!f) throw new No('This page is out of date. Reload it.', false); const r = await f(it, it.after); if (!items.has(it.id)) return; it.result = r === undefined ? null : r; }
  void ctl; it.tries = 0; set(it, { state: 'done', done: Date.now(), why: '' });
  if (it.after) setTimeout(() => wipeDone(it), 15000);
};
const wipeDone = it => { if (it.state === 'done' && it.after) { wipe(it.id); items.delete(it.id); say(it); } };

/* ---------- The ways to send ---------- */
const CFG = STEM.CONFIG, api = p => CFG.supabaseUrl.replace(/\/$/, '') + '/storage/v1/' + p, b64 = s => btoa(String.fromCharCode(...new TextEncoder().encode(s)));
const headers = async fresh => { const auth = store()._space.sb().auth; let s = null; try { s = ((fresh && auth.refreshSession ? await auth.refreshSession() : await auth.getSession()).data || {}).session; } catch (e) { throw new Line(); } if (!s) throw new Line(); return { Authorization: 'Bearer ' + s.access_token, apikey: CFG.supabaseAnonKey }; };
const ask = (ctl, method, url, h, body, onsent) => new Promise((res, rej) => {
  if (ctl.stopped) return rej(new Stop());
  const x = ctl.x = new XMLHttpRequest(); let quiet; const alive = () => { clearTimeout(quiet); quiet = setTimeout(() => x.abort(), 60000); };   // a minute without a single byte is a dead line
  x.open(method, url); for (const k in h) x.setRequestHeader(k, h[k]);
  x.upload.onprogress = e => { alive(); if (onsent) onsent(e.loaded); };
  const end = f => () => { clearTimeout(quiet); ctl.x = null; f(); }; x.onload = end(() => res(x)); x.onerror = end(() => rej(new Line())); x.onabort = end(() => rej(ctl.stopped ? new Stop() : new Line()));
  alive(); x.send(body || null);
});
// what an answer that is not a yes means
const refuse = x => { let j = {}; try { j = JSON.parse(x.responseText); } catch (e) {} const code = +j.statusCode || x.status, m = String(j.message || j.error || x.responseText || '').slice(0, 300);
  if (x.status === 0 || code >= 500 || code === 429 || code === 408) return new Line();
  if (code === 409 || /duplicate|already exists/i.test(m)) return 'there';
  if (/bucket not found/i.test(m)) return new No('Files cannot be kept here yet. The site needs its latest database update.', false);
  if (code === 401 || /jwt|expired/i.test(m)) return 'login';
  if (code === 413 || /maximum allowed size|too large/i.test(m)) return new No('The server does not take a file this large. Make it smaller, or put a video on YouTube and paste its link.');
  if (code === 403 || /row-level|security policy|unauthori/i.test(m)) return new No('You may not add this file here.', false);
  return new No(m || 'The file was not accepted.', false); };
const count = (it, n) => { it.percent = Math.min(99, Math.floor(n / it.size * 100)); say(it, true); };
const whole = async (it, file, ctl, again) => {
  const form = new FormData(); form.append('cacheControl', '3600'); form.append('', file.type === it.mime ? file : new Blob([file], { type: it.mime }));   // as supabase-js sends a file
  const x = await ask(ctl, 'POST', api(`object/${it.bucket}/${it.path}`), { ...(await headers(again)), 'x-upsert': 'false' }, form, n => count(it, n));
  if (x.status >= 200 && x.status < 300) return; const no = refuse(x); if (no === 'there') return; if (no === 'login') { if (again) throw new Line(); return whole(it, file, ctl, true); } throw no;
};
const TUS = { 'Tus-Resumable': '1.0.0' };
const pieces = async (it, file, ctl) => {
  let h = await headers(), tried = 0, n = -1;
  const login = async () => { if (tried++ > 2) throw new Line(); h = await headers(true); };
  for (;;) {
    if (it.url && Date.now() - it.urlAt > 23 * 36e5) it.url = null;     // an address lives for 24 hours
    if (!it.url) {
      const x = await ask(ctl, 'POST', api('upload/resumable'), { ...h, ...TUS, 'x-upsert': 'false', 'Upload-Length': file.size, 'Upload-Metadata': Object.entries({ bucketName: it.bucket, objectName: it.path, contentType: it.mime, cacheControl: '3600' }).map(([k, v]) => k + ' ' + b64(v)).join(',') });
      if (x.status !== 201) { const no = refuse(x); if (no === 'there') return; if (no === 'login') { await login(); continue; } throw no; }
      const to = new URL(x.getResponseHeader('Location'), api('')), own = new URL(api('')); it.url = own.origin + to.pathname + to.search;   // the log-in goes to our own server only
      it.urlAt = Date.now(); n = it.offset = 0; await save(it);
    } else if (n < 0) {                                                 // how much arrived before the line broke?
      const x = await ask(ctl, 'HEAD', it.url, { ...h, ...TUS });
      if (x.status === 401) { await login(); continue; } if (x.status >= 500 || x.status === 429 || x.status === 423) throw new Line(); const at = x.getResponseHeader('Upload-Offset');
      if (x.status >= 400 || at == null) { it.url = null; continue; } n = +at;
    }
    if (n >= file.size) return;
    const from = n, x = await ask(ctl, 'PATCH', it.url, { ...h, ...TUS, 'Upload-Offset': from, 'Content-Type': 'application/offset+octet-stream' }, file.slice(from, from + PIECE), k => count(it, from + k));
    if (x.status === 204 || x.status === 200) { const at = x.getResponseHeader('Upload-Offset'); n = it.offset = at == null ? from + Math.min(PIECE, file.size - from) : +at; it.tries = tried = 0; count(it, n); await save(it); continue; }
    if (x.status === 409 || x.status === 460) { if (tried++ > 3) throw new Line(); n = -1; continue; }
    if (x.status === 404 || x.status === 410) { if (tried++ > 3) throw new Line(); it.url = null; continue; }
    const no = refuse(x); if (no === 'login') { await login(); n = -1; continue; } if (no === 'there') return; throw no;
  }
};
// the sample store: the same way of working, with this browser as the server (the place the sample studio reads its files from)
const pretend = async (it, file, ctl) => {
  for (let i = it.offset || 0; i < 10; i++) { await wait(U.pretend.ms); if (ctl.stopped) throw new Stop(); if (U.pretend.cut) throw new Line(); it.offset = i + 1; it.percent = i * 10 + 9; it.tries = 0; save(it); say(it, true); }
  const d = await new Promise((res, rej) => { const r = indexedDB.open('askolarStudio', 1); r.onupgradeneeded = () => r.result.createObjectStore('blobs'); r.onsuccess = () => res(r.result); r.onerror = () => rej(r.error); });
  await new Promise((res, rej) => { const t = d.transaction('blobs', 'readwrite'); t.objectStore('blobs').put(file, it.path); t.oncomplete = res; t.onerror = () => rej(t.error); }); d.close();
};

/* ---------- What a page can ask for ---------- */
const over = it => !it || it.state === 'done' || (it.state === 'failed' && it.final);
// done when every file has arrived (and its job is finished). A file that waits for the internet, or for "Try again", is still on its way.
U.wait = ids => new Promise((res, rej) => {
  const list = [].concat(ids).map(x => items.get(x.id || x) || { id: x.id || x, state: 'gone' });
  const look = () => { const bad = list.find(i => i.state === 'gone' || (i.state === 'failed' && i.refused)); if (!bad && list.some(i => i.state !== 'done')) return; removeEventListener('uploads', look); if (bad) rej(new Error(bad.why || 'The file was taken away.')); else res(list); };
  addEventListener('uploads', look); look(); });
U.finish = id => U.wait([id]).then(l => l[0].result);
U.after = (id, job) => { const it = items.get(id.id || id); if (!it) return Promise.reject(new Error('The file was taken away.')); delete it.result; it.after = job; if (it.state === 'done') it.state = 'waiting'; save(it); pump(); return U.finish(it.id); };
U.retry = id => { const it = items.get(id.id || id); if (!it || over(it)) return; if (it.again) { const go = it.again; delete it.again; it.state = 'waiting'; go(); return; } it.later = 0; it.tries = 0; set(it, { state: 'waiting', why: '', refused: false }); pump(); };
U.resume = U.retry;
U.pause = id => { const it = items.get(id.id || id); if (!it || over(it) || it.there) return; const a = active.get(it.id); set(it, { state: 'paused', why: '' }); if (a) a.stop(); };
U.cancel = id => { const it = items.get(id.id || id); if (!it) return; const a = active.get(it.id), sent = it.there || it.offset; if (a) a.stop(); items.delete(it.id); it.state = 'gone'; it.why = ''; wipe(it.id); say(it);
  // a file that arrived and is used by nothing is taken away at once; if that fails, the weekly clean-up finds it
  if (sent && !('result' in it)) store().dropFiles(it.bucket, [it.path]).catch(() => {}); };
// a line on a page that says what is still on its way, and keeps itself up to date
U.show = (box, ids) => { const t = () => { if (!box.isConnected && box.__up) { removeEventListener('uploads', t); return; } box.__up = true; const l = [].concat(ids).map(x => items.get(x.id || x)).filter(Boolean), n = l.filter(i => !over(i)).length, bad = l.filter(i => i.state === 'failed').length;
  const s = bad ? count2(bad, 'file did not go up', 'files did not go up') : n ? count2(n, 'file is still uploading', 'files are still uploading') : l.length ? 'All files are saved' : ''; if (box.dataset.t !== s) { box.dataset.t = s; box.textContent = s; } }; addEventListener('uploads', t); t(); return box; };
const count2 = (n, one, many) => `${n} ${n === 1 ? one : many}`;

/* ---------- The tray ---------- */
const css = document.createElement('style');
css.textContent = `
.uptray{position:fixed;inset-inline-end:16px;bottom:16px;z-index:44;width:min(360px,calc(100vw - 24px));background:var(--panel);color:var(--ink);border:1px solid var(--line);border-radius:var(--r,12px);box-shadow:0 6px 20px rgb(12 20 50/.16);overflow:hidden;font-size:var(--text)}
.uptray.shut{width:auto;max-width:calc(100vw - 24px)}
.uphead{display:flex;align-items:center;gap:10px;width:100%;min-height:48px;padding:0 14px;border:0;background:none;color:inherit;font:inherit;font-weight:600;text-align:start;cursor:pointer}
.uphead>span{flex:1}.uphead .ico{width:20px;height:20px;flex:none}.uphead .upn{flex:none;font-variant-numeric:tabular-nums}.uphead .chev{transition:transform .2s}.uptray.shut .chev{transform:rotate(180deg)}.uphead:focus-visible,.uptray button:focus-visible{outline:3px solid var(--brand);outline-offset:-3px}
.uptray ul{list-style:none;margin:0;padding:0;max-height:min(46vh,340px);overflow:auto;border-top:1px solid var(--line2)}.uptray.shut ul{display:none}
.uptray li{display:grid;grid-template-columns:minmax(0,1fr) auto;gap:2px 8px;align-items:center;padding:10px 8px 10px 14px}.uptray li+li{border-top:1px solid var(--line2)}
.uptray li b{font-weight:550;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}.uptray li small{grid-column:1;color:var(--mut);font-size:var(--small);line-height:1.35}.uptray li.failed small{color:var(--bad,#b3261e)}.uptray li.done small{color:var(--ok)}
.upbtns{grid-column:2;grid-row:1/3;display:flex}.upbtns button{display:grid;place-items:center;width:44px;height:44px;border:0;border-radius:10px;background:none;color:var(--ink);cursor:pointer}.upbtns button:hover{background:var(--surface)}.upbtns svg{width:20px;height:20px;fill:none;stroke:currentColor;stroke-width:2;stroke-linecap:round;stroke-linejoin:round}
.upbar{grid-column:1/-1;height:4px;border-radius:4px;background:var(--line);overflow:hidden;margin:4px 6px 0 0}.upbar i{display:block;height:100%;background:var(--brand);border-radius:4px;transition:width .2s}
@media(max-width:760px){.uptray{inset-inline-end:12px;bottom:calc(84px + env(safe-area-inset-bottom))}}body.labfocus .uptray{bottom:12px}body.isrecording .uptray{bottom:72px}@media print{.uptray{display:none}}@media(prefers-reduced-motion:reduce){.uptray *{transition:none!important}}`;
document.head.appendChild(css);
const P = { pause: 'M9 5v14M15 5v14', go: 'M8 5l11 7-11 7z', again: 'M20 11a8 8 0 1 0-2.3 6.3M20 5v6h-6', off: 'M6 6l12 12M18 6L6 18' };
const btn = (k, label) => `<button type="button" data-up="${k}" aria-label="${label}" title="${label}"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="${P[k]}"/></svg></button>`;
const LINE = { sending: i => i.percent >= 99 || i.there ? 'Finishing…' : `${size(i.size * i.percent / 100)} of ${size(i.size)}`, waiting: i => i.why || 'Waiting', paused: () => 'Paused', failed: i => i.why || 'Did not go up', done: i => i.was > i.size * 1.1 ? `Saved, ${size(i.was)} made ${size(i.size)}` : 'Saved' };
let tray = null, shut = innerWidth < 761, hide = 0, drawn = '';
const gone = new Set();              // finished files that have been seen
const draw = () => {
  const list = mine().filter(i => !gone.has(i.id) && !(i.state === 'done' && Date.now() - i.done > 20000)), todo = list.filter(i => i.state !== 'done'), bad = list.filter(i => i.state === 'failed').length, on = todo.filter(i => i.state !== 'failed' && i.state !== 'paused').length;
  clearTimeout(hide);
  if (!list.length || !who()) { if (tray) { tray.remove(); tray = null; } drawn = ''; return; }
  if (!todo.length) hide = setTimeout(() => { list.forEach(i => gone.add(i.id)); draw(); }, 6000);
  if (!tray) { tray = document.createElement('section'); tray.className = 'uptray'; tray.setAttribute('aria-label', 'Files on their way'); tray.innerHTML = `<button type="button" class="uphead"><svg class="ico" viewBox="0 0 24 24" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 16V4M7 9l5-5 5 5M4 18v2h16v-2"/></svg><span role="status"></span><b class="upn" data-noi18n></b><svg class="ico chev" viewBox="0 0 24 24" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M6 9l6 6 6-6"/></svg></button><ul></ul>`;
    document.body.appendChild(tray); tray.querySelector('.uphead').onclick = () => { shut = !shut; draw(); };
    tray.querySelector('ul').onclick = e => { const b = e.target.closest('button'), id = b && b.closest('li').dataset.id; if (!b) return; const k = b.dataset.up;
      if (k === 'pause') U.pause(id); else if (k === 'go' || k === 'again') U.retry(id); else if (items.get(id) && (items.get(id).state === 'done' || items.get(id).final)) { gone.add(id); if (items.get(id).final) U.cancel(id); draw(); }
      else ui.confirm('Stop this upload? The file will not be added.', 'Stop it', true).then(y => { if (y) U.cancel(id); }); }; }
  tray.classList.toggle('shut', shut); tray.querySelector('.uphead').setAttribute('aria-expanded', String(!shut));
  const head = bad ? count2(bad, 'file did not go up', 'files did not go up') : on ? count2(on, 'file uploading', 'files uploading') : todo.length ? 'Uploads paused' : 'All files are saved', st = tray.querySelector('[role=status]'); if (st.dataset.t !== head) { st.dataset.t = head; st.textContent = head; }
  const up = todo.filter(i => i.state !== 'failed'), all = up.reduce((s, i) => s + i.size, 0); tray.querySelector('.upn').textContent = on && all ? Math.floor(up.reduce((s, i) => s + i.size * i.percent, 0) / all) + '%' : '';
  // the rows are drawn again only when a file changes its state, so a button never moves away under a finger; the numbers change in place
  const key = list.map(i => i.id + i.state + (i.why || '')).join(), ul = tray.querySelector('ul');
  if (key !== drawn) { drawn = key; const at = document.activeElement && ul.contains(document.activeElement) ? [document.activeElement.closest('li').dataset.id, [...document.activeElement.parentElement.children].indexOf(document.activeElement)] : null;
    ul.innerHTML = list.map(i => `<li class="${i.state}" data-id="${i.id}"><b data-noi18n>${E(i.label || i.path.split('/').pop())}</b><small></small><span class="upbtns">${i.state === 'sending' || i.state === 'waiting' ? btn('pause', 'Pause') : i.state === 'paused' ? btn('go', 'Go on') : i.state === 'failed' && !i.final ? btn('again', 'Try again') : ''}${btn('off', i.state === 'done' || i.final ? 'Take away from this list' : 'Stop this upload')}</span>${i.state === 'done' || i.state === 'failed' ? '' : '<span class="upbar"><i></i></span>'}</li>`).join('');
    if (at) { const li = ul.querySelector(`li[data-id="${at[0]}"]`), b = li && (li.querySelectorAll('button')[at[1]] || li.querySelector('button')); if (b) b.focus(); } }
  list.forEach((i, n) => { const li = ul.children[n], s = li.querySelector('small'), t = LINE[i.state](i); if (s.dataset.t !== t) { s.dataset.t = t; s.textContent = t; } const b = li.querySelector('.upbar i'); if (b) b.style.width = i.percent + '%'; });
};

/* ---------- Other tabs, the internet, signing in and out, and old files ---------- */
if (talk) talk.onmessage = e => { const { it, gone: g } = e.data || {}; if (g) { const x = items.get(g); const a = active.get(g); if (a) a.stop(); if (x) { x.state = 'gone'; items.delete(g); say(x); } return; } if (!it) return; const a = active.get(it.id); if (a && it.state === 'paused') a.stop(); else if (a) return; const x = items.get(it.id); it.here = true; if (x) Object.assign(x, it); else items.set(it.id, it); say(items.get(it.id)); };
addEventListener('online', () => { mine().forEach(i => { i.later = 0; i.tries = 0; }); pump(); });
addEventListener('beforeunload', e => { if (mine().some(i => i.memory && !over(i) && i.state !== 'failed')) { e.preventDefault(); e.returnValue = ''; } });
setInterval(() => { near.forEach((el, id) => { const it = items.get(id); if (!it || it.after) near.delete(id); else if (!el.isConnected) { near.delete(id); U.cancel(id); } }); pump(); }, 5000);
const wake = async () => {
  let rows = []; try { rows = await tx(['items'], 'readonly', t => t.objectStore('items').getAll()) || []; } catch (e) {}
  rows.forEach(r => { if (Date.now() - r.created > KEEP) { wipe(r.id); return; } if (r.user !== who() || r.mode !== mode() || items.has(r.id)) return; if (r.state === 'done' && r.after) { wipe(r.id); return; } r.here = true; items.set(r.id, r); });
  try { if (!rows.some(r => r.user && r.state !== 'done')) localStorage.removeItem(FLAG); } catch (e) {}
  mine().forEach(i => say(i)); draw(); pump(); tidy();
};
// somebody else signs in: the files of the one who left stop, and wait in the browser until that person is back
store().onChange(() => setTimeout(() => { [...items.values()].forEach(i => { if (i.user !== who()) { const a = active.get(i.id); if (a) a.stop(); active.delete(i.id); items.delete(i.id); files.delete(i.id); } }); drawn = ''; wake(); }, 0));
// files that arrived and were never used are taken away, once a week, by the person who sent them
const tidy = async () => { if (mode() !== 'live' || !who()) return; const k = 'supademyTidy:' + who(); try { if (Date.now() - (+localStorage.getItem(k) || 0) < KEEP) return; localStorage.setItem(k, Date.now()); } catch (e) { return; }
  try { const by = {}; (await store().unusedUploads() || []).forEach(r => (by[r.bucket] = by[r.bucket] || []).push(r.name)); for (const b in by) await store().dropFiles(b, by[b]); } catch (e) { /* before the database update, or offline */ } };
U.ready = wake();
})();
