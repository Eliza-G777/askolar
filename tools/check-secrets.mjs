// Fails when a secret is inside something a browser or a phone receives. Keys that are public by design
// (the Supabase anon / publishable key) pass; the keys that open everything do not.
//   node tools/check-secrets.mjs [folder ...]      default: what ships (website, built site, phone app, app shell)
import { existsSync, readdirSync, readFileSync, statSync } from 'node:fs';
import { join, relative, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = resolve(fileURLToPath(new URL('..', import.meta.url)));
export const SHIPPED = ['apps/web/assets', 'apps/web/content', 'apps/web/share', 'apps/web/index.html', 'apps/web/sw.js', 'apps/web/dist',
  'apps/mobile/lib', 'apps/mobile/web', 'apps/mobile/android/app/src', 'apps/mobile/ios/Runner', 'capacitor/native', 'capacitor/capacitor.config.json', 'packages/contracts'];
const SKIP = new Set(['node_modules', '.git', 'build', '.dart_tool', 'Pods', '.gradle']);
const TEXT = /\.(js|mjs|ts|dart|json|html|css|txt|md|xml|plist|yaml|yml|gradle|kts|properties|swift|kt|java|webmanifest|env)$/i;

const RULES = [
  ['a Supabase secret key', /sb_secret_[A-Za-z0-9_-]{8,}/g],
  ['a Chapa secret key', /CHASECK(?:_TEST)?-[A-Za-z0-9]{8,}/g],
  ['an AI provider key', /\bsk-(?:ant-|proj-)?[A-Za-z0-9_-]{24,}/g],
  ['a private key', /-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----/g],
  ['a Google service account', /"private_key_id"\s*:\s*"[a-f0-9]{16,}"/g],
  ['a Telegram bot token', /\b\d{8,10}:AA[A-Za-z0-9_-]{32,}/g],
  ['a database address with its password', /postgres(?:ql)?:\/\/[^\s:'"]+:[^\s@'"$<{[]{6,}@[^\s'"]+\.supabase\.(?:co|com)/g]];
const JWT = /eyJ[A-Za-z0-9_-]{8,}\.eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}/g;

/** The role inside a Supabase-style token, or '' when it cannot be read. */
const roleOf = token => { try { return String(JSON.parse(Buffer.from(token.split('.')[1], 'base64url').toString('utf8')).role || ''); } catch { return ''; } };

/** What is wrong in one text: [{ what, line }]. Never returns the secret itself. */
export function findSecrets(text) {
  const out = [], line = i => text.slice(0, i).split('\n').length;
  for (const [what, re] of RULES) for (const m of text.matchAll(re)) out.push({ what, line: line(m.index) });
  for (const m of text.matchAll(JWT)) if (roleOf(m[0]) === 'service_role') out.push({ what: 'a service_role token', line: line(m.index) });
  return out;
}

function* files(path) {
  const s = statSync(path);
  if (!s.isDirectory()) { if (TEXT.test(path)) yield path; return; }
  for (const name of readdirSync(path)) if (!SKIP.has(name)) yield* files(join(path, name));
}

export function scan(paths, root = ROOT) {
  const found = []; let read = 0;
  for (const p of paths) {
    const full = resolve(root, p);
    if (!existsSync(full)) continue;
    for (const f of files(full)) { read++; for (const hit of findSecrets(readFileSync(f, 'utf8'))) found.push({ ...hit, file: relative(root, f).replaceAll('\\', '/') }); }
  }
  return { found, read };
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const paths = process.argv.slice(2), { found, read } = scan(paths.length ? paths : SHIPPED);
  for (const f of found) console.error(`FAIL ${f.file}:${f.line}: ${f.what} is in a file that ships to people`);
  if (!read) { console.error('FAIL no files were checked'); process.exit(1); }
  console.log(found.length ? `${found.length} secret(s) found in ${read} files. Remove it, and change the key: assume it is known.` : `ok: no secret keys in the ${read} files that ship`);
  process.exit(found.length ? 1 : 0);
}
