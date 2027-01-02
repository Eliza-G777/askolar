/* The project cup and "Build for Supademy": a work is pictures, words, a link and, if the maker wishes, one small web page.
   It is private until its maker shows it; a child's work is shown only with a parent's yes. Code of participants never runs in our pages:
   it runs only when somebody presses Run, in a closed frame that has no address of ours and cannot reach the network.
   Loaded by name (arena.js). Words: lang/arena-words.js.
     STEM.arenaWorks.form(el, compId|null)   STEM.arenaWorks.view(el, id)   STEM.arenaWorks.gallery(el, compId)   STEM.arenaWorks.build(el) */
(() => {
const ui = STEM.ui, { E } = ui, D = STEM.ds, ico = STEM.ico, safe = D.safe, store = () => STEM.arenaCodeStore(), me = () => STEM.state.user;
const css = document.createElement('style');
css.textContent = `
.aw h1{margin:0 0 6px;font-size:clamp(1.7rem,4vw,2.4rem);line-height:1.1}.aw .awlead{max-width:62ch;color:var(--mut);line-height:1.55}
.aw form{display:grid;gap:14px;max-width:680px;margin-top:18px}.aw label{display:grid;gap:6px}.aw input:not([type=checkbox]),.aw textarea,.aw select{width:100%;font:inherit;font-size:16px;border:1px solid var(--field);border-radius:10px;background:var(--panel);color:var(--ink);padding:10px 12px}
.aw textarea.awcode{font-family:ui-monospace,Menlo,Consolas,monospace;font-size:15px}.aw .awok{display:flex;gap:10px;align-items:flex-start}.aw .awok input{margin-top:5px;width:20px;height:20px}
.aw .row{display:flex;flex-wrap:wrap;gap:8px 12px;align-items:center}
.awgrid{list-style:none;margin:18px 0 0;padding:0;display:grid;gap:16px;grid-template-columns:repeat(auto-fill,minmax(min(100%,250px),1fr))}.awgrid li{border:1px solid var(--line);border-radius:14px;background:var(--panel);overflow:hidden;display:flex;flex-direction:column}
.awgrid a.awc{color:inherit;text-decoration:none;display:block}.awgrid .awimg{aspect-ratio:16/10;background:var(--soft);display:grid;place-items:center;color:var(--mut)}.awgrid img{width:100%;height:100%;object-fit:cover;display:block}
.awgrid .awt{padding:12px 14px}.awgrid b{display:block}.awgrid small{color:var(--mut)}.awgrid .awlike{margin:0 14px 12px;align-self:flex-start}
.awpics{display:grid;gap:12px;grid-template-columns:repeat(auto-fill,minmax(min(100%,260px),1fr));margin:16px 0}.awpics img{width:100%;border-radius:12px;border:1px solid var(--line2)}
.awframe{width:100%;height:420px;border:1px solid var(--line);border-radius:12px;background:#fff;margin-top:10px}
.awjudge{border-top:1px solid var(--line2);padding:16px 0;display:grid;gap:8px}.awjudge:first-child{border-top:0}.awjudge p{margin:0;max-width:70ch}
.aw .awtag{display:inline-block;padding:2px 10px;border-radius:99px;background:var(--soft);color:var(--mut);font-size:var(--small)}
`;
document.head.appendChild(css);
const CONSENT = 'This work stays mine. Supademy may publish it and improve it, and show my first name.';
const KINDS = [['lab', 'A new lab'], ['puzzle', 'A puzzle or code problem'], ['translation', 'A translation'], ['lesson_lab', 'A lesson with a lab'], ['fault', 'A serious fault I found']];
const pics = a => (a || []).filter(x => /^https:\/\//.test(x));
const card = (w, like) => `<li><a class="awc" href="#work/${E(w.id)}"><div class="awimg">${pics(w.pictures)[0] ? `<img src="${E(pics(w.pictures)[0])}" alt="" loading="lazy" referrerpolicy="no-referrer">` : ico('image')}</div><div class="awt"><b data-noi18n>${E(w.title)}</b><small>Made by <span data-noi18n>${E(w.made_by)}</span>${w.state === 'winner' ? ' · Winner' : ''}</small></div></a>${like ? `<button type="button" class="btn ghost sm awlike" data-id="${E(w.id)}" aria-pressed="${!!w.liked}">${w.liked ? 'You like it' : 'I like it'} · ${+w.likes}</button>` : ''}</li>`;
const hookLikes = (el, s) => el.querySelectorAll('.awlike').forEach(b => b.onclick = async () => { if (!me()) { STEM.at.hash = 'login'; return; } const on = b.getAttribute('aria-pressed') !== 'true'; b.disabled = true;
  try { const n = await s.likeWork(b.dataset.id, on); b.setAttribute('aria-pressed', String(on)); b.textContent = (on ? 'You like it' : 'I like it') + ' · ' + n; } catch (e) { ui.toast(ui.err(e), 'bad'); } b.disabled = false; });
// the page of a work that somebody else made runs only when pressed, in a frame with no address of ours and no network
const frame = (host, code) => { host.innerHTML = ''; const f = document.createElement('iframe'); f.className = 'awframe'; f.title = 'The page this work made'; f.setAttribute('sandbox', 'allow-scripts'); f.setAttribute('referrerpolicy', 'no-referrer');
  const safe = String(code).replace(/<\/?(?:meta)[^>]*http-equiv[^>]*>/gi, ''); f.srcdoc = `<!doctype html><meta http-equiv="Content-Security-Policy" content="default-src 'none'; img-src data: https:; style-src 'unsafe-inline'; script-src 'unsafe-inline'; font-src data:">` + safe; host.append(f); };

const form = async (el, comp) => {
  const s = store(), back = comp ? `#competition/${E(comp)}` : '#build';
  if (!me()) { el.innerHTML = ui.band('Log in first', 'Log in or create a free account to share your work.') + `<div class="band"><div class="wrap"><a class="btn y" href="#login">Log in</a></div></div>`; return; }
  let c = null; if (comp) { c = await safe(() => s.getCompetition(comp), null); if (!c || c.kind !== 'project') { el.innerHTML = ui.band('Not found', 'This is not a project competition.'); return; } }
  const w = await safe(() => s.myWork(comp), null) || {}, done = w.state === 'winner';
  el.innerHTML = `<div class="band"><div class="wrap aw"><a class="acback" href="${back}">${ico('arrow')} <span>${E(c ? c.title : 'Build for Supademy')}</span></a><h1>Your work</h1><p class="awlead">Pictures, a few sentences, and a link. You may add one small web page. Nothing is shown to anybody until you choose.</p>
    <form novalidate><label>Title<input name="title" maxlength="100" value="${E(w.title || '')}" required></label>
      <label>What you made, and how<textarea name="story" rows="6" maxlength="3000" required>${E(w.story || '')}</textarea></label>
      <label>Pictures <small class="muted">One link on each line. Each starts with https://. Up to 6.</small><textarea name="pictures" rows="3" spellcheck="false">${E((w.pictures || []).join('\n'))}</textarea></label>
      <label>A link to more <small class="muted">(video, files, code) starts with https://</small><input name="link" type="url" value="${E(w.link || '')}" placeholder="https://"></label>
      <details${w.code ? ' open' : ''}><summary>A small web page <small class="muted">(optional)</small></summary><label>HTML, CSS and JavaScript in one file<textarea class="awcode" name="code" rows="8" spellcheck="false" maxlength="100000">${E(w.code || '')}</textarea></label><p class="note">It runs only when somebody presses Run, in a closed frame. It cannot reach the internet or anything of Supademy, and the judges read it first.</p></details>
      <label class="awok"><input type="checkbox" name="consent"${w.consent_at ? ' checked' : ''}><span>${CONSENT}</span></label>
      <div class="row"><button type="button" class="btn ghost awsave"${done ? ' disabled' : ''}>Save, not sent yet</button><button type="button" class="btn y awsend"${done ? ' disabled' : ''}>${w.state === 'sent' ? 'Send again' : 'Send'}</button>${w.id ? `<a href="#work/${E(w.id)}">See the page of my work</a>` : ''}</div><p class="formmsg" aria-live="polite"></p></form></div></div>`;
  const f = el.querySelector('form'), m = f.querySelector('.formmsg');
  const go = async send => { m.textContent = send ? 'Sending…' : 'Saving…'; try { const r = await s.saveWork(comp, { title: f.title.value, story: f.story.value, pictures: f.pictures.value.split('\n'), link: f.link.value, code: f.code.value, consent: f.consent.checked }, send);
      ui.toast(send ? 'Sent. Well done!' : 'Saved'); STEM.at.hash = 'work/' + r.id; } catch (e) { m.textContent = ui.err(e); } };
  f.querySelector('.awsave').onclick = () => go(false); f.querySelector('.awsend').onclick = () => go(true);
  if (STEM.i18n.lang !== 'en') STEM.i18n.refresh();
};

const view = async (el, id) => {
  const s = store(); let w; try { w = await s.getWork(id); } catch (e) { el.innerHTML = ui.band('Not found', 'This work is not shown, or it was not found.') + '<div class="band"><div class="wrap"><a class="btn" href="#build">Build for Supademy</a></div></div>'; return; }
  const P = pics(w.pictures), back = w.competition_id ? `#competition/${E(w.competition_id)}` : '#build';
  el.innerHTML = `<div class="band"><div class="wrap aw"><a class="acback" href="${back}">${ico('arrow')} <span>${w.competition_id ? 'The competition' : 'Build for Supademy'}</span></a><h1 data-noi18n>${E(w.title)}</h1>
    <p class="awlead">Made by <b data-noi18n>${E(w.made_by)}</b>${w.state === 'winner' ? ' <span class="awtag">Winner</span>' : ''}${w.gives ? ` <span class="awtag">${+w.gives} ${+w.gives === 1 ? 'gift' : 'gifts'} to Supademy</span>` : ''}</p>
    ${P.length ? `<div class="awpics">${P.map(x => `<img src="${E(x)}" alt="" loading="lazy" referrerpolicy="no-referrer">`).join('')}</div>` : ''}
    <p style="white-space:pre-wrap;max-width:70ch;line-height:1.6" data-noi18n>${E(w.story)}</p>
    <div class="row">${w.link ? `<a class="btn ghost" href="${E(w.link)}" target="_blank" rel="noopener noreferrer nofollow">${ico('link')} Open the link</a>` : ''}${w.has_code ? '<button type="button" class="btn ghost awrun">Run the page</button>' : ''}${w.state === 'winner' || !w.shown ? '' : `<button type="button" class="btn ghost awlike" data-id="${E(w.id)}" aria-pressed="${!!w.liked}">${w.liked ? 'You like it' : 'I like it'} · ${+w.likes}</button>`}</div><div class="awrunbox"></div>
    ${w.mine ? `<section style="margin-top:28px"><h2>It is yours</h2><p>${w.state === 'draft' ? 'Not sent yet. <a href="' + (w.competition_id ? '#competition/' + E(w.competition_id) + '/work' : '#build/work') + '">Go on writing</a>.' : w.shown ? 'Everybody can see it.' : 'Only you and the judges can see it.'}</p>
      ${w.state === 'draft' ? '' : `<div class="row"><button type="button" class="btn y awshow" data-on="${!w.shown}">${w.shown ? 'Stop showing it' : 'Show it to everybody'}</button><a href="${w.competition_id ? '#competition/' + E(w.competition_id) + '/work' : '#build/work'}">Change it</a></div>${w.shown || !w.consent ? '' : ''}<p class="note awmsg" aria-live="polite">${!w.shown && !w.parent_ok ? 'If you are a child, a parent must say yes first.' : ''}</p>`}</section>` : ''}
    ${w.judge && w.competition_id ? `<p><a href="#competition/${E(w.competition_id)}/works">All the works of this competition</a></p>` : ''}</div></div>`;
  hookLikes(el, s);
  const rb = el.querySelector('.awrun'); if (rb) rb.onclick = async () => { rb.disabled = true; try { frame(el.querySelector('.awrunbox'), await s.getWorkCode(id)); } catch (e) { ui.toast(ui.err(e), 'bad'); } rb.disabled = false; };
  const sh = el.querySelector('.awshow'); if (sh) sh.onclick = async () => { try { await s.showWork(id, sh.dataset.on === 'true'); STEM.route({ keepScroll: true }); } catch (e) { el.querySelector('.awmsg').textContent = ui.err(e); } };
  if (STEM.i18n.lang !== 'en') STEM.i18n.refresh();
};

const gallery = async (el, comp) => {
  const s = store(), c = await safe(() => s.getCompetition(comp), null); if (!c || c.kind !== 'project') { el.innerHTML = ui.band('Not found', 'This is not a project competition.'); return; }
  const x0 = await safe(() => s.competitionExtra(comp), null), list = await safe(() => s.roundWorks(comp), []), queue = c.organizer || (x0 && x0.judge) ? await safe(() => s.workQueue(comp), []) : null;
  el.innerHTML = `<div class="band"><div class="wrap aw"><a class="acback" href="#competition/${E(comp)}">${ico('arrow')} <span>${E(c.title)}</span></a><h1>Works</h1>
    ${queue ? `<section><h2>For the judges</h2><p class="awlead">Read each work, run its page if it has one, and say if it is fine. A work can win only when two other people have checked and tested it.</p><div class="awjq">${queue.length ? queue.map(x => `<div class="awjudge" data-id="${E(x.id)}"><b data-noi18n>${E(x.ref)} · ${E(x.title)}</b><p data-noi18n>${E(x.story)}</p>
      <p>${x.consent ? '' : 'Its maker has not ticked the sentence. '}Checked and tested by ${+x.ok_checks} of 2 people.${x.state === 'winner' ? ' Published.' : ''}</p><div class="row">${x.link ? `<a href="${E(x.link)}" target="_blank" rel="noopener noreferrer nofollow">Open the link</a>` : ''}${x.has_code ? '<button type="button" class="btn ghost sm awrun">Run the page</button>' : ''}
      ${x.mine ? '<span class="note">Your own work: others check it.</span>' : `<button type="button" class="btn ghost sm awchk" data-ok="1">Fine and tested</button><button type="button" class="btn ghost sm awchk" data-ok="0">There is a problem</button>`}
      ${c.organizer && x.state !== 'winner' ? `<button type="button" class="btn y sm awpub">Publish as a winner</button>` : ''}${c.organizer && x.state === 'winner' ? '<button type="button" class="btn ghost sm awdown">Take it down</button>' : ''}</div><div class="awrunbox"></div><p class="note awmsg" aria-live="polite"></p></div>`).join('') : '<p class="note">Nothing has been sent yet.</p>'}</div></section>` : ''}
    <section><h2>${queue ? 'Shown to everybody' : 'What people made'}</h2>${list.length ? `<ul class="awgrid">${list.map(w => card(w, true)).join('')}</ul>` : '<p class="note">Nothing is shown yet. The first work here could be yours.</p>'}</section></div></div>`;
  hookLikes(el, s);
  el.querySelectorAll('.awjudge').forEach(r => { const id = r.dataset.id, msg = r.querySelector('.awmsg'), run = async (fn, ok) => { try { await fn(); msg.textContent = ok; } catch (e) { msg.textContent = ui.err(e); } };
    const rb = r.querySelector('.awrun'); if (rb) rb.onclick = async () => { try { frame(r.querySelector('.awrunbox'), await s.workQueueCode(id)); } catch (e) { msg.textContent = ui.err(e); } };
    r.querySelectorAll('.awchk').forEach(b => b.onclick = async () => { const ok = b.dataset.ok === '1', note = ok ? '' : (prompt('What is the problem?') || ''); if (!ok && note.trim().length < 3) return; await run(() => s.checkWork(id, ok, ok && !!(rb ? r.querySelector('iframe') : true), note), 'Saved.'); });
    const pb = r.querySelector('.awpub'); if (pb) pb.onclick = () => run(async () => { await s.publishWork(id); STEM.route({ keepScroll: true }); }, '');
    const db = r.querySelector('.awdown'); if (db) db.onclick = () => run(async () => { await s.unpublishWork(id); STEM.route({ keepScroll: true }); }, ''); });
  if (STEM.i18n.lang !== 'en') STEM.i18n.refresh();
};

const build = async (el) => {
  const s = store(), u = me(), [list, mine, gives, kids, review] = await Promise.all([safe(() => s.roundWorks(null), []), u ? safe(() => s.myWork(null), null) : null, u ? safe(() => s.myGives(), []) : [], u ? safe(() => s.childrenWorks(), []) : [], u && u.role === 'admin' ? safe(() => s.givesToReview(), []) : []]);
  el.innerHTML = `<div class="band"><div class="wrap aw"><h1>Build for Supademy</h1><p class="awlead">Make something that helps other learners: a lab, a puzzle, a translation, a lesson with a lab. Show it here. Work that is checked by two people and tested may be published for everybody, with your name on it.</p>
    <div class="row" style="margin-top:14px"><a class="btn y" href="#build/work">${mine ? 'Go on with my work' : 'Share my work'}</a></div>
    <section style="margin-top:34px"><h2>Give back</h2><p class="awlead">Tell us what you gave to Supademy. The team reads it, and what they accept shows next to your work.</p>${u ? `<form class="awgive"><label>What did you give?<select name="kind">${KINDS.map(([k, n]) => `<option value="${k}">${n}</option>`).join('')}</select></label><label>A link, if there is one<input name="ref" type="url" placeholder="https://"></label><label>Say in a sentence what you did<textarea name="note" rows="2" maxlength="500" required></textarea></label><div class="row"><button class="btn y">Send</button></div><p class="formmsg" aria-live="polite"></p></form>` : '<p><a href="#login">Log in</a> to tell us what you gave.</p>'}
      ${gives.length ? `<ul class="plain">${gives.slice(0, 8).map(g => `<li><span data-noi18n>${E((KINDS.find(k => k[0] === g.kind) || [0, g.kind])[1])}</span> · ${g.status === 'accepted' ? 'accepted' : g.status === 'declined' ? 'not accepted' : 'waiting'}</li>`).join('')}</ul>` : ''}</section>
    ${kids.length ? `<section style="margin-top:34px"><h2>Your children's works</h2><p class="awlead">A child's work is shown to everybody only when you say yes.</p><ul class="awgrid">${kids.map(k => `<li><a class="awc" href="#work/${E(k.id)}"><div class="awt"><b data-noi18n>${E(k.title)}</b><small>${k.shown ? 'Shown' : 'Not shown'}</small></div></a><button type="button" class="btn ${k.parent_ok ? 'ghost' : 'y'} sm awlike awyes" data-id="${E(k.id)}" data-ok="${!k.parent_ok}">${k.parent_ok ? 'Take my yes back' : 'Yes, it may be shown'}</button></li>`).join('')}</ul></section>` : ''}
    ${review.length ? `<section style="margin-top:34px"><h2>Gifts to read</h2><ul class="plain">${review.map(g => `<li data-id="${E(g.id)}"><span data-noi18n>${E(g.who)}: ${E(g.note)} ${g.ref ? E(g.ref) : ''}</span> <button type="button" class="btn ghost sm awrev" data-ok="1">Accept</button> <button type="button" class="btn ghost sm awrev" data-ok="0">Not now</button></li>`).join('')}</ul></section>` : ''}
    <section style="margin-top:34px"><h2>What people made</h2>${list.length ? `<ul class="awgrid">${list.map(w => card(w, true)).join('')}</ul>` : '<p class="note">Nothing is shown yet. The first work here could be yours.</p>'}</section></div></div>`;
  hookLikes(el, s);
  const g = el.querySelector('.awgive'); if (g) g.onsubmit = async e => { e.preventDefault(); const m = g.querySelector('.formmsg'); m.textContent = 'Sending…'; try { await s.giveBack(g.kind.value, g.ref.value, g.note.value); ui.toast('Thank you'); STEM.route({ keepScroll: true }); } catch (er) { m.textContent = ui.err(er); } };
  el.querySelectorAll('.awyes').forEach(b => { b.classList.remove('awlike'); b.onclick = async () => { try { await s.parentOkWork(b.dataset.id, b.dataset.ok === 'true'); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } }; });
  el.querySelectorAll('.awrev').forEach(b => b.onclick = async () => { try { await s.reviewGive(b.closest('li').dataset.id, b.dataset.ok === '1'); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } });
  if (STEM.i18n.lang !== 'en') STEM.i18n.refresh();
};
STEM.arenaWorks = { form, view, gallery, build, frame, CONSENT };
})();
