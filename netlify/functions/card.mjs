// GET /c/:id   a shared competition. Telegram, WhatsApp and others read the title and picture from this page;
// GET /v/:code a shared certificate.  a person is sent straight on to the same page of the site.
// Only what a signed-out visitor may read is asked for, with the public key, so the database's rules decide.
// A certificate's card never carries the holder's name. If anything goes wrong the card is plain and the link still works.
import { logError } from '../lib/report.mjs';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const CODE = /^[A-Za-z0-9-]{6,40}$/;
const SLUG = /^[0-9a-z-]{8,40}$/;   // what the site's own competition route accepts
const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);
const short = (s, max = 180) => { const t = String(s ?? '').replace(/\s+/g, ' ').trim(); return t.length > max ? t.slice(0, max - 1).trimEnd() + '…' : t; };

const page = ({ target, title, text, image }) => `<!doctype html>
<html lang="en"><head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>${esc(title)}</title>
<meta name="description" content="${esc(text)}">
<meta property="og:type" content="website">
<meta property="og:site_name" content="Askolar">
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
    card = { target: ok ? '/#verify-' + id : '/', title: 'Askolar certificate', text: 'Check this certificate on Askolar.', image: picture };
    if (ok) {
      try {
        const c = await ask('rpc/verify_certificate', { p_code: id });
        if (c && c.valid) {
          card.title = short(c.title ? 'Certificate: ' + c.title : 'Certificate: ' + c.subject_name, 90);
          card.text = 'A real Askolar certificate. Open to see it.';
        }
      } catch (e) { logError('card', e); }
    }
  } else {
    card = { target: SLUG.test(id) ? '/#competition/' + id : '/#challenges', title: 'A competition on Askolar', text: 'Open to see it and take part.', image: picture };
    if (UUID.test(id)) {   // only the database's own ids are looked up
      try {
        const rows = await ask('competitions?select=title,summary,banner_url&limit=1&id=eq.' + id);
        const c = Array.isArray(rows) ? rows[0] : null;
        if (c) {
          card.title = short(c.title, 90);
          card.text = short(c.summary || card.text);
          if (/^https:\/\/[^\s"']+\.(png|jpe?g|webp)$/i.test(c.banner_url || '')) card.image = c.banner_url;   // chat apps show no SVG
        }
      } catch (e) { logError('card', e); }
    }
  }
  return new Response(page(card), { status: 200, headers: { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'public, max-age=300', 'X-Content-Type-Options': 'nosniff' } });
};

export const config = { path: ['/c/:id', '/v/:code'] };
