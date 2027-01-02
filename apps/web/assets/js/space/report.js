/* The progress report: one A4 page worth printing, good in black and white. At #report (mine) and #report/<person> (a child, a student, a tutee).
   Who may open it is decided by the database (progress_report: the student, a linked parent, the class teacher, an agreed tutor).
   A teacher or tutor can add one line. Print, save as PDF, copy the link. Loaded by name from the stub in pages/account.js. Words: lang/report-words.js.
   LIVE: progress_report and set_report_line (20270215150000_supademy_progress_report.sql); before that update the page says so.
   DEMO: built in this browser from the sample work, for the student themself and for staff. */
(() => {
const ui = STEM.ui, { E } = ui, S = () => STEM.store, fmtDate = ui.fmtDate;
const day = d => d.toISOString().slice(0, 10);
const missing = e => /PGRST202|could not find|does not exist|schema cache/i.test(String((e && (e.message || e.code)) || e));

/* ---------- the data layer ---------- */
/* @demo-only const build = () => {}, setLineDemo = () => {}; */
const build = async (person, from, to) => {
  const st = S(), me = STEM.state.user, id = person || me.id, own = id === me.id, a = +new Date(from + 'T00:00:00'), b = +new Date(to + 'T23:59:59'), t = v => +new Date(v || 0), inp = v => t(v) >= a && t(v) <= b;
  const [status, prog, att, exams, subs, users] = await Promise.all([st.certStatus(own ? undefined : id), own ? st.myProgress() : st.userProgress(id), own ? st.myAttempts() : st.userAttempts(id), st.listExams(), own && st.mySubmissions ? st.mySubmissions() : [], own ? [me] : st.listProfiles()]);
  const p = users.find(u => u.id === id) || me, labs = STEM.state.labs;
  const subjects = status.filter(s => s.labs_total > 0).map(s => { const sub = STEM.state.subjects.find(x => x.id === s.subject_id) || { name: s.subject_id }, ids = labs.filter(l => l.subject_id === s.subject_id && l.published).map(l => l.id), pr = prog.filter(x => ids.includes(x.lab_id));
    return { id: s.subject_id, name: sub.name, labs_total: s.labs_total, labs_need: s.labs_need == null ? s.labs_total : s.labs_need, labs_saved: s.labs_saved == null ? s.labs_opened : s.labs_saved, labs_done: s.labs_completed,
      labs_in_period: pr.filter(x => inp(x.last_at)).length, exams: att.filter(x => inp(x.submitted_at) && (exams.find(e => e.id === x.exam_id) || {}).subject_id === s.subject_id).map(x => ({ title: (exams.find(e => e.id === x.exam_id) || {}).title || 'Exam', percent: +x.percent, passed: x.passed, at: x.submitted_at })) }; });
  return { person: { id, name: p.full_name || p.username, grade: p.grade || '', school: (STEM.state.mySchool || {}).name || '' }, from, to, subjects,
    marks: subs.filter(x => x.grade != null && inp(x.graded_at || x.submitted_at)).map(x => ({ title: x.title || 'Hand-in', grade: x.grade, at: x.graded_at || x.submitted_at })), attendance: null, goal: null,
    line: (JSON.parse(localStorage.getItem('supademyReportLine') || '{}')[id]) || null, may_write_line: !own && ui.isStaff(),
    labs_in_period: prog.filter(x => inp(x.last_at) && (x.completed || x.seconds >= 60)).length, minutes_in_period: Math.round(prog.filter(x => inp(x.last_at)).reduce((s, x) => s + (+x.seconds || 0), 0) / 60), certificates: 0 };
};
const setLineDemo = (id, text) => { const k = JSON.parse(localStorage.getItem('supademyReportLine') || '{}'); if (text) k[id] = { text, role: STEM.state.user.role === 'tutor' ? 'tutor' : 'teacher', at: new Date().toISOString() }; else delete k[id]; localStorage.setItem('supademyReportLine', JSON.stringify(k)); };
/* @end-demo-only */
const api = () => { const st = S();
  return { get: (person, from, to) => st.mode === 'live' ? st._space.rpc('progress_report', { p_person: person || null, p_from: from, p_to: to }) : build(person, from, to),
    line: (person, text) => st.mode === 'live' ? st._space.rpc('set_report_line', { p_person: person, p_line: text }) : Promise.resolve(setLineDemo(person, text)) }; };

/* ---------- the page ---------- */
const STYLE = `.rp{max-width:820px;margin:0 auto;color:#111;background:#fff;padding:22px 26px;border:1px solid var(--line);font-size:14px;line-height:1.4}
.rp h1{font-size:26px;margin:0}.rp h2{font-size:15px;margin:18px 0 6px;padding-bottom:3px;border-bottom:1.5px solid #111;text-transform:none;letter-spacing:0}.rp small,.rp .rm{color:#444;font-size:13px}
.rp header{display:flex;align-items:center;gap:12px;border-bottom:3px solid #111;padding-bottom:10px;margin-bottom:10px}.rp header svg{width:38px;height:38px}.rp header .rw{margin-inline-start:auto;text-align:end}
.rp .rn{display:grid;grid-template-columns:repeat(4,1fr);gap:0;border:1px solid #111}.rp .rn div{padding:8px 10px;border-inline-end:1px solid #111}.rp .rn div:last-child{border:0}.rp .rn b{display:block;font-size:20px}
.rp table{width:100%;border-collapse:collapse}.rp th,.rp td{color:#111;text-align:start;padding:5px 6px;border-bottom:1px solid #bbb;vertical-align:middle}.rp th{font-size:13px;color:#333;font-weight:600}
.rp .rb{display:block;height:10px;border:1px solid #111;background:#fff;min-width:80px}.rp .rb i{display:block;height:100%;background:#111}
.rp .rl{margin:0;padding:8px 10px;border-inline-start:4px solid #111;background:#f2f2f2}.rp .rq{display:flex;gap:14px;align-items:center;margin-top:18px;border-top:1px solid #111;padding-top:10px}.rp .rq svg{width:84px;height:84px;flex:none}
.rpbar{display:flex;flex-wrap:wrap;gap:8px;align-items:end;max-width:820px;margin:0 auto 12px}.rpbar label{display:grid;gap:3px;font-size:13px}.rpbar input{min-height:44px;padding:0 10px;border:1px solid var(--field);border-radius:10px;background:var(--panel);color:var(--ink);font:inherit;font-size:var(--text)}.rpbar .btn{min-height:44px}.rpline{max-width:820px;margin:10px auto}
@media(max-width:600px){.rp{padding:14px}.rp .rn{grid-template-columns:repeat(2,1fr)}.rp .rn div{border-bottom:1px solid #111}.rp th:nth-child(n+4),.rp td:nth-child(n+4){display:none}}
@media print{@page{size:A4 portrait;margin:12mm}header.top,.acct,.demobar,footer,.noprint,.toast,#acctBtn{display:none!important}body,.band{background:#fff!important}.band{padding:0!important}.rp{border:0;padding:0;max-width:none;font-size:11pt}.rp .rn div,.rp .rb{-webkit-print-color-adjust:exact;print-color-adjust:exact}}`;
const style = () => { if (!document.getElementById('rpcss')) { const s = document.createElement('style'); s.id = 'rpcss'; s.textContent = STYLE; document.head.appendChild(s); } };
const bar = (n, of) => `<span class="rb" role="img" aria-label="${n} of ${of}"><i style="width:${of ? Math.min(100, Math.round(100 * n / of)) : 0}%"></i></span>`;
const NEXT = { 0: 'Work in {need} labs to become an Explorer', 1: 'Finish {need} labs and pass an exam to become an Investigator', 2: 'Pass a second exam with an average of 85% to become a Scientist' };

const paper = (r, link) => {
  const sub = r.subjects, marks = r.marks || [], att = r.attendance, gl = r.goal, qr = STEM.qr ? STEM.qr.svg(link, { margin: 1, label: 'QR code that opens this report' }) : '';
  const allExams = sub.flatMap(s => s.exams.map(e => ({ ...e, subject: s.name }))).sort((a, b) => String(b.at).localeCompare(String(a.at)));
  const avg = allExams.length ? Math.round(allExams.reduce((t, e) => t + (+e.percent || 0), 0) / allExams.length) : null;
  const nexts = sub.map(s => { const need = s.labs_need, lv = s.labs_saved < need ? 0 : s.labs_done < need || !s.exams.some(e => e.passed) ? 1 : 2; return `${s.name}: ${NEXT[lv].replace('{need}', need)}`; }).slice(0, 4);
  return `<article class="rp" aria-label="Progress report"><header><svg aria-hidden="true" viewBox="0 0 40 40" fill="currentColor"><use href="#logoMark"/></svg><div><h1 data-noi18n>${E(r.person.name)}</h1><span class="rm" data-noi18n>${E([r.person.grade, r.person.school].filter(Boolean).join(' · '))}</span></div>
      <div class="rw"><b>Progress report</b><br><span class="rm">${E(fmtDate(r.from))} to ${E(fmtDate(r.to))}</span></div></header>
    <div class="rn"><div><b data-noi18n>${r.labs_in_period}</b><small>Labs worked on</small></div><div><b data-noi18n>${r.minutes_in_period}</b><small>Minutes in labs</small></div><div><b data-noi18n>${avg == null ? '–' : avg + '%'}</b><small>Exam average</small></div>
      <div><b data-noi18n>${att ? att.present + att.late : '–'}</b><small>${att ? `Days at school (${att.absent} absent)` : 'Days at school'}</small></div></div>
    ${gl && gl.unit ? `<p class="rm" style="margin:8px 0 0">Weekly goal: <b data-noi18n>${E(gl.target + ' ' + gl.unit)}</b>. This week: <b data-noi18n>${E(gl.done)}</b>.</p>` : ''}
    <h2>Subjects</h2><table><thead><tr><th>Subject</th><th>Labs with saved work</th><th>Progress</th><th>Finished</th></tr></thead><tbody>${sub.map(s => `<tr><td data-noi18n>${E(s.name)}</td><td data-noi18n>${Math.min(s.labs_saved, s.labs_need)} of ${s.labs_need}</td><td>${bar(Math.min(s.labs_saved, s.labs_need), s.labs_need)}</td><td data-noi18n>${s.labs_done}</td></tr>`).join('') || '<tr><td colspan="4">No labs yet.</td></tr>'}</tbody></table>
    ${allExams.length || marks.length ? `<h2>Marks</h2><table><thead><tr><th>Work</th><th>Subject</th><th>Mark</th><th>Date</th></tr></thead><tbody>${allExams.slice(0, 8).map(e => `<tr><td data-noi18n>${E(e.title)}</td><td data-noi18n>${E(e.subject)}</td><td data-noi18n>${Math.round(e.percent)}%${e.passed ? '' : ' (not passed)'}</td><td data-noi18n>${E(fmtDate(e.at))}</td></tr>`).join('')}${marks.slice(0, 8).map(m => `<tr><td data-noi18n>${E(m.title)}</td><td>Hand-in</td><td data-noi18n>${E(m.grade)}</td><td data-noi18n>${E(fmtDate(m.at))}</td></tr>`).join('')}</tbody></table>` : ''}
    ${r.line ? `<h2>From the ${r.line.role === 'tutor' ? 'tutor' : 'teacher'}</h2><p class="rl" data-noi18n>${E(r.line.text)}</p>` : ''}
    <h2>What comes next</h2><ul style="margin:0;padding-inline-start:1.2em">${nexts.map(n => `<li data-noi18n>${E(n)}</li>`).join('') || '<li>Open a lab and start.</li>'}</ul>
    <div class="rq">${qr}<small>This report is private. It opens for the student, their linked parent, their class teacher and their tutor, and for nobody else.</small></div></article>`;
};

async function view(el, { id } = {}) {
  style(); if (STEM.i18n.lang !== 'en') await STEM.loadScript('assets/js/lang/report-words.js').catch(() => {});
  const to0 = new Date(), from0 = new Date(+to0 - 29 * 864e5); let from = day(from0), to = day(to0);
  el.innerHTML = `<div class="band rpband"><div class="wrap"><div class="rpbar noprint"><a class="btn ghost" href="#dashboard">Back</a>
      <label>From<input type="date" name="f" value="${from}"></label><label>To<input type="date" name="t" value="${to}"></label>
      ${[['Week', 7], ['Month', 30], ['Three months', 90]].map(([n, d]) => `<button type="button" class="btn ghost sm" data-d="${d}">${n}</button>`).join('')}
      <button type="button" class="btn y pr">Print or save as PDF</button><button type="button" class="btn ghost cp">Copy the link</button></div><div class="rpbody">${ui.loading}</div></div></div>`;
  const body = el.querySelector('.rpbody'), f = el.querySelector('[name=f]'), t = el.querySelector('[name=t]');
  const load = async () => { body.innerHTML = ui.loading;
    try { const r = await api().get(id, from, to), link = STEM.at.url('report' + (id ? '/' + id : ''));
      body.innerHTML = paper(r, link) + (r.may_write_line ? `<form class="rpline noprint"><label>One line for the report, from you<input name="l" maxlength="240" value="${E((r.line && r.line.text) || '')}"></label> <button class="btn sm" type="submit">Save the line</button> <span class="rm" role="status"></span></form>` : '');
      const lf = body.querySelector('.rpline'); if (lf) lf.onsubmit = async e => { e.preventDefault(); try { await api().line(r.person.id, lf.l.value); lf.querySelector('span').textContent = 'Saved'; load(); } catch (x) { lf.querySelector('span').textContent = ui.err(x); } };
      el.querySelector('.cp').onclick = () => ui.copy(link);
    } catch (e) { body.innerHTML = `<p class="empty">${E(missing(e) ? 'The report needs the latest database update. Ask the person who runs Supademy.' : ui.err(e))}</p>`; } };
  const set = () => { from = f.value; to = t.value; load(); };
  f.onchange = t.onchange = set;
  el.querySelectorAll('[data-d]').forEach(b => b.onclick = () => { const e = new Date(); t.value = day(e); f.value = day(new Date(+e - (+b.dataset.d - 1) * 864e5)); set(); });
  el.querySelector('.pr').onclick = () => { try { window.print(); } catch (e) { ui.toast('Printing is not available here. Open the live site to print.'); } };
  await load();
}
STEM.reportPage = view;
})();
