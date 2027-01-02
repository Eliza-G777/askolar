// Builds the website that Netlify publishes: apps/web -> apps/web/dist.
//   node tools/build-web.mjs [out-folder]
// The same code, unchanged in meaning: the scripts of index.html are shrunk one by one and joined, in the page's order,
// into a few files; the stylesheets become one. Each file, and each font, is named after its content, under b/, so a phone
// keeps it for a year and never asks again. The files that the site loads by name later (simulations, labkit, the demo schools) keep
// their names. Nothing is turned into modules: every file still shares the one global, as in the source.
// esbuild comes from the repository's package.json (Netlify installs it); ESBUILD_DIR points at another install.
import { createRequire } from 'node:module';
import { readFileSync, writeFileSync, rmSync, mkdirSync, cpSync, readdirSync, existsSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { join, dirname, relative, resolve, sep } from 'node:path';
import { fileURLToPath } from 'node:url';
import { brotliCompressSync, constants } from 'node:zlib';
import { BRAND, SITE, INDEXNOW, GOOGLE_CODE, PAGES } from '../netlify/lib/site.mjs';
import { makePages, WORDS_CSS } from '../apps/web/pages.mjs';
import { NOINDEX, esc, factsOf, fill, tagsOf } from '../netlify/lib/shell.mjs';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');
const WEB = join(ROOT, 'apps', 'web');
const OUT = resolve(process.argv[2] || join(WEB, 'dist'));
const esbuild = createRequire(join(resolve(process.env.ESBUILD_DIR || ROOT), 'package.json'))('esbuild');

// A new group starts at each of these; every script after it, in index.html's order, joins it. A new script added to
// index.html lands in the group around it, so nothing here needs to change for it.
const GROUPS = [
  ['core', 'assets/js/core.js'], ['base', 'assets/js/skins.js'], ['data', 'assets/js/space/store-space.js'],
  ['pages', 'assets/js/ratings.js'], ['space', 'assets/js/space/pages.js'], ['school', 'assets/js/space/payments-ui.js'], ['more', 'assets/js/qr.js'],
];
// Only signed-in people use these, so a visitor does not download them: they are left out of the page and fetched together when they are needed
// (STEM.inside in core.js), in the page's order, in files that stay under the largest size. A page a visitor can open must not be listed here
// unless its route is found by no other page; a file that others use without asking first (if (STEM.x)) must stay out of the list too.
const INSIDE = ['pages/exams', 'pages/staff', 'pages/setup', 'pages/studio', 'pages/learn', 'pages/lectures', 'pages/classes', 'pages/reports', 'pages/challenges', 'space/admin-space', 'space/dash-learn', 'space/dash-more', 'space/community', 'space/studio-dash',
  'space/school', 'space/sessions-ui', 'space/studio-room', 'space/staff-pages', 'space/admin-home', 'space/onboard', 'space/family', 'space/home', 'space/activity', 'space/arena-org'].map(f => `assets/js/${f}.js`);
// Amharic, Afaan Oromoo and Swahili: each is one file, fetched only while that language is in use (assets/js/i18n.js)
const PACK = /^assets\/js\/lang\/(am|om|sw(?!-more))(-[\w-]+)?\.js$/;
// Loaded by name while the site runs (STEM.loadScript / STEM.loadSim), so they keep their paths.
const BY_NAME = ['assets/js/space/uploads.js', 'assets/js/lang/uploads-words.js', 'assets/js/space/fronts.js', 'assets/js/lang/fronts-words.js', 'assets/js/space/practice.js', 'assets/js/space/lively.js', 'assets/js/space/slides.js', 'assets/js/space/graphs.js', 'assets/js/space/compete-page.js', 'assets/js/lang/compete-words.js', 'assets/js/space/schools-list.js', 'assets/js/space/school-admin.js', 'assets/js/pages/admin.js', 'assets/js/pages/help.js', 'assets/js/labkit.js', 'assets/js/lab-bench.js', 'assets/js/lab-lessons.js', 'assets/js/lab-coach.js', 'assets/js/body3d.js', 'assets/js/lang/refusals.js', 'assets/js/lang/sw-more.js', 'assets/js/lang/reader-words.js', 'assets/js/lang/maker-words.js', 'assets/js/lang/menu-words.js', 'assets/js/lang/school-words.js', 'assets/js/lang/lab-words-am.js', 'assets/js/lang/lab-words-om.js', 'assets/js/lang/lab-words-sw.js', 'assets/js/lang/page-words.js', 'assets/js/space/labsmenu.js', 'assets/js/space/lab-finder.js', 'assets/js/space/library.js', 'assets/js/space/home-quick.js', 'assets/js/space/look-panel.js', 'assets/js/space/pilot-data.js', 'assets/js/space/lab-results.js', 'assets/js/space/lab-projects.js', 'assets/js/space/course-maker.js', 'assets/js/space/account-privacy.js', 'assets/js/space/school-office.js', 'assets/js/space/school-reports.js', 'assets/js/space/timetable.js', 'assets/js/lang/timetable-words.js', 'assets/js/space/store-school-office.js', 'assets/js/space/early-warnings.js', 'assets/js/space/telegram.js', 'assets/js/space/reader-core.js', 'assets/js/space/reader-look.js', 'assets/js/space/pick-help.js', 'assets/js/space/reader.js', 'assets/js/space/library-desk.js', 'assets/js/space/recorder.js', 'assets/js/space/pay-ways.js', 'assets/js/space/fund.js', 'assets/js/space/playground.js', ...readdirSync(join(WEB, 'assets', 'js', 'sims')).filter(f => f.endsWith('.js') && f !== 'index.js').map(f => 'assets/js/sims/' + f)];
// What else is published, as it is. Anything new at the top of apps/web must be added here or to NOT_PUBLISHED.
const COPIED = ['404.html', 'favicon.ico', 'manifest.webmanifest', 'speedtest.html', 'assets', 'content', 'share'];
const TEXT = /\.(html|json|webmanifest|svg|txt)$/;
const NOT_PUBLISHED = ['index.html', 'pages.mjs', 'sw.js', 'sw.template.js', 'tests', 'dist'];

const fail = m => { console.error('build-web: ' + m); process.exit(1); };
// The source is written with the name Supademy. Another name in netlify/lib/site.mjs takes its place in everything that is built;
// addresses, saved keys and header names are written differently (supademy.com, X-Supademy-…) and stay.
const rename = s => BRAND === 'Supademy' ? s : s.replace(/(?<!X-)Supademy/g, () => BRAND);
const read = p => rename(readFileSync(join(WEB, p), 'utf8'));
// A page can stand at /app/my/school, so the built site asks for its own files from the top (/assets/…). The source keeps them relative.
const fromTop = s => s.replace(/(["'`]|url\()(assets|content|b)\//g, '$1/$2/');
const minifyJs = (code, file) => {
  try { return esbuild.transformSync(fromTop(code), { loader: 'js', minify: true, charset: 'utf8', target: 'es2020', legalComments: 'none', sourcefile: file }).code; }
  catch (e) { fail(file + ': ' + e.message); }
};
const hash = s => createHash('sha256').update(s).digest('hex').slice(0, 10);
// fonts the stylesheets ask for, copied under b/ with their content in the name; the latin Inter is also preloaded
const fonts = new Map();
const font = name => {
  if (!fonts.has(name)) {
    const data = readFileSync(join(WEB, 'assets', 'fonts', name)), path = `b/fonts/${name.replace(/\.woff2$/, '')}.${hash(data)}.woff2`;
    mkdirSync(join(OUT, 'b', 'fonts'), { recursive: true }); writeFileSync(join(OUT, path), data); fonts.set(name, path);
  }
  return fonts.get(name);
};
const put = (path, text) => { mkdirSync(dirname(join(OUT, path)), { recursive: true }); writeFileSync(join(OUT, path), text, 'utf8'); };
const named = (name, ext, text) => { const p = `b/${name}.${hash(text)}.${ext}`; put(p, text); return p; };

for (const e of readdirSync(WEB)) if (!COPIED.includes(e) && !NOT_PUBLISHED.includes(e)) fail(`apps/web/${e} is not listed as published or not published`);
rmSync(OUT, { recursive: true, force: true });
mkdirSync(OUT, { recursive: true });
// copy everything that is published as it is, without the scripts and stylesheets that are built below
for (const e of COPIED) if (existsSync(join(WEB, e))) cpSync(join(WEB, e), join(OUT, e), { recursive: true,
  filter: from => { const r = relative(WEB, from).split(sep).join('/'); return r !== 'assets/js' && r !== 'assets/css' && !r.endsWith('.woff2'); } });
if (BRAND !== 'Supademy') for (const e of readdirSync(OUT, { recursive: true }).map(String)) if (TEXT.test(e)) { const f = join(OUT, e), t = readFileSync(f, 'utf8'); writeFileSync(f, rename(t), 'utf8'); }
for (const p of BY_NAME) { if (!existsSync(join(WEB, p))) fail(p + ' is missing'); put(p, minifyJs(read(p), p)); }
// The everyday words of the pages hold both languages side by side, which is easy to correct; a visitor downloads one file with only their own
// (assets/js/i18n.js asks for site-words.<language>.js in the built site). A list the page already has always comes first.
const WORDS = 'assets/js/lang/site-words.js';
for (const l of ['am', 'om']) {
  const STEM = { i18n: { dicts: { am: {}, om: {} } } }, K = l.toUpperCase() + '_PATTERNS';
  new Function('STEM', read(WORDS))(STEM); STEM.siteWords(l);
  const list = STEM.i18n.dicts[l], patterns = STEM[K];
  if (Object.keys(list).length < 500 || !patterns.length) fail(WORDS + ' gave too few words for ' + l);
  put(WORDS.replace('.js', `.${l}.js`), minifyJs(`(() => { const W = ${JSON.stringify(list)}, P = [${patterns.map(([re, out]) => `[${re}, ${JSON.stringify(out)}]`).join(',')}], d = STEM.i18n.dicts.${l};
    for (const k in W) if (!Object.prototype.hasOwnProperty.call(d, k)) d[k] = W[k]; STEM.${K} = (STEM.${K} || []).concat(P); })();`, WORDS));
}

let html = read('index.html');
const nl = html.includes('\r\n') ? '\r\n' : '\n';
const SCRIPT = /[ \t]*<script src="(assets\/js\/[^"?]+)"><\/script>\r?\n/g;
const CSS = /[ \t]*<link rel="stylesheet" href="(assets\/css\/[^"?]+)">\r?\n/g;
const headEnd = html.indexOf('</head>');
if (headEnd < 0) fail('index.html has no </head>');

