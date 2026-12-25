// The push sender's rules that need no network: which links may travel, what each answer from Firebase means, what a row's final state is,
// and that the secrets are compared safely.   node tests/tools/push_test.mjs
import { webcrypto } from 'node:crypto';
import { safeLink, buildMessage, classifyFcm, outcome, safeEqual, b64url, pemToDer, jwtClaims, parseServiceAccount } from '../../backend/supabase/functions/send-push/push.js';
let failed = 0;
const check = (ok, label) => { console.log((ok ? 'ok   ' : 'FAIL ') + label); if (!ok) failed++; };
const eq = (a, b) => JSON.stringify(a) === JSON.stringify(b);

// Links: only the website's own pages.
for (const ok of ['#assignment-3', '#my/family', '#lectures/2026-01-05', '#my/tutors/requests']) check(safeLink(ok) === ok, `link kept: ${ok}`);
for (const bad of ['', 'https://evil.example', 'javascript:alert(1)', '//evil.example', '#a b', '#<x>', 'askolar://x', null, undefined, 5, '#' + 'a'.repeat(201)]) check(safeLink(bad) === '', `link dropped: ${String(bad).slice(0, 30)}`);

// The message.
const m = buildMessage('tok123', { title: ' Your   assignment\nwas marked ', body: 'x'.repeat(500), link: '#assignment-9' }).message;
check(m.token === 'tok123', 'message goes to the phone token');
check(m.notification.title === 'Your assignment was marked', 'title is tidied to one line');
check(m.notification.body.length === 200 && m.notification.body.endsWith('…'), 'body is clipped for the lock screen');
check(eq(m.data, { link: '#assignment-9' }), 'a good link rides in data');
check(eq(buildMessage('t', { title: 'a', body: 'b', link: 'https://evil.example' }).message.data, {}), 'a bad link is not sent at all');
check(JSON.stringify(buildMessage('t', { title: 'a', body: 'b', link: '' })).includes('"link"') === false, 'no link, no link key');
check(buildMessage('t', { title: null, body: undefined }).message.notification.title === '', 'missing text does not crash');
check(!JSON.stringify(m).includes('user'), 'the message never names the account');

// What an answer from Firebase means.
const det = code => ({ error: { status: code, details: [{ errorCode: code }] } });
check(classifyFcm(200, null) === 'sent', '200 is sent');
check(classifyFcm(404, det('UNREGISTERED')) === 'dead', 'UNREGISTERED forgets the token');
check(classifyFcm(404, null) === 'dead', '404 forgets the token');
check(classifyFcm(400, { error: { status: 'INVALID_ARGUMENT', message: 'The registration token is not a valid FCM registration token' } }) === 'dead', 'a malformed token is forgotten');
check(classifyFcm(400, { error: { status: 'INVALID_ARGUMENT', message: 'Invalid JSON payload' } }) === 'bad', 'a bad payload is not the phone\'s fault and is not retried');
check(classifyFcm(401, null) === 'stop' && classifyFcm(403, det('SENDER_ID_MISMATCH')) === 'stop', 'a wrong key or project stops the whole run');
check(classifyFcm(429, null) === 'retry' && classifyFcm(500, null) === 'retry' && classifyFcm(503, det('UNAVAILABLE')) === 'retry', 'busy or down: try again later');
check(classifyFcm(400, null) === 'bad', 'any other refusal is final');

// A row's final state.
check(eq(outcome([], 0), { status: 'skipped', error: 'no phone registered' }), 'no phone: skipped');
check(outcome(['sent'], 0).status === 'sent' && outcome(['dead', 'sent'], 0).status === 'sent', 'one phone reached is enough');
check(outcome(['dead', 'dead'], 0).status === 'skipped', 'every phone removed: skipped');
check(outcome(['retry'], 0).status === 'pending' && outcome(['retry', 'dead'], 3).status === 'pending', 'trouble: stays pending while tries remain');
check(outcome(['retry'], 4).status === 'failed', 'the fifth try gives up');
check(outcome(['bad'], 0).status === 'failed', 'a final refusal is failed');

// Secrets.
check(safeEqual('abc', 'abc') && !safeEqual('abc', 'abd') && !safeEqual('abc', 'ab') && !safeEqual('', 'x') && safeEqual('', ''), 'secret comparison');
check(!safeEqual(undefined, 'x') && !safeEqual('x', null), 'a missing secret never matches a set one');

// The signed request to Google.
check(b64url('hi?>') === 'aGk_Pg', 'base64url uses - and _ and no padding');
const { privateKey } = await webcrypto.subtle.generateKey({ name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' }, true, ['sign', 'verify']);
const der = new Uint8Array(await webcrypto.subtle.exportKey('pkcs8', privateKey));
let bin = ''; for (const b of der) bin += String.fromCharCode(b);
const pem = `-----BEGIN PRIVATE KEY-----\n${btoa(bin).replace(/(.{64})/g, '$1\n')}\n-----END PRIVATE KEY-----\n`;
check(eq([...pemToDer(pem)], [...der]), 'the service account key reads back to the same bytes');
const reimport = await webcrypto.subtle.importKey('pkcs8', pemToDer(pem), { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign']).then(() => true, () => false);
check(reimport, 'the key can be imported for signing');
const c = jwtClaims({ client_email: 'a@b.iam.gserviceaccount.com' }, 1000);
check(c.exp - c.iat === 3600 && c.scope === 'https://www.googleapis.com/auth/firebase.messaging' && c.aud === 'https://oauth2.googleapis.com/token' && c.iss === 'a@b.iam.gserviceaccount.com', 'claims: one hour, messaging only');
check(parseServiceAccount(JSON.stringify({ client_email: 'a@b', private_key: pem })) !== null, 'a usable service account is accepted');
for (const bad of ['', 'not json', '{}', JSON.stringify({ client_email: 'a@b' }), JSON.stringify({ client_email: 'a@b', private_key: 'plain' }), undefined]) check(parseServiceAccount(bad) === null, `an unusable service account is refused: ${String(bad).slice(0, 25)}`);

console.log(failed ? `\n${failed} push check(s) failed` : '\nAll push checks passed');
process.exit(failed ? 1 : 0);
