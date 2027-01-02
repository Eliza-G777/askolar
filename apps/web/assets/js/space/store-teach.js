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
  return { aiLeft: () => s.ai({ mode: 'left' }), ...(STEM.teachParts || []).reduce((o, p) => ({ ...o, ...p.live(s, call, ready) }), {}) };
};

/* ---------- DEMO ---------- */
const demo = s => {
  const { save } = s._space, run = f => { try { const v = f(); save(); return Promise.resolve(v === undefined ? undefined : JSON.parse(JSON.stringify(v))); } catch (e) { return Promise.reject(e); } };
  let used = 0;
  return {
    aiLeft: async () => ({ used, limit: 20, on: true }),
    async ai(body) { if (body.mode === 'left') return this.aiLeft(); await STEM.loadScript('assets/js/space/ai-sample.js'); const r = await STEM.sampleAI(body); used++; return { model: 'Sample', used, limit: 20, ...r }; },
    ...(STEM.teachParts || []).reduce((o, p) => ({ ...o, ...p.demo(s, run) }), {})
  };
};

// the store may be made again (the demo opens when the server cannot be reached): add these to whichever one is in use
STEM.teachStore = () => { const s = STEM.store; if (!s.aiLeft) { if (s.mode === 'live') Object.assign(s, live(s)); else if (s.mode === 'demo') Object.assign(s, demo(s)); else s.aiLeft = async () => null; } return s; };
})();
