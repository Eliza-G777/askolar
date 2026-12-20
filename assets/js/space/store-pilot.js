/* Demo (pilot) schools in the data layer.
   - LIVE: they are ordinary schools marked is_demo, loaded by hand (supabase/demo/). Only the database sets the mark.
   - DEMO (this browser): the same schools, from pilot-data.js, which only demo mode downloads.
   Both: real schools come first in every list, and a demo school's notices stay out of the public notice board. */
(() => {
const E = s => STEM.ui.E(s);
STEM.demoTag = x => x && x.is_demo ? ' <span class="chip2 demotag">Demo</span>' : '';
STEM.demoNote = sc => sc && sc.is_demo ? `<div class="demonote" role="note"><b>Demo school.</b> <span>Its people and results are invented. Look around freely.</span></div>` : '';
// The schools a real person can join
STEM.joinable = list => (list || []).filter(s => !s.is_demo);
const ordered = list => (list || []).slice().sort((a, b) => !!a.is_demo - !!b.is_demo);

const PASS = 'demo1234';
STEM.demoLogins = sc => STEM.store.mode === 'demo' && sc && sc.is_demo && STEM.PILOT
  ? `<p class="demologins"><span>Open it as:</span>${((STEM.PILOT.find(s => s.id === sc.id) || {}).people || []).map(p => `<button type="button" class="btn ghost sm" data-demo-login="${E(p.username)}">${E(p.name.split(' ')[0])} <small>${E(p.role === 'teacher' ? p.admin ? 'School admin' : 'Teacher' : p.section || 'Student')}</small></button>`).join('')}</p>` : '';
document.addEventListener('click', async e => {
  const b = e.target.closest && e.target.closest('[data-demo-login]'); if (!b || STEM.store.mode !== 'demo') return;
  try { await STEM.store.signIn(b.dataset.demoLogin, PASS); location.hash = 'dashboard'; } catch (er) { STEM.ui.toast(STEM.ui.err(er), 'bad'); }
});

// Puts the pilot schools into this browser's demo data, once. Rows have the same ids as in the live loader.
const seed = s => {
  const { db, save, nowISO } = s._space, d = db();
  if (d.pilot_seeded || !STEM.PILOT || !d.users || !d.courses) return;
  const list = k => (d[k] = d[k] || []), now = new Date(), monday = new Date(now.getFullYear(), now.getMonth(), now.getDate() - (now.getDay() + 6) % 7);
  const at = (day, h = 0) => { const x = new Date(monday); x.setDate(x.getDate() + day); x.setHours(h); return x.toISOString(); };
  const date = day => { const x = new Date(monday); x.setDate(x.getDate() + day); return `${x.getFullYear()}-${String(x.getMonth() + 1).padStart(2, '0')}-${String(x.getDate()).padStart(2, '0')}`; };
  STEM.PILOT.forEach(sc => {
    const who = Object.fromEntries(sc.people.map(p => [p.key, p.id])), made = { school_id: sc.id, created_at: nowISO() };
    list('schools').push({ ...JSON.parse(JSON.stringify(STEM.DEMO_SCHOOL)), ...Object.fromEntries(['id', 'slug', 'name', 'name_am', 'city', 'region', 'about', 'tagline', 'color', 'accent'].map(k => [k, sc[k]])), teacher_requests: false, home: { stats: true, news: true, clubs: true, join: false }, is_demo: true, created_at: nowISO() });
    sc.people.forEach(p => { d.users.push({ id: p.id, username: p.username, password: PASS, full_name: p.name, role: p.role, grade: p.grade || '', school_id: sc.id, independent: false, is_demo: true, created_at: nowISO() });
      if (p.admin) list('memberships').push({ user_id: p.id, school_id: sc.id, role: 'school_admin' });
      if (p.section) list('section_members').push({ section_id: sc.sections.find(x => x.name === p.section).id, user_id: p.id, added_at: nowISO() }); });
    sc.terms.forEach(t => list('school_terms').push({ ...made, id: t.id, name: t.name, starts_on: date(t.from), ends_on: date(t.to), is_current: !!t.current }));
    sc.sections.forEach(x => list('school_sections').push({ ...made, id: x.id, grade: x.grade, name: x.name, homeroom_teacher: who[x.homeroom], archived: false }));
    sc.events.forEach(x => list('school_events').push({ ...made, id: x.id, title: x.title, kind: x.kind, starts_on: date(x.from), ends_on: x.to == null ? null : date(x.to), details: x.details, public: x.public }));
    sc.news.forEach(x => list('news').push({ id: x.id, date: nowISO().slice(0, 10), tag: x.tag, title: x.title, body: x.body, link: '', link_text: '', school_id: sc.id }));
    sc.clubs.forEach(c => {
      list('communities').push({ ...made, id: c.id, slug: c.slug, name: c.name, name_am: c.name_am, kind: 'club', description: c.description, visibility: 'public', status: 'active', join_rule: c.join });
      [c.leader, ...c.members].forEach(k => list('community_members').push({ community_id: c.id, user_id: who[k], role: k === c.leader ? 'leader' : 'member', joined_at: at(-20, 8) }));
      c.posts.forEach(o => { list('community_posts').push({ id: o.id, community_id: c.id, author_id: who[o.by], kind: o.kind, title: o.title, body: o.body, starts_at: o.starts == null ? null : at(o.starts, o.hour), ends_at: o.starts == null ? null : at(o.starts, o.hour + o.hours), place: o.place || '',
        is_public: !!o.public, pinned: !!o.pinned, locked: false, hidden: false, created_at: at(o.day, 16), edited_at: null });
        (o.replies || []).forEach(r => list('community_comments').push({ id: r.id, post_id: o.id, author_id: who[r.by], body: r.body, hidden: false, created_at: at(r.day, 18) })); });
    });
    sc.courses.forEach((c, i) => {
      const teacher = who[c.teacher];
      d.courses.push({ ...made, id: c.id, title: c.title, code: c.code, subject_id: c.subject, grade: c.grade, color: c.color, description: c.description, published: true, position: i + 1, created_by: teacher, instructor_id: teacher, term_id: c.term_id, meets: c.meets, syllabus: { ...c.syllabus } });
      c.section_ids.forEach(section_id => list('course_sections').push({ course_id: c.id, section_id }));
      c.units.forEach((u, n) => list('course_units').push({ id: u.id, course_id: c.id, position: n + 1, title: u.title, summary: u.summary, starts_on: date(u.day) }));
      c.lessons.forEach((l, n) => list('lessons').push({ id: l.id, course_id: c.id, position: n + 1, title: l.title, body: l.body, video_url: '', resources: l.resources || '', lab_id: l.lab || '', exam_id: null, minutes: l.minutes, unit_id: l.unit_id, kind: l.kind,
        slides_url: '', slides: l.slides || '', transcript: '', takeaways: l.takeaways || '', room: l.room, lecturer_id: teacher, scheduled_at: at(l.day, l.hour), release_at: l.open ? null : at(l.day, l.hour) }));
      c.assignments.forEach((a, n) => list('assignments').push({ id: a.id, course_id: c.id, position: n + 1, title: a.title, instructions: a.instructions, due_date: date(a.day), points: a.points, published: true, created_at: nowISO() }));
      c.announcements.forEach(a => list('course_announcements').push({ id: a.id, course_id: c.id, author_id: teacher, title: a.title, body: a.body, pinned: !!a.pinned, created_at: at(a.day, 8) }));
    });
  });
  d.pilot_seeded = true; save();
};

const make = STEM.makeStore;
STEM.makeStore = () => {
  const s = make(); if (s.mode !== 'live' && s.mode !== 'demo') return s;
  const base = { listSchools: s.listSchools.bind(s), getNews: s.getNews.bind(s), init: s.init.bind(s) };
  s.listSchools = async all => ordered(await base.listSchools(all));
  s.getNews = async id => {
    const rows = await base.getNews(id); if (id || !rows.some(n => n.school_id)) return rows;
    const demos = new Set((await s.listSchools().catch(() => [])).filter(x => x.is_demo && x.id !== (STEM.state.mySchool || {}).id).map(x => x.id));
    return rows.filter(n => !demos.has(n.school_id));
  };
  if (s.mode === 'demo') {
    const reset = s.resetDemo.bind(s);   // listSchools() first: it puts the example school in place
    s.init = async () => { try { await STEM.loadScript('assets/js/space/pilot-data.js'); await s.listSchools(); seed(s); } catch (e) { console.warn('The demo schools could not be loaded', e); } return base.init(); };
    s.resetDemo = () => { reset(); s.listSchools().then(() => seed(s)); };
  }
  return s;
};
})();
