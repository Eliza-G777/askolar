/* Activities in the data layer (an assignment turned into steps), for LIVE (Supabase checks every rule) and DEMO
   (this browser copies the same rules). The screens are in activity.js. */
(() => {
const clean = steps => (steps || []).slice(0, 12).map(s => {
  if (s.kind === 'read') return { kind: 'read', title: String(s.title || '').slice(0, 120), body: String(s.body || '').slice(0, 8000) };
  if (s.kind === 'lab') { if (!STEM.state.labs.some(l => l.id === s.lab_id)) throw new Error('Choose a lab for each Lab step'); return { kind: 'lab', lab_id: s.lab_id, task: String(s.task || '').slice(0, 500) }; }
  if (s.kind === 'code') return { kind: 'code', prompt: String(s.prompt || '').slice(0, 2000), starter: String(s.starter || '').slice(0, 4000) };
  if (s.kind === 'quiz') { const qs = (s.questions || []).map((q, i) => { const o = (q.options || []).map(x => String(x || '').trim()).filter(Boolean);
      if (!String(q.q || '').trim() || o.length < 2) throw new Error(`Each quiz question needs a question and two answers (question ${i + 1})`); return { q: String(q.q).trim().slice(0, 500), options: o.slice(0, 6) }; });
    if (!qs.length) throw new Error('A quiz needs at least one question'); return { kind: 'quiz', questions: qs }; }
  throw new Error('Unknown step');
});
// keys: { "<step index>": [right option, …] } built from the editor's quiz questions
const keysOf = steps => Object.fromEntries(steps.map((s, i) => s.kind === 'quiz' ? [String(i), s.questions.map(q => +q.correct || 0)] : null).filter(Boolean));

/* ---------- data: LIVE and DEMO ---------- */
const live = s => { const { sb, q, rpc } = s._space; return {
  async saveActivity(aid, steps) { const st = clean(steps), keys = keysOf(steps);
    await q(sb().from('assignments').update({ steps: st }).eq('id', aid)); await q(sb().from('assignment_keys').upsert({ assignment_id: aid, answers: keys })); return st; },
  async activityKey(aid) { const r = await q(sb().from('assignment_keys').select('answers').eq('assignment_id', aid)); return (r[0] || {}).answers || {}; },
  submitActivity: (aid, answer, quiz, done) => rpc('submit_activity', { p_assignment: aid, p_answer: answer, p_quiz: quiz || {}, p_done: done || {} })
}; };
/* @demo-only const demo = () => ({}); */
const demo = s => { const S = s._space, { db, save } = S, me = () => S.me();
  const run = f => { try { const v = f(); save(); return Promise.resolve(JSON.parse(JSON.stringify(v === undefined ? null : v))); } catch (e) { return Promise.reject(e); } };
  const A = id => (db().assignments || []).find(a => a.id === id);
  const tutorCourse = a => a && (db().courses || []).find(c => c.id === a.course_id && c.tutor_id);
  return {
    saveActivity: (aid, steps) => run(() => { const a = A(aid), tc = tutorCourse(a); if (!me() || !(tc ? S.ownsCourse(tc) || me().role === 'admin' : ['teacher', 'admin', 'educator'].includes(me().role))) throw new Error('Only teachers can build activities'); if (!a) throw new Error('Assignment not found');
      a.steps = clean(steps); (db().assignment_keys = db().assignment_keys || {})[aid] = keysOf(steps); return a.steps; }),
    activityKey: aid => run(() => ((db().assignment_keys || {})[aid]) || {}),
    submitActivity: (aid, answer, quiz = {}, done = {}) => run(() => { const u = me(); if (!u) throw new Error('Log in first'); const a = A(aid), tc = tutorCourse(a); if (!a || (tc && !S.courseVisible(tc))) throw new Error('Activity not found');
      const subs = db().submissions; let sub = subs.find(x => x.assignment_id === aid && x.user_id === u.id); if (sub && sub.grade != null) throw new Error('This work has been marked, so it can no longer be changed');
      const key = (db().assignment_keys || {})[aid] || {}; let sc = 0, mx = 0; const d = {};
      (a.steps || []).forEach((st, i) => { if (st.kind === 'quiz') { st.questions.forEach((_, j) => { mx++; if (quiz[i] && quiz[i][j] != null && +quiz[i][j] === +(key[i] || [])[j]) sc++; }); d[i] = !!quiz[i]; }
        else if (st.kind === 'lab') d[i] = (db().progress || []).some(p => p.user_id === u.id && p.lab_id === st.lab_id); else d[i] = !!done[i]; });
      if (!sub) { sub = { id: S.uid(), assignment_id: aid, user_id: u.id, grade: null, feedback: '' }; subs.push(sub); }
      Object.assign(sub, { answer: String(answer || ''), submitted_at: S.nowISO(), auto_score: mx ? sc : null, auto_max: mx ? mx : null, steps_done: d });
      return { score: mx ? sc : null, max: mx ? mx : null, done: d }; })
  }; };
/* @end-demo-only */
const make = STEM.makeStore;
STEM.makeStore = () => { const s = make(); if (s.mode === 'live') Object.assign(s, live(s)); else if (s.mode === 'demo') Object.assign(s, demo(s)); return s; };
})();
