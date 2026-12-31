/* The community: one feed (#my/community) with club posts, events, stories and notices together, the list of clubs,
   and each club's page (#community/<club>, and #community/<club>/<post> for one post with its replies).
   What each person may see or do comes from the data layer (`access`); the database checks every rule again. */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store, D = STEM.ds, ico = STEM.ico, safe = D.safe, me = () => STEM.state.user;
const KIND = { post: ['Post', 'message', ''], question: ['Question', 'search', 'amber'], announcement: ['Announcement', 'megaphone', 'green'], event: ['Event', 'calendar', 'green'] };
const RULES = { open: 'Anyone at the school can join', ask: 'People ask, and a leader says yes', closed: 'Only leaders add people' };
const initials = n => (n || '?').split(' ').map(x => x[0]).join('').slice(0, 2).toUpperCase();
const when = p => { const s = new Date(p.starts_at), e = p.ends_at ? new Date(p.ends_at) : null, t = d => d.toLocaleTimeString(STEM.fmt.loc(), { hour: '2-digit', minute: '2-digit' });
  return `${s.toLocaleDateString(STEM.fmt.loc(), { weekday: 'short', day: 'numeric', month: 'short' })}, ${t(s)}${e ? (e.toDateString() === s.toDateString() ? '–' + t(e) : ' – ' + e.toLocaleDateString(STEM.fmt.loc(), { day: 'numeric', month: 'short' }) + ' ' + t(e)) : ''}`; };
const past = p => new Date(p.ends_at || p.starts_at) < Date.now();
const text = b => `<p class="ctext">${E(b)}</p>`;
const plural = (n, one, many) => `${n} ${n === 1 ? one : many}`;
const tryTo = async (f, ok) => { try { await f(); if (ok) ui.toast(ok); return true; } catch (e) { ui.toast(ui.err(e), 'bad'); return false; } };

