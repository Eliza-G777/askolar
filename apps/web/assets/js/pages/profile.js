/* Student profile and CV.
   #profile           edit your own profile (photo, headline, about, skills, links, which projects to show)
   #u-<username>      the CV: anyone with the link can see it once the student makes it public; prints as a one-page CV
   #project-<id>      a shared project, with "Open in the studio" */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store;
const KIND = { circuit: ['Circuit design', 'circuit-studio'], cad: ['3D part (CAD)', 'cad-studio'], molecule: ['Chemistry brainstorm', 'molecule-studio'], dissection: ['Dissection notes', 'dissection-lab'], math: ['Calculus work', 'math-studio'], other: ['Project', ''] };
// what kind of project it is, and the lab that opens it: any lab can hold one
const kindOf = p => { const l = p.kind === 'lab' && STEM.state.labs.find(x => x.id === p.lab_id && x.kind === 'builtin'); return l ? [l.title, l.id] : KIND[p.kind] || KIND.other; };
STEM.projectKind = kindOf;
const link = u => `${location.origin}${location.pathname}#u-${encodeURIComponent(u)}`;
const initials = n => ui.initials ? ui.initials(n) : (n || '?')[0];

/* ---------- edit ---------- */
STEM.pages.push({
  name: 'profile', match: r => r === 'profile' ? {} : null, roles: ['student', 'teacher', 'admin', 'educator'],
  async render(el) {
    const me = STEM.state.user;
    el.innerHTML = ui.band('My profile', 'Your STEM CV: what you can do, what you have made and the certificates you have earned. Share it with a link or print it.') + `<div class="band"><div class="wrap">${ui.loading}</div></div>`;
    const wrap = el.querySelector('.band:last-child .wrap');
    let cv = null, projects = [], badges = [], reports = [];
    try { [cv, projects, badges, reports] = await Promise.all([store().myCV(), store().listProjects().catch(() => []), store().myBadges().catch(() => []), store().listReports().catch(() => [])]); }
    catch (e) { wrap.innerHTML = `<p class="empty">${E(ui.err(e))}. If you are the admin: run the database migrations (see SETUP.md).</p>`; return; }
    cv = cv || { headline: '', bio: '', photo: '', skills: [], interests: '', links: [], is_public: false };
    let photo = cv.photo || '';
    const links = (cv.links || []).concat([{}, {}, {}]).slice(0, Math.max(3, (cv.links || []).length));
    wrap.innerHTML = `<div class="profgrid"><form class="card stackform cvform">
        <div class="photorow"><span class="phprev"></span><div class="row"><button type="button" class="btn ghost sm pick">Choose a photo</button><button type="button" class="btn ghost sm nopic">Remove</button></div></div>
        <div class="grid2"><label>Profession or goal<input name="profession" maxlength="80" placeholder="e.g. Student · future civil engineer" value="${E(cv.profession || '')}"></label>
          <label>LinkedIn (optional)<input name="linkedin" type="url" maxlength="200" placeholder="https://www.linkedin.com/in/your-name" value="${E(cv.linkedin || '')}"></label></div>
        <label>Headline (one line about you)<input name="headline" maxlength="120" placeholder="e.g. Future electrical engineer who loves coding" value="${E(cv.headline)}"></label>
        <label>About me<textarea name="bio" rows="5" maxlength="1500" placeholder="What do you enjoy in STEM? What do you want to study or build?">${E(cv.bio)}</textarea></label>
        <label>Skills (separate with commas)<input name="skills" maxlength="400" placeholder="e.g. Python, circuits, 3D design, teamwork" value="${E((cv.skills || []).join(', '))}"></label>
        <label>Interests<input name="interests" maxlength="300" placeholder="e.g. robotics, medicine, renewable energy" value="${E(cv.interests)}"></label>
        <fieldset><legend>Links (optional: GitHub, a website, a video of your project)</legend><div class="linkrows">${links.map(l => `<div class="grid2"><input class="ll" aria-label="Link name" maxlength="40" placeholder="Name, e.g. GitHub" value="${E(l.label || '')}"><input class="lu" aria-label="Link address" type="url" maxlength="200" placeholder="https://…" value="${E(l.url || '')}"></div>`).join('')}</div></fieldset>
        <label class="check"><input type="checkbox" name="pub" ${cv.is_public ? 'checked' : ''}> Make my CV public: anyone with the link can see it</label>
        <p class="note">Your CV shows your name, grade, certificates, labs completed and the projects you choose below. It never shows your password or test answers.</p>
        <div class="row"><button class="btn y">Save profile</button><a class="btn ghost" href="#u-${E(me.username)}">View my CV</a><button type="button" class="btn ghost share">Copy share link</button></div><p class="formmsg" aria-live="polite"></p></form>
      <div class="card"><h3>My projects</h3><p class="note">Make projects in the studios: Circuit designer, Mini CAD, Hydrocarbon builder, Virtual dissection and Calculus solver. Tick a project to show it on your CV.</p>
        ${projects.length ? `<ul class="plist projlist">${projects.map(p => `<li><span><b>${E(p.title)}</b> <small class="muted">${E(kindOf(p)[0])} · ${ui.fmtDate(p.updated_at)}</small></span><label class="check"><input type="checkbox" class="ppub" data-id="${E(p.id)}" ${p.is_public ? 'checked' : ''}> On my CV</label><a class="btn ghost sm" href="#project-${E(p.id)}">Open</a></li>`).join('')}</ul>`
          : `<p class="empty">No projects yet.</p><div class="row">${STEM.STUDIOS.map(s => { const l = STEM.state.labs.find(x => x.id === s.id); return l ? `<a class="btn ghost sm" href="#${E(s.id)}">${E(l.title.split(':')[0])}</a>` : ''; }).join('')}</div>`}</div>
      <div class="card"><h3>My badges</h3>${badges.length ? `<div class="badgerow">${badges.map(b => `<span class="badgechip">🏅 ${E(b.name)}</span>`).join('')}</div>` : '<p class="note">Pass your teachers’ lab challenges (in your class → Challenges) to earn badges. They show on your CV.</p>'}</div>
      <div class="card"><h3>My lab reports</h3>${reports.length ? `<ul class="plist">${reports.slice(0, 6).map(r => `<li><a href="#report-${E(r.id)}">${E(r.title || 'Lab report')}</a> <small class="muted">${r.shared ? 'on my CV' : 'private'}</small></li>`).join('')}</ul><a href="#reports">All my reports →</a>` : '<p class="note">Open any lab and use the “📝 Lab report” drawer under it.</p>'}
        <p><a class="btn ghost sm" href="#blog-${E(me.username)}">My blog</a> <a class="btn ghost sm" href="#write">Write a blog post</a></p></div>
      ${STEM.offline ? STEM.offline.card() : ''}</div>`;
    if (STEM.offline) STEM.offline.wire(el);
    const prev = el.querySelector('.phprev'), show = () => { prev.style.backgroundImage = photo ? `url('${photo}')` : ''; prev.textContent = photo ? '' : initials(me.full_name); el.querySelector('.nopic').hidden = !photo; };
    show();
    el.querySelector('.pick').onclick = async () => { try { const d = await STEM.pickImage(320); if (d) { photo = d; show(); } } catch (e) { ui.toast(ui.err(e), 'bad'); } };
    el.querySelector('.nopic').onclick = () => { photo = ''; show(); };
    el.querySelector('.share').onclick = () => ui.copy(link(me.username));
    const f = el.querySelector('.cvform'), msg = f.querySelector('.formmsg');
    f.onsubmit = async e => { e.preventDefault();
      const ls = [...el.querySelectorAll('.linkrows .grid2')].map(r => ({ label: r.querySelector('.ll').value.trim(), url: r.querySelector('.lu').value.trim() })).filter(l => /^https?:\/\//i.test(l.url)).slice(0, 6);
      const li = f.linkedin.value.trim(); if (li && !/^https:\/\/([a-z]+\.)?linkedin\.com\//i.test(li)) { msg.textContent = 'The LinkedIn link must start with https://www.linkedin.com/'; return; }
      const data = { profession: f.profession.value.trim(), linkedin: li, headline: f.headline.value.trim(), bio: f.bio.value.trim(), photo, skills: f.skills.value.split(',').map(s => s.trim()).filter(Boolean).slice(0, 20), interests: f.interests.value.trim(), links: ls, is_public: f.pub.checked };
      msg.textContent = 'Saving…'; try { await store().saveCV(data); msg.textContent = ''; ui.toast(data.is_public ? 'Saved. Your CV is public: copy the link to share it.' : 'Saved'); } catch (er) { msg.textContent = ui.err(er); } };
    el.querySelectorAll('.ppub').forEach(cb => cb.onchange = async () => { const p = projects.find(x => x.id === cb.dataset.id); try { await store().saveProject({ id: p.id, kind: p.kind, title: p.title, notes: p.notes, is_public: cb.checked }); ui.toast(cb.checked ? 'Shown on your CV' : 'Hidden from your CV'); } catch (e) { ui.toast(ui.err(e), 'bad'); cb.checked = !cb.checked; } });
  }
});

/* ---------- the CV ---------- */
STEM.pages.push({
  name: 'cv', match: r => r.startsWith('u-') ? { u: decodeURIComponent(r.slice(2)) } : null,
  async render(el, { u }) {
    el.innerHTML = `<div class="band"><div class="wrap">${ui.loading}</div></div>`;
    let d = null; try { d = await store().publicCV(u); } catch (e) {}
    const wrap = el.querySelector('.wrap'), me = STEM.state.user, mine = me && me.username === u;
    if (!d) { wrap.innerHTML = `<div class="card"><h2>Profile not available</h2><p>${mine ? 'You have not made your profile yet.' : 'This CV is private, or the link is wrong.'}</p>${mine ? '<a class="btn y" href="#profile">Make my profile</a>' : '<a class="btn ghost" href="#home">Go to Supademy</a>'}</div>`; return; }
    const S = id => id === 'all' ? 'all subjects (STEM Scholar)' : (ui.subj(id) || {}).name || id;
    const certs = d.certificates || [], projects = d.projects || [];
    wrap.innerHTML = `<div class="cvbar noprint">${mine ? `<span class="badge ${d.is_public ? 'ok' : 'soft'}">${d.is_public ? 'Public: anyone with the link can see it' : 'Private: only you and your teachers can see it'}</span><a class="btn ghost sm" href="#profile">Edit</a>` : ''}<button class="btn ghost sm cp">Copy link</button><button class="btn y sm pr">Print or save as PDF</button></div>
      <article class="cvpage">
        <header class="cvhead">${d.photo ? `<span class="cvph" style="background-image:url('${E(d.photo)}')"></span>` : `<span class="cvph">${E(initials(d.full_name))}</span>`}
          <div><h1>${E(d.full_name)}</h1>${d.profession ? `<p class="cvprof">${E(d.profession)}</p>` : ''}${d.headline ? `<p class="cvhl">${E(d.headline)}</p>` : ''}<p class="cvmeta">${d.role === 'student' ? 'Student' : d.role === 'teacher' || d.role === 'admin' ? 'Teacher' : ''}${d.grade ? ' · ' + E(d.grade) : ''} · member since ${new Date(d.member_since).getFullYear()}</p></div>
          <svg class="cvlogo" viewBox="0 0 40 40" aria-hidden="true"><use href="#logoMark"/></svg></header>
        <div class="cvnums"><div><b>${d.labs_completed}</b><span>labs completed</span></div><div><b>${d.exams_passed}</b><span>exams passed</span></div><div><b>${certs.length}</b><span>certificates</span></div><div><b>${projects.length}</b><span>projects</span></div>${(d.badges || []).length ? `<div><b>${d.badges.length}</b><span>badges</span></div>` : ''}</div>
        <div class="cvcols"><div>
          ${d.bio ? `<section><h2>About</h2>${ui.richText(d.bio)}</section>` : ''}
          ${(d.reports || []).length ? `<section><h2>Lab reports</h2>${d.reports.map(r => `<div class="cvproj"><b><a href="#report-${E(r.id)}">${E(r.title)}</a></b><small>${E((STEM.state.labs.find(l => l.id === r.lab_id) || {}).title || '')} · ${ui.fmtDate(String(r.updated_at).slice(0, 10))}</small></div>`).join('')}</section>` : ''}
          ${projects.length ? `<section><h2>Projects</h2>${projects.map(p => `<div class="cvproj"><b><a href="#project-${E(p.id)}">${E(p.title)}</a></b><small>${E(kindOf(p)[0])} · ${ui.fmtDate(p.updated_at)}</small>${p.notes ? `<p>${E(p.notes)}</p>` : ''}</div>`).join('')}</section>` : ''}
        </div><div>
          ${(d.badges || []).length ? `<section><h2>Badges</h2><div class="badgerow">${d.badges.map(b => `<span class="badgechip">🏅 ${E(b.name)}</span>`).join('')}</div></section>` : ''}
          ${(d.skills || []).length ? `<section><h2>Skills</h2><div class="cvchips">${d.skills.map(s => `<span>${E(s)}</span>`).join('')}</div></section>` : ''}
          ${d.interests ? `<section><h2>Interests</h2><p>${E(d.interests)}</p></section>` : ''}
          ${certs.length ? `<section><h2>Certificates</h2><ul class="cvcerts">${certs.map(c => `<li><span class="lvlchip" style="--lc:${ui.levelColor(c.subject_id, c.level)}">${E(ui.levelName(c.subject_id, c.level))}</span> ${E(S(c.subject_id))}<small>${ui.fmtDate(c.issued_at)} · <a href="#verify-${E(c.code)}">${E(c.code)}</a></small></li>`).join('')}</ul></section>` : ''}
          ${(d.links || []).length || d.linkedin || d.blog ? `<section><h2>Links</h2><ul class="cvlinks">${d.linkedin ? `<li><a href="${E(d.linkedin)}" target="_blank" rel="noopener nofollow">LinkedIn</a></li>` : ''}${d.blog ? `<li><a href="#blog-${E(d.username)}">Blog (${d.blog} post${d.blog === 1 ? '' : 's'})</a></li>` : ''}${(d.links || []).map(l => `<li><a href="${E(l.url)}" target="_blank" rel="noopener nofollow">${E(l.label || l.url)}</a></li>`).join('')}</ul></section>` : ''}
        </div></div>
        <div class="cvfoot">Supademy · ${E(link(d.username))}</div>
      </article>${!mine && STEM.report ? `<p class="noprint" style="margin-top:10px">${STEM.report.button({ type: 'profile', id: d.username, label: d.full_name, link: '#u-' + d.username })}</p>` : ''}`;
    if (STEM.report) STEM.report.wire(wrap);
    wrap.querySelector('.cp').onclick = () => ui.copy(link(d.username));
    wrap.querySelector('.pr').onclick = () => window.print();
  }
});

/* ---------- a shared project ---------- */
STEM.pages.push({
  name: 'project', match: r => r.startsWith('project-') ? { id: r.slice(8) } : null,
  async render(el, { id }) {
    el.innerHTML = `<div class="band"><div class="wrap">${ui.loading}</div></div>`;
    let p = null; try { p = await store().getProject(id); } catch (e) {}
    const wrap = el.querySelector('.wrap');
    if (!p) { wrap.innerHTML = '<div class="card"><h2>Project not available</h2><p>This project is private, or the link is wrong.</p><a class="btn ghost" href="#home">Go to Supademy</a></div>'; return; }
    const K = kindOf(p), d = p.data || {};
    const summary = p.kind === 'circuit' && d.parts ? `${d.parts.length} parts: ${Object.entries(d.parts.reduce((m, x) => (m[x.t] = (m[x.t] || 0) + 1, m), {})).map(([k, n]) => `${n} ${k}${n > 1 ? 's' : ''}`).join(', ')}`
      : p.kind === 'cad' && d.feats ? `${d.feats.length} features in ${d.material || 'a material'}: ${d.feats.map(f => f.name || f.type).join(', ')}`
      : p.kind === 'molecule' && Array.isArray(d.pins) && d.pins.length ? `${d.pins.length} reactions on the brainstorm board` : p.kind === 'math' && d.fx ? `f(x) = ${d.fx}` : p.kind === 'dissection' && d.notes ? `Notes on ${Object.keys(d.notes).filter(k => d.notes[k]).length} organs` : '';
    wrap.innerHTML = `<div class="card projview"><p class="eyebrow">${E(K[0])}</p><h2>${E(p.title)}</h2><p class="note">By ${p.username && (p.is_public || p.mine) ? `<a href="#u-${E(p.username)}">${E(p.owner)}</a>` : E(p.owner)} · updated ${ui.fmtDate(p.updated_at)}${p.is_public ? '' : p.listed ? ' · shown to the school' : ' · private'}</p>
      ${p.notes ? ui.richText(p.notes) : ''}${summary ? `<p class="mathbox">${E(summary)}</p>` : ''}${/^data:image\/jpeg;base64,[A-Za-z0-9+/=]+$/.test(d.pic || '') ? `<img class="projpic" src="${d.pic}" alt="${E('Picture of the project: ' + p.title)}">` : ''}
      ${STEM.STORY.filter(([k]) => d.report && typeof d.report[k] === 'string' && d.report[k]).map(([k, h]) => `<h3>${h}</h3>${ui.richText(d.report[k])}`).join('')}${d.from && /^[\w-]{1,64}$/.test(d.from.id || '') ? `<p class="note">Made from another project: <a href="#project-${E(d.from.id)}">${E(d.from.title || 'open it')}</a></p>` : ''}
      ${Array.isArray(d.read) && d.read.length ? `<div class="stats">${d.read.slice(0, 8).filter(Array.isArray).map(([k, v]) => `<div class="stat"><small>${E(k)}</small><b>${E(v)}</b></div>`).join('')}</div>` : ''}
      ${p.kind === 'molecule' && d.pins && d.pins.length ? `<ol class="pinlist">${d.pins.map(x => `<li><div><b>${E(x.title)}</b><div class="mathbox">${E(x.eq)}</div>${x.note ? `<small>${E(x.note)}</small>` : ''}</div></li>`).join('')}</ol>` : ''}
      ${p.kind === 'dissection' && d.notes ? Object.entries(d.notes).filter(([, v]) => v).map(([k, v]) => `<p><b>${E(k)}:</b> ${E(v)}</p>`).join('') : ''}
      <div class="row">${K[1] ? `<button class="btn y open">${p.mine ? 'Open in the lab' : 'Try it, and make your own version'}</button>` : ''}${p.is_public ? '<button class="btn ghost pshare">Share</button>' : ''}<button class="btn ghost pprint">Print or save as PDF</button>${p.can_unlist ? '<button class="btn ghost punlist">Take it off the school’s list</button>' : ''}</div></div>`;
    const o = wrap.querySelector('.open'); if (o) o.onclick = () => { sessionStorage.setItem('branaOpenProject', JSON.stringify({ kind: p.kind, data: p.data, id: p.id, title: p.title, notes: p.notes, is_public: p.is_public, listed: p.listed, lab_id: p.lab_id, mine: !!p.mine })); location.hash = K[1]; };
    wrap.querySelector('.pprint').onclick = () => print();
    const sh = wrap.querySelector('.pshare'); if (sh) sh.onclick = () => ui.share('project-' + p.id, p.title);
    const un = wrap.querySelector('.punlist'); if (un) un.onclick = async () => { try { await store().unlistProject(p.id); un.remove(); ui.toast('It is no longer on the school’s list'); } catch (e) { ui.toast(ui.err(e), 'bad'); } };
  }
});
})();