// the stylesheets become one, in the same order, where the first one stood
const sheets = [...html.matchAll(CSS)];
if (!sheets.length) fail('no stylesheets found in index.html');
for (let i = 1; i < sheets.length; i++) if (html.slice(sheets[i - 1].index + sheets[i - 1][0].length, sheets[i].index).trim()) fail('the stylesheet links are no longer next to each other');
const css = sheets.map(m => esbuild.transformSync(read(m[1]), { loader: 'css', minify: true, charset: 'utf8', target: ['chrome80', 'safari13', 'firefox78'], sourcefile: m[1] }).code).join('\n');
const cssPath = named('site', 'css', css.replace(/url\(["']?\.\.\/fonts\/([^)"']+)["']?\)/g, (_, f) => `url(${font(f).slice(2)})`));
const cssFrom = sheets[0].index, cssTo = sheets.at(-1).index + sheets.at(-1)[0].length;
html = html.slice(0, cssFrom) + `<link rel="stylesheet" href="${cssPath}">` + nl + html.slice(cssTo);
html = html.replace(/href="assets\/fonts\/([^"]+\.woff2)"/g, (_, f) => `href="${font(f)}"`);

// scripts in the head keep their own file (they run before the page is drawn)
html = html.replace(SCRIPT, (tag, src, at) => at < html.indexOf('</head>') ? `<script src="${named('boot', 'js', minifyJs(read(src), src))}"></script>` + nl : tag);