/* ---------- One post ---------- */
const postCard = (p, { club = true, full = false } = {}) => {
  const k = KIND[p.kind] || KIND.post, href = `#community/${E(p.slug)}/${E(p.id)}`, event = p.kind === 'event', long = !full && p.body.length > 420;
  return `<article class="fitem cpost${p.hidden ? ' ishidden' : ''}" data-id="${E(p.id)}" aria-label="${E(p.title || k[0])}"><span class="avatar" aria-hidden="true">${event ? ico('calendar') : E(initials(p.author))}</span><div class="cpmain">
    <p class="fmeta"><b>${E(p.author || '')}</b>${p.author_staff ? D.chip('Teacher') : ''}${club ? `<a href="#community/${E(p.slug)}">${E(p.club)}</a>` : ''}<span>${E(D.ago(p.created_at))}</span>${p.edited_at ? '<span>Edited</span>' : ''}</p>
    <p class="cpchips">${p.kind === 'post' ? '' : D.chip(k[0], k[2])}${p.pinned ? D.chip('Pinned') : ''}${p.is_public ? D.chip('Visitors can see this') : ''}${p.locked ? D.chip('Replies closed') : ''}${p.hidden ? D.chip('Hidden', 'red') : ''}</p>
    ${p.title ? full ? `<h2>${E(p.title)}</h2>` : `<h3><a href="${href}">${E(p.title)}</a></h3>` : ''}
    ${event ? `<p class="cwhen">${ico('clock')}<b>${E(when(p))}</b>${p.place ? ` <span>${ico('pin')}${E(p.place)}</span>` : ''}${past(p) ? ' ' + D.chip('Over') : ''}</p>` : ''}
    ${p.body ? text(long ? p.body.slice(0, 400).trimEnd() + '…' : p.body) : ''}${long ? `<a href="${href}">Read more</a>` : ''}
    <p class="cacts">${p.hidden ? '' : `<button type="button" class="likebtn${p.liked ? ' on' : ''}" data-act="like" aria-pressed="${!!p.liked}"><span aria-hidden="true">${event ? '✓' : p.liked ? '♥' : '♡'}</span> <b>${p.likes || ''}</b> <span>${event ? p.liked ? 'You are going' : 'I am going' : p.liked ? 'Liked' : 'Like'}</span></button>`}
      ${!full && p.access >= 2 ? `<a class="linkbtn" href="${href}">${ico('message')} <span>${p.comments ? plural(p.comments, 'reply', 'replies') : 'Reply'}</span></a>` : ''}
      ${p.access === 3 ? `<button type="button" class="linkbtn" data-act="pin">${p.pinned ? 'Unpin' : 'Pin'}</button><button type="button" class="linkbtn" data-act="lock">${p.locked ? 'Open replies' : 'Close replies'}</button>${p.mine && !p.hidden ? '' : `<button type="button" class="linkbtn" data-act="hide">${p.hidden ? 'Show again' : 'Hide'}</button>`}` : ''}
      ${p.mine && !p.hidden && p.access >= 2 ? '<button type="button" class="linkbtn" data-act="edit">Edit</button>' : ''}${p.mine ? '<button type="button" class="linkbtn" data-act="del">Delete</button>' : STEM.report.button({ type: 'community_post', id: p.id, label: p.title || p.body, link: `#community/${p.slug}/${p.id}`, block: p.access < 3 })}</p></div></article>`;
};
// Asks a moderator why, so the author is told something useful
const askReason = () => new Promise(res => {
  const m = ui.modal(`<h3>Hide this?</h3><form class="stackform dlg"><p class="note">Members will no longer see it. The person who wrote it is told, with your reason.</p><label>Reason (optional)<input name="reason" maxlength="300"></label><div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">Hide</button></div></form>`);
  m.el.querySelector('.c').onclick = () => { m.close(); res(null); }; m.el.querySelector('form').onsubmit = e => { e.preventDefault(); const v = e.target.reason.value; m.close(); res(v); };
});
const wirePosts = (root, posts, again) => {
  STEM.report.wire(root);
  root.querySelectorAll('.cpost').forEach(a => { const p = posts.find(x => x.id === a.dataset.id); if (!p) return;
    a.querySelectorAll('[data-act]').forEach(b => { b.onclick = async () => {
      const act = b.dataset.act; b.disabled = true; let ok = false;
      if (act === 'like') {
        ok = await tryTo(() => store().likeClubPost(p.id, !p.liked));
        if (ok) { p.liked = !p.liked; p.likes += p.liked ? 1 : -1; const t = document.createElement('template'); t.innerHTML = postCard(p); const n = t.content.querySelector('[data-act="like"]'); b.className = n.className; b.innerHTML = n.innerHTML; b.setAttribute('aria-pressed', String(p.liked)); }
        b.disabled = false; return;
      }
      if (act === 'pin') ok = await tryTo(() => store().setClubPost(p.id, { pinned: !p.pinned }));
      else if (act === 'lock') ok = await tryTo(() => store().setClubPost(p.id, { locked: !p.locked }));
      else if (act === 'hide') { const why = p.hidden ? '' : await askReason(); if (why !== null) ok = await tryTo(() => store().moderateClub('community_post', p.id, !p.hidden, why)); }
      else if (act === 'edit') compose([{ id: p.community_id, name: p.club, access: p.access }], { post: p, done: again });
      else if (act === 'del' && await ui.confirm('Delete this post and its replies?', 'Delete', true)) { ok = await tryTo(() => store().deleteClubPost(p.id), 'Deleted'); if (ok && STEM.current.page === 'community-page') { STEM.at.hash = 'community/' + p.slug; return; } }
      b.disabled = false; if (ok) again();
    }; }); });
};

