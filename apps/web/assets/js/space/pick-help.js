/* Help with the words on a page: tap a sentence, or select any words, and a small menu appears beside them: Explain, Translate, Ask,
   Listen, Keep and Copy. The answer opens in a panel at the side (at the bottom on a phone) and the reading stays in view.
   The book reader and the lessons use it; each gives the place, the text around the words and the way to ask (`o` below).
     o.root    the element that holds the text          o.host   where the menu and the panel go
     o.unit    selector of one sentence                 o.block  selector of one paragraph
     o.ask     ({ task, to, question, text, pick }) => Promise of { reply }
     o.listen, o.keep, o.kept   optional                o.lang   the language of the text */
(() => {
const ui = STEM.ui, { E } = ui, ico = STEM.ico;
const style = document.createElement('style'); style.textContent = `
.wh,.whside{--pbg:var(--paper,var(--panel));--pink:var(--rink,var(--ink));--pmut:var(--rmut,var(--mut));--pline:var(--rline,var(--line));--pac:var(--spi,var(--brand-ink));color:var(--pink);font:15px/1.5 var(--font)}
.wh{position:fixed;z-index:95;display:flex;flex-wrap:wrap;gap:2px;max-width:min(430px,calc(100vw - 16px));padding:5px;border:1px solid var(--pline);border-radius:14px;background:var(--pbg);box-shadow:0 14px 40px -10px rgba(10,14,30,.45);animation:whin .14s ease-out}
.wh button{display:inline-flex;align-items:center;gap:6px;min-height:44px;padding:0 11px;border:0;border-radius:10px;background:none;box-shadow:none;color:inherit;font:inherit;font-size:14.5px;font-weight:600;cursor:pointer;white-space:nowrap}
.wh button:hover,.wh button[aria-pressed=true]{background:color-mix(in srgb,var(--pac) 14%,transparent)}.wh .ico{width:17px;height:17px;color:var(--pac)}
@keyframes whin{from{opacity:0;transform:translateY(4px)}}
.whon{background:color-mix(in srgb,var(--spi,var(--brand)) 24%,transparent);border-radius:4px;box-decoration-break:clone;-webkit-box-decoration-break:clone}
[data-wh] :is(.whunit,[data-s]){cursor:pointer}
@media(hover:hover){[data-wh] :is(.whunit,[data-s]):hover{background:color-mix(in srgb,var(--spi,var(--brand)) 11%,transparent);border-radius:4px}}
.whtip{display:flex;align-items:center;gap:6px;margin:0 0 10px;color:var(--mut);font-size:13.5px}.whtip .ico{width:15px;height:15px;color:var(--brand)}
.wharea .whunit{cursor:pointer;border-radius:5px}.wharea .whunit:hover{background:color-mix(in srgb,var(--tint) 9%,transparent)}.wharea .whon{background:color-mix(in srgb,var(--gold,#ffc642) 34%,transparent)}
.whkept{text-decoration:underline;text-decoration-color:color-mix(in srgb,var(--spi,var(--brand)) 55%,transparent);text-decoration-thickness:3px;text-underline-offset:5px}
.whside{position:fixed;z-index:90;inset:auto 0 0 0;display:flex;flex-direction:column;max-height:62vh;border-top:1px solid var(--pline);border-radius:18px 18px 0 0;background:var(--pbg);box-shadow:0 -18px 50px -20px rgba(10,14,30,.5)}
.whside header{display:flex;align-items:center;gap:8px;padding:10px 10px 6px 18px}.whside h3{flex:1;margin:0;font-size:16.5px;font-weight:700}
.whside .whx{display:grid;place-items:center;width:44px;height:44px;border:0;border-radius:11px;background:none;box-shadow:none;color:inherit;cursor:pointer}
.whq{margin:0 18px 10px;padding:8px 12px;border-left:3px solid var(--pac);border-radius:0 10px 10px 0;background:color-mix(in srgb,var(--pac) 8%,transparent);font-size:14.5px;line-height:1.45;max-height:6.2em;overflow:auto}
.whacts{display:flex;gap:6px;overflow-x:auto;padding:0 18px 10px;scrollbar-width:none}.whacts button{flex:none;min-height:40px;padding:0 13px;border:1px solid var(--pline);border-radius:99px;background:none;box-shadow:none;color:inherit;font:inherit;font-size:14px;font-weight:600;cursor:pointer}.whacts button:hover{border-color:var(--pac)}
.whside .in{flex:1;overflow:auto;padding:4px 18px 12px;font-size:15.5px;overscroll-behavior:contain}.whside .in p{margin:0 0 10px}
.whturn+.whturn{margin-top:14px;padding-top:14px;border-top:1px solid var(--pline)}.whturn>b:first-child{display:block;margin-bottom:4px;font-size:14px;color:var(--pac)}
.whside small.ai{display:block;color:var(--pmut);font-size:13px}
.whside form{display:flex;gap:8px;padding:10px 14px max(12px,env(safe-area-inset-bottom));border-top:1px solid var(--pline)}
.whside input{flex:1;min-width:0;min-height:46px;padding:8px 13px;border:1px solid var(--pline);border-radius:12px;background:transparent;color:inherit;font:inherit}
.whside form button{min-height:46px;padding:0 16px;border:0;border-radius:12px;background:var(--brand);color:light-dark(#fff,#0e1430);font:inherit;font-weight:650;cursor:pointer}
@media(min-width:1000px){.whside{inset:0 0 0 auto;width:390px;max-height:none;border-top:0;border-left:1px solid var(--pline);border-radius:0;box-shadow:none}}
@media(max-width:520px){.wh{left:8px!important;right:8px;justify-content:space-between}.wh button{flex-direction:column;gap:1px;min-height:52px;padding:4px 7px;font-size:12px}}
@media(prefers-reduced-motion:reduce){.wh{animation:none}}
`; document.head.appendChild(style);

const DOTS = '<div class="whwait" role="status"><p>One moment…</p></div>', BY = '<small class="ai">Written by AI. It can make mistakes, so check it with the text.</small>';
const SOUND = '<svg class="ico" viewBox="0 0 24 24" aria-hidden="true"><path d="M4 10v4h4l5 4V6L8 10zM16.5 9a4 4 0 0 1 0 6M19 6.5a8 8 0 0 1 0 11"/></svg>';
const few = t => t.split(/\s+/).length <= 3;
let now = null;   // one helper at a time

STEM.pickHelp = o => {
  if (now) now.stop();
  const root = o.root, host = o.host || document.body; root.dataset.wh = ''; let menu = null, side = null, pick = null, timer = 0;
  const said = new Map();
  const unlight = () => root.querySelectorAll('.whon').forEach(x => x.classList.remove('whon'));
  const hide = () => { if (menu) menu.remove(); menu = null; unlight(); };
  const blockOf = n => { const e = n && (n.nodeType === 1 ? n : n.parentElement); return e && root.contains(e) ? e.closest(o.block) : null; };
  const clean = t => String(t || '').replace(/\s+/g, ' ').trim();
  const units = b => [...b.querySelectorAll(o.unit)];
  const whole = b => { const us = units(b); return clean(us.length ? us.map(x => x.textContent).join(' ') : b.textContent); };

  /* ---- the panel at the side ---- */
  const shut = () => { if (!side) return; side.remove(); side = null; host.classList.remove('whopen'); };
  const panel = p => {
    if (!side) { side = document.createElement('section'); side.className = 'whside'; side.setAttribute('role', 'region'); side.setAttribute('aria-label', 'Reading helper'); host.append(side); host.classList.add('whopen'); }
    else if (side.dataset.for === p.text) return;
    side.dataset.for = p.text; const lang = STEM.i18n && STEM.i18n.lang;
    side.innerHTML = `<header><h3>Reading helper</h3><button type="button" class="whx" aria-label="Close">${STEM.readerLook ? STEM.readerLook.X : '✕'}</button></header>
      ${p.text ? `<blockquote class="whq" data-noi18n>${E(p.text.length > 420 ? p.text.slice(0, 420) + '…' : p.text)}</blockquote>` : ''}
      <div class="whacts"><button type="button" data-a="explain">Explain it simply</button><button type="button" data-a="example">Give an example</button><button type="button" data-a="quiz">Ask me a question</button>${(lang === 'om' ? ['om', 'am'] : lang === 'sw' ? ['sw', 'am', 'om'] : ['am', 'om']).map(l => `<button type="button" data-a="${l}" lang="${l}" data-noi18n>${WANT[l]()[0]}</button>`).join('')}</div>
      <div class="in" aria-live="polite"></div><form><input name="q" maxlength="300" autocomplete="off" aria-label="Your question" placeholder="Ask about these words"><button>Ask</button></form>`;
    side.querySelector('.whx').onclick = () => { shut(); if (o.back) o.back(); };
    side.querySelector('.whacts').onclick = e => { const b = e.target.closest('[data-a]'); if (b) run(b.dataset.a, p); };
    side.querySelector('form').onsubmit = e => { e.preventDefault(); const i = e.target.elements.q, q = i.value.trim(); if (!q) return; i.value = ''; run('own', p, q); };
  };
  const about = p => p.whole || !p.text ? '' : few(p.text) ? ` (about the word “${p.text}”)` : ` (about this part: “${p.text.slice(0, 130)}”)`;
  const WANT = {   // what each button asks for
    explain: p => ['Explain it simply', p.whole ? { task: 'explain' } : { task: 'ask', question: few(p.text) ? `What does “${p.text}” mean here? Use very simple words and one everyday example.` : `Explain in very simple words what this means: “${p.text.slice(0, 280)}”` }],
    example: p => ['Give an example', { task: 'ask', question: 'Give one clear example from everyday life.' + about(p) }],
    quiz: p => ['Ask me a question', { task: 'ask', question: 'Ask me one short question that checks whether I understood, then give the answer on a new line after the word “Answer:”.' + about(p) }],
    am: p => ['አማርኛ', { task: 'translate', to: 'am' }], om: p => ['Afaan Oromoo', { task: 'translate', to: 'om' }], sw: p => ['Kiswahili', { task: 'translate', to: 'sw' }],
    own: (p, q) => [q, { task: 'ask', question: q + about(p) }] };
  const run = async (what, p, q) => {
    hide(); panel(p); const [title, body] = WANT[what](p, q), box = side.querySelector('.in'), key = what + '|' + (q || '') + '|' + p.text;
    const turn = document.createElement('div'); turn.className = 'whturn'; turn.innerHTML = `<b${what === 'own' ? ' data-noi18n' : ''}>${E(title)}</b><div>${DOTS}</div>`; box.append(turn); turn.scrollIntoView({ block: 'nearest' });
    const put = h => { if (turn.isConnected) { turn.lastChild.innerHTML = h; box.scrollTop = turn.offsetTop - box.offsetTop; } };
    try { let got = said.get(key); if (!got) { got = await o.ask({ ...body, text: body.task === 'translate' && !p.whole ? p.text : p.block ? whole(p.block) : '', pick: p }); said.set(key, got); } put(`<div data-noi18n>${STEM.tutor.fmt(got.reply)}</div>${BY}`); }
    catch (e) { put(`<p>${E(ui.err(e))}</p>${e.login ? '<p><a class="rdb" href="#login">Log in</a></p>' : ''}`); }
  };

  /* ---- the small menu beside the words ---- */
  const copy = async t => { try { await navigator.clipboard.writeText(t); } catch (e) { const a = document.createElement('textarea'); a.value = t; host.append(a); a.select(); document.execCommand('copy'); a.remove(); } ui.toast('Copied'); };
  const show = (p, r) => {
    pick = p; if (menu) menu.remove(); menu = document.createElement('div'); menu.className = 'wh'; menu.setAttribute('role', 'toolbar'); menu.setAttribute('aria-label', 'Help with these words');
    const b = (k, i, t, on) => `<button type="button" data-m="${k}"${on === undefined ? '' : ` aria-pressed="${on}"`}>${k === 'listen' ? SOUND : ico(i)}<span>${t}</span></button>`, l = STEM.i18n && STEM.i18n.lang;
    menu.innerHTML = b('explain', 'star', 'Explain') + b(l === 'om' || l === 'sw' ? l : 'am', 'globe', 'Translate') + b('ask', 'pen', 'Ask') + (o.listen ? b('listen', 'bell', 'Listen') : '') + (o.keep ? b('keep', 'bookmark', 'Keep', !!(o.kept && o.kept(p))) : '') + b('copy', 'copy', 'Copy') + (p.whole || p.words ? '' : b('all', 'menu', 'Paragraph'));
    host.append(menu);
    // above the words with a mouse; below them on a touch screen, where the phone puts its own menu above
    const w = menu.offsetWidth, h = menu.offsetHeight, touch = matchMedia('(pointer:coarse)').matches, up = r.top - h - 8, down = r.bottom + 10;
    const top = (touch || up < 8) && down + h < innerHeight - 8 ? down : up > 8 ? up : Math.max(8, innerHeight - h - 8);
    menu.style.top = top + 'px'; menu.style.left = Math.max(8, Math.min(innerWidth - w - 8, r.left + r.width / 2 - w / 2)) + 'px';
    menu.addEventListener('pointerdown', e => e.preventDefault());   // the selection stays while a button is pressed
    menu.onclick = e => { const x = e.target.closest('[data-m]'); if (!x) return; const k = x.dataset.m, q = pick;
      if (k === 'all') { unlight(); units(q.block).forEach(u => u.classList.add('whon')); show({ text: whole(q.block), whole: true, block: q.block, unit: null }, q.block.getBoundingClientRect()); return; }
      if (k === 'copy') { copy(q.text); hide(); } else if (k === 'listen') { hide(); o.listen(q); } else if (k === 'keep') { o.keep(q); hide(); }
      else if (k === 'ask') { hide(); panel(q); side.querySelector('input').focus(); } else run(k, q);
      const s = getSelection(); if (s) s.removeAllRanges(); };
  };
  const picked = () => {   // words chosen with the mouse, the keyboard or a long press
    const s = getSelection(); if (!s || s.isCollapsed || !s.rangeCount) return false; const b = blockOf(s.anchorNode), t = clean(s.toString());
    if (!b || !blockOf(s.focusNode) || t.length < 2) return false; unlight(); show({ text: t.slice(0, 2000), words: true, block: b }, s.getRangeAt(0).getBoundingClientRect()); return true; };
  const onSel = () => { clearTimeout(timer); timer = setTimeout(() => { if (!down) picked(); }, 350); };
  let down = false, was = false;
  const onDown = e => { if (menu && menu.contains(e.target)) return; down = true; was = !!menu; if (menu) hide(); };
  const onUp = () => { down = false; setTimeout(picked, 10); };
  const onClick = e => {   // a tap on a sentence
    if (e.defaultPrevented || e.target.closest('button,a,input,mark button')) return; const s = getSelection(); if (s && !s.isCollapsed) return;
    const u = e.target.closest(o.unit), b = u && blockOf(u); if (!b || was) return; const t = clean(u.textContent); if (t.length < 2) return;
    if (o.at) o.at(b); u.classList.add('whon'); show({ text: t, block: b, unit: u, whole: units(b).length < 2 }, [...u.getClientRects()].find(r => e.clientY >= r.top - 2 && e.clientY <= r.bottom + 2) || u.getBoundingClientRect()); };
  const onScroll = () => { if (menu && !(getSelection() || {}).toString()) hide(); else if (menu) { menu.remove(); menu = null; onSel(); } };
  const scroller = o.scroll || window;
  document.addEventListener('selectionchange', onSel); document.addEventListener('pointerdown', onDown, true); document.addEventListener('pointerup', onUp, true); root.addEventListener('click', onClick); scroller.addEventListener('scroll', onScroll, { passive: true });
  const api = now = { hide, shut, open: () => !!menu, run, panel,
    para: b => ({ text: b ? whole(b) : '', whole: true, block: b }),
    stop() { hide(); shut(); clearTimeout(timer); document.removeEventListener('selectionchange', onSel); document.removeEventListener('pointerdown', onDown, true); document.removeEventListener('pointerup', onUp, true); root.removeEventListener('click', onClick); scroller.removeEventListener('scroll', onScroll); if (now === api) now = null; } };
  return api;
};
// text that is not cut into sentences yet (a lesson): each sentence gets its own span, links and formulas stay as they are
STEM.pickUnits = el => { const w = document.createTreeWalker(el, 4), ts = []; while (w.nextNode()) if (w.currentNode.nodeValue.trim().length > 1 && !w.currentNode.parentElement.closest('code,pre,a,button,svg,.whunit,.katex')) ts.push(w.currentNode);
  ts.forEach(t => { const f = document.createDocumentFragment(); (t.nodeValue.match(/[^.!?።፧]+[.!?።፧]*\s*|[.!?።፧]+\s*/g) || [t.nodeValue]).forEach(x => { const s = document.createElement('span'); s.className = 'whunit'; s.textContent = x; f.append(s); }); t.replaceWith(f); }); };
/* The same help in a lesson, a lecture's notes or a class post: `areas` are the elements that hold text, inside `root`.
   What is kept goes to the same shelf as the lines kept in books (Books and exams, "My kept lines"). */
STEM.lessonHelp = (root, areas, title) => {
  const list = [...areas].filter(Boolean); if (!list.length || !root.isConnected) return; list.forEach(a => { STEM.pickUnits(a); a.classList.add('wharea'); });
  list[0].insertAdjacentHTML('afterbegin', `<small class="whtip">${ico('spark')} <span>Tap a sentence for help with it.</span></small>`);
  const hash = location.hash.replace(/^#/, ''), id = 'lesson:' + hash.slice(0, 120), KEY = 'askRead:' + ((STEM.state.user || {}).id || 'guest');
  const load = () => { try { return JSON.parse(localStorage.getItem(KEY) || '{}'); } catch (e) { return {}; } }, kept = () => ((load().books || {})[id] || {}).kept || [];
  const S = window.speechSynthesis, api = STEM.pickHelp({ root, unit: '.whunit', block: '.wharea :is(p,li,h2,h3,h4,blockquote,td),.wharea',
    ask: ({ pick, ...b }) => { if (STEM.store.mode === 'live' && !STEM.state.user) return Promise.reject(Object.assign(new Error('Log in to use the AI help.'), { login: true }));
      return STEM.store.ai({ mode: 'read', title, head: title, ...b, text: b.text || pick.text }); },
    listen: S && typeof SpeechSynthesisUtterance !== 'undefined' ? p => { const u = new SpeechSynthesisUtterance(p.text); u.lang = 'en-GB'; u.rate = .85; S.cancel(); S.speak(u); } : null,
    kept: p => kept().some(k => k.text === p.text.slice(0, 240)),
    keep: p => { const m = load(), text = p.text.slice(0, 240); m.books = m.books || {}; const b = m.books[id] = m.books[id] || { title, kept: [] }, had = b.kept.some(k => k.text === text); b.at = Date.now(); b.href = hash;
      b.kept = b.kept.filter(k => k.text !== text); if (!had) b.kept.push({ p: '', near: text.slice(0, 40), text }); if (!b.kept.length) delete m.books[id];
      try { localStorage.setItem(KEY, JSON.stringify(m)); } catch (e) {} ui.toast(had ? 'Taken out of your kept lines' : 'Kept. Find it in Books and exams, under My kept lines.'); } });
  window.addEventListener('hashchange', () => { if (S) S.cancel(); api.stop(); }, { once: true }); return api; };
})();
