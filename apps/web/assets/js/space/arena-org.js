/* Supademy 3.2, stage 2: the Competition Arena, the dashboard side (Compete in My space).
   Organizers: start from a template, prizes, sponsors, rubric and judges, judging with the rubric.
   Teachers and club leaders: confirm teams.  Everyone: my prizes.  School admins: allow competitions.
   Every rule is in the database; these pages only ask and show. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico, safe = D.safe;
const P = STEM.appPages = STEM.appPages || {}, C = () => (P.challenges = P.challenges || {});
const T = () => STEM.arenaTools;
const hex = c => /^#[0-9a-f]{6}$/i.test(c || '') ? c : '#4338ca';
const wrap = (key, fn) => { const f = () => { const base = C()[key]; if (!base || base._arena) return; const g = (el, u, rest) => fn(base, el, u, rest || []); g._arena = true; C()[key] = g; }; f(); setTimeout(f, 0); setTimeout(f, 400); };
const canPublicHost = u => u.role === 'admin' || !!(STEM.state.mySchool && STEM.state.mySchool.admin);

/* ---------- Start from a template ---------- */
const startPage = async (el, u) => {
  const sc = STEM.state.mySchool, pub = canPublicHost(u), tpl = STEM.COMPETE_TEMPLATES;
  el.innerHTML = D.head('Start a competition', 'Pick a template. Supademy makes the rounds as drafts; you add the questions, prizes and judges.', '<a class="btn ghost sm" href="#my/challenges/organize/new">Start from a blank page</a>') + `
    <form class="panel stackform cstart"><div class="pbody">
      <fieldset class="choice tpls"><legend>What kind of competition?</legend>${tpl.map((x, i) => `<label class="opt"><input type="radio" name="template" value="${E(x.id)}" ${i === 0 ? 'checked' : ''}><span class="tplc">${ico(x.icon)}<b>${E(x.name)}</b><small>${E(x.text)}</small><em>${x.rounds.map(E).join(' → ')}</em></span></label>`).join('')}</fieldset>
      <div class="grid2"><label>Title<input name="title" required minlength="3" maxlength="100" placeholder="e.g. Grade 10 science cup"></label>
        <label>First round starts<input name="starts_at" type="datetime-local" value="${new Date(Math.ceil((Date.now() + 864e5) / 36e5) * 36e5 - new Date().getTimezoneOffset() * 6e4).toISOString().slice(0, 16)}"></label>
        <label>Who can take part<select name="visibility">${pub ? '<option value="public">Everyone with an account</option>' : ''}${sc ? `<option value="school" ${pub ? '' : 'selected'}>Only ${E(sc.name)}</option>` : ''}</select></label></div>
      <div class="grid2 tsize" hidden><label>Smallest team<input name="team_min" type="number" min="1" max="10" value="3"></label><label>Largest team<input name="team_max" type="number" min="1" max="10" value="5"></label></div>
      <div class="row"><button class="btn y">Make the draft</button></div><p class="formmsg" aria-live="polite"></p></div></form>`;
  const f = el.querySelector('.cstart'), msg = f.querySelector('.formmsg'), sz = f.querySelector('.tsize');
  const kind = () => (f.querySelector('input[name=template]:checked') || {}).value, sync = () => { sz.hidden = !['hackathon', 'cup'].includes(kind()); f.team_min.value = f.team_min.value || 3; };
  f.querySelectorAll('input[name=template]').forEach(r => r.onchange = sync); sync();
  f.onsubmit = async e => { e.preventDefault(); msg.textContent = 'Making it…'; const vis = f.visibility.value;
    try { if (store().arenaReady) await store().arenaReady();
      const id = await store().competitionFromTemplate({ template: kind(), title: f.title.value, visibility: vis, school_id: vis === 'school' || (sc && u.role !== 'admin') ? (sc && sc.id) : (sc && sc.id) || null, starts_at: new Date(f.starts_at.value).toISOString(),
        team_min: ['hackathon', 'cup'].includes(kind()) ? f.team_min.value : null, team_max: ['hackathon', 'cup'].includes(kind()) ? f.team_max.value : null });
      ui.toast('The draft is ready'); location.hash = 'my/challenges/organize/' + id; }
    catch (er) { msg.textContent = /competition_from_template|schema cache|PGRST202/i.test(String(er.message)) ? 'This needs the latest database update (the Arena migration). Ask the site admin.' : ui.err(er); } };
};

