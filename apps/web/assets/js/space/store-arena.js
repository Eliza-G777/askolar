/* Supademy 3.2, stage 2: the Competition Arena, in the data layer.
   LIVE: calls the database (backend/supabase/migrations/*_askolar_arena.sql). A database without that update is not broken:
   every call that needs it falls back to what the older database can do, or says so in plain words.
   DEMO: this browser copies the same rules (public fields only, entering for a club or school, teams that a teacher confirms,
   lab challenges, rubric judging that skips your own school and club, prizes for people under 18 through school or parent,
   certificates and badges), and holds a sample cup with three schools and people without one. */
(() => {
const missing = e => /PGRST202|schema cache|could not find the function|does not exist/i.test(String((e && (e.code || '')) + ' ' + (e && e.message || '')));
const side = (v, club) => v === true ? 'school' : v === false || !v ? 'self' : v;
const TEMPLATES = STEM.COMPETE_TEMPLATES = [
  { id: 'quiz', name: 'Quiz contest', icon: 'edit', text: 'One timed quiz, marked by Supademy at once. The easiest way to start.', rounds: ['Quiz'] },
  { id: 'lab', name: 'Lab challenge', icon: 'flask', text: 'Entrants reach a target result in a Supademy lab. Supademy checks the number.', rounds: ['Lab challenge'] },
  { id: 'hackathon', name: 'Hackathon', icon: 'cube', text: 'Teams of 3 to 5 build something. Judges mark it with a rubric.', rounds: ['Project'] },
  { id: 'cup', name: 'Three-round cup', icon: 'trophy', text: 'A quiz qualifier, then a lab challenge, then a project final. The best go on.', rounds: ['Quiz', 'Lab challenge', 'Project'] }];
STEM.RUBRIC_DEFAULT = [['The idea', 'Is it useful, and is it new?', 30], ['How well it works', 'Does it do what it says?', 30], ['Explaining it', 'Is it clear to someone who has not seen it?', 20], ['Teamwork', 'Did everyone have a part?', 20]];

/* ---------- LIVE ---------- */
const live = s => {
  const { sb, q, rpc } = s._space, me = () => s._space.me();
  const soft = async (f, fb) => { try { return await f(); } catch (e) { if (missing(e)) return typeof fb === 'function' ? fb() : fb; throw e; } };
  let ready = null;
  const fallbackPublic = async id => {
    const c = await s.getCompetition(id); if (!c || c.status === 'draft' || c.visibility !== 'public') return null;
    const [rows, schools, rounds] = await Promise.all([s.competitionBoard(id).catch(() => []), s.competitionSchoolBoard(id).catch(() => []), s.competitionRounds(id).catch(() => [])]);
    return { id: c.id, root: c.id, title: c.title, subject: c.subject, kind: c.kind, summary: c.summary, rules: c.details, banner_url: '', color: c.color, eligibility: '', starts_at: c.starts_at, ends_at: c.ends_at, minutes: c.minutes, status: c.status,
      results_at: c.results_at || null, certs_at: c.certs_at || null, team_min: 1, team_max: c.team_max || 1, for_schools: c.for_schools, previous_id: c.previous_id || null, prize: c.prize, now: new Date().toISOString(),
      host: { name: c.school_name || 'Supademy', slug: c.school_slug }, lab: null, entrants: c.entrants, teams: 0, schools: schools.length, clubs: 0, rounds: rounds.map(r => ({ ...r })), prizes: c.prize ? [{ place: 1, title: c.prize, details: '' }] : [], sponsors: [], rubric: [],
      boards: { people: rows.map(r => ({ ...r })), teams: [], clubs: [], schools: schools.map(x => ({ rank: x.rank, name: x.school, slug: x.slug, entrants: x.entrants, points: x.points })) }, winners: [] };
  };
  const list = async (t, id, order) => soft(() => q(sb().from(t).select('*').eq('competition_id', id).order(order)), []);
  const replace = async (t, id, rows) => { await q(sb().from(t).delete().eq('competition_id', id)); if (rows.length) await q(sb().from(t).insert(rows.map(r => ({ ...r, competition_id: id })))); };
  return {
    arenaReady() { if (!ready) ready = rpc('competition_past_winners', { p_limit: 1 }).then(() => (STEM.arenaReady = true), e => { STEM.arenaReady = !missing(e); return STEM.arenaReady; }); return ready; },
    async competitionPublic(id) { return soft(() => rpc('competition_public', { p_comp: id }), () => fallbackPublic(id)); },
    competitionBoards: id => soft(() => rpc('competition_boards', { p_comp: id }), async () => ({ people: await s.competitionBoard(id).catch(() => []), teams: [], clubs: [], schools: [] })),
    pastWinners: (limit = 12) => soft(() => rpc('competition_past_winners', { p_limit: limit }), []),
    competitionWins: ({ school = null, community = null } = {}) => soft(() => rpc('competition_wins', { p_school: school, p_community: community }), []),
    myClubs: () => soft(() => rpc('my_competition_clubs'), []),
    enterCompetition: (id, how = 'self', club = null) => soft(() => rpc('enter_competition', { p_comp: id, p_for: side(how), p_club: club }), () => { if (side(how) === 'club') throw new Error('Entering for a club needs the Supademy update. Ask your Supademy admin.'); return rpc('join_competition', { p_comp: id, p_for_school: side(how) === 'school' }); }),
    createTeam: (id, name, how = 'self', club = null) => soft(() => rpc('make_competition_team', { p_comp: id, p_name: name, p_for: side(how), p_club: club }), () => rpc('create_competition_team', { p_comp: id, p_name: name, p_for_school: side(how) === 'school' })),
    confirmTeam: (team, coach = null) => rpc('confirm_competition_team', { p_team: team, p_coach: coach || null }),
    teamsToConfirm: () => soft(() => rpc('competition_teams_to_confirm'), []),
    setSchoolCompeting: (school, allow) => rpc('set_school_competing', { p_school: school, p_allow: !!allow }),
    async schoolCompeting(school) { try { const [r] = await q(sb().from('schools').select('allow_competitions').eq('id', school)); return !r || r.allow_competitions !== false; } catch (e) { return true; } },
    myQuestions: id => soft(() => rpc('competition_my_questions', { p_comp: id }), () => s.competitionQuestions(id)),
    submitLab: (id, value, note = '') => rpc('submit_lab_result', { p_comp: id, p_value: value === '' ? null : +value, p_note: note }),
    async competitionFromTemplate(o) { return rpc('competition_from_template', { p_template: o.template, p_title: o.title, p_school: o.school_id || null, p_visibility: o.visibility || 'public', p_starts: o.starts_at || null, p_team_min: o.team_min || null, p_team_max: o.team_max || null }); },
    openRound: id => rpc('open_competition_round', { p_comp: id }),
    closeRound: id => rpc('close_competition_round', { p_comp: id }),
    publishCompetition: id => rpc('publish_competition', { p_comp: id }),
    advancePick: (id, units) => rpc('advance_competition_pick', { p_comp: id, p_units: units }),
    listPrizes: id => list('competition_prizes', id, 'place'),
    savePrizes: (id, rows) => replace('competition_prizes', id, rows.map(r => ({ place: +r.place, title: String(r.title || '').trim(), details: String(r.details || '').trim() }))),
    listSponsors: id => list('competition_sponsors', id, 'position'),
    saveSponsors: (id, rows) => replace('competition_sponsors', id, rows.map((r, i) => ({ position: i + 1, name: String(r.name || '').trim(), url: String(r.url || '').trim(), logo_url: String(r.logo_url || '').trim() }))),
    listCriteria: id => list('competition_criteria', id, 'position'),
    saveCriteria: (id, rows) => replace('competition_criteria', id, rows.map((r, i) => ({ position: i + 1, name: String(r.name || '').trim(), details: String(r.details || '').trim(), points: +r.points || 10 }))),
    async getLabKey(id) { const r = await soft(() => q(sb().from('competition_lab_keys').select('*').eq('competition_id', id)), []); return r[0] || null; },
    async saveLabKey(id, target, tolerance) { if (!(+tolerance > 0)) throw new Error('The tolerance must be more than zero'); if (!Number.isFinite(+target) || target === '') throw new Error('Type the target number');
      await q(sb().from('competition_lab_keys').upsert({ competition_id: id, target: +target, tolerance: +tolerance })); },
    listJudges: id => soft(() => rpc('competition_judges_for', { p_comp: id }), []),
    addJudge: (id, username) => rpc('add_competition_judge', { p_comp: id, p_username: username }),
    removeJudge: (id, user) => rpc('remove_competition_judge', { p_comp: id, p_user: user }),
    judgeQueue: id => soft(() => rpc('competition_judge_queue', { p_comp: id }), []),
    judgeRubric: (entry, scores, feedback = '') => rpc('judge_competition_rubric', { p_entry: entry, p_scores: scores, p_feedback: feedback }),
    myJudging: () => soft(() => rpc('my_judging'), []),
    awardsFor: id => soft(() => rpc('competition_awards_for', { p_comp: id }), []),
    markAward: (id, handed = true) => rpc('mark_competition_award', { p_award: id, p_handed: !!handed }),
    myAwards: () => soft(() => rpc('my_competition_awards'), []),
    resultsFor: id => soft(() => rpc('competition_results_for', { p_comp: id }), []),
    // sponsors and funders (20270203120000): an older database answers null, and the pages leave these parts out
    competitionMoney: id => soft(() => rpc('competition_money', { p_comp: id }), null),
    competitionMoneyDesk: id => soft(() => rpc('competition_money_desk', { p_comp: id }), null),
    setCompetitionFunding: (id, o) => rpc('set_competition_funding', { p_comp: id, p_open: o.open !== false, p_goal: +o.goal || 0, p_share: +o.share || 0, p_note: o.note || '' }),
    offerCompetitionFund: (id, o) => rpc('offer_competition_fund', { p_comp: id, p_name: o.name || '', p_amount: +o.amount || 0, p_for: o.for_what || 'any', p_message: o.message || '', p_url: o.url || '', p_logo: o.logo_url || '', p_named: o.named !== false }),
    withdrawCompetitionFund: id => rpc('withdraw_competition_fund', { p_id: id }),
    sentCompetitionFund: (id, way = '', ref = '') => rpc('sent_competition_fund', { p_id: id, p_way: way, p_ref: ref }),
    answerCompetitionFund: (id, yes, payTo = '', answer = '') => rpc('answer_competition_fund', { p_id: id, p_yes: !!yes, p_pay_to: payTo, p_answer: answer }),
    receiveCompetitionFund: (id, arrived = true) => rpc('receive_competition_fund', { p_id: id, p_arrived: !!arrived }),
    addCompetitionSpend: (id, o) => rpc('add_competition_spend', { p_comp: id, p_kind: o.kind, p_what: o.what, p_amount: +o.amount || 0 }),
    removeCompetitionSpend: id => rpc('remove_competition_spend', { p_id: id }),
    myCompetitionFunds: () => soft(() => rpc('my_competition_funds'), null),
    competitionsToFund: (limit = 30) => soft(() => rpc('competitions_to_fund', { p_limit: limit }), [])
  };
};

/* ---------- DEMO ---------- */
/* @demo-only const demo = () => ({}); */
const demo = s => {
  const X = s._arena; if (!X) return {};
  const { S, T, C, E_, myE, units, team, organizes, visible, school, short, begun, myRows, tell, log, chain, newCode, orgOnly, canCompete, run, isPA, mayHost } = X;
  const { db, uid, nowISO, schoolOf, staffIn } = S, me = () => S.me();
  const KEYS = ['competition_prizes', 'prize_gifts', 'competition_sponsors', 'competition_criteria', 'competition_judges', 'competition_marks', 'competition_attempts', 'competition_awards', 'competition_lab_keys', 'competition_spends', 'communities', 'community_members', 'guardianships', 'badges', 'certificates'];
  const ext = () => { const d = db(); KEYS.forEach(k => { d[k] = d[k] || []; }); T(); return d; };
  const hiddenGift = (cid, place) => { const c = C(cid); return !(c && organizes(c)) && ext().prize_gifts.some(g => g.competition_id === cid && g.place === place && g.kind === 'money' && !g.in_place); };
  const user = id => db().users.find(x => x.id === id) || {};
  const minor = u => u.age_band ? u.age_band !== 'adult' : ['student', 'pending'].includes(u.role);
  const allowed = sid => !sid || (school(sid) || {}).allow_competitions !== false;
  const clubOf = id => ext().communities.find(c => c.id === id);
  const inClub = (cid, u) => ext().community_members.some(m => m.community_id === cid && m.user_id === u);
  const root = id => chain(id)[0];
  const sideOf = (c, how, clubId) => { how = side(how);
    if (how === 'self') return { sid: null, cid: null };
    if (!['school', 'club'].includes(how)) throw new Error('Choose to compete for yourself, your club or your school');
    if (c.for_schools === false) throw new Error('This competition is for people and teams only, not for schools or clubs');
    if (how === 'school') { const sid = schoolOf(me()); if (!sid) throw new Error('You are not in a school on Supademy'); if (!allowed(sid)) throw new Error('Your school has not allowed competitions yet. Ask a teacher or your school admin.'); return { sid, cid: null }; }
    const cm = clubOf(clubId); if (!cm || cm.status === 'archived' || !inClub(clubId, me().id)) throw new Error('Join the club first');
    if (cm.school_id && !allowed(cm.school_id)) throw new Error('The club\'s school has not allowed competitions yet'); return { sid: null, cid: cm.id }; };
  const teamProblem = e => { const t = e.team_id && team(e.team_id); if (!t) return null; const c = C(e.competition_id), n = E_(c.id).filter(x => x.team_id === t.id).length;
    if (n < (c.team_min || 1)) return `Your team needs at least ${c.team_min || 1} people before it can start`;
    if ((t.school_id || t.community_id) && !t.confirmed_at) return 'A teacher of your school, or the leader of your club, has to confirm the team first'; return null; };
  const isJudge = cid => ext().competition_judges.some(j => j.competition_id === root(cid).id && j.user_id === (me() || {}).id);
  const mayJudge = cid => organizes(C(cid)) || isJudge(cid);
  const members = e => E_(e.competition_id).filter(x => x.id === e.id || (e.team_id && x.team_id === e.team_id));
  const conflict = e => { const c = C(e.competition_id); if (c.visibility === 'school') return null; const mine = schoolOf(me()), ms = members(e);
    if (mine && ms.some(x => x.school_id === mine || schoolOf(user(x.user_id)) === mine)) return 'This entry is from your own school, so you cannot judge it';
    if (ms.some(x => x.community_id && inClub(x.community_id, me().id))) return 'This entry is from your own club, so you cannot judge it';
    if (e.team_id && (team(e.team_id) || {}).coach_id === me().id) return 'You coach this team, so you cannot judge it'; return null; };
  const rep = e => members(e).sort((a, b) => String(a.id).localeCompare(String(b.id)))[0];
  const club = cid => { const c = cid && clubOf(cid); return c && c.visibility === 'public' ? c.name : null; };
  const labelOf = e => e.team_id ? (team(e.team_id) || {}).name || '' : short((user(e.user_id).full_name) || user(e.user_id).username);
  const base = { start: s.startCompetition, submit: s.submitCompetition, leave: s.leaveCompetition, issue: s.issueCompetitionCertificates };
  const empty = () => ({ people: [], teams: [], clubs: [], schools: [] });
  const boards = id => { const c = C(id); if (!visible(c)) return empty(); const us = units(id);
    const row = u => ({ rank: u.place, name: labelOf(u), school: (school(u.school_id) || {}).name || null, club: club(u.community_id), score: u.score, max_score: u.max_score, is_me: !!me() && (u.team_id ? (myE(id) || {}).team_id === u.team_id : u.user_id === me().id) });
    const group = key => { const by = {}; us.filter(u => u[key]).forEach(u => { (by[u[key]] = by[u[key]] || []).push(u.score); });
      const l = Object.entries(by).map(([k, sc]) => ({ k, entrants: sc.length, points: sc.sort((a, b) => b - a).slice(0, 5).reduce((t, x) => t + x, 0) })); return l.map(x => ({ ...x, rank: l.filter(y => y.points > x.points).length + 1 })).sort((a, b) => a.rank - b.rank).slice(0, 20); };
    return { people: us.filter(u => !u.team_id).slice(0, 50).map(row), teams: us.filter(u => u.team_id).slice(0, 50).map(row),
      clubs: group('community_id').filter(x => club(x.k)).map(x => ({ rank: x.rank, name: clubOf(x.k).name, slug: clubOf(x.k).slug, entrants: x.entrants, points: x.points })),
      schools: group('school_id').map(x => ({ rank: x.rank, name: (school(x.k) || {}).name, slug: (school(x.k) || {}).slug, entrants: x.entrants, points: x.points })) }; };
  const winners = id => { const c = C(id); if (!c || !c.results_at || !visible(c)) return []; return units(id).filter(u => u.place <= 3).map(u => ({ place: u.place, kind: u.team_id ? 'team' : 'person', name: labelOf(u), school: (school(u.school_id) || {}).name || null, club: club(u.community_id), score: u.score, max_score: u.max_score })); };
  const finalRounds = () => T().competitions.filter(c => c.visibility === 'public' && c.status !== 'draft' && c.results_at && !T().competitions.some(n => n.previous_id === c.id));
  const route = (u, sid) => { if (!minor(u)) return { route: 'self', school_id: null, guardian_id: null }; const sc = sid || schoolOf(u); if (sc) return { route: 'school', school_id: sc, guardian_id: null };
    const g = ext().guardianships.find(x => x.student_id === u.id && x.status === 'active'); return g ? { route: 'parent', school_id: null, guardian_id: g.guardian_id } : { route: 'hold', school_id: null, guardian_id: null }; };
  const canConfirm = t => isPA() || (!!t.school_id && staffIn(t.school_id)) || (!!t.community_id && ext().community_members.some(m => m.community_id === t.community_id && m.user_id === me().id && m.role === 'leader'));
  const hash = str => { let h = 2166136261; for (let i = 0; i < str.length; i++) { h ^= str.charCodeAt(i); h = Math.imul(h, 16777619); } return h >>> 0; };
  const recompute = e => { const c = C(e.competition_id), crit = ext().competition_criteria.filter(k => k.competition_id === c.id), mx = crit.reduce((t, k) => t + k.points, 0), by = {};
    ext().competition_marks.filter(m => m.entry_id === e.id).forEach(m => { by[m.judge_id] = (by[m.judge_id] || 0) + m.points; }); const l = Object.values(by); return l.length ? Math.round(10 * l.reduce((t, x) => t + 100 * x / mx, 0) / l.length) / 10 : null; };

  // sponsors and funders
  const funds = () => { const d = ext(); return (d.competition_funds = d.competition_funds || []); }, spends = r => { const d = ext(); return (d.competition_spends = d.competition_spends || []).filter(x => x.competition_id === r); };
  const funding = id => (ext().competition_funding || []).find(g => g.competition_id === root(id).id), inOf = r => funds().filter(f => f.competition_id === r && f.status === 'received').reduce((a, f) => a + f.amount, 0);
  const mineRoot = id => { const r = C(id) && root(id); if (!r || !organizes(r)) throw new Error('Only the organizers can do this'); return r; };
  const myFund = id => { const f = me() && funds().find(x => x.id === id && x.funder_id === me().id); if (!f) throw new Error('This offer was not found'); return f; };
  const orgFund = id => { const f = funds().find(x => x.id === id); if (!f || !organizes(C(f.competition_id))) throw new Error('Only the organizers can do this'); if (f.funder_id === me().id) throw new Error('You cannot answer your own offer'); return f; };
  const tellOrg = (r, title, body) => { const to = new Set([r.created_by, ...(db().memberships || []).filter(m => r.school_id && m.school_id === r.school_id && m.role === 'school_admin').map(m => m.user_id)]); to.delete((me() || {}).id); to.forEach(u => u && tell(u, 'competition.fund', title, body, '#my/challenges/organize/' + r.id + '/money')); };
  const moneyOf = id => { const c = C(id); if (!c || !visible(c)) return null; const r = root(id), g = funding(id); if (!g) return null; const by = k => spends(r.id).filter(x => x.kind === k).reduce((a, x) => a + x.amount, 0), F = funds().filter(f => f.competition_id === r.id);
    return { id: r.id, open: g.is_open && r.status === 'published' && r.visibility === 'public', goal: g.goal, share: g.share, note: g.note, received: inOf(r.id), promised: F.filter(f => ['accepted', 'sent'].includes(f.status)).reduce((a, f) => a + f.amount, 0), sponsors: F.filter(f => f.status === 'received').length, used: { prize: by('prize'), cost: by('cost'), organizer: by('organizer') } }; };

  const api = {
    arenaReady: () => { STEM.arenaReady = true; return Promise.resolve(true); },
    competitionPublic: id => run(() => { const c = C(id); ext(); if (!c || c.status === 'draft' || c.visibility !== 'public') return null; const r = root(id), sc = school(c.school_id), l = chain(id), E = E_(id);
      return { id: c.id, root: r.id, title: c.title, subject: c.subject, kind: c.kind, summary: c.summary, rules: c.details, banner_url: c.banner_url || '', color: c.color, eligibility: c.eligibility || '', starts_at: c.starts_at, ends_at: c.ends_at, minutes: c.minutes, status: c.status,
        results_at: c.results_at || null, certs_at: c.certs_at || null, team_min: c.team_min || 1, team_max: c.team_max || 1, for_schools: c.for_schools !== false, previous_id: c.previous_id || null, prize: c.prize || '', now: nowISO(),
        host: sc ? { name: sc.name, slug: sc.slug } : { name: 'Supademy' }, lab: c.kind === 'lab' ? { lab_id: c.lab_id || '', goal: c.lab_goal || '', unit: c.lab_unit || '', tries: c.lab_tries || 3 } : null,
        entrants: E.length, teams: T().competition_teams.filter(t => t.competition_id === id).length, schools: new Set(E.map(e => e.school_id).filter(Boolean)).size, clubs: new Set(E.map(e => e.community_id).filter(Boolean)).size,
        rounds: l.filter(x => visible(x)).map((x, i) => ({ id: x.id, round: l.indexOf(x) + 1, title: x.title, kind: x.kind, starts_at: x.starts_at, ends_at: x.ends_at, results_at: x.results_at || null })),
        prizes: ext().competition_prizes.filter(p => p.competition_id === r.id && !hiddenGift(r.id, p.place)).sort((a, b) => a.place - b.place).map(p => ({ place: p.place, title: p.title, details: p.details || '' })),
        sponsors: ext().competition_sponsors.filter(p => p.competition_id === r.id).sort((a, b) => a.position - b.position).map(p => ({ name: p.name, url: p.url || '', logo_url: p.logo_url || '' })),
        rubric: ext().competition_criteria.filter(k => k.competition_id === id).sort((a, b) => a.position - b.position).map(k => ({ name: k.name, details: k.details || '', points: k.points })), boards: boards(id), winners: winners(id) }; }),
    competitionBoards: id => run(() => boards(id)),
    pastWinners: (limit = 12) => run(() => finalRounds().sort((a, b) => String(b.results_at).localeCompare(String(a.results_at))).slice(0, Math.min(30, limit || 12)).map(c => ({ id: c.id, title: c.title, subject: c.subject, results_at: c.results_at, winners: winners(c.id) }))),
    competitionWins: ({ school: sid = null, community = null } = {}) => run(() => { const out = [];
      finalRounds().forEach(c => { units(c.id).filter(u => u.place <= 3 && ((sid && u.school_id === sid) || (community && u.community_id === community))).forEach(u => out.push({ competition_id: c.id, title: c.title, subject: c.subject, date: c.results_at, place: u.place, as: u.team_id ? 'team' : 'person', who: labelOf(u) }));
        const b = boards(c.id), want = sid ? (b.schools.find(x => x.slug === (school(sid) || {}).slug)) : (b.clubs.find(x => x.slug === (clubOf(community) || {}).slug)); if (want && want.rank <= 3) out.push({ competition_id: c.id, title: c.title, subject: c.subject, date: c.results_at, place: want.rank, as: sid ? 'school' : 'club', who: want.name }); });
      return out.sort((a, b) => String(b.date).localeCompare(String(a.date)) || a.place - b.place).slice(0, 20); }),
    myClubs: () => run(() => { const u = me(); if (!u) return []; return ext().community_members.filter(m => m.user_id === u.id).map(m => clubOf(m.community_id)).filter(c => c && c.status !== 'archived').map(c => ({ id: c.id, name: c.name, school_name: (school(c.school_id) || {}).name || null, allowed: allowed(c.school_id) })); }),
    enterCompetition: (id, how = 'self', clubId = null) => run(() => { const c = C(id), e = myE(id); if (e) return e.id; canCompete(c); if ((c.team_max || 1) > 1) throw new Error('This competition is for teams: make a team, or join one with its code');
      const sd = sideOf(c, how, clubId); return X.addEntry(id, me().id, sd.sid, null, sd.cid).id; }),
    joinCompetition: (id, forSchool = false) => api.enterCompetition(id, forSchool && schoolOf(me()) ? 'school' : 'self'),
    createTeam: (id, name, how = 'self', clubId = null) => run(() => { const c = C(id), n = String(name || '').trim().replace(/\s+/g, ' '); canCompete(c); if ((c.team_max || 1) < 2) throw new Error('This competition is not for teams'); if (myE(id)) throw new Error('You are already in this competition');
      if (n.length < 2 || n.length > 40) throw new Error('Give the team a name of 2 to 40 letters'); if (STEM.COMMUNITY && STEM.COMMUNITY.hasContact(n)) throw new Error('Please do not share phone numbers or email addresses here');
      const sd = sideOf(c, how, clubId); if (T().competition_teams.some(t => t.competition_id === id && t.name.toLowerCase() === n.toLowerCase())) throw new Error('Another team already has this name');
      const t = { id: uid(), competition_id: id, name: n, code: newCode(), captain_id: me().id, school_id: sd.sid, community_id: sd.cid, coach_id: null, confirmed_at: null, confirmed_by: null, created_at: nowISO() }; T().competition_teams.push(t); X.addEntry(id, me().id, sd.sid, t.id, sd.cid); return t.id; }),
    joinTeam: code => run(() => { if (!me()) throw new Error('Log in or create an account to join'); const t = T().competition_teams.find(x => x.code === String(code || '').toUpperCase().replace(/[\s-]/g, '')); if (!t) throw new Error('No team has this code');
      const c = C(t.competition_id), e = myE(c.id), rows = E_(c.id).filter(x => x.team_id === t.id); if (e && e.team_id === t.id) return c.id; canCompete(c); if (e) throw new Error('You are already in this competition');
      if (rows.some(begun)) throw new Error('This team has already started'); if (rows.length >= c.team_max) throw new Error('This team is full');
      if (t.school_id && t.school_id !== schoolOf(me())) throw new Error('This team competes for its school, so only people of that school can join it');
      if (t.community_id && !inClub(t.community_id, me().id)) throw new Error('This team competes for a club, so only the members of that club can join it');
      X.addEntry(c.id, me().id, t.school_id, t.id, t.community_id);
      if (t.confirmed_at) { t.confirmed_at = null; t.confirmed_by = null; if (t.coach_id) tell(t.coach_id, 'competition.team', 'Your team has a new member: confirm it again', t.name, '#my/challenges/entries/confirm'); }
      tell(t.captain_id, 'competition.team', short(me().full_name) + ' joined your team', t.name, '#competition/' + c.id); return c.id; }),
    myTeam: id => run(() => { const e = myE(id), t = e && e.team_id && team(e.team_id); if (!t) return null; const c = C(id), full = u => u.id === me().id || ['teacher', 'admin'].includes(me().role) || (schoolOf(u) && schoolOf(u) === schoolOf(me()));
      return { id: t.id, name: t.name, code: t.code, school: (school(t.school_id) || {}).name || null, club: (clubOf(t.community_id) || {}).name || null, captain: t.captain_id === me().id, coach: t.coach_id ? user(t.coach_id).full_name : null, confirmed: !!t.confirmed_at,
        needs_confirming: !!(t.school_id || t.community_id), min: c.team_min || 1, max: c.team_max || 1,
        members: E_(id).filter(x => x.team_id === t.id).map(x => { const u = user(x.user_id); return { name: full(u) ? u.full_name : short(u.full_name), captain: u.id === t.captain_id, me: u.id === me().id }; }).sort((a, b) => b.captain - a.captain) }; }),
    leaveCompetition: id => { const e = myE(id), tid = e && e.team_id; return base.leave(id).then(() => run(() => { const t = tid && team(tid); if (t) { t.confirmed_at = null; t.confirmed_by = null; } })); },
    confirmTeam: (teamId, coach = null) => run(() => { const t = team(teamId); if (!t) throw new Error('This team does not exist'); const c = C(t.competition_id);
      if (!t.school_id && !t.community_id) throw new Error('This team competes for itself, so nobody needs to confirm it'); if (!canConfirm(t)) throw new Error('Only a teacher of the school, or the leader of the club, can confirm this team');
      if (c.results_at || new Date(c.ends_at) <= Date.now()) throw new Error('This competition has finished'); const rows = E_(c.id).filter(x => x.team_id === t.id); if (rows.some(begun)) throw new Error('This team has already started');
      if (rows.length < (c.team_min || 1)) throw new Error(`The team needs at least ${c.team_min || 1} people (it has ${rows.length})`);
      const home = t.school_id || (clubOf(t.community_id) || {}).school_id || null, coachId = coach || (['teacher', 'educator'].includes(me().role) ? me().id : null) || t.coach_id; if (!coachId) throw new Error('Choose the teacher who coaches this team');
      const cp = user(coachId); if (!cp.id || !['teacher', 'educator'].includes(cp.role) || (home && schoolOf(cp) !== home)) throw new Error('The coach must be a teacher of the team\'s school');
      Object.assign(t, { coach_id: coachId, confirmed_at: nowISO(), confirmed_by: me().id }); tell(t.captain_id, 'competition.team', 'Your team is confirmed', t.name, '#competition/' + c.id);
      if (coachId !== me().id) tell(coachId, 'competition.team', 'You coach the team ' + t.name, c.title, '#competition/' + c.id); log('competition.team_confirm', c, { team: t.name, coach: coachId }); }),
    teamsToConfirm: () => run(() => { if (!me()) return []; return T().competition_teams.filter(t => (t.school_id || t.community_id) && canConfirm(t) && !(C(t.competition_id) || {}).results_at).map(t => { const c = C(t.competition_id), rows = E_(c.id).filter(x => x.team_id === t.id);
      return { team_id: t.id, competition_id: c.id, competition: c.title, team: t.name, side: t.school_id ? 'school' : 'club', for_name: (school(t.school_id) || clubOf(t.community_id) || {}).name, members: rows.map(x => user(x.user_id).full_name), size: rows.length, team_min: c.team_min || 1, team_max: c.team_max || 1, confirmed: !!t.confirmed_at, coach: t.coach_id ? user(t.coach_id).full_name : null }; })
      .sort((a, b) => a.confirmed - b.confirmed); }),
    setSchoolCompeting: (sid, allow) => run(() => { if (!(isPA() || X.SA(sid))) throw new Error('Only the school\'s admins can change this'); const sc = school(sid); if (sc) sc.allow_competitions = !!allow; }),
    schoolCompeting: sid => run(() => allowed(sid)),
    myQuestions: id => run(() => { const c = C(id), e = myE(id); if (!c || !e || !begun(e) || new Date(c.starts_at) > Date.now() || c.status === 'draft') return [];
      const unit = e.team_id || e.id; return T().competition_questions.filter(x => x.competition_id === id).sort((a, b) => hash(unit + a.id) - hash(unit + b.id)).map((x, i) => ({ ...x, position: i + 1 })); }),
    startCompetition: id => { const e = myE(id), c = C(id), fresh = !!(e && c && !begun(e));
      if (fresh) { const w = teamProblem(e); if (w) return Promise.reject(new Error(w));
        if (ext().competition_attempts.filter(a => a.user_id === me().id && a.kind === 'start' && Date.now() - new Date(a.at) < 600e3).length >= 5) return Promise.reject(new Error('You have opened a lot of quizzes in a short time. Wait a few minutes and try again.')); }
      return base.start(id).then(r => fresh ? run(() => { ext().competition_attempts.push({ id: uid(), competition_id: id, user_id: me().id, kind: 'start', at: nowISO() }); return r; }) : r); },
    submitCompetition: (id, answers = {}, link = '', note = '') => { const c = C(id), e = myE(id);
      if (c && c.kind === 'lab') return Promise.reject(new Error('Send your result from the lab challenge page'));
      if (c && e && e.status === 'joined') { const w = teamProblem(e); if (w) return Promise.reject(new Error(w)); } return base.submit(id, answers, link, note); },
    submitLab: (id, value, note = '') => run(() => { const c = C(id), e = myE(id), k = ext().competition_lab_keys.find(x => x.competition_id === id);
      if (!c || !e) throw new Error('Join the competition first'); if (c.kind !== 'lab') throw new Error('This is not a lab challenge'); if (!k) throw new Error('The lab challenge is not ready yet');
      const v = Number(value); if (value === '' || value == null || !Number.isFinite(v)) throw new Error('Type the number you got in the lab'); const rows = myRows(id);
      if (!begun(e)) throw new Error('Open the challenge first'); if (new Date(c.starts_at) > Date.now()) throw new Error('The competition has not started yet');
      if (Date.now() > new Date(c.ends_at).getTime() + 120e3 || c.status !== 'published' || c.results_at) throw new Error('The competition has finished');
      if (c.minutes && Date.now() > new Date(e.started_at).getTime() + (c.minutes + 1) * 60e3) throw new Error('Your time is up'); const w = teamProblem(e); if (w) throw new Error(w);
      const mine = ext().competition_attempts.filter(a => a.competition_id === id && a.user_id === me().id && a.kind === 'lab'), tries = c.lab_tries || 3;
      if (mine.length >= tries) throw new Error(`You have used all ${tries} tries`); if (mine.some(a => Date.now() - new Date(a.at) < 10e3)) throw new Error('Wait a few seconds between tries');
      const miss = Math.max(0, Math.abs(v - k.target) - k.tolerance), sc = Math.max(0, Math.round(1000 * (1 - miss / (4 * k.tolerance))) / 10);
      ext().competition_attempts.push({ id: uid(), competition_id: id, user_id: me().id, kind: 'lab', value: v, score: sc, at: nowISO() });
      const best = Math.max(e.score || 0, sc); rows.forEach(x => Object.assign(x, { score: best, max_score: 100, status: 'submitted', submitted_at: x.submitted_at || nowISO(), note: String(note || '').slice(0, 2000), _started: true }));
      return { score: sc, best, hit: Math.abs(v - k.target) <= k.tolerance, tries_left: tries - mine.length - 1 }; }),
    judgeEntry: (entry, score, feedback = '') => run(() => { const e = T().competition_entries.find(x => x.id === entry), c = e && C(e.competition_id); if (!e || !mayJudge(c.id)) throw new Error('Only the organizers and judges can judge');
      if (c.kind !== 'project') throw new Error('A quiz is marked by its answers'); if (ext().competition_criteria.some(k => k.competition_id === c.id)) throw new Error('This round is judged with its rubric');
      if (c.results_at) throw new Error('The results are published, so the marks can no longer change'); if (e.status === 'joined') throw new Error('This entry has not been handed in'); const n = +score; if (!(n >= 0 && n <= 100)) throw new Error('Give marks from 0 to 100');
      const why = conflict(e); if (why) throw new Error(why); log('competition.judge', c, { from: e.score, to: n });
      members(e).forEach(x => { Object.assign(x, { score: n, max_score: 100, feedback: String(feedback || '').slice(0, 1000), status: 'judged' }); tell(x.user_id, 'competition.judged', 'Your entry was judged', c.title, '#competition/' + c.id); }); }),
    judgeRubric: (entry, scores, feedback = '') => run(() => { const e = T().competition_entries.find(x => x.id === entry), c = e && C(e.competition_id); if (!e || !mayJudge(c.id)) throw new Error('Only the organizers and judges can judge');
      if (c.kind !== 'project') throw new Error('Only projects are judged with a rubric'); if (c.results_at) throw new Error('The results are published, so the marks can no longer change'); if (e.status === 'joined') throw new Error('This entry has not been handed in');
      const crit = ext().competition_criteria.filter(k => k.competition_id === c.id); if (!crit.length) throw new Error('Add the rubric first'); const why = conflict(e); if (why) throw new Error(why); const first = e.status !== 'judged';
      crit.forEach(k => { const v = (scores || {})[k.id]; if (v === undefined || v === '' || !/^\d+(\.\d+)?$/.test(String(v))) throw new Error(`Give marks for every part of the rubric (${k.name})`); if (+v > k.points) throw new Error(`${k.name} is out of ${k.points} points`); });
      crit.forEach(k => { const m = ext().competition_marks.find(x => x.entry_id === e.id && x.judge_id === me().id && x.criterion_id === k.id); if (m) m.points = +scores[k.id]; else ext().competition_marks.push({ entry_id: e.id, judge_id: me().id, criterion_id: k.id, points: +scores[k.id], marked_at: nowISO() }); });
      const res = recompute(e); members(e).forEach(x => { Object.assign(x, { score: res, max_score: 100, feedback: String(feedback || '').slice(0, 1000), status: 'judged' }); if (first) tell(x.user_id, 'competition.judged', 'Your entry was judged', c.title, '#competition/' + c.id); });
      log('competition.judge', c, { rubric: true }); return res; }),
    judgeQueue: id => run(() => { const c = C(id); if (!c || c.kind !== 'project' || !mayJudge(id)) return []; const seen = new Set();
      return E_(id).filter(e => e.status !== 'joined').sort((a, b) => String(a.submitted_at).localeCompare(String(b.submitted_at))).filter(e => { const u = e.team_id || e.id; if (seen.has(u)) return false; seen.add(u); return true; }).map(e0 => { const e = rep(e0), mine = ext().competition_marks.filter(m => m.entry_id === e.id && m.judge_id === me().id);
        return { entry: e.id, ref: 'E-' + String(hash(e.team_id || e.id)).toString(36).toUpperCase().slice(0, 5), status: e.status, link: e.link, note: e.note, team: !!e.team_id, my_total: mine.length ? mine.reduce((t, m) => t + m.points, 0) : null,
          judges: new Set(ext().competition_marks.filter(m => m.entry_id === e.id).map(m => m.judge_id)).size, score: e.score ?? null, blocked: conflict(e) }; }); }),
    myJudging: () => run(() => { if (!me()) return []; return T().competitions.filter(c => c.kind === 'project' && c.status !== 'draft' && ext().competition_judges.some(j => j.competition_id === root(c.id).id && j.user_id === me().id)).map(c => ({ id: c.id, title: c.title, ends_at: c.ends_at, results_at: c.results_at || null })); }),
    listJudges: id => run(() => { if (!organizes(C(id))) return []; return ext().competition_judges.filter(j => j.competition_id === root(id).id).map(j => { const u = user(j.user_id); return { user_id: u.id, full_name: u.full_name, username: u.username, school_name: (school(schoolOf(u)) || {}).name || null }; }); }),
    addJudge: (id, username) => run(() => { orgOnly(id); const u = db().users.find(x => String(x.username).toLowerCase() === String(username || '').trim().toLowerCase()); if (!u || !['teacher', 'educator', 'admin'].includes(u.role)) throw new Error('Judges are teachers or Supademy staff. Check the username.');
      const r = root(id); if (chain(r.id).some(c => E_(c.id).some(e => e.user_id === u.id))) throw new Error('This person has entered the competition, so they cannot judge it');
      if (!ext().competition_judges.some(j => j.competition_id === r.id && j.user_id === u.id)) ext().competition_judges.push({ competition_id: r.id, user_id: u.id, added_by: me().id, added_at: nowISO() }); tell(u.id, 'competition.judge', 'You were asked to judge a competition', C(id).title, '#my/challenges/judging'); }),
    removeJudge: (id, userId) => run(() => { orgOnly(id); const r = root(id); ext().competition_judges = ext().competition_judges.filter(j => !(j.competition_id === r.id && j.user_id === userId)); }),
    listPrizes: id => run(() => ext().competition_prizes.filter(p => p.competition_id === root(id).id && !hiddenGift(root(id).id, p.place)).sort((a, b) => a.place - b.place)),
    savePrizes: (id, rows) => run(() => { const c = orgOnly(id), r = root(id); if (c.previous_id) throw new Error('Prizes and sponsors belong to the first round'); if (c.results_at) throw new Error('The results are published, so the prizes can no longer change');
      const seen = new Set(), out = rows.map(x => { const p = +x.place, t = String(x.title || '').trim(); if (!(p >= 1 && p <= 10)) throw new Error('A prize is for a place from 1 to 10'); if (seen.has(p)) throw new Error('Two prizes for one place'); seen.add(p); if (t.length < 2) throw new Error('Name every prize'); return { id: uid(), competition_id: r.id, place: p, title: t.slice(0, 120), details: String(x.details || '').trim().slice(0, 300) }; });
      ext().competition_prizes = ext().competition_prizes.filter(p => p.competition_id !== r.id).concat(out); }),
    listSponsors: id => run(() => ext().competition_sponsors.filter(p => p.competition_id === root(id).id).sort((a, b) => a.position - b.position)),
    saveSponsors: (id, rows) => run(() => { const c = orgOnly(id), r = root(id); if (c.previous_id) throw new Error('Prizes and sponsors belong to the first round');
      const out = rows.map((x, i) => { const n = String(x.name || '').trim(), u = String(x.url || '').trim(), l = String(x.logo_url || '').trim(); if (n.length < 2) throw new Error('Name every sponsor'); if ((u && !/^https:\/\/\S{4,255}$/i.test(u)) || (l && !/^https:\/\/\S{4,255}$/i.test(l))) throw new Error('A sponsor\'s links start with https://'); return { id: uid(), competition_id: r.id, position: i + 1, name: n.slice(0, 80), url: u, logo_url: l }; });
      ext().competition_sponsors = ext().competition_sponsors.filter(p => p.competition_id !== r.id).concat(out); }),
    listCriteria: id => run(() => { const c = C(id); return organizes(c) || visible(c) ? ext().competition_criteria.filter(k => k.competition_id === id).sort((a, b) => a.position - b.position) : []; }),
    saveCriteria: (id, rows) => run(() => { const c = orgOnly(id); if (c.results_at) throw new Error('The results are published, so the rubric can no longer change'); if (ext().competition_marks.some(m => (T().competition_entries.find(e => e.id === m.entry_id) || {}).competition_id === id)) throw new Error('Judging has started, so the rubric can no longer change');
      const out = rows.map((x, i) => { const n = String(x.name || '').trim(), p = +x.points; if (n.length < 2) throw new Error('Name every part of the rubric'); if (!(p >= 1 && p <= 100)) throw new Error('Each part is worth 1 to 100 points'); return { id: uid(), competition_id: id, position: i + 1, name: n.slice(0, 80), details: String(x.details || '').trim().slice(0, 300), points: p }; });
      ext().competition_criteria = ext().competition_criteria.filter(k => k.competition_id !== id).concat(out); }),
    getLabKey: id => run(() => organizes(C(id)) ? ext().competition_lab_keys.find(k => k.competition_id === id) || null : null),
    saveLabKey: (id, target, tolerance) => run(() => { orgOnly(id); if (!(+tolerance > 0)) throw new Error('The tolerance must be more than zero'); if (target === '' || !Number.isFinite(+target)) throw new Error('Type the target number');
      if (E_(id).some(begun)) throw new Error('Someone has started, so the lab challenge can no longer change'); const k = ext().competition_lab_keys.find(x => x.competition_id === id); if (k) Object.assign(k, { target: +target, tolerance: +tolerance }); else ext().competition_lab_keys.push({ competition_id: id, target: +target, tolerance: +tolerance }); }),
    openRound: id => run(() => { const c = orgOnly(id); if (c.status === 'published') return; if (c.results_at) throw new Error('The results are published, so this round stays closed');
      if (c.kind === 'quiz' && !T().competition_questions.some(q => q.competition_id === id)) throw new Error('Add at least one question first');
      if (c.kind === 'lab' && (!c.lab_id || !String(c.lab_goal || '').trim() || !ext().competition_lab_keys.some(k => k.competition_id === id))) throw new Error('Choose the lab, describe the goal and set the target first');
      if (new Date(c.ends_at) <= Date.now()) throw new Error('The end date has already passed. Change the dates first.'); c.status = 'published'; log('competition.open', c, {}); }),
    closeRound: id => run(() => { const c = orgOnly(id); if (c.status !== 'published') throw new Error('This round is not open'); c.status = 'closed'; log('competition.close', c, {}); }),
    advancePick: (id, picks) => run(() => { const c = orgOnly(id), nx = T().competitions.find(x => x.previous_id === id); if (!c.results_at) throw new Error('Publish the results of this round first'); if (!nx) throw new Error('Make the next round first');
      if (nx.status !== 'published' || new Date(nx.ends_at) <= Date.now()) throw new Error('The next round is not open. Publish it first.'); if (!(picks || []).length) throw new Error('Choose who goes on'); let sent = 0; const us = units(id);
      picks.forEach(p => { const u = us.find(x => (x.team_id || x.id) === p); if (!u) return; let t2 = null; if (u.team_id) { const t = team(u.team_id); t2 = T().competition_teams.find(x => x.competition_id === nx.id && x.name.toLowerCase() === t.name.toLowerCase()); if (!t2) { t2 = { ...t, id: uid(), competition_id: nx.id, code: newCode(), created_at: nowISO() }; T().competition_teams.push(t2); } }
        const add = E_(id).filter(e => e.id === u.id || (u.team_id && e.team_id === u.team_id)).filter(e => !E_(nx.id).some(x => x.user_id === e.user_id)); add.forEach(e => { X.addEntry(nx.id, e.user_id, e.school_id, t2 && t2.id, e.community_id); tell(e.user_id, 'competition.advanced', 'You are in the next round!', nx.title, '#competition/' + nx.id); }); if (add.length) sent++; });
      log('competition.advance', c, { to: nx.id, picked: picks.length, sent }); return sent; }),
    issueCompetitionCertificates: id => { const was = (C(id) || {}).certs_at;
      return base.issue(id).then(n => run(() => { if (was) return n; const c = C(id), r = root(id);
        ext().certificates.filter(x => x.competition_id === id && (x.place || x.level === 2)).forEach(x => { if (!ext().badges.some(b => b.user_id === x.user_id && b.competition_id === id)) ext().badges.push({ id: uid(), user_id: x.user_id, name: ({ 1: 'Winner', 2: 'Second place', 3: 'Third place' }[x.place] || 'Finalist') + ': ' + String(x.title).slice(0, 80), challenge_id: null, class_id: null, competition_id: id, place: x.place || null, awarded_at: nowISO() }); });
        ext().competition_prizes.filter(p => p.competition_id === r.id).sort((a, b) => a.place - b.place).forEach(p => units(id).filter(u => u.place === p.place).forEach(u => { const rt = route(user(u.user_id), u.school_id);
          if (!ext().competition_awards.some(a => a.competition_id === id && a.prize_title === p.title && a.user_id === u.user_id)) ext().competition_awards.push({ id: uid(), competition_id: id, prize_id: p.id, prize_title: p.title, place: p.place, user_id: u.user_id, team_id: u.team_id || null, route: rt.route, school_id: rt.school_id, guardian_id: rt.guardian_id, status: 'to_hand_over', handed_at: null, created_at: nowISO() });
          tell(u.user_id, 'competition.prize', 'You won a prize: ' + p.title, { self: 'The organizers will contact you.', school: 'Because you are under 18, your prize goes through your school.', parent: 'Because you are under 18, your prize goes through your parent.', hold: 'Because you are under 18, ask a parent to link their account so the prize can reach you.' }[rt.route], '#my/challenges/entries');
          if (rt.guardian_id) tell(rt.guardian_id, 'competition.prize', 'Your child won a prize: ' + p.title, c.title, '#my/challenges/entries'); })); return n; })); },
    publishCompetition: async id => { orgOnly(id); await s.finishCompetition(id); const last = chain(id).slice(-1)[0].id === id; let n = 0; if (last && !C(id).certs_at) n = await s.issueCompetitionCertificates(id);
      return { results: true, last_round: last, certificates: n, awards: ext().competition_awards.filter(a => a.competition_id === id).length }; },
    awardsFor: id => run(() => { if (!organizes(C(id))) return []; return ext().competition_awards.filter(a => a.competition_id === id).sort((a, b) => a.place - b.place).map(a => ({ id: a.id, prize: a.prize_title, place: a.place, winner: user(a.user_id).full_name, team: a.team_id ? (team(a.team_id) || {}).name || null : null, route: a.route, school_name: (school(a.school_id) || {}).name || null, status: a.status })); }),
    markAward: (id, handed = true) => run(() => { const a = ext().competition_awards.find(x => x.id === id); if (!a || !organizes(C(a.competition_id))) throw new Error('Only the organizers can do this'); a.status = handed ? 'handed_over' : 'to_hand_over'; a.handed_at = handed ? nowISO() : null; }),
    myAwards: () => run(() => { const u = me(); if (!u) return []; return ext().competition_awards.filter(a => a.user_id === u.id || a.guardian_id === u.id || (a.school_id && (isPA() || X.SA(a.school_id)))).sort((a, b) => String(b.created_at).localeCompare(String(a.created_at)))
      .map(a => ({ id: a.id, competition_id: a.competition_id, competition: (C(a.competition_id) || {}).title, prize: a.prize_title, place: a.place, route: a.route, status: a.status, for_name: a.user_id === u.id ? null : short(user(a.user_id).full_name) })); }),
    resultsFor: id => run(() => { if (!organizes(C(id))) return []; const us = units(id);
      return E_(id).map(e => { const u = us.find(x => (x.team_id || x.id) === (e.team_id || e.id)), a = ext().competition_awards.find(x => x.competition_id === id && (x.user_id === e.user_id || (e.team_id && x.team_id === e.team_id))), usr = user(e.user_id);
        return { place: u ? u.place : null, full_name: usr.full_name, username: usr.username, team: e.team_id ? (team(e.team_id) || {}).name : null, school_name: (school(e.school_id) || {}).name || null, club_name: (clubOf(e.community_id) || {}).name || null, status: e.status, score: e.score ?? null, max_score: e.max_score ?? null, prize: a ? a.prize_title : null, prize_route: a ? a.route : null, prize_status: a ? a.status : null }; })
        .sort((a, b) => (a.place ?? 1e9) - (b.place ?? 1e9) || String(a.full_name).localeCompare(b.full_name)); }),
    competitionFromTemplate: o => run(() => { const t = String(o.template || '').toLowerCase(), ttl = String(o.title || '').trim().slice(0, 100), vis = o.visibility === 'school' ? 'school' : 'public'; if (!me()) throw new Error('Log in first');
      if (!['quiz', 'lab', 'hackathon', 'cup'].includes(t)) throw new Error('Choose quiz contest, lab challenge, hackathon or cup'); if (ttl.length < 3) throw new Error('Give the competition a title (3 letters or more)');
      if (!mayHost(o.school_id || null, vis)) throw new Error('Only school admins and the Supademy team can run a public competition. Teachers can run one for their own school.'); if (vis === 'school' && !o.school_id) throw new Error('A competition for one school needs a school');
      const tmin = Math.max(1, parseInt(o.team_min, 10) || (t === 'hackathon' ? 3 : 1)), tmax = Math.max(tmin, parseInt(o.team_max, 10) || (t === 'hackathon' ? 5 : 1)); if (tmax > 10) throw new Error('Team sizes go from 1 to 10');
      const st = o.starts_at ? new Date(o.starts_at).getTime() : Math.ceil((Date.now() + 864e5) / 36e5) * 36e5, D = n => new Date(st + n * 864e5).toISOString(), made = [];
      const mk = (title, kind, from, to, extra, prev) => { const c = { id: uid(), title, subject: '', kind, summary: '', details: '', prize: '', color: '#e11d48', starts_at: D(from), ends_at: D(to), minutes: null, visibility: vis, school_id: o.school_id || null, for_schools: true, status: 'draft', created_by: me().id, created_at: nowISO(),
        team_min: tmin, team_max: tmax, previous_id: prev ? prev.id : null, results_at: null, certs_at: null, banner_url: '', eligibility: '', lab_id: '', lab_goal: '', lab_unit: '', lab_tries: 3, ...extra }; T().competitions.push(c); made.push(c); return c; };
      let r1, r2, r3; const nm = x => t === 'cup' ? ttl + ' · ' + x : ttl;
      if (t === 'quiz' || t === 'cup') r1 = mk(nm('Qualifier'), 'quiz', 0, 3, { minutes: 20, summary: 'Answer the questions before the time runs out.' });
      if (t === 'lab' || t === 'cup') r2 = mk(nm('Lab challenge'), 'lab', t === 'cup' ? 5 : 0, t === 'cup' ? 9 : 7, { minutes: 30, summary: 'Reach the target result in a Supademy lab.' }, t === 'cup' ? r1 : null);
      if (t === 'hackathon' || t === 'cup') { r3 = mk(nm('Final'), 'project', t === 'cup' ? 11 : 0, t === 'cup' ? 19 : 14, { summary: 'Build something, share a link, and the judges mark it with the rubric.' }, t === 'cup' ? r2 : null);
        STEM.RUBRIC_DEFAULT.forEach(([name, details, points], i) => ext().competition_criteria.push({ id: uid(), competition_id: r3.id, position: i + 1, name, details, points })); }
      log('competition.template', made[0], { template: t }); return made[0].id; }),

    /* ----- sponsors and funders: the same rules as 20270203120000_supademy_competition_money.sql ----- */
    competitionMoney: id => run(() => moneyOf(id)),
    competitionMoneyDesk: id => run(() => { const r = mineRoot(id), F = funds(); return { money: moneyOf(r.id), funds: F.filter(f => f.competition_id === r.id && f.status !== 'withdrawn').sort((a, b) => String(b.created_at).localeCompare(String(a.created_at)))
      .map(f => ({ ...f, by: user(f.funder_id).full_name || '', way: f.pay_way, ref: f.pay_ref, mine: f.funder_id === me().id })), spends: spends(r.id).map(x => ({ ...x })) }; }),
    setCompetitionFunding: (id, o) => run(() => { if (!me()) throw new Error('Please log in'); const r = mineRoot(id), d = ext(), goal = +o.goal, share = +o.share || 0, was = (d.competition_funding = d.competition_funding || []).find(g => g.competition_id === r.id);
      if (r.visibility !== 'public') throw new Error('Only a public competition can look for sponsors'); if (!(goal >= 100 && goal <= 1e7)) throw new Error('Write how much is needed, from 100 birr'); if (share < 0 || share > 30) throw new Error('The organizers can keep at most 30 in 100');
      if (was && share > was.share && funds().some(f => f.competition_id === r.id && ['accepted', 'sent', 'received'].includes(f.status))) throw new Error('Sponsors have already agreed, so the organizers\' part cannot go up');
      const g = { competition_id: r.id, is_open: o.open !== false, goal, share, note: String(o.note || '').trim().slice(0, 400) }; if (was) Object.assign(was, g); else d.competition_funding.push(g); log('competition.funding', r, { goal, share }); }),
    offerCompetitionFund: (id, o) => run(() => { const u = me(); if (!u) throw new Error('Please log in'); const r = root(id), nm = String(o.name || '').trim().replace(/\s+/g, ' ').slice(0, 80), g = funding(id);
      if (['student', 'pending'].includes(u.role) || minor(u)) throw new Error('Only an adult with their own account can sponsor a competition'); if (!r || r.status !== 'published' || r.visibility !== 'public') throw new Error('This competition is not open'); if (!g || !g.is_open) throw new Error('This competition is not looking for sponsors now');
      if (r.created_by === u.id || (r.school_id && X.SA(r.school_id) && schoolOf(u) === r.school_id && !isPA())) throw new Error('You run this competition, so you cannot sponsor it here'); if (nm.length < 2) throw new Error('Write the name of the sponsor'); if (!(+o.amount >= 50 && +o.amount <= 1e7)) throw new Error('Write an amount from 50 birr');
      if (funds().some(f => f.competition_id === r.id && f.funder_id === u.id && f.status === 'offered')) throw new Error('Your offer is waiting for the organizers\' answer');
      const f = { id: uid(), competition_id: r.id, funder_id: u.id, name: nm, url: String(o.url || '').trim(), logo_url: String(o.logo_url || '').trim(), amount: +o.amount, for_what: o.for_what || 'any', message: String(o.message || '').trim().slice(0, 500), named: o.named !== false, status: 'offered', pay_to: '', answer: '', pay_way: '', pay_ref: '', created_at: nowISO() };
      funds().push(f); tellOrg(r, 'A sponsor offers money for your competition', r.title); return f.id; }),
    withdrawCompetitionFund: id => run(() => { const f = myFund(id); if (!['offered', 'accepted'].includes(f.status)) throw new Error('This offer can no longer be taken back'); Object.assign(f, { status: 'withdrawn', pay_to: '' }); tellOrg(C(f.competition_id), 'A sponsor took an offer back', f.name); }),
    sentCompetitionFund: (id, way = '', ref = '') => run(() => { const f = myFund(id), n = String(ref || '').replace(/\s/g, '').toUpperCase(); if (f.status !== 'accepted') throw new Error('The organizers have to say yes first'); if (n && !/^[A-Z0-9/-]{4,40}$/.test(n)) throw new Error('Check the payment number. It has only letters and digits.');
      Object.assign(f, { status: 'sent', pay_way: way || '', pay_ref: n, sent_at: nowISO() }); tellOrg(C(f.competition_id), 'A sponsor says the money is sent', f.name); }),
    answerCompetitionFund: (id, yes, payTo = '', answer = '') => run(() => { const f = orgFund(id); if (f.status !== 'offered') throw new Error('This offer already has an answer'); if (yes && String(payTo || '').trim().length < 5) throw new Error('Write where the sponsor should send the money');
      Object.assign(f, { status: yes ? 'accepted' : 'declined', pay_to: yes ? String(payTo).trim().slice(0, 300) : '', answer: String(answer || '').trim().slice(0, 300), answered_at: nowISO() }); if (f.funder_id) tell(f.funder_id, 'competition.fund', yes ? 'The organizers said yes to your offer' : 'The organizers said no to your offer', C(f.competition_id).title, '#my/challenges/sponsor'); }),
    receiveCompetitionFund: (id, arrived = true) => run(() => { const f = orgFund(id), l = ext().competition_sponsors, r = C(f.competition_id); if (f.status !== 'sent' && !(f.status === 'accepted' && arrived)) throw new Error('The sponsor has not sent this money yet');
      if (arrived) { Object.assign(f, { status: 'received', received_at: nowISO(), pay_to: '' }); if (f.named && !l.some(s => s.competition_id === r.id && s.name.toLowerCase() === f.name.toLowerCase())) l.push({ id: uid(), competition_id: r.id, position: Math.max(0, ...l.filter(s => s.competition_id === r.id).map(s => +s.position || 0)) + 1, name: f.name, url: f.url, logo_url: f.logo_url }); }
      else Object.assign(f, { status: 'accepted', pay_ref: '', sent_at: null }); if (f.funder_id) tell(f.funder_id, 'competition.fund', arrived ? 'Your money arrived. Thank you!' : 'The organizers did not find your payment', r.title, '#my/challenges/sponsor'); }),
    addCompetitionSpend: (id, o) => run(() => { const r = mineRoot(id), n = +o.amount, inn = inOf(r.id), l = spends(r.id), sum = x => x.reduce((a, b) => a + b.amount, 0), g = funding(id) || { share: 0 };
      if (!['prize', 'cost', 'organizer'].includes(o.kind)) throw new Error('Choose what the money was used for'); if (String(o.what || '').trim().length < 2) throw new Error('Write what the money was used for'); if (!(n >= 1)) throw new Error('Write the amount in birr');
      if (sum(l) + n > inn) throw new Error('That is more than the money that arrived'); if (o.kind === 'organizer' && sum(l.filter(x => x.kind === 'organizer')) + n > inn * g.share / 100) throw new Error('That is more than the part the organizers said they keep');
      const s1 = { id: uid(), competition_id: r.id, kind: o.kind, what: String(o.what).trim().slice(0, 120), amount: n, created_at: nowISO() }; ext().competition_spends.push(s1); return s1.id; }),
    removeCompetitionSpend: id => run(() => { const d = ext(), x = (d.competition_spends || []).find(y => y.id === id); if (!x || !organizes(C(x.competition_id))) throw new Error('Only the organizers can do this'); d.competition_spends = d.competition_spends.filter(y => y !== x); }),
    myCompetitionFunds: () => run(() => me() ? funds().filter(f => f.funder_id === me().id).sort((a, b) => String(b.created_at).localeCompare(String(a.created_at))).map(f => { const c = C(f.competition_id) || {}, got = f.status === 'received', en = E_(f.competition_id);
      return { ...f, title: c.title, host: (school(c.school_id) || {}).name || 'Supademy', way: f.pay_way, ref: f.pay_ref, results_at: c.results_at || null, entrants: en.length, schools: new Set(en.map(e => e.school_id).filter(Boolean)).size, money: got ? moneyOf(c.id) : null, spends: got ? spends(c.id).map(x => ({ ...x })) : [] }; }) : []),
    competitionsToFund: (limit = 30) => run(() => (ext().competition_funding || []).filter(g => g.is_open).map(g => ({ g, c: C(g.competition_id) })).filter(({ c }) => c && c.status === 'published' && c.visibility === 'public' && !c.results_at)
      .sort((a, b) => String(a.c.ends_at).localeCompare(String(b.c.ends_at))).slice(0, limit).map(({ g, c }) => ({ id: c.id, title: c.title, subject: c.subject, summary: c.summary, color: c.color, starts_at: c.starts_at, ends_at: c.ends_at, host: (school(c.school_id) || {}).name || 'Supademy', host_slug: (school(c.school_id) || {}).slug || '', goal: g.goal, share: g.share, note: g.note, received: inOf(c.id), entrants: E_(c.id).length }))),
  };

  /* ----- the sample cup: three schools, people without a school ----- */
  const seedCup = () => { const d = ext(); if (d.arena_seeded || !d.pilot_seeded) return; const admin = (d.users.find(u => u.role === 'admin') || {}).id; if (!admin || !STEM.PILOT) return; d.arena_seeded = true;
    // teams that were made before teams needed a teacher's yes (the older demo data) count as confirmed, so they keep working
    d.competition_teams.forEach(t => { if ((t.school_id || t.community_id) && !t.confirmed_at) { const tc = d.users.find(u => ['teacher', 'educator'].includes(u.role) && schoolOf(u) === (t.school_id || (clubOf(t.community_id) || {}).school_id)); Object.assign(t, { confirmed_at: nowISO(), coach_id: t.coach_id || (tc || {}).id || null, confirmed_by: (tc || {}).id || null }); } });
    const day = 864e5, now = Date.now(), at = n => new Date(now + n * day).toISOString(), people = [];
    const students = x => d.users.filter(u => u.role === 'student' && schoolOf(u) === x);
    const free = [['u-free-1', 'demo.selam', 'Selam Demo-Tesfaye', 'Grade 10'], ['u-free-2', 'demo.biruk', 'Biruk Demo-Haile', 'Grade 11'], ['u-free-3', 'demo.liya', 'Liya Demo-Mulugeta', 'Grade 9'], ['u-free-4', 'demo.nati', 'Natnael Demo-Ayele', 'Grade 12']];
    free.forEach(([id, username, full_name, grade]) => { if (!d.users.some(u => u.id === id)) d.users.push({ id, username, password: 'demo1234', full_name, role: 'student', grade, school_id: null, independent: true, is_demo: true, created_at: nowISO() }); });
    const sch = (STEM.PILOT || []).map(p => p.id).concat([(STEM.DEMO_SCHOOL || {}).id]).filter(Boolean);
    sch.forEach(sid => students(sid).slice(0, 4).forEach(u => people.push({ u, sid })));
    free.forEach(([id]) => people.push({ u: d.users.find(x => x.id === id), sid: null }));
    const mkc = (id, o) => { d.competitions.push({ id, created_by: admin, created_at: nowISO(), school_id: null, visibility: 'public', for_schools: true, status: 'published', minutes: null, prize: '', details: '', team_max: 1, team_min: 1, previous_id: null, results_at: null, certs_at: null, banner_url: '', eligibility: '', lab_id: '', lab_goal: '', lab_unit: '', lab_tries: 3, ...o }); return id; };
    const cup = 'cup-2026-r1', lab = 'cup-2026-r2', fin = 'cup-2026-r3', ban = '/assets/img/arena-cup.svg';
    mkc(cup, { title: 'Supademy Schools Cup 2026 · Qualifier', subject: 'Science', kind: 'quiz', color: '#4338ca', banner_url: ban, minutes: 15, starts_at: at(-2), ends_at: at(6), eligibility: 'Students in any school, and students who are not in one. Grade 7 to 12.',
      summary: 'The big one. A quiz, a lab challenge and a project final. Schools, clubs and people compete for the cup.', details: 'Round 1: a 15-minute quiz, marked by Supademy. Questions come in a different order for each person.\nRound 2: a lab challenge. Reach the target result in the Supademy pendulum lab.\nRound 3: a project final, judged with a rubric by teachers from other schools.\nYou can enter for yourself, for a club you belong to, or for your school if it allows it.\nPrizes for under-18s go through the school or a parent.' });
    mkc(lab, { title: 'Supademy Schools Cup 2026 · Lab challenge', subject: 'Science', kind: 'lab', color: '#4338ca', banner_url: ban, minutes: 30, starts_at: at(7), ends_at: at(11), previous_id: cup, lab_id: 'pendulum-energy', lab_unit: 's', lab_tries: 3, lab_goal: 'Set up the pendulum so that one full swing takes 2.0 seconds. Type the period you measure.', summary: 'Reach the target result in the pendulum lab.' });
    mkc(fin, { title: 'Supademy Schools Cup 2026 · Final', subject: 'Science', kind: 'project', color: '#4338ca', banner_url: ban, starts_at: at(12), ends_at: at(19), previous_id: lab, summary: 'Build something that uses what you learned, and share a link.' });
    d.competition_lab_keys.push({ competition_id: lab, target: 2.0, tolerance: 0.1 });
    STEM.RUBRIC_DEFAULT.forEach(([name, details, points], i) => d.competition_criteria.push({ id: uid(), competition_id: fin, position: i + 1, name, details, points }));
    [[1, 'Gold trophy and a lab kit for the winner', 'For the student or team in first place'], [2, 'Silver medal and a book voucher', ''], [3, 'Bronze medal and a book voucher', '']].forEach(([place, title, details]) => d.competition_prizes.push({ id: uid(), competition_id: cup, place, title, details }));
    [['Supademy Labs', 'https://askolar.example/labs'], ['Tana Learning Fund', 'https://askolar.example/tana']].forEach(([name, url], i) => d.competition_sponsors.push({ id: uid(), competition_id: cup, position: i + 1, name, url, logo_url: '' }));
    const Q = [['What is the unit of force?', ['Joule', 'Newton', 'Watt', 'Pascal'], 1], ['Which gas do plants take in for photosynthesis?', ['Oxygen', 'Nitrogen', 'Carbon dioxide', 'Hydrogen'], 2], ['What is 15% of 200?', ['15', '30', '20', '35'], 1], ['What is the chemical symbol for sodium?', ['So', 'Sd', 'Na', 'S'], 2],
      ['Which organ pumps blood around the body?', ['Lungs', 'Heart', 'Liver', 'Kidney'], 1], ['Solve: 3x + 5 = 20', ['x = 3', 'x = 5', 'x = 15', 'x = 25'], 1], ['Light travels fastest in…', ['Water', 'Glass', 'Air', 'A vacuum'], 3], ['Lake Tana is the source of which river?', ['The Awash', 'The Blue Nile', 'The Omo', 'The Tekeze'], 1]];
    Q.forEach(([prompt, options, correct], i) => { const qid = uid(); d.competition_questions.push({ id: qid, competition_id: cup, position: i + 1, prompt, options, points: 1 }); d.competition_keys.push({ question_id: qid, correct }); });
    const club = (d.communities || []).find(c => c.school_id && c.visibility === 'public');
    const scores = [8, 7, 7, 6, 6, 5, 5, 4, 4, 3, 3, 2, 8, 6, 5, 3];
    people.forEach((p, i) => { const sc = scores[i % scores.length], forClub = club && p.sid === club.school_id && i % 5 === 1 && inClub(club.id, p.u.id);
      d.competition_entries.push({ id: uid(), competition_id: cup, user_id: p.u.id, school_id: forClub ? null : p.sid && i % 6 !== 5 ? p.sid : null, community_id: forClub ? club.id : null, team_id: null, answers: {}, link: '', note: '', score: sc, max_score: 8, status: 'submitted', feedback: '', _started: true, started_at: at(-1.5), submitted_at: at(-1.4 + i / 100) }); });
    // an earlier cup, with its results out: past winners
    const old = mkc('cup-2025', { title: 'Supademy Maths Cup 2025', subject: 'Mathematics', kind: 'quiz', color: '#0f766e', banner_url: '', starts_at: at(-120), ends_at: at(-110), status: 'closed', results_at: at(-108), summary: 'Last year\'s maths cup. Winners are on the board.', minutes: 20 });
    people.slice(0, 7).forEach((p, i) => d.competition_entries.push({ id: uid(), competition_id: old, user_id: p.u.id, school_id: p.sid, community_id: null, team_id: null, answers: {}, link: '', note: '', score: [19, 17, 17, 15, 12, 10, 8][i], max_score: 20, status: 'submitted', feedback: '', _started: true, started_at: at(-115), submitted_at: at(-114) }));
    d.competition_prizes.push({ id: uid(), competition_id: old, place: 1, title: 'Gold medal', details: '' });
    S.save(); };
  // the sample cup looks for sponsors: one has given already
  const seedMoney = () => { const d = ext(); if (d.money_seeded || !d.competitions.some(c => c.id === 'cup-2026-r1')) return; d.money_seeded = true; const id = 'cup-2026-r1';
    (d.competition_funding = d.competition_funding || []).push({ competition_id: id, is_open: true, goal: 60000, share: 10, note: 'Prizes for the first three schools, travel for the finalists from outside the city, and lab materials for the final.' });
    funds().push({ id: 'fund-abay', competition_id: id, funder_id: null, name: 'Abay Books (sample)', url: '', logo_url: '', amount: 18000, for_what: 'prizes', message: 'Good luck to every school.', named: true, status: 'received', pay_to: '', answer: '', pay_way: 'cbe', pay_ref: 'FT26362ABCD', created_at: nowISO(), received_at: nowISO() });
    d.competition_spends.push({ id: 'spend-1', competition_id: id, kind: 'prize', what: 'Three trophies and medals', amount: 7500, created_at: nowISO() }, { id: 'spend-2', competition_id: id, kind: 'cost', what: 'Printing the posters', amount: 1200, created_at: nowISO() }); S.save(); };
  // the sample cup is put in place once the demo schools are there
  const init = s.init; s.init = async function () { const r = await init.apply(this, arguments); try { seedCup(); seedMoney(); } catch (e) { console.warn('The sample cup could not be loaded', e); } return r; };
  const reset = s.resetDemo; if (reset) s.resetDemo = function () { const r = reset.apply(this, arguments); setTimeout(() => { try { seedCup(); seedMoney(); } catch (e) {} }, 400); return r; };
  const reload = s.reloadSamples; if (reload) s.reloadSamples = async function () { const r = await reload.apply(this, arguments); try { db().arena_seeded = false; seedCup(); seedMoney(); } catch (e) {} return r; };
  return api;
};
/* @end-demo-only */

const make = STEM.makeStore;
STEM.makeStore = () => { const s = make(); if (s.mode === 'live') Object.assign(s, live(s)); else if (s.mode === 'demo') Object.assign(s, demo(s)); return s; };
})();
