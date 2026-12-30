// Shared links. Telegram, WhatsApp and others read the title and picture from these pages; a person is sent straight on to the
// same page of the site.
//   GET /c/:id         a competition        GET /t/:username   a tutor's public profile
//   GET /v/:code       a certificate        GET /s/:slug       a school's page
//   GET /k/:id         a tutor's course
// Only what a signed-out visitor may read is asked for, with the public key, so the database's rules decide.
// A certificate's card never carries the holder's name. If anything goes wrong the card is plain and the link still works.
import { logError } from '../lib/report.mjs';
import { BRAND } from '../lib/site.mjs';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const CODE = /^[A-Za-z0-9-]{6,40}$/;
const SLUG = /^[0-9a-z-]{8,40}$/;   // what the site's own competition route accepts
const TUTOR = /^[a-z0-9._-]{2,40}$/;                    // what the site's own tutor route accepts
const SCHOOL = /^[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$/;      // the database's rule for a school's address
const raster = u => /^https:\/\/[^\s"']+\.(png|jpe?g|webp)(\?[^\s"']*)?$/i.test(u || '');   // chat apps show no SVG and no data: picture
const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);
const short = (s, max = 180) => { const t = String(s ?? '').replace(/\s+/g, ' ').trim(); return t.length > max ? t.slice(0, max - 1).trimEnd() + '…' : t; };
// a description may hold light Markdown; a card shows plain words
const plain = s => String(s ?? '').replace(/!?\[([^\]]*)\]\([^)]*\)/g, '$1').replace(/^\s*(#{1,6}|>|[-*+]|\d+\.)\s+/gm, '').replace(/[*_`~]+/g, '');

const page = ({ target, title, text, image }) => `<!doctype html>
<html lang="en"><head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>${esc(title)}</title>
<meta name="description" content="${esc(text)}">
<meta property="og:type" content="website">
<meta property="og:site_name" content="${esc(BRAND)}">
<meta property="og:title" content="${esc(title)}">
<meta property="og:description" content="${esc(text)}">
<meta property="og:image" content="${esc(image)}">
<meta name="twitter:card" content="summary">
</head><body>
<p><a id="go" href="${esc(target)}">${esc(title)}</a></p>
<script>location.replace(document.getElementById('go').getAttribute('href'));</script>
</body></html>`;

// the project address and the public key, the same two settings the site itself is given
const settings = () => {
  const m = /^(https?:\/\/[^/\s]+)/i.exec(String(process.env.SUPABASE_URL || '').trim());
  const key = String(process.env.SUPABASE_ANON_KEY || '').trim();
  return m && key ? { url: m[1], key } : null;
};

const ask = async (path, body) => {
  const s = settings();
  if (!s) return null;
  const res = await fetch(s.url + '/rest/v1/' + path, {
    method: body ? 'POST' : 'GET', body: body ? JSON.stringify(body) : undefined, signal: AbortSignal.timeout(4000),
    headers: { apikey: s.key, Authorization: 'Bearer ' + s.key, 'Content-Type': 'application/json' },
  });
  return res.ok ? res.json() : null;
};

export default async (req) => {
  const at = new URL(req.url);
  const [, kind, raw = ''] = at.pathname.split('/');
  let id = '';
  try { id = decodeURIComponent(raw); } catch (e) {}   // a broken address: treated as no id
  const picture = at.origin + '/assets/icons/icon-512.png';
  let card;
  if (kind === 'v') {
    const ok = CODE.test(id);
    card = { target: ok ? '/#verify-' + id : '/', title: `${BRAND} certificate`, text: `Check this certificate on ${BRAND}.`, image: picture };
    if (ok) {
      try {
        const c = await ask('rpc/verify_certificate', { p_code: id });
        if (c && c.valid) {
          card.title = short(c.title ? 'Certificate: ' + c.title : 'Certificate: ' + c.subject_name, 90);
          card.text = `A real ${BRAND} certificate. Open to see it.`;
        }
      } catch (e) { logError('card', e); }
    }
  } else if (kind === 't') {
    const ok = TUTOR.test(id);
    card = { target: ok ? '/#tutor/' + id : '/#tutors', title: `A tutor on ${BRAND}`, text: 'Open to see the profile and ask for a session.', image: picture };
    if (ok) {
      try {
        const t = await ask('rpc/tutor_page', { p_username: id });   // only an approved, listed tutor is answered to a visitor
        if (t && t.full_name) {
          card.title = short(t.full_name + `, tutor on ${BRAND}`, 90);
          card.text = short(t.headline || card.text);
          if (raster(t.photo)) card.image = t.photo;
        }
      } catch (e) { logError('card', e); }
    }
  } else if (kind === 'k') {
    const ok = UUID.test(id);
    card = { target: ok ? '/#tutor-course/' + id : '/#tutors', title: `A course on ${BRAND}`, text: 'Open to see what it covers and ask for a place.', image: picture };
    if (ok) {
      try {
        const c = await ask('rpc/tutor_course_page', { p_course: id });   // only a published course of a listed tutor is answered to a visitor
        if (c && c.title) {
          card.title = short(c.title, 90);
          const about = plain(c.description).trim();
          card.text = short((c.tutor_name ? 'A course with ' + c.tutor_name + '. ' : '') + (about || card.text));
        }
      } catch (e) { logError('card', e); }
    }
  } else if (kind === 's') {
    const ok = SCHOOL.test(id);
    card = { target: ok ? '/#s/' + id : '/#schools', title: `A school on ${BRAND}`, text: 'Open to see the school\'s page.', image: picture };
    if (ok) {
      try {
        const rows = await ask('schools?select=name,tagline,logo,cover&limit=1&status=eq.active&slug=eq.' + id);
        const sc = Array.isArray(rows) ? rows[0] : null;
        if (sc) {
          card.title = short(sc.name, 90);
          card.text = short(sc.tagline || card.text);
          const img = [sc.cover, sc.logo].find(raster);
          if (img) card.image = img;
        }
      } catch (e) { logError('card', e); }
    }
  } else {
    card = { target: SLUG.test(id) ? '/#competition/' + id : '/#challenges', title: `A competition on ${BRAND}`, text: 'Open to see it and take part.', image: picture };
    if (UUID.test(id)) {   // only the database's own ids are looked up
      try {
        const rows = await ask('competitions?select=title,summary,banner_url&limit=1&id=eq.' + id);
        const c = Array.isArray(rows) ? rows[0] : null;
        if (c) {
          card.title = short(c.title, 90);
          card.text = short(c.summary || card.text);
          if (raster(c.banner_url)) card.image = c.banner_url;
        }
      } catch (e) { logError('card', e); }
    }
  }
  return new Response(page(card), { status: 200, headers: { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'public, max-age=300', 'X-Content-Type-Options': 'nosniff' } });
};

export const config = { path: ['/c/:id', '/v/:code', '/t/:username', '/s/:slug', '/k/:id'] };
