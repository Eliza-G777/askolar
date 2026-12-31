/* The library page (#books), loaded by name with its own styles.
   What you were reading, one search, your grade and subject as buttons, one shelf at a time, and the lines you kept. */
(() => {
const style = document.createElement('style'); style.textContent = `
.bkbox{display:grid;gap:18px;min-width:0}
.bkgo{display:flex;gap:12px;overflow-x:auto;scrollbar-width:none;padding:2px;margin:-2px;scroll-snap-type:x proximity}.bkgo::-webkit-scrollbar{display:none}
:root .bkon,:root .bkown{flex:0 0 min(290px,82%);display:grid;grid-template-columns:52px minmax(0,1fr);gap:2px 12px;align-items:center;padding:12px;border:1px solid var(--line);border-radius:16px;background:var(--panel);box-shadow:none;color:var(--ink);font:inherit;text-align:start;cursor:pointer;scroll-snap-align:start}
.bkon:hover,.bkown:hover{border-color:var(--brand)}
.bkon>i,.bkown>i{grid-row:1/4;display:grid;place-items:center;width:52px;height:66px;border-radius:4px 9px 9px 4px;background:var(--sp,var(--brand));color:#fff;font-style:normal}
.bkon>i .ico,.bkown>i .ico{width:22px;height:22px}.bkown>i{background:color-mix(in srgb,var(--tint) 14%,var(--panel));color:var(--brand)}
.bkon b,.bkown b{font-size:15px;line-height:1.3;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden}.bkon small,.bkown small{color:var(--mut);font-size:13px}
.bkon u{height:5px;border-radius:9px;background:linear-gradient(var(--sp),var(--sp)) no-repeat 0/var(--w) 100%,var(--line)}
.bkfilter{display:grid;gap:12px;padding:14px;border:1px solid var(--line);border-radius:18px;background:var(--bg);min-width:0}
.bkfind{display:flex;flex-wrap:wrap;gap:10px}
.bkfind label{flex:1 1 240px;display:flex;align-items:center;gap:8px;min-height:46px;padding:0 12px;border:1px solid var(--line2);border-radius:12px;background:var(--panel)}
.bkfind label:focus-within{outline:2px solid var(--brand);outline-offset:1px}
.bkfind input{flex:1;min-width:0;border:0;outline:0;background:none;color:var(--ink);font:inherit;padding:8px 0}.bkfind label .ico{width:18px;height:18px;color:var(--mut)}
.bkfind select{flex:0 1 200px;min-height:46px;border:1px solid var(--line2);border-radius:12px;background:var(--panel);color:var(--ink);font:inherit;padding:0 10px}
.bkpick{display:flex;gap:8px;align-items:center;overflow-x:auto;scrollbar-width:none;padding:2px;margin:-2px}.bkpick::-webkit-scrollbar{display:none}
.bkpick>span{flex:none;font-weight:650;font-size:14px;color:var(--mut);min-width:58px}
:root .bkpick button{flex:none;display:inline-flex;align-items:center;gap:7px;min-height:42px;min-width:44px;justify-content:center;padding:0 14px;border:1px solid var(--line2);border-radius:99px;background:var(--panel);box-shadow:none;color:var(--ink);font:inherit;font-size:14.5px;font-weight:600;cursor:pointer}
.bkpick i{width:9px;height:9px;border-radius:50%;background:var(--sp)}
:root .bkpick button[aria-pressed=true]{border-color:var(--brand);background:color-mix(in srgb,var(--tint) 12%,var(--panel));color:var(--brand-ink)}
.bkkinds{display:flex;gap:4px;overflow-x:auto;scrollbar-width:none;border-bottom:1px solid var(--line)}.bkkinds::-webkit-scrollbar{display:none}
:root .bkkinds button{flex:none;display:flex;align-items:center;gap:7px;min-height:46px;padding:0 14px;border:0;border-bottom:3px solid transparent;border-radius:0;background:none;box-shadow:none;color:var(--mut);font:inherit;font-weight:650;font-size:15px;cursor:pointer}
:root .bkkinds button[aria-selected=true]{color:var(--ink);border-bottom-color:var(--brand)}.bkkinds small{font-weight:600;font-size:12.5px;opacity:.85}
.bkcount{margin:0;color:var(--mut);font-size:14.5px}
.bkall{display:grid;gap:24px;min-width:0}.bkall>p.empty{padding:28px;border:1px dashed var(--line);border-radius:14px;text-align:center;color:var(--mut)}
.bkshelf{display:grid;gap:22px;min-width:0}
.bksub{display:grid;gap:10px;min-width:0}.bksub h4{display:flex;align-items:center;gap:9px;margin:0;font-size:18px}.bksub h4 i{width:11px;height:11px;border-radius:4px;background:var(--sp)}.bksub h4 small{color:var(--mut);font-weight:500}
:root .bksub h4 button{margin-inline-start:auto;border:0;background:none;box-shadow:none;color:var(--brand-ink);font:inherit;font-weight:600;font-size:14.5px;min-height:40px;cursor:pointer}
.bkgrid{display:grid;grid-template-columns:repeat(auto-fill,minmax(150px,1fr));gap:16px 14px;margin:0;padding:0;list-style:none}
.bkline{display:flex;gap:14px;overflow-x:auto;scroll-snap-type:x proximity;margin:0 -2px;padding:4px 2px 12px;list-style:none;scrollbar-width:thin}
.bkline .bkrow{flex:0 0 158px;scroll-snap-align:start}
.bkgrid .bkrow,.bkline .bkrow{display:flex;flex-direction:column;gap:8px;min-width:0;padding:0;border:0!important;border-radius:0;background:none!important;box-shadow:none!important}
.bkcover{position:relative;display:flex;flex-direction:column;justify-content:space-between;width:100%;aspect-ratio:4/5;padding:13px 12px 12px 20px;border-radius:5px 12px 12px 5px;background:color-mix(in srgb,var(--sp) 78%,#0a1030);color:#fff;text-decoration:none;cursor:pointer;overflow:hidden;box-shadow:0 1px 2px rgba(16,24,60,.18);transition:transform .18s,box-shadow .18s}
.bkcover:before{content:"";position:absolute;inset:0 auto 0 0;width:9px;background:rgba(0,0,0,.24)}
.bkcover span{font-weight:700;font-size:15px;line-height:1.2}.bkcover strong{font-family:var(--font-head,inherit);font-size:46px;line-height:1}.bkcover strong.w{font-size:21px;line-height:1.15}
.bkcover em{font-style:normal;font-size:12.5px;font-weight:600}
.bkrow:hover .bkcover{transform:translateY(-3px);box-shadow:0 10px 22px rgba(16,24,60,.22)}
.bkmain{display:grid;gap:3px;min-width:0}.bkmain b{font-size:14.5px;line-height:1.3}.bkmain small{color:var(--mut);font-size:12.5px;line-height:1.4;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden}
.bkact{display:flex;flex-wrap:wrap;gap:6px;margin-top:auto}.bkact .btn{flex:1 1 auto;justify-content:center;white-space:normal}
.bkchips{display:flex;flex-wrap:wrap;gap:4px}.bkchips:empty{display:none}.bkchips em{font-style:normal;font-size:12px;padding:1px 8px;border-radius:99px;background:var(--surface);color:var(--ink)}
.bkchips em.amber{background:#fffbeb;color:#92400e}.bkchips em.bkshared,.bkchips em.green{background:#ecfdf5;color:#04664a}.bkchips em.red{background:#fef2f2;color:#b91c1c}
.bkpanel{padding:14px;border:1px dashed var(--line2);border-radius:16px}.bkpanel+.bkpanel{margin-top:12px}.bkpanel h3{margin:0 0 10px;font-size:17px}
.bkkept{display:grid;gap:10px;margin:0;padding:0;list-style:none}.bkkept li{display:grid;gap:8px;padding:14px 14px 10px;border:1px solid var(--line);border-inline-start:5px solid var(--sp);border-radius:8px 14px 14px 8px;background:var(--panel)}
.bkkept p{margin:0;font-size:16.5px;line-height:1.55}.bkkept small{color:var(--mut)}.bkkept div{display:flex;flex-wrap:wrap;gap:8px;align-items:center}
.bkgap{padding:0 .3em;border-radius:6px;border:1.5px dashed var(--brand);background:color-mix(in srgb,var(--tint) 10%,transparent);color:transparent}.bkgap.on{color:inherit;border-style:solid}
:root .bkgap{font:inherit;min-height:0;cursor:pointer;box-shadow:none}
.bkhow{display:flex;flex-wrap:wrap;gap:10px;align-items:center;justify-content:space-between}
@media(max-width:560px){#dyn .bkown small{display:none}:root .bkown{grid-template-columns:40px minmax(0,1fr);padding:9px 12px}.bkown>i{grid-row:auto;width:40px;height:40px;border-radius:10px}.bkbox{gap:14px}.bkgrid{grid-template-columns:repeat(2,minmax(0,1fr))}.bkfind label{flex-basis:150px}.bkfind select{flex:0 0 116px;padding:0 6px}.bkfilter{padding:12px;gap:10px}.bkpick>span{min-width:0}.bkline .bkrow{flex-basis:142px}}
@media(prefers-reduced-motion:reduce){.bkcover{transition:none}.bkrow:hover .bkcover{transform:none}}`;
document.head.append(style);
const ui = STEM.ui, { E } = ui, ico = STEM.ico, store = () => STEM.store, me = () => STEM.state.user;
const COUNTRY = { ET: 'Ethiopia', ALL: 'Free, for any country' };
const STATUS = { pending: ['Waiting for review', 'amber'], approved: ['Approved', 'green'], rejected: ['Not approved', 'red'] };
const ORDERS = { teacher: ['textbook', 'teacher_guide', 'exam', 'framework', 'guide'], other: ['textbook', 'exam', 'guide', 'teacher_guide', 'framework'] };
const HOW = { textbook: 'Student books, by subject and grade. Ministry books open the eLearn portal: choose the subject and the grade there.', teacher_guide: 'Guides that go with the textbooks, for teachers.', exam: 'National exam information and practice, including the Grade 12 exam.', framework: 'How the national curriculum is planned.', guide: 'Free study guides and tools from other publishers.' };
const KEY = () => 'askolarLibrary:' + ((me() || {}).id || 'guest'), gradeNo = g => parseInt(String(g), 10) || 99;
const memory = () => { try { return JSON.parse(localStorage.getItem('askRead:' + ((me() || {}).id || 'guest')) || '{}'); } catch (e) { return {}; } };
const saveMemory = m => { try { localStorage.setItem('askRead:' + ((me() || {}).id || 'guest'), JSON.stringify(m)); } catch (e) {} };

STEM.library = async (el, kit) => {
  const { SUBJECT, ORDER, KIND, SPINE, gradeName, inReader, shared, readerCode, deskCode } = kit;
  const u = me(), admin = !!u && u.role === 'admin', spine = s => SPINE[s] || SPINE.all, box = el.querySelector('.bkbox');
  let all = []; const load = async () => { try { all = await store().listBooks(); } catch (e) { all = STEM.BOOKS || []; } }; await load(); if (!box.isConnected) return;
  const open = b => !b.status || b.status === 'approved', countries = [...new Set(all.map(b => b.country))].filter(c => c !== 'ALL');
  const grades = [...new Set(all.map(b => b.grade))].filter(g => /^\d+$/.test(g)).sort((a, b) => a - b), subs = ORDER.filter(s => s !== 'all' && all.some(b => b.subject === s));
  const kinds = ORDERS[u && ['teacher', 'admin', 'school_admin'].includes(u.role) ? 'teacher' : 'other'];
  const st = { c: countries.includes('ET') ? 'ET' : countries[0] || '', k: 'textbook', s: '', g: '', q: '' };
  // a student starts at their own grade; what was chosen last wins
  const own = String((u && u.role === 'student' && u.grade) || '').match(/\d+/); if (own && grades.includes(own[0])) st.g = own[0];
  try { Object.assign(st, JSON.parse(sessionStorage.getItem(KEY()) || '{}')); } catch (e) {}
  st.q = ''; try { const want = sessionStorage.getItem('askolarFindBook'); if (want) { sessionStorage.removeItem('askolarFindBook'); Object.assign(st, { q: want, c: '', g: '', s: '' }); } } catch (e) {}
  const atGrade = b => !st.g || b.grade === st.g || b.grade === 'all' || (/^\d+-\d+$/.test(b.grade) && +b.grade.split('-')[0] <= +st.g && +st.g <= +b.grade.split('-')[1]);
  const fits = b => open(b) && (!st.c || b.country === st.c || b.country === 'ALL') && (!st.s || b.subject === st.s || b.subject === 'all') && atGrade(b) && (!st.q || (b.title + ' ' + (b.note || '')).toLowerCase().includes(st.q.trim().toLowerCase()));
  const lines = () => Object.entries(memory().books || {}).flatMap(([id, b]) => (b.kept || []).map((k, i) => ({ id, i, k, b }))).reverse();

  // books being read on this device (written by reader.js), newest first; one file from the device at most
  const going = Object.entries(memory().books || {}).filter(([, b]) => b.n && b.at).map(([id, b]) => ({ id, ...b })).sort((a, b) => b.at - a.at).filter(x => x.id.startsWith('device-') || all.some(b => b.id === x.id)).filter((x, i, l) => !x.id.startsWith('device-') || l.findIndex(y => y.id.startsWith('device-')) === i).slice(0, 4);
  box.innerHTML = `<div class="bkgo">${going.map(x => { const w = Math.round((+x.on || 1) / x.n * 100); return `<button type="button" class="bkon" data-on="${E(x.id.startsWith('device-') ? 'device' : x.id)}" style="--sp:${spine(x.subject)};--w:${w}%"><i>${ico('book')}</i><b data-noi18n>${E(x.title)}</b><small><span>Go on reading</span> · <span>Page</span> <span data-noi18n>${+x.on || 1} / ${+x.n}</span></small><u></u></button>`; }).join('')}
      <button type="button" class="bkown"><i>${ico('upload')}</i><b>Read a PDF from this device</b><small>One topic at a time, with help on any sentence</small></button></div>
    <div class="bkpanels"></div>
    <form class="bkfilter" role="search" aria-label="Find a book"><div class="bkfind"><label>${ico('search')}<input name="q" type="search" placeholder="Search a title or a word" aria-label="Search a title or a word" autocomplete="off"></label>${countries.length ? `<select name="c" aria-label="Country">${countries.map(c => `<option value="${c}">${E(COUNTRY[c] || c)}</option>`).join('')}<option value="">Every country</option></select>` : ''}</div>
      <div class="bkpick" data-of="g" role="group" aria-label="Grade"><span>Grade</span><button type="button" data-v="">All</button>${grades.map(g => `<button type="button" data-v="${g}" aria-label="Grade ${g}"><span data-noi18n>${g}</span></button>`).join('')}</div>
      <div class="bkpick" data-of="s" role="group" aria-label="Subject"><span>Subject</span><button type="button" data-v="">All</button>${subs.map(s => `<button type="button" data-v="${s}" style="--sp:${spine(s)}"><i></i><span>${E(SUBJECT[s])}</span></button>`).join('')}</div></form>
    <div class="bkkinds" role="tablist" aria-label="Shelves"></div><p class="bkcount" aria-live="polite"></p><div class="bkall"></div>
    <p class="note">${ico('shield')} Links go to the Ministry of Education and other publishers. If a link does not open, search the title on the publisher's site.</p>`;
  const f = box.querySelector('form'), $ = s => box.querySelector(s); f.elements.q.value = st.q; if (f.elements.c) f.elements.c.value = st.c;

  const card = b => { const read = inReader(b), g = /^\d+$/.test(b.grade), word = read ? 'Read here' : b.file_path || b.how === 'file' ? 'Open the PDF' : 'Open the site';
    const cover = `<span>${E(SUBJECT[b.subject] || b.subject)}</span><strong${g ? '' : ' class="w"'}>${g ? E(b.grade) : E(KIND[b.kind] || '')}</strong><em>${E(gradeName(b.grade))}</em>`;
    return `<li class="bkrow" data-id="${E(b.id)}" style="--sp:${spine(b.subject)}">${read || b.file_path ? `<div class="bkcover" data-act="${read ? 'read' : 'file'}" aria-hidden="true">${cover}</div>` : `<a class="bkcover" href="${E(b.url)}" target="_blank" rel="noopener noreferrer" tabindex="-1" aria-hidden="true">${cover}</a>`}
    <div class="bkmain"><b>${E(b.title)}</b><small>${E(b.source || '')}${b.note && b.how !== 'portal' ? ' · ' + E(b.note) : ''}${b.review_note ? ' · Team note: ' + E(b.review_note) : ''}</small>
    <span class="bkchips">${shared(b) ? '<em class="bkshared">Shared by a teacher</em>' : ''}${b.status && !open(b) ? `<em class="${(STATUS[b.status] || [])[1] || ''}">${E((STATUS[b.status] || [b.status])[0])}</em>` : ''}</span></div>
    <div class="bkact">${read ? '<button type="button" class="btn y sm bkread">Read here</button>' : ''}${b.file_path ? `<button type="button" class="btn ghost sm bkfile">Open the PDF</button>` : read && b.how === 'portal' ? '' : `<a class="btn ghost sm" href="${E(b.url)}" target="_blank" rel="noopener noreferrer">${E(read ? 'Open the PDF' : word)} ${ico('arrow')}</a>`}
    ${b.status === 'pending' && admin ? '<button type="button" class="btn sm bkok">Approve</button><button type="button" class="btn ghost sm bkno">Turn down</button>' : ''}
    ${admin && !shared(b) ? `<button type="button" class="btn ghost sm bklink">${read ? 'Change the PDF' : 'Add the PDF'}</button>` : ''}
    ${shared(b) && u && b.added_by === u.id ? '<button type="button" class="btn ghost sm bkback">Take back</button>' : ''}</div></li>`; };

  // a kept line with its longest word hidden: say it, then look
  const quiz = text => { const words = text.match(/[\p{L}\p{M}'-]{5,}/gu) || [], w = words.sort((a, b) => b.length - a.length)[0]; if (!w) return E(text); const i = text.indexOf(w);
    return E(text.slice(0, i)) + `<button type="button" class="bkgap" aria-label="Show the hidden word">${E(w)}</button>` + E(text.slice(i + w.length)); };
  let hide = false;
  const keptShelf = () => { const l = lines(); return `<section class="bkshelf" id="shelf-lines">${l.length ? `<div class="bkhow"><p class="bkcount">Sentences you kept while reading. Hide a word in each one and try to remember it.</p><button type="button" class="btn sm bkhide" aria-pressed="${hide}">${hide ? 'Show every word' : 'Test me'}</button></div>` : ''}
    <ul class="bkkept">${l.map(x => `<li style="--sp:${spine(x.b.subject)}"><p data-noi18n>${hide ? quiz(x.k.text) : E(x.k.text)}</p><small data-noi18n>${E(x.b.title)} ${x.k.p ? ' · ' + +x.k.p : ''}</small><div><button type="button" class="btn ghost sm" data-at="${E(x.id)}|${x.i}">${x.b.href ? 'Open the lesson' : 'Open in the book'}</button><button type="button" class="btn ghost sm" data-off="${E(x.id)}|${x.i}">Remove</button></div></li>`).join('')}</ul></section>`; };

  const draw = () => {
    try { sessionStorage.setItem(KEY(), JSON.stringify({ c: st.c, k: st.k, s: st.s, g: st.g })); } catch (e) {}
    box.querySelectorAll('.bkpick button').forEach(b => b.setAttribute('aria-pressed', String(st[b.parentNode.dataset.of] === b.dataset.v)));
    const list = all.filter(fits).sort((a, b) => ORDER.indexOf(a.subject) - ORDER.indexOf(b.subject) || gradeNo(a.grade) - gradeNo(b.grade) || (a.position || 0) - (b.position || 0));
    const n = Object.fromEntries(kinds.map(k => [k, list.filter(b => b.kind === k)])), kept = lines().length;
    let at = st.k; if (at !== 'lines' ? !(n[at] || []).length : !kept) at = kinds.find(k => n[k].length) || 'textbook';   // never an empty shelf when another has something
    $('.bkkinds').innerHTML = kinds.filter(k => n[k].length || k === at).map(k => `<button type="button" role="tab" data-go="${k}" aria-selected="${k === at}">${E(KIND[k])} <small data-noi18n>${n[k].length}</small></button>`).join('') + (kept ? `<button type="button" role="tab" data-go="lines" aria-selected="${at === 'lines'}">My kept lines <small data-noi18n>${kept}</small></button>` : '');
    const now = n[at] || [], many = !st.s && !st.q && now.length > 14 && new Set(now.map(b => b.subject)).size > 1;   // a short list is one grid
    $('.bkcount').textContent = at === 'lines' ? '' : HOW[at] || '';
    $('.bkall').innerHTML = at === 'lines' ? keptShelf() : !now.length ? '<p class="empty">Nothing matches. Try another grade or subject.</p>' : `<section class="bkshelf" id="shelf-${at}">` + (many
      ? ORDER.filter(s => now.some(b => b.subject === s)).map(s => { const g = now.filter(b => b.subject === s); return `<div class="bksub" style="--sp:${spine(s)}"><h4><i></i><span>${E(SUBJECT[s])}</span> <small data-noi18n>${g.length}</small>${g.length > 2 && s !== 'all' ? `<button type="button" data-sub="${s}">See all</button>` : ''}</h4><ul class="bkline">${g.map(card).join('')}</ul></div>`; }).join('')
      : `<ul class="bkgrid">${now.map(card).join('')}</ul>`) + '</section>';
    const mine = u ? all.filter(b => shared(b) && b.added_by === u.id && !open(b)) : [], wait = admin ? all.filter(b => b.status === 'pending' && b.added_by !== u.id) : [];
    $('.bkpanels').hidden = !wait.length && !mine.length;
    $('.bkpanels').innerHTML = (wait.length ? `<section class="bkpanel"><h3>Waiting for your review (${wait.length})</h3><ul class="bkgrid">${wait.map(card).join('')}</ul></section>` : '') + (mine.length ? `<section class="bkpanel"><h3>Your shared books</h3><ul class="bkgrid">${mine.map(card).join('')}</ul></section>` : '');
  };
  const again = async () => { await load(); draw(); }, tryTo = async (b, act, said) => { b.disabled = true; try { await act(); if (said) ui.toast(said); } catch (e) { ui.toast(ui.err(e), 'bad'); } b.disabled = false; };
  box.addEventListener('click', async e => {
    const b = e.target.closest('button,.bkcover'); if (!b) return; const row = b.closest('.bkrow'), id = row && row.dataset.id, is = c => b.classList.contains(c), d = b.dataset;
    if (is('bkon')) location.hash = 'read/' + d.on;
    else if (is('bkown')) tryTo(b, async () => (await readerCode()).pick());
    else if (d.v != null) { st[b.parentNode.dataset.of] = d.v; draw(); }
    else if (d.go) { st.k = d.go; draw(); }
    else if (d.sub) { st.s = d.sub; draw(); f.scrollIntoView({ block: 'start' }); }
    else if (is('bkhide')) { hide = !hide; draw(); }
    else if (is('bkgap')) b.classList.toggle('on');
    else if (d.at || d.off) { const [bk, i] = (d.at || d.off).split('|'), m = memory(), r = m.books[bk], k = r.kept[+i];
      if (d.off) { r.kept.splice(+i, 1); saveMemory(m); draw(); } else if (r.href) location.hash = r.href; else { Object.assign(r, { p: k.tp, i: k.ti, near: k.near, on: k.p, at: Date.now() }); saveMemory(m); location.hash = 'read/' + (bk.startsWith('device-') ? 'device' : bk); } }
    else if (is('bkread') || d.act === 'read') location.hash = 'read/' + id;
    else if (is('bklink')) (await deskCode()).pdf(all.find(x => x.id === id), again);
    else if (is('bkfile') || d.act === 'file') tryTo(b, async () => { window.open(await store().bookFileUrl(all.find(x => x.id === id)), '_blank', 'noopener'); });
    else if (is('bkok') || is('bkno')) { const yes = is('bkok'); tryTo(b, async () => { await store().reviewBook(id, yes, yes ? '' : (prompt('A short reason for the teacher (optional)') || '')); await again(); }, yes ? 'Approved' : 'Turned down'); }
    else if (is('bkback')) tryTo(b, async () => { await store().unshareBook(id); await again(); }, 'Taken back');
  });
  f.onsubmit = e => e.preventDefault();
  f.oninput = () => { st.q = f.elements.q.value; if (f.elements.c) st.c = f.elements.c.value; draw(); };
  draw();
  return again;
};
})();
