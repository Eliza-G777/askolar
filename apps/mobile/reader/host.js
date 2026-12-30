/* The website's book reader, running inside the phone app. The website's own files do the work, unchanged: tools/build_mobile_reader.py
   packs them, and this file stands in for what they expect around them. The page itself never reaches the network: the parts of a book,
   the AI help and the voice are asked of the app (lib/screens/reader_page.dart) through one channel, SupademyReader.
   The app writes the settings into window.READ first: { book, lang, dark, user, memory, voice }. */
(() => {
const SET = window.READ, ui = STEM.ui, tell = window.TELL;
const waiting = new Map(); let next = 1, online = true;
const ask = (call, args) => new Promise((yes, no) => { const id = next++; waiting.set(id, [yes, no]); tell({ t: 'ask', id, call, args }); });
STEM.appReply = (id, ok, value) => { const w = waiting.get(id); if (!w) return; waiting.delete(id); ok ? w[0](value) : w[1](Object.assign(new Error(value.text), { status: value.status, offline: value.offline })); };
Object.defineProperty(navigator, 'onLine', { configurable: true, get: () => online });

STEM.state.user = SET.user || null;
STEM.state.subjects = STEM.DEFAULT_SUBJECTS.map((s, i) => ({ ...s, position: i, published: true }));
STEM.store = { mode: 'live', ai: body => ask('ai', { lang: SET.lang, ...body }), bookFileUrl: () => Promise.reject(new Error('The book could not be fetched. Try again in a minute.')) };
STEM.loadScript = () => Promise.resolve();   // everything is on this page already

// PDF.js travels on this page as text
const file = id => URL.createObjectURL(new Blob([document.getElementById(id).textContent], { type: 'text/javascript' }));
STEM.pdfLib = async () => { const L = await import(file('pdfjs')); L.GlobalWorkerOptions.workerSrc = file('pdfjs-worker'); return L; };

// A part of a book: from the phone when it was read before, otherwise from the internet. The app keeps each part it gives.
const bytesOf = b64 => { const s = atob(b64), a = new Uint8Array(s.length); for (let i = 0; i < a.length; i++) a[i] = s.charCodeAt(i); return a; };
window.fetch = async u => {
  const q = new URL(u && u.url || u, document.baseURI); if (q.pathname !== '/api/book') throw new Error('The book could not be fetched. Try again in a minute.');
  try {
    const p = q.searchParams, r = await ask('part', { id: p.get('id'), part: +p.get('part'), v: p.get('v') }); online = true;
    return new Response(bytesOf(r.b64), { headers: { 'X-Book-Size': String(r.size) } });
  } catch (e) { if (e.offline) { online = false; throw e; } return new Response(JSON.stringify({ error: e.message }), { status: e.status || 502 }); }
};
// The reader keeps the parts in the browser's store of files. Here that store is the app's folder: it only wants to know what is there.
Object.defineProperty(window, 'caches', { configurable: true, value: {
  open: async name => ({ match: async () => undefined, put: async () => {}, keys: async () => Array(await ask('count', name)) }),
  keys: () => ask('names'), delete: name => ask('drop', name) } });

// Android's web view has no voice of its own: the phone reads aloud
if (SET.voice) {
  let now = null; window.SpeechSynthesisUtterance = class { constructor(t) { this.text = t; } };
  Object.defineProperty(window, 'speechSynthesis', { configurable: true, value: { getVoices: () => [], cancel() { now = null; tell({ t: 'hush' }); },
    speak(u) { now = u; ask('say', { text: u.text, lang: u.lang, rate: u.rate }).then(() => { if (now === u && u.onend) u.onend(); }, e => { if (now !== u) return; if (u.onerror) u.onerror(e); ui.toast(e.message); }); } } });
}

// Taps that leave the book go to the app
document.addEventListener('click', e => {
  if (!e.target.closest) return;
  if (e.target.closest('.own')) { e.preventDefault(); e.stopImmediatePropagation(); tell({ t: 'own' }); return; }
  const a = e.target.closest('a[href]'); if (!a) return; e.preventDefault(); e.stopImmediatePropagation();
  const h = a.getAttribute('href'); if (/^#./.test(h)) tell({ t: 'go', route: h.slice(1) }); else if (/^https:\/\//.test(h)) tell({ t: 'link', url: h });
}, true);
window.addEventListener('hashchange', () => { if (location.hash === '#books') tell({ t: 'close' }); });

// The phone's Back button: first what lies over the story, then the book
STEM.appBack = () => { const r = STEM.reader.state(); if (!r) { tell({ t: 'close' }); return; } const x = s => r.el.querySelector(s); if (r.help && r.help.open()) { r.help.hide(); return; } (x('.whside .whx') || x('.rdsheet header button') || x('.rdpage .back') || x('.x')).click(); };
window.READ_START = () => {
  if (SET.lang !== 'en') STEM.i18n.set(SET.lang); document.body.classList.toggle('ownbook', SET.book.id.startsWith('device-'));
  STEM.reader.start(SET.book.id, SET.book); tell({ t: 'ready' });
};
})();