/* ---------- Prizes, sponsors, rubric, judges ---------- */
// a small editor for rows of fields: cols = [[name, label, type, attrs]]
const rowsEditor = (box, cols, rows, { max = 8, add = 'Add a row', title = '' } = {}) => {
  let data = rows.length ? rows.map(r => ({ ...r })) : [];
  const read = () => [...box.querySelectorAll('.rrow')].map(r => Object.fromEntries(cols.map(([n]) => [n, r.querySelector(`[name=${n}]`).value])));
  const draw = () => { box.innerHTML = `<div class="rrows">${data.map((r, i) => `<div class="rrow">${cols.map(([n, l, ty, at]) => `<label>${l}<input name="${n}" type="${ty || 'text'}" ${at || ''} value="${E(r[n] ?? '')}"></label>`).join('')}<button type="button" class="iconbtn rdel" data-i="${i}" aria-label="Remove row ${i + 1}">${ico('trash')}</button></div>`).join('') || '<p class="note">Nothing yet.</p>'}</div>${data.length < max ? `<button type="button" class="btn ghost sm radd">${ico('plus')} ${add}</button>` : ''}`;
    box.querySelectorAll('.rdel').forEach(b => b.onclick = () => { data = read(); data.splice(+b.dataset.i, 1); draw(); });
    const a = box.querySelector('.radd'); if (a) a.onclick = () => { data = read(); data.push({}); draw(); const l = box.querySelectorAll('.rrow'); if (l.length) l[l.length - 1].querySelector('input').focus(); }; };
  draw(); return { read, set: x => { data = x; draw(); } };
};
const setupPage = async (el, id) => {
  const s = store(), c = await safe(() => s.getCompetition(id), null);
  if (!c || !c.organizer) { el.innerHTML = D.head('Not found') + D.empty('This competition does not exist, or you do not organize it.', '<a class="btn" href="#my/challenges/organize">Back</a>'); return; }
  const rounds = await safe(() => s.competitionRounds(id), []), root = (rounds[0] || { id }).id;
  const [prizes, sponsors, crit, judges] = await Promise.all([safe(() => s.listPrizes(root), []), safe(() => s.listSponsors(root), []), c.kind === 'project' ? safe(() => s.listCriteria(id), []) : [], safe(() => s.listJudges(id), [])]);
  const proj = c.kind === 'project';
  el.innerHTML = D.head('Prizes and judges: ' + E(c.title), 'What entrants see before they enter, and who marks the projects.', `<a class="btn ghost sm" href="#my/challenges/organize/${E(id)}">Edit</a><a class="btn ghost sm" href="#competition/${E(id)}">Public page</a><a class="btn ghost sm" href="#my/challenges/organize/${E(id)}/entries">Entries</a>`) + `
    <div class="dgrid2">${D.panel('Prizes', '<p class="note">Listed on the public page before anyone enters. A prize for a student under 18 goes through the school or a linked parent.</p><div class="ped"></div><div class="row"><button type="button" class="btn y sm psave">Save prizes</button></div><p class="formmsg pmsg" aria-live="polite"></p>')}
    ${D.panel('Sponsors', '<p class="note">Names, and links or logos that start with https://.</p><div class="sed"></div><div class="row"><button type="button" class="btn y sm ssave">Save sponsors</button></div><p class="formmsg smsg" aria-live="polite"></p>')}
    ${proj ? D.panel('Rubric', '<p class="note">Judges give marks for each part. The score is the share of the points, from 0 to 100, averaged across judges.</p><div class="red"></div><div class="row"><button type="button" class="btn y sm rsave">Save rubric</button><button type="button" class="btn ghost sm rdef">Use the standard rubric</button></div><p class="formmsg rmsg" aria-live="polite"></p>', '', 'span2') : ''}
    ${proj ? D.panel('Judges', `<p class="note">Teachers or Supademy staff. Nobody can judge entries from their own school or club, or a team they coach. Judges see entries without names.</p><ul class="plain jlist">${judges.map(j => `<li>${ico('user')} ${E(j.full_name)} <small class="muted">${E(j.school_name || '')}</small> <button type="button" class="linkbtn jrm" data-u="${E(j.user_id)}">Remove</button></li>`).join('') || '<li class="muted">No judges added yet. You can judge as the organizer.</li>'}</ul>
      <form class="row jadd"><label>Username of the judge<input name="u" required maxlength="40" autocapitalize="none" spellcheck="false"></label><button class="btn sm">Add the judge</button></form><p class="formmsg jmsg" aria-live="polite"></p>`, '', 'span2') : ''}</div>`;
  const pe = rowsEditor(el.querySelector('.ped'), [['place', 'Place', 'number', 'min="1" max="20" required'], ['title', 'Prize', 'text', 'maxlength="120" required'], ['details', 'Details', 'text', 'maxlength="300"']], prizes.map(p => ({ place: p.place, title: p.title, details: p.details })), { max: 10, add: 'Add a prize' });
  const se = rowsEditor(el.querySelector('.sed'), [['name', 'Name', 'text', 'maxlength="80" required'], ['url', 'Link', 'url', 'placeholder="https://"'], ['logo_url', 'Logo link', 'url', 'placeholder="https://"']], sponsors.map(p => ({ name: p.name, url: p.url, logo_url: p.logo_url })), { max: 10, add: 'Add a sponsor' });
  const save = (btn, msgSel, go) => { btn.onclick = async () => { const m = el.querySelector(msgSel); m.textContent = 'Saving…'; try { await go(); m.textContent = ''; ui.toast('Saved'); } catch (er) { m.textContent = ui.err(er); } }; };
  save(el.querySelector('.psave'), '.pmsg', async () => { const r = pe.read().filter(x => x.title.trim()); if (new Set(r.map(x => +x.place)).size !== r.length) throw new Error('Each place can have one prize only'); await s.savePrizes(root, r); });
  save(el.querySelector('.ssave'), '.smsg', async () => { const r = se.read().filter(x => x.name.trim()); r.forEach(x => { if ((x.url && !/^https:\/\//i.test(x.url)) || (x.logo_url && !/^https:\/\//i.test(x.logo_url))) throw new Error('Links must start with https://'); }); await s.saveSponsors(root, r); });
  if (proj) {
    const re = rowsEditor(el.querySelector('.red'), [['name', 'Part', 'text', 'maxlength="60" required'], ['details', 'What the judges look for', 'text', 'maxlength="200"'], ['points', 'Points', 'number', 'min="1" max="100" required']], crit.map(k => ({ name: k.name, details: k.details, points: k.points })), { max: 8, add: 'Add a part' });
    save(el.querySelector('.rsave'), '.rmsg', async () => { const r = re.read().filter(x => x.name.trim()); if (!r.length) throw new Error('Add at least one part'); await s.saveCriteria(id, r); });
    el.querySelector('.rdef').onclick = () => re.set(STEM.RUBRIC_DEFAULT.map(([name, details, points]) => ({ name, details, points })));
    el.querySelector('.jadd').onsubmit = async e => { e.preventDefault(); const m = el.querySelector('.jmsg'); try { await s.addJudge(id, e.target.u.value); ui.toast('Judge added'); setupPage(el, id); } catch (er) { m.textContent = ui.err(er); } };
    el.querySelectorAll('.jrm').forEach(b => b.onclick = async () => { try { await s.removeJudge(id, b.dataset.u); setupPage(el, id); } catch (er) { ui.toast(ui.err(er), 'bad'); } });
  }
};

/* ---------- Judging with the rubric ---------- */
const judgePage = async (el, id) => {
  const s = store(), c = await safe(() => s.getCompetition(id), null);
  if (!c || c.kind !== 'project') { el.innerHTML = D.head('Judging') + D.empty('This is not a project competition, or you cannot see it.', '<a class="btn" href="#my/challenges/organize/judging">Back</a>'); return; }
  const [crit, queue] = await Promise.all([safe(() => s.listCriteria(id), []), safe(() => s.judgeQueue(id), [])]);
  el.innerHTML = D.head('Judge: ' + E(c.title), c.results_at ? 'The results are published. The marks are final.' : 'You see each entry without names, so you judge the work only.', '<a class="btn ghost sm" href="#my/challenges/' + (c.organizer ? 'organize/judging' : 'judge') + '">Back</a>') +
    (crit.length ? '' : D.empty('The rubric is not ready yet.', c.organizer ? `<a class="btn" href="#my/challenges/organize/${E(id)}/setup">Add the rubric</a>` : '')) +
    (crit.length ? `<div class="jq">${queue.map(q => `<article class="card jentry"><header><b>Entry ${E(q.ref)}</b>${q.team ? ' ' + D.chip('Team') : ''} ${D.chip(q.status === 'judged' ? 'Judged' : 'To judge', q.status === 'judged' ? 'green' : 'amber')}${q.my_total != null ? ` <small class="muted">your total: ${+q.my_total} / ${crit.reduce((t, k) => t + k.points, 0)}</small>` : ''}${q.judges ? ` <small class="muted">${+q.judges} judge${q.judges > 1 ? 's' : ''} so far</small>` : ''}</header>
      ${q.link && /^https:\/\//i.test(q.link) ? `<p><a href="${E(q.link)}" target="_blank" rel="noopener noreferrer">${ico('link')} Open the project</a></p>` : ''}${q.note ? `<p class="small">${E(q.note)}</p>` : ''}
      ${q.blocked ? `<p class="note ahold">${ico('shield')} ${E(q.blocked)}</p>` : c.results_at ? '' : `<form class="rform" data-e="${E(q.entry)}"><div class="rgrid">${crit.map(k => `<label>${E(k.name)} <small class="muted">/ ${+k.points}</small><input name="k_${E(k.id)}" type="number" min="0" max="${+k.points}" step="0.5" required inputmode="decimal" aria-describedby="d_${E(k.id)}"></label>`).join('')}</div><label>Feedback for the entrant <small class="muted">(optional)</small><input name="fb" maxlength="1000"></label><div class="row"><button class="btn sm">Save my marks</button></div><p class="formmsg" aria-live="polite"></p></form>`}</article>`).join('') || D.empty('No project has been handed in yet.')}</div>` : '');
  el.querySelectorAll('.rform').forEach(f => f.onsubmit = async e => { e.preventDefault(); const m = f.querySelector('.formmsg'); m.textContent = 'Saving…';
    const scores = {}; crit.forEach(k => { scores[k.id] = f.elements['k_' + k.id].value; });
    try { const r = await s.judgeRubric(f.dataset.e, scores, f.fb.value); ui.toast('Saved'); judgePage(el, id); } catch (er) { m.textContent = ui.err(er); } });
};

/* ---------- Competitions I judge (judges need not organize anything) ---------- */
const judgeHome = async el => {
  el.innerHTML = D.head('Competitions I judge', 'You see each entry without names. Nobody judges their own school or club.') + `<div class="obox">${ui.loading}</div>`;
  const mine = await safe(() => store().myJudging ? store().myJudging() : [], []);
  el.querySelector('.obox').innerHTML = mine.length ? D.rows(mine.map(c => D.row({ href: '#my/challenges/judge/' + c.id, icon: 'check', tone: '#4338ca', title: c.title, sub: c.results_at ? 'Results are out' : 'Open to mark the entries', side: D.chip(c.results_at ? 'Final' : 'Judge', c.results_at ? 'green' : 'amber') })))
    : D.empty('Nobody has asked you to judge a competition yet. An organizer adds judges by username.');
};
C().judge = async (el, u, rest = []) => rest[0] ? judgePage(el, rest[0]) : judgeHome(el);

/* ---------- Teams to confirm ---------- */
const confirmPage = async el => {
  const s = store(); el.innerHTML = D.head('Teams to confirm', 'A team that competes for your school or club starts after a teacher or club leader confirms it.') + `<div class="ebox">${ui.loading}</div>`;
  const list = await safe(() => s.teamsToConfirm(), []);
  el.querySelector('.ebox').innerHTML = list.length ? D.rows(list.map(x => `<div class="row tconf" data-t="${E(x.team_id)}"><span class="rtext"><b>${E(x.team)}</b><small>${E(x.competition)} · for ${E(x.for_name)} · ${+x.size} of ${+x.team_min}–${+x.team_max} people${x.confirmed ? ' · coach: ' + E(x.coach || '—') : ''}</small><small>${(x.members || []).map(E).join(', ')}</small></span><span class="rside">${x.confirmed ? D.chip('Confirmed', 'green') : `<button type="button" class="btn y sm tok" ${x.size < x.team_min ? 'disabled title="The team is too small"' : ''}>Confirm and coach</button>`}</span></div>`))
    : D.empty('No team is waiting for you.', '<a class="btn ghost" href="#my/challenges/entries">My entries</a>');
  el.querySelectorAll('.tok').forEach(b => b.onclick = async () => { const id = b.closest('.tconf').dataset.t; if (!await ui.confirm('Confirm this team and be its coach? Its members can then start.', 'Confirm')) return; b.disabled = true;
    try { await s.confirmTeam(id); ui.toast('The team is confirmed'); confirmPage(el); } catch (er) { ui.toast(ui.err(er), 'bad'); b.disabled = false; } });
};

/* ---------- My entries: my prizes ---------- */
const ROUTE = { self: 'comes to you', school: 'is given through your school', parent: 'is given to a linked parent', hold: 'is held until a school or parent is linked' };
wrap('entries', async (base, el, u, rest) => {
  if (rest[0] === 'confirm') return confirmPage(el);
  await base(el, u, rest); if (rest[0] === 'team') return;
  const aw = await safe(() => store().myAwards ? store().myAwards() : [], []);
  if (aw.length) el.insertAdjacentHTML('beforeend', D.panel('My prizes', `<ul class="aaward">${aw.map(a => `<li><span class="pmedal" aria-hidden="true">${a.place <= 3 ? T().MEDAL[a.place - 1] : a.place}</span><div><b>${E(a.prize)}</b><small>${E(a.competition)}${a.for_name ? ' · for ' + E(a.for_name) : ''} · ${E(ROUTE[a.route] || a.route)}</small></div>${a.status === 'handed_over' ? D.chip('Handed over', 'green') : D.chip('Waiting', 'amber')}</li>`).join('')}</ul>`));
  { const n = (await safe(() => store().teamsToConfirm ? store().teamsToConfirm() : [], [])).filter(x => !x.confirmed).length;
    const jn = (await safe(() => store().myJudging ? store().myJudging() : [], [])).filter(x => !x.results_at).length;
    if (jn) el.insertAdjacentHTML('afterbegin', `<a class="cbanner" href="#my/challenges/judge">${ico('award')}<span><b>You judge ${jn} competition${jn > 1 ? 's' : ''}</b><small>Entries without names, marked with a rubric</small></span>${ico('arrow')}</a>`);
    if (n) el.insertAdjacentHTML('afterbegin', `<a class="cbanner" href="#my/challenges/entries/confirm">${ico('users')}<span><b>${n} team${n > 1 ? 's' : ''} to confirm</b><small>Teams that compete for your school or club</small></span>${ico('arrow')}</a>`); }
});

/* ---------- Organize: start page, setup, judging ---------- */
wrap('organize', async (base, el, u, rest) => {
  if (rest[0] === 'start') return startPage(el, u);
  if (rest[0] && rest[1] === 'setup') return setupPage(el, rest[0]);
  if (rest[0] && rest[1] === 'judge') return judgePage(el, rest[0]);
  await base(el, u, rest);
  if (rest[0] === 'judging') { const mine = (await safe(() => store().myJudging ? store().myJudging() : [], [])).filter(x => !x.results_at); const box = el.querySelector('.obox');
    if (mine.length && box) box.insertAdjacentHTML('afterend', D.panel('Competitions I judge', D.rows(mine.map(c => D.row({ href: '#my/challenges/judge/' + c.id, icon: 'check', tone: '#4338ca', title: c.title, sub: 'Entries without names, marked with the rubric', side: D.chip('Judge', 'amber') }))))); }
});

/* ---------- School admins: let students compete for the school ---------- */
const schoolToggle = async el => { const sc = STEM.state.mySchool; if (!sc || !sc.admin || !store().setSchoolCompeting || el.querySelector('.scompete')) return;
  const on = await safe(() => store().schoolCompeting(sc.id), true);
  const setf = el.querySelector('.setf'); (setf || el).insertAdjacentHTML(setf ? 'afterend' : 'beforeend', D.panel('Competitions', `<label class="check"><input type="checkbox" class="scompete" ${on ? 'checked' : ''}> Students and teachers may enter competitions for ${E(sc.name)}</label><p class="note">When this is off, nobody can enter a competition for the school, and school teams cannot be confirmed. People can still compete for themselves.</p><p class="formmsg" aria-live="polite"></p>`));
  const cb = el.querySelector('.scompete'); cb.onchange = async () => { const m = cb.closest('.pbody, .panel').querySelector('.formmsg'); try { await store().setSchoolCompeting(sc.id, cb.checked); ui.toast('Saved'); m.textContent = ''; } catch (er) { cb.checked = !cb.checked; m.textContent = ui.err(er); } }; };
const wrapSchoolSettings = () => { const A = P.school || {}; if (!A.settings || A.settings._arena) return;
  const base = A.settings; const g = async (el, u, rest) => { await base(el, u, rest); try { await schoolToggle(el); } catch (e) { /* the page works without it */ } }; g._arena = true; A.settings = g; };
setTimeout(wrapSchoolSettings, 0); setTimeout(wrapSchoolSettings, 400);
STEM.arenaOrg = { startPage, setupPage, judgePage, confirmPage, schoolToggle };
})();
