// A public address opens the site itself, not a copy of it made for search engines. Its file is the app's page (app.html) with three things
// put in: the title and tags of that address, the name of its page in the app (data-page), and its words, which a visitor reads until the
// app has drawn the page and which a search engine reads without running anything.
// Used by the build for the pages that are always the same (tools/build-web.mjs) and by the edge functions for schools and competitions.
import { BRAND, SITE } from './site.mjs';
export const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);
export const NOINDEX = '<meta name="robots" content="noindex">';

// p: { path, title, description, picture, pictureText }
export const tagsOf = p => {
  const at = SITE + p.path, pic = `${SITE}/${p.picture}`;
  return [`<title>${esc(p.title)}</title>`, `<meta name="description" content="${esc(p.description)}">`, p.hidden ? NOINDEX : `<link rel="canonical" href="${esc(at)}">`,
    ...[['og:type', 'website'], ['og:site_name', BRAND], ['og:title', p.title], ['og:description', p.description], ['og:url', at], ['og:image', pic], ['og:image:width', '1200'], ['og:image:height', '630'], ['og:image:alt', p.pictureText]]
      .map(([k, v]) => `<meta property="${k}" content="${esc(v)}">`),
    ...[['twitter:card', 'summary_large_image'], ['twitter:title', p.title], ['twitter:description', p.description], ['twitter:image', pic]].map(([k, v]) => `<meta name="${k}" content="${esc(v)}">`)].join('\n');
};

// Only what is true of the site: no ratings, no street address, no school (EducationalOrganization is for a school or a college).
const FACTS = [
  { '@type': 'Organization', '@id': SITE + '/#organization', name: BRAND, url: SITE + '/', logo: SITE + '/assets/icons/search-512.png' },
  { '@type': 'WebSite', '@id': SITE + '/#website', name: BRAND, url: SITE + '/', inLanguage: 'en', publisher: { '@id': SITE + '/#organization' } }];
export const factsOf = more => `<script type="application/ld+json">${JSON.stringify({ '@context': 'https://schema.org', '@graph': [...FACTS, ...more] }).replace(/</g, '\\u003c')}</script>`;

// The banner and the text under it, in the site's own classes.
export const frame = (banner, rest) => `<div class="band subhead"><div class="wrap">${banner}</div></div><div class="band"><div class="wrap pgrest">${rest}</div></div>`;

// p: also { page: the app's route, body, data, words }. words: 'end' or 'lab', where the app puts the text back that its own page does not say;
// 'only', a page that is nothing but these words; '' when the app's page says it all.
export const fill = (html, p) => {
  const put = (s, mark, by) => { if (!s.includes(mark)) throw new Error('app.html no longer holds ' + mark); return s.replace(mark, () => by); };
  let s = html.replace(/<!--head-->[\s\S]*?<!--\/head-->/, () => tagsOf(p) + (p.hidden ? '' : '\n' + factsOf(p.data || [])));
  if (s === html) throw new Error('app.html no longer holds its <!--head-->');
  s = put(s, ' data-page=""', ` data-page="${esc(p.page)}"`);
  return put(s, '<!--words-->', `<div class="pgwords" data-words="${p.words || ''}">${p.body}</div>`);
};
