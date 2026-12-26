/* Early warnings: which students need attention, and why, in plain words. A teacher's home shows their own students;
   the school overview shows the school's (its admins only). The database (early_warnings) decides who is listed and
   who may ask. Loaded by name the first time it is needed, so it is not part of the first visit. */
(() => {
const ui = STEM.ui, { E } = ui, SHOWN = 6;

const why = s => [
  s.attendance && `<small>Attendance ${+s.attendance.percent}% in the last 30 days: ${+s.attendance.there} of ${+s.attendance.marked} days</small>`,
  s.missing && `<small><span>${+s.missing.count} assignments past their date and not handed in</span>: <span data-noi18n>${E((s.missing.titles || []).join(', '))}</span></small>`,
  s.marks && `<small>Marks falling: the last 3 average ${+s.marks.recent}%, earlier ones ${+s.marks.before}%</small>`
].filter(Boolean).join('');

const row = (s, i) => {
  const who = [s.grade && `<span>${E(s.grade)}</span>`, s.section && `<span data-noi18n>${E(s.section)}</span>`].filter(Boolean).join(' · ');
  return `<li class="ewrow"${i < SHOWN ? '' : ' hidden'}><div><span class="ricon" style="--tone:${!!s.attendance + !!s.missing + !!s.marks > 1 ? '#dc2626' : '#d97706'}">${STEM.ico('user')}</span>
    <span class="rtext"><b data-noi18n>${E(s.full_name)}</b>${who ? `<small class="muted">${who}</small>` : ''}${why(s)}</span></div></li>`;
};

// school: a school id for its admins, nothing for the teacher's own students
STEM.earlyWarnings = async (slot, school) => {
  let r;
  try { r = await STEM.store.earlyWarnings(school || null); } catch (e) { return slot.remove(); }   // an older database, or not for this person
  if (!slot.isConnected || !r || !r.checked) return slot.remove();   // no students: leave no gap
  const list = r.students || [], count = list.length ? `<span class="chip2 amber">${list.length} of ${+r.checked} students</span>` : '';
  const body = (list.length ? `<ul class="drows">${list.map(row).join('')}</ul>${list.length > SHOWN ? '<p><button type="button" class="btn ghost sm ewall">Show all</button></p>' : ''}` : '<p>No one needs attention right now.</p>')
    + '<p class="note">Listed for attendance under 80% in the last 30 days (an excused day counts as missed), 2 or more assignments past their date and not handed in, or marks clearly falling.</p>';
  slot.innerHTML = school ? STEM.ds.panel('Early warnings', body, count) : `<section class="hsec"><div class="hsh"><h3>Early warnings</h3>${count}</div>${body}</section>`;
  const all = slot.querySelector('.ewall');
  if (all) all.onclick = () => { slot.querySelectorAll('.ewrow[hidden]').forEach(li => { li.hidden = false; }); all.parentElement.remove(); };
};
})();
