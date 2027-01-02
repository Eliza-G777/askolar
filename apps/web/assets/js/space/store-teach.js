/* Teaching with AI, questions of every kind, favourites, briefs and reports, in the data layer. Loaded by name with the pages that use it (STEM.teach in
   pages/tutor.js), so a first visit does not carry it. LIVE: Supabase checks every rule. DEMO: this browser copies the rules, and the AI's answers are saved examples
   (ai-sample.js). Before the owner has run a database update its part says so in one sentence, and the rest of the page works. */
(() => {
const NOT_READY = 'This part needs an update of the database first. The Supademy team has to finish it.';
const missing = e => /PGRST20[25]|42P01|42703|does not exist|schema cache|could not find/i.test(String((e && e.code) || '') + ' ' + String((e && e.message) || e));

/* ---------- LIVE ---------- */
const live = s => {
  const { rpc } = s._space;
  const ready = async f => { try { return await f(); } catch (e) { if (missing(e)) throw Object.assign(new Error(NOT_READY), { notReady: true }); throw e; } };
  const call = (name, args) => ready(() => rpc(name, args));
  return [{ aiLeft: () => s.ai({ mode: 'left' }) }, p => p.live(s, call, ready)];
};

/* ---------- DEMO ---------- */
const demo = s => {
  const { save } = s._space, run = f => { try { const v = f(); save(); return Promise.resolve(v === undefined ? undefined : JSON.parse(JSON.stringify(v))); } catch (e) { return Promise.reject(e); } };
  let used = 0;
  return [{
    aiLeft: async () => ({ used, limit: 20, on: true }),
    async ai(body) { if (body.mode === 'left') return this.aiLeft(); await STEM.loadScript('assets/js/space/ai-sample.js'); const r = await STEM.sampleAI(body); used++; return { model: 'Sample', used, limit: 20, ...r }; }
  }, p => p.demo(s, run)];
};

// Parts of other files: STEM.teachParts.push({ live: (s, call, ready) => ({…}), demo: (s, run) => ({…}) }). Each is added once to the store in use;
// the store may be made again (the demo opens when the server cannot be reached), so this is asked every time a page opens.
STEM.teachParts = STEM.teachParts || [];
STEM.teachNotReady = NOT_READY; STEM.teachMissing = missing;
STEM.teachStore = () => { const s = STEM.store;
  if (!s._teach) { const made = s.mode === 'live' ? live(s) : s.mode === 'demo' ? demo(s) : [{ aiLeft: async () => null }, null]; Object.assign(s, made[0]); s._teach = { add: made[1], has: new Set() }; }
  for (const p of STEM.teachParts) if (!s._teach.has.has(p)) { s._teach.has.add(p); if (s._teach.add) Object.assign(s, s._teach.add(p)); }
  return s; };
})();
