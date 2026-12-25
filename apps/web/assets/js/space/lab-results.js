/* Lab results: what a student found in the lab a lecture asks for, saved to that lecture. Loaded by name the first time
   it is needed (a lecture with a lab, or a lab opened from one), so it is not part of the first visit. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store;
const when = d => (d ? STEM.fmt.dateTime(d) : '');

// The lab's own numbers as they are on the screen: each readout is a "what: value" pair (not yet measured: "–" or "…").
const readouts = box => STEM.cleanReadings([...(box ? box.querySelectorAll('.stat') : [])]
  .map(s => ({ label: (s.querySelector('small') || {}).textContent, value: (s.querySelector('b') || {}).textContent }))
  .filter(r => r.value && !/^[–—-]$|…$/.test(r.value.trim())));

const found = r => `${(r.readings || []).length ? `<dl class="labread">${r.readings.map(x => `<div><dt>${E(x.label)}</dt><dd>${E(x.value)}</dd></div>`).join('')}</dl>` : ''}${r.note ? `<p class="labnote">${E(r.note)}</p>` : ''}`;

function edit({ lessonId, title, result, measured }, done) {
  // a lab that has not run yet shows only zeros: then the saved readings (or an empty line) are more useful
  const fresh = measured && measured.some(r => !/^[−-]?0([.,]0+)?(?![\d.,])/.test(r.value));
  const start = fresh ? measured : (result && result.readings) || [];
  const line = r => `<div class="labrow"><input class="rl" maxlength="80" aria-label="What you measured" placeholder="What (e.g. Range)" value="${E(r.label || '')}"><input class="rv" maxlength="80" aria-label="Value" placeholder="Value (e.g. 40.8 m)" value="${E(r.value || '')}"><button type="button" class="btn ghost sm rx" aria-label="Remove this reading">×</button></div>`;
  const m = ui.modal(`<h3>Your lab result</h3><p class="muted">${E(title || '')}</p><form class="form labform">
    <div class="labrows">${(start.length ? start : [{}]).map(line).join('')}</div>
    <button type="button" class="btn ghost sm radd">Add a reading</button>
    <label>What did you find?<textarea name="note" rows="4" maxlength="2000">${E((result && result.note) || '')}</textarea></label>
    <p class="note err" aria-live="polite"></p>
    <div class="row end"><button type="button" class="btn ghost cancel">Cancel</button><button class="btn y">Save</button></div></form>`);
  const form = m.el.querySelector('form'), rows = form.querySelector('.labrows'), err = form.querySelector('.err');
  rows.onclick = e => { const b = e.target.closest('.rx'); if (b) b.parentElement.remove(); };
  form.querySelector('.radd').onclick = () => { if (rows.children.length < 20) { rows.insertAdjacentHTML('beforeend', line({})); rows.lastElementChild.querySelector('input').focus(); } };
  form.querySelector('.cancel').onclick = m.close;
  form.onsubmit = async e => {
    e.preventDefault(); const save = form.querySelector('.btn.y'); save.disabled = true; err.textContent = '';
    const readings = [...rows.children].map(d => ({ label: d.querySelector('.rl').value, value: d.querySelector('.rv').value }));
    try { await store().saveLabResult(lessonId, form.note.value, readings); m.close(); ui.toast('Saved to the lecture'); if (done) done(); }
    catch (x) { err.textContent = ui.err(x); save.disabled = false; }
  };
}

STEM.labResults = {
  // On a lecture page: a student's own result (add or change it), or the class's results for its teachers.
  async lesson(box, { lessonId, title, staff }) {
    if (!box) return;
    const draw = async () => {
      if (staff) {
        const rs = await store().lessonLabResults(lessonId);
        box.innerHTML = `<section class="lhcard labcard"><h3>Lab results</h3>${rs.length ? `<ul class="lablist">${rs.map(r => `<li><div class="row between"><b data-noi18n>${E(r.name)}</b><small class="muted">${E(when(r.saved_at))}</small></div>${found(r)}</li>`).join('')}</ul>`
          : '<p class="muted">No results yet. Students save them from the lab or from this page.</p>'}</section>`;
        return;
      }
      const r = await store().myLabResult(lessonId);
      box.innerHTML = `<section class="lhcard labcard"><h3>Your lab result</h3>${r ? `${found(r)}<p class="muted sm">${E(when(r.saved_at))}</p>` : '<p class="muted">Do the lab, then save what you found here.</p>'}<button type="button" class="btn ${r ? 'ghost' : 'y'} sm">${r ? 'Change' : 'Add my result'}</button></section>`;
      box.querySelector('button').onclick = () => edit({ lessonId, title, result: r }, draw);
    };
    await draw().catch(() => { box.innerHTML = ''; });
  },
  // On a lab opened from a lecture: save what the lab shows now to that lecture.
  bar(art, ctx) {
    if (!art || art.querySelector('.labfor')) return;
    const d = document.createElement('div'); d.className = 'labfor';
    d.innerHTML = `<p><span>For the lecture</span> <a href="#lesson-${E(ctx.course)}-${E(ctx.lesson)}">${E(ctx.title)}</a></p><button type="button" class="btn y sm">Save my result</button>`;
    const head = art.querySelector('header'); if (head) head.insertAdjacentElement('afterend', d); else art.prepend(d);
    d.querySelector('button').onclick = async () => {
      const result = await store().myLabResult(ctx.lesson).catch(() => null);
      edit({ lessonId: ctx.lesson, title: ctx.title, result, measured: readouts(art) });
    };
  }
};
})();
