/* Teacher Challenge Mode: lab challenges for a class (e.g. "Find the volume of revolution for y = x²",
   "Build a circuit with 150 Ω total resistance"). Number answers and lab missions are graded automatically;
   lab reports are marked by the teacher. Passing gives the badge chosen by the teacher.
   Teachers get class completion rates, a student-by-challenge grid, a printable grade sheet and CSV. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store;
const KIND = { number: 'Number answer (auto-graded)', mission: 'Complete a lab mission (auto-graded)', report: 'Lab report (teacher marks it)' };
const PRESETS = [
  { title: 'Find the volume of revolution for y = x² from x = 0 to 1', lab_id: 'advanced-calculus', kind: 'number', unit: '', points: 10, badge: 'Calculus Champion', instructions: 'Spin the area under y = x² (from 0 to 1) round the x-axis. Work out V = π∫(x²)² dx and give the answer to 2 decimal places.', key: { answer: 0.6283, tolerance: 0.006 } },
  { title: 'Build a circuit with 150 Ω total resistance', lab_id: 'circuit-studio', kind: 'number', unit: 'Ω', points: 10, badge: 'Circuit Builder', instructions: 'Use resistors in series and/or parallel so the whole circuit has 150 Ω. Measure the battery current and use R = V ÷ I. Type the total resistance.', key: { answer: 150, tolerance: 1.5 } },
  { title: 'Find the concentration of the unknown acid', lab_id: 'titration-lab', kind: 'report', unit: '', points: 20, badge: 'Titration Pro', instructions: 'Titrate the unknown acid, record your burette readings, and write a lab report with your calculation.', key: {} }
];
const labName = id => (STEM.state.labs.find(l => l.id === id) || {}).title || id || 'Any lab';
// Lab missions are listed when a lab starts; start one off-screen to read its missions
const missionsOf = labId => { if (STEM.MISSIONS && STEM.MISSIONS[labId]) return STEM.MISSIONS[labId]; const sim = STEM.SIMS.find(s => s.id === labId); if (sim) { try { const box = document.createElement('div'); sim.mount(box); } catch (e) {} } return (STEM.MISSIONS || {})[labId] || []; };

STEM.challenges = {
  // a student finished a lab mission: hand it in for any matching class challenge
  async onMission(labId, mid) {
    const u = STEM.state.user; if (!u || u.role !== 'student') return;
    try {
      const classes = await store().listClasses();
      for (const c of classes) {
        const [chs, subs] = await Promise.all([store().listChallenges(c.id), store().listChallengeSubmissions(c.id)]);
        for (const ch of chs.filter(x => x.kind === 'mission' && x.lab_id === labId && x.target === mid && !subs.some(s => s.challenge_id === x.id && s.user_id === u.id && s.passed))) {
          const r = await store().submitChallenge(ch.id, { mission: mid });
          if (r && r.passed) { ui.toast(`🏅 Challenge complete: ${ch.title}${r.badge ? ` · badge “${r.badge}”` : ''}`); if (STEM.sound) STEM.sound.play('ding'); }
        }
      }
    } catch (e) { console.warn(e); }
  },
  tab: async (body, { c, id, staff, people }) => {
    const me = STEM.state.user;
    const [chs, subs] = await Promise.all([store().listChallenges(id), store().listChallengeSubmissions(id)]);
    // mission challenges need their lab's code to list its missions (labs load on first use)
    await Promise.all([...new Set(chs.filter(ch => ch.kind === 'mission').map(ch => ch.lab_id))].map(l => STEM.loadSim(l).catch(() => null)));
    const students = people.filter(p => p.role === 'student');
    const best = (chId, uid) => { const s = subs.filter(x => x.challenge_id === chId && x.user_id === uid); return s.find(x => x.passed) || s.find(x => x.passed == null) || s[s.length - 1] || null; };
    const cellText = s => !s ? '–' : s.passed ? `✓ ${s.score ?? ''}` : s.passed == null ? 'to mark' : '✗';
    if (staff) {
      const rate = ch => students.length ? Math.round(100 * students.filter(p => (best(ch.id, p.user_id) || {}).passed).length / students.length) : 0;
      body.innerHTML = `<div class="row between noprint"><p class="note">Number answers and lab missions are graded automatically. Students get the badge when they pass.</p><button class="btn y newch">+ New challenge</button></div>
        ${chs.length ? `<div class="chlist">${chs.map(ch => `<article class="chcard"><div class="row between"><div><b>${E(ch.title)}</b><small>${E(labName(ch.lab_id))} · ${E(KIND[ch.kind].split(' (')[0])} · ${ch.points} pts${ch.badge ? ` · 🏅 ${E(ch.badge)}` : ''}${ch.due_date ? ` · due ${ui.fmtDate(ch.due_date)}` : ''}</small></div>
          <div class="row tight noprint"><button class="btn ghost sm ed" data-id="${E(ch.id)}">Edit</button><button class="btn ghost sm dl" data-id="${E(ch.id)}">Delete</button></div></div>
          ${ui.bar(rate(ch), 100)}<small class="muted">${rate(ch)}% of students passed · answer: ${ch.kind === 'number' ? `${E(ch.key && ch.key.answer)} ± ${E(ch.key && ch.key.tolerance)} ${E(ch.unit)}` : ch.kind === 'mission' ? E((missionsOf(ch.lab_id).find(m => m.id === ch.target) || {}).title || ch.target) : 'teacher marks'}</small></article>`).join('')}</div>
          <div class="row between"><h3 class="sec">Class progress</h3><div class="row tight noprint"><button class="btn ghost sm prt">🖨 Print grade sheet</button><button class="btn ghost sm csv">Download CSV</button></div></div>
          <div class="tablewrap gradesheet"><p class="printonly"><b>${E(c.name)}</b> · Lab challenges · ${ui.fmtDate(new Date().toISOString().slice(0, 10))}</p><table><thead><tr><th>Student</th>${chs.map(ch => `<th title="${E(ch.title)}">${E(ch.title.slice(0, 28))}${ch.title.length > 28 ? '…' : ''}</th>`).join('')}<th>Points</th><th>Badges</th></tr></thead>
            <tbody>${students.map(p => { let pts = 0, bd = 0; const cells = chs.map(ch => { const s = best(ch.id, p.user_id); if (s && s.passed) { pts += +s.score || 0; if (ch.badge) bd++; } return `<td class="${s && s.passed ? 'gok' : s && s.passed === false ? 'gbad' : ''}">${s && s.passed == null && s.report_id ? `<button class="linkbtn mk" data-s="${E(s.id)}">to mark</button>` : cellText(s)}</td>`; }).join('');
              return `<tr><td>${E(p.full_name || p.username)}</td>${cells}<td><b>${pts}</b></td><td>${bd}</td></tr>`; }).join('')}
            <tr class="tot"><td>Completion</td>${chs.map(ch => `<td>${rate(ch)}%</td>`).join('')}<td></td><td></td></tr></tbody></table></div>` : '<p class="empty">No challenges yet. Create one, or start from an example.</p>'}`;
      body.querySelector('.newch').onclick = () => dialog(id, null);
      body.querySelectorAll('.ed').forEach(b => b.onclick = () => dialog(id, chs.find(x => x.id === b.dataset.id)));
      body.querySelectorAll('.dl').forEach(b => b.onclick = async () => { if (!(await ui.confirm('Delete this challenge and its results? Badges already given stay.', 'Delete', true))) return; await store().deleteChallenge(b.dataset.id); STEM.route({ keepScroll: true }); });
      body.querySelectorAll('.mk').forEach(b => b.onclick = () => markDialog(subs.find(s => s.id === b.dataset.s), chs, people));
      const pr = body.querySelector('.prt'); if (pr) pr.onclick = () => { document.body.classList.add('printing-grades'); window.print(); setTimeout(() => document.body.classList.remove('printing-grades'), 1000); };
      const cs = body.querySelector('.csv'); if (cs) cs.onclick = () => ui.download(`${c.name.replace(/\W+/g, '-')}-challenges.csv`, ui.csv([['Student', 'Username', ...chs.map(ch => ch.title), 'Points'], ...students.map(p => { let pts = 0; return [p.full_name, p.username, ...chs.map(ch => { const s = best(ch.id, p.user_id); if (s && s.passed) pts += +s.score || 0; return s ? (s.passed ? 'passed ' + (s.score ?? '') : s.passed == null ? 'to mark' : 'not yet') : ''; }), pts]; })]), 'text/csv');
      return;
    }
    // ---- student view
    let badges = []; try { badges = (await store().myBadges()).filter(b => b.class_id === id || !b.class_id); } catch (e) {}
    body.innerHTML = `${badges.length ? `<div class="badgerow">${badges.map(b => `<span class="badgechip">🏅 ${E(b.name)}</span>`).join('')}</div>` : ''}
      ${chs.length ? chs.map(ch => { const s = best(ch.id, me.id), st = !s ? '' : s.passed ? `<span class="badge ok">✓ Passed · ${s.score} pts</span>` : s.passed == null ? '<span class="badge">Handed in · waiting for your teacher</span>' : '<span class="badge bad">Not yet: try again</span>';
        const mis = ch.kind === 'mission' ? (missionsOf(ch.lab_id).find(m => m.id === ch.target) || {}).title : '';
        return `<article class="chcard" data-id="${E(ch.id)}"><div class="row between"><div><b>${E(ch.title)}</b><small>${E(labName(ch.lab_id))} · ${ch.points} pts${ch.badge ? ` · 🏅 ${E(ch.badge)}` : ''}${ch.due_date ? ` · due ${ui.fmtDate(ch.due_date)}` : ''}</small></div>${st}</div>
          ${ch.instructions ? ui.richText(ch.instructions) : ''}${s && s.feedback ? `<p class="out"><b>Teacher:</b> ${E(s.feedback)}</p>` : ''}
          <div class="row tight">${ch.lab_id ? `<a class="btn ghost sm" href="#${E(ch.lab_id)}">Open the lab</a>` : ''}
          ${s && s.passed ? '' : ch.kind === 'number' ? `<input class="ans" inputmode="decimal" placeholder="Your answer${ch.unit ? ' (' + E(ch.unit) + ')' : ''}" style="max-width:180px"><button class="btn y sm sub">Submit</button>`
            : ch.kind === 'mission' ? `<span class="note">Complete the mission “${E(mis || ch.target)}” in the lab. It is checked automatically.</span>` : '<span class="note">Write it in the lab’s “📝 Lab report” drawer, then press “Hand in for a challenge”.</span>'}</div></article>`; }).join('') : '<p class="empty">No challenges in this class yet.</p>'}`;
    body.querySelectorAll('.chcard .sub').forEach(b => b.onclick = async () => { const card = b.closest('.chcard'), v = card.querySelector('.ans').value.trim(); if (!v) return ui.toast('Type your answer first', 'bad');
      b.disabled = true; try { const r = await store().submitChallenge(card.dataset.id, { value: v }); if (r.passed) { ui.toast(`🏅 Correct!${r.badge ? ` You earned the badge “${r.badge}”.` : ''}`); if (STEM.sound) STEM.sound.play('ding'); } else ui.toast('Not quite. Check your working and try again.', 'bad'); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); b.disabled = false; } });
  }
};

function dialog(classId, ch) {
  const labs = STEM.state.labs.filter(l => l.published && l.kind === 'builtin');
  const v = ch || { title: '', lab_id: labs[0] ? labs[0].id : '', kind: 'number', unit: '', points: 10, badge: '', target: '', due_date: '', instructions: '', key: { answer: '', tolerance: '' } };
  const m = ui.modal(`<h3>${ch ? 'Edit challenge' : 'New lab challenge'}</h3>
    ${ch ? '' : `<div class="row tight"><span class="note">Start from an example:</span>${PRESETS.map((p, i) => `<button type="button" class="btn ghost sm pre" data-i="${i}">${E(p.title.split(' ').slice(0, 5).join(' '))}…</button>`).join('')}</div>`}
    <form class="stackform"><label>Title<input name="title" required maxlength="150"></label>
      <div class="grid2"><label>Lab<select name="lab_id">${labs.map(l => `<option value="${E(l.id)}">${E(l.title)}</option>`).join('')}</select></label>
        <label>How it is graded<select name="kind">${Object.entries(KIND).map(([k, t]) => `<option value="${k}">${t}</option>`).join('')}</select></label></div>
      <div class="grid2 knum"><label>Correct answer<input name="answer" inputmode="decimal"></label><label>Allowed error (±)<input name="tolerance" inputmode="decimal" placeholder="e.g. 0.01"></label><label>Unit (optional)<input name="unit" maxlength="20"></label></div>
      <label class="kmis2">Mission to complete<select name="target"></select></label>
      <div class="grid2"><label>Points<input name="points" type="number" min="0" max="1000"></label><label>Badge for passing (optional)<input name="badge" maxlength="60" placeholder="e.g. Circuit Builder"></label></div>
      <label>Due date (optional)<input name="due_date" type="date"></label>
      <label>Instructions for students<textarea name="instructions" rows="3" maxlength="3000"></textarea></label>
      <div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">${ch ? 'Save' : 'Create challenge'}</button></div></form>`, { wide: true });
  const f = m.el.querySelector('form');
  const fill = x => { f.title.value = x.title || ''; f.lab_id.value = x.lab_id || ''; f.kind.value = x.kind || 'number'; f.answer.value = x.key && x.key.answer != null ? x.key.answer : ''; f.tolerance.value = x.key && x.key.tolerance != null ? x.key.tolerance : ''; f.unit.value = x.unit || ''; f.points.value = x.points ?? 10; f.badge.value = x.badge || ''; f.due_date.value = x.due_date || ''; f.instructions.value = x.instructions || ''; f.target.dataset.want = x.target || ''; sync(); };
  const sync = () => { const k = f.kind.value; m.el.querySelector('.knum').hidden = k !== 'number'; m.el.querySelector('.kmis2').hidden = k !== 'mission';
    if (k === 'mission') { const lab = f.lab_id.value, want = f.target.dataset.want || f.target.value; f.target.dataset.want = ''; f.target.innerHTML = '<option value="">Loading the lab’s missions…</option>';
      STEM.loadSim(lab).catch(() => null).then(() => { if (f.lab_id.value !== lab || f.kind.value !== 'mission') return; const ms = missionsOf(lab);
        f.target.innerHTML = ms.length ? ms.map(x => `<option value="${E(x.id)}">${E(x.title)}</option>`).join('') : '<option value="">This lab has no missions</option>'; if (want) f.target.value = want; }); } };
  f.kind.onchange = sync; f.lab_id.onchange = sync; fill(v);
  m.el.querySelectorAll('.pre').forEach(b => b.onclick = () => fill(PRESETS[+b.dataset.i]));
  m.el.querySelector('.c').onclick = m.close;
  f.onsubmit = async e => { e.preventDefault(); const k = f.kind.value;
    if (k === 'number' && !isFinite(parseFloat(f.answer.value))) return ui.toast('Give the correct answer as a number', 'bad');
    if (k === 'mission' && !f.target.value) return ui.toast('Choose a mission', 'bad');
    const row = { ...(ch ? { id: ch.id } : {}), class_id: classId, title: f.title.value.trim(), lab_id: f.lab_id.value, kind: k, unit: f.unit.value.trim(), points: +f.points.value || 0, badge: f.badge.value.trim(), target: k === 'mission' ? f.target.value : '', due_date: f.due_date.value || null, instructions: f.instructions.value.trim(),
      key: { answer: k === 'number' ? parseFloat(String(f.answer.value).replace(',', '.')) : null, tolerance: Math.abs(parseFloat(String(f.tolerance.value).replace(',', '.'))) || 0, mission: k === 'mission' ? f.target.value : '' } };
    try { await store().saveChallenge(row); m.close(); ui.toast('Challenge saved'); STEM.route({ keepScroll: true }); } catch (er) { ui.toast(ui.err(er), 'bad'); } };
}

async function markDialog(s, chs, people) {
  const ch = chs.find(x => x.id === s.challenge_id), p = people.find(x => x.user_id === s.user_id) || {};
  let rep = null; try { rep = s.report_id ? await store().getReport(s.report_id) : null; } catch (e) {}
  const m = ui.modal(`<h3>Mark: ${E(ch.title)}</h3><p>${E(p.full_name || '')}${rep ? ` · <a href="#report-${E(rep.id)}" target="_blank">Open the full report</a>` : ''}</p>
    ${rep ? `<div class="reportpeek">${STEM.reports.html(rep, p.full_name)}</div>` : '<p class="empty">The report was deleted.</p>'}
    <form class="stackform"><div class="grid2"><label>Score (out of ${ch.points})<input name="score" type="number" min="0" max="${ch.points}" value="${ch.points}"></label><label class="check"><input type="checkbox" name="passed" checked> Passed (gives the badge)</label></div>
    <label>Feedback for the student<textarea name="fb" rows="3" maxlength="2000"></textarea></label><div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">Save mark</button></div></form>`, { wide: true });
  const f = m.el.querySelector('form'); m.el.querySelector('.c').onclick = m.close;
  f.onsubmit = async e => { e.preventDefault(); try { await store().markSubmission(s.id, +f.score.value || 0, f.passed.checked, f.fb.value.trim()); m.close(); ui.toast('Marked'); STEM.route({ keepScroll: true }); } catch (er) { ui.toast(ui.err(er), 'bad'); } };
}
})();
