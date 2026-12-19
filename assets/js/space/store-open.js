/* A smoother start and open competitions, in the data layer, for LIVE (Supabase checks every rule) and DEMO
   (this browser copies the rules). See supabase/migrations/*_askolar_open_platform.sql.
   - setInterests: the products a person chose; their menus show those.
   - chooseAccount: finishing an account made with Google (student, teacher, parent, tutor, school…).
   - Competitions: any subject, open to everyone with an account, alone or for their school. */
(() => {
const PRODUCT_IDS = ['academy', 'studio', 'create', 'explore', 'school'];
// choices saved before Askolar 2.0 named the old products: they now live in Explore
const OLD = { tutors: 'explore', challenges: 'explore', community: 'explore' };
STEM.normalizeInterests = list => Array.isArray(list) ? [...new Set(list.map(x => OLD[x] || x).filter(x => PRODUCT_IDS.includes(x)))] : null;
// what each kind of account starts with before choosing (Askolar admins: no classes; parents: their family)
// what each kind of account starts with: Askolar sets this up from the role; people change it later in My Space
STEM.defaultInterests = role => ({ student: ['academy', 'studio', 'create', 'explore', 'school'], teacher: ['school', 'academy', 'create', 'studio', 'explore'],
  educator: ['academy', 'studio', 'create', 'explore'], parent: ['school', 'explore'], tutor: ['explore', 'academy', 'create'], admin: ['explore', 'school'], pending: ['studio', 'create', 'explore'] }[role] || ['studio', 'create', 'explore']).slice();
const KINDS = ['quiz', 'project'];
const SUBJECTS = STEM.COMPETITION_SUBJECTS = ['Mathematics', 'Physics', 'Chemistry', 'Biology', 'Coding', 'Engineering', 'English', 'Amharic', 'History', 'Geography', 'Art and design', 'General knowledge'];
const hex = c => /^#[0-9a-f]{6}$/i.test(c || '') ? c : '#e11d48';
const compOk = c => {
  const title = String(c.title || '').trim(); if (title.length < 3) throw new Error('Give the competition a title (3 letters or more)');
  if (!c.starts_at || !c.ends_at) throw new Error('Choose when it starts and ends');
  const s = new Date(c.starts_at), e = new Date(c.ends_at); if (isNaN(s) || isNaN(e)) throw new Error('Choose when it starts and ends'); if (e <= s) throw new Error('It must end after it starts');
  const m = c.minutes === '' || c.minutes == null ? null : parseInt(c.minutes, 10); if (m !== null && !(m >= 1 && m <= 600)) throw new Error('The time limit is from 1 to 600 minutes');
  const visibility = c.visibility === 'school' ? 'school' : 'public';
  if (visibility === 'school' && !c.school_id) throw new Error('A competition for one school needs a school');
  return { title: title.slice(0, 120), subject: String(c.subject || '').trim().slice(0, 60), kind: KINDS.includes(c.kind) ? c.kind : 'quiz', summary: String(c.summary || '').trim().slice(0, 300),
    details: String(c.details || '').slice(0, 5000), prize: String(c.prize || '').trim().slice(0, 200), color: hex(c.color), starts_at: s.toISOString(), ends_at: e.toISOString(), minutes: m,
    visibility, school_id: c.school_id || null, for_schools: c.for_schools !== false, status: ['draft', 'published', 'closed'].includes(c.status) ? c.status : 'draft' };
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
    async setInterests(list) { const v = await rpc('set_interests', { p_list: (list || []).filter(x => PRODUCT_IDS.includes(x)) }); if (STEM.state.user) STEM.state.user.interests = v; return v; },
    chooseAccount: (kind, code = '', school = '', details = {}) => rpc('choose_account', { p_kind: kind, p_code: String(code || '').trim(), p_school: String(school || '').trim(), p_details: details || {} }),
    listCompetitions: () => rpc('competition_list'),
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
    competitionEntries: id => rpc('competition_entries_for', { p_comp: id }),
    judgeEntry: (entry, score, feedback = '') => rpc('judge_competition_entry', { p_entry: entry, p_score: +score, p_feedback: feedback })
  };
};

/* ---------- DEMO ---------- */
const demo = s => {
  const S = s._space, { db, save, uid, nowISO, schoolOf, staffIn } = S, me = () => S.me();
  const copy = v => v === undefined ? undefined : JSON.parse(JSON.stringify(v));
  const run = f => { try { const v = f(); save(); return Promise.resolve(copy(v)); } catch (e) { return Promise.reject(e); } };
  const isPA = () => !!me() && me().role === 'admin';
  const SA = sid => isPA() || (!!me() && !!sid && schoolOf(me()) === sid && me().role === 'teacher' && (db().memberships || []).some(m => m.user_id === me().id && m.school_id === sid && m.role === 'school_admin'));
  const schools = () => db().schools || [STEM.DEMO_SCHOOL];
  const T = () => { const d = db(); ['competitions', 'competition_questions', 'competition_keys', 'competition_entries'].forEach(k => { d[k] = d[k] || []; }); seed(d); return d; };
  const seed = d => {
    if (d.compete_seeded) return; d.compete_seeded = true;
    const day = 864e5, now = Date.now(), admin = (d.users.find(u => u.role === 'admin') || {}).id || null;
    const add = (c, qs = []) => { const id = uid(); d.competitions.push({ id, created_by: admin, created_at: nowISO(), school_id: null, visibility: 'public', for_schools: true, status: 'published', minutes: null, prize: '', details: '', ...c });
      qs.forEach(([prompt, options, correct, points = 1], i) => { const qid = uid(); d.competition_questions.push({ id: qid, competition_id: id, position: i + 1, prompt, options, points }); d.competition_keys.push({ question_id: qid, correct }); }); };
    add({ title: 'Askolar Science Cup', subject: 'General knowledge', kind: 'quiz', color: '#e11d48', minutes: 15, prize: 'Certificates for the top 10, and a trophy for the best school',
      summary: 'Eight quick questions across physics, chemistry, biology and maths. Compete alone or for your school.', details: 'Everyone with an Askolar account can take part, once.\nYou have 15 minutes after you open the questions.\nThe best five scores of each school count for the school.',
      starts_at: new Date(now - day).toISOString(), ends_at: new Date(now + 10 * day).toISOString() },
      [['What is the unit of force?', ['Joule', 'Newton', 'Watt', 'Pascal'], 1], ['Which gas do plants take in for photosynthesis?', ['Oxygen', 'Nitrogen', 'Carbon dioxide', 'Hydrogen'], 2], ['What is 15% of 200?', ['15', '30', '20', '35'], 1, 2],
       ['What is the chemical symbol for sodium?', ['So', 'Sd', 'Na', 'S'], 2], ['Which organ pumps blood around the body?', ['Lungs', 'Heart', 'Liver', 'Kidney'], 1], ['Solve: 3x + 5 = 20', ['x = 3', 'x = 5', 'x = 15', 'x = 25'], 1, 2],
       ['Light travels fastest in…', ['Water', 'Glass', 'Air', 'A vacuum'], 3], ['Lake Tana is the source of which river?', ['The Awash', 'The Blue Nile', 'The Omo', 'The Tekeze'], 1]]);
    add({ title: 'Hackathon: solve a problem in your town', subject: 'Engineering', kind: 'project', color: '#7c3aed', prize: 'The winning team presents to the Askolar team',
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
  const board = id => { const c = C(id); if (!visible(c)) return [];
    const list = T().competition_entries.filter(e => e.competition_id === id && e.score != null).sort((a, b) => b.score - a.score || String(a.submitted_at).localeCompare(String(b.submitted_at)));
    return list.slice(0, 50).map(e => { const u = db().users.find(x => x.id === e.user_id) || {}; return { rank: list.filter(x => x.score > e.score).length + 1, name: short(u.full_name || u.username), school: (school(e.school_id) || {}).name || null, score: e.score, max_score: e.max_score, is_me: !!me() && e.user_id === me().id }; }); };
  return {
    setInterests: list => run(() => { const u = me(); if (!u) throw new Error('Log in first'); const v = [...new Set((list || []).filter(x => PRODUCT_IDS.includes(x)))].sort(); const du = db().users.find(x => x.id === u.id); du.interests = v; u.interests = v; if (STEM.state.user) STEM.state.user.interests = v; return v; }),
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
      if (!organizes(c) && !(mine && new Date(c.starts_at) <= Date.now() && c.status !== 'draft')) return [];
      return T().competition_questions.filter(x => x.competition_id === id).sort((a, b) => a.position - b.position).map(x => withKeys && organizes(c) ? { ...x, correct: (T().competition_keys.find(k => k.question_id === x.id) || {}).correct || 0 } : { ...x }); }),
    saveCompetition: (c, questions) => run(() => { if (!me()) throw new Error('Log in first'); const f = compOk(c); let id = c.id;
      if (id) { const old = C(id); if (!organizes(old)) throw new Error('Only the organizers can change it'); if (!(mayHost(f.school_id, f.visibility) || f.visibility === 'school')) throw new Error('Only school admins and the Askolar team can run a public competition'); Object.assign(old, f); }
      else { if (!mayHost(f.school_id, f.visibility)) throw new Error(f.visibility === 'public' ? 'Only school admins and the Askolar team can run a public competition. Teachers can run one for their own school.' : 'Only the school\'s teachers can run a competition for it'); id = uid(); T().competitions.push({ ...f, id, created_by: me().id, created_at: nowISO() }); }
      if (f.kind === 'quiz' && questions) { const qs = questionsOk(questions), old = T().competition_questions.filter(x => x.competition_id === id).map(x => x.id);
        T().competition_questions = T().competition_questions.filter(x => x.competition_id !== id); T().competition_keys = T().competition_keys.filter(k => !old.includes(k.question_id));
        qs.forEach(({ correct, ...x }) => { const qid = uid(); T().competition_questions.push({ ...x, id: qid, competition_id: id }); T().competition_keys.push({ question_id: qid, correct }); }); }
      return id; }),
    deleteCompetition: id => run(() => { if (!organizes(C(id))) throw new Error('Only the organizers can delete it'); T().competitions = T().competitions.filter(c => c.id !== id); T().competition_entries = T().competition_entries.filter(e => e.competition_id !== id); }),
    joinCompetition: (id, forSchool = false) => run(() => { const u = me(); if (!u) throw new Error('Log in or create an account to join'); const c = C(id);
      if (!c || c.status !== 'published' || !visible(c)) throw new Error('This competition is not open'); if (new Date(c.ends_at) <= Date.now()) throw new Error('This competition has finished');
      let e = T().competition_entries.find(x => x.competition_id === id && x.user_id === u.id);
      if (!e) { e = { id: uid(), competition_id: id, user_id: u.id, school_id: forSchool && c.for_schools ? schoolOf(u) || null : null, answers: {}, link: '', note: '', score: null, max_score: null, status: 'joined', feedback: '', started_at: nowISO(), submitted_at: null }; T().competition_entries.push(e); }
      return e.id; }),
    startCompetition: id => run(() => { const c = C(id), e = me() && T().competition_entries.find(x => x.competition_id === id && x.user_id === me().id); if (!e) throw new Error('Join the competition first');
      if (new Date(c.starts_at) > Date.now()) throw new Error('The competition has not started yet'); if (e.status === 'joined' && !e._started) { e._started = true; e.started_at = nowISO(); } return e.started_at; }),
    submitCompetition: (id, answers = {}, link = '', note = '') => run(() => { const c = C(id), e = me() && T().competition_entries.find(x => x.competition_id === id && x.user_id === me().id);
      if (!c || !e) throw new Error('Join the competition first'); if (e.status !== 'joined') throw new Error('You have already handed in');
      if (new Date(c.starts_at) > Date.now()) throw new Error('The competition has not started yet'); if (Date.now() > new Date(c.ends_at).getTime() + 120e3) throw new Error('The competition has finished');
      if (c.kind === 'quiz') { if (c.minutes && Date.now() > new Date(e.started_at).getTime() + (c.minutes + 1) * 60e3) throw new Error('Your time is up');
        let sc = 0, mx = 0; T().competition_questions.filter(x => x.competition_id === id).forEach(x => { mx += x.points; const k = T().competition_keys.find(y => y.question_id === x.id); if (k && String(answers[x.id]) === String(k.correct)) sc += x.points; });
        Object.assign(e, { answers, score: sc, max_score: mx, status: 'submitted', submitted_at: nowISO() });
        return { score: sc, max_score: mx, rank: T().competition_entries.filter(x => x.competition_id === id && x.score > sc).length + 1 }; }
      const l = String(link || '').trim(); if (!/^https:\/\/\S{4,}$/i.test(l)) throw new Error('Add a link to your project (it starts with https://)');
      Object.assign(e, { link: l.slice(0, 300), note: String(note || '').slice(0, 2000), status: 'submitted', submitted_at: nowISO() }); return { submitted: true }; }),
    myCompetitionEntry: id => run(() => (me() && T().competition_entries.find(x => x.competition_id === id && x.user_id === me().id)) || null),
    competitionBoard: id => run(() => board(id)),
    competitionSchoolBoard: id => run(() => { const c = C(id); if (!visible(c)) return []; const by = {};
      T().competition_entries.filter(e => e.competition_id === id && e.school_id && e.score != null).forEach(e => { (by[e.school_id] = by[e.school_id] || []).push(e.score); });
      const list = Object.entries(by).map(([sid, sc]) => { const s2 = school(sid) || {}; sc.sort((a, b) => b - a); return { school: s2.name, slug: s2.slug, entrants: sc.length, points: sc.slice(0, 5).reduce((t, x) => t + x, 0) }; }).sort((a, b) => b.points - a.points);
      return list.map(x => ({ ...x, rank: list.filter(y => y.points > x.points).length + 1 })); }),
    competitionEntries: id => run(() => { const c = C(id); if (!organizes(c)) return [];
      return T().competition_entries.filter(e => e.competition_id === id).map(e => { const u = db().users.find(x => x.id === e.user_id) || {}; return { ...e, full_name: u.full_name, username: u.username, school_name: (school(e.school_id) || {}).name || null }; })
        .sort((a, b) => (b.score ?? -1) - (a.score ?? -1)); }),
    judgeEntry: (entry, score, feedback = '') => run(() => { const e = T().competition_entries.find(x => x.id === entry), c = e && C(e.competition_id); if (!organizes(c)) throw new Error('Only the organizers can judge');
      if (e.status === 'joined') throw new Error('This entry has not been handed in'); const n = +score; if (!(n >= 0 && n <= 100)) throw new Error('Give marks from 0 to 100');
      Object.assign(e, { score: n, max_score: 100, feedback: String(feedback || '').slice(0, 1000), status: 'judged' });
      (db().notifications = db().notifications || []).unshift({ id: uid(), user_id: e.user_id, kind: 'competition.judged', title: 'Your entry was judged', body: c.title, link: '#competition/' + c.id, read_at: null, created_at: nowISO() }); })
  };
};

const make = STEM.makeStore;
STEM.makeStore = () => { const s = make(); if (s.mode === 'live') Object.assign(s, live(s)); else if (s.mode === 'demo') Object.assign(s, demo(s)); return s; };
})();