/* ---------- Write or edit a post ---------- */
const local = iso => { if (!iso) return ''; const d = new Date(iso); d.setMinutes(d.getMinutes() - d.getTimezoneOffset()); return d.toISOString().slice(0, 16); };
const compose = (clubs, { post = null, kind = 'post', done = () => {} } = {}) => {
  const p = post || { kind }, m = ui.modal(`<h3>${post ? 'Edit your post' : 'New post'}</h3><form class="stackform dlg cform">
    ${post ? '' : `<label>Club<select name="club">${clubs.map(c => `<option value="${E(c.id)}">${E(c.name)}</option>`).join('')}</select></label>
    <fieldset class="ckinds"><legend>What is it?</legend>${Object.entries(KIND).map(([k, v]) => `<label class="opt"><input type="radio" name="kind" value="${k}" ${k === kind ? 'checked' : ''}><span>${v[0]}</span></label>`).join('')}</fieldset>`}
    <label>Title<input name="title" maxlength="140" value="${E(p.title || '')}"></label>
    <label>Text<textarea name="body" rows="6" maxlength="5000">${E(p.body || '')}</textarea></label>
    <div class="cevent stackform"><div class="frow"><label>Starts<input type="datetime-local" name="starts_at" value="${E(local(p.starts_at))}"></label><label>Ends (optional)<input type="datetime-local" name="ends_at" value="${E(local(p.ends_at))}"></label></div><label>Place<input name="place" maxlength="120" value="${E(p.place || '')}"></label></div>
    <label class="opt cpublic"><input type="checkbox" name="is_public" ${p.is_public ? 'checked' : ''}><span>Visitors can see this too. Your name is not shown to them.</span></label>
    <p class="note">Do not write phone numbers, email addresses or where someone lives.</p>
    <p class="formmsg" aria-live="polite"></p><div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">${post ? 'Save' : 'Post'}</button></div></form>`, { wide: true });
  const f = m.el.querySelector('form'), msg = f.querySelector('.formmsg'), the = () => post ? post.kind : f.kind.value;
  const paint = () => {
    const c = post ? clubs[0] : clubs.find(x => x.id === f.club.value) || clubs[0], lead = c && c.access === 3;
    if (!post) { f.querySelectorAll('[name=kind]').forEach(r => { const no = !lead && (r.value === 'announcement' || r.value === 'event'); r.closest('label').hidden = no; if (no && r.checked) f.querySelector('[value=post]').checked = true; }); }
    f.querySelector('.cevent').hidden = the() !== 'event'; f.starts_at.required = f.title.required = the() === 'event';
    f.querySelector('.cpublic').hidden = !(lead && ['announcement', 'event'].includes(the()));
  };
  f.onchange = paint; paint(); m.el.querySelector('.c').onclick = () => m.close();
  f.onsubmit = async e => { e.preventDefault(); const b = f.querySelector('.btn.y'); b.disabled = true; msg.textContent = 'Saving…';
    const iso = v => v ? new Date(v).toISOString() : null;
    try { await store().saveClubPost({ id: post && post.id, community_id: post ? post.community_id : f.club.value, kind: the(), title: f.title.value, body: f.body.value, place: f.place.value, starts_at: iso(f.starts_at.value), ends_at: iso(f.ends_at.value), is_public: f.is_public.checked }); m.close(); ui.toast(post ? 'Saved' : 'Posted'); done(); }
    catch (er) { msg.textContent = ui.err(er); b.disabled = false; } };
};

