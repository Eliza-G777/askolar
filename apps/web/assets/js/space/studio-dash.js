/* Labs dashboard: labs and projects together.
   Students: a "continue" card, quick actions, subjects as tiles with progress rings, projects, and the next certificate.
   Teachers (school or independent): labs to use in class, with "Assign to a class", and no student-only progress.
   Labs: grouped by subject and topic, with search and filters. Templates: real starting projects that open in their studio.
   Replaces the Studio pages of dash-learn.js and dash-more.js (loaded after them). */
(() => {
const ui = STEM.ui, { E, subj } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico, safe = D.safe;
const P = STEM.appPages, add = (k, f) => { P.studio[k] = f; };
const pct = (a, b) => b ? Math.round(100 * a / b) : 0;
const hm = s => { s = +s || 0; const h = Math.floor(s / 3600), m = Math.round(s % 3600 / 60); return h ? `${h} h ${m} min` : `${m} min`; };
const staff = () => ui.isStaff();
const pub = () => STEM.state.labs.filter(l => l.published !== false && STEM.state.subjects.some(s => s.id === l.subject_id && s.published !== false));
const subjects = () => STEM.state.subjects.filter(s => s.published !== false);
const isStudio = l => STEM.STUDIOS.some(x => x.id === l.id);
const branchOf = l => (STEM.branchOf ? STEM.branchOf(l) : l.branch) || 'More labs';
const SUBICON = { chemistry: 'flask', physics: 'spark', biology: 'users', math: 'chart', coding: 'code' };
const status = p => !p ? ['Not started', ''] : p.completed ? ['Completed', 'green'] : ['In progress', 'amber'];
const data = async () => {
  const [prog, certs, projects] = await Promise.all([safe(() => store().myProgress(), []), safe(() => store().myCertificates(), []), safe(() => store().listProjects(), [])]);
  return { prog, certs, projects, labs: pub(), subs: subjects(), byLab: Object.fromEntries(prog.map(p => [p.lab_id, p])) };
};
const ring = (p, c, label) => `<span class="ring" style="--p:${p};--c:${E(c)}" role="img" aria-label="${E(label)}"><span>${p}%</span></span>`;

/* ---------- Subject tiles (students: progress; teachers: lab counts) ---------- */
const subjectTiles = (subs, labs, byLab, teach) => `<div class="stiles">${subs.map(s => {
  const all = labs.filter(l => l.subject_id === s.id), done = all.filter(l => byLab[l.id] && byLab[l.id].completed).length, p = pct(done, all.length);
  const next = all.find(l => byLab[l.id] && !byLab[l.id].completed) || all.find(l => !byLab[l.id]);
  const topics = [...new Set(all.map(branchOf))].filter(t => t !== 'More labs').slice(0, 3);
  return `<div class="stile" style="--c:${E(s.color)}"><a class="stmain" href="#${E(s.id)}"><span class="stico">${ico(SUBICON[s.id] || 'layers')}</span>
      <span class="sttext"><b>${E(s.name)}</b><small>${all.length} labs${topics.length ? ' · ' + topics.map(E).join(', ') : ''}</small></span>
      ${teach ? '' : ring(p, s.color, `${s.name}: ${p}% completed`)}</a>
    <div class="stfoot">${teach ? `<a href="#my/labs/teach" data-subject="${E(s.id)}">Assign a lab ${ico('arrow')}</a>` : next ? `<a href="#${E(next.id)}" title="${E(next.title)}">${byLab[next.id] ? 'Continue' : 'Next'}: ${E(next.title)}</a>` : '<span>All labs done ✓</span>'}</div></div>`; }).join('')}</div>`;

/* ---------- Next certificate: the closest level still to reach ---------- */
const nextCert = (subs, labs, byLab, certs) => {
  let best = null;
  subs.forEach(s => { const all = labs.filter(l => l.subject_id === s.id && l.kind !== 'embed'); if (!all.length) return;
    const has = lv => certs.some(c => c.subject_id === s.id && (c.level === lv || c.level === { explorer: 1, investigator: 2, scientist: 3 }[lv]));
    const opened = all.filter(l => byLab[l.id]).length, done = all.filter(l => byLab[l.id] && byLab[l.id].completed).length;
    let need = null;
    if (!has('explorer')) need = { lv: 'Explorer', left: all.length - opened, what: 'labs to open' };
    else if (!has('investigator')) need = { lv: 'Investigator', left: all.length - done, what: 'labs to complete, and an exam to pass' };
    if (need && (!best || need.left < best.left)) best = { ...need, s };
  });
  return best;
};

/* ---------- Overview ---------- */
add('overview', async (el, u) => {
  if (staff()) return teacherOverview(el, u);
  const first = E((u.full_name || u.username || '').split(' ')[0]);
  el.innerHTML = D.head(`Hello, ${first}`, 'Your labs, projects and progress in Labs.') + ui.loading;
  const { prog, certs, projects, labs, subs, byLab } = await data();
  const done = prog.filter(p => p.completed).length;
  const recent = prog.filter(p => labs.some(l => l.id === p.lab_id)).sort((a, b) => String(b.last_at || '').localeCompare(String(a.last_at || '')));
  const cur = recent.find(p => !p.completed) || recent[0], curLab = cur && labs.find(l => l.id === cur.lab_id), cs = curLab && subj(curLab.subject_id);
  const firstLab = labs.find(l => l.id === 'pendulum-energy') || labs[0];
  const nc = nextCert(subs, labs, byLab, certs);
  el.innerHTML = D.head(`Hello, ${first}`, 'Your labs, projects and progress in Labs.') +
    `<div class="shero">
      ${curLab ? `<a class="cont" href="#${E(curLab.id)}" style="--c:${E(cs.color)}"><span class="ckick">${cur.completed ? 'Open again' : 'Continue where you left off'}</span><b>${E(curLab.title)}</b>
          <span class="cmeta">${E(cs.name)}${curLab.branch ? ' · ' + E(curLab.branch) : ''} · ${E(hm(cur.seconds))} so far · ${E(D.ago(cur.last_at))}</span>
          <span class="cbtn">${cur.completed ? 'Open the lab' : 'Resume'} ${ico('arrow')}</span></a>`
        : `<a class="cont" href="#${E(firstLab.id)}" style="--c:${E(subj(firstLab.subject_id).color)}"><span class="ckick">Start here</span><b>${E(firstLab.title)}</b><span class="cmeta">${E(firstLab.blurb || '')}</span><span class="cbtn">Open your first lab ${ico('arrow')}</span></a>`}
      <div class="qacts">
        <a href="#my/labs/labs">${ico('compass')}<span><b>Explore labs</b><small>${labs.length} labs in ${subs.length} subjects</small></span></a>
        <a href="#my/labs/create">${ico('plus')}<span><b>New project</b><small>Open a project studio</small></span></a>
        <a href="#my/labs/templates">${ico('bookmark')}<span><b>Start from a template</b><small>A ready brief and starting setup</small></span></a>
        <a href="#code">${ico('code')}<span><b>Coding lab</b><small>Real Python in the browser</small></span></a>
      </div></div>` +
    `<div class="sstrip"><div><b>${done}</b><span>labs completed</span></div><div><b>${prog.length}</b><span>labs opened</span></div><div><b>${E(hm(prog.reduce((a, p) => a + (+p.seconds || 0), 0)))}</b><span>in the labs</span></div><div><b>${projects.length}</b><span>projects</span></div><div><b>${certs.length}</b><span>certificates</span></div></div>` +
    `<section class="ssec"><div class="ssh"><h3>Your subjects</h3><a href="#my/labs/labs">All labs ${ico('arrow')}</a></div>${subjectTiles(subs, labs, byLab, false)}</section>` +
    `<section class="ssec"><div class="ssh"><h3>Your projects</h3><a href="#my/labs/projects">All projects ${ico('arrow')}</a></div><div class="pjrow">
      <a class="pjnew" href="#my/labs/create">${ico('plus')}<b>New project</b><small>Pick a studio</small></a>
      <a class="pjnew tpl" href="#my/labs/templates">${ico('bookmark')}<b>From a template</b><small>${TEMPLATES.length} ready briefs</small></a>
      ${projects.slice(0, 4).map(p => { const k = p.kind === 'lab' ? [STEM.projectKind(p)[0], '', '#35558a', 'flask'] : KIND[p.kind] || KIND.other; return `<a class="pjc" href="#project-${E(p.id)}" style="--c:${E(k[2])}"><span class="pjthumb">${ico(k[3])}</span><b>${E(p.title || 'Untitled project')}</b><small>${E(k[0])} · ${p.is_public ? 'Published' : 'Draft'} · ${E(D.ago(p.updated_at))}</small></a>`; }).join('')}
    </div></section>` +
    `<div class="dgrid">${D.panel('Recently opened', recent.length ? D.rows(recent.slice(0, 5).map(p => { const l = labs.find(x => x.id === p.lab_id), s = subj(l.subject_id); return D.row({ href: '#' + l.id, icon: SUBICON[s.id] || 'flask', tone: s.color, title: l.title, sub: `${s.name} · ${D.ago(p.last_at)}`, side: D.chip(...status(p)) }); })) : D.empty('You have not opened a lab yet.'), '<a href="#my/labs/mylabs">All →</a>')}
      ${D.panel('Next certificate', nc ? `<div class="ncert" style="--c:${E(nc.s.color)}">${ico('award')}<div><b>${E(nc.lv)} in ${E(nc.s.name)}</b><p>${nc.left > 0 ? `${nc.left} more ${E(nc.what)}.` : 'Ready: open My certificates to claim it.'}</p><a class="btn ghost sm" href="#${E(nc.s.id)}">Go to ${E(nc.s.name)}</a></div></div>` : D.empty('You have every certificate you can earn so far. Well done!'), '<a href="#certificates">Certificates →</a>')}</div>`;
});

/* ---------- Teachers: labs to use in class ---------- */
const teacherOverview = async (el, u) => {
  el.innerHTML = D.head('Labs for teachers', 'Use the labs in class, assign them to your classes, and set challenges in any lab.') + ui.loading;
  const classes = await safe(() => store().listClasses(), []), mine = classes.filter(c => !u || c.owner_id === u.id || ui.isSchoolStaff());
  const labs = pub(), subs = subjects();
  el.innerHTML = D.head('Labs for teachers', 'Use the labs in class, assign them to your classes, and set challenges in any lab.', '<a class="btn y sm" href="#my/labs/teach">' + ico('plus') + ' Assign a lab</a>') +
    D.stats([{ label: 'Labs ready to use', value: labs.length, icon: 'flask', href: '#my/labs/labs' }, { label: 'Subjects', value: subs.length, icon: 'layers', tone: '#4f46e5', href: '#my/labs/subjects' },
      { label: 'Project studios', value: STEM.STUDIOS.filter(x => labs.some(l => l.id === x.id)).length, icon: 'cube', tone: '#0891b2', href: '#my/labs/studios' }, { label: 'Your classes', value: mine.length, icon: 'users', tone: '#059669', href: '#classes' }]) +
    `<section class="ssec"><div class="ssh"><h3>Subjects</h3><a href="#my/labs/labs">All labs ${ico('arrow')}</a></div>${subjectTiles(subs, labs, {}, true)}</section>` +
    `<div class="dgrid2">${D.panel('In class', `<ul class="checks"><li>Open any lab on the projector: it works full screen and offline.</li><li><b>Assign a lab</b> to a class: it appears in the class's classwork.</li><li>Set a <b>challenge</b> in a lab: a value to find, a mission or a lab report.</li><li>Students' lab reports come to you for marking.</li></ul>`)}
      ${D.panel('Make a teaching project', `<p>Build a circuit, a 3D part or a molecule in a project studio to show the class, then publish it as an example.</p><a class="btn ghost sm" href="#my/labs/create">Open a project studio</a>`)}</div>`;
};
add('teach', async (el, u) => {
  if (!staff()) { location.replace('#my/labs'); return; }
  el.innerHTML = D.head('Assign a lab to a class', 'Pick a class and the labs. Each one appears in the class\'s classwork, where students open it.') + ui.loading;
  const classes = (await safe(() => store().listClasses(), [])).filter(c => !c.archived && (ui.isSchoolStaff() || c.owner_id === u.id));
  const labs = pub(), subs = subjects();
  const want = sessionStorage.getItem('branaTeachSubject'); sessionStorage.removeItem('branaTeachSubject');
  let one = null; try { one = labs.find(l => l.id === sessionStorage.getItem('branaTeachLab')) || null; sessionStorage.removeItem('branaTeachLab'); } catch (e) {}
  if (!classes.length) { el.innerHTML = D.head('Assign a lab to a class') + D.empty('Create a class first, then share its code with your students.', '<a class="btn sm" href="#classes">Create a class</a>'); return; }
  el.innerHTML = D.head('Assign a lab to a class', 'Pick a class and the labs. Each one appears in the class\'s classwork, where students open it.') +
    `<div class="panel tform"><header><h3>1. Class</h3></header><div class="pbody"><select class="tcls" aria-label="Class">${classes.map(c => `<option value="${E(c.id)}">${E(c.name)}</option>`).join('')}</select>
      <label class="tdue">Due date <small class="muted">(optional)</small><input type="date" class="tdate"></label></div></div>
    <div class="filters"><div class="fsearch">${ico('search')}<input type="search" class="lq" placeholder="Search labs" aria-label="Search labs"></div>
      <div class="chips2 lsubs" role="group" aria-label="Subject"><button data-s="" class="${want ? '' : 'on'}">All</button>${subs.map(s => `<button data-s="${E(s.id)}" class="${want === s.id ? 'on' : ''}">${E(s.name)}</button>`).join('')}</div></div>
    <div class="tlist"></div>`;
  let f = { q: one ? one.title.toLowerCase() : '', s: want || '' };
  if (one) el.querySelector('.lq').value = one.title;
  const list = el.querySelector('.tlist');
  const draw = () => { const m = labs.filter(l => (!f.s || l.subject_id === f.s) && (!f.q || (l.title + ' ' + (l.blurb || '')).toLowerCase().includes(f.q)));
    list.innerHTML = m.length ? `<ul class="drows">${m.map(l => { const s = subj(l.subject_id); return `<li><div><span class="ricon" style="--tone:${E(s.color)}">${ico(SUBICON[s.id] || 'flask')}</span><span class="rtext"><b>${E(l.title)}</b><small>${E(s.name)} · ${E(branchOf(l))}${l.level ? ' · ' + E(l.level) : ''}</small></span><span class="rside"><a class="btn ghost sm" href="#${E(l.id)}">Preview</a><button class="btn y sm asg" data-id="${E(l.id)}">Assign</button></span></div></li>`; }).join('')}</ul>` : D.empty('No lab matches.');
    list.querySelectorAll('.asg').forEach(b => b.onclick = async () => { const l = labs.find(x => x.id === b.dataset.id), cid = el.querySelector('.tcls').value;
      b.disabled = true; try { await store().savePost({ class_id: cid, kind: 'lab', title: l.title, body: 'Open the lab and try it. ' + (l.blurb || ''), ref_id: l.id, link: '', due_date: el.querySelector('.tdate').value || null });
        b.textContent = '✓ Assigned'; ui.toast(`Assigned to ${classes.find(c => c.id === cid).name}`); } catch (e) { b.disabled = false; ui.toast(ui.err(e), 'bad'); } }); };
  el.querySelector('.lq').oninput = e => { f.q = e.target.value.toLowerCase().trim(); draw(); };
  el.querySelectorAll('.lsubs button').forEach(b => b.onclick = () => { f.s = b.dataset.s; el.querySelectorAll('.lsubs button').forEach(x => x.classList.toggle('on', x === b)); draw(); });
  draw();
});
document.addEventListener('click', e => { const a = e.target.closest('a[data-subject][href="#my/labs/teach"]'); if (a) try { sessionStorage.setItem('branaTeachSubject', a.dataset.subject); } catch (er) {} });

/* ---------- Labs: by subject, then by topic ---------- */
const labRow = (l, p, teach) => { const [st, tone] = status(p); return `<a class="lrow" href="#${E(l.id)}"><span class="lrtitle"><b>${E(l.title)}</b><small>${E(l.blurb || '')}</small></span>
  <span class="lrmeta">${l.level ? `<em>${E(l.level)}</em>` : ''}${isStudio(l) ? D.chip('Project studio') : l.kind === 'code' ? D.chip('Python') : l.kind === 'embed' ? D.chip('Outside simulation') : l.kind === 'guide' ? D.chip('Hands-on') : ''}${teach ? '' : D.chip(st, tone)}</span></a>`; };
add('labs', async el => {
  const { labs, subs, byLab } = await data(), teach = staff();
  let f = { q: '', s: '', st: '' };
  el.innerHTML = D.head('Explore labs', `${labs.length} labs in ${subs.length} subjects, grouped by topic.${teach ? '' : ' Each completed lab counts towards your certificates.'}`) +
    `<div class="filters sticky"><div class="fsearch">${ico('search')}<input type="search" class="lq" placeholder="Search labs, e.g. circuit, enzyme, titration" aria-label="Search labs"></div>
      <div class="chips2 lsubs" role="group" aria-label="Subject"><button class="on" data-s="">All</button>${subs.map(s => `<button data-s="${E(s.id)}" style="--c:${E(s.color)}"><i></i>${E(s.name)} <small>${labs.filter(l => l.subject_id === s.id).length}</small></button>`).join('')}</div>
      ${teach ? '' : '<select class="lst" aria-label="Status"><option value="">Any status</option><option value="new">Not started</option><option value="doing">In progress</option><option value="done">Completed</option></select>'}</div><div class="lgroups"></div>`;
  const box = el.querySelector('.lgroups');
  const draw = () => {
    const m = labs.filter(l => (!f.s || l.subject_id === f.s) && (!f.q || (l.title + ' ' + (l.blurb || '') + ' ' + (l.branch || '')).toLowerCase().includes(f.q))
      && (!f.st || (f.st === 'new' ? !byLab[l.id] : f.st === 'done' ? byLab[l.id] && byLab[l.id].completed : byLab[l.id] && !byLab[l.id].completed)));
    if (!m.length) { box.innerHTML = D.empty('No lab matches. Try another word or subject.'); return; }
    box.innerHTML = subs.filter(s => m.some(l => l.subject_id === s.id)).map(s => {
      const sl = m.filter(l => l.subject_id === s.id), all = labs.filter(l => l.subject_id === s.id), done = all.filter(l => byLab[l.id] && byLab[l.id].completed).length;
      const topics = [...new Set(sl.map(branchOf))];
      return `<details class="lgroup"${innerWidth > 700 || f.q || f.s || f.st ? ' open' : ''} style="--c:${E(s.color)}"><summary><span class="stico">${ico(SUBICON[s.id] || 'layers')}</span><span class="lgt"><b>${E(s.name)}</b><small>${sl.length} lab${sl.length === 1 ? '' : 's'}${teach ? '' : ` · ${done} of ${all.length} completed`}</small></span>${teach ? '' : D.bar(pct(done, all.length), s.name)}<a class="lgo" href="#${E(s.id)}" onclick="event.stopPropagation()">Open ${E(s.name)} ${ico('arrow')}</a></summary>
        ${topics.map(t => `<div class="ltopic"><p class="ltname">${E(t)}</p><div class="lrows">${sl.filter(l => branchOf(l) === t).map(l => labRow(l, byLab[l.id], teach)).join('')}</div></div>`).join('')}</details>`; }).join('');
  };
  el.querySelector('.lq').oninput = e => { f.q = e.target.value.toLowerCase().trim(); draw(); };
  const st = el.querySelector('.lst'); if (st) st.onchange = e => { f.st = e.target.value; draw(); };
  el.querySelectorAll('.lsubs button').forEach(b => b.onclick = () => { f.s = b.dataset.s; el.querySelectorAll('.lsubs button').forEach(x => x.classList.toggle('on', x === b)); draw(); });
  draw();
});
add('subjects', async el => {
  const { labs, subs, byLab } = await data();
  el.innerHTML = D.head('Subjects', 'Each subject has its own lab benches, grouped by topic.') + subjectTiles(subs, labs, byLab, staff());
});

/* ---------- Projects: create and templates ---------- */
// [label, studio lab, colour, icon] by project kind
const KIND = { circuit: ['Circuit design', 'circuit-studio', '#d97706', 'spark'], cad: ['3D part (CAD)', 'cad-studio', '#2563eb', 'cube'], molecule: ['Chemistry builder', 'molecule-studio', '#dc2626', 'flask'],
  dissection: ['Dissection notes', 'dissection-lab', '#16a34a', 'users'], math: ['Calculus work', 'math-studio', '#4f46e5', 'chart'],
  investigation: ['Biology investigation', 'bio-studio', '#0d9488', 'flask'], other: ['Project', '', '#64748b', 'folder'] };
STEM.PROJECT_KINDS = KIND;
// Real starting projects: a brief (goal, steps, what "done" looks like) and, where the studio allows, a starting setup
const box = (name, x, y, z, w, d, h, color = '#7c93b8', op = 'add') => ({ type: 'box', op, x, y, z, w, d, h, rot: 0, color, name });
const cyl = (name, x, y, z, r, h, color = '#7c93b8', op = 'add') => ({ type: 'cyl', op, x, y, z, r, h, rot: 0, color, name });
const TEMPLATES = STEM.PROJECT_TEMPLATES = [
  { id: 'night-light', kind: 'circuit', title: 'A lamp that turns itself on at night', level: 'Grade 9–12', goal: 'Build a lamp that lights by itself when it gets dark, and choose how dark it must be.', steps: ['Move the Light slider and watch the lamp.', 'Measure the voltage at the base of the transistor in light and in the dark.', 'Change the 47 kΩ resistor and find how that moves the point where it turns on.', 'Download the parts list, and build it for real if you can.'], done: 'It is off in daylight, on in the dark, and you can say what each part does.', data: { start: 'night' } },
  { id: 'heat-alarm', kind: 'circuit', title: 'A heat alarm you program', level: 'Grade 10–12', goal: 'Program a board to read a temperature sensor and sound an alarm when it is too hot.', steps: ['Raise the Temperature slider until the alarm sounds, and note the temperature.', 'Click the board and change the number in the “If” block.', 'Add a second light that shows when all is well.', 'Download the Arduino code and read it line by line.'], done: 'It sounds at the temperature you chose, and you can explain the program.', data: { start: 'alarm' } },
  { id: 'parking-gate', kind: 'circuit', title: 'A parking barrier', level: 'Grade 10–12', goal: 'Press a button and a motor lifts a barrier, waits, and lowers it again.', steps: ['Press the button and watch the servo.', 'Change how long it stays open.', 'Add a red and a green light, and a beep before it closes.', 'Test it 10 times and write down anything that goes wrong.'], done: 'It opens, warns and closes safely every time.', data: { start: 'gatebar' } },
  { id: 'wind-turbine', kind: 'cad', title: 'A small wind turbine', level: 'Grade 9–12', goal: 'Design a turbine that turns freely and stands firmly, ready to print or build.', steps: ['Press Run and look at it from every side.', 'Change the length and the number of the blades.', 'Keep the centre of mass above the foot, so it does not fall over.', 'Download one STL file for each part.'], done: 'The blades turn without touching anything, and every part has its own file.', data: { start: 'turbine' } },
  { id: 'toy-car', kind: 'cad', title: 'A toy car with turning wheels', level: 'Grade 9–12', goal: 'Design a small car whose wheels really turn, with as little plastic as you can.', steps: ['Press Run and watch the wheels.', 'Change the body to your own design.', 'Make the wheels bigger and move the axles to match.', 'Keep the mass under 120 g.'], done: 'A car under 120 g with wheels that turn and do not rub on the body.', data: { start: 'car' } },
  { id: 'gearbox', kind: 'cad', title: 'Gears that make a motor stronger', level: 'Grade 10–12', goal: 'Use two gears to turn slower with more force, as in a winch or a hand mill.', steps: ['Press Run and count the turns of each gear.', 'Change the teeth until the big gear turns 4 times slower.', 'Move the axle so the teeth still meet: the studio tells you the distance.', 'Explain why slower also means stronger.'], done: 'A pair of gears that is 4 times slower, with the axles the right distance apart.', data: { start: 'gears' } },
  { id: 'soap', kind: 'molecule', title: 'Make and sell soap', level: 'Grade 10–12', goal: 'Plan a batch of soap: the oils, the exact sodium hydroxide, the safety, the cost and the price.', steps: ['Choose oils you can buy near you and put in their real prices.', 'Keep 5 to 8% extra fat, so the soap is safe.', 'Read “Stay safe” with your teacher before you make anything.', 'Make it, test it with pH paper, and compare the weight with your plan.'], done: 'A lab sheet your teacher has agreed to, and the cost and price of one bar.', data: { product: { kind: 'soap' }, view: 2 } },
  { id: 'starch-plastic', kind: 'molecule', title: 'Plastic from starch', level: 'Grade 9–12', goal: 'Make a bendy sheet from maize or potato starch, and find the glycerol that makes it strongest.', steps: ['Plan a sheet about 0.3 mm thick.', 'Make three sheets that differ only in the glycerol.', 'Hang weights on strips of the same size until they break.', 'Bury a piece of each and look at it every week.'], done: 'Three sheets compared, with the best one chosen from your measurements.', data: { product: { kind: 'plastic' }, view: 2 } },
  { id: 'salt-seeds', kind: 'investigation', title: 'Does salt stop seeds sprouting?', level: 'Grade 9–12', goal: 'Do a real experiment at home or at school, and test your own readings.', steps: ['Write your prediction and why.', 'Set up three dishes for each strength of salt water.', 'After 5 days count the seeds and type in every reading.', 'Use the graph and the t-test to say what you found.'], done: 'At least 15 real readings, a graph, and a conclusion that uses them.', data: { sys: 'own', start: 'seeds' } },
  { id: 'compost', kind: 'investigation', title: 'Does compost help plants grow?', level: 'Grade 9–12', goal: 'Grow plants with and without compost, and show whether the difference is real.', steps: ['Plant at least 5 pots of each kind.', 'Keep water, light and pots the same.', 'After 3 weeks measure every plant, not only the tallest.', 'Compare the two groups with the t-test.'], done: 'Ten plants or more measured, and a fair answer even if it is “no difference”.', data: { sys: 'own', start: 'compost' } },
  { id: 'power-supply', kind: 'circuit', title: 'A smooth power supply', level: 'Grade 11–12', goal: 'Turn a swinging voltage into a steady one for a small load, and make the ripple as small as you can.', steps: ['Start from the rectifier below and look at the voltmeter on the oscilloscope.', 'Read the highest and the lowest voltage: the difference is the ripple.', 'Try four sizes of capacitor and record the ripple of each.', 'Halve the load resistor and explain what happens.', 'Download the netlist and the parts list.'], done: 'A table of capacitor size against ripple, and a reasoned choice of capacitor.',
    data: { parts: [['gen', [2, 2], [2, 8], 9], ['diode', [2, 2], [7, 2]], ['cap', [7, 2], [7, 8], 47], ['wire', [7, 2], [11, 2]], ['resistor', [11, 2], [11, 8], 1000], ['wire', [11, 8], [7, 8]], ['wire', [7, 8], [2, 8]], ['voltmeter', [11, 2], [15, 2]], ['wire', [15, 2], [15, 8]], ['wire', [15, 8], [11, 8]]] } },
  { id: 'bracket', kind: 'cad', title: 'A bracket for 500 N', level: 'Grade 11–12', goal: 'Design a bracket at least 80 mm long that holds 500 N twice over, with the least mass.', steps: ['Set the load to 500 N in the strength check.', 'Change depth and width one at a time and note the safety factor.', 'Compare two materials for the same safety factor: mass and rough price.', 'Add two bolt holes with one repeated feature.', 'Finish with the engineering drawing and the parts list.'], done: 'A drawing, a safety factor of 2 or more, and the reasons for your shape and material.',
    data: { material: 'aluminium', load: 500, feats: [box('Arm', 0, 0, 0, 90, 20, 8)] } },
  { id: 'route', kind: 'molecule', title: 'From octane to an alcohol', level: 'Grade 11–12', goal: 'Plan a route of several steps to an alcohol, with the amounts for each step.', steps: ['Build the starting molecule and follow one reaction at a time.', 'For each step write down the conditions and what you would see.', 'Work out the most product 10 g could give, then at 70% yield.', 'Multiply the yields to find what is left at the end.', 'Suggest one change that would waste less, using atom economy.'], done: 'A lab plan of two steps or more with amounts, and one improvement.', data: { m: { n: 8, bond: { t: 1, pos: 1 }, subs: [] }, pins: [], route: [] } },
  { id: 'enzyme-optimum', kind: 'investigation', title: 'The best temperature for catalase', level: 'Grade 11–12', goal: 'Find the temperature where catalase works fastest, and show that the difference is real.', steps: ['Write your prediction and the reason for it.', 'Run 9 levels from 0 to 80 °C with 3 repeats.', 'Narrow the range around the top and run again with more repeats.', 'Compare the best level with one on each side, using the t-test.', 'Keep the run, change the pH and run again: does the best temperature move?'], done: 'A graph with error bars, a best temperature with evidence, and a conclusion that says what limits it.', data: { sys: 'enzyme', iv: 'temp', lo: 0, hi: 80, lv: 9, reps: 3, fixed: { sub: 3, temp: 25, ph: 7, enz: 1 }, ran: false } },
  { id: 'potato', kind: 'investigation', title: 'The water potential of a potato', level: 'Grade 10–12', goal: 'Find the sucrose concentration at which a potato chip neither gains nor loses mass.', steps: ['Predict what happens in pure water and in strong sugar solution.', 'Run 6 levels from 0 to 1 mol/dm³ with 4 repeats.', 'Use the line of best fit to find where it crosses zero.', 'Do it for real with a potato and sugar, and compare.'], done: 'The concentration where the line crosses zero, and what it says about the cells.', data: { sys: 'osmosis', iv: 'conc', lo: 0, hi: 1, lv: 6, reps: 4, fixed: { conc: 0.3, time: 60, temp: 20 }, ran: false } },
  { id: 'traffic', kind: 'circuit', title: 'Traffic light', level: 'Grade 9–10', goal: 'Build a circuit with a red, an amber and a green light, each with its own switch.', steps: ['Place a battery and three bulbs (or LEDs).', 'Wire each bulb in parallel with its own switch.', 'Measure the current in each branch with an ammeter.', 'Write what happens to the battery current when all three are on.'], done: 'Each light turns on by itself, and you explained the currents.' },
  { id: 'series-parallel', kind: 'circuit', title: 'Series or parallel: which is brighter?', level: 'Grade 9', goal: 'Compare two bulbs in series with two bulbs in parallel.', steps: ['Build two bulbs in series with one battery.', 'Build the same bulbs in parallel next to it.', 'Read the voltage across each bulb.', 'Explain the brightness with V = I × R.'], done: 'Both circuits work and your notes compare the readings.' },
  { id: 'phone-stand', kind: 'cad', title: 'Phone stand', level: 'Grade 9–12', goal: 'Design a stand that holds a phone at a comfortable angle.', steps: ['Start from the base plate and upright below.', 'Add a lip at the front so the phone cannot slide.', 'Choose a material and read the mass.', 'Keep the mass under 60 g.'], done: 'A stable stand under 60 g, with notes on your design choices.', data: { material: 'pla', feats: [box('Base plate', 0, 0, 0, 80, 60, 6), box('Back support', -30, 0, 6, 8, 60, 55)] } },
  { id: 'name-tag', kind: 'cad', title: 'Name tag with a hole', level: 'Grade 9', goal: 'Make a name tag you could hang on a bag.', steps: ['Start from the plate below.', 'Cut a hole near one end (a cylinder set to cut).', 'Add your initials as raised boxes.', 'Find the volume and the mass.'], done: 'A plate with a hole and raised initials, and its mass.', data: { material: 'pla', feats: [box('Plate', 0, 0, 0, 70, 30, 4), cyl('Hole', 28, 0, 0, 4, 4, '#7c93b8', 'cut')] } },
  { id: 'gear', kind: 'cad', title: 'Simple gear wheel', level: 'Grade 10–12', goal: 'Design a wheel with an axle hole for a model car.', steps: ['Start from the gear and axle hole below.', 'Change the number of teeth and see how the size changes.', 'Try two materials and compare the mass.'], done: 'A wheel with teeth and an axle hole, and the lighter material chosen.', data: { material: 'pla', feats: [{ ...cyl('Gear', 0, 0, 0, 30, 6), type: 'gear', n: 30, m: 2 }, cyl('Axle hole', 0, 0, -1, 4, 8, '#7c93b8', 'cut')] } },
  { id: 'alkanes', kind: 'molecule', title: 'Alkanes up to octane', level: 'Grade 10–11', goal: 'Build every straight-chain alkane from methane to octane.', steps: ['Build methane, then add one carbon at a time.', 'Write the name, formula and mass of each.', 'Find the pattern: CnH2n+2.', 'Pin the combustion of one of them to the board.'], done: 'Eight alkanes named, with the general formula and one balanced combustion.' },
  { id: 'alcohol-acid', kind: 'molecule', title: 'From alcohol to acid', level: 'Grade 11–12', goal: 'Compare an alcohol with the carboxylic acid made from it.', steps: ['Build ethanol, then ethanoic acid.', 'Compare their formulas and masses.', 'Pin a reaction that links them.'], done: 'Both molecules built and the link explained.' },
  { id: 'heart', kind: 'dissection', title: 'The heart and its jobs', level: 'Grade 9–10', goal: 'Label the parts of the heart and what each does.', steps: ['Open the heart and zoom to each part.', 'Write a note on each chamber and valve.', 'Follow the path of blood through the heart in your notes.'], done: 'Notes on every chamber and valve, and the path of blood.' },
  { id: 'digestion', kind: 'dissection', title: 'The path of food', level: 'Grade 9', goal: 'Follow food through the digestive system.', steps: ['Open each organ of the digestive system.', 'Note what happens to food in each one.', 'Zoom to tissue level in the small intestine.'], done: 'A note for each organ, in order.' },
  { id: 'vase', kind: 'math', title: 'Volume of a vase', level: 'Grade 12', goal: 'Find the volume of a vase by spinning a curve around the x-axis.', steps: ['Use the curve below as the vase\'s side.', 'Find the area under it, then the volume of revolution.', 'Change the curve to make a vase that holds more.'], done: 'Two vases compared, with their volumes.', data: { fx: '1 + 0.5*sin(x)', a: 0, b: 6 } },
  { id: 'taylor', kind: 'math', title: 'Approximating sin x', level: 'Grade 12', goal: 'See how well a polynomial can copy sin x.', steps: ['Start with f(x) = x − x³/6 below.', 'Find the derivative and compare with cos x.', 'Add the x⁵ term and describe what improves.'], done: 'Notes on how each term improves the match.', data: { fx: 'x - x^3/6', a: 0, b: 3 } }
];
const brief = t => `Goal: ${t.goal}\n\nSteps:\n${t.steps.map((s, i) => `${i + 1}. ${s}`).join('\n')}\n\nDone when: ${t.done}`;
STEM.startTemplate = async id => {
  const t = TEMPLATES.find(x => x.id === id); if (!t) return;
  if (!STEM.state.user) { location.hash = 'login'; return; }
  const k = KIND[t.kind], as = t.kind === 'investigation' ? { kind: 'lab', lab_id: k[1] } : { kind: t.kind };   // the database keeps it as a lab's project
  try {
    const row = await store().saveProject({ ...as, title: t.title, notes: brief(t), data: t.data || null, is_public: false });
    sessionStorage.setItem('branaOpenProject', JSON.stringify({ ...as, data: t.data || null, id: row.id, title: row.title, notes: row.notes, is_public: false, mine: true }));
    ui.toast('Project created from the template. It is saved as a draft.'); location.hash = k[1];
  } catch (e) { ui.toast(ui.err(e), 'bad'); }
};
add('create', async el => {
  el.innerHTML = D.head('Create a project', 'Pick a studio to start from scratch, or a template with a ready brief. Press Save in the studio and it becomes one of your projects.') +
    `<div class="studgrid">${STEM.STUDIOS.map(s => { const l = STEM.state.labs.find(x => x.id === s.id); if (!l) return ''; const kind = Object.keys(KIND).find(k => KIND[k][1] === s.id), k = KIND[kind] || KIND.other;
      const n = TEMPLATES.filter(t => t.kind === kind).length;
      return `<div class="studcard" style="--c:${E(k[2])}"><span class="pjthumb">${ico(k[3])}</span><b>${E(l.title)}</b><small>${E(s.tag)}</small><p>${E(l.blurb || '')}</p>
        <div class="row"><a class="btn y sm" href="#${E(l.id)}">Start from scratch</a>${n ? `<a class="btn ghost sm" href="#my/labs/templates" data-tk="${E(kind)}">${n} template${n > 1 ? 's' : ''}</a>` : ''}</div></div>`; }).join('')}</div>`;
});
add('templates', async el => {
  const want = sessionStorage.getItem('branaTplKind') || ''; sessionStorage.removeItem('branaTplKind');
  const here = TEMPLATES.filter(t => STEM.state.labs.some(l => l.id === KIND[t.kind][1])), kinds = [...new Set(here.map(t => t.kind))];
  el.innerHTML = D.head('Project templates', 'Each template has a brief (a goal, the steps, and what done looks like). Some also give you a starting design. It becomes your own draft project.') +
    `<div class="chips2 tkinds" role="group" aria-label="Studio"><button data-k="" class="${want ? '' : 'on'}">All</button>${kinds.map(k => `<button data-k="${k}" class="${want === k ? 'on' : ''}">${E(KIND[k][0])}</button>`).join('')}</div><div class="tplgrid"></div>`;
  const grid = el.querySelector('.tplgrid');
  const draw = k => { grid.innerHTML = here.filter(t => !k || t.kind === k).map(t => { const K = KIND[t.kind]; return `<article class="tpl" style="--c:${E(K[2])}">
      <header><span class="pjthumb">${ico(K[3])}</span><div><small>${E(K[0])} · ${E(t.level)}</small><h3>${E(t.title)}</h3></div></header>
      <p>${E(t.goal)}</p><ol>${t.steps.map(s => `<li>${E(s)}</li>`).join('')}</ol><p class="tdone">${ico('check')} ${E(t.done)}</p>
      <footer>${t.data ? D.chip('Starting design included', 'green') : D.chip('Brief only')}<button class="btn y sm use" data-id="${E(t.id)}">Use this template</button></footer></article>`; }).join('');
    grid.querySelectorAll('.use').forEach(b => b.onclick = () => { b.disabled = true; STEM.startTemplate(b.dataset.id).finally(() => { b.disabled = false; }); }); };
  el.querySelectorAll('.tkinds button').forEach(b => b.onclick = () => { el.querySelectorAll('.tkinds button').forEach(x => x.classList.toggle('on', x === b)); draw(b.dataset.k); });
  draw(want);
});
document.addEventListener('click', e => { const a = e.target.closest('a[data-tk]'); if (a) try { sessionStorage.setItem('branaTplKind', a.dataset.tk); } catch (er) {} });
add('studios', async el => {
  el.innerHTML = D.head('Project studios', 'Open-ended spaces to design and build. Saved work becomes a project on your profile.', '<a class="btn ghost sm" href="#my/labs/templates">' + ico('bookmark') + ' Templates</a>');
  const tmp = document.createElement('div'); await P.studio.create(tmp); el.insertAdjacentHTML('beforeend', tmp.querySelector('.studgrid').outerHTML);
});
})();
