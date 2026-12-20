/* Live classroom (phase 15, v3.1): teach a lecture live in a video room, and join it.
   STEM.classroom.mount(box, { lid }) draws the panel on a lecture page; STEM.classroom.strip(el) puts "Class is live" first on a home page.
   The video room is Jitsi (open source). The database gives the room name only while a class is live and only to people who may
   be in it (supabase/migrations/*_askolar_classroom.sql). Askolar does not record or store the video. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico, safe = D.safe;

// what the video page is told when it opens: a muted student, no recording, the name the database chose
const addr = (r, host) => {
  const h = { 'userInfo.displayName': JSON.stringify(r.name || ''), 'config.disableDeepLinking': true, 'config.fileRecordingsEnabled': false, 'config.liveStreamingEnabled': false,
    'config.startWithAudioMuted': !host, 'config.startWithVideoMuted': false, 'config.prejoinConfig.enabled': true, 'config.defaultLanguage': JSON.stringify(({ am: 'am', om: 'en' })[STEM.i18n && STEM.i18n.lang] || 'en') };
  return r.url + '#' + Object.entries(h).map(([k, v]) => k + '=' + encodeURIComponent(v)).join('&');
};

const panel = async (box, lid, joined = null) => {
  if (!box || !store().classroomState) return;
  const st = await safe(() => store().classroomState(lid), null);
  if (!st) { box.innerHTML = ''; return; }
  const host = st.role === 'host', obs = st.role === 'observer', live = st.live, d = store().mode === 'demo';
  box.innerHTML = `<section class="lhcard clsroom" aria-label="Live class"><div class="row between"><h3>${ico('video')} Live class ${live ? D.chip('Live now', 'green') : ''}</h3>
      ${live && +st.here ? `<small class="muted">${+st.here} in the room</small>` : ''}</div>
    <p class="muted clsmsg" aria-live="polite"></p>
    ${host ? (live ? '<p>The class is live. Students with a place can join.</p>' : '<p>Teach this lecture live. Students with a place are told when you start.</p>')
      : live ? `<p>${obs ? 'Your child\'s class is live. You can watch.' : 'The class is live. Join now.'}</p>` : `<p>${obs ? 'You can watch your child\'s class when it is live.' : 'This lecture is not live yet. You will get a message when the teacher starts.'}</p>`}
    <div class="row">${host ? (live ? '<button class="btn y clsjoin">Open the class</button><button class="btn ghost clsend">End the class</button>' : '<button class="btn y clsstart">Start the live class</button>')
      : live ? `<button class="btn y clsjoin">${obs ? 'Watch the class' : 'Join the class'}</button>` : '<button class="btn ghost clsrefresh">Check again</button>'}</div>
    <div class="clsframe"></div>
    <p class="note">${ico('shield')} ${host ? 'The video is not recorded or kept by Askolar. A linked parent of a student can watch the class.' : obs ? 'You see and hear the class. Your name is shown with an initial.' : 'Your name is shown with an initial. The video is not recorded or kept by Askolar.'}</p>${d ? '<p class="note">This is the demo: nobody else from the demo is in the room.</p>' : ''}
    ${host ? '<details class="clspeople"><summary>Who came</summary><div></div></details>' : ''}</section>`;
  const msg = box.querySelector('.clsmsg'), b = s => box.querySelector(s), say = t => { msg.textContent = t; };
  const draw = r => { const f = b('.clsframe'); f.innerHTML = `<iframe title="Live class" src="${E(addr(r, host))}" allow="camera; microphone; display-capture; autoplay; fullscreen" referrerpolicy="no-referrer"></iframe>
      <p class="row tight"><a class="btn ghost sm" target="_blank" rel="noopener noreferrer" href="${E(addr(r, host))}">Open in a new window</a></p>`; f.scrollIntoView({ block: 'nearest', behavior: 'smooth' }); };
  const open = async fn => { try { say('Opening the class…'); const r = await fn(); say(''); draw(r); } catch (e) { say(ui.err(e)); } };
  if (b('.clsstart')) b('.clsstart').onclick = async () => { try { say('Starting…'); const r = await store().startClassroom(lid); await panel(box, lid, r); } catch (e) { say(ui.err(e)); } };
  if (b('.clsjoin')) b('.clsjoin').onclick = () => open(() => host ? store().startClassroom(lid) : store().joinClassroom(lid));
  if (b('.clsend')) b('.clsend').onclick = async () => { if (await ui.confirm('End the class for everyone?', 'End the class', true)) { try { await store().endClassroom(lid); ui.toast('The class has ended'); panel(box, lid); } catch (e) { say(ui.err(e)); } } };
  if (b('.clsrefresh')) b('.clsrefresh').onclick = () => panel(box, lid);
  const pe = b('.clspeople'); if (pe) pe.ontoggle = async () => { if (!pe.open) return; const l = await safe(() => store().classroomPeople(lid), []) || [];
    pe.querySelector('div').innerHTML = l.length ? `<ul class="clslist">${l.map(p => `<li><b>${E(p.name)}</b> <small class="muted">${E(({ host: 'Teacher', student: 'Student', observer: 'Parent' })[p.role])} · ${E(D.ago(p.joined_at))}</small></li>`).join('')}</ul>` : '<p class="muted">Nobody yet.</p>'; };
  if (joined) draw(joined);
  // a student waiting for the class sees it start without reloading
  if (!live && !host) { const t = setInterval(async () => { if (!document.body.contains(box)) { clearInterval(t); return; }
    const s = await safe(() => store().classroomState(lid), null); if (s && s.live) { clearInterval(t); await panel(box, lid); ui.toast('The class is live'); } }, 20000); }
};

// "Class is live" at the top of a home page, for each class I could join now
const strip = async el => {
  if (!el || !store().myLiveClasses) return;
  const list = await safe(() => store().myLiveClasses(), []); if (!list.length) return;
  const box = document.createElement('section'); box.className = 'nexta clslive'; box.setAttribute('role', 'status');
  box.innerHTML = list.slice(0, 2).map(c => `<div><small>${D.chip('Live now', 'green')}</small><b>${E(c.title)}</b><span>${E(c.course)}</span></div><a class="btn y" href="#lesson-${E(c.course_id)}-${E(c.lesson_id)}">${c.role === 'host' ? 'Open the class' : c.role === 'observer' ? 'Watch' : 'Join the class'} ${ico('arrow')}</a>`).join('');
  el.prepend(box);
};
STEM.classroom = { mount: (box, o) => panel(box, o.lid), strip };
})();
