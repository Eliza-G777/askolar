/* The competition playground: pick an idea or a template, see the poster change as you type, and get drafts that are ready to finish.
   Loaded by name when "Start a competition" opens (arena-org.js). The rounds are made by competition_from_template in the database. */
(() => {
const style = document.createElement('style'); style.textContent = `
.pgwrap{display:grid;grid-template-columns:minmax(0,1fr) minmax(260px,340px);gap:20px;align-items:start}
.pgideas{display:flex;gap:10px;overflow-x:auto;scrollbar-width:none;padding:2px;margin:0 -2px 16px}.pgideas::-webkit-scrollbar{display:none}
:root .pgideas button{flex:0 0 196px;display:grid;gap:4px;align-content:start;text-align:start;padding:14px;min-height:112px;border:1px solid var(--line);border-top:4px solid var(--cc);border-radius:14px;background:var(--panel);color:var(--ink);font:inherit;box-shadow:none;white-space:normal}
:root .pgideas button[aria-pressed=true]{border-color:var(--cc);background:color-mix(in srgb,var(--cc) 10%,var(--panel))}.pgideas small{color:var(--mut);line-height:1.35}
.pgside{position:sticky;top:84px;display:grid;gap:10px}.pgside h3{margin:0;font-size:16px}
.pgposter{display:grid;gap:12px;padding:22px;border-radius:18px;color:#fff;background:linear-gradient(155deg,color-mix(in srgb,var(--cc) 74%,#0b1020),color-mix(in srgb,var(--cc) 34%,#0b1020))}
.pgposter small{color:rgba(255,255,255,.86)}.pgposter h4{margin:0;font-size:26px;line-height:1.15;overflow-wrap:anywhere;color:#fff}.pgposter p{margin:0;color:#fff}.pgposter ol{list-style:none;margin:0;padding:0;display:grid;gap:6px}.pgposter li{display:flex;gap:8px;align-items:center;padding:8px 10px;border-radius:10px;background:rgba(255,255,255,.14)}
.pgcolors{display:flex;flex-wrap:wrap;gap:8px}.pgcolors label{display:block;cursor:pointer}.pgcolors input{position:absolute;opacity:0}.pgcolors i{display:block;width:40px;height:40px;border-radius:50%;background:var(--cc);border:3px solid var(--panel);box-shadow:0 0 0 1px var(--line2)}.pgcolors input:checked+i{box-shadow:0 0 0 3px var(--ink)}.pgcolors input:focus-visible+i{outline:3px solid var(--brand);outline-offset:3px}
@media(max-width:900px){.pgwrap{grid-template-columns:minmax(0,1fr)}.pgside{position:static}}`; document.head.appendChild(style);
const ui = STEM.ui, { E } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico;
const COLORS = ['#2546d2', '#0f766e', '#7c3aed', '#be123c', '#b45309', '#15803d'], MEDAL = ['🥇', '🥈', '🥉'];
const IDEAS = [
  { n: 'Science quiz night', t: 'quiz', c: '#2546d2', s: 'One evening, twenty questions, every grade.', sub: 'Science', p: ['Science set', 'Books', 'Notebooks'] },
  { n: 'Maths sprint', t: 'quiz', c: '#7c3aed', s: 'Quick questions against the clock.', sub: 'Mathematics', p: ['Calculator', 'Geometry set', 'Notebooks'] },
  { n: 'Pendulum challenge', t: 'lab', c: '#0f766e', s: 'Who gets closest to the target time?', sub: 'Physics', p: ['Medal and certificate', 'Medal', 'Medal'] },
  { n: 'Invention fair', t: 'hackathon', c: '#b45309', s: 'Teams build something useful from simple things.', sub: 'Engineering', p: ['Tool box', 'Materials for the next idea', 'Books'] },
  { n: 'Clean water project', t: 'hackathon', c: '#15803d', s: 'Teams solve a real problem in their town.', sub: 'Biology', p: ['Trophy', 'Medals', 'Medals'] },
  { n: 'Schools cup', t: 'cup', c: '#be123c', s: 'A quiz, a lab and a final, for many schools.', sub: 'Science', p: ['The cup', 'Silver medals', 'Bronze medals'] }];
const start = (el, u, pub) => {
  const sc = STEM.state.mySchool, tpl = STEM.COMPETE_TEMPLATES, own = sc && /^#[0-9a-f]{6}$/i.test(sc.color || '') ? sc.color : null, colors = own ? [own, ...COLORS.filter(c => c !== own)] : COLORS;
  const day = new Date(Math.ceil((Date.now() + 7 * 864e5) / 36e5) * 36e5); let subject = '', summary = '';
  el.innerHTML = D.head('Start a competition', 'Pick an idea and make it yours. You get drafts first, and nobody sees them until you open the round.', '<a class="btn ghost sm" href="#my/challenges/organize/new">Start from a blank page</a>') + `
    <div class="pgideas" role="group" aria-label="Ideas">${IDEAS.map((x, i) => `<button type="button" data-i="${i}" aria-pressed="false" style="--cc:${x.c}"><b>${E(x.n)}</b><small>${E(x.s)}</small></button>`).join('')}</div>
    <div class="pgwrap"><form class="panel stackform cstart"><div class="pbody">
      <fieldset class="choice tpls"><legend>What kind of competition?</legend>${tpl.map((x, i) => `<label class="opt"><input type="radio" name="template" value="${E(x.id)}" ${i === 0 ? 'checked' : ''}><span class="tplc">${ico(x.icon)}<b>${E(x.name)}</b><small>${E(x.text)}</small><em>${x.rounds.map(E).join(' → ')}</em></span></label>`).join('')}</fieldset>
      <div class="grid2"><label>Title<input name="title" required minlength="3" maxlength="100" placeholder="e.g. Grade 10 science cup"></label>
        <label>First round starts<input name="starts_at" type="datetime-local" value="${new Date(day - day.getTimezoneOffset() * 6e4).toISOString().slice(0, 16)}"></label>
        <label>Who can take part<select name="visibility">${pub ? '<option value="public">Everyone with an account</option>' : ''}${sc ? `<option value="school" ${pub ? '' : 'selected'}>Only ${E(sc.name)}</option>` : ''}</select></label></div>
      <div class="grid2 tsize" hidden><label>Smallest team<input name="team_min" type="number" min="1" max="10" value="3"></label><label>Largest team<input name="team_max" type="number" min="1" max="10" value="5"></label></div>
      <fieldset class="choice"><legend>Colour</legend><div class="pgcolors">${colors.map((c, i) => `<label style="--cc:${c}"><input type="radio" name="color" value="${c}" ${i ? '' : 'checked'} aria-label="Colour ${i + 1}"><i></i></label>`).join('')}</div></fieldset>
      <fieldset class="choice"><legend>Prizes <small class="muted">(you can change them later)</small></legend><div class="grid2">${[1, 2, 3].map(n => `<label><span>${MEDAL[n - 1]} <span>${['First', 'Second', 'Third'][n - 1]}</span></span><input name="p${n}" maxlength="120"></label>`).join('')}</div></fieldset>
      <label class="pgmoney" ${pub ? '' : 'hidden'}>Look for sponsors: how much do you need, in birr? <small class="muted">(empty: no sponsors)</small><input name="goal" type="number" min="100" max="10000000" step="1" inputmode="numeric" placeholder="e.g. 20000"></label>
      <div class="row"><button class="btn y">Make the draft</button></div><p class="formmsg" aria-live="polite"></p></div></form>
    <aside class="pgside"><h3>How it will look</h3><div class="pgposter" data-noi18n></div><p class="note">Next: add the questions or the lab target, then open the round and share it.</p></aside></div>`;
  const f = el.querySelector('.cstart'), msg = f.querySelector('.formmsg'), poster = el.querySelector('.pgposter'), v = n => f.elements[n].value.trim(), T = s => STEM.i18n && STEM.i18n.t ? STEM.i18n.t(s) : s;
  const draw = () => { const k = tpl.find(x => x.id === v('template')) || tpl[0], p = [1, 2, 3].map(n => v('p' + n)); poster.style.setProperty('--cc', v('color'));
    f.querySelector('.tsize').hidden = !['hackathon', 'cup'].includes(k.id); f.querySelector('.pgmoney').hidden = v('visibility') !== 'public';
    poster.innerHTML = `<small>${E(sc ? sc.name : 'Supademy')} · ${E(T(k.name))}</small><h4>${E(v('title') || T('Your competition'))}</h4>${summary ? `<p>${E(summary)}</p>` : ''}<p>${ico('calendar')} ${E(v('starts_at') ? ui.fmtDate(new Date(v('starts_at')).toISOString()) : '')}</p>${p.some(Boolean) ? `<ol>${p.map((x, i) => x ? `<li>${MEDAL[i]} <span>${E(x)}</span></li>` : '').join('')}</ol>` : ''}<small>${E(STEM.siteHost || location.host)}</small>`; };
  el.querySelectorAll('.pgideas button').forEach(b => b.onclick = () => { const x = IDEAS[b.dataset.i]; el.querySelectorAll('.pgideas button').forEach(y => y.setAttribute('aria-pressed', String(y === b)));
    f.elements.title.value = x.n; subject = x.sub; summary = T(x.s); f.querySelector(`[name=template][value=${x.t}]`).checked = true; const col = f.querySelector(`[name=color][value="${x.c}"]`); if (col) col.checked = true; x.p.forEach((q, i) => { f.elements['p' + (i + 1)].value = T(q); }); draw(); });
  f.addEventListener('input', draw); f.addEventListener('change', draw); draw();
  f.onsubmit = async e => { e.preventDefault(); const b = f.querySelector('.btn.y'), vis = v('visibility'), team = !f.querySelector('.tsize').hidden, s = store(); b.disabled = true; msg.textContent = 'Making it…';
    try { if (s.arenaReady) await s.arenaReady();
      const id = await s.competitionFromTemplate({ template: v('template'), title: v('title'), visibility: vis, school_id: sc ? sc.id : null, starts_at: new Date(v('starts_at')).toISOString(), team_min: team ? v('team_min') : null, team_max: team ? v('team_max') : null });
      // the drafts are made; the looks, the prizes and the sponsors come on top, and each can also be added later
      const rest = [async () => { for (const r of await s.competitionRounds(id)) { const c = await s.getCompetition(r.id); await s.saveCompetition({ ...c, color: v('color'), subject: subject || c.subject, summary: r.id === id && summary ? summary : c.summary }, null); } },
        async () => { const p = [1, 2, 3].map(n => ({ place: n, title: v('p' + n), details: '' })).filter(x => x.title); if (p.length) await s.savePrizes(id, p); },
        async () => { if (vis === 'public' && v('goal')) await s.setCompetitionFunding(id, { goal: v('goal'), share: 0, open: true, note: '' }); }];
      let miss = false; for (const go of rest) { try { await go(); } catch (er) { miss = true; console.warn('playground', er); } }
      ui.toast(miss ? 'The draft is ready. Check the colour, prizes and money in it.' : 'The draft is ready'); location.hash = 'my/challenges/organize/' + id; }
    catch (er) { b.disabled = false; msg.textContent = /competition_from_template|schema cache|PGRST202/i.test(String(er.message)) ? 'This needs the latest database update (the Arena migration). Ask the site admin.' : ui.err(er); } };
};
STEM.playground = start;
})();
