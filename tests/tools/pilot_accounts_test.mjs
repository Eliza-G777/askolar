// tools/pilot/accounts.mjs against a small stand-in for the Supabase admin API (no real project, no network).
//   node tests/tools/pilot_accounts_test.mjs
import { createServer } from 'node:http';
import { spawn } from 'node:child_process';
import assert from 'node:assert/strict';

let users = [], writes = 0, admins = [{ id: 'a' }];
const server = createServer(async (q, r) => {
  let body = ''; for await (const c of q) body += c;
  const send = (v, s = 200) => { r.writeHead(s, { 'Content-Type': 'application/json' }); r.end(JSON.stringify(v)); };
  if (q.url.startsWith('/rest/v1/profiles')) return send(admins);
  if (q.method === 'GET') return send({ users: q.url.includes('page=1&') ? users : [] });
  writes++;
  if (q.method === 'POST') { const u = { id: 'u' + users.length, ...JSON.parse(body) }; users.push(u); return send(u); }
  users = users.filter(u => !q.url.endsWith('/' + u.id)); send({});
}).listen(0, '127.0.0.1');
await new Promise(f => server.on('listening', f));
const env = { ...process.env, SUPABASE_URL: `http://127.0.0.1:${server.address().port}`, SUPABASE_SERVICE_ROLE_KEY: 'test-key-never-printed', LOGIN_DOMAIN: 'test.local' };
const run = (...a) => new Promise(f => { const p = spawn(process.execPath, ['tools/pilot/accounts.mjs', ...a], { env }); let out = ''; p.stdout.on('data', d => out += d); p.stderr.on('data', d => out += d);
  p.on('close', code => { assert(!out.includes('test-key'), 'the key is never printed'); f({ code, out }); }); });

let r = await run();
assert.equal(r.code, 0); assert.equal((r.out.match(/would make/g) || []).length, 13); assert.equal(writes, 0, 'looking changes nothing');
assert(r.out.includes('demo.tigist') && r.out.includes('demo.hiwot'), 'the two demo parents are made'); assert(!r.out.includes('demo.platform') && !r.out.includes('demo.tutor'), 'the browser-only tutor and Supademy-team account are never made on a live project');
r = await run('--apply'); assert.equal(r.code, 1); assert.match(r.out, /Nothing was changed/); assert.equal(writes, 0, '--apply needs the project');
r = await run('--apply', '--project', 'other'); assert.equal(r.code, 1); assert.equal(writes, 0, 'the wrong project is refused');
admins = []; r = await run('--apply', '--project', '127'); assert.equal(r.code, 1); assert.match(r.out, /no admin yet/); assert.equal(writes, 0); admins = [{ id: 'a' }];
users = [{ id: 'real', email: 'demo.liya@test.local', app_metadata: {} }];
r = await run('--apply', '--project', '127'); assert.equal(r.code, 1); assert.match(r.out, /not demo accounts: demo.liya/); assert.equal(writes, 0, 'a real account is never taken over');
users = [{ id: 'real', email: 'someone@test.local', app_metadata: {} }];
r = await run('--apply', '--project', '127'); assert.equal(r.code, 0, r.out); assert.equal(users.length, 14);
assert(users.slice(1).every(u => u.app_metadata.brana === true && u.app_metadata.askolar_demo && u.password.length >= 12)); assert.equal(new Set(users.slice(1).map(u => u.password)).size, 13);
r = await run('--apply', '--project', '127'); assert.equal((r.out.match(/exists/g) || []).length, 13); assert.equal(users.length, 14, 'running it again makes nothing new');
const before = writes; r = await run('--remove'); assert.equal((r.out.match(/would delete/g) || []).length, 13); assert.equal(writes, before);
r = await run('--remove', '--apply', '--project', '127'); assert.deepEqual(users.map(u => u.id), ['real'], 'only the demo accounts go');
server.close(); console.log('Pilot accounts script tests passed');
