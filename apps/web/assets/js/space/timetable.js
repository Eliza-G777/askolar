/* The week of a school: each section's lessons with their teacher and room, the school's days and times, and filling a week by itself.
   Admins change it, staff see every section and teacher, a student sees their own week and a parent the week of the child. Also here: the lessons
   of today for the home page. Loaded by staff-pages.js and home.js. The database decides every rule: *_supademy_school_timetable.sql. */
(() => {
const ui = STEM.ui, { E } = ui, D = STEM.ds, ico = STEM.ico, K = () => STEM.schoolKit;
const NOT_READY = 'This part of the school needs an update of the database first. The Supademy team has to finish it.';
const key = (d, p) => d + ':' + p, low = s => String(s || '').trim().toLowerCase();

/* ---------- filling a week ----------
   Every lesson a section still needs is matched to a free time at which its teacher and room are free too. The matching always finds a place when
   there is one inside the section; several tries are compared, and the week with the fewest repeats on one day and the fewest gaps wins. */
const mix = a => { for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; };
const fillOne = (days, n, needs, own, others, tries) => {
  const taken = new Set(others.flatMap(l => [l.teacher_id && 't' + l.teacher_id + key(l.day, l.period), l.room && 'r' + low(l.room) + key(l.day, l.period)]).filter(Boolean));
  const free = (u, d, p) => !(u.teacher_id && taken.has('t' + u.teacher_id + key(d, p))) && !(u.room && taken.has('r' + low(u.room) + key(d, p)));
  const units = needs.flatMap(x => Array.from({ length: Math.max(0, x.per_week - own.filter(l => low(l.subject) === low(x.subject)).length) }, () => ({ subject: x.subject, teacher_id: x.teacher_id || null, room: x.room || '' })));
  const kept = new Set(own.map(l => key(l.day, l.period))), slots = days.flatMap(d => Array.from({ length: n }, (_, i) => [d, i + 1])).filter(([d, p]) => !kept.has(key(d, p)));
  const cost = at => { let c = 0; const all = own.concat(units.map((u, i) => at[i] == null ? null : { ...u, day: slots[at[i]][0], period: slots[at[i]][1] }).filter(Boolean));
    days.forEach(d => { const l = all.filter(x => x.day === d), seen = {}; l.forEach(x => { const s = low(x.subject); if (seen[s]) c += 10 * seen[s]; seen[s] = (seen[s] || 0) + 1; }); if (l.length) c += 3 * (Math.max(...l.map(x => x.period)) - l.length); });
    return c; };
  let best = null;
  for (let t = 0; t < tries && !(best && !best.left && !best.cost); t++) {
    const at = units.map(() => null), who = slots.map(() => null), order = mix(units.map((_, i) => i)), prefer = mix(slots.map((_, i) => i)).sort((a, b) => slots[a][1] - slots[b][1]);
    const sameDay = (i, s) => own.some(l => l.day === slots[s][0] && low(l.subject) === low(units[i].subject)) || units.some((u, j) => at[j] != null && slots[at[j]][0] === slots[s][0] && low(u.subject) === low(units[i].subject));
    const put = (i, s) => { at[i] = s; who[s] = i; };
    order.forEach(i => { const s = prefer.find(x => who[x] == null && free(units[i], ...slots[x]) && !sameDay(i, x)); if (s != null) put(i, s); });
    const push = (i, seen) => { for (const s of prefer) { if (seen.has(s) || !free(units[i], ...slots[s])) continue; seen.add(s); if (who[s] == null || push(who[s], seen)) { put(i, s); return true; } } return false; };
    order.forEach(i => { if (at[i] == null) push(i, new Set()); });
    let c = cost(at);
    for (let k = 0; k < 250 && c; k++) {   // two lessons change places, or one moves to an empty time, when that makes a better week
      const i = Math.floor(Math.random() * units.length), s = Math.floor(Math.random() * slots.length), a = at[i], j = who[s];
      if (a == null || a === s || !free(units[i], ...slots[s]) || (j != null && !free(units[j], ...slots[a]))) continue;
      put(i, s); who[a] = j; if (j != null) at[j] = a;
      const v = cost(at); if (v <= c) c = v; else { put(i, a); who[s] = j; if (j != null) at[j] = s; }
    }
    const left = at.filter(x => x == null).length; if (!best || left < best.left || (left === best.left && c < best.cost)) best = { left, cost: c, at: at.slice() };
  }
  if (!best) return { lessons: own, left: [] };
  return { lessons: own.concat(units.flatMap((u, i) => best.at[i] == null ? [] : [{ ...u, day: slots[best.at[i]][0], period: slots[best.at[i]][1] }])), left: units.filter((_, i) => best.at[i] == null).map(u => u.subject) };
};
// sections: [{ id, needs, keep }]; all: every lesson of the school. A section filled first can block another, so several orders are tried.
const fillWeek = (days, n, sections, all) => {
  const ids = sections.map(s => s.id), fixed = all.filter(l => !ids.includes(l.section_id)); let best = null;
  for (let t = 0; t < (sections.length > 1 ? 10 : 1) && !(best && !best.left.length); t++) {
    const own = Object.fromEntries(sections.map(s => [s.id, s.keep ? all.filter(l => l.section_id === s.id) : []])), out = {}, left = [];
    mix(sections.slice()).forEach(s => { const others = fixed.concat(...ids.filter(i => i !== s.id).map(i => out[i] || own[i])), r = fillOne(days, n, s.needs, own[s.id], others, sections.length > 1 ? 6 : 40);
      out[s.id] = r.lessons.map(l => ({ ...l, section_id: s.id })); r.left.forEach(subject => left.push({ section_id: s.id, subject })); });
    if (!best || left.length < best.left.length) best = { out, left };
  }
  return best;
};
STEM.fillWeek = fillWeek;

/* ---------- LIVE ---------- */
const live = s => {
  const call = async (name, args) => { try { return await s._space.rpc(name, args); } catch (e) { if (/PGRST20[25]|42P01|42883|does not exist|schema cache|could not find/i.test(String(e && (e.code || '')) + ' ' + String(e && e.message))) throw new Error(NOT_READY); throw e; } };
  return {
    schoolTimetable: sid => call('school_timetable', { p_school: sid }), myTimetable: child => call('my_timetable', { p_child: child || null }),
    saveSchoolDay: (sid, days, periods) => call('save_school_day', { p_school: sid, p_days: days, p_periods: periods }),
    saveTimetable: (sid, sections) => call('save_timetable', { p_school: sid, p_sections: sections }), saveTimetableNeeds: (section, needs) => call('save_timetable_needs', { p_section: section, p_needs: needs })
  };
};
/* ---------- DEMO: this browser copies the rules ---------- */
const demo = s => {
  const { db, save, schoolOf, staffIn } = s._space, me = () => s._space.me() || {}, U = id => db().users.find(u => u.id === id) || {};
  const run = f => { try { const v = f(); save(); return Promise.resolve(v === undefined ? undefined : JSON.parse(JSON.stringify(v))); } catch (e) { return Promise.reject(e); } };
  const teaches = (id, sid) => ['teacher', 'admin'].includes(U(id).role) && schoolOf(U(id)) === sid;
  const T = () => { const d = db(); ['school_sections', 'section_members', 'guardianships', 'school_events', 'memberships', 'class_members'].forEach(k => { d[k] = d[k] || []; });
    if (!d.school_days) { d.school_days = []; d.timetable_lessons = []; d.timetable_needs = [];   // the demo schools start with a week, so the pages have something to show
      (d.schools || []).filter(x => x.is_demo).forEach(x => { const staff = d.users.filter(u => u.role === 'teacher' && schoolOf(u) === x.id), boss = staff.find(u => d.memberships.some(m => m.user_id === u.id && m.school_id === x.id && m.role === 'school_admin')), t = staff.find(u => u !== boss), secs = d.school_sections.filter(y => y.school_id === x.id && !y.archived);
        const periods = [['08:30', '09:15'], ['09:15', '10:00'], ['10:00', '10:45'], ['11:05', '11:50'], ['11:50', '12:35'], ['12:35', '13:20']].map(([from, to]) => ({ from, to })), days = [1, 2, 3, 4, 5];
        d.school_days.push({ school_id: x.id, days, periods });
        const needs = [['Mathematics', boss, 5, ''], ['Physics', t, 4, 'Lab 1'], ['Chemistry', null, 4, ''], ['Biology', null, 4, ''], ['English', null, 5, ''], ['History', null, 3, '']].map(([subject, w, per_week, room]) => ({ subject, teacher_id: w ? w.id : null, room, per_week }));
        secs.forEach(y => needs.forEach((n, i) => d.timetable_needs.push({ ...n, section_id: y.id, position: i })));
        if (secs.length) Object.values(fillWeek(days, periods.length, secs.map(y => ({ id: y.id, needs })), []).out).forEach(l => l.forEach(z => d.timetable_lessons.push({ ...z, school_id: x.id }))); }); }
    d.timetable_lessons.concat(d.timetable_needs).forEach(l => { const sec = d.school_sections.find(y => y.id === l.section_id); if (l.teacher_id && (!sec || !teaches(l.teacher_id, sec.school_id))) l.teacher_id = null; });
    d.timetable_lessons = d.timetable_lessons.filter(l => d.school_sections.some(y => y.id === l.section_id));
    return d; };
  const admin = sid => { if (!(me().role === 'admin' || (me().role === 'teacher' && !!sid && schoolOf(me()) === sid && T().memberships.some(m => m.user_id === me().id && m.school_id === sid && m.role === 'school_admin')))) throw new Error('Only the school\'s admins can change the timetable'); };
  const open = d => new Set(d.school_sections.filter(x => !x.archived).map(x => x.id)), dayOf = sid => T().school_days.find(x => x.school_id === sid), audit = (...a) => STEM.demoAudit && STEM.demoAudit(...a);
  return {
    schoolTimetable: sid => run(() => { if (!staffIn(sid)) throw new Error('Only the staff of the school can see this'); const d = T(), x = dayOf(sid) || {}, on = open(d), pick = ({ section_id, day, period, subject, teacher_id, room }) => ({ section_id, day, period, subject, teacher_id, room }); let can = true; try { admin(sid); } catch (e) { can = false; }
      return { days: x.days || null, periods: x.periods || null, sections: d.school_sections.filter(y => y.school_id === sid && !y.archived).map(({ id, name, grade }) => ({ id, name, grade })).sort((a, b) => String(a.grade).localeCompare(String(b.grade)) || a.name.localeCompare(b.name)),
        teachers: d.users.filter(u => teaches(u.id, sid)).map(u => ({ id: u.id, name: u.full_name })).sort((a, b) => a.name.localeCompare(b.name)), lessons: d.timetable_lessons.filter(l => l.school_id === sid && on.has(l.section_id)).map(pick),
        needs: can ? d.timetable_needs.filter(n => on.has(n.section_id) && d.school_sections.find(y => y.id === n.section_id).school_id === sid).sort((a, b) => a.position - b.position).map(({ position, ...n }) => n) : null }; }),
    myTimetable: child => run(() => { const d = T(), who = U(child || me().id); if (who.id !== me().id && !d.guardianships.some(g => g.guardian_id === me().id && g.student_id === who.id && g.status === 'active')) throw new Error('Only a linked parent can see this');
      const m = who.role === 'student' && d.section_members.find(y => y.user_id === who.id && open(d).has(y.section_id)), sec = m && d.school_sections.find(y => y.id === m.section_id), sid = who.role === 'student' ? sec && sec.school_id : ['teacher', 'admin'].includes(who.role) ? schoolOf(who) : null, x = sid && dayOf(sid); if (!x) return null;
      const near = n => new Date(Date.now() + n * 864e5).toISOString().slice(0, 10), cls = l => { if (who.id !== me().id) return null; const kids = sec ? [who.id] : d.section_members.filter(y => y.section_id === l.section_id).map(y => y.user_id), c = (d.classes || []).filter(c => !c.archived && c.owner_id === l.teacher_id && c.school_id === sid && d.class_members.some(y => y.class_id === c.id && y.role === 'student' && kids.includes(y.user_id))); return c.length === 1 ? c[0].id : null; };
      return { days: x.days, periods: x.periods, section: sec ? sec.name : null, holidays: d.school_events.filter(e => e.school_id === sid && e.kind === 'holiday' && (e.ends_on || e.starts_on) >= near(-1) && e.starts_on <= near(14)).map(e => ({ title: e.title, from: e.starts_on, to: e.ends_on || e.starts_on })),
        lessons: d.timetable_lessons.filter(l => open(d).has(l.section_id) && (sec ? l.section_id === sec.id : l.school_id === sid && l.teacher_id === who.id)).sort((a, b) => a.day - b.day || a.period - b.period).map(l => ({ day: l.day, period: l.period, subject: l.subject, room: l.room, with: sec ? U(l.teacher_id).full_name || null : d.school_sections.find(y => y.id === l.section_id).name, class_id: cls(l) })) }; }),
    saveSchoolDay: (sid, days, periods) => run(() => { admin(sid); const d = T(), on = [...new Set(days)].filter(x => x >= 1 && x <= 7).sort(); if (!on.length) throw new Error('Choose at least one day'); if (!periods || !periods.length || periods.length > 14) throw new Error('A day has 1 to 14 lessons');
      let last = '00:00'; periods.forEach(p => { if (!/^([01]\d|2[0-3]):[0-5]\d$/.test(p.from) || !/^([01]\d|2[0-3]):[0-5]\d$/.test(p.to) || p.from >= p.to || p.from < last) throw new Error('The times of the lessons must follow each other'); last = p.to; });
      if (d.timetable_lessons.some(l => l.school_id === sid && (l.period > periods.length || !on.includes(l.day)))) throw new Error('There are lessons on a day or at a time you are removing. Move them first.');
      d.school_days = d.school_days.filter(x => x.school_id !== sid).concat({ school_id: sid, days: on, periods: periods.map(({ from, to }) => ({ from, to })) }); audit('timetable.day', 'school', sid, { lessons: periods.length }, sid); }),
    saveTimetable: (sid, sections) => run(() => { admin(sid); const d = T(), x = dayOf(sid), ids = (sections || []).map(y => y.section_id); if (!x) throw new Error('Set the days and times of the school first'); if (!ids.length) throw new Error('Choose a section');
      if (ids.some(i => !d.school_sections.some(y => y.id === i && y.school_id === sid))) throw new Error('That section belongs to another school');
      const put = sections.flatMap(y => (y.lessons || []).map(l => ({ school_id: sid, section_id: y.section_id, day: +l.day, period: +l.period, subject: String(l.subject || '').trim().slice(0, 60), teacher_id: l.teacher_id || null, room: String(l.room || '').trim().slice(0, 30) }))), all = d.timetable_lessons.filter(l => !ids.includes(l.section_id)).concat(put), here = all.filter(l => l.school_id === sid);
      if (put.some(l => !l.subject)) throw new Error('Write the subject'); if (put.some(l => !x.days.includes(l.day) || l.period < 1 || l.period > x.periods.length)) throw new Error('A lesson is outside the days and times of the school'); if (put.some(l => l.teacher_id && !teaches(l.teacher_id, sid))) throw new Error('The teacher must be a teacher of this school');
      const twice = f => { const seen = new Set(); return here.some(l => { const k = f(l); if (!k) return false; const v = k + key(l.day, l.period); if (seen.has(v)) return true; seen.add(v); return false; }); };
      if (twice(l => l.section_id)) throw new Error('A section has two lessons at the same time'); if (twice(l => l.teacher_id)) throw new Error('A teacher would be in two sections at the same time'); if (twice(l => low(l.room))) throw new Error('A room would be used twice at the same time');
      d.timetable_lessons = all; audit('timetable.save', 'school', sid, { sections: ids.length, lessons: put.length }, sid); return put.length; }),
    saveTimetableNeeds: (section, needs) => run(() => { const d = T(), x = d.school_sections.find(y => y.id === section); admin(x && x.school_id); if (needs.length > 40) throw new Error('A section has at most 40 subjects'); if (needs.some(n => n.teacher_id && !teaches(n.teacher_id, x.school_id))) throw new Error('The teacher must be a teacher of this school');
      d.timetable_needs = d.timetable_needs.filter(n => n.section_id !== section).concat(needs.map((n, i) => ({ section_id: section, subject: String(n.subject).trim().slice(0, 60), teacher_id: n.teacher_id || null, room: String(n.room || '').trim().slice(0, 30), per_week: +n.per_week, position: i }))); })
  };
};
const store = () => { const s = STEM.store; if (!s.schoolTimetable) Object.assign(s, (s.mode === 'live' ? live : demo)(s)); return s; };
STEM.timetableStore = store;

/* ---------- the look ---------- */
const css = document.createElement('style'); css.textContent = `
.ttg{--ttc:light-dark(#1d4ed8,#8fb0ff)}.ttg{width:100%;border-collapse:separate;border-spacing:0;table-layout:fixed}.ttg th{font-size:14px;font-weight:600;text-align:start;padding:8px 10px}.ttg thead th{border-bottom:1px solid var(--line)}.ttg thead th.now{color:var(--ttc);box-shadow:inset 0 -3px var(--ttc)}
.ttg tbody th{width:86px;font-weight:500;color:var(--mut);vertical-align:top;font-variant-numeric:tabular-nums;font-size:13px;line-height:1.5}.ttg thead th:first-child{width:86px}
.ttg td{padding:3px;vertical-align:top;height:66px;border-bottom:1px solid var(--line)}.ttg tbody th{border-bottom:1px solid var(--line)}.ttg tr.gap td{height:auto;padding:4px 10px;font-size:13px;color:var(--mut);background:var(--soft,rgba(127,140,160,.08))}
.ttl{display:block;width:100%;height:100%;min-height:60px;box-sizing:border-box;padding:8px 10px;border:0;border-radius:8px;background:color-mix(in srgb,var(--ttc) 9%,transparent);color:var(--ink,inherit);font:inherit;font-size:14px;line-height:1.35;text-align:start;text-decoration:none;overflow-wrap:anywhere}
.ttl b{display:block;font-weight:600}.ttl small{display:block;color:var(--mut);font-size:13px}button.ttl,.ttadd{cursor:pointer}button.ttl:hover,a.ttl:hover{background:color-mix(in srgb,var(--ttc) 17%,transparent)}.ttl.on{box-shadow:inset 0 0 0 2px var(--ttc)}
.ttadd{display:block;width:100%;min-height:60px;border:1px dashed transparent;border-radius:8px;background:none;color:var(--mut);font:inherit;font-size:20px}.ttadd:hover,.ttadd:focus-visible{border-color:var(--mut)}
.ttdays{display:none;gap:4px;margin:0 0 8px}.ttdays button{flex:1;min-width:0;min-height:44px;border:1px solid var(--line);border-radius:8px;background:none;color:inherit;font:inherit;font-size:14px;cursor:pointer}.ttdays button[aria-pressed=true]{background:var(--brand);border-color:var(--brand);color:#fff}
.ttrows{list-style:none;margin:0;padding:0}.ttrows li{display:grid;grid-template-columns:104px 1fr auto;gap:4px 14px;align-items:center;padding:10px 4px;min-height:44px;box-sizing:border-box}.ttrows li+li{border-top:1px solid var(--line)}.ttrows time{color:var(--mut);font-variant-numeric:tabular-nums;font-size:14px}.ttrows small{color:var(--mut);display:block}
.ttneeds{width:100%;border-collapse:collapse}.ttneeds th{font-size:13px;font-weight:600;color:var(--mut);text-align:start;padding:4px}.ttneeds td{padding:4px}.ttneeds input,.ttneeds select{width:100%;min-width:0;box-sizing:border-box}.ttneeds td:nth-child(4){width:92px}.ttneeds td:nth-child(3){width:18%}.ttneeds td:last-child{width:48px}
.tttimes{display:grid;grid-template-columns:repeat(auto-fill,minmax(230px,1fr));gap:8px 18px}.tttimes div{display:flex;gap:8px;align-items:center}.tttimes span{min-width:22px;color:var(--mut)}.tttimes input{flex:1;min-width:0}.ttck{display:flex;flex-wrap:wrap;gap:6px 14px;border:0;margin:0;padding:0}.ttck legend{font-weight:600;padding:0 0 4px}.ttck label{display:inline-flex;gap:6px;align-items:center;min-height:36px}
.ttopt{display:flex!important;gap:8px;align-items:center;min-height:36px}.ttopt input{width:auto}.ttquick{display:grid;align-items:end;grid-template-columns:repeat(auto-fill,minmax(130px,1fr));gap:10px}.ttpair{display:grid;grid-template-columns:1fr 1fr;gap:10px}
@media(max-width:720px){.ttdays{display:flex}.ttg [data-d]{display:none}${[1, 2, 3, 4, 5, 6, 7].map(d => `.ttg[data-day="${d}"] [data-d="${d}"]`).join()}{display:block}.ttg thead{display:none}.ttg,.ttg tbody{display:block}.ttg tr{display:grid;grid-template-columns:76px minmax(0,1fr);border-bottom:1px solid var(--line)}.ttg tbody th{width:auto;border:0}.ttg td{height:auto;border:0}.ttg tr.gap td{grid-column:1/-1}
.ttneeds,.ttneeds tbody,.ttneeds td{display:block;width:auto!important}.ttneeds thead{display:none}.ttneeds tr{display:grid;grid-template-columns:1fr 1fr 48px;gap:2px;padding:8px 0;border-bottom:1px solid var(--line)}.ttneeds td:nth-child(1),.ttneeds td:nth-child(2){grid-column:1/-1}.ttneeds .btn{min-height:44px}}
.ttprint table{width:100%;border-collapse:collapse;font-size:12px}.ttprint th,.ttprint td{border:1px solid #888;padding:6px;text-align:start;vertical-align:top}.ttprint small{display:block}`;
document.head.appendChild(css);

/* ---------- a week ---------- */
const dow = (d = new Date()) => (d.getDay() + 6) % 7 + 1, iso = d => new Date(d - d.getTimezoneOffset() * 6e4).toISOString().slice(0, 10), clock = () => new Date().toTimeString().slice(0, 5);
const OM = ['Wiixata', 'Qibxata', 'Roobii', 'Kamiisa', 'Jimaata', 'Sanbata', 'Dilbata'];   // browsers do not know the days in Afaan Oromoo
const dayName = (n, weekday = 'long') => STEM.i18n.lang === 'om' ? (weekday === 'short' ? OM[n - 1].slice(0, 3) : OM[n - 1]) : new Date(2024, 0, n).toLocaleDateString(STEM.fmt.loc(), { weekday });   // 1 January 2024 was a Monday
const lessonHtml = l => `<b>${E(l.subject)}</b>${l.with ? `<small>${E(l.with)}</small>` : ''}${l.room ? `<small>${E(l.room)}</small>` : ''}`;
const gapBefore = (t, i) => i && t.periods[i].from > t.periods[i - 1].to;
const grid = (t, lessons, edit) => {
  const now = dow(), time = clock(), at = {}; lessons.forEach(l => { at[key(l.day, l.period)] = l; });
  const cell = (d, p) => { const l = at[key(d, p)], x = t.periods[p - 1], on = d === now && x.from <= time && time < x.to ? ' on' : '';
    if (edit) return l ? `<button class="ttl${on}" data-at="${key(d, p)}">${lessonHtml(l)}</button>` : `<button class="ttadd" data-at="${key(d, p)}" aria-label="Add a lesson">+</button>`;
    return !l ? '' : l.class_id ? `<a class="ttl${on}" href="#class-${E(l.class_id)}">${lessonHtml(l)}</a>` : `<div class="ttl${on}">${lessonHtml(l)}</div>`; };
  const show = t.days.includes(now) ? now : t.days[0];
  return `<div class="ttdays">${t.days.map(d => `<button type="button" data-day="${d}" aria-pressed="${d === show}" aria-label="${E(dayName(d))}">${E(dayName(d, 'short'))}</button>`).join('')}</div>
    <table class="ttg" data-day="${show}"><thead><tr><th scope="col">Time</th>${t.days.map(d => `<th scope="col" data-d="${d}" class="${d === now ? 'now' : ''}">${E(dayName(d))}</th>`).join('')}</tr></thead><tbody>${t.periods.map((p, i) => `${gapBefore(t, i) ? `<tr class="gap"><td colspan="${t.days.length + 1}">Break</td></tr>` : ''}<tr><th scope="row">${E(p.from)}<br>${E(p.to)}</th>${t.days.map(d => `<td data-d="${d}">${cell(d, i + 1)}</td>`).join('')}</tr>`).join('')}</tbody></table>`;
};
const wireDays = el => el.querySelectorAll('.ttdays button').forEach(b => b.onclick = () => { el.querySelector('.ttg').dataset.day = b.dataset.day; el.querySelectorAll('.ttdays button').forEach(x => x.setAttribute('aria-pressed', x === b)); });
const print = (t, lessons, title) => { const at = {}; lessons.forEach(l => { at[key(l.day, l.period)] = l; });
  K().printSheet(`<div class="ttprint"><h2>${E(title)}</h2><p>${E((STEM.state.mySchool || {}).name || '')}</p><table><thead><tr><th>Time</th>${t.days.map(d => `<th>${E(dayName(d))}</th>`).join('')}</tr></thead><tbody>${t.periods.map((p, i) => `<tr><th>${E(p.from)}–${E(p.to)}</th>${t.days.map(d => `<td>${at[key(d, i + 1)] ? lessonHtml(at[key(d, i + 1)]) : ''}</td>`).join('')}</tr>`).join('')}</tbody></table></div>`); };
const NONE = 'The school has not made its timetable yet.';

/* ---------- today, for the home page ---------- */
const holidayOn = (t, day) => (t.holidays || []).find(h => h.from <= day && h.to >= day);
STEM.lessonsToday = async (box, child) => {
  const t = await store().myTimetable(child || null); if (!t || !t.lessons.length || !box.isConnected) return;
  const time = clock(), d = new Date(), off = holidayOn(t, iso(d)); let n = 0, list = [];
  for (; n < 15; n++) { const x = new Date(d); x.setDate(d.getDate() + n); list = holidayOn(t, iso(x)) ? [] : t.lessons.filter(l => l.day === dow(x)); if (list.length && (n || t.periods[list[list.length - 1].period - 1].to > time)) break; }
  if (n === 15) return;
  const next = !n && list.find(l => t.periods[l.period - 1].from > time);
  box.innerHTML = D.panel(!n ? 'Today’s lessons' : n === 1 ? 'Tomorrow’s lessons' : E(dayName(list[0].day)), `${off ? `<p class="muted"><span>No school today:</span> <span>${E(off.title)}</span></p>` : ''}<ul class="ttrows">${(n ? list : list.filter(l => t.periods[l.period - 1].to > time)).slice(0, 3).map(l => { const p = t.periods[l.period - 1], on = !n && p.from <= time && time < p.to;
    return `<li><time>${E(p.from)}–${E(p.to)}</time><div>${l.class_id ? `<a href="#class-${E(l.class_id)}"><b>${E(l.subject)}</b></a>` : `<b>${E(l.subject)}</b>`}<small>${[l.with, l.room].filter(Boolean).map(E).join(', ')}</small></div>${on ? D.chip('Now', 'green') : l === next ? D.chip('Next') : '<span></span>'}</li>`; }).join('')}</ul>`, child ? '' : '<a href="#my/school/timetable">Whole week</a>');
};
STEM.childWeek = async (box, child) => { const t = await store().myTimetable(child); if (!t || !t.lessons.length || !box.isConnected) return; box.innerHTML = D.panel('Timetable', grid(t, t.lessons)); wireDays(box); };

/* ---------- the windows of the admin ---------- */
const names = d => Object.fromEntries(d.teachers.map(t => [t.id, t.name])), secName = (d, id) => (d.sections.find(s => s.id === id) || {}).name || '';
const teacherOpts = (d, sel, busy = {}) => `<option value="">No teacher yet</option>${d.teachers.map(t => `<option value="${E(t.id)}" ${t.id === sel ? 'selected' : ''} ${busy[t.id] ? 'disabled' : ''}>${E(t.name)}${busy[t.id] ? ` (${E(busy[t.id])})` : ''}</option>`).join('')}`;
const subjects = d => [...new Set(d.needs.concat(d.lessons).map(x => x.subject))].sort();
const editLesson = (sc, d, sec, at) => {
  const [day, period] = at.split(':').map(Number), l = d.lessons.find(x => x.section_id === sec.id && x.day === day && x.period === period), needs = d.needs.filter(n => n.section_id === sec.id);
  const put = async (f, change) => { const now = await store().schoolTimetable(sc.id), own = now.lessons.filter(x => x.section_id === sec.id); await store().saveTimetable(sc.id, [{ section_id: sec.id, lessons: change(own) }]); };   // from the newest week, so nobody's change is lost
  K().dialog(l ? 'Change the lesson' : 'Add a lesson', `<p class="muted">${E(sec.name)}</p><label>Subject<input name="subject" list="ttsub" required maxlength="60" value="${E(l ? l.subject : '')}"></label><datalist id="ttsub">${subjects(d).map(s => `<option value="${E(s)}">`).join('')}</datalist>
    <label>Teacher<select name="teacher"></select></label><label><span>Room</span> <small class="muted">(optional)</small><input name="room" maxlength="30" value="${E(l ? l.room : '')}"></label>
    <div class="ttpair"><label>Day<select name="day">${d.days.map(x => `<option value="${x}" ${x === day ? 'selected' : ''}>${E(dayName(x))}</option>`).join('')}</select></label><label>Time<select name="period">${d.periods.map((p, i) => `<option value="${i + 1}" ${i + 1 === period ? 'selected' : ''}>${E(p.from)}–${E(p.to)}</option>`).join('')}</select></label></div>
    <p class="note swap" hidden></p>${l ? '<button type="button" class="btn ghost sm rm" style="justify-self:start">Remove this lesson</button>' : ''}`, 'Save', {
    onOpen(f, m) {
      const e = f.elements, sync = who => { const D2 = +e.day.value, P2 = +e.period.value, busy = {}; d.lessons.forEach(x => { if (x.section_id !== sec.id && x.teacher_id && x.day === D2 && x.period === P2) busy[x.teacher_id] = secName(d, x.section_id); });
        e.teacher.innerHTML = teacherOpts(d, who, busy); const o = d.lessons.find(x => x.section_id === sec.id && x.day === D2 && x.period === P2 && x !== l), s = f.querySelector('.swap'); s.hidden = !o; s.innerHTML = o ? (l ? `<span>These two lessons change places:</span> <b>${E(o.subject)}</b>` : `<span>This takes the place of:</span> <b>${E(o.subject)}</b>`) : ''; };
      sync(l ? l.teacher_id : ''); e.day.onchange = e.period.onchange = () => sync(e.teacher.value);
      e.subject.onchange = () => { const n = needs.find(x => low(x.subject) === low(e.subject.value)); if (n && !e.teacher.value) { sync(n.teacher_id); if (!e.room.value) e.room.value = n.room; } };
      const rm = f.querySelector('.rm'); if (rm) rm.onclick = async () => { rm.disabled = true; try { await put(f, own => own.filter(x => !(x.day === day && x.period === period))); m.close(); ui.toast('Removed'); STEM.route({ keepScroll: true }); } catch (er) { f.querySelector('.formmsg').textContent = ui.err(er); rm.disabled = false; } };
    },
    submit: f => put(f, own => { const e = f.elements, D2 = +e.day.value, P2 = +e.period.value, was = x => x.day === day && x.period === period, there = x => x.day === D2 && x.period === P2;
      const rest = own.filter(x => !was(x) && !there(x)), other = l && !(D2 === day && P2 === period) && own.find(there); if (other) rest.push({ ...other, day, period });
      return rest.concat({ subject: e.subject.value, teacher_id: e.teacher.value || null, room: e.room.value, day: D2, period: P2 }); }) });
};
const mins = t => +t.slice(0, 2) * 60 + +t.slice(3), hm = n => String(Math.floor(n / 60)).padStart(2, '0') + ':' + String(n % 60).padStart(2, '0');
const schoolTimes = (sc, d) => {
  const P = d.periods && d.periods.length ? d.periods : null, days = d.days || [1, 2, 3, 4, 5], gaps = P ? P.map((p, i) => i ? mins(p.from) - mins(P[i - 1].to) : 0).map((g, i) => [i, g]).filter(x => x[1] > 0) : [[3, 20]];
  const num = (name, label, v, min, max) => `<label>${label}<input type="number" name="${name}" min="${min}" max="${max}" value="${v}"></label>`;
  K().dialog('Days and times', `<fieldset class="ttck"><legend>The school is open on</legend>${[1, 2, 3, 4, 5, 6, 7].map(x => `<label><input type="checkbox" name="d" value="${x}" ${days.includes(x) ? 'checked' : ''}> <span>${E(dayName(x))}</span></label>`).join('')}</fieldset>
    <div class="ttquick"><label>First lesson at<input type="time" name="start" value="${P ? P[0].from : '08:30'}"></label>${num('count', 'Lessons a day', P ? P.length : 6, 1, 14)}${num('len', 'Minutes a lesson', P ? mins(P[0].to) - mins(P[0].from) : 45, 10, 180)}${num('after', 'Break after lesson', (gaps[0] || [''])[0], 0, 13)}${num('gap', 'Minutes of break', (gaps[0] || [0, 20])[1], 0, 180)}${num('after2', 'Second break after', (gaps[1] || [''])[0], 0, 13)}${num('gap2', 'Minutes of break', (gaps[1] || [0, 30])[1], 0, 180)}</div>
    <p class="note">These numbers fill in the times below. You can also change each time by hand.</p><div class="tttimes"></div>`, 'Save', { wide: true,
    onOpen(f) { const box = f.querySelector('.tttimes'), show = l => { box.innerHTML = l.map((p, i) => `<div><span>${i + 1}</span><input type="time" class="a" value="${p.from}" required aria-label="From"><input type="time" class="b" value="${p.to}" required aria-label="Until"></div>`).join(''); };
      const make = () => { const e = f.elements, v = n => Math.max(0, +e[n].value || 0), out = []; let at = mins(e.start.value || '08:30'); for (let i = 1; i <= Math.min(14, Math.max(1, v('count'))) && at + v('len') < 1440; i++) { out.push({ from: hm(at), to: hm(at + Math.max(5, v('len'))) }); at += Math.max(5, v('len')) + (v('after') === i ? v('gap') : 0) + (v('after2') === i ? v('gap2') : 0); } show(out); };
      if (P) show(P); else make(); f.querySelectorAll('.ttquick input').forEach(x => x.oninput = make); },
    submit: f => store().saveSchoolDay(sc.id, [...f.querySelectorAll('[name=d]:checked')].map(x => +x.value), [...f.querySelectorAll('.tttimes div')].map(x => ({ from: x.querySelector('.a').value, to: x.querySelector('.b').value }))) });
};
const fill = (sc, d, sec) => {
  const mine = d.needs.filter(n => n.section_id === sec.id), like = d.sections.find(s => s.id !== sec.id && s.grade === sec.grade && d.needs.some(n => n.section_id === s.id)), start = mine.length ? mine : like ? d.needs.filter(n => n.section_id === like.id) : [];
  const row = (n = {}) => `<tr><td><input class="s" list="ttsub2" maxlength="60" placeholder="Subject" aria-label="Subject" value="${E(n.subject || '')}"></td><td><select class="t" aria-label="Teacher">${teacherOpts(d, n.teacher_id)}</select></td><td><input class="r" maxlength="30" placeholder="Room" aria-label="Room" value="${E(n.room || '')}"></td><td><input class="n" type="number" min="1" max="20" aria-label="Lessons a week" value="${n.per_week || 4}"></td><td><button type="button" class="btn ghost sm del" aria-label="Remove">×</button></td></tr>`;
  const room = d.days.length * d.periods.length, others = d.sections.filter(s => s.id !== sec.id && d.needs.some(n => n.section_id === s.id));
  const m = ui.modal(`<h3>Fill the week</h3><form class="stackform dlg"><p class="muted"><span>What this section learns each week:</span> <b>${E(sec.name)}</b></p><datalist id="ttsub2">${subjects(d).map(s => `<option value="${E(s)}">`).join('')}</datalist>
    <table class="ttneeds"><thead><tr><th>Subject</th><th>Teacher</th><th>Room</th><th>Lessons a week</th><th></th></tr></thead><tbody>${(start.length ? start : [{}, {}, {}, {}]).map(row).join('')}</tbody></table><div class="row between"><button type="button" class="btn ghost sm add">Add a subject</button><span class="muted sum"></span></div>
    <label class="ttopt"><input type="checkbox" name="over"> <span>Move the lessons already placed too</span></label>${others.length ? `<label class="ttopt"><input type="checkbox" name="all"> <span>Fill the other sections as well</span></label>` : ''}<p class="note">No teacher and no room is used twice at the same time.</p><p class="formmsg" aria-live="polite"></p><div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">Fill the week</button></div></form>`, { wide: true });
  const f = m.el.querySelector('form'), body = f.querySelector('tbody'), msg = f.querySelector('.formmsg'), ok = f.querySelector('.btn.y');
  const read = () => [...body.rows].map(r => ({ subject: r.querySelector('.s').value.trim(), teacher_id: r.querySelector('.t').value || null, room: r.querySelector('.r').value.trim(), per_week: Math.min(20, Math.max(1, +r.querySelector('.n').value || 1)) })).filter(n => n.subject);
  const sum = () => { const n = read().reduce((a, x) => a + x.per_week, 0); f.querySelector('.sum').textContent = `${n} of ${room} lessons`; return n; };
  body.oninput = sum; body.onclick = e => { const x = e.target.closest('.del'); if (x) { x.closest('tr').remove(); sum(); } }; f.querySelector('.add').onclick = () => { body.insertAdjacentHTML('beforeend', row()); body.lastElementChild.querySelector('.s').focus(); sum(); }; f.querySelector('.c').onclick = m.close; sum();
  f.onsubmit = async e => { e.preventDefault(); const needs = read(); if (!needs.length) { msg.textContent = 'Write at least one subject'; return; } if (sum() > room) { msg.textContent = 'These are more lessons than the week has.'; return; }
    ok.disabled = true; msg.textContent = 'Making the week…'; await new Promise(r => setTimeout(r, 30));
    try { await store().saveTimetableNeeds(sec.id, needs); const now = await store().schoolTimetable(sc.id), keep = !f.elements.over.checked, all = f.elements.all && f.elements.all.checked;
      const secs = (all ? now.sections : now.sections.filter(s => s.id === sec.id)).map(s => ({ id: s.id, keep, needs: now.needs.filter(n => n.section_id === s.id) })).filter(s => s.needs.length), r = fillWeek(now.days, now.periods.length, secs, now.lessons);
      await store().saveTimetable(sc.id, secs.map(s => ({ section_id: s.id, lessons: r.out[s.id].map(({ day, period, subject, teacher_id, room }) => ({ day, period, subject, teacher_id, room })) }))); m.close(); STEM.route({ keepScroll: true });
      if (!r.left.length) ui.toast('The week is ready'); else { const by = {}; r.left.forEach(x => { const k = secName(now, x.section_id) + ', ' + x.subject; by[k] = (by[k] || 0) + 1; });
        ui.modal(`<h3>Some lessons did not fit</h3><p>The rest of the week is saved. For these, the teacher or the room is already taken at every free time:</p><ul>${Object.entries(by).map(([k, n]) => `<li>${E(k)}: ${n}</li>`).join('')}</ul><p class="muted">Try another teacher or room, or let the lessons already placed move too.</p>`); }
    } catch (er) { msg.textContent = ui.err(er); ok.disabled = false; } };
};

/* ---------- the page ---------- */
STEM.schoolPages['school/timetable'] = async (el, u, rest = []) => {
  const student = u.role === 'student', head = (acts = '') => D.head('Timetable', student ? 'Your lessons, day by day.' : 'The week of every section, with its teachers and rooms.', acts), failed = e => { el.innerHTML = head() + D.empty(E(ui.err(e))); };
  if (student) {
    el.innerHTML = head() + ui.loading; let t; try { t = await store().myTimetable(); } catch (e) { return failed(e); }
    if (!t || !t.lessons.length) { el.innerHTML = head() + D.empty(NONE); return; }
    el.innerHTML = head(`<button class="btn ghost sm pr">Print</button>`) + D.panel(E(t.section), grid(t, t.lessons)); wireDays(el); el.querySelector('.pr').onclick = () => print(t, t.lessons, t.section); return;
  }
  const sc = K().needSchool(el); if (!sc) return; el.innerHTML = head() + ui.loading;
  let d; try { d = await store().schoolTimetable(sc.id); } catch (e) { return failed(e); } if (!el.isConnected) return;
  if (!d.days) { el.innerHTML = head() + D.empty(sc.admin ? 'Start with the days the school is open and the time of each lesson.' : NONE, sc.admin ? '<button class="btn y tm">Set the days and times</button>' : ''); const b = el.querySelector('.tm'); if (b) b.onclick = () => schoolTimes(sc, d); return; }
  if (!d.sections.length) { el.innerHTML = head() + D.empty('There are no sections yet.', sc.admin ? '<a class="btn y sm" href="#my/school/sections">Set up sections</a>' : ''); return; }
  const has = id => d.lessons.some(l => l.teacher_id === id), who = rest[0] || (has(u.id) && !sc.admin ? u.id : ''), T = d.teachers.find(t => t.id === who), sec = T ? null : d.sections.find(s => s.id === who) || d.sections[0], N = names(d);
  const lessons = d.lessons.filter(l => T ? l.teacher_id === T.id : l.section_id === sec.id).map(l => ({ ...l, with: T ? secName(d, l.section_id) : N[l.teacher_id] || '' })), edit = !!sc.admin && !!sec;
  const opt = (x, on) => `<option value="${E(x.id)}" ${on ? 'selected' : ''}>${E(x.name)}</option>`, teach = d.teachers.filter(t => has(t.id) || t === T);
  el.innerHTML = head(`<button class="btn ghost sm pr">Print</button>${sc.admin ? '<button class="btn ghost sm tm">Days and times</button>' : ''}${edit ? '<button class="btn y sm fl">Fill the week</button>' : ''}`) +
    `<div class="filters"><label class="fpick"><span>Week of</span> <select class="ps"><optgroup label="Sections">${d.sections.map(s => opt(s, s === sec)).join('')}</optgroup>${teach.length ? `<optgroup label="Teachers">${teach.map(t => opt(t, t === T)).join('')}</optgroup>` : ''}</select></label></div>` +
    D.panel(E((T || sec).name), lessons.length || edit ? grid(d, lessons, edit) : D.empty('No lessons yet.'), `<span class="muted">${lessons.length} lessons a week</span>`);
  wireDays(el); el.querySelector('.ps').onchange = e => { location.hash = '#my/school/timetable/' + e.target.value; }; el.querySelector('.pr').onclick = () => print(d, lessons, (T || sec).name);
  const on = (s, f) => { const b = el.querySelector(s); if (b) b.onclick = f; }; on('.tm', () => schoolTimes(sc, d)); on('.fl', () => fill(sc, d, sec));
  if (edit) el.querySelectorAll('[data-at]').forEach(b => b.onclick = () => editLesson(sc, d, sec, b.dataset.at));
};
})();
