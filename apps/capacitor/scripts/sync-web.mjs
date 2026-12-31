// Copies the website into apps/capacitor/www (the folder the app packages) and adds the native shim.
// The website itself is not changed: only the copy in www gets one extra <script> tag.
import { cpSync, rmSync, mkdirSync, readFileSync, writeFileSync, existsSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const root = join(here, '..', '..', 'web');   // the website (apps/web)
const www = join(here, '..', 'www');

rmSync(www, { recursive: true, force: true });
mkdirSync(www, { recursive: true });
for (const p of ['index.html', 'favicon.ico', 'manifest.webmanifest', 'assets', 'content']) {
  if (existsSync(join(root, p))) cpSync(join(root, p), join(www, p), { recursive: true });
}
cpSync(join(here, '..', 'native', 'native.js'), join(www, 'assets', 'js', 'native.js'));
cpSync(join(here, '..', 'native', 'native.css'), join(www, 'assets', 'css', 'native.css'));
// The website loads supabase-js from a CDN when it starts; with no internet that would stop sign-in. The app carries its own copy
// (same version as the website asks for) and the site skips the download when window.supabase already exists.
const sdk = join(here, '..', 'node_modules', '@supabase', 'supabase-js', 'dist', 'umd', 'supabase.js');
if (!existsSync(sdk)) throw new Error('supabase-js is not installed: run npm install in apps/capacitor/');
cpSync(sdk, join(www, 'assets', 'js', 'supabase-sdk.js'));

const file = join(www, 'index.html');
let html = readFileSync(file, 'utf8');
const config = /<script[^>]*src="assets\/js\/config\.js[^"]*"[^>]*><\/script>/;
if (!config.test(html)) throw new Error('config.js script tag not found in index.html');
html = html.replace(config, m => m + '\n<script src="assets/js/supabase-sdk.js"></script>\n<script src="assets/js/native.js"></script>');
// The footer's links to the pages with an address of their own (/labs/, /help/ ...) are for the web: the app packages none of them and has its own screens.
const pages = /<nav class="fpages"[\s\S]*?<\/nav>/;
if (!pages.test(html)) throw new Error('the footer links (nav.fpages) were not found in index.html');
html = html.replace(pages, '');
if (!/<\/head>/.test(html)) throw new Error('</head> not found in index.html');
html = html.replace('</head>', '<link rel="stylesheet" href="assets/css/native.css">\n</head>');   // last, so it wins over the site's styles
writeFileSync(file, html);
console.log('www ready: ' + www);
