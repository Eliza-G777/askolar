// Fails when the built site grows past its budget:  node tools/check-budgets.mjs [built-folder]   (after tools/build-web.mjs)
// Sizes are brotli at its top level, so they are the same on every machine; a real server sends a little more.
// tools/budgets.json holds the limits, set just above today's sizes. Lower them when a change makes the site smaller.
import { readFileSync } from 'node:fs';
import { join, dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { brotliCompressSync, constants } from 'node:zlib';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');
const OUT = resolve(process.argv[2] || join(ROOT, 'apps', 'web', 'dist'));
const budgets = JSON.parse(readFileSync(join(ROOT, 'tools', 'budgets.json'), 'utf8'));
const html = readFileSync(join(OUT, 'index.html'), 'utf8');
const br = p => brotliCompressSync(readFileSync(join(OUT, p)), { params: { [constants.BROTLI_PARAM_QUALITY]: 11 } }).length / 1024;

const scripts = [...html.matchAll(/<script src="([^"]+)"><\/script>/g)].map(m => m[1]);
const packs = Object.values(JSON.parse((html.match(/window\.STEM_PACKS=(\{[^}]*\})/) || [, '{}'])[1]));
const styles = [...html.matchAll(/<link rel="stylesheet" href="(\/?b\/[^"]+)">/g)].map(m => m[1]);
if (!scripts.length || !styles.length || !packs.length) { console.error('check-budgets: nothing to measure in ' + OUT + ' (was it built?)'); process.exit(1); }
const sizes = scripts.map(p => [p, br(p)]);
const got = {
  'first visit scripts': sizes.reduce((a, [, n]) => a + n, 0),
  'largest script file': Math.max(...sizes.map(([, n]) => n)),
  'stylesheets': styles.reduce((a, p) => a + br(p), 0),
  'largest language pack': Math.max(...packs.map(br)),
};
let over = 0;
for (const [name, limit] of Object.entries(budgets.limitsKB)) {
  if (!(name in got)) { console.error('check-budgets: no such measure: ' + name); process.exit(1); }
  const ok = got[name] <= limit;
  if (!ok) over++;
  console.log(`${ok ? 'ok  ' : 'OVER'} ${name.padEnd(22)} ${got[name].toFixed(1).padStart(7)} KB  (limit ${limit} KB${budgets.targetsKB?.[name] ? ', target ' + budgets.targetsKB[name] + ' KB' : ''})`);
}
process.exit(over ? 1 : 0);