/* ---------- The feed: #my/community ---------- */
const P = STEM.appPages = STEM.appPages || {}; P.community = P.community || {};
const FILTERS = [['all', 'All'], ['talk', 'Posts and questions'], ['announcement', 'Announcements'], ['event', 'Events'], ['story', 'Stories']];
const story = p => ({ at: p.created_at, t: 'story', html: `<article class="fitem"><span class="avatar" aria-hidden="true">${E(initials(p.author_name))}</span><div><p class="fmeta"><b>${E(p.author_name || '')}</b><span>${E(D.ago(p.created_at))}</span></p><p class="cpchips">${D.chip('Story')}</p><h3><a href="#post-${E(p.id)}">${E(p.title)}</a></h3><p>${E(p.excerpt || '')}</p><p class="fmeta">${ico('star')} ${+p.likes || 0} likes · ${ico('message')} ${+p.comments || 0} comments</p></div></article>` });
const notice = n => ({ at: n.created_at || n.date, t: 'announcement', html: `<article class="fitem notice"><span class="avatar note" aria-hidden="true">${ico('megaphone')}</span><div><p class="fmeta"><b>Notice</b><span>${E(D.ago(n.created_at || n.date))}</span></p><h3>${E(n.title)}</h3><p>${E(String(n.body || '').slice(0, 220))}</p></div></article>` });
const isFam = () => ['parent', 'tutor'].includes((me() || {}).role);
const feedPage = start => async function render(el) {
  let filter = start, shown = 30;
  const title = start === 'event' ? ['Events', 'What your clubs have planned. Say if you are going.'] : ['Community', 'Posts and events from your clubs, with stories and notices.'];
  el.innerHTML = D.head(...title) + ui.loading;
  const [clubs, posts, stories, news] = await Promise.all([safe(() => store().listClubs(), []), safe(() => store().clubFeed({ limit: 100 }), []), start === 'event' ? [] : safe(() => store().blogList(null), []), start === 'event' ? [] : safe(() => store().getNews(), [])]);
  if (!el.isConnected) return;
  const mine = clubs.filter(c => c.access >= 2 && (c.role || c.school_id === (STEM.state.mySchool || {}).id || me().role === 'admin')), again = () => render(el);
  const soon = posts.filter(p => p.kind === 'event' && !p.hidden && !past(p)).sort((a, b) => a.starts_at.localeCompare(b.starts_at));
  const acts = `${mine.length ? `<button type="button" class="btn y sm cnew">${ico('plus')} ${start === 'event' ? 'New event' : 'New post'}</button>` : ''}${start === 'event' || !STEM.canWrite(me()) ? '' : `<a class="btn ghost sm" href="#write">${ico('pen')} Write a story</a>`}`;
  const canEvent = mine.some(c => c.access === 3);
  el.innerHTML = D.head(...title, start === 'event' && !canEvent ? '' : acts) +
    `<div class="fgrid"><div>${start === 'event' ? '' : `<div class="cfilter" role="group" aria-label="Show">${FILTERS.map(([k, t]) => `<button type="button" class="btn ghost sm" data-f="${k}" aria-pressed="${k === filter}">${t}</button>`).join('')}</div>`}<div class="feed cplist"></div></div>
     <aside>${start === 'event' ? '' : D.panel('Coming up', soon.length ? D.rows(soon.slice(0, 4).map(p => D.row({ href: `#community/${p.slug}/${p.id}`, icon: 'calendar', tone: 'var(--brand)', title: p.title, sub: when(p) }))) : '<p class="muted">No events planned.</p>', '<a href="#my/community/events">All →</a>')}
       ${D.panel('Your clubs', mine.length ? `<div class="minis one">${mine.slice(0, 6).map(c => `<a class="mini" href="#community/${E(c.slug)}">${ico('users')}<span><b>${E(c.name)}</b><small>${plural(c.members, 'member', 'members')}</small></span></a>`).join('')}</div>` : '<p class="muted">You are not in a club yet.</p>', `<a href="#my/community/clubs">${mine.length ? 'All →' : 'Find a club →'}</a>`)}
       ${D.panel('Be kind and safe', '<ul class="checks"><li>Club leaders and teachers check posts.</li><li>Use the Report link if something is not right.</li><li>Never share a phone number or home address.</li></ul>')}</aside></div>`;
  const draw = () => {
    const list = [...posts.map(p => ({ at: p.created_at, t: ['post', 'question'].includes(p.kind) ? 'talk' : p.kind, html: postCard(p), from: p.starts_at })), ...stories.filter(p => p.published).map(story), ...news.map(notice)].filter(x => filter === 'all' || x.t === filter);
    list.sort((a, b) => String(b.at || '').localeCompare(String(a.at || '')));
    if (start === 'event') { const now = list.filter(x => soon.some(p => x.html.includes(`data-id="${p.id}"`))).sort((a, b) => a.from.localeCompare(b.from)); list.splice(0, list.length, ...now, ...list.filter(x => !now.includes(x))); }
    const box = el.querySelector('.cplist');
    box.innerHTML = list.length ? list.slice(0, shown).map(x => x.html).join('') + (list.length > shown ? '<button type="button" class="btn ghost cmore">Show more</button>' : '')
      : D.empty(filter === 'event' ? 'No events yet.' : filter === 'all' ? 'Nothing here yet. Join a club to see its posts, or write the first story.' : 'Nothing of this kind yet.', mine.length ? '' : '<a class="btn sm" href="#my/community/clubs">Find a club</a>');
    const more = box.querySelector('.cmore'); if (more) more.onclick = () => { shown += 30; draw(); };
    wirePosts(box, posts, again);
  };
  draw();
  el.querySelectorAll('[data-f]').forEach(b => { b.onclick = () => { filter = b.dataset.f; shown = 30; el.querySelectorAll('[data-f]').forEach(x => x.setAttribute('aria-pressed', String(x === b))); draw(); }; });
  const nw = el.querySelector('.cnew'); if (nw) nw.onclick = () => compose(start === 'event' ? mine.filter(c => c.access === 3) : mine, { kind: start === 'event' ? 'event' : 'post', done: again });
};
P.community.feed = P.community.overview = feedPage('all');
P.community.events = feedPage('event');

/* ---------- Clubs: list, join, make ---------- */
const joinBtn = c => !me() ? '' : c.role ? D.chip(c.role === 'leader' ? 'You lead this club' : 'You are a member', 'green') : c.asked ? `${D.chip('You asked to join', 'amber')}<button type="button" class="linkbtn" data-leave="${E(c.id)}">Take it back</button>`
  : c.can_join ? `<button type="button" class="btn y sm" data-join="${E(c.id)}">${c.join_rule === 'open' ? 'Join' : 'Ask to join'}</button>` : '';
const wireJoin = (root, again) => {
  root.querySelectorAll('[data-join]').forEach(b => { b.onclick = async () => { b.disabled = true; try { const r = await store().joinClub(b.dataset.join); ui.toast(r === 'member' ? 'Welcome to the club!' : 'Asked. A club leader will answer.'); again(); } catch (e) { b.disabled = false; ui.toast(ui.err(e), 'bad'); } }; });
  root.querySelectorAll('[data-leave]').forEach(b => { b.onclick = async () => { if (b.dataset.sure && !await ui.confirm(b.dataset.sure, 'Leave', true)) return; b.disabled = true; if (await tryTo(() => store().leaveClub(b.dataset.leave), 'Done')) again(); else b.disabled = false; }; });
};
const editClub = (c, done) => {
  const m = ui.modal(`<h3>${c.id ? 'Edit the club' : 'New club'}</h3><form class="stackform dlg"><label>Name<input name="name" required minlength="2" maxlength="120" value="${E(c.name || '')}"></label><label>Name in Amharic (optional)<input name="name_am" lang="am" maxlength="120" value="${E(c.name_am || '')}"></label>
    <label>What the club does<textarea name="description" rows="4" maxlength="2000">${E(c.description || '')}</textarea></label>
    <label>Who can find it<select name="visibility">${[['public', 'Everyone, also visitors'], ['school', 'People of the school'], ['members', 'Members only']].map(([k, t]) => `<option value="${k}" ${k === (c.visibility || 'school') ? 'selected' : ''}>${t}</option>`).join('')}</select></label>
    <label>Joining<select name="join_rule">${Object.entries(RULES).map(([k, t]) => `<option value="${k}" ${k === (c.join_rule || 'ask') ? 'selected' : ''}>${t}</option>`).join('')}</select></label>
    <p class="note">Visitors see the club’s name, description and the posts a leader makes public. They never see who is in it.</p><p class="formmsg" aria-live="polite"></p><div class="row end"><button type="button" class="btn ghost c">Cancel</button><button class="btn y">Save</button></div></form>`);
  const f = m.el.querySelector('form'); f.querySelector('.c').onclick = () => m.close();
  f.onsubmit = async e => { e.preventDefault(); const b = f.querySelector('.btn.y'); b.disabled = true; try { const slug = await store().saveClub({ id: c.id, school_id: c.school_id, name: f.name.value, name_am: f.name_am.value, description: f.description.value, visibility: f.visibility.value, join_rule: f.join_rule.value }); m.close(); ui.toast('Saved'); done(slug); } catch (er) { f.querySelector('.formmsg').textContent = ui.err(er); b.disabled = false; } };
};
P.community.clubs = async function render(el) {
  const sc = STEM.state.mySchool, admin = me().role === 'admin', head = D.head('Clubs', 'Join a club to read its discussions, ask questions and hear about events.', (sc && sc.admin) || admin ? `<button type="button" class="btn y sm cadd">${ico('plus')} New club</button>` : '');
  el.innerHTML = head + ui.loading;
  const list = await safe(() => store().listClubs(), []); if (!el.isConnected) return;
  const ours = list.filter(c => c.role || (sc && c.school_id === sc.id)), rest = list.filter(c => !ours.includes(c));
  const card = c => `<article class="subcard cclub" style="--c:#0891b2"><span class="subtop">${ico('users')}<b><a href="#community/${E(c.slug)}">${E(c.name)}</a></b>${c.name_am ? `<small lang="am">${E(c.name_am)}</small>` : ''}</span><p>${E(c.description)}</p><span class="subfoot"><span>${plural(c.members, 'member', 'members')}</span><span class="clubjoin">${joinBtn(c)}</span></span></article>`;
  el.innerHTML = head + (isFam() ? '<p class="note">Clubs are for students and teachers. You can read what each club shares with everyone.</p>' : '') +
    (ours.length ? `<h3 class="csec">${sc ? E(sc.name) : 'Your clubs'}</h3><div class="subgrid">${ours.map(card).join('')}</div>` : sc ? D.empty('Your school has no clubs on Supademy yet.') : '') +
    (rest.length ? `<h3 class="csec">Clubs at other schools and open groups</h3><div class="subgrid">${rest.map(card).join('')}</div>` : '');
  wireJoin(el, () => render(el));
  const a = el.querySelector('.cadd'); if (a) a.onclick = () => editClub({ school_id: sc ? sc.id : null }, slug => { STEM.at.hash = 'community/' + slug; });
};

/* ---------- A club's page ---------- */
const publicCard = p => `<article class="fitem"><span class="avatar" aria-hidden="true">${ico((KIND[p.kind] || KIND.post)[1])}</span><div class="cpmain"><p class="cpchips">${D.chip((KIND[p.kind] || KIND.post)[0], 'green')}</p>${p.title ? `<h3>${E(p.title)}</h3>` : ''}${p.kind === 'event' ? `<p class="cwhen">${ico('clock')}<b>${E(when(p))}</b>${p.place ? ` <span>${ico('pin')}${E(p.place)}</span>` : ''}</p>` : ''}${p.body ? text(p.body) : ''}</div></article>`;
const gone = (t, s) => ui.band(t, s) + '<div class="band"><div class="wrap"><a class="btn" href="#community">All clubs</a></div></div>';
STEM.pages.push({
  name: 'community-page', match: r => { const m = /^community\/([a-z0-9-]+)(?:\/([0-9a-f-]{36}))?$/i.exec(r); return m ? { slug: m[1], post: m[2] || null } : null; },
  async render(el, { slug, post }) {
    const c0 = await safe(() => store().getCommunity(slug), null);
    if (!c0) { el.innerHTML = gone('Not found', 'That club or group is not on Supademy.'); return; }
    const c = { members: 0, access: 0, join_rule: 'ask', ...c0, ...((await safe(() => store().clubStatus([c0.id]), []))[0] || {}) }, again = () => this.render(el, { slug, post });
    const sc = c.school_id ? (await safe(() => store().listSchools(), [])).find(x => x.id === c.school_id) : null;
    const [posts, pub, people] = await Promise.all([c.access ? safe(() => store().clubFeed({ community: c.id, post, limit: 100 }), []) : [], c.access || post ? [] : safe(() => store().publicClubPosts(c.id), []), c.access === 3 && !post ? safe(() => store().clubPeople(c.id), []) : []]);
    const canEdit = c.role === 'leader' || me() && (me().role === 'admin' || (sc && STEM.state.mySchool && STEM.state.mySchool.id === sc.id && STEM.state.mySchool.admin));
    const top = `<div class="band phero clubhero" style="--pc:#0891b2"><div class="wrap"><p class="eyebrow">${ico('users')}<a href="${me() ? '#my/community/clubs' : '#community'}">Clubs</a>${sc ? ` · <a href="#s/${E(sc.slug)}">${E(sc.name)}</a>${STEM.demoTag ? STEM.demoTag(sc) : ''}` : ''}</p>${STEM.trust ? `<p class="trustrow">${STEM.trust(c.school_id ? 'school' : 'public')}</p>` : ''}${post ? `<p class="cback"><a href="#community/${E(c.slug)}">← ${E(c.name)}</a></p>` : `<h2>${E(c.name)}</h2>${c.name_am ? `<p class="am" lang="am">${E(c.name_am)}</p>` : ''}<p class="plead">${E(c.description)}</p>
      <div class="ctas clubjoin">${joinBtn(c)}${me() ? '' : '<a class="btn y" href="#login">Log in to take part</a>'}${canEdit ? `<button type="button" class="btn ghost sm clubset">${ico('gear')} Club settings</button>` : ''}${c.role ? `<button type="button" class="linkbtn" data-leave="${E(c.id)}" data-sure="Leave this club?">Leave</button>` : ''}</div>`}</div></div>`;
    if (post) return thread(el, top, posts[0], c, again);
    const asked = people.filter(x => x.asked), members = people.filter(x => !x.asked), events = posts.filter(p => p.kind === 'event' && !p.hidden && !past(p)).sort((a, b) => a.starts_at.localeCompare(b.starts_at));
    const row = x => `<li><span class="rtext"><b>${E(x.name)}</b><small>${E(x.role === 'leader' ? 'Leader' : x.account === 'student' ? x.grade || 'Student' : 'Teacher')}</small></span><span class="rside">${x.asked ? `<button type="button" class="btn y sm" data-m="accept" data-u="${E(x.user_id)}">Accept</button><button type="button" class="btn ghost sm" data-m="decline" data-u="${E(x.user_id)}">Decline</button>`
      : `<button type="button" class="linkbtn" data-m="${x.role === 'leader' ? 'member' : 'leader'}" data-u="${E(x.user_id)}" aria-label="${x.role === 'leader' ? 'Stop leading' : 'Make a leader'}: ${E(x.name)}">${x.role === 'leader' ? 'Stop leading' : 'Make a leader'}</button><button type="button" class="linkbtn" data-m="remove" data-u="${E(x.user_id)}" aria-label="Remove: ${E(x.name)}">Remove</button>`}</span></li>`;
    el.innerHTML = top + `<div class="band"><div class="wrap dash fgrid"><div><div class="phead"><div><h2>${c.access >= 2 ? 'Discussion' : 'News and events'}</h2>${c.access === 1 ? '<p>Join the club to read and write in its discussions.</p>' : ''}</div>${c.access >= 2 ? `<div class="pacts"><button type="button" class="btn y sm cnew">${ico('plus')} New post</button></div>` : ''}</div>
        <div class="feed cplist">${posts.length ? posts.map(p => postCard(p, { club: false })).join('') : pub.length ? pub.map(publicCard).join('') : D.empty(c.access >= 2 ? 'Nothing posted yet. Say hello or ask the first question.' : 'This club has not shared anything here yet.')}</div></div>
      <aside>${asked.length ? D.panel('Asked to join', `<ul class="drows cpeople">${asked.map(row).join('')}</ul>`, D.chip(String(asked.length), 'amber')) : ''}${events.length ? D.panel('Coming up', D.rows(events.slice(0, 4).map(p => D.row({ href: `#community/${c.slug}/${p.id}`, icon: 'calendar', tone: 'var(--brand)', title: p.title, sub: when(p) })))) : ''}
        ${D.panel('About this club', `<ul class="checks"><li>${plural(c.members, 'member', 'members')}</li><li>${RULES[c.join_rule]}</li><li>${c.school_id ? 'Only people of this school can take part' : 'For students and teachers of any school'}</li><li>Visitors never see who is in the club</li></ul>`)}
        ${c.access === 3 && members.length ? D.panel('Members', `<ul class="drows cpeople">${members.map(row).join('')}</ul><p class="note">Only leaders and teachers see this list.</p>`) : ''}</aside></div></div>`;
    wirePosts(el, posts, again); wireJoin(el, again);
    const nw = el.querySelector('.cnew'); if (nw) nw.onclick = () => compose([c], { done: again });
    const ed = el.querySelector('.clubset'); if (ed) ed.onclick = () => editClub(c, again);
    el.querySelectorAll('[data-m]').forEach(b => { b.onclick = async () => { if (b.dataset.m === 'remove' && !await ui.confirm('Remove this person from the club?', 'Remove', true)) return; b.disabled = true; if (await tryTo(() => store().setClubMember(c.id, b.dataset.u, b.dataset.m), 'Saved')) again(); else b.disabled = false; }; });
  }
});
const thread = async (el, top, p, c, again) => {
  if (!p) { el.innerHTML = top + `<div class="band"><div class="wrap">${D.empty(me() ? 'This post is not here any more, or it is only for members.' : 'Log in to read this post.', me() ? `<a class="btn sm" href="#community/${E(c.slug)}">Open the club</a>` : '<a class="btn sm" href="#login">Log in</a>')}</div></div>`; return; }
  const list = p.access >= 2 ? await safe(() => store().clubThread(p.id), []) : [], open = p.access >= 2 && !p.hidden && (!p.locked || p.access === 3);
  el.innerHTML = top + `<div class="band"><div class="wrap cthread">${postCard(p, { club: false, full: true })}
    ${p.access < 2 ? '<p class="note">Replies are for members of the club.</p>' : `<section aria-label="Replies"><h3>${list.length ? plural(list.length, 'reply', 'replies') : 'No replies yet'}</h3><ul class="creplies">${list.map(x => `<li class="${x.hidden ? 'ishidden' : ''}" data-c="${E(x.id)}"><span class="avatar sm" aria-hidden="true">${E(initials(x.author))}</span><div class="cpmain"><p class="fmeta"><b>${E(x.author)}</b>${x.author_staff ? D.chip('Teacher') : ''}<span>${E(D.ago(x.created_at))}</span>${x.hidden ? D.chip('Hidden', 'red') : ''}</p>${text(x.body)}<p class="cacts">${x.mine ? '<button type="button" class="linkbtn" data-x="del">Delete</button>' : `${p.access === 3 ? `<button type="button" class="linkbtn" data-x="hide">${x.hidden ? 'Show again' : 'Hide'}</button>` : ''}${STEM.report.button({ type: 'community_comment', id: x.id, label: x.body, link: `#community/${p.slug}/${p.id}`, block: p.access < 3 })}`}</p></div></li>`).join('')}</ul>
      ${open ? `<form class="stackform creply"><label>Your reply<textarea name="body" rows="3" maxlength="2000" required></textarea></label><p class="formmsg" aria-live="polite"></p><div class="row end"><button class="btn y">Reply</button></div></form>` : p.locked ? '<p class="note">Replies are closed on this post.</p>' : ''}</section>`}</div></div>`;
  wirePosts(el, [p], again);
  el.querySelectorAll('[data-x]').forEach(b => { const x = list.find(y => y.id === b.closest('[data-c]').dataset.c); b.onclick = async () => {
    if (b.dataset.x === 'del') { if (await ui.confirm('Delete this reply?', 'Delete', true) && await tryTo(() => store().deleteClubComment(x.id))) again(); return; }
    const why = x.hidden ? '' : await askReason(); if (why !== null && await tryTo(() => store().moderateClub('community_comment', x.id, !x.hidden, why))) again(); }; });
  const f = el.querySelector('.creply'); if (f) f.onsubmit = async e => { e.preventDefault(); const b = f.querySelector('button'); b.disabled = true; try { await store().addClubComment(p.id, f.body.value); ui.toast('Replied'); again(); } catch (er) { f.querySelector('.formmsg').textContent = ui.err(er); b.disabled = false; } };
};
})();
