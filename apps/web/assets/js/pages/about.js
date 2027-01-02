/* About Supademy and its team: the #about page, the site footer, and the admin editor (Administration → About Supademy and team).
   Clubs (such as a school's STEM club) have their own pages in Community, like every other club.
   Also STEM.pickImage(): choose a photo, crop it square and make it small, so pages stay fast. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store;
const GROUPS = [['leader', 'Founders and leaders'], ['advisor', 'Advisors'], ['member', 'Contributors']];
const missionOf = a => (a && a.mission && !STEM.oldClubText(a.mission)) ? a.mission : STEM.DEFAULT_ABOUT.mission;
const initials = n => String(n || '?').trim().split(/\s+/).slice(0, 2).map(w => w[0] || '').join('').toUpperCase();
const photo = (m, cls = 'ph') => m.photo ? `<span class="${cls}" style="background-image:url('${E(m.photo)}')" role="img" aria-label="${E(m.name)}"></span>` : `<span class="${cls}" aria-hidden="true">${E(initials(m.name))}</span>`;
STEM.ui.initials = initials;

/* ---------- Pick an image: square, small (about 20–40 KB) ---------- */
STEM.pickImage = (size = 320, { square = true } = {}) => new Promise((resolve, reject) => {
  const inp = document.createElement('input'); inp.type = 'file'; inp.accept = 'image/*';
  inp.onchange = () => {
    const f = inp.files && inp.files[0]; if (!f) return resolve(null);
    if (f.size > 15 * 1024 * 1024) return reject(new Error('That picture is too big (over 15 MB).'));
    const url = URL.createObjectURL(f), img = new Image();
    img.onload = () => {
      const sw = img.naturalWidth, sh = img.naturalHeight, s = Math.min(sw, sh);
      const cw = square ? size : Math.min(size, sw), ch = square ? size : Math.round(cw * sh / sw);
      const cv = document.createElement('canvas'); cv.width = cw; cv.height = ch;
      const c = cv.getContext('2d'); c.fillStyle = '#fff'; c.fillRect(0, 0, cw, ch);
      if (square) c.drawImage(img, (sw - s) / 2, (sh - s) / 2, s, s, 0, 0, cw, ch); else c.drawImage(img, 0, 0, cw, ch);
      URL.revokeObjectURL(url);
      let out = cv.toDataURL('image/webp', 0.82); if (!out.startsWith('data:image/webp')) out = cv.toDataURL('image/jpeg', 0.82);
      resolve(out);
    };
    img.onerror = () => { URL.revokeObjectURL(url); reject(new Error('That file is not a picture we can read.')); };
    img.src = url;
  };
  inp.click();
});

/* ---------- Footer ---------- */
let cache = null;
const loadAbout = async (force) => {
  if (cache && !force) return cache;
  const [about, team] = await Promise.all([store().getAbout().catch(() => ({ ...STEM.DEFAULT_ABOUT })), store().listTeam().catch(() => [])]);
  return (cache = { about: STEM.aboutNow(about), team });
};
STEM.renderFooter = async (force) => {
  const subs = document.getElementById('fSubjects');
  if (subs) subs.innerHTML = STEM.state.subjects.filter(s => s.published !== false).map(s => `<li><a href="#${E(s.id)}">${E(s.name)}</a></li>`).join('');
  const y = document.getElementById('fYear'); if (y) y.textContent = new Date().getFullYear();
  let d; try { d = await loadAbout(force); } catch (e) { return; }
  const a = d.about, fa = document.getElementById('fAbout');
  if (fa) fa.textContent = missionOf(a).split(/(?<=\.)\s/)[0];
  const fc = document.getElementById('fContact');
  if (fc) fc.innerHTML = [a.place && `<li>${E(a.place)}</li>`,
    a.email && `<li><a href="mailto:${E(a.email)}">${E(a.email)}</a></li>`, a.phone && `<li><a href="tel:${E(a.phone.replace(/\s/g, ''))}">${E(a.phone)}</a></li>`].filter(Boolean).join('');
  const ft = document.getElementById('fTeam');
  if (ft) { const lead = d.team.filter(m => m.grp === 'leader' && m.published !== false).slice(0, 6);
    ft.innerHTML = lead.map(m => m.photo ? `<span title="${E(m.name)}" style="background-image:url('${E(m.photo)}')"></span>` : `<span title="${E(m.name)}">${E(initials(m.name))}</span>`).join('') + (lead.length ? `<a href="#about" style="margin-inline-start:16px;align-self:center;font-size:var(--text)">Meet the team →</a>` : ''); }
};

