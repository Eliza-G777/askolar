/* Star ratings (1–5) for classes, labs and courses.
   - Put <span data-rsum="lab:ID"></span> where the average should show, then call STEM.stars.fill(root).
   - Put STEM.stars.button('lab', ID, 'Title') where people should rate.
   Teachers can click an average to read every rating and comment. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store;
const canRate = () => { const u = STEM.state.user; return !!u && u.role !== 'pending'; };
const stars = STEM.stars = {
  html(avg, total) {
    if (!total) return '<span class="rs none">No ratings yet</span>';
    const label = `${avg.toFixed(1)} out of 5 stars, ${total} rating${total === 1 ? '' : 's'}`;
    return `<span class="rs" title="${label}" aria-label="${label}"><span class="st" style="--p:${Math.round(avg / 5 * 100)}%" aria-hidden="true"></span><b>${avg.toFixed(1)}</b><small>(${total})</small></span>`;
  },
  button: (type, id, title, mine) => canRate() ? `<button class="linkbtn ratebtn" data-type="${E(type)}" data-id="${E(id)}" data-title="${E(title || '')}">${mine ? `★ Your rating: ${mine}` : '☆ Rate this'}</button>` : '',
  async fill(root = document) {
    if (!STEM.state.user) return;
    const els = [...root.querySelectorAll('[data-rsum]')]; if (!els.length) return;
    const byType = {};
    els.forEach(e => { const [t, ...rest] = e.dataset.rsum.split(':'); (byType[t] = byType[t] || new Set()).add(rest.join(':')); });
    for (const [t, ids] of Object.entries(byType)) {
      let rows = []; try { rows = await store().ratingSummary(t, [...ids]); } catch (e) { continue; }
      els.filter(e => e.dataset.rsum.startsWith(t + ':')).forEach(e => {
        const id = e.dataset.rsum.slice(t.length + 1), r = rows.find(x => String(x.target_id) === id);
        e.innerHTML = stars.html(r ? +r.average : 0, r ? r.total : 0);
        if (ui.isStaff() && r && r.total && !e.dataset.wired) { e.dataset.wired = 1; e.classList.add('rsclick'); e.tabIndex = 0; e.setAttribute('role', 'button'); e.title = 'See all ratings and comments'; e.onclick = ev => { ev.preventDefault(); ev.stopPropagation(); stars.details(t, id, e.dataset.title || ''); }; }
        const b = root.querySelector(`.ratebtn[data-type="${CSS.escape(t)}"][data-id="${CSS.escape(id)}"]`);
        if (b && r && r.mine) b.textContent = `★ Your rating: ${r.mine}`;
      });
    }
  },
  async dialog(type, id, title) {
    let mine = null; try { mine = await store().myRating(type, id); } catch (e) {}
    const what = type === 'class' ? 'this class' : type === 'course' ? 'this course' : 'this lab';
    const m = ui.modal(`<h3>Rate ${E(title || what)}</h3><form class="stackform rateform">
      <div class="starpick" role="radiogroup" aria-label="Stars">${[1, 2, 3, 4, 5].map(n => `<button type="button" role="radio" data-n="${n}" aria-label="${n} star${n > 1 ? 's' : ''}">★</button>`).join('')}<span class="spl"></span></div>
      <label>What did you like, and what could be better? (optional${type === 'class' ? ', only your teachers see it' : ', only teachers see it'})<textarea name="comment" rows="3" maxlength="1000">${E(mine ? mine.comment || '' : '')}</textarea></label>
      <div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">Save rating</button></div></form>`);
    let n = mine ? mine.stars : 0;
    const words = ['', 'Poor', 'Fair', 'Good', 'Very good', 'Excellent'];
    const paint = (k = n) => { m.el.querySelectorAll('.starpick button').forEach(b => { const on = +b.dataset.n <= k; b.classList.toggle('on', on); b.setAttribute('aria-checked', +b.dataset.n === n); }); m.el.querySelector('.spl').textContent = words[k] || 'Choose stars'; };
    m.el.querySelectorAll('.starpick button').forEach(b => { b.onclick = () => { n = +b.dataset.n; paint(); }; b.onmouseenter = () => paint(+b.dataset.n); b.onmouseleave = () => paint(); });
    paint();
    m.el.querySelector('.c').onclick = m.close;
    m.el.querySelector('form').onsubmit = async e => {
      e.preventDefault(); if (!n) { ui.toast('Choose 1 to 5 stars', 'bad'); return; }
      try { await store().rate(type, id, n, m.el.querySelector('textarea').value); m.close(); ui.toast('Thank you for your rating!'); document.querySelectorAll(`[data-rsum="${CSS.escape(type + ':' + id)}"]`).forEach(x => delete x.dataset.wired); stars.fill(document); }
      catch (er) { ui.toast(ui.err(er), 'bad'); }
    };
  },
  async details(type, id, title) {
    let rows = []; try { rows = await store().ratingDetails(type, id); } catch (e) { ui.toast(ui.err(e), 'bad'); return; }
    const avg = rows.length ? rows.reduce((s, r) => s + r.stars, 0) / rows.length : 0;
    const dist = [5, 4, 3, 2, 1].map(k => [k, rows.filter(r => r.stars === k).length]);
    ui.modal(`<h3>Ratings${title ? ': ' + E(title) : ''}</h3>${stars.html(avg, rows.length)}
      <div class="rdist">${dist.map(([k, c]) => `<span>${k}★</span>${ui.bar(c, rows.length || 1, '#e9a400')}<small>${c}</small>`).join('')}</div>
      <ul class="rlist">${rows.map(r => `<li><div><b>${E(r.full_name || 'Student')}</b> <small class="muted">${E(r.grade || '')} · ${ui.fmtDate(r.updated_at)}</small></div><span class="st sm" style="--p:${r.stars * 20}%" aria-label="${r.stars} stars"></span>${r.comment ? `<p>${E(r.comment)}</p>` : ''}</li>`).join('') || '<li class="empty">No ratings yet.</li>'}</ul>`, { wide: true });
  }
};
document.addEventListener('click', e => { const b = e.target.closest('.ratebtn'); if (b) { e.preventDefault(); stars.dialog(b.dataset.type, b.dataset.id, b.dataset.title); } });
})();
