/* Tutor recruiting in the data layer: the subject-check exam, the voice/video sample, the safety answer, and a person's decision.
   LIVE: backend/supabase/migrations/20270220120000_supademy_tutor_recruit.sql and 20270221120000_supademy_tutor_recruit_review.sql.
   DEMO: this browser. Load with STEM.teach('recruit', 'store-recruit'). */
(() => {
const BUCKET = 'tutor-samples';
const EXT = { 'video/webm': 'webm', 'video/mp4': 'mp4', 'audio/webm': 'webm', 'audio/mp4': 'mp4', 'audio/mpeg': 'mp3' };
(STEM.teachParts = STEM.teachParts || []).push({
  live: (s, call, ready) => { const { sb, q, me } = s._space; return {
    recruitSubjectExams: () => call('recruit_subject_check_exams'),
    async recruitLastAttempt(examId) { const rows = await ready(() => q(sb().from('attempts').select('id').eq('exam_id', examId).eq('user_id', me().id).order('submitted_at', { ascending: false }).limit(1))); return rows[0] ? rows[0].id : null; },
    recruitRecordSubjectCheck: attempt => call('recruit_record_subject_check', { p_attempt: attempt }),
    recruitStartSample: (kind, aiCompany) => call('recruit_start_sample', { p_kind: kind, p_ai_company: aiCompany || '' }),
    async recruitUploadSample(blob) {
      const u = me(), ext = EXT[blob.type] || 'webm', path = `${u.id}/${Date.now()}.${ext}`;
      const up = await ready(() => sb().storage.from(BUCKET).upload(path, blob, { contentType: blob.type }));
      if (up.error) throw new Error(up.error.message);
      return path;
    },
    recruitSampleDone: path => call('recruit_sample_done', { p_path: path }),
    async recruitSampleUrl(path) { const r = await sb().storage.from(BUCKET).createSignedUrl(path, 900); if (r.error) throw r.error; return r.data.signedUrl; },
    recruitSaveReview: (safety, transcript) => call('recruit_save_review', { p_safety: safety, p_transcript: transcript || null }),
    recruitMarkSeen: user => call('recruit_mark_seen', { p_user: user }),
    recruitDecide: (user, decision, note) => call('recruit_decide', { p_user: user, p_decision: decision, p_note: note || '' }),
    recruitAppeal: text => call('recruit_appeal', { p_text: text }),
    recruitAiReview: (audio, code, safety) => s.ai({ mode: 'recruit', audio, code, safety })
  }; },
  demo: (s, run) => { const X = s._space, me = () => X.me();
    const mine = () => { const u = me(); return u && X.db().tutor_profiles.find(t => t.user_id === u.id); };
    // one real exam, open to everyone, so taking it goes through the same code as a live subject check
    const seedExam = () => { const d = X.db(); let e = d.exams.find(x => x.recruit_demo); if (e) return e;
      const id = X.uid();
      d.questions.push({ id: X.uid(), exam_id: id, position: 0, question: 'What is 7 × 8?', options: ['54', '56', '64', '48'], answer: 1, points: 1 },
        { id: X.uid(), exam_id: id, position: 1, question: 'Which fraction equals one half?', options: ['2/4', '1/3', '3/4', '2/3'], answer: 0, points: 1 });
      e = { id, title: 'Maths: tutor subject check', subject_id: 'math', grade: '', description: '', time_limit: 0, pass_mark: 70, max_attempts: 0, published: true, school_id: null, created_by: null, recruit_demo: true, created_at: X.nowISO(), updated_at: X.nowISO() };
      d.exams.push(e); return e; };
    return {
      recruitSubjectExams: () => run(() => { const e = seedExam(); return [{ id: e.id, title: e.title, subject_id: e.subject_id, pass_mark: e.pass_mark }]; }),
      recruitLastAttempt: examId => run(() => { const u = me(), rows = X.db().attempts.filter(a => a.exam_id === examId && a.user_id === u.id); return rows.length ? rows[rows.length - 1].id : null; }),
      recruitRecordSubjectCheck: attempt => run(() => { const u = me(), t = mine(); if (!t) throw new Error('Write your tutor profile first');
        const a = X.db().attempts.find(x => x.id === attempt && x.user_id === u.id); if (!a) throw new Error('That attempt is not yours');
        const e = X.db().exams.find(x => x.id === a.exam_id); if (!e || !e.recruit_demo) throw new Error('That is not a subject check exam');
        const ok = a.percent >= e.pass_mark; t.subject_check = { passed: ok, at: X.nowISO(), exam_id: e.id, subject_id: e.subject_id, percent: a.percent }; return ok; }),
      recruitStartSample: kind => run(() => { const t = mine(); if (!t) throw new Error('Write your tutor profile first'); const code = String(Math.floor(100000 + Math.random() * 900000));
        Object.assign(t, { sample_kind: kind, sample_code: code, sample_consent: { at: X.nowISO() } }); return code; }),
      recruitUploadSample: () => run(() => `demo/${X.uid()}.webm`),
      recruitSampleDone: path => run(() => { const t = mine(); if (!t) throw new Error('Start a sample first'); Object.assign(t, { sample_path: path, sample_recorded_at: X.nowISO() }); }),
      recruitSampleUrl: path => run(() => ''),
      recruitSaveReview: (safety, transcript) => run(() => { const t = mine(); if (!t) throw new Error('Write your tutor profile first'); if (t.recruit_decision) throw new Error('A decision was already recorded'); Object.assign(t, { safety_answer: String(safety || '').slice(0, 3000), sample_transcript: transcript || null }); }),
      recruitMarkSeen: user => run(() => { const t = X.db().tutor_profiles.find(x => x.user_id === user); if (t) t.sample_seen_at = X.nowISO(); }),
      recruitDecide: (user, decision, note) => run(() => { const u = me(); if (!u || u.role !== 'admin') throw new Error('Admins only'); if (decision === 'refused' && !String(note || '').trim()) throw new Error('Write a reason');
        const t = X.db().tutor_profiles.find(x => x.user_id === user); if (!t) throw new Error('Profile not found');
        Object.assign(t, { recruit_decision: decision, recruit_decision_note: note || '', recruit_decided_by: me().id, recruit_decided_at: X.nowISO(), sample_seen_at: t.sample_seen_at || X.nowISO(), trial_status: decision === 'approved' ? 'trial' : t.trial_status });
        if (t.sample_path) t.sample_path = ''; }),
      recruitAppeal: text => run(() => { const t = mine(); if (!t || t.recruit_decision !== 'refused') throw new Error('You can write an appeal once you have been refused'); t.recruit_appeal = String(text || '').slice(0, 2000); }),
      recruitAiReview: () => run(() => ({ transcript: 'Sample AI review: demo mode does not read audio.', points: [] }))
    }; }
});
})();
