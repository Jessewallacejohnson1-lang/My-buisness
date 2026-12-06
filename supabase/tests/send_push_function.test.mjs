// The sender (supabase/functions/send-push/handle.ts, BP app docs/plans/notifications, ticket 02): each story sends a
// body to handle() with the database and Apple faked, and checks which host each phone's alert went to, what it
// carried, the dead tokens deleted and the count kept. The key check and the real clients stay in index.ts. Run: `npm
// test` here.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { webcrypto } from 'node:crypto';
import { appleJWT, handle, HOSTS, TEAM, TOPIC } from '../functions/send-push/handle.ts';

const AVERY = '00000000-0000-0000-0000-00000000000a';
const EVENT = 'https://blockpartymn.com/e/11111111-2222-3333-4444-555555555555';
const PHONE = 'ab'.repeat(32), DEV = 'cd'.repeat(32), OLD = 'ef'.repeat(32);
const ALERT = { user_id: AVERY, kind: 'test', title: 'Fall Festival', body: 'Starts in an hour', link: EVENT };

// The database: Avery's tokens, and every call made: { read, where }, { deleted }, { rpc, args }.
function fakeDb(tokens, { failRead = false } = {}) {
  const calls = [];
  return {
    calls,
    from: (table) => ({
      select: () => ({
        eq: async (col, v) => (calls.push({ read: table, where: { [col]: v } }),
          failRead ? { data: null, error: { code: 'XX000' } } : { data: tokens, error: null }),
      }),
      delete: () => ({ in: async (col, list) => (calls.push({ deleted: list }), { error: null }) }),
    }),
    rpc: async (name, args) => (calls.push({ rpc: name, args }), { error: null }),
  };
}

// Apple: each token's answer ({ status, reason }, default 200), and every request as { url, headers, payload }.
function fakeApple(answers = {}) {
  const sent = [];
  const send = async (url, init) => {
    sent.push({ url, headers: init.headers, payload: JSON.parse(init.body) });
    const { status = 200, reason } = answers[url.split('/').pop()] ?? {};
    if (reason === 'offline') throw new TypeError('fetch failed');
    return new Response(reason ? JSON.stringify({ reason }) : null, { status });
  };
  return { sent, send };
}
const jwt = async () => 'signed';
const counted = (db) => db.calls.find((c) => c.rpc === 'count_push_send')?.args;

test('each phone gets the alert at its own build\'s Apple host, with the link a tap opens', async () => {
  const db = fakeDb([{ token: PHONE, sandbox: false }, { token: DEV, sandbox: true }]);
  const apple = fakeApple();
  const answer = await handle(ALERT, db, apple.send, jwt);
  assert.deepEqual(answer, { status: 200, body: { ok: true, tokens: 2, delivered: 2, dead: 0 } });
  assert.deepEqual(apple.sent.map((s) => s.url).sort(),
    [`${HOSTS.live}/3/device/${PHONE}`, `${HOSTS.sandbox}/3/device/${DEV}`].sort());
  assert.deepEqual(apple.sent[0].headers,
    { authorization: 'bearer signed', 'apns-topic': TOPIC, 'apns-push-type': 'alert', 'apns-priority': '10' });
  assert.deepEqual(apple.sent[0].payload,
    { aps: { alert: { title: 'Fall Festival', body: 'Starts in an hour' }, sound: 'default' }, link: EVENT });
  assert.deepEqual(db.calls[0], { read: 'push_tokens', where: { user_id: AVERY } });
  assert.deepEqual(counted(db), { p_user: AVERY, p_kind: 'test', p_tokens: 2, p_delivered: 2 });
});

test('a chat\'s alert carries its id and stacks with that chat\'s others', async () => {
  const chat = '99999999-8888-7777-6666-555555555555';
  const apple = fakeApple();
  await handle({ ...ALERT, link: undefined, chat }, fakeDb([{ token: PHONE, sandbox: false }]), apple.send, jwt);
  assert.deepEqual(apple.sent[0].payload,
    { aps: { alert: { title: 'Fall Festival', body: 'Starts in an hour' }, sound: 'default', 'thread-id': chat }, chat });
});