/* ---------- #about: About Supademy ---------- */
STEM.pages.push({
  name: 'about', match: r => r === 'about' ? {} : null,
  async render(el) {
    const nm = STEM.CONFIG.clubName || 'Supademy';
    el.innerHTML = ui.band('About ' + E(nm), 'One Space. Many Ways to Learn.', '#1d4ed8') + `<div class="band"><div class="wrap">${ui.loading}</div></div>`;
    const { about: a, team } = await loadAbout(true);
    const facts = [['Based in', a.place], ['Founded', a.founded], ['Email', a.email && `<a href="mailto:${E(a.email)}">${E(a.email)}</a>`], ['Phone', a.phone]].filter(x => x[1]);
    const pub = team.filter(m => m.published !== false);
    const group = ([g, title]) => { const list = pub.filter(m => m.grp === g); if (!list.length) return '';
      return `<section class="aboutgroup"><h3>${title} <span>${list.length}</span></h3><div class="teamgrid ${g === 'member' ? 'members' : ''}">${list.map(m => `<article class="person">${photo(m)}<b>${E(m.name)}</b>${m.title ? `<span class="t">${E(m.title)}</span>` : ''}${m.grade ? `<small>${E(m.grade)}</small>` : ''}${m.bio ? `<p>${E(m.bio)}</p>` : ''}</article>`).join('')}</div></section>`; };
    el.querySelector('.band:last-child .wrap').innerHTML = `
      <div class="abouthero${facts.length ? '' : ' only'}"><div><p class="eyebrow">Our mission</p>${ui.richText(missionOf(a))}
        <div class="row" style="margin-top:14px">${STEM.state.user ? '' : '<a class="btn y" href="#signup">Create a free account</a>'}<a class="btn ghost" href="#labs">Try the labs</a>${STEM.state.user ? '<a class="btn ghost" href="#schools">See the schools</a>' : '<a class="btn ghost" href="#signup-school">Bring your school</a>'}${ui.isAdmin() ? '<a class="btn ghost" href="#my/admin/about">Edit this page</a>' : ''}</div></div>
        ${facts.length ? `<dl class="factlist">${facts.map(([k, v]) => `<div><dt>${k}</dt><dd>${k === 'Email' ? v : E(v)}</dd></div>`).join('')}</dl>` : ''}</div>
      ${STEM.productCards ? `<section class="aboutgroup"><h3>Everything in Supademy</h3><div class="pcards all">${STEM.productCards()}</div></section>` : ''}
      <section class="aboutgroup"><h3>How Supademy works</h3><ul class="checks"><li><b>Labs are free for everyone</b>, no account needed.</li><li><b>Every school gets its own space</b>: its own site, teachers, students, classes, report cards and parent access.</li><li><b>Independent teachers and learners</b> can use Supademy on their own.</li><li><b>Clubs</b> belong to their school and have their own pages in <a href="#community">Community</a>.</li></ul></section>
      ${GROUPS.map(group).join('')}`;
  }
});

