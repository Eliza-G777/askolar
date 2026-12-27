/* Search beyond this page: tutors, tutor courses, competitions, books, schools and clubs.
   LIVE: the database's search_all (migration 20270103120000), the same one the phone app uses; row security decides what a person sees.
   DEMO: the same kinds, from the sample data. A search never shows an error: if it cannot ask, the pages, labs and books on this device still answer. */
(() => {
const line = (...x) => x.filter(Boolean).join(' · ');
const live = s => ({ searchAll: q => s._space.rpc('search_all', { p_query: q, p_kinds: null, p_limit: 6 }) });
/* @demo-only const demo = () => ({}); */
const demo = s => ({
  async searchAll(q) {
    const words = q.toLowerCase().split(/\s+/).filter(Boolean), get = async f => { try { return (await f()) || []; } catch (e) { return []; } };
    const [tutors, courses, comps, schools, clubs] = await Promise.all([get(() => s.tutorDirectory()), get(() => s.tutorCourses()), get(() => s.listCompetitions()), get(() => s.listSchools()), get(() => s.listClubs())]);
    return [...tutors.map(t => ({ kind: 'tutor', ref: t.username, title: t.full_name || t.username, detail: line(t.headline, (t.subjects || []).join(', ')), link: '#tutor/' + t.username })),
      ...courses.map(c => ({ kind: 'tutor_course', ref: c.id, title: c.title, detail: line(c.tutor_name, c.grade), link: '#tutor-course/' + c.id })),
      ...comps.filter(c => c.status !== 'draft').map(c => ({ kind: 'competition', ref: c.id, title: c.title, detail: line(c.kind, c.subject), link: '#competition/' + c.id })),
      ...schools.map(x => ({ kind: 'school', ref: x.id, title: x.name, detail: line(x.city, x.region), link: '#s/' + x.slug })),
      ...clubs.map(k => ({ kind: 'club', ref: k.id, title: k.name, detail: k.kind, link: '#community/' + k.slug }))].filter(h => { const t = (h.title + ' ' + h.detail).toLowerCase(); return words.every(w => t.includes(w)); }).slice(0, 12);
  }
});
/* @end-demo-only */
const make = STEM.makeStore;
STEM.makeStore = () => { const s = make(); if (s.mode === 'live') Object.assign(s, live(s)); else if (s.mode === 'demo') Object.assign(s, demo(s)); return s; };
})();
