/* Drafts of the AI course maker in the data layer. LIVE: backend/supabase/migrations/20270219120000_supademy_course_drafts.sql. DEMO: this browser. */
(() => {
const PARTS = ['goal', 'text', 'example', 'lab', 'questions', 'task'];   // the same six as in finish_course_draft()
(STEM.teachParts = STEM.teachParts || []).push({
  live: (s, call, ready) => { const { sb, q } = s._space, t = () => sb().from('course_drafts'); return {
    courseDrafts: () => ready(() => q(t().select('id,title,step,course_id,updated_at').order('updated_at', { ascending: false }).limit(40))),
    courseDraft: async id => (await ready(() => q(t().select('*').eq('id', id))))[0] || null,
    saveCourseDraft: async d => { const row = { title: (d.title || '').slice(0, 160), step: d.step, data: d.data }; if (d.id) { await ready(() => q(t().update(row).eq('id', d.id))); return d.id; } return (await ready(() => q(t().insert(row).select('id').single()))).id; },
    deleteCourseDraft: id => ready(() => q(t().delete().eq('id', id))),
    finishCourseDraft: (draft, course) => call('finish_course_draft', { p_draft: draft, p_course: course })
  }; },
  demo: (s, run) => { const X = s._space, mine = () => { const d = X.db(); d.drafts = d.drafts || []; return d.drafts.filter(x => x.owner_id === X.me().id); }; return {
    courseDrafts: () => run(() => mine().sort((a, b) => b.updated_at.localeCompare(a.updated_at)).map(({ data, ...x }) => x)),
    courseDraft: id => run(() => mine().find(x => x.id === id) || null),
    saveCourseDraft: d => run(() => { let x = mine().find(y => y.id === d.id); if (!x) X.db().drafts.push(x = { id: X.uid(), owner_id: X.me().id, course_id: null }); Object.assign(x, { title: d.title || '', step: d.step, data: JSON.parse(JSON.stringify(d.data)), updated_at: X.nowISO() }); return x.id; }),
    deleteCourseDraft: id => run(() => { const d = X.db(); d.drafts = (d.drafts || []).filter(x => x.id !== id || x.owner_id !== X.me().id); }),
    finishCourseDraft: (draft, course) => run(() => { const d = mine().find(x => x.id === draft), c = X.db().courses.find(x => x.id === course); if (!d || !c) throw new Error('Draft not found');
      (d.data.lessons || []).forEach((l, i) => { if (!PARTS.every(k => l.ok && l.ok[k])) throw new Error(`Check every part first: lesson ${i + 1}`); });
      if (!c.tutor_id) c.published = true; c.syllabus = { ...(c.syllabus || {}), ai: { by: X.me().full_name, at: X.nowISO().slice(0, 10) } }; d.step = 'done'; d.course_id = course; return { published: !c.tutor_id }; })
  }; }
});
})();