/* ---------- Administration → About Supademy and team ---------- */
STEM.aboutAdminTab = async el => {
  const { about: a, team } = await loadAbout(true);
  el.innerHTML = `<form class="card stackform aboutform"><h3>About Supademy</h3>
      <label>Mission (shown on the About page; the first sentence also appears in the footer)<textarea name="mission" rows="4" maxlength="1200">${E(STEM.oldClubText(a.mission) ? STEM.DEFAULT_ABOUT.mission : (a.mission || ''))}</textarea></label>
      <p class="note">Clubs have their own pages in Community. A school's club is edited by that school.</p>
      <input type="hidden" name="school" value=""><input type="hidden" name="meets" value="">
      <div class="grid2"><label>Based in<input name="place" maxlength="80" value="${E(a.place || '')}"></label><label>Founded<input name="founded" maxlength="40" placeholder="e.g. 2026" value="${E(a.founded || '')}"></label>
      <label>Email<input name="email" type="email" maxlength="80" value="${E(a.email || '')}"></label><label>Phone<input name="phone" maxlength="30" value="${E(a.phone || '')}"></label></div>
      <div class="row"><button class="btn y">Save</button><a class="btn ghost" href="#about">View the About page</a></div></form>
    <div class="row between" style="margin:26px 0 10px"><h3 style="margin:0">Team: leaders, advisors and members</h3><button class="btn y addm">Add a person</button></div>
    <p class="note">Photos are made small automatically. Use the arrows to change the order.</p>
    ${GROUPS.map(([g, t]) => { const list = team.filter(m => m.grp === g); return `<h4 class="sec">${t} <small class="muted">${list.length}</small></h4>${list.length ? `<ul class="plist teamadmin">${list.map(m => `<li>${photo(m, 'av')}<span><b>${E(m.name)}</b> <small class="muted">${E(m.title || '')}${m.grade ? ' · ' + E(m.grade) : ''}${m.published === false ? ' · hidden' : ''}</small></span><span class="row tight"><button class="btn ghost sm mv" data-id="${E(m.id)}" data-d="-1" aria-label="Move up">↑</button><button class="btn ghost sm mv" data-id="${E(m.id)}" data-d="1" aria-label="Move down">↓</button><button class="btn ghost sm ed" data-id="${E(m.id)}">Edit</button></span></li>`).join('')}</ul>` : '<p class="empty">Nobody yet.</p>'}`; }).join('')}`;
  const f = el.querySelector('.aboutform');
  f.onsubmit = async e => { e.preventDefault(); const v = Object.fromEntries(['mission', 'school', 'place', 'meets', 'founded', 'email', 'phone'].map(k => [k, f[k].value.trim()]));
    try { await store().saveSettings('about', v); ui.toast('Saved'); STEM.renderFooter(true); } catch (er) { ui.toast(ui.err(er), 'bad'); } };
  el.querySelector('.addm').onclick = () => personDialog();
  el.querySelectorAll('.ed').forEach(b => b.onclick = () => personDialog(team.find(m => m.id === b.dataset.id)));
  el.querySelectorAll('.mv').forEach(b => b.onclick = async () => {
    const m = team.find(x => x.id === b.dataset.id), list = team.filter(x => x.grp === m.grp), i = list.indexOf(m), j = i + +b.dataset.d; if (j < 0 || j >= list.length) return;
    [list[i], list[j]] = [list[j], list[i]];
    try { for (let k = 0; k < list.length; k++) if (list[k].position !== k + 1) await store().saveTeam({ id: list[k].id, position: k + 1 }); STEM.renderFooter(true); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); }
  });
};
function personDialog(p) {
  const isNew = !p; p = p || { name: '', title: '', grp: 'member', grade: '', bio: '', photo: '', published: true, position: 99 };
  let pic = p.photo || '';
  const m = ui.modal(`<h3>${isNew ? 'Add a person' : 'Edit ' + E(p.name)}</h3><form class="stackform">
    <div class="photorow"><span class="phprev">${pic ? '' : E(initials(p.name))}</span><div class="row"><button type="button" class="btn ghost sm pick">Choose photo</button><button type="button" class="btn ghost sm nopic"${pic ? '' : ' hidden'}>Remove photo</button></div></div>
    <label>Full name<input name="name" required maxlength="80" value="${E(p.name)}"></label>
    <label>Role<input name="title" maxlength="80" placeholder="e.g. Founder, Physics advisor, Designer" value="${E(p.title)}"></label>
    <div class="grid2"><label>Group<select name="grp">${GROUPS.map(([g, t]) => `<option value="${g}" ${p.grp === g ? 'selected' : ''}>${t}</option>`).join('')}</select></label>
    <label>Grade or subject<input name="grade" maxlength="40" placeholder="e.g. Grade 11, or Chemistry teacher" value="${E(p.grade)}"></label></div>
    <label>Short bio (optional)<textarea name="bio" rows="2" maxlength="400">${E(p.bio)}</textarea></label>
    <label class="check"><input type="checkbox" name="published" ${p.published !== false ? 'checked' : ''}> Show on the About page</label>
    <div class="row between">${isNew ? '<span></span>' : '<button type="button" class="btn ghost del">Delete</button>'}<div class="row"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">Save</button></div></div></form>`);
  const prev = m.el.querySelector('.phprev'), nopic = m.el.querySelector('.nopic');
  const show = () => { prev.style.backgroundImage = pic ? `url('${pic}')` : ''; prev.textContent = pic ? '' : initials(m.el.querySelector('[name=name]').value); nopic.hidden = !pic; };
  show(); m.el.querySelector('[name=name]').oninput = show;
  m.el.querySelector('.pick').onclick = async () => { try { const d = await STEM.pickImage(320); if (d) { pic = d; show(); } } catch (e) { ui.toast(ui.err(e), 'bad'); } };
  nopic.onclick = () => { pic = ''; show(); };
  m.el.querySelector('.c').onclick = m.close;
  const del = m.el.querySelector('.del'); if (del) del.onclick = async () => { if (!await ui.confirm(`Remove ${p.name} from the team?`, 'Remove', true)) return; try { await store().deleteTeam(p.id); m.close(); STEM.renderFooter(true); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } };
  m.el.querySelector('form').onsubmit = async e => { e.preventDefault(); const f = e.target;
    const row = { ...(isNew ? {} : { id: p.id }), name: f.name.value.trim(), title: f.title.value.trim(), grp: f.grp.value, grade: f.grade.value.trim(), bio: f.bio.value.trim(), photo: pic, published: f.published.checked, position: isNew ? 99 : p.position };
    try { await store().saveTeam(row); m.close(); ui.toast('Saved'); STEM.renderFooter(true); STEM.route({ keepScroll: true }); } catch (er) { ui.toast(ui.err(er), 'bad'); } };
}
})();
