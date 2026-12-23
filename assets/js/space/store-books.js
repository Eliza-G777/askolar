/* The book library in the data layer. The list lives in the library_books table (public read, Askolar admin write).
   LIVE: reads the table; if the table is not there yet (migration 20261231120000 not applied) or the network fails, it uses the same list built into
   the site (library-data.js, made from tools/library/books.json). DEMO: the built-in list. Both give the same rows. */
(() => {
const builtin = () => (STEM.BOOKS || []).map(b => ({ ...b }));
const make = STEM.makeStore;
STEM.makeStore = () => { const s = make();
  if (s.mode === 'live') s.listBooks = async () => { try { const { sb, q } = s._space; const rows = await q(sb().from('library_books').select('*').eq('published', true).order('position')); return rows && rows.length ? rows : builtin(); } catch (e) { return builtin(); } };
  else if (s.mode === 'demo') s.listBooks = async () => builtin();
  return s; };
})();
