/* A smoother start and open competitions, in the data layer, for LIVE (Supabase checks every rule) and DEMO
   (this browser copies the rules). See backend/supabase/migrations/*_askolar_open_platform.sql.
   - setInterests: the products a person chose; their menus show those.
   - chooseAccount: finishing an account made with Google (student, teacher, parent, tutor, school…).
   - Competitions: any subject, open to everyone with an account, alone or for their school. */
(() => {
// Supademy 3.2: Tutors ("tutors") and Compete ("challenges") are products of their own again; Community stays part of Explore
const PRODUCT_IDS = ['academy', 'studio', 'explore', 'school', 'tutors', 'challenges'];
// choices saved before Supademy 3.2 named Explore as the home of tutors and competitions: those people keep both
const OLD = { community: 'explore', create: 'studio' };   // Studio was merged into Labs: a saved "create" now means Labs
const fold = x => x === 'create' ? 'studio' : x === 'tutors' || x === 'challenges' ? 'explore' : x;
STEM.normalizeInterests = list => { if (!Array.isArray(list)) return null;
  const v = [...new Set(list.map(x => OLD[x] || x).filter(x => PRODUCT_IDS.includes(x)))];
  return v.includes('explore') && !v.includes('tutors') && !v.includes('challenges') ? [...v, 'tutors', 'challenges'] : v; };
// The exact choice is kept in the database once the 3.2 update is applied. Until then the database keeps only the old five
// products, so this browser keeps the exact list next to it, and uses it while it says the same thing.
const mineKey = u => 'askolarProducts:' + (u && u.id);
STEM.rememberProducts = (u, list) => { try { if (u) localStorage.setItem(mineKey(u), JSON.stringify(list)); } catch (e) {} };
STEM.recalledProducts = u => { try { const v = JSON.parse(localStorage.getItem(mineKey(u)) || 'null'); return Array.isArray(v) ? v.filter(x => PRODUCT_IDS.includes(x)) : null; } catch (e) { return null; } };
STEM.sameProducts = (a, b) => { const f = l => [...new Set((l || []).map(fold))].sort().join(','); return f(a) === f(b); };
// what each kind of account starts with: Supademy sets this up from the role; people change it later in My Space
STEM.defaultInterests = role => ({ student: ['academy', 'studio', 'challenges', 'tutors', 'school', 'explore'], teacher: ['school', 'academy', 'studio', 'challenges', 'explore'],
  educator: ['academy', 'studio', 'challenges', 'explore'], parent: ['school', 'tutors', 'explore'], tutor: ['tutors', 'studio', 'challenges', 'explore'], admin: ['school', 'challenges', 'tutors', 'explore'], pending: ['studio', 'challenges', 'explore'] }[role] || ['studio', 'explore']).slice();
const KINDS = ['quiz', 'project', 'lab', 'code', 'quest', 'data'];
const SUBJECTS = STEM.COMPETITION_SUBJECTS = ['Mathematics', 'Physics', 'Chemistry', 'Biology', 'Coding', 'Engineering', 'English', 'Amharic', 'History', 'Geography', 'Art and design', 'General knowledge'];
const hex = c => /^#[0-9a-f]{6}$/i.test(c || '') ? c : '#e11d48';
const compOk = c => {
  const title = String(c.title || '').trim(); if (title.length < 3) throw new Error('Give the competition a title (3 letters or more)');
  if (!c.starts_at || !c.ends_at) throw new Error('Choose when it starts and ends');
  const s = new Date(c.starts_at), e = new Date(c.ends_at); if (isNaN(s) || isNaN(e)) throw new Error('Choose when it starts and ends'); if (e <= s) throw new Error('It must end after it starts');
  const m = c.minutes === '' || c.minutes == null ? null : parseInt(c.minutes, 10); if (m !== null && !(m >= 1 && m <= 600)) throw new Error('The time limit is from 1 to 600 minutes');
  const visibility = c.visibility === 'school' ? 'school' : 'public';
  if (visibility === 'school' && !c.school_id) throw new Error('A competition for one school needs a school');
  const team_max = Math.max(1, Math.min(10, parseInt(c.team_max, 10) || 1)), team_min = Math.max(1, Math.min(team_max, parseInt(c.team_min, 10) || 1));
  const banner = String(c.banner_url || '').trim(); if (banner && !/^(https:\/\/\S{4,255}|\/assets\/[\w\-./]{1,200})$/i.test(banner)) throw new Error('The banner picture must be a link that starts with https://');
  return { ...(STEM.arenaReady || banner || team_min > 1 || c.eligibility || c.kind === 'lab' || c.lab_id || c.lab_goal ? { banner_url: banner, eligibility: String(c.eligibility || '').trim().slice(0, 200), team_min, lab_id: String(c.lab_id || '').trim().slice(0, 60), lab_goal: String(c.lab_goal || '').trim().slice(0, 600),
      lab_unit: String(c.lab_unit || '').trim().slice(0, 20), lab_tries: Math.max(1, Math.min(10, parseInt(c.lab_tries, 10) || 3)) } : {}), title: title.slice(0, 120), subject: String(c.subject || '').trim().slice(0, 60), kind: KINDS.includes(c.kind) ? c.kind : 'quiz', summary: String(c.summary || '').trim().slice(0, 300),
    details: String(c.details || '').slice(0, 5000), prize: String(c.prize || '').trim().slice(0, 200), color: hex(c.color), starts_at: s.toISOString(), ends_at: e.toISOString(), minutes: m,
    visibility, school_id: c.school_id || null, for_schools: c.for_schools !== false, team_max, previous_id: c.previous_id || null, status: ['draft', 'published', 'closed'].includes(c.status) ? c.status : 'draft' };
};
const questionsOk = list => (list || []).map((q, i) => {
  const prompt = String(q.prompt || '').trim(), options = (q.options || []).map(o => String(o || '').trim()).filter(Boolean);
  if (!prompt) throw new Error(`Question ${i + 1} has no question`);
  if (options.length < 2 || options.length > 6) throw new Error(`Question ${i + 1} needs 2 to 6 answers`);
  const correct = +q.correct; if (!(correct >= 0 && correct < options.length)) throw new Error(`Choose the right answer for question ${i + 1}`);
  const points = Math.max(1, Math.min(100, parseInt(q.points, 10) || 1));
  return { prompt: prompt.slice(0, 1000), options: options.map(o => o.slice(0, 200)), correct, points, position: i + 1 };
});
STEM.COMPETE = { KINDS, SUBJECTS, compOk, questionsOk };

/* ---------- LIVE ---------- */
const live = s => {
  const { sb, q, rpc } = s._space, me = () => s._space.me();
  return {
    async setInterests(list) { const want = [...new Set((list || []).filter(x => PRODUCT_IDS.includes(x)))]; const v = await rpc('set_interests', { p_list: want }); STEM.rememberProducts(STEM.state.user, want);
      // the updated database returns the exact list; one that is not updated yet returns the old five products, so this browser's list is the exact one
      const out = STEM.sameProducts(v, want) ? want : v; if (STEM.state.user) STEM.state.user.interests = out; return out; },
    chooseAccount: (kind, code = '', school = '', details = {}) => rpc('choose_account', { p_kind: kind, p_code: String(code || '').trim(), p_school: String(school || '').trim(), p_details: details || {} }),
    // the list comes from the function; teams, rounds and results are columns the row-level security already allows
    async listCompetitions() { const [list, more] = await Promise.all([rpc('competition_list'), q(sb().from('competitions').select('id,team_max,previous_id,results_at,certs_at,banner_url,team_min,eligibility,kind')).catch(() => q(sb().from('competitions').select('id,team_max,previous_id,results_at,certs_at')).catch(() => []))]); return (list || []).map(c => ({ team_max: 1, team_min: 1, banner_url: '', eligibility: '', previous_id: null, ...c, ...(more.find(x => x.id === c.id) || {}) })); },
    competitionRounds: id => rpc('competition_rounds', { p_comp: id }),
    createTeam: (id, name, forSchool = false) => rpc('create_competition_team', { p_comp: id, p_name: name, p_for_school: !!forSchool }),
    joinTeam: code => rpc('join_competition_team', { p_code: code }),
    myTeam: id => rpc('my_competition_team', { p_comp: id }),
    leaveCompetition: id => rpc('leave_competition', { p_comp: id }),
    finishCompetition: id => rpc('finish_competition', { p_comp: id }),
    advanceCompetition: (id, top) => rpc('advance_competition', { p_comp: id, p_top: parseInt(top, 10) || 0 }),
    issueCompetitionCertificates: id => rpc('issue_competition_certificates', { p_comp: id }),
    async getCompetition(id) { const [row] = await q(sb().from('competitions').select('*').eq('id', id)); if (!row) return null; const meta = ((await rpc('competition_list')) || []).find(x => x.id === id) || {}; return { ...meta, ...row }; },
    async competitionQuestions(id, withKeys = false) {
      const qs = await q(sb().from('competition_questions').select('*').eq('competition_id', id).order('position'));
      if (withKeys && qs.length) { const keys = await q(sb().from('competition_keys').select('*').in('question_id', qs.map(x => x.id))); qs.forEach(x => { const k = keys.find(y => y.question_id === x.id); x.correct = k ? k.correct : 0; }); }
      return qs;
    },
    async saveCompetition(c, questions) {
      const f = compOk(c); let id = c.id;
      if (id) await q(sb().from('competitions').update(f).eq('id', id)); else { const r = await q(sb().from('competitions').insert({ ...f, created_by: me().id }).select('id')); id = r[0].id; }
      if (f.kind === 'quiz' && questions) {
        const qs = questionsOk(questions);
        await q(sb().from('competition_questions').delete().eq('competition_id', id));
        if (qs.length) { const made = await q(sb().from('competition_questions').insert(qs.map(({ correct, ...x }) => ({ ...x, competition_id: id }))).select('id,position'));
          await q(sb().from('competition_keys').insert(made.map(m => ({ question_id: m.id, correct: qs.find(x => x.position === m.position).correct })))); }
      }
      return id;
    },
    deleteCompetition: id => q(sb().from('competitions').delete().eq('id', id)),
    joinCompetition: (id, forSchool = false) => rpc('join_competition', { p_comp: id, p_for_school: !!forSchool }),
    startCompetition: id => rpc('start_competition', { p_comp: id }),
    submitCompetition: (id, answers = {}, link = '', note = '') => rpc('submit_competition', { p_comp: id, p_answers: answers, p_link: link, p_note: note }),
    async myCompetitionEntry(id) { if (!me()) return null; const r = await q(sb().from('competition_entries').select('*').eq('competition_id', id).eq('user_id', me().id)); return r[0] || null; },
    competitionBoard: id => rpc('competition_board', { p_comp: id }),
    competitionSchoolBoard: id => rpc('competition_school_board', { p_comp: id }),
    async competitionEntries(id) { const [rows, ids, teams] = await Promise.all([rpc('competition_entries_for', { p_comp: id }), q(sb().from('competition_entries').select('id,team_id').eq('competition_id', id)), q(sb().from('competition_teams').select('id,name').eq('competition_id', id)).catch(() => [])]);
      return rows.map(r => { const t = teams.find(x => x.id === (ids.find(y => y.id === r.id) || {}).team_id); return { ...r, team_id: t ? t.id : null, team: t ? t.name : '' }; }); },
    judgeEntry: (entry, score, feedback = '') => rpc('judge_competition_entry', { p_entry: entry, p_score: +score, p_feedback: feedback })
  };
};

/* ---------- DEMO ---------- */
/* @demo-only const demo = () => ({}); */
const demo = s => {
  const S = s._space, { db, save, uid, nowISO, schoolOf, staffIn } = S, me = () => S.me();
  const copy = v => v === undefined ? undefined : JSON.parse(JSON.stringify(v));
  const run = f => { try { const v = f(); save(); return Promise.resolve(copy(v)); } catch (e) { return Promise.reject(e); } };
  const isPA = () => !!me() && me().role === 'admin';
  const SA = sid => isPA() || (!!me() && !!sid && schoolOf(me()) === sid && me().role === 'teacher' && (db().memberships || []).some(m => m.user_id === me().id && m.school_id === sid && m.role === 'school_admin'));
  const schools = () => db().schools || [STEM.DEMO_SCHOOL];
  const T = () => { const d = db(); ['competitions', 'competition_questions', 'competition_keys', 'competition_entries', 'competition_teams', 'certificates'].forEach(k => { d[k] = d[k] || []; }); seed(d); return d; };
  const seed = d => {
    if (d.compete_seeded) return; d.compete_seeded = true;
    const day = 864e5, now = Date.now(), admin = (d.users.find(u => u.role === 'admin') || {}).id || null;
    const add = (c, qs = []) => { const id = uid(); d.competitions.push({ id, created_by: admin, created_at: nowISO(), school_id: null, visibility: 'public', for_schools: true, status: 'published', minutes: null, prize: '', details: '', ...c });
      qs.forEach(([prompt, options, correct, points = 1], i) => { const qid = uid(); d.competition_questions.push({ id: qid, competition_id: id, position: i + 1, prompt, options, points }); d.competition_keys.push({ question_id: qid, correct }); }); };
    add({ title: 'Supademy Science Cup', subject: 'General knowledge', kind: 'quiz', color: '#e11d48', minutes: 15, prize: 'Certificates for the top 10, and a trophy for the best school',
      summary: 'Eight quick questions across physics, chemistry, biology and maths. Compete alone or for your school.', details: 'Everyone with a Supademy account can take part, once.\nYou have 15 minutes after you open the questions.\nThe best five scores of each school count for the school.',
      starts_at: new Date(now - day).toISOString(), ends_at: new Date(now + 10 * day).toISOString() },
      [['What is the unit of force?', ['Joule', 'Newton', 'Watt', 'Pascal'], 1], ['Which gas do plants take in for photosynthesis?', ['Oxygen', 'Nitrogen', 'Carbon dioxide', 'Hydrogen'], 2], ['What is 15% of 200?', ['15', '30', '20', '35'], 1, 2],
       ['What is the chemical symbol for sodium?', ['So', 'Sd', 'Na', 'S'], 2], ['Which organ pumps blood around the body?', ['Lungs', 'Heart', 'Liver', 'Kidney'], 1], ['Solve: 3x + 5 = 20', ['x = 3', 'x = 5', 'x = 15', 'x = 25'], 1, 2],
       ['Light travels fastest in…', ['Water', 'Glass', 'Air', 'A vacuum'], 3], ['Lake Tana is the source of which river?', ['The Awash', 'The Blue Nile', 'The Omo', 'The Tekeze'], 1]]);
    add({ title: 'Hackathon: solve a problem in your town', subject: 'Engineering', kind: 'project', color: '#4f46e5', prize: 'The winning team presents to the Supademy team',
      summary: 'Build something that helps your town: a water filter, a solar charger, an app, a better school timetable. Share a link to your project.', details: 'Work alone or with friends (one person hands in).\nShare a link (a video, photos, a document or code) starting with https://.\nJudges look at the idea, how well it works, and how clearly you explain it.',
      starts_at: new Date(now - 2 * day).toISOString(), ends_at: new Date(now + 20 * day).toISOString() });
    add({ title: 'History and Amharic bee', subject: 'History', kind: 'quiz', color: '#0f766e', minutes: 10, summary: 'Questions about Ethiopian history and the Amharic language. Opens next week.',
      starts_at: new Date(now + 7 * day).toISOString(), ends_at: new Date(now + 14 * day).toISOString() },
      [['Which city was the capital of Ethiopia before Addis Ababa?', ['Gondar', 'Entoto', 'Harar', 'Aksum'], 1]]);
  };
  const C = id => T().competitions.find(c => c.id === id);
  const organizes = c => !!c && !!me() && (isPA() || c.created_by === me().id || (!!c.school_id && SA(c.school_id)));
  const visible = c => !!c && ((c.status !== 'draft' && (c.visibility === 'public' || (!!me() && c.school_id === schoolOf(me())))) || organizes(c));
  const mayHost = (sid, vis) => isPA() || (!!sid && !!me() && staffIn(sid) && (vis === 'school' || SA(sid)));
  const school = id => schools().find(x => x.id === id) || null;
  const short = n => { const p = String(n || '').trim().split(/\s+/); return p[0] + (p[1] ? ' ' + p[1][0] + '.' : ''); };
  const row = c => { const sc = school(c.school_id), mine = me() && T().competition_entries.find(e => e.competition_id === c.id && e.user_id === me().id);
    return { ...c, school_name: sc ? sc.name : null, school_slug: sc ? sc.slug : null, entrants: T().competition_entries.filter(e => e.competition_id === c.id).length, mine: mine ? mine.status : null, organizer: organizes(c), questions: T().competition_questions.filter(x => x.competition_id === c.id).length }; };
  const E_ = id => T().competition_entries.filter(e => e.competition_id === id), myE = id => me() && E_(id).find(e => e.user_id === me().id);
  const begun = e => e.status !== 'joined' || !!e._started, team = id => T().competition_teams.find(t => t.id === id);
  // one row for each person or team with a result: a team counts once
  const units = id => { const seen = new Set(), list = E_(id).filter(e => e.score != null && !seen.has(e.team_id || e.id) && seen.add(e.team_id || e.id)).sort((a, b) => b.score - a.score || String(a.submitted_at).localeCompare(String(b.submitted_at))); return list.map(e => ({ ...e, place: list.filter(x => x.score > e.score).length + 1 })); };
  const board = id => { const c = C(id); if (!visible(c)) return [];
    return units(id).slice(0, 50).map(e => { const u = db().users.find(x => x.id === e.user_id) || {}; return { rank: e.place, name: e.team_id ? (team(e.team_id) || {}).name || '' : short(u.full_name || u.username), school: (school(e.school_id) || {}).name || null, score: e.score, max_score: e.max_score, is_me: !!me() && (e.team_id ? (myE(id) || {}).team_id === e.team_id : e.user_id === me().id) }; }); };
  const orgOnly = id => { const c = C(id); if (!organizes(c)) throw new Error('Only the organizers can do this'); return c; };
  const canCompete = c => { if (!me()) throw new Error('Log in or create an account to join'); if (!c || c.status !== 'published' || !visible(c)) throw new Error('This competition is not open'); if (new Date(c.ends_at) <= Date.now()) throw new Error('This competition has finished');
    if (c.previous_id) throw new Error('People reach this round from the round before'); if (organizes(c)) throw new Error('You run this competition, so you cannot compete in it');
    if ((T().competition_judges || []).some(j => j.competition_id === c.id && j.user_id === me().id)) throw new Error('You are a judge of this competition, so you cannot compete in it'); };
  const addEntry = (id, user_id, school_id, team_id = null, community_id = null) => { const e = { id: uid(), competition_id: id, user_id, school_id, community_id, team_id, answers: {}, link: '', note: '', score: null, max_score: null, status: 'joined', feedback: '', started_at: nowISO(), submitted_at: null }; T().competition_entries.push(e); return e; };
  // the rows that share one result: my own, or my team's (then I must be its captain)
  const myRows = id => { const e = myE(id); if (!e) throw new Error('Join the competition first'); if (!e.team_id) return [e]; if ((team(e.team_id) || {}).captain_id !== me().id) throw new Error('Only the team\'s captain can do this'); return E_(id).filter(x => x.team_id === e.team_id); };
  const newCode = () => Array.from({ length: 8 }, () => 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'[Math.floor(Math.random() * 31)]).join('');
  const tell = (u, kind, title, body, link) => STEM.demoNotify && STEM.demoNotify(u, kind, title, body, link), log = (a, c, d) => STEM.demoAudit && STEM.demoAudit(a, 'competition', c.id, { title: c.title, ...d });
  const chain = id => { let c = C(id); while (c && c.previous_id) c = C(c.previous_id); const out = []; while (c) { out.push(c); const p = c.id; c = T().competitions.find(x => x.previous_id === p); } return out; };
  const guardSave = (f, old) => {
    const prev = f.previous_id && C(f.previous_id), any = old && E_(old.id).length;
    if (old) {
      if (old.results_at && (f.status !== 'closed' || +new Date(f.starts_at) !== +new Date(old.starts_at) || +new Date(f.ends_at) !== +new Date(old.ends_at))) throw new Error('The results are published, so the dates and status can no longer change');
      if (any && (f.kind !== old.kind || f.team_max !== (old.team_max || 1) || (f.team_min || 1) !== (old.team_min || 1) || f.previous_id !== (old.previous_id || null))) throw new Error('People have joined, so the kind, teams and rounds can no longer change');
      if (f.minutes !== old.minutes && E_(old.id).some(begun)) throw new Error('Someone has started, so the time limit can no longer change');
      if (f.status === 'draft' && old.status !== 'draft' && any) throw new Error('People have joined, so it cannot become a draft again');
      if (T().competitions.some(x => x.previous_id === old.id && new Date(x.starts_at) < new Date(f.ends_at))) throw new Error('The next round starts before this one would end');
    }
    if (!f.previous_id) return;
    if (!prev || !organizes(prev)) throw new Error('Only the organizers can add a round');
    if (!old && prev.certs_at) throw new Error('The certificates are given, so this competition is over');
    if (!old && T().competitions.some(x => x.previous_id === prev.id)) throw new Error('This round already has a next round');
    const end = Math.min(+new Date(prev.ends_at), prev.results_at ? +new Date(prev.results_at) : Infinity);
    if (new Date(f.starts_at) < end && (!old || +new Date(f.starts_at) !== +new Date(old.starts_at))) throw new Error('A round starts after the round before it ends');
    Object.assign(f, { team_max: prev.team_max || 1, team_min: prev.team_min || 1, visibility: prev.visibility, school_id: prev.school_id, for_schools: prev.for_schools });
  };
  s._arena = { S, T, C, E_, myE, units, team, organizes, visible, school, schools, short, begun, addEntry, myRows, tell, log, chain, newCode, orgOnly, canCompete, row, run, isPA, SA, mayHost, copy };   // Supademy 3.2: the arena's demo rules (store-arena.js) build on these
  return {
    setInterests: list => run(() => { const u = me(); if (!u) throw new Error('Log in first'); const v = [...new Set((list || []).filter(x => PRODUCT_IDS.includes(x)))]; const du = db().users.find(x => x.id === u.id); du.interests = v; u.interests = v; if (STEM.state.user) STEM.state.user.interests = v; return v; }),
    chooseAccount: (kind, code = '', slug = '', details = {}) => run(() => {
      const u = me(); if (!u) throw new Error('Log in first'); const du = db().users.find(x => x.id === u.id);
      if (du.role !== 'pending' || !du.via) return du.role;
      const set = o => { Object.assign(du, o); Object.assign(u, o); };
      if (kind === 'student') { if (String(code).trim()) { const cls = (db().classes || []).find(c => c.code === String(code).trim().toUpperCase() && !c.archived); if (!cls) throw new Error('That class code is not right. Check it with your teacher.');
          set({ role: 'student', school_id: cls.school_id === undefined ? (STEM.DEMO_SCHOOL || {}).id : cls.school_id, independent: cls.school_id === null, grade: details.grade || du.grade }); db().class_members.push({ class_id: cls.id, user_id: du.id, role: 'student', joined_at: nowISO() }); return 'student'; }
        set({ role: 'student', school_id: null, independent: true, grade: details.grade || du.grade }); return 'student'; }
      if (kind === 'teacher') { const sc = schools().find(x => x.slug === String(slug).trim() && x.status === 'active'); if (!sc) throw new Error('Choose your school.');
        const sec = (db().school_secrets || {})[sc.id]; if (String(code).trim()) { if (!sec || String(code).trim().toUpperCase() !== sec) throw new Error('That teacher code is not right. Check it with your school admin, or leave it empty to ask to join.'); set({ role: 'teacher', school_id: sc.id, independent: false }); return 'teacher'; }
        if (sc.teacher_requests === false) throw new Error(`${sc.name} adds teachers with its teacher code only. Ask your school admin for it.`); set({ school_id: sc.id, independent: false, via: '' }); return 'pending'; }
      if (['educator', 'parent', 'tutor'].includes(kind)) { set({ role: kind, school_id: null, independent: true }); return kind; }
      if (kind === 'school') { if (String(details.name || '').trim().length < 2) throw new Error('Type the school\'s name.'); if (!details.phone && !details.email) throw new Error('Give a phone number or an email address so we can reach you.');
        db().school_requests = db().school_requests || []; db().school_requests.unshift({ id: uid(), user_id: du.id, school_name: details.name, city: details.city || '', region: details.region || '', country: details.country || '', contact_name: du.full_name, phone: details.phone || '', email: details.email || '', message: details.message || '', status: 'new', created_at: nowISO() }); set({ via: '' }); return 'pending'; }
      throw new Error('Choose what kind of account you want');
    }),
    listCompetitions: () => run(() => T().competitions.filter(visible).map(row).sort((a, b) => (new Date(a.ends_at) < Date.now()) - (new Date(b.ends_at) < Date.now()) || String(b.starts_at).localeCompare(String(a.starts_at)))),
    getCompetition: id => run(() => { const c = C(id); return visible(c) ? row(c) : null; }),
    competitionQuestions: (id, withKeys = false) => run(() => { const c = C(id); const mine = me() && T().competition_entries.find(e => e.competition_id === id && e.user_id === me().id);
      if (!organizes(c) && !(mine && begun(mine) && new Date(c.starts_at) <= Date.now() && c.status !== 'draft')) return [];
      return T().competition_questions.filter(x => x.competition_id === id).sort((a, b) => a.position - b.position).map(x => withKeys && organizes(c) ? { ...x, correct: (T().competition_keys.find(k => k.question_id === x.id) || {}).correct || 0 } : { ...x }); }),
    saveCompetition: (c, questions) => run(() => { if (!me()) throw new Error('Log in first'); const f = compOk(c); let id = c.id; if (!id || organizes(C(id))) guardSave(f, id ? C(id) : null);
      if (id) { const old = C(id); if (!organizes(old)) throw new Error('Only the organizers can change it'); if (!(mayHost(f.school_id, f.visibility) || f.visibility === 'school')) throw new Error('Only school admins and the Supademy team can run a public competition'); Object.assign(old, f); chain(id).forEach((x, i, l) => { if (i) Object.assign(x, { team_max: l[0].team_max || 1, team_min: l[0].team_min || 1, visibility: l[0].visibility, school_id: l[0].school_id, for_schools: l[0].for_schools }); }); }
      else { if (!mayHost(f.school_id, f.visibility)) throw new Error(f.visibility === 'public' ? 'Only school admins and the Supademy team can run a public competition. Teachers can run one for their own school.' : 'Only the school\'s teachers can run a competition for it'); id = uid(); T().competitions.push({ ...f, id, created_by: me().id, created_at: nowISO() }); }
      if (f.kind === 'quiz' && questions) { if (E_(id).some(begun)) throw new Error('Someone has started, so the questions can no longer change'); const qs = questionsOk(questions), old = T().competition_questions.filter(x => x.competition_id === id).map(x => x.id);
        T().competition_questions = T().competition_questions.filter(x => x.competition_id !== id); T().competition_keys = T().competition_keys.filter(k => !old.includes(k.question_id));
        qs.forEach(({ correct, ...x }) => { const qid = uid(); T().competition_questions.push({ ...x, id: qid, competition_id: id }); T().competition_keys.push({ question_id: qid, correct }); }); }
      return id; }),
    deleteCompetition: id => run(() => { if (!organizes(C(id))) throw new Error('Only the organizers can delete it'); const l = chain(id), gone = new Set(l.slice(l.findIndex(x => x.id === id)).map(x => x.id)); log('competition.delete', C(id), {}); T().competitions = T().competitions.filter(c => !gone.has(c.id)); ['competition_entries', 'competition_teams', 'competition_questions'].forEach(k => { T()[k] = T()[k].filter(e => !gone.has(e.competition_id)); }); }),
    joinCompetition: (id, forSchool = false) => run(() => { const c = C(id), e = myE(id); if (e) return e.id; canCompete(c);
      if ((c.team_max || 1) > 1) throw new Error('This competition is for teams: make a team, or join one with its code'); return addEntry(id, me().id, forSchool && c.for_schools ? schoolOf(me()) || null : null).id; }),
    competitionRounds: id => run(() => chain(id).map((c, i) => ({ id: c.id, round: i + 1, title: c.title, kind: c.kind, starts_at: c.starts_at, ends_at: c.ends_at, status: c.status, results_at: c.results_at || null, mine: !!myE(c.id) })).filter(x => visible(C(x.id)))),
    createTeam: (id, name, forSchool = false) => run(() => { const c = C(id), n = String(name || '').trim().replace(/\s+/g, ' '); canCompete(c); if ((c.team_max || 1) < 2) throw new Error('This competition is not for teams'); if (myE(id)) throw new Error('You are already in this competition');
      if (n.length < 2 || n.length > 40) throw new Error('Give the team a name of 2 to 40 letters'); if (STEM.COMMUNITY && STEM.COMMUNITY.hasContact(n)) throw new Error('Please do not share phone numbers or email addresses here');
      if (T().competition_teams.some(t => t.competition_id === id && t.name.toLowerCase() === n.toLowerCase())) throw new Error('Another team already has this name');
      const sid = forSchool && c.for_schools ? schoolOf(me()) || null : null, t = { id: uid(), competition_id: id, name: n, code: newCode(), captain_id: me().id, school_id: sid, created_at: nowISO() }; T().competition_teams.push(t); addEntry(id, me().id, sid, t.id); return t.id; }),
    joinTeam: code => run(() => { if (!me()) throw new Error('Log in or create an account to join'); const t = T().competition_teams.find(x => x.code === String(code || '').toUpperCase().replace(/[\s-]/g, '')); if (!t) throw new Error('No team has this code');
      const c = C(t.competition_id), e = myE(c.id), rows = E_(c.id).filter(x => x.team_id === t.id); if (e && e.team_id === t.id) return c.id; canCompete(c); if (e) throw new Error('You are already in this competition');
      if (rows.some(begun)) throw new Error('This team has already started'); if (rows.length >= c.team_max) throw new Error('This team is full'); if (t.school_id && t.school_id !== schoolOf(me())) throw new Error('This team competes for its school, so only people of that school can join it');
      addEntry(c.id, me().id, t.school_id, t.id); tell(t.captain_id, 'competition.team', short(me().full_name) + ' joined your team', t.name, '#competition/' + c.id); return c.id; }),
    myTeam: id => run(() => { const e = myE(id), t = e && e.team_id && team(e.team_id); if (!t) return null; const full = u => u.id === me().id || ['teacher', 'admin'].includes(me().role) || (schoolOf(u) && schoolOf(u) === schoolOf(me()));
      return { id: t.id, name: t.name, code: t.code, school: (school(t.school_id) || {}).name || null, captain: t.captain_id === me().id, members: E_(id).filter(x => x.team_id === t.id).map(x => { const u = db().users.find(y => y.id === x.user_id) || {}; return { name: full(u) ? u.full_name : short(u.full_name), captain: u.id === t.captain_id, me: u.id === me().id }; }).sort((a, b) => b.captain - a.captain) }; }),
    leaveCompetition: id => run(() => { const e = myE(id); if (!e) return; if (begun(e)) throw new Error('You have started, so you can no longer leave'); T().competition_entries = T().competition_entries.filter(x => x !== e); const t = e.team_id && team(e.team_id); if (!t) return;
      const rest = E_(id).filter(x => x.team_id === t.id); if (!rest.length) T().competition_teams = T().competition_teams.filter(x => x !== t); else if (t.captain_id === e.user_id) t.captain_id = rest[0].user_id; }),
    startCompetition: id => run(() => { const c = C(id), e = myE(id); if (!e) throw new Error('Join the competition first'); if (begun(e)) return e.started_at;
      if (new Date(c.starts_at) > Date.now()) throw new Error('The competition has not started yet'); if (new Date(c.ends_at) < Date.now() || c.status !== 'published') throw new Error('The competition has finished');
      const at = nowISO(); myRows(id).forEach(x => Object.assign(x, { _started: true, started_at: at })); return at; }),
    submitCompetition: (id, answers = {}, link = '', note = '') => run(() => { const c = C(id), e = myE(id);
      if (!c || !e) throw new Error('Join the competition first'); const rows = myRows(id), all = o => rows.forEach(x => Object.assign(x, o)); if (e.status !== 'joined') throw new Error('You have already handed in');
      if (new Date(c.starts_at) > Date.now()) throw new Error('The competition has not started yet'); if (Date.now() > new Date(c.ends_at).getTime() + 120e3 || c.status !== 'published') throw new Error('The competition has finished');
      if (c.kind === 'quiz') { if (!begun(e)) throw new Error('Open the questions first'); if (c.minutes && Date.now() > new Date(e.started_at).getTime() + (c.minutes + 1) * 60e3) throw new Error('Your time is up');
        let sc = 0, mx = 0; T().competition_questions.filter(x => x.competition_id === id).forEach(x => { mx += x.points; const k = T().competition_keys.find(y => y.question_id === x.id); if (k && String(answers[x.id]) === String(k.correct)) sc += x.points; });
        all({ answers, score: sc, max_score: mx, status: 'submitted', submitted_at: nowISO() });
        return { score: sc, max_score: mx, rank: units(id).filter(x => x.score > sc).length + 1 }; }
      const l = String(link || '').trim(); if (!/^https:\/\/\S{4,}$/i.test(l)) throw new Error('Add a link to your project (it starts with https://)');
      all({ link: l.slice(0, 300), note: String(note || '').slice(0, 2000), status: 'submitted', submitted_at: nowISO() }); return { submitted: true }; }),
    finishCompetition: id => run(() => { const c = orgOnly(id); if (c.results_at) return; if (c.status === 'draft') throw new Error('This is still a draft'); if (c.status === 'published' && new Date(c.ends_at) > Date.now()) throw new Error('People can still hand in. Wait until it ends, or close it first.');
      const left = new Set(E_(id).filter(e => e.status === 'submitted' && e.score == null).map(e => e.team_id || e.id)).size; if (left) throw new Error(`Some entries are not judged yet (${left})`);
      Object.assign(c, { status: 'closed', results_at: nowISO() }); log('competition.results', c, { results: units(id).length }); E_(id).filter(e => e.score != null).forEach(e => tell(e.user_id, 'competition.results', 'The results are out', c.title, '#competition/' + id)); }),
    advanceCompetition: (id, top) => run(() => { const c = orgOnly(id), nx = T().competitions.find(x => x.previous_id === id), n = parseInt(top, 10); if (!c.results_at) throw new Error('Publish the results of this round first'); if (!nx) throw new Error('Make the next round first');
      if (nx.status !== 'published' || new Date(nx.ends_at) <= Date.now()) throw new Error('The next round is not open. Publish it first.'); if (!(n >= 1)) throw new Error('Choose how many go on'); let sent = 0;
      units(id).filter(u => u.place <= n).forEach(u => { let t2 = null; if (u.team_id) { const t = team(u.team_id); t2 = T().competition_teams.find(x => x.competition_id === nx.id && x.name.toLowerCase() === t.name.toLowerCase()); if (!t2) { t2 = { ...t, id: uid(), competition_id: nx.id, code: newCode(), created_at: nowISO() }; T().competition_teams.push(t2); } }
        const add = E_(id).filter(e => e.id === u.id || (u.team_id && e.team_id === u.team_id)).filter(e => !E_(nx.id).some(x => x.user_id === e.user_id)); add.forEach(e => { addEntry(nx.id, e.user_id, e.school_id, t2 && t2.id, e.community_id); tell(e.user_id, 'competition.advanced', 'You are in the next round!', nx.title, '#competition/' + nx.id); }); if (add.length) sent++; });
      log('competition.advance', c, { to: nx.id, top: n, sent }); return sent; }),
    issueCompetitionCertificates: id => run(() => { const c = orgOnly(id), l = chain(id); if (l[l.length - 1].id !== id) throw new Error('Give the certificates from the last round'); if (!c.results_at) throw new Error('Publish the results first'); if (c.certs_at) return 0;
      const sub = 'competition:' + l[0].id, done = new Set(); let n = 0;
      l.slice().reverse().forEach((r, back) => { const us = units(r.id); E_(r.id).filter(e => e.score != null && !done.has(e.user_id)).forEach(e => { done.add(e.user_id); if (T().certificates.some(x => x.user_id === e.user_id && x.subject_id === sub)) return;
        const pl = us.find(u => (u.team_id || u.id) === (e.team_id || e.id)).place, win = back === 0 && pl <= 3; T().certificates.push({ id: uid(), user_id: e.user_id, subject_id: sub, level: win ? 3 : back === 0 && l.length > 1 ? 2 : 1, code: 'ASK-COMP-' + (uid() + uid()).replace(/[^0-9a-z]/gi, '').slice(0, 10).toUpperCase(), issued_at: nowISO(), competition_id: id, title: l[0].title, place: win ? pl : null, team: e.team_id ? team(e.team_id).name : '' });
        tell(e.user_id, 'competition.certificate', 'You have a new certificate', l[0].title, '#certificates'); n++; }); });
      c.certs_at = nowISO(); log('competition.certificates', c, { certificates: n }); return n; }),
    myCompetitionEntry: id => run(() => (me() && T().competition_entries.find(x => x.competition_id === id && x.user_id === me().id)) || null),
    competitionBoard: id => run(() => board(id)),
    competitionSchoolBoard: id => run(() => { const c = C(id); if (!visible(c)) return []; const by = {};
      units(id).filter(e => e.school_id).forEach(e => { (by[e.school_id] = by[e.school_id] || []).push(e.score); });
      const list = Object.entries(by).map(([sid, sc]) => { const s2 = school(sid) || {}; sc.sort((a, b) => b - a); return { school: s2.name, slug: s2.slug, entrants: sc.length, points: sc.slice(0, 5).reduce((t, x) => t + x, 0) }; }).sort((a, b) => b.points - a.points);
      return list.map(x => ({ ...x, rank: list.filter(y => y.points > x.points).length + 1 })); }),
    competitionEntries: id => run(() => { const c = C(id); if (!organizes(c)) return [];
      return T().competition_entries.filter(e => e.competition_id === id).map(e => { const u = db().users.find(x => x.id === e.user_id) || {}; return { ...e, full_name: u.full_name, username: u.username, school_name: (school(e.school_id) || {}).name || null, team: (team(e.team_id) || {}).name || '' }; })
        .sort((a, b) => (b.score ?? -1) - (a.score ?? -1)); }),
    judgeEntry: (entry, score, feedback = '') => run(() => { const e = T().competition_entries.find(x => x.id === entry), c = e && C(e.competition_id); if (!organizes(c)) throw new Error('Only the organizers can judge');
      if (c.kind !== 'project') throw new Error('A quiz is marked by its answers'); if (c.results_at) throw new Error('The results are published, so the marks can no longer change'); if (e.status === 'joined') throw new Error('This entry has not been handed in'); const n = +score; if (!(n >= 0 && n <= 100)) throw new Error('Give marks from 0 to 100');
      log('competition.judge', c, { from: e.score, to: n });
      E_(c.id).filter(x => x === e || (e.team_id && x.team_id === e.team_id)).forEach(x => { Object.assign(x, { score: n, max_score: 100, feedback: String(feedback || '').slice(0, 1000), status: 'judged' }); tell(x.user_id, 'competition.judged', 'Your entry was judged', c.title, '#competition/' + c.id); }); })
  };
};
/* @end-demo-only */

const make = STEM.makeStore;
STEM.makeStore = () => { const s = make(); if (s.mode === 'live') Object.assign(s, live(s)); else if (s.mode === 'demo') Object.assign(s, demo(s)); return s; };
})();
