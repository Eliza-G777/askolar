/* Clubs and their feed in the data layer, for LIVE (Supabase checks every rule) and DEMO (this browser copies the
   rules). See backend/supabase/migrations/*_askolar_community.sql.
   Access to a club: 0 nothing, 1 read announcements and events, 2 member, 3 leader, school staff or the Supademy team.
   A visitor gets only what a leader made public, through publicClubPosts: never a name. */
(() => {
const KINDS = ['post', 'question', 'announcement', 'event'];
const CONTACT = 'Please do not share phone numbers or email addresses here';
// the same two patterns as has_contact_details() in the database
const hasContact = t => /[a-z0-9._%+-]+@[a-z0-9-]+\.[a-z]{2,}/i.test(t) || /(\+?251|(^|[^0-9.])0)[ .-]?[79]([ .-]?[0-9]){8}([^0-9]|$)/.test(t);
const postOk = p => {
  const kind = KINDS.includes(p.kind) ? p.kind : 'post', title = String(p.title || '').trim().slice(0, 140), body = String(p.body || '').trim().slice(0, 5000), place = String(p.place || '').trim().slice(0, 120);
  if (!title && !body) throw new Error('Write something first');
  if (hasContact(`${title} ${body} ${place}`)) throw new Error(CONTACT);
  let starts_at = null, ends_at = null;
  if (kind === 'event') {
    if (!title) throw new Error('Give the event a title');
    const s = new Date(p.starts_at || NaN); if (isNaN(s)) throw new Error('Choose when the event starts'); starts_at = s.toISOString();
    if (p.ends_at) { const e = new Date(p.ends_at); if (isNaN(e) || e < s) throw new Error('The event must end after it starts'); ends_at = e.toISOString(); }
  }
  return { kind, title, body, place: kind === 'event' ? place : '', starts_at, ends_at, is_public: !!p.is_public && (kind === 'announcement' || kind === 'event') };
};
const clubOk = c => {
  const name = String(c.name || '').trim(); if (name.length < 2 || name.length > 120) throw new Error('Give the club a name (2 letters or more)');
  return { name, name_am: String(c.name_am || '').trim().slice(0, 120), description: String(c.description || '').trim().slice(0, 2000),
    visibility: ['public', 'school', 'members'].includes(c.visibility) ? c.visibility : 'school', join_rule: ['open', 'ask', 'closed'].includes(c.join_rule) ? c.join_rule : 'ask' };
};
const slugOf = name => { const s = String(name).toLowerCase().normalize('NFKD').replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '').slice(0, 40).replace(/-+$/, ''); return `${s.length > 1 ? s : 'club'}-${Math.random().toString(36).slice(2, 6).padEnd(4, '0')}`; };
STEM.COMMUNITY = { KINDS, postOk, clubOk, hasContact };

/* ---------- LIVE ---------- */
const live = s => {
  const { sb, q, rpc } = s._space, me = () => s._space.me();
  const changed = rows => { if (!rows || !rows.length) throw new Error('You cannot change this'); return rows[0]; };
  return {
    clubStatus: ids => rpc('community_status', { p_ids: ids || null }),
    clubFeed: (o = {}) => rpc('community_feed', { p_community: o.community || null, p_kinds: o.kinds || null, p_post: o.post || null, p_before: o.before || null, p_limit: o.limit || 30 }),
    clubThread: id => rpc('community_thread', { p_post: id }),
    // blocking a person (backend/supabase/migrations/*_askolar_person_blocks.sql): by what they wrote, never by their id
    blockAuthor: (type, id) => rpc('block_author', { p_type: type, p_id: id }),
    myBlocks: () => rpc('my_blocks'),
    unblockPerson: id => rpc('unblock_person', { p_id: id }),
    publicClubPosts: id => rpc('community_public', { p_community: id }),
    clubPeople: id => rpc('community_people', { p_community: id }),
    joinClub: id => rpc('join_community', { p_community: id }),
    leaveClub: id => rpc('leave_community', { p_community: id }),
    setClubMember: (id, user, action) => rpc('set_community_member', { p_community: id, p_user: user, p_action: action }),
    async saveClub(c) {
      const f = clubOk(c);
      if (c.id) return changed(await q(sb().from('communities').update(f).eq('id', c.id).select('slug'))).slug;
      const slug = slugOf(f.name);   // no .select() here: the maker becomes the leader only after the row is in
      await q(sb().from('communities').insert({ ...f, slug, kind: c.school_id ? 'club' : 'group', school_id: c.school_id || null })); return slug;
    },
    async saveClubPost(p) {
      const f = postOk(p);
      if (p.id) { const { kind, ...x } = f; return changed(await q(sb().from('community_posts').update(x).eq('id', p.id).select('id'))).id; }
      return (await q(sb().from('community_posts').insert({ ...f, community_id: p.community_id, pinned: !!p.pinned }).select('id')))[0].id;
    },
    async setClubPost(id, f) { const x = {}; ['pinned', 'locked', 'is_public'].forEach(k => { if (k in f) x[k] = !!f[k]; }); changed(await q(sb().from('community_posts').update(x).eq('id', id).select('id'))); },
    async deleteClubPost(id) { changed(await q(sb().from('community_posts').delete().eq('id', id).select('id'))); },
    async likeClubPost(id, on) { if (on) await q(sb().from('community_likes').upsert({ post_id: id, user_id: me().id }, { onConflict: 'post_id,user_id', ignoreDuplicates: true })); else await q(sb().from('community_likes').delete().eq('post_id', id).eq('user_id', me().id)); },
    async addClubComment(id, body) { const b = String(body || '').trim(); if (!b) throw new Error('Write something first'); if (hasContact(b)) throw new Error(CONTACT); await q(sb().from('community_comments').insert({ post_id: id, body: b.slice(0, 2000) })); },
    async deleteClubComment(id) { changed(await q(sb().from('community_comments').delete().eq('id', id).select('id'))); },
    moderateClub: (type, id, hidden, reason = '') => rpc('moderate_community', { p_type: type, p_id: id, p_hidden: !!hidden, p_reason: reason })
  };
};

/* ---------- DEMO (the same rules, in this browser) ---------- */
/* @demo-only const demo = () => ({}); */
const demo = s => {
  const S = s._space, { save, uid, nowISO, schoolOf, staffIn } = S, me = () => S.me();
  const D = () => { const d = S.db(); ['communities', 'community_members', 'community_requests', 'community_posts', 'community_comments', 'community_likes'].forEach(k => { d[k] = d[k] || []; }); return d; };
  const run = async f => { const r = f(); save(); return r === undefined ? undefined : JSON.parse(JSON.stringify(r)); };
  const need = () => { if (!me()) throw new Error('Please log in'); return me(); };
  const club = id => D().communities.find(c => c.id === id), user = id => (D().users || []).find(u => u.id === id);
  const PA = () => !!me() && me().role === 'admin';
  const member = (c, u) => D().community_members.find(m => m.community_id === c && m.user_id === u);
  const SA = sid => PA() || (!!me() && !!sid && me().role === 'teacher' && schoolOf(me()) === sid && (D().memberships || []).some(m => m.user_id === me().id && m.school_id === sid && m.role === 'school_admin'));
  const access = id => {
    const c = club(id), u = me(); if (!c || !u || u.role === 'pending') return 0;
    if (PA() || (c.school_id && staffIn(c.school_id))) return 3;
    if (c.school_id && schoolOf(u) !== c.school_id) return 0;
    const m = member(id, u.id); if (m) return m.role === 'leader' ? 3 : 2;
    if (c.school_id) return c.visibility === 'members' ? 0 : 1;
    return c.visibility === 'public' && ['student', 'teacher', 'educator'].includes(u.role) ? 1 : 0;
  };
  const mayJoin = (c, u) => u.role === 'admin' || (c.school_id ? schoolOf(u) === c.school_id && ['student', 'teacher'].includes(u.role) : ['student', 'teacher', 'educator'].includes(u.role));
  const shown = id => { const u = user(id), x = me(); if (!u) return 'Someone'; if (u.role !== 'student' || (x && (x.id === u.id || ['teacher', 'admin'].includes(x.role) || (schoolOf(u) && schoolOf(u) === schoolOf(x))))) return u.full_name || u.username;
    const p = String(u.full_name || u.username || '').trim().split(/\s+/); return p[0] + (p[1] ? ' ' + p[1][0] + '.' : ''); };
  const isStaffUser = id => ['teacher', 'admin', 'educator'].includes((user(id) || {}).role);
  const post = id => D().community_posts.find(p => p.id === id);
  const blocks = () => { const d = D(); return d.person_blocks = d.person_blocks || []; };
  const blocked = id => !!me() && blocks().some(b => b.user_id === me().id && b.blocked_id === id);
  // a student is first name and initial here, also inside one school
  const blockName = id => { const u = user(id) || {}, n = String(u.full_name || u.username || '').trim().split(/\s+/); return ['student', 'pending'].includes(u.role) && n[1] ? `${n[0]} ${n[1][0]}.` : n.join(' '); };
  const pAccess = id => { const p = post(id); if (!p) return 0; const a = access(p.community_id); if (a === 3) return 3; if (p.hidden) return p.author_id === (me() || {}).id && a > 0 ? 1 : 0; return a === 2 ? 2 : a === 1 && ['announcement', 'event'].includes(p.kind) ? 1 : 0; };
  const leaders = id => D().community_members.filter(m => m.community_id === id && m.role === 'leader');
  const tooMany = (list, n, text) => { if (list.filter(x => x.author_id === me().id && Date.now() - Date.parse(x.created_at) < 36e5).length >= n) throw new Error(text); };
  const notify = (...a) => STEM.demoNotify && STEM.demoNotify(...a), audit = (...a) => STEM.demoAudit && STEM.demoAudit(...a);
  const lead = id => { if (access(id) < 3) throw new Error('Only the club\'s leaders can do this'); };
  const LAST = 'A club needs a leader. Make someone else a leader first.';

  // one example of everything, in the demo school's club
  const seed = () => {
    const d = D(); if (d.community_seeded || !d.users) return;
    const c = d.communities.find(x => x.id === STEM.DEMO_CLUB.id), t = d.users.find(u => u.username === 'teacher'), a = d.users.find(u => u.username === 'abebe'); if (!c || !t || !a) return;
    d.community_seeded = true; c.join_rule = c.join_rule || 'ask';
    const ago = h => new Date(Date.now() - h * 36e5).toISOString(), on = new Date(Date.now() + 5 * 864e5); on.setHours(15, 0, 0, 0);
    const P = (o, h) => ({ id: uid(), community_id: c.id, author_id: t.id, kind: 'post', title: '', body: '', starts_at: null, ends_at: null, place: '', is_public: false, pinned: false, locked: false, hidden: false, created_at: ago(h), edited_at: null, ...o });
    const q1 = P({ author_id: a.id, kind: 'question', title: 'How do I stop my line follower from shaking?', body: 'It follows the line but swings left and right the whole time. The two sensors are about 3 cm apart.' }, 20);
    d.community_members.push({ community_id: c.id, user_id: t.id, role: 'leader', joined_at: ago(900) }, { community_id: c.id, user_id: a.id, role: 'member', joined_at: ago(700) });
    d.community_posts.push(P({ kind: 'announcement', title: 'What we build this term', body: 'We start with circuits on breadboards, then line-following robots, and finish with a science fair table for each team. New members are welcome until week 4.', is_public: true, pinned: true }, 90),
      P({ kind: 'event', title: 'Robot build afternoon', body: 'Bring your notebook. The club has kits for six teams of three. We finish with a short race.', place: 'Physics lab', starts_at: on.toISOString(), ends_at: new Date(+on + 72e5).toISOString(), is_public: true }, 44), q1);
    d.community_comments.push({ id: uid(), post_id: q1.id, author_id: t.id, body: 'Try turning more gently: when one sensor sees the line, slow that wheel instead of stopping it. Then move the sensors closer together and compare.', hidden: false, created_at: ago(18) });
    save();
  };

  return {
    _seedCommunity: seed,
    clubStatus: ids => run(() => D().communities.filter(c => c.status === 'active' && (!ids || ids.includes(c.id)) && (c.visibility === 'public' || access(c.id) > 0)).map(c => ({ id: c.id, members: D().community_members.filter(m => m.community_id === c.id).length, access: access(c.id),
      role: me() && member(c.id, me().id) ? member(c.id, me().id).role : null, asked: !!me() && D().community_requests.some(r => r.community_id === c.id && r.user_id === me().id), can_join: !!me() && (c.join_rule || 'ask') !== 'closed' && c.visibility !== 'members' && mayJoin(c, me()) }))),
    clubFeed: (o = {}) => run(() => {
      need();
      const ok = id => { const c = club(id); return !!c && c.status === 'active' && (o.community ? id === o.community : o.post || (c.school_id && c.school_id === schoolOf(me())) || !!member(id, me().id)); };
      return D().community_posts.filter(p => { const a = access(p.community_id); return ok(p.community_id) && a > 0 && (!o.kinds || o.kinds.includes(p.kind)) && (!o.post || p.id === o.post) && (!o.before || p.created_at < o.before) && (a >= 2 || ['announcement', 'event'].includes(p.kind)) && (!p.hidden || a === 3 || p.author_id === me().id)
        && (a === 3 || (['announcement', 'event'].includes(p.kind) && isStaffUser(p.author_id)) || !blocked(p.author_id)); })
        .sort((x, y) => (o.community ? !!y.pinned - !!x.pinned : 0) || y.created_at.localeCompare(x.created_at)).slice(0, o.limit || 30)
        .map(({ author_id, ...p }) => { const c = club(p.community_id), a = access(c.id), L = D().community_likes.filter(l => l.post_id === p.id);
          return { ...p, club: c.name, slug: c.slug, author: shown(author_id), author_staff: isStaffUser(author_id), mine: author_id === me().id, likes: L.length, liked: L.some(l => l.user_id === me().id), comments: a >= 2 ? D().community_comments.filter(x => x.post_id === p.id && !x.hidden && (a === 3 || !blocked(x.author_id))).length : 0, access: a }; });
    }),
    clubThread: id => run(() => { const a = pAccess(id); return a < 2 ? [] : D().community_comments.filter(x => x.post_id === id && (!x.hidden || a === 3 || x.author_id === me().id) && (a === 3 || !blocked(x.author_id))).sort((x, y) => x.created_at.localeCompare(y.created_at))
      .map(x => ({ id: x.id, body: x.body, created_at: x.created_at, hidden: x.hidden, author: shown(x.author_id), author_staff: isStaffUser(x.author_id), mine: x.author_id === me().id })); }),
    blockAuthor: (type, id) => run(() => {
      need(); let who, may = 0;
      if (type === 'community_post') { const p = post(id); who = p && p.author_id; may = pAccess(id); }
      else if (type === 'community_comment') { const x = D().community_comments.find(c => c.id === id); who = x && x.author_id; may = x ? pAccess(x.post_id) : 0; if (may < 2 || (x.hidden && may < 3)) may = 0; }
      else if (type === 'post_comment') {
        const x = (D().post_comments || []).find(c => c.id === id), p = x && D().class_posts.find(c => c.id === x.post_id), k = p && D().classes.find(c => c.id === p.class_id);
        who = x && x.author_id; may = !k ? 0 : k.owner_id === me().id || staffIn(k.school_id || schoolOf(user(k.owner_id))) ? 3 : D().class_members.some(m => m.class_id === k.id && m.user_id === me().id) ? 2 : 0;
      } else throw new Error('Nobody can be blocked from here');
      if (!who || !may) throw new Error('That post no longer exists');
      if (who === me().id) throw new Error('You cannot block yourself');
      if (may === 3) throw new Error('You look after this group. Hide what was written or remove the person instead');
      if (!blocked(who)) blocks().push({ id: uid(), user_id: me().id, blocked_id: who, created_at: nowISO() });
      return blockName(who); }),
    myBlocks: () => run(() => { need(); return blocks().filter(b => b.user_id === me().id).sort((x, y) => y.created_at.localeCompare(x.created_at)).map(b => ({ id: b.id, name: blockName(b.blocked_id), since: b.created_at })); }),
    unblockPerson: id => run(() => { need(); D().person_blocks = blocks().filter(b => !(b.id === id && b.user_id === me().id)); }),
    publicClubPosts: id => run(() => { const c = club(id); return !c || c.status !== 'active' || c.visibility !== 'public' ? [] : D().community_posts.filter(p => p.community_id === id && p.is_public && !p.hidden).sort((x, y) => y.created_at.localeCompare(x.created_at)).slice(0, 20)
      .map(({ id: i, kind, title, body, starts_at, ends_at, place, created_at }) => ({ id: i, kind, title, body, starts_at, ends_at, place, created_at })); }),
    clubPeople: id => run(() => access(id) < 3 ? [] : [...D().community_requests.filter(r => r.community_id === id).map(r => ({ ...r, role: '', asked: true, since: r.created_at })), ...D().community_members.filter(m => m.community_id === id).map(m => ({ ...m, asked: false, since: m.joined_at }))]
      .map(x => ({ user_id: x.user_id, name: shown(x.user_id), grade: (user(x.user_id) || {}).grade || '', account: (user(x.user_id) || {}).role, role: x.role, asked: x.asked, since: x.since })).sort((x, y) => y.asked - x.asked || x.role.localeCompare(y.role) || x.name.localeCompare(y.name))),
    joinClub: id => run(() => { const u = need(), c = club(id); if (!c || c.status !== 'active' || c.visibility === 'members' || !mayJoin(c, u)) throw new Error('This club is only for people of its school');
      if (member(id, u.id)) return 'member'; const rule = c.join_rule || 'ask';
      if (rule === 'open') { D().community_members.push({ community_id: id, user_id: u.id, role: 'member', joined_at: nowISO() }); D().community_requests = D().community_requests.filter(r => !(r.community_id === id && r.user_id === u.id)); return 'member'; }
      if (rule === 'closed') throw new Error('Only the club\'s leaders can add people');
      if (!D().community_requests.some(r => r.community_id === id && r.user_id === u.id)) { D().community_requests.push({ community_id: id, user_id: u.id, created_at: nowISO() }); leaders(id).forEach(m => notify(m.user_id, 'community.request', 'Someone asked to join ' + c.name, u.full_name, '#community/' + c.slug)); }
      return 'asked'; }),
    leaveClub: id => run(() => { const u = need(), L = leaders(id); if (L.some(m => m.user_id === u.id) && L.length === 1) throw new Error(LAST); const not = x => !(x.community_id === id && x.user_id === u.id); D().community_members = D().community_members.filter(not); D().community_requests = D().community_requests.filter(not); }),
    setClubMember: (id, userId, action) => run(() => { lead(id); const c = club(id), not = x => !(x.community_id === id && x.user_id === userId);
      if (action === 'accept' || action === 'decline') {
        if (!D().community_requests.some(x => !not(x))) throw new Error('That request is no longer open'); D().community_requests = D().community_requests.filter(not);
        if (action === 'accept') { if (!mayJoin(c, user(userId) || {})) throw new Error('This club is only for people of its school'); if (!member(id, userId)) D().community_members.push({ community_id: id, user_id: userId, role: 'member', joined_at: nowISO() }); notify(userId, 'community.joined', 'You are now a member of ' + c.name, '', '#community/' + c.slug); }
      } else if (['leader', 'member', 'remove'].includes(action)) {
        const m = member(id, userId); if (!m) throw new Error('That person is not a member');
        if (action !== 'leader' && m.role === 'leader' && leaders(id).length === 1) throw new Error(LAST);
        if (action === 'remove') D().community_members = D().community_members.filter(not); else m.role = action;
      } else throw new Error('Unknown action');
      audit('community.' + action, 'community', id, { user_id: userId, name: c.name }); }),
    saveClub: c => run(() => { const f = clubOk(c); need();
      if (c.id) { const x = club(c.id); if (!x || !(SA(x.school_id) || (member(c.id, me().id) || {}).role === 'leader')) throw new Error('You cannot change this'); Object.assign(x, f); return x.slug; }
      if (!(PA() || SA(c.school_id))) throw new Error('Only a school\'s admins can make a club');
      const x = { id: uid(), slug: slugOf(f.name), kind: c.school_id ? 'club' : 'group', school_id: c.school_id || null, status: 'active', created_at: nowISO(), ...f }; D().communities.push(x);
      if (mayJoin(x, me())) D().community_members.push({ community_id: x.id, user_id: me().id, role: 'leader', joined_at: nowISO() }); return x.slug; }),
    saveClubPost: p => run(() => { need(); const f = postOk(p);
      if (p.id) { const x = post(p.id); if (!x || x.hidden || x.author_id !== me().id || access(x.community_id) < 2) throw new Error('You cannot change this'); const a = access(x.community_id); Object.assign(x, { title: f.title, body: f.body, place: f.place, edited_at: nowISO() }, x.kind === 'event' ? { starts_at: f.starts_at, ends_at: f.ends_at } : {}, a === 3 ? { is_public: f.is_public } : {}); return x.id; }
      const a = access(p.community_id), c = club(p.community_id); if (a < 2) throw new Error('Join the club to post in it');
      if (a < 3 && ['announcement', 'event'].includes(f.kind)) throw new Error('Only the club\'s leaders can post announcements and events');
      tooMany(D().community_posts, 20, 'You have posted many times in the last hour. Please wait a little.');
      const x = { id: uid(), community_id: c.id, author_id: me().id, ...f, is_public: a === 3 && f.is_public, pinned: a === 3 && !!p.pinned, locked: false, hidden: false, created_at: nowISO(), edited_at: null }; D().community_posts.push(x);
      if (['announcement', 'event'].includes(f.kind)) D().community_members.filter(m => m.community_id === c.id && m.user_id !== me().id && (isStaffUser(me().id) || !blocks().some(b => b.user_id === m.user_id && b.blocked_id === me().id))).forEach(m => notify(m.user_id, 'community.' + f.kind, `${c.name}: ${f.title || f.kind}`, f.body.replace(/\s+/g, ' ').slice(0, 1000), `#community/${c.slug}/${x.id}`));
      return x.id; }),
    setClubPost: (id, f) => run(() => { const x = post(id); if (!x || access(x.community_id) < 3) throw new Error('You cannot change this'); ['pinned', 'locked', 'is_public'].forEach(k => { if (k in f && !(k === 'is_public' && !['announcement', 'event'].includes(x.kind))) x[k] = !!f[k]; }); }),
    deleteClubPost: id => run(() => { const x = post(id); if (!x || !me() || (x.author_id !== me().id && access(x.community_id) < 3)) throw new Error('You cannot change this'); const d = D(); d.community_posts = d.community_posts.filter(p => p.id !== id); d.community_comments = d.community_comments.filter(p => p.post_id !== id); d.community_likes = d.community_likes.filter(p => p.post_id !== id); }),
    likeClubPost: (id, on) => run(() => { need(); if (on && pAccess(id) < 1) throw new Error('You cannot change this'); D().community_likes = D().community_likes.filter(l => !(l.post_id === id && l.user_id === me().id)); if (on) D().community_likes.push({ post_id: id, user_id: me().id, created_at: nowISO() }); }),
    addClubComment: (id, body) => run(() => { const u = need(), b = String(body || '').trim(), p = post(id), a = pAccess(id); if (!b) throw new Error('Write something first'); if (hasContact(b)) throw new Error(CONTACT);
      if (a < 2 || p.hidden) throw new Error('Join the club to reply'); if (p.locked && a < 3) throw new Error('Replies are closed on this post');
      tooMany(D().community_comments, 60, 'You have commented many times in the last hour. Please wait a little.');
      D().community_comments.push({ id: uid(), post_id: id, author_id: u.id, body: b.slice(0, 2000), hidden: false, created_at: nowISO() });
      if (p.author_id !== u.id && !blocks().some(b => b.user_id === p.author_id && b.blocked_id === u.id)) { const c = club(p.community_id); notify(p.author_id, 'community.comment', 'New reply in ' + c.name, b.slice(0, 140), `#community/${c.slug}/${id}`); } }),
    deleteClubComment: id => run(() => { const x = D().community_comments.find(y => y.id === id); if (!x || !me() || (x.author_id !== me().id && pAccess(x.post_id) < 3)) throw new Error('You cannot change this'); D().community_comments = D().community_comments.filter(y => y.id !== id); }),
    moderateClub: (type, id, hidden, reason = '') => run(() => { const x = type === 'community_comment' ? D().community_comments.find(y => y.id === id) : post(id), p = x && (type === 'community_comment' ? post(x.post_id) : x);
      if (!p || access(p.community_id) < 3) throw new Error('Only the club\'s leaders and the school\'s teachers can do this'); x.hidden = !!hidden; const c = club(p.community_id);
      audit(hidden ? 'community.hide' : 'community.show', type, id, { owner: x.author_id, reason: String(reason).slice(0, 300) });
      if (hidden && x.author_id !== me().id) notify(x.author_id, 'community.hidden', `Something you wrote in ${c.name} was hidden`, String(reason).trim() || 'Talk to a club leader or a teacher if you have a question.', '#community/' + c.slug); })
  };
};
/* @end-demo-only */

const make = STEM.makeStore;
STEM.makeStore = () => {
  const s = make(); if (s.mode !== 'live' && s.mode !== 'demo') return s;
  Object.assign(s, s.mode === 'live' ? live(s) : demo(s));
  // a club's own people see it in the list even when it is not public; visitors never get one for members only
  s.listClubs = async schoolId => { const [list, st] = await Promise.all([s.listCommunities(schoolId), s.clubStatus().catch(() => [])]); return list.map(c => ({ join_rule: 'ask', members: 0, access: 0, role: null, asked: false, can_join: false, ...c, ...(st.find(x => x.id === c.id) || {}) })); };
  if (s.mode === 'demo') {
    const init = s.init.bind(s), list = s.listCommunities, get = s.getCommunity, reset = s.resetDemo.bind(s), send = s.sendReport;
    const visible = async c => c.visibility === 'public' || (await s.clubStatus([c.id])).some(x => x.access > 0);
    s.init = async () => { try { await list(); s._seedCommunity(); } catch (e) { console.warn(e); } return init(); };
    s.resetDemo = () => { reset(); list().then(() => s._seedCommunity()); };
    s.listCommunities = async id => { const out = []; for (const c of await list(id)) if (await visible(c)) out.push(c); return out; };
    s.getCommunity = async slug => { const c = await get(slug); return c && await visible(c) ? c : null; };
    // a report about a club goes to the club's own school, and only about something they can see
    s.sendReport = async r => {
      if (!/^community_(post|comment)$/.test(r.target_type)) return send(r);
      const d = s._space.db(), pid = r.target_type === 'community_post' ? r.target_id : ((d.community_comments || []).find(x => x.id === r.target_id) || {}).post_id;
      const [p] = pid ? await s.clubFeed({ post: pid }) : []; if (!p) throw new Error('That post no longer exists');
      await send({ ...r, target_link: `#community/${p.slug}/${p.id}` });
      d.reports[0].school_id = (d.communities.find(c => c.id === p.community_id) || {}).school_id || null; s._space.save();
    };
  }
  return s;
};
})();
