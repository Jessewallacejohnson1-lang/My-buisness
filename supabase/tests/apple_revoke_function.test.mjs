// Telling Apple an Apple-made account is going (supabase/functions/delete-account/apple.ts, BP app onboarding 59):
// the client secret Apple checks, the code traded for a token, and the revoke, with Apple faked. Run: `npm test` here.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { clientSecret, revoke, trade } from '../functions/delete-account/apple.ts';

const pair = await crypto.subtle.generateKey({ name: 'ECDSA', namedCurve: 'P-256' }, true, ['sign', 'verify']);
const der = Buffer.from(await crypto.subtle.exportKey('pkcs8', pair.privateKey)).toString('base64');
const KEY = { id: 'KEY123', p8: `-----BEGIN PRIVATE KEY-----\n${der.match(/.{1,64}/g).join('\n')}\n-----END PRIVATE KEY-----\n` };
const part = (s) => JSON.parse(Buffer.from(s, 'base64url').toString());
const idToken = (claims) => `h.${Buffer.from(JSON.stringify(claims)).toString('base64url')}.s`;

// Apple: one answer, and every request kept as its URL and form fields.
function fakeApple(answer) {
  const sent = [];
  const send = async (url, init) => {
    sent.push({ url, form: Object.fromEntries(new URLSearchParams(init.body)) });
    if (answer instanceof Error) throw answer;
    return answer;
  };
  return { sent, send };
}

test('the client secret is an ES256 JWT for this app, signed by the key and good for 5 minutes', async () => {
  const jwt = await clientSecret(KEY, 1_800_000_000_000);
  const [head, body, signature] = jwt.split('.');
  assert.deepEqual(part(head), { alg: 'ES256', kid: 'KEY123' });
  assert.deepEqual(part(body), { iss: '5Z6CXL9QA8', iat: 1_800_000_000, exp: 1_800_000_300, aud: 'https://appleid.apple.com', sub: 'Jesse.BlockParty' });
  const ok = await crypto.subtle.verify({ name: 'ECDSA', hash: 'SHA-256' }, pair.publicKey,
    Buffer.from(signature, 'base64url'), new TextEncoder().encode(`${head}.${body}`));
  assert.ok(ok);
});

test("the code is traded for Apple's refresh token and the Apple user id", async () => {
  const apple = fakeApple(Response.json({ refresh_token: 'rt', access_token: 'at', id_token: idToken({ sub: 'apple-sub-1' }) }));
  assert.deepEqual(await trade('code-1', KEY, apple.send), { token: 'rt', sub: 'apple-sub-1' });
  assert.equal(apple.sent[0].url, 'https://appleid.apple.com/auth/token');
  const { client_secret, ...form } = apple.sent[0].form;
  assert.deepEqual(form, { client_id: 'Jesse.BlockParty', code: 'code-1', grant_type: 'authorization_code' });
  assert.equal(client_secret.split('.').length, 3);
});

test('a code Apple turns down is stale, so the app asks again', async () => {
  const apple = fakeApple(Response.json({ error: 'invalid_grant' }, { status: 400 }));
  assert.deepEqual(await trade('old', KEY, apple.send), { stale: true });
});

test("no key, Apple down, offline or a bad answer: null, and the delete goes on", async () => {
  const quiet = console.error;
  console.error = () => {};
  try {
    const none = fakeApple(Response.json({}));
    assert.equal(await trade('c', null, none.send), null);
    assert.equal(none.sent.length, 0, 'nothing sent without a key');
    assert.equal(await trade('c', KEY, fakeApple(new Response('down', { status: 503 })).send), null);
    assert.equal(await trade('c', KEY, fakeApple(Response.json({ error: 'invalid_client' }, { status: 400 })).send), null);
    assert.equal(await trade('c', KEY, fakeApple(new TypeError('fetch failed')).send), null);
    assert.equal(await trade('c', KEY, fakeApple(Response.json({ access_token: 'at' })).send), null);
  } finally {
    console.error = quiet;
  }
});

test('the revoke names the refresh token, and says whether Apple took it', async () => {
  const apple = fakeApple(new Response(null, { status: 200 }));
  assert.equal(await revoke('rt', KEY, apple.send), true);
  assert.equal(apple.sent[0].url, 'https://appleid.apple.com/auth/revoke');
  const { client_secret, ...form } = apple.sent[0].form;
  assert.deepEqual(form, { client_id: 'Jesse.BlockParty', token: 'rt', token_type_hint: 'refresh_token' });
  assert.ok(client_secret);
  const quiet = console.error;
  console.error = () => {};
  try {
    assert.equal(await revoke('rt', KEY, fakeApple(new Response('no', { status: 400 })).send), false);
    assert.equal(await revoke('rt', KEY, fakeApple(new TypeError('fetch failed')).send), false);
  } finally {
    console.error = quiet;
  }
});