test('a token Apple calls dead is deleted; a busy Apple or no answer keeps it', async () => {
  const tokens = [PHONE, DEV, OLD, 'aa'.repeat(32), 'bb'.repeat(32)].map((token) => ({ token, sandbox: false }));
  const db = fakeDb(tokens);
  const apple = fakeApple({
    [DEV]: { status: 410, reason: 'Unregistered' },
    [OLD]: { status: 400, reason: 'BadDeviceToken' },
    ['aa'.repeat(32)]: { status: 429, reason: 'TooManyRequests' },
    ['bb'.repeat(32)]: { reason: 'offline' },
  });
  const answer = await handle(ALERT, db, apple.send, jwt);
  assert.deepEqual(answer.body, { ok: true, tokens: 5, delivered: 1, dead: 2 });
  assert.deepEqual(db.calls.find((c) => c.deleted).deleted.sort(), [DEV, OLD].sort());
  assert.deepEqual(counted(db), { p_user: AVERY, p_kind: 'test', p_tokens: 5, p_delivered: 1 });
});

test('after Log out the account has no phone: nothing goes to Apple, and the count says 0 delivered', async () => {
  const db = fakeDb([]);
  const apple = fakeApple();
  let signed = false;
  const answer = await handle(ALERT, db, apple.send, async () => (signed = true, 'signed'));
  assert.deepEqual(answer.body, { ok: true, tokens: 0, delivered: 0, dead: 0 });
  assert.equal(apple.sent.length, 0);
  assert.equal(signed, false, 'no key needed for nobody');
  assert.deepEqual(counted(db), { p_user: AVERY, p_kind: 'test', p_tokens: 0, p_delivered: 0 });
});

test('a body without who, what or words, or a link the app doesn\'t open, is refused before anything is read', async () => {
  for (const bad of [null, { ...ALERT, user_id: 'avery' }, { ...ALERT, kind: '' }, { ...ALERT, title: ' ' },
    { ...ALERT, body: undefined }, { ...ALERT, link: 'https://evil.example/e/1' }, { ...ALERT, chat: 'x' }]) {
    const db = fakeDb([{ token: PHONE, sandbox: false }]);
    assert.equal((await handle(bad, db, fakeApple().send, jwt)).status, 400, JSON.stringify(bad));
    assert.equal(db.calls.length, 0);
  }
});

test('no key or no database says so, and sends nothing', async () => {
  const apple = fakeApple();
  const noKey = await handle(ALERT, fakeDb([{ token: PHONE, sandbox: false }]), apple.send,
    async () => { throw new Error('APPLE_P8 or APPLE_KEY_ID not set'); });
  assert.deepEqual(noKey, { status: 503, body: { ok: false, reason: 'no Apple key' } });
  assert.equal((await handle(ALERT, fakeDb([], { failRead: true }), apple.send, jwt)).status, 502);
  assert.equal(apple.sent.length, 0);
});

test('the provider token is an ES256 JWT from the team, under the key\'s id, that the key\'s public half verifies', async () => {
  const { subtle } = webcrypto;
  const pair = await subtle.generateKey({ name: 'ECDSA', namedCurve: 'P-256' }, true, ['sign', 'verify']);
  const der = Buffer.from(await subtle.exportKey('pkcs8', pair.privateKey)).toString('base64');
  // As Apple's .p8 file reads: PEM lines and line breaks.
  const p8 = `-----BEGIN PRIVATE KEY-----\n${der.match(/.{1,64}/g).join('\n')}\n-----END PRIVATE KEY-----\n`;
  const token = await appleJWT(p8, 'KEY1234567', Date.UTC(2026, 11, 6));
  const [head, claims, signature] = token.split('.');
  const read = (part) => JSON.parse(Buffer.from(part, 'base64url').toString());
  assert.deepEqual(read(head), { alg: 'ES256', kid: 'KEY1234567' });
  assert.deepEqual(read(claims), { iss: TEAM, iat: Date.UTC(2026, 11, 6) / 1000 });
  assert.ok(await subtle.verify({ name: 'ECDSA', hash: 'SHA-256' }, pair.publicKey, Buffer.from(signature, 'base64url'),
    new TextEncoder().encode(`${head}.${claims}`)));
  // The secret pasted with its line breaks written as \n reads the same.
  assert.equal((await appleJWT(p8.replace(/\n/g, '\\n'), 'KEY1234567', 0)).split('.')[0], head);
});
