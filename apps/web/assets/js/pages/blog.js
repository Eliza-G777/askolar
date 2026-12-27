/* Blog: every student and teacher can write posts about their projects, experiments and ideas.
   #blog               all posts (anyone can read)
   #blog-<username>    one person's blog
   #post-<id>          a post with likes and comments
   #write, #write-<id> write or edit a post (with a cover picture, tags, draft or published) */
(() => {
const ui = STEM.ui, { E } = ui, store = () => STEM.store;
const WRITERS = ['student', 'teacher', 'admin', 'educator'];
STEM.canWrite = u => !!u && WRITERS.includes(u.role);
const fmt = d => ui.fmtDate(String(d || '').slice(0, 10));
// light formatting: "## Heading", **bold**, lists and paragraphs (everything else is plain text)
const body = t => ui.richText(t).replace(/<p>##\s*(.+?)<\/p>/g, '<h3>$1</h3>').replace(/\*\*(.+?)\*\*/g, '<b>$1</b>');
const card = p => `<a class="bcard" href="#post-${E(p.id)}">${p.cover ? `<span class="bcover" style="background-image:url('${E(p.cover)}')"></span>` : '<span class="bcover none" aria-hidden="true">✎</span>'}
  <span class="bbody"><b>${E(p.title)}</b><small>${E(p.author_name || p.author_username || '')} · ${fmt(p.created_at)}${p.published === false ? ' · <em>draft</em>' : ''}</small><span class="bex">${E(p.excerpt || '')}${(p.excerpt || '').length >= 220 ? '…' : ''}</span>
  <span class="bmeta">${(p.tags || []).slice(0, 3).map(t => `<i>#${E(t)}</i>`).join('')}<span>♥ ${p.likes || 0} · 💬 ${p.comments || 0}</span></span></span></a>`;
// an empty blog: a few ways to begin; an idea becomes the title of the draft
const IDEAS = ['A lab I tried and what surprised me', 'Something I built', 'A topic I finally understood'];
const first = () => { const me = STEM.state.user, can = STEM.canWrite(me);
  return `<div class="dempty" style="grid-column:1/-1"><p><b>No posts yet. Be the first to write one!</b></p><p>Write about a lab, a project or something you learned. A picture and a few lines are enough.</p>${can ? `<div class="row">${IDEAS.map(t => `<a class="btn ghost sm bidea" href="#write">${t}</a>`).join('')}</div>` : ''}</div>`; };
document.addEventListener('click', e => { const b = e.target.closest('.bidea'), k = 'branaBlogDraft:new'; if (b) try { if (!localStorage.getItem(k)) localStorage.setItem(k, JSON.stringify({ title: b.textContent })); } catch (er) {} });
const listPage = async (el, username) => {
  const me = STEM.state.user;
  el.innerHTML = ui.band(username ? 'Blog' : 'Blog', username ? '' : 'Stories, projects and ideas from our students and teachers.') + `<div class="band"><div class="wrap">${ui.loading}</div></div>`;
  let posts = []; try { posts = await store().blogList(username || null); } catch (e) { el.querySelector('.band:last-child .wrap').innerHTML = `<p class="empty">${E(ui.err(e))}</p>`; return; }
  if (username) { const a = posts[0]; el.querySelector('.subhead h2').textContent = a ? `${a.author_name}’s blog` : `@${username}’s blog`; }
  const tags = [...new Set(posts.flatMap(p => p.tags || []))].slice(0, 16);
  const w = el.querySelector('.band:last-child .wrap');
  w.innerHTML = `<div class="row between blogtools"><div class="row tight"><input type="search" class="bq" placeholder="Search posts" aria-label="Search posts">${tags.length ? `<div class="chips btags"><button class="on" data-t="">All</button>${tags.map(t => `<button data-t="${E(t)}">#${E(t)}</button>`).join('')}</div>` : ''}</div>
    <div class="row tight">${username ? `<a class="btn ghost" href="#u-${E(username)}">CV</a><a class="btn ghost" href="#blog">All posts</a>` : ''}${STEM.canWrite(me) ? '<a class="btn y" href="#write">✎ Write a post</a>' : !me ? '<a class="btn ghost" href="#login">Log in to write</a>' : ''}</div></div>
    <div class="bgrid"></div>`;
  let tag = '';
  const draw = () => { const q = w.querySelector('.bq').value.toLowerCase().trim(); const m = posts.filter(p => (!tag || (p.tags || []).includes(tag)) && (!q || (p.title + ' ' + p.excerpt + ' ' + p.author_name).toLowerCase().includes(q)));
    w.querySelector('.bgrid').innerHTML = m.length ? m.map(card).join('') : posts.length ? '<p class="empty">No posts match.</p>' : first(); };
  w.querySelector('.bq').oninput = draw;
  w.querySelectorAll('.btags button').forEach(b => b.onclick = () => { tag = b.dataset.t; w.querySelectorAll('.btags button').forEach(x => x.classList.toggle('on', x === b)); draw(); });
  draw();
};
STEM.pages.push({ name: 'blog', match: r => r === 'blog' ? {} : null, render: el => listPage(el, null) });
STEM.pages.push({ name: 'userblog', match: r => r.startsWith('blog-') ? { u: decodeURIComponent(r.slice(5)) } : null, render: (el, { u }) => listPage(el, u) });

STEM.pages.push({
  name: 'post', match: r => r.startsWith('post-') ? { id: r.slice(5) } : null,
  async render(el, { id }) {
    el.innerHTML = `<div class="band"><div class="wrap narrow">${ui.loading}</div></div>`;
    let p; try { p = await store().blogGet(id); } catch (e) { el.innerHTML = ui.band('Post not found', 'It may be a draft, or it was removed.') + '<div class="band"><div class="wrap"><a class="btn" href="#blog">All posts</a></div></div>'; return; }
    const me = STEM.state.user, mine = me && me.id === p.user_id, staff = ui.isSchoolStaff();
    const w = el.querySelector('.wrap');
    w.innerHTML = `<article class="post-full">
      <div class="row noprint"><a class="linkbtn" href="#blog">← All posts</a>${mine ? `<a class="btn ghost sm" href="#write-${E(p.id)}">Edit</a>` : ''}${mine || staff ? '<button class="btn ghost sm pdel">Delete</button>' : ''}${staff && !mine && p.published ? '<button class="btn ghost sm phide">Hide (move to drafts)</button>' : ''}</div>
      ${p.cover ? STEM.lowData.hold(`<img class="pcover" src="${E(p.cover)}" alt="">`, p.cover, 'Show picture') : ''}
      <h1>${E(p.title)}</h1>
      <p class="pby">${p.author_photo ? `<span class="pav" style="background-image:url('${E(p.author_photo)}')"></span>` : `<span class="pav">${E((p.author_name || '?')[0])}</span>`}<span><a href="#blog-${E(p.author_username)}"><b>${E(p.author_name)}</b></a><small>${fmt(p.created_at)}${p.published ? '' : ' · draft (only you can see it)'} · <a href="#u-${E(p.author_username)}">CV</a></small></span></p>
      ${(p.tags || []).length ? `<p class="btagline">${p.tags.map(t => `<span>#${E(t)}</span>`).join(' ')}</p>` : ''}
      <div class="pbody">${body(p.body)}</div>
      <div class="pacts"><button class="likebtn ${p.liked ? 'on' : ''}" aria-pressed="${!!p.liked}"><span aria-hidden="true">${p.liked ? '♥' : '♡'}</span> <b>${p.likes || ''}</b> <span class="lt">${p.liked ? 'Liked' : 'Like'}</span></button><button class="btn ghost sm shr">Copy link</button>${!mine && STEM.report ? STEM.report.button({ type: 'blog_post', id: p.id, label: p.title, link: '#post-' + p.id }) : ''}</div>
      <section class="pcomments"><h3>Comments (${p.comments.length})</h3>
        ${p.comments.map(c => `<div class="pcom"><b>${E(c.author_name)}</b> <small class="muted">${fmt(c.created_at)}</small>${me && (me.id === c.user_id || staff) ? ` <button class="linkbtn cdel" data-id="${E(c.id)}">delete</button>` : ''}${(!me || me.id !== c.user_id) && STEM.report ? ' ' + STEM.report.button({ type: 'blog_comment', id: c.id, label: c.body, link: '#post-' + p.id }) : ''}<p>${E(c.body)}</p></div>`).join('') || '<p class="note">No comments yet.</p>'}
        ${me ? (p.published ? `<form class="cform"><textarea name="c" rows="2" maxlength="1000" placeholder="Write a kind, helpful comment" required></textarea><button class="btn y sm">Comment</button></form>` : '') : '<p class="note"><a href="#login">Log in</a> to like and comment.</p>'}</section></article>`;
    const like = w.querySelector('.likebtn');
    like.onclick = async () => { if (!me) { location.hash = 'login'; return; } const on = !p.liked; try { await store().blogLike(id, on); p.liked = on; p.likes = (+p.likes || 0) + (on ? 1 : -1); like.classList.toggle('on', on); like.setAttribute('aria-pressed', on); like.querySelector('[aria-hidden]').textContent = on ? '♥' : '♡'; like.querySelector('b').textContent = p.likes || ''; like.querySelector('.lt').textContent = on ? 'Liked' : 'Like'; if (on && STEM.sound) STEM.sound.play('pop'); } catch (e) { ui.toast(ui.err(e), 'bad'); } };
    w.querySelector('.shr').onclick = () => ui.copy(`${location.origin}${location.pathname}#post-${id}`);
    if (STEM.report) STEM.report.wire(w);
    const cf = w.querySelector('.cform'); if (cf) cf.onsubmit = async e => { e.preventDefault(); try { await store().blogComment(id, cf.c.value); STEM.route({ keepScroll: true }); } catch (er) { ui.toast(ui.err(er), 'bad'); } };
    w.querySelectorAll('.cdel').forEach(b => b.onclick = async () => { try { await store().blogDeleteComment(b.dataset.id); STEM.route({ keepScroll: true }); } catch (e) { ui.toast(ui.err(e), 'bad'); } });
    const d = w.querySelector('.pdel'); if (d) d.onclick = async () => { if (!(await ui.confirm('Delete this post for good?', 'Delete', true))) return; try { await store().blogDelete(id); location.hash = 'blog'; } catch (e) { ui.toast(ui.err(e), 'bad'); } };
    const h = w.querySelector('.phide'); if (h) h.onclick = async () => { try { await store().blogSave({ id, title: p.title, published: false }); ui.toast('Hidden'); STEM.route(); } catch (e) { ui.toast(ui.err(e), 'bad'); } };
  }
});

STEM.pages.push({
  name: 'write', match: r => r === 'write' ? {} : r.startsWith('write-') ? { id: r.slice(6) } : null, roles: WRITERS,
  async render(el, { id }) {
    let p = { title: '', body: '', cover: '', tags: [], published: true };
    if (id) { try { p = await store().blogGet(id); } catch (e) { el.innerHTML = ui.band('Post not found'); return; } }
    const DK = 'branaBlogDraft:' + (id || 'new'); if (!id) { try { p = { ...p, ...(JSON.parse(localStorage.getItem(DK) || 'null') || {}) }; } catch (e) {} }
    el.innerHTML = ui.band(id ? 'Edit post' : 'Write a blog post', 'Share a project, an experiment, something you learned, or a question. Be kind and do not share personal details like phone numbers.') + `<div class="band"><div class="wrap narrow">
      <form class="card stackform bform"><label>Title<input name="title" required maxlength="150" value="${E(p.title)}" placeholder="e.g. How I built a 150 Ω circuit"></label>
        <div class="row"><span class="bcov">${p.cover ? `<img src="${E(p.cover)}" alt="">` : ''}</span><button type="button" class="btn ghost sm cpick">Add a cover picture</button><button type="button" class="btn ghost sm cnone"${p.cover ? '' : ' hidden'}>Remove picture</button></div>
        <label>Tags (separate with commas)<input name="tags" maxlength="120" value="${E((p.tags || []).join(', '))}" placeholder="e.g. physics, circuits, project"></label>
        <label>Your post<textarea name="body" rows="14" maxlength="20000" placeholder="Write here. Start a line with ## for a heading, - for a list, and use **bold**.">${E(p.body)}</textarea></label>
        <div class="row"><label class="check"><input type="checkbox" name="pub" ${p.published !== false ? 'checked' : ''}> Publish (untick to keep it as a draft)</label></div>
        <div class="row"><button class="btn y">${id ? 'Save' : 'Post it'}</button><button type="button" class="btn ghost prev">Preview</button><a class="btn ghost" href="${id ? '#post-' + E(id) : '#blog'}">Cancel</a></div>
        <div class="bpreview" hidden></div></form></div></div>`;
    const f = el.querySelector('form'); let cover = p.cover || '';
    const keep = () => { if (!id) try { localStorage.setItem(DK, JSON.stringify({ title: f.title.value, body: f.body.value, tags: f.tags.value.split(',').map(t => t.trim()).filter(Boolean), cover })); } catch (e) {} };
    f.addEventListener('input', keep);
    f.querySelector('.cpick').onclick = async () => { try { const d = await STEM.pickImage(900, { square: false }); if (d) { cover = d; f.querySelector('.bcov').innerHTML = `<img src="${d}" alt="">`; f.querySelector('.cnone').hidden = false; keep(); } } catch (e) { ui.toast(ui.err(e), 'bad'); } };
    f.querySelector('.cnone').onclick = () => { cover = ''; f.querySelector('.bcov').innerHTML = ''; f.querySelector('.cnone').hidden = true; keep(); };
    f.querySelector('.prev').onclick = () => { const b = f.querySelector('.bpreview'); b.hidden = !b.hidden; b.innerHTML = `<h2>${E(f.title.value)}</h2>${body(f.body.value)}`; };
    f.onsubmit = async e => { e.preventDefault();
      const row = { ...(id ? { id } : {}), title: f.title.value.trim(), body: f.body.value.trim(), cover, tags: f.tags.value.split(',').map(t => t.trim().toLowerCase().replace(/^#/, '')).filter(Boolean).slice(0, 8), published: f.pub.checked };
      try { const saved = await store().blogSave(row); try { localStorage.removeItem(DK); } catch (er) {} ui.toast(row.published ? 'Posted!' : 'Saved as a draft'); location.hash = 'post-' + saved.id; } catch (er) { ui.toast(ui.err(er), 'bad'); } };
  }
});
})();
