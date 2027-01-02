/* Questions of every kind in the data layer: exams with new kinds, the questions of a lesson, and practice from a tutor.
   LIVE: backend/supabase/migrations/20270218120000_supademy_questions.sql marks and guards. DEMO: this browser does, with the rules of questions.js.
   Load with STEM.teach('questions', 'store-questions'). */
(() => {
const Q = () => STEM.questions;
(STEM.teachParts = STEM.teachParts || []).push({
  live: (s, call, ready) => { const old = { getPaper: s.getPaper, saveExam: s.saveExam }, { sb, q } = s._space;
    return {
      getPaper: async id => { try { return await call('exam_paper', { p_exam: id }); } catch (e) { if (e.notReady) return old.getPaper(id); throw e; } },
      // a database without the update would keep a new kind as an empty question, so it is asked first
      saveExam: async (exam, qs) => { if (qs.some(x => Q().kindOf(x) !== 'choice')) await ready(() => q(sb().from('exam_questions').select('kind').limit(1)));
        return s._space.rpc('save_exam', { p_exam: exam, p_questions: qs.map(x => ({ id: x.id, question: x.question, options: x.options || [], answer: x.answer || 0, points: x.points, kind: Q().kindOf(x), spec: x.spec || {}, explanation: x.explanation || '' })) }); },
      markAttempt: (attempt, question, got, note) => call('mark_attempt', { p_attempt: attempt, p_question: question, p_got: got, p_note: note || '' }),
      questionSet: async ({ lesson = null, set = null }) => { try { return await call('question_set', { p_lesson: lesson, p_set: set }); } catch (e) { if (e.notReady) return null; throw e; } },
      questionKeys: async set => q(sb().from('set_questions').select('*').eq('set_id', set).order('position').limit(60)),
      saveQuestionSet: (set, qs) => call('save_question_set', { p_set: set, p_questions: qs.map(x => ({ id: x.id, kind: Q().kindOf(x), question: x.question, options: x.options || [], answer: x.answer || 0, points: x.points, explanation: x.explanation || '', spec: x.spec || {} })) }),
      answerQuestion: (question, given) => call('answer_question', { p_question: question, p_given: given }),
      questionSetResults: set => call('question_set_results', { p_set: set }),
      markSetAnswer: (user, question, got, note) => call('mark_set_answer', { p_user: user, p_question: question, p_got: got, p_note: note || '' }),
      practiceSets: async request => { try { let x = sb().from('question_sets').select('id,title,note,request_id,created_at').not('request_id', 'is', null).order('created_at', { ascending: false }).limit(50); if (request) x = x.eq('request_id', request); return await ready(() => q(x)); } catch (e) { if (e.notReady) return []; throw e; } }
    }; },
  demo: (s, run) => { const old = { getPaper: s.getPaper, saveExam: s.saveExam, submitExam: s.submitExam }, X = s._space, db = () => { const d = X.db(); ['qsets', 'qset_questions', 'qset_answers'].forEach(k => { if (!d[k]) d[k] = []; }); return d; }, me = () => X.me();
    const faults = qs => qs.forEach(q => { const f = Q().kindOf(q) !== 'choice' && Q().fault(q); if (f) throw new Error(f); });
    const clean = (x, i) => ({ position: i, kind: Q().kindOf(x), question: x.question, options: x.options || [], answer: x.answer | 0, points: x.points == null ? 1 : Math.max(0, x.points | 0), explanation: x.explanation || '', spec: x.spec || {} });
    const byPlace = (a, b) => a.position - b.position, questionsOf = id => db().qset_questions.filter(q => q.set_id === id).sort(byPlace);
    const courseOf = set => { const l = db().lessons.find(x => x.id === set.lesson_id); return l && db().courses.find(c => c.id === l.course_id); };
    const request = set => (db().tutor_requests || []).find(r => r.id === set.request_id);
    const edits = set => { const u = me(); if (!u) return false; if (set.lesson_id) { const c = courseOf(set); return !!c && (c.tutor_id ? c.tutor_id === u.id : X.ownsCourse(c) || (X.staffIn(c.school_id || null) && ['teacher', 'admin'].includes(u.role))); } const r = request(set); return !!r && r.tutor_id === u.id && set.owner_id === u.id; };
    const sees = set => { const u = me(); if (!u) return false; if (edits(set)) return true; if (set.lesson_id) { const c = courseOf(set); return !!c && X.courseVisible(c); } const r = request(set); return !!r && (r.requester_id === u.id || (db().guardianships || []).some(g => g.guardian_id === u.id && g.student_id === r.requester_id && g.status === 'active')); };
    const reveal = q => ({ right: Q().right(q), explanation: q.explanation });
    return {
      getPaper: async id => { const p = await old.getPaper(id), full = Object.fromEntries(db().questions.filter(q => q.exam_id === id).map(q => [q.id, q])); return { ...p, questions: p.questions.map(q => Q().open(full[q.id] || q, q.id + me().id)) }; },
      saveExam: async (exam, qs) => { faults(qs); const id = await old.saveExam(exam, qs); await run(() => db().questions.filter(q => q.exam_id === id).sort(byPlace).forEach((q, i) => { const x = clean(qs[i], i); Object.assign(q, { kind: x.kind, spec: x.spec, explanation: x.explanation, options: x.options }); })); return id; },
      submitExam: async (id, answers, started) => { const r = await old.submitExam(id, answers, started);
        return run(() => { const at = db().attempts.find(a => a.id === r.id), e = db().exams.find(x => x.id === id), last = e.max_attempts === 0 || db().attempts.filter(a => a.exam_id === id && a.user_id === me().id).length >= e.max_attempts; let score = 0, max = 0, waiting = 0; const detail = [], rights = {};
          db().questions.filter(q => q.exam_id === id).sort(byPlace).forEach(q => { const k = Q().check(q, answers[q.id], false); score += k.got; max += q.points; if (k.pending) waiting++; const { ok, ...rest } = k;
            detail.push({ id: q.id, chosen: Q().kindOf(q) === 'choice' && answers[q.id] != null && answers[q.id] !== '' ? +answers[q.id] : null, correct: ok, ...(Q().kindOf(q) === 'choice' ? {} : { ...rest, kind: q.kind, given: answers[q.id] === undefined ? null : answers[q.id] }) }); if (last) rights[q.id] = reveal(q); });
          const pct = max ? Math.round(1000 * score / max) / 10 : 0; Object.assign(at, { detail, score, max_score: max, percent: pct, passed: pct >= e.pass_mark, waiting }); return { ...at, answers_key: r.answers_key, rights }; }); },
      markAttempt: (attempt, question, got, note) => run(() => { const a = db().attempts.find(x => x.id === attempt), e = a && db().exams.find(x => x.id === a.exam_id), u = me(); if (!e || !(X.staffIn(e.school_id || null) || e.created_by === u.id) || !['teacher', 'admin', 'educator'].includes(u.role)) throw new Error('You can only mark your own exams');
        const q = db().questions.find(x => x.id === question), d = a.detail.find(x => x.id === question); if (!q || !d) throw new Error('Question not found'); if (!(got >= 0 && got <= q.points)) throw new Error(`Give from 0 to ${q.points} marks`);
        Object.assign(d, { got, correct: got === q.points, pending: false, why: got === q.points ? 'right' : got ? 'part' : 'wrong', by_teacher: true, note: note || '' });
        const pts = Object.fromEntries(db().questions.map(x => [x.id, x.points])); a.waiting = a.detail.filter(x => x.pending).length; a.score = a.detail.reduce((t, x) => t + (x.got == null ? (x.correct ? pts[x.id] || 0 : 0) : x.got), 0); a.percent = a.max_score ? Math.round(1000 * a.score / a.max_score) / 10 : 0; a.passed = a.percent >= e.pass_mark;
        return { score: a.score, max_score: a.max_score, percent: a.percent, passed: a.passed, waiting: a.waiting }; }),
      questionSet: ({ lesson = null, set = null }) => run(() => { const x = db().qsets.find(y => set ? y.id === set : y.lesson_id === lesson); if (!x || !sees(x)) return null;
        return { ...x, edit: edits(x), questions: questionsOf(x.id).map(q => { const a = db().qset_answers.find(y => y.user_id === me().id && y.question_id === q.id); return { ...Q().open(q, q.id + me().id, true), done: a ? { ...a, ...(a.ok || a.tries >= 2 ? reveal(q) : {}) } : null }; }) }; }),
      questionKeys: set => run(() => { const x = db().qsets.find(y => y.id === set); return x && edits(x) ? questionsOf(set) : []; }),
      saveQuestionSet: (set, qs) => run(() => { if (!me()) throw new Error('Please log in'); let x = db().qsets.find(y => set.id ? y.id === set.id : set.lesson_id && y.lesson_id === set.lesson_id);
        const t = x || { id: X.uid(), owner_id: me().id, lesson_id: set.lesson_id || null, request_id: set.lesson_id ? null : set.request_id || null, title: '', note: '', created_at: X.nowISO() }; if (!edits(t)) throw new Error('You can only change your own questions'); faults(qs);
        if (!x && t.request_id && request(t).status !== 'accepted') throw new Error('Only the tutor of this student can send practice');
        if (!qs.length) { db().qsets = db().qsets.filter(y => y !== x); db().qset_questions = db().qset_questions.filter(q => q.set_id !== t.id); return null; }
        if (!x) db().qsets.push(t); if (set.title != null) t.title = set.title; if (set.note != null) t.note = set.note; const had = new Set(questionsOf(t.id).map(q => q.id));
        db().qset_questions = db().qset_questions.filter(q => q.set_id !== t.id).concat(qs.map((q, i) => ({ id: had.delete(q.id) ? q.id : X.uid(), set_id: t.id, ...clean(q, i) }))); return t.id; }),
      answerQuestion: (id, given) => run(() => { const q = db().qset_questions.find(x => x.id === id), set = q && db().qsets.find(x => x.id === q.set_id); if (!set || !sees(set)) throw new Error('Question not found'); const k = Q().check(q, given, true); if (k.why === 'none') return k;
        let a = db().qset_answers.find(x => x.user_id === me().id && x.question_id === id); if (!a) db().qset_answers.push(a = { user_id: me().id, question_id: id, first_ok: k.ok, ok: false, got: 0, tries: 0, note: '' });
        Object.assign(a, { given, ok: a.ok || k.ok, got: Math.max(a.got, k.got), pending: k.pending, why: k.why, tries: a.tries + 1, answered_at: X.nowISO() }); return { ...k, tries: a.tries, ...(k.ok || a.tries >= 2 || k.pending ? reveal(q) : {}) }; }),
      questionSetResults: id => run(() => { const set = db().qsets.find(x => x.id === id); if (!set || !edits(set)) return []; const qs = questionsOf(id).map(q => q.id); return db().qset_answers.filter(a => qs.includes(a.question_id)).map(a => ({ ...a, name: (db().users.find(u => u.id === a.user_id) || {}).full_name || '' })); }),
      markSetAnswer: (user, id, got, note) => run(() => { const q = db().qset_questions.find(x => x.id === id), set = q && db().qsets.find(x => x.id === q.set_id), a = db().qset_answers.find(x => x.user_id === user && x.question_id === id); if (!set || !edits(set)) throw new Error('You can only mark your own questions'); if (!a) throw new Error('Question not found'); if (!(got >= 0 && got <= q.points)) throw new Error(`Give from 0 to ${q.points} marks`);
        Object.assign(a, { got, ok: got === q.points, pending: false, why: got === q.points ? 'right' : got ? 'part' : 'wrong', note: note || '' }); }),
      practiceSets: req => run(() => db().qsets.filter(x => x.request_id && (!req || x.request_id === req) && sees(x)).sort((a, b) => b.created_at.localeCompare(a.created_at)))
    }; }
});
})();