// the body's scripts: one file per group, where the first one stood
const body = [...html.matchAll(SCRIPT)];
if (!body.length) fail('no scripts found in index.html');
for (let i = 1; i < body.length; i++) {
  const between = html.slice(body[i - 1].index + body[i - 1][0].length, body[i].index).replace(/<!--[\s\S]*?-->/g, '').trim();
  if (between) fail('something sits between the scripts of index.html: ' + between.slice(0, 80));
}
const order = body.map(m => m[1]).filter(s => !PACK.test(s));
const packs = {};
for (const [, src] of body) { const m = PACK.exec(src); if (m) (packs[m[1]] ||= []).push(src); }
if (!packs.am || !packs.om || !packs.sw) fail('index.html no longer loads a language list in assets/js/lang/');
for (const [name, first] of GROUPS) if (!order.includes(first)) fail(`group ${name} starts at ${first}, which index.html no longer loads`);
if (order[0] !== GROUPS[0][1]) fail('the first script is not ' + GROUPS[0][1]);
for (const f of INSIDE) if (!order.includes(f)) fail(f + ' is listed in INSIDE and index.html does not load it');
const groups = [];
for (const src of order) {
  if (INSIDE.includes(src) && !GROUPS.some(x => x[1] === src)) continue;
  const g = GROUPS.find(x => x[1] === src);
  if (g) groups.push({ name: g[0], files: [] });
  groups.at(-1).files.push(src);
}
// The sample data of the demo, marked in the store files between `/* @demo-only <stub> */` and `/* @end-demo-only */`, is left out of
// what a live visitor downloads: the stub stands in its place. The demo, and a visit while the server cannot be reached, fetch one more
// file with every store file whole (assets/js/app.js), which sets the data layer up again from the start, in the same order.
const DEMO_PART = /\/\* @demo-only ([\s\S]*?) \*\/[\s\S]*?\/\* @end-demo-only \*\//g;
const forLive = (code, file) => {
  const parts = (code.match(/\/\* @demo-only /g) || []).length;
  if (parts !== (code.match(/\/\* @end-demo-only \*\//g) || []).length || parts !== (code.match(DEMO_PART) || []).length) fail(file + ': the @demo-only marks do not pair up');
  return code.replace(DEMO_PART, (_, stub) => stub);
};
const layers = order.filter(f => /^STEM\.makeStore = /m.test(read(f)));
if (layers[0] !== 'assets/js/store.js') fail('the data layer no longer starts at assets/js/store.js');
for (const f of order) if (read(f).includes('@demo-only') && !layers.includes(f)) fail(f + ' has a demo part but adds nothing to the data layer');
const demoPath = named('demo', 'js', layers.map(f => minifyJs(read(f), f)).join(';\n'));
// a ; between files: without it, one file ending in ) and the next starting with ( would join into a call
// every file that adds pages says its place in the page's order first, so the pages of both parts end up in that order
const placed = f => (/STEM\.pages\.(push|unshift)|STEM\.pages\[/.test(read(f)) ? `STEM.pageMark(${order.indexOf(f) + 1});` : '') + minifyJs(forLive(read(f), f), f);
const bundles = groups.map(g => ({ ...g, path: named(g.name, 'js', g.files.map(placed).join(';\n')) }));
if (layers.some(f => INSIDE.includes(f)) || GROUPS.some(g => INSIDE.includes(g[1]))) fail('INSIDE holds a part of the data layer, or the first file of a group');
const inFiles = order.filter(f => INSIDE.includes(f)), cut = inFiles.indexOf('assets/js/space/admin-space.js');
const inside = [inFiles.slice(0, cut), inFiles.slice(cut)].map((l, i) => ({ files: l, path: named('inside' + (i + 1), 'js', l.map(placed).join(';\n')) }));
const packPaths = Object.fromEntries(Object.entries(packs).map(([l, files]) => [l, named('lang-' + l, 'js', files.map(f => minifyJs(read(f), f)).join(';\n'))]));
const tags = [`<script>window.STEM_PACKS=${JSON.stringify(packPaths)};window.STEM_DEMO=${JSON.stringify(demoPath)};window.STEM_INSIDE=${JSON.stringify(inside.map(i => i.path))};try{if(Object.keys(localStorage).some(k=>/^sb-.+-auth-token$|^dscDemoSession$/.test(k)))STEM_INSIDE.forEach(h=>{const l=document.createElement('link');l.rel='preload';l.as='script';l.href=h;document.head.appendChild(l)})}catch(e){}</script>`, ...bundles.map(b => `<script src="${b.path}"></script>`)].join(nl) + nl;
html = html.slice(0, body[0].index) + tags + html.slice(body.at(-1).index + body.at(-1)[0].length);
if (/src="assets\/js\//.test(html)) fail('a script of index.html was not built');

// ---------- What search engines and chat apps read (the words are in netlify/lib/site.mjs) ----------
// the pages with an address of their own: their words are in apps/web/pages.mjs, the labs' and the help and privacy pages' in the app's own files
const piece = (file, from, to) => { const t = read(file), a = t.indexOf(from), b = t.indexOf(to, a); if (a < 0 || b < 0) fail(`${file} no longer holds ${from.trim()}`); return new Function('return ' + t.slice(a + from.length, b) + ']')(); };
const data = { SIMS: [] };
for (const f of ['assets/js/sims/index.js', 'assets/js/lab-lessons.js']) new Function('STEM', read(f))(data);
let made;
try {
  made = makePages({ BRAND, SITE, PAGES, sims: data.SIMS, lessons: data.LESSONS, esc, help: piece('assets/js/pages/help.js', 'const HELP = ', '\n];'), privacy: piece('assets/js/space/account-privacy.js', '\n  en: ', '\n  ],') });
} catch (e) { fail(e.message); }
const ALL = [PAGES.find(p => p.path === '/'), ...made];
for (const p of ALL) {
  if (!p.path.startsWith('/') || (p.path !== '/' && !p.path.endsWith('/'))) fail(`the address ${p.path} must start and end with /`);
  if (!p.title || p.title.length >= 60) fail(`the title of ${p.path} has ${(p.title || '').length} characters; it must be under 60`);
  if (!p.description || p.description.length >= 160) fail(`the description of ${p.path} has ${(p.description || '').length} characters; it must be under 160`);
  if (!existsSync(join(OUT, p.picture))) fail(`the share picture of ${p.path} is missing: ${p.picture}`);
}
for (const k of ['path', 'title', 'description']) if (new Set(ALL.map(p => p[k])).size !== ALL.length) fail(`two public pages have the same ${k}`);
const HEAD = /<title>[^<]*<\/title>\r?\n<meta name="description" content="[^"]*">/;
if (!HEAD.test(html)) fail('index.html no longer has its title and description next to each other');
if (GOOGLE_CODE && !/^[\w-]{20,100}$/.test(GOOGLE_CODE)) fail('GOOGLE_CODE in netlify/lib/site.mjs is not a code from Search Console: paste only the part inside content="..."');
const HOME = tagsOf(PAGES.find(p => p.path === '/')) + (GOOGLE_CODE ? `\n<meta name="google-site-verification" content="${GOOGLE_CODE}">` : '') + '\n' + factsOf([]);
html = fromTop(html).replace('href="manifest.webmanifest"', 'href="/manifest.webmanifest"').replace(HEAD, '<!--head--><!--/head-->');
// The first script takes the / off a school's address. The site's own pages keep theirs.
const SLASH = "if(/^\\/[^\\/]+\\/$/.test(location.pathname))"; if (!html.includes(SLASH)) fail('index.html no longer holds the first script');
html = html.replace(SLASH, () => `if(/^\\/(?!(${PAGES.map(p => p.path.slice(1, -1)).filter(x => x && !x.includes('/')).join('|')})\\/)[^\\/]+\\/$/.test(location.pathname))`);
// a small script written into the page is not checked by the minifier: one that cannot be read would stop every page
for (const [, attrs, code] of html.matchAll(/<script([^>]*)>([\s\S]*?)<\/script>/g)) if (!/\ssrc=|json/.test(attrs)) try { new Function(code); } catch (e) { fail('a script inside index.html cannot be read: ' + e.message); }
// The offline helper of the versions before 2027 looks for "b/….js" to know that a new page needs files it has not saved, and then keeps its old
// page until the new version is complete. The scripts are now written /b/…, so this line says it in the old way.
html = html.replace('</body>', () => '<!-- "b/new.js" -->' + nl + '</body>');
if (!/["']b\/[^"']+\.js/.test(html)) fail('index.html no longer tells the older offline helper that its files changed');
put('index.html', html.replace('<!--head--><!--/head-->', () => HOME));
// The same page for every other address (netlify/lib/shell.mjs fills it in). The home page and the two other pages written in index.html wait in a
// <template>, so that a file about Ohm's law does not say everything the home page says; the script after it puts them back at once.
// As it is, it answers /app/…: a person's own pages, which a search engine must not list or take for the home page.
const FROM = '<section class="view" data-view="home">', TO = '<section class="view" id="dyn" data-view="dyn" aria-live="polite"></section>', at0 = html.indexOf(FROM), at1 = html.indexOf(TO), QUIET = '<noscript><style>.view[data-view=home]{display:block}</style></noscript>';
if (at0 < 0 || at1 < at0 || !html.includes(QUIET) || !html.includes('<html lang="en"')) fail('index.html no longer holds the home page, #dyn or the <noscript> where the build looks for them');
const app = (html.slice(0, at0) + '<template>' + html.slice(at0, at1) + '</template><script>(t=>t.replaceWith(t.content))(document.currentScript.previousElementSibling)</script>' + nl + TO.replace('></section>', '><!--words--></section>') + html.slice(at1 + TO.length))
  .replace(QUIET, () => `<noscript><style>#dyn{display:block}</style></noscript><style>${WORDS_CSS}</style>`).replace('<html lang="en"', '<html lang="en" data-page=""');
put('app.html', app.replace('<!--head--><!--/head-->', () => `<!--head--><title>${BRAND}</title>\n${NOINDEX}<!--/head-->`));
mkdirSync(join(OUT, 'assets', 'img', 'labs'), { recursive: true });
for (const s of data.SIMS) for (const look of ['light', 'dark']) {   // the lab running, taken for the phone app by tools/build_lab_pictures.py
  const from = join(ROOT, 'apps', 'mobile', 'assets', 'lab_pics', `${s.id}-${look}.webp`); if (!existsSync(from)) fail('no picture of the lab ' + s.id + ': python3 tools/build_lab_pictures.py ' + s.id);
  cpSync(from, join(OUT, 'assets', 'img', 'labs', `${s.id}-${look}.webp`));
}
// the addresses the app shows for its public pages (STEM.at in core.js) must be these pages
const OWN = new Function('return ' + (read('assets/js/core.js').match(/const OWN = (\{[^}]*\});/) || fail('core.js no longer holds OWN'))[1])(), appAt = {};
for (const r in OWN) appAt[r] = `/${OWN[r]}/`;
for (const s of data.SIMS) appAt[s.id] = `/labs/${s.id}/`;
for (const r in appAt) if (!made.some(p => p.path === appAt[r] && p.route === r)) fail(`the app shows ${appAt[r]} for #${r}, which is not a published page of that route`);
const APP = readFileSync(join(OUT, 'app.html'), 'utf8');
for (const p of made) put(p.path.slice(1) + 'index.html', fill(APP, { ...p, body: rename(p.body) }));
{ // a link between these pages must lead to one of them, and a link into the app must name a page
  const real = new Set(ALL.map(p => p.path));
  for (const p of made) for (const [, to] of p.body.matchAll(/href="([^"]+)"/g)) if (!(to.startsWith('/app/') || real.has(to))) fail(`${p.path} links to ${to}, which is not a page`);
}
// /api/config stays open: without it the site a search engine draws would be the demo.
// Nothing private is listed here. It would only point at it, and a page kept out by its own noindex must stay readable to be kept out.
put('robots.txt', `User-agent: *\nAllow: /\nAllow: /api/config\nDisallow: /api/\n\nSitemap: ${SITE}/sitemap.xml\nSitemap: ${SITE}/sitemap-live.xml\n`);
put('indexnow.txt', INDEXNOW + '\n');
put('sitemap.xml', `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${ALL.map(p => `  <url><loc>${esc(SITE + p.path)}</loc></url>\n`).join('')}</urlset>\n`);

// Every script the site asks for by name must be in the built site: one left out of BY_NAME works from the source and is missing on the live site.
for (const f of readdirSync(join(WEB, 'assets', 'js'), { recursive: true }).map(f => 'assets/js/' + String(f).split(sep).join('/')).filter(f => f.endsWith('.js')))
  for (const [, p] of read(f).matchAll(/loadScript\(\s*['"`](assets\/[^'"`$]+\.js)['"`]/g)) if (!existsSync(join(OUT, p))) fail(`${f} loads ${p}, which is not in the built site: add it to BY_NAME`);

// the offline helper: the built files are named by content, so the copy saved by name is kept for good
// Not saved in advance: the large install icons (the phone fetches them when installing), the link-preview pictures, and the PDF engine (saved when a book is first opened).
const NOT_SAVED = ['assets/icons/icon-512.png', 'assets/icons/search-', 'assets/icons/tab-', 'assets/icons/maskable-512.png', 'assets/share/', 'assets/vendor/'];
const walk = d => readdirSync(join(OUT, d), { withFileTypes: true }).flatMap(e => e.isDirectory() ? walk(d + '/' + e.name) : [d + '/' + e.name]);
const files = ['/', '/index.html', '/manifest.webmanifest', '/404.html', ...['inter-latin.woff2', 'literata-latin.woff2'].filter(n => fonts.has(n)).map(n => '/' + fonts.get(n)),   // the two fonts every page uses
  ...['assets', 'b', 'content'].filter(d => existsSync(join(OUT, d))).flatMap(walk)
    .filter(f => /\.(js|css|json|png|svg)$/.test(f) && !NOT_SAVED.some(x => f.startsWith(x))).sort().map(f => '/' + f)];
const h = createHash('sha1');
for (const f of files.slice(1)) h.update(readFileSync(join(OUT, f)));
const version = h.digest('hex').slice(0, 10);
put('sw.js', readFileSync(join(WEB, 'sw.template.js'), 'utf8').replace("'__VERSION__'", JSON.stringify(version)).replace("'__FILES__'", JSON.stringify(files)).replace("'__PAGES__'", JSON.stringify(Object.fromEntries(made.map(p => [p.path, p.route])))));

// what a first visit downloads, compressed as a server would
const br = text => brotliCompressSync(Buffer.from(text), { params: { [constants.BROTLI_PARAM_QUALITY]: 9 } }).length;
const kb = n => (n / 1024).toFixed(1).padStart(7) + ' KB';
let total = 0;
for (const b of bundles) { const t = readFileSync(join(OUT, b.path), 'utf8'), n = br(t); total += n; console.log(`${b.path.padEnd(28)} ${kb(t.length)} raw ${kb(n)} br  (${b.files.length} files)`); }
for (const b of inside) { const t = readFileSync(join(OUT, b.path), 'utf8'); console.log(`${b.path.padEnd(28)} ${kb(t.length)} raw ${kb(br(t))} br  (${b.files.length} files, for signed-in people)`); }
for (const p of Object.values(packPaths)) { const t = readFileSync(join(OUT, p), 'utf8'); console.log(`${p.padEnd(28)} ${kb(t.length)} raw ${kb(br(t))} br  (when its language is used)`); }
console.log(`${'scripts together'.padEnd(28)} ${''.padStart(11)} ${''.padStart(3)}${kb(total)} br`);
{ const t = readFileSync(join(OUT, demoPath), 'utf8'); console.log(`${demoPath.padEnd(28)} ${kb(t.length)} raw ${kb(br(t))} br  (only for the demo, or with no server)`); }
console.log(`${cssPath.padEnd(28)} ${kb(css.length)} raw ${kb(br(css))} br`);
console.log(`${String(fonts.size).padEnd(2)} fonts, each downloaded only when a page uses its characters`);
console.log(`${made.length} pages with an address of their own, besides the home page`);
console.log(`built ${relative(ROOT, OUT) || OUT}: ${files.length} files in the offline list, version ${version}`);
