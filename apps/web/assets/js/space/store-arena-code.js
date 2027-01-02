/* The code arena in the data layer. Loaded with its pages (arena-code.js), so a first visit does not carry it.
   LIVE: the database gives inputs and counts what is right (20270217120000_supademy_code_arena.sql).
   DEMO: this browser copies the rules. For practice, the examples of a problem are its tests. */
(() => {
// what a round says about AI
STEM.AI_RULE = { none: ['No AI', 'Do the work on your own.'], say: ['AI is allowed', 'Write down what you used it for.'], tool: ['AI is the tool', 'This round is about working with AI. Say what you asked and what you changed.'] };
const WAIT = 'The arena is almost ready. The Supademy team still has to update the database.';
const missing = e => /PGRST20[25]|42P01|does not exist|schema cache|could not find/i.test(String(e && (e.code || '')) + ' ' + String(e && e.message));
/* ---------- LIVE ---------- */
const live = s => { const { rpc, sb, q } = s._space;
  const call = async (name, args) => { try { return await rpc(name, args); } catch (e) { if (missing(e)) { const x = new Error(WAIT); x.notReady = true; throw x; } throw e; } };
  const soft = async (name, args, fb) => { try { return await rpc(name, args); } catch (e) { if (missing(e)) return fb; throw e; } };
  return {
    arenaInputs: p => call('arena_inputs', { p_problem: p }),
    arenaSend: (p, o) => call('arena_send', { p_problem: p, p_lang: o.lang, p_code: o.code, p_outputs: o.outputs, p_facts: o.facts || {}, p_ai_note: o.ai_note || '' }),
    myArena: () => soft('my_arena', {}, {}),
    arenaMine: async p => { try { return await q(sb().from('arena_submissions').select('id,lang,code,passed,total,accepted,facts,shared,created_at').eq('problem_id', p).eq('user_id', (s._space.me() || {}).id).order('created_at', { ascending: false }).limit(10)); } catch (e) { if (missing(e)) return []; throw e; } },
    arenaShare: (id, on = true) => call('arena_share', { p_submission: id, p_on: !!on }),
    arenaSolutions: p => soft('arena_solutions', { p_problem: p }, []),
    arenaThank: (id, on = true) => call('arena_thank', { p_submission: id, p_on: !!on }),
    arenaRound: id => call('arena_round', { p_comp: id }),
    arenaFinalQueue: id => call('arena_final_queue', { p_comp: id }),
    arenaFinalInputs: p => call('arena_final_inputs', { p_problem: p }),
    arenaFinalSave: (id, outputs) => call('arena_final_save', { p_submission: id, p_outputs: outputs }),
    competitionExtra: id => soft('competition_extra', { p_comp: id }, null),
    myFinalChecks: () => soft('my_final_checks', {}, []),
    saveAiRule: (id, rule) => q(sb().from('competitions').update({ ai_rule: rule || '' }).eq('id', id)),
    arenaProblems: async id => { const l = await q(sb().from('arena_problems').select('*').eq('competition_id', id).order('position')), t = l.length ? await q(sb().from('arena_hidden_tests').select('*').in('problem_id', l.map(p => p.id)).order('n')) : []; return l.map(p => ({ ...p, tests: t.filter(x => x.problem_id === p.id) })); },
    async saveArenaProblem(id, p) { const row = { id: p.id, competition_id: id, level: +p.level || 1, topic: p.topic || '', position: +p.position || 0, points: +p.points || 100, title: p.title, body: p.body };
      await q(sb().from('arena_problems').upsert(row)); await q(sb().from('arena_hidden_tests').delete().eq('problem_id', p.id)); await q(sb().from('arena_hidden_tests').insert(p.tests.map(t => ({ problem_id: p.id, kind: t.kind, n: t.n, input: t.input, output: t.output })))); },
    deleteArenaProblem: p => q(sb().from('arena_problems').delete().eq('id', p))
  }; };
/* ---------- DEMO ---------- */
/* @demo-only const demo = () => ({}); */
const demo = s => { const X = s._arena, { S, T, C, E_, myE, organizes, short, begun, run } = X, { db, uid, nowISO } = S, me = () => S.me();
  const D = () => { const d = db(); ['arena_problems', 'arena_hidden_tests', 'arena_submissions', 'arena_thanks', 'competition_judges'].forEach(k => { d[k] = d[k] || []; }); T(); return d; };
  const site = p => STEM.ARENA_PROBLEMS.find(x => x.id === p), tidy = x => STEM.arenaTidy(x);      // arena-run.js loads later than this file
  const root = id => X.chain(id)[0], judge = id => organizes(C(id)) || D().competition_judges.some(j => j.competition_id === root(id).id && j.user_id === (me() || {}).id);
  const testsOf = (p, kind) => { const b = site(p); if (b) return kind === 'check' ? b.ex.map(([input, output]) => ({ input, output })) : []; return D().arena_hidden_tests.filter(t => t.problem_id === p && t.kind === kind).sort((a, c) => a.n - c.n); };
  const may = p => { if (!me()) throw new Error('Log in or create an account to send your answer'); if (site(p)) return { id: p, competition_id: null }; const r = D().arena_problems.find(x => x.id === p); if (!r) throw new Error('This problem is not open yet');
    const c = C(r.competition_id), e = myE(c.id), now = Date.now(); if (!e) throw new Error('Join the competition first'); if (!begun(e)) throw new Error('Open the problems first'); if (new Date(c.starts_at) > now) throw new Error('The competition has not started yet');
    if (now > new Date(c.ends_at).getTime() + 120e3 || c.status !== 'published' || c.results_at) throw new Error('The competition has finished'); if (c.minutes && now > new Date(e.started_at).getTime() + (c.minutes + 1) * 60e3) throw new Error('Your time is up'); return r; };
  const unit = e => e.team_id || e.id, share = x => x.final_at ? x.final_passed / (x.final_total || 1) : x.passed / (x.total || 1);
  const best = (cid, pid, ids) => D().arena_submissions.filter(x => x.competition_id === cid && x.problem_id === pid && ids.includes(x.user_id)).sort((a, b) => b.passed / b.total - a.passed / a.total || String(a.created_at).localeCompare(String(b.created_at)))[0];
  const people = (cid, u) => E_(cid).filter(x => unit(x) === u).map(x => x.user_id);
  const score = (cid, u) => { const ids = people(cid, u); let sc = 0, mx = 0, n = 0; D().arena_problems.filter(p => p.competition_id === cid).forEach(p => { mx += p.points; const b = best(cid, p.id, ids); if (b) { n++; sc += Math.round(10 * p.points * share(b)) / 10; } });
    if (n) E_(cid).filter(x => unit(x) === u).forEach(x => { if (x.score !== sc || !x.submitted_at) x.submitted_at = nowISO(); Object.assign(x, { score: sc, max_score: mx, status: 'submitted' }); }); return sc; };
  const over = id => { const c = C(id); if (!c || !judge(id)) throw new Error('Only the organizers and judges can judge'); if (new Date(c.ends_at) > Date.now() && c.status !== 'closed') throw new Error('The final check opens when the round is over'); return c; };
  const queue = id => { const us = [...new Set(E_(id).map(unit))]; return D().arena_problems.filter(p => p.competition_id === id).sort((a, b) => a.position - b.position).flatMap(p => us.map(u => [u, best(id, p.id, people(id, u))]).filter(([, b]) => b).map(([u, b]) => ({ ...b, submission: b.id, ref: 'E-' + [...u].reduce((h, c) => Math.imul(h ^ c.charCodeAt(0), 16777619) >>> 0, 2166136261).toString(16).slice(0, 5).toUpperCase(), problem: p.id, title: p.title }))); };
  /* a sample round of code problems, with a few people in it */
  const seed = () => { const d = D(), cid = 'code-weekend'; if (d.code_seeded || !d.pilot_seeded || !d.competitions.some(c => c.id === 'cup-2026-r1')) return; d.code_seeded = true; const at = n => new Date(Date.now() + n * 864e5).toISOString(), by = (d.users.find(u => u.role === 'admin') || {}).id;
    d.competitions.push({ id: cid, created_by: by, created_at: nowISO(), school_id: null, visibility: 'public', for_schools: true, status: 'published', minutes: 120, prize: '', details: 'Three problems. Python or JavaScript. Send as often as you like.', team_max: 1, team_min: 1, previous_id: null, results_at: null, certs_at: null, banner_url: '', eligibility: '', lab_id: '', lab_goal: '', lab_unit: '', lab_tries: 3,
      title: 'Code Weekend', subject: 'Coding', kind: 'code', color: '#0f766e', starts_at: at(-1), ends_at: at(9), summary: 'Three problems about a night train. Solve them in Python or JavaScript, in two hours.', ai_rule: 'none' });
    const add = (n, level, title, story, input, output, ex, tests) => { const id = cid + '-' + n; d.arena_problems.push({ id, competition_id: cid, level, topic: '', position: n, points: 100 * level, title, body: { story, input, output, ex } }); tests.forEach(([i, o], k) => d.arena_hidden_tests.push({ problem_id: id, kind: k < 3 ? 'check' : 'final', n: k < 3 ? k + 1 : k - 2, input: i, output: o })); };
    add(1, 1, 'Seats on the night train', 'Every carriage of the night train has the same number of beds. How many beds stay free when everybody has one?', 'Three lines: the carriages, the beds in one carriage, and the travellers. There is a bed for everybody.', 'One number: the free beds.', [['5\n36\n150', '30', '5 × 36 = 180 beds, and 180 − 150 = 30.']], [['1\n10\n10', '0'], ['8\n40\n1', '319'], ['12\n36\n400', '32'], ['20\n50\n999', '1'], ['3\n7\n20', '1']]);
    add(2, 1, 'The longest stop', 'The train stops in some towns. At which stop can Ines buy breakfast? She wants the longest one.', 'Two lines: the number of stops, and the minutes of each stop with spaces between them.', 'One number: the number of the longest stop. The first is 1. If two are equally long, give the earlier one.', [['4\n3 12 7 12', '2', 'Stops 2 and 4 are equally long, so 2.']], [['1\n5', '1'], ['3\n9 2 1', '1'], ['5\n1 2 3 4 5', '5'], ['4\n6 6 6 6', '1'], ['6\n2 8 1 9 3 9', '4']]);
    add(3, 2, 'Who leaves first?', 'Travellers write their station on a list. The list should be in the order in which they leave.', 'The first line is the number of travellers. Then one line for each: a name and the minute at which they leave, with a space.', 'The names in the order of leaving, one on each line. At the same minute, in the order of the alphabet.', [['3\nOmar 300\nLin 120\nAda 300', 'Lin\nAda\nOmar', '']], [['1\nBo 5', 'Bo'], ['2\nZoe 10\nAmy 10', 'Amy\nZoe'], ['3\nA 30\nB 20\nC 9', 'C\nB\nA'], ['4\nKim 100\nLee 20\nJo 100\nEva 3', 'Eva\nLee\nJo\nKim'], ['2\nIda 1\nIan 2', 'Ida\nIan']]);
    const who = d.users.filter(u => u.role === 'student' && /^demo\./.test(u.username) && u.username !== 'demo.liya').slice(0, 4), one = 'const [a, b, c] = [1, 2, 3].map(() => Number(prompt()));\nconsole.log(a * b - c);', two = 'const n = Number(prompt());\nconst m = prompt().split(" ").map(Number);\nconsole.log(m.indexOf(Math.max(...m)) + 1);';
    who.forEach((u, i) => { const e = { id: uid(), competition_id: cid, user_id: u.id, school_id: S.schoolOf(u) || null, community_id: null, team_id: null, answers: {}, link: '', note: '', score: null, max_score: null, status: 'joined', feedback: '', _started: true, started_at: at(-.5), submitted_at: null }; d.competition_entries.push(e);
      [[1, one, 3], ...(i < 3 ? [[2, two, i === 2 ? 2 : 3]] : [])].forEach(([n, code, ok]) => d.arena_submissions.push({ id: uid(), problem_id: cid + '-' + n, competition_id: cid, user_id: u.id, lang: 'javascript', code: ok < 3 ? 'prompt();\nconst m = prompt().split(" ");\nconsole.log(m.indexOf(m.sort()[0]) + 1);' : code, passed: ok, total: 3, accepted: ok === 3, facts: { seconds: 300 + 140 * i, runs: 3 + i, pasted: i === 1 ? 180 : 0, typed: 90 }, ai_note: '', shared: false, created_at: at(-.4 + i / 50) })); score(cid, e.id); });
    S.save(); };
  try { seed(); } catch (e) { console.warn('The sample code round could not be loaded', e); }
  const publish = s.publishCompetition;
  const openR = s.openRound, ready = id => { const c = C(id); return !c || c.kind !== 'code' || D().arena_problems.some(p => p.competition_id === id) ? null : new Error('Write at least one problem with its tests first'); };
  return {
    openRound: id => { const e = ready(id); return e ? Promise.reject(e) : openR(id); },
    arenaInputs: p => run(() => { const r = may(p); return testsOf(r.id, 'check').map(t => t.input); }),
    arenaSend: (p, o) => run(() => { const r = may(p); if (!String(o.code || '').trim()) throw new Error('Write your program first'); const t = testsOf(p, 'check'), ok = t.filter((x, i) => tidy(x.output) === tidy(o.outputs[i])).length, L = D().arena_submissions, before = L.some(x => x.user_id === me().id && x.problem_id === p && x.accepted);
      const row = { id: uid(), problem_id: p, competition_id: r.competition_id || null, user_id: me().id, lang: o.lang, code: o.code, passed: ok, total: t.length, accepted: ok === t.length, facts: o.facts || {}, ai_note: o.ai_note || '', shared: false, created_at: nowISO() }; L.push(row);
      let sc = null; if (r.competition_id) sc = score(r.competition_id, unit(myE(r.competition_id))); return { id: row.id, passed: ok, total: t.length, accepted: row.accepted, first: row.accepted && !before, score: sc }; }),
    myArena: () => run(() => { const o = {}; if (me()) D().arena_submissions.filter(x => x.user_id === me().id && !x.competition_id).forEach(x => { const r = o[x.problem_id] = o[x.problem_id] || { solved: false, tries: 0, passed: 0, total: x.total, at: x.created_at }; r.tries++; r.solved = r.solved || x.accepted; r.passed = Math.max(r.passed, x.passed); if (x.created_at > r.at) r.at = x.created_at; }); return o; }),
    arenaMine: p => run(() => me() ? D().arena_submissions.filter(x => x.problem_id === p && x.user_id === me().id).reverse().slice(0, 10).map(x => ({ ...x })) : []),
    arenaShare: (id, on = true) => run(() => { const L = D().arena_submissions, x = L.find(y => y.id === id && y.user_id === me().id); if (!x) throw new Error('This is not your program'); if (on && !x.accepted) throw new Error('Only a program that passed every test can be shown to others'); if (on) L.forEach(y => { if (y.user_id === me().id && y.problem_id === x.problem_id && y.lang === x.lang) y.shared = false; }); x.shared = !!on; }),
    arenaSolutions: p => run(() => { const L = D().arena_submissions, r = D().arena_problems.find(x => x.id === p); if (!me() || !L.some(x => x.problem_id === p && x.user_id === me().id && x.accepted) || (r && !(C(r.competition_id) || {}).results_at)) return [];
      return L.filter(x => x.problem_id === p && x.shared && x.accepted).map(x => ({ id: x.id, name: short((db().users.find(u => u.id === x.user_id) || {}).full_name), lang: x.lang, code: x.code, thanks: D().arena_thanks.filter(t => t.submission_id === x.id).length, thanked: D().arena_thanks.some(t => t.submission_id === x.id && t.user_id === me().id), mine: x.user_id === me().id })).sort((a, b) => b.thanks - a.thanks || a.code.length - b.code.length); }),
    arenaThank: (id, on = true) => run(() => { const d = D(); d.arena_thanks = d.arena_thanks.filter(t => !(t.submission_id === id && t.user_id === me().id)); if (on) d.arena_thanks.push({ submission_id: id, user_id: me().id }); return d.arena_thanks.filter(t => t.submission_id === id).length; }),
    arenaRound: id => run(() => { const e = myE(id), open = e && begun(e) && new Date(C(id).starts_at) <= Date.now(); if (!open && !judge(id)) return []; const ids = e ? people(id, unit(e)) : [];
      return D().arena_problems.filter(p => p.competition_id === id).sort((a, b) => a.position - b.position).map(p => { const b = best(id, p.id, ids); return { ...p, passed: b ? b.passed : null, total: b ? b.total : null, tries: D().arena_submissions.filter(x => x.problem_id === p.id && ids.includes(x.user_id)).length, last: b ? { lang: b.lang, code: b.code } : null }; }); }),
    arenaFinalQueue: id => run(() => { over(id); return queue(id); }),
    arenaFinalInputs: p => run(() => { over(D().arena_problems.find(x => x.id === p).competition_id); return [...testsOf(p, 'check'), ...testsOf(p, 'final')].map(t => t.input); }),
    arenaFinalSave: (id, outputs) => run(() => { const x = D().arena_submissions.find(y => y.id === id), c = over(x.competition_id); if (c.results_at) throw new Error('The results are published, so the marks can no longer change'); const t = [...testsOf(x.problem_id, 'check'), ...testsOf(x.problem_id, 'final')]; if (outputs.length !== t.length) throw new Error('Run every test first');
      const ok = t.filter((y, i) => tidy(y.output) === tidy(outputs[i])).length; Object.assign(x, { final_passed: ok, final_total: t.length, final_at: nowISO() }); const e = E_(c.id).find(y => y.user_id === x.user_id); if (e) score(c.id, unit(e)); return { passed: ok, total: t.length }; }),
    publishCompetition: id => { const c = C(id), n = c && c.kind === 'code' ? queue(id).filter(x => !x.final_at).length : 0; return n ? Promise.reject(new Error(`Run the final check first (${n} programs are left)`)) : publish(id); },
    competitionExtra: id => run(() => { const c = C(id), l = D().arena_problems.filter(p => p.competition_id === id); return c ? { ai_rule: c.ai_rule || '', problems: l.length, points: l.reduce((n, p) => n + p.points, 0), judge: !!me() && judge(id) } : null; }),
    myFinalChecks: () => run(() => !me() ? [] : T().competitions.filter(c => c.kind === 'code' && c.status !== 'draft' && !c.results_at && (new Date(c.ends_at) <= Date.now() || c.status === 'closed') && judge(c.id)).map(c => { const l = queue(c.id); return { id: c.id, title: c.title, ends_at: c.ends_at, programs: l.length, unchecked: l.filter(x => !x.final_at).length }; })),
    saveAiRule: (id, rule) => run(() => { const c = C(id); if (!organizes(c)) throw new Error('Only the organizers can do this'); c.ai_rule = rule || ''; }),
    arenaProblems: id => run(() => { if (!organizes(C(id))) return []; return D().arena_problems.filter(p => p.competition_id === id).sort((a, b) => a.position - b.position).map(p => ({ ...p, tests: D().arena_hidden_tests.filter(t => t.problem_id === p.id) })); }),
    saveArenaProblem: (id, p) => run(() => { const d = D(); if (!organizes(C(id))) throw new Error('Only the organizers can do this'); if (E_(id).some(begun)) throw new Error('Someone has started, so the problems can no longer change');
      d.arena_problems = d.arena_problems.filter(x => x.id !== p.id).concat({ id: p.id, competition_id: id, level: +p.level || 1, topic: p.topic || '', position: +p.position || 0, points: +p.points || 100, title: p.title, body: p.body }); d.arena_hidden_tests = d.arena_hidden_tests.filter(t => t.problem_id !== p.id).concat(p.tests.map(t => ({ ...t, problem_id: p.id }))); }),
    deleteArenaProblem: pid => run(() => { const d = D(), p = d.arena_problems.find(x => x.id === pid); if (!p || !organizes(C(p.competition_id))) throw new Error('Only the organizers can do this'); d.arena_problems = d.arena_problems.filter(x => x !== p); d.arena_hidden_tests = d.arena_hidden_tests.filter(t => t.problem_id !== pid); })
  }; };
/* @end-demo-only */
// the store may be made again (the demo opens when the server cannot be reached): add these to whichever one is in use
STEM.arenaCodeStore = () => { const s = STEM.store; if (!s.arenaSend) Object.assign(s, (s.mode === 'live' ? live : demo)(s)); return s; };
})();
