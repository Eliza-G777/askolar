/* Fair play: the five-minute talk before a prize place. Judges and organizers plan and write down talks; people of an entry read
   their own and may object, politely. Loaded by name (compete-page.js, arena-edit.js). */
(() => {
const ui = STEM.ui, { E } = ui, D = STEM.ds, safe = D.safe, store = () => STEM.arenaCodeStore(), me = () => STEM.state.user;
const css = document.createElement('style');
css.textContent = `.atk{display:grid;gap:10px}.atk ul{list-style:none;margin:0;padding:0;display:grid;gap:10px}.atk li{border:1px solid var(--line2);border-radius:12px;padding:12px;display:grid;gap:8px;background:var(--panel)}
.atk .row{display:flex;flex-wrap:wrap;gap:8px;align-items:end}.atk label{display:grid;gap:4px;font-size:var(--text)}.atk input,.atk select,.atk textarea{font:inherit;border:1px solid var(--field);border-radius:10px;background:var(--panel);color:var(--ink);padding:9px 11px;min-height:44px}
.atk .tag{font-size:.85rem;border:1px solid var(--line2);border-radius:999px;padding:2px 10px;width:max-content}.atk .note{font-size:.9rem;margin:0}`;
document.head.appendChild(css);
const QUESTIONS = ['What did you make, in your own words?', 'What was the hardest part, and what did you do about it?', 'What would you change if you had one more day?'];
const STATE = { planned: 'Planned', done: 'Written down', objected: 'Objected' };
const when = a => a ? new Date(a).toLocaleString([], { dateStyle: 'medium', timeStyle: 'short' }) : 'Not planned yet';

// a line for the people of the entry, and the talks they may read
async function mineView(host, c, s) {
  const list = await safe(() => s.roundTalks(c.id), []);
  const box = document.createElement('section'); box.className = 'atk cact'; box.setAttribute('aria-label', 'Talk before a prize place');
  const draw = L => {
    box.innerHTML = `<h2>A short talk before a prize place</h2><p class="note">Prize places in this round need a five-minute talk about your work. Two judges ask three questions. A child has a parent or teacher in the room. If you do not agree with how it went, you can say so, and the organizers look again.</p>`
      + (L.length ? `<ul>${L.map(t => `<li data-id="${E(t.id)}"><b>${E(t.who)}</b><span class="tag">${STATE[t.status] || ''}${t.status === 'done' ? ' · ' + (t.result === 'pass' ? 'Went well' : 'Hold it again') : ''}</span><span class="note">${E(when(t.scheduled_at))} · ${E(t.judge_a)} and ${E(t.judge_b)}</span>${t.notes ? `<p class="note">${E(t.notes)}</p>` : ''}${t.status === 'done' ? '<form class="atko"><label>If you do not agree, say why<textarea rows="2" maxlength="1000"></textarea></label><div class="row"><button class="btn ghost sm">Say that I do not agree</button></div><p class="formmsg" aria-live="polite"></p></form>' : ''}${t.status === 'objected' ? `<p class="note">Your words: ${E(t.objection.replace(/[.\s]+$/, ''))}. The organizers will look at it.</p>` : ''}</li>`).join('')}</ul>` : '<p class="note">No talk is planned for you yet. The judges will tell you when it is.</p>');
    box.querySelectorAll('.atko').forEach(f => f.onsubmit = async e => { e.preventDefault(); const m = f.querySelector('.formmsg'); try { await s.objectTalk(f.closest('li').dataset.id, f.querySelector('textarea').value); ui.toast('Sent'); draw(await s.roundTalks(c.id)); } catch (x) { m.textContent = ui.err(x); } });
  };
  draw(list); host.append(box);
}

// for judges and organizers: plan, write down, decide
async function judgeView(host, c, s, organizer) {
  const box = document.createElement('section'); box.className = 'atk cact'; box.setAttribute('aria-label', 'Talks');
  const draw = async () => {
    const [L, need, js] = await Promise.all([safe(() => s.roundTalks(c.id), []), safe(() => s.talksNeeded(c.id), []), safe(() => s.listJudges(c.id), [])]);
    const jopts = js.map(j => `<option value="${E(j.user_id)}">${E(j.full_name || j.username)}</option>`).join('');
    box.innerHTML = `<h2>Talks before prize places</h2><p class="note">Two different judges hold a five-minute talk with each person or team that may get a prize. Ask: ${QUESTIONS.map(E).join(' · ')} A child has a parent or teacher in the room: write who it was. Nobody judges their own talk.</p>
      ${need.length && organizer ? `<form class="atkplan"><div class="row"><label>Who<select class="u">${need.map(n => `<option value="${E(n.unit)}">${E(n.who || 'Entry')}</option>`).join('')}</select></label><label>When<input class="at" type="datetime-local"></label><label>First judge<select class="o1">${jopts}</select></label><label>Second judge<select class="o2">${jopts}</select></label><button class="btn y sm">Plan the talk</button></div><p class="formmsg" aria-live="polite"></p></form>` : ''}
      ${L.length ? `<ul>${L.map(t => `<li data-id="${E(t.id)}"><b>${E(t.who)}</b><span class="tag">${STATE[t.status] || ''}${t.status === 'done' ? ' · ' + (t.result === 'pass' ? 'Went well' : 'Hold it again') : ''}</span><span class="note">${E(when(t.scheduled_at))} · ${E(t.judge_a)} and ${E(t.judge_b)}</span>
        ${t.status === 'planned' && t.mine ? `<form class="atkrec"><div class="row"><label>${t.child ? 'Parent or teacher in the room' : 'Anyone else in the room (optional)'}<input class="ad" maxlength="120"></label><label>How did it go<select class="re"><option value="pass">Went well</option><option value="again">Hold it again</option></select></label></div><label>Notes<textarea class="no" rows="2" maxlength="1000"></textarea></label><div class="row"><button class="btn y sm">Write it down</button></div><p class="formmsg" aria-live="polite"></p></form>` : ''}
        ${t.status === 'done' ? `<span class="note">${t.adult ? E(t.adult) + ' was in the room. ' : ''}${E(t.notes || '')}</span>` : ''}
        ${t.status === 'objected' ? `<p class="note"><b>Objection:</b> ${E(t.objection)}</p>${organizer && !t.mine ? '<form class="atkres"><div class="row"><select class="re" aria-label="Decision"><option value="pass">It went well</option><option value="again">Hold it again</option></select><input class="no" maxlength="300" placeholder="A few words for them" aria-label="A few words for them"><button class="btn y sm">Decide</button></div><p class="formmsg" aria-live="polite"></p></form>' : ''}` : ''}</li>`).join('')}</ul>` : '<p class="note">No talks yet.</p>'}`;
    const go = (f, fn) => f && (f.onsubmit = async e => { e.preventDefault(); const m = f.querySelector('.formmsg'); try { await fn(); await draw(); } catch (x) { m.textContent = ui.err(x); } });
    const o2 = box.querySelector('.o2'); if (o2 && o2.options.length > 1) o2.selectedIndex = 1;
    go(box.querySelector('.atkplan'), () => { const f = box.querySelector('.atkplan'), at = f.querySelector('.at').value; return s.planTalk(c.id, f.querySelector('.u').value, at ? new Date(at).toISOString() : null, f.querySelector('.o1').value, f.querySelector('.o2').value); });
    box.querySelectorAll('.atkrec').forEach(f => go(f, () => s.recordTalk(f.closest('li').dataset.id, f.querySelector('.ad').value, f.querySelector('.re').value, f.querySelector('.no').value)));
    box.querySelectorAll('.atkres').forEach(f => go(f, () => s.resolveTalk(f.closest('li').dataset.id, f.querySelector('.re').value, f.querySelector('.no').value)));
  };
  host.append(box); await draw();
}

STEM.arenaTalks = {
  // the page of a round: shows what fits the person
  async show(host, c, { organizer, judge, entered }) {
    const s = store(); if (!s.talkRule || !me() || !(await safe(() => s.talkRule(c.id), false))) return;
    if (organizer || judge) await judgeView(host, c, s, organizer); else if (entered) await mineView(host, c, s);
  },
  // the organizer's setting
  async setting(host, c) {
    const s = store(), on = await safe(() => s.talkRule(c.id), null); if (on === null) return;
    const box = document.createElement('div'); box.innerHTML = D.panel('Talk before a prize place', `<label style="display:flex;gap:10px;align-items:center;min-height:44px"><input type="checkbox" class="atkon"${on ? ' checked' : ''}> Prize places need a five-minute talk with two judges</label><p class="note">A child has a parent or teacher in the room. The person can say they do not agree. A round with prizes cannot be a four-choice quiz.</p>`);
    host.append(box.firstElementChild || box); const cb = host.querySelector('.atkon');
    cb.onchange = async () => { try { await s.saveTalkRule(c.id, cb.checked); ui.toast('Saved'); } catch (e) { cb.checked = !cb.checked; ui.toast(ui.err(e), 'bad'); } };
  }
};
})();
