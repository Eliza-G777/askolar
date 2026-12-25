// The secret check (tools/check-secrets.mjs) finds keys that must never ship, and leaves public ones alone.
// The "secrets" here are made up at run time, so this file itself holds none.
import { mkdtempSync, mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { findSecrets, scan } from '../../tools/check-secrets.mjs';

let fails = 0;
const check = (ok, label) => { console.log((ok ? 'ok   ' : 'FAIL ') + label); if (!ok) fails++; };
const b64 = o => Buffer.from(JSON.stringify(o)).toString('base64url');
const token = role => [b64({ alg: 'HS256', typ: 'JWT' }), b64({ iss: 'supabase', role, iat: 1 }), 'x'.repeat(43)].join('.');
const whats = text => findSecrets(text).map(f => f.what);

check(whats(`const key = '${token('service_role')}';`).includes('a service_role token'), 'a service_role token is found');
check(whats(`const key = '${token('anon')}';`).length === 0, 'the public anon key passes');
check(whats('k=' + 'sb_secret_' + 'a1B2'.repeat(6)).includes('a Supabase secret key'), 'a new-style Supabase secret key is found');
check(whats('k=' + 'sb_publishable_' + 'a1B2'.repeat(6)).length === 0, 'the publishable key passes');
check(whats('CHASECK_TEST-' + 'Ab12'.repeat(6)).includes('a Chapa secret key'), 'a Chapa secret key is found');
check(whats('CHAPUBK_TEST-' + 'Ab12'.repeat(6)).length === 0, 'the Chapa public key passes');
check(whats('sk-ant-' + 'Ab12'.repeat(8)).includes('an AI provider key'), 'an AI key is found');
check(whats('-----BEGIN ' + 'PRIVATE KEY-----\nMIIE...').includes('a private key'), 'a private key is found');
check(whats('postgres' + 'ql://postgres.abc:S3cretPass99@aws-0.pooler.supabase.com:5432/postgres').includes('a database address with its password'), 'a database address with a password is found');
check(whats('postgresql://postgres:[YOUR-PASSWORD]@db.abc.supabase.co:5432/postgres').length === 0, 'an address with a placeholder passes');
check(whats("Netlify variable SUPABASE_SERVICE_ROLE_KEY: copy the service_role key").length === 0, 'naming the variable is not a secret');
check(findSecrets('a\nb\n' + 'sb_secret_' + 'z'.repeat(20))[0].line === 3, 'the line number is given');

const dir = mkdtempSync(join(tmpdir(), 'askolar-secrets-'));
try {
  mkdirSync(join(dir, 'site', 'node_modules'), { recursive: true });
  writeFileSync(join(dir, 'site', 'app.js'), `x='${token('service_role')}'`);
  writeFileSync(join(dir, 'site', 'node_modules', 'skip.js'), `x='${token('service_role')}'`);
  writeFileSync(join(dir, 'site', 'photo.png'), 'sb_secret_' + 'q'.repeat(20));
  const r = scan(['site', 'not-there'], dir);
  check(r.found.length === 1 && r.found[0].file === 'site/app.js' && r.read === 1, `a folder is read, without libraries or pictures (${JSON.stringify(r)})`);
} finally { rmSync(dir, { recursive: true, force: true }); }

console.log(fails ? `${fails} failed` : 'All secret-check tests passed');
process.exit(fails ? 1 : 0);
