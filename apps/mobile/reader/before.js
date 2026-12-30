/* Runs before anything else on the reader's page in the phone app. What a page would keep in the browser (where each book was left, kept
   lines, letters and colours) is kept by the app instead, so the library can show it and it is there on every phone. */
(() => {
const SET = window.READ, KEY = 'askRead:' + (SET.user ? SET.user.id : 'guest'), box = new Map([[KEY, SET.memory || '{}'], ['dscTheme', SET.dark ? 'dark' : 'light']]);
window.TELL = m => { try { window.SupademyReader.postMessage(JSON.stringify(m)); } catch (e) {} };
Object.defineProperty(window, 'localStorage', { configurable: true, value: {
  getItem: k => box.has(String(k)) ? box.get(String(k)) : null,
  setItem(k, v) { box.set(String(k), String(v)); if (String(k) === KEY) TELL({ t: 'memory', text: String(v) }); },
  removeItem: k => { box.delete(String(k)); }, clear: () => box.clear(), key: i => [...box.keys()][i] ?? null, get length() { return box.size; } } });
addEventListener('error', e => TELL({ t: 'error', text: String(e.message || e).slice(0, 300) }));
})();
