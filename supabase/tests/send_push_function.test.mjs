// The sender (supabase/functions/send-push/handle.ts, BP app docs/plans/notifications, tickets 02 and 03): each story
// sends a body to handle() with the database and Apple faked, and checks who was left out, which host each phone's
// alert went to, what it carried, the dead tokens deleted and the count kept. The key check and the real clients stay
// in index.ts. Run: `npm test` here.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { webcrypto } from 'node:crypto';
import { appleJWT, handle, HOSTS, TEAM, TOPIC } from '../functions/send-push/handle.ts';

const AVERY = '00000000-0000-0000-0000-00000000000a';
const BLAKE = '00000000-0000-0000-0000-00000000000b';
const EVENT = 'https://blockpartymn.com/e/11111111-2222-3333-4444-555555555555';
const PHONE = 'ab'.repeat(32), DEV = 'cd'.repeat(32), OLD = 'ef'.repeat(32);
const ALERT = { user_id: AVERY, kind: 'test', title: 'Fall Festival', body: 'Starts in an hour', link: EVENT };

// The database: the tokens (Avery's unless they name someone), who turned the kind off, each person's app-icon number
// (push_people's answer, faked: the real one is in launch_alerts.test.mjs), and every call made: { read, where },
// { deleted }, { rpc, args }.
function fakeDb(tokens, { failRead = false, off = [], badge = {} } = {}) {
  const calls = [];
  const all = tokens.map((t) => ({ user_id: AVERY, ...t }));
  return {
    calls,
    from: (table) => ({
      select: () => ({
        in: async (col, list) => (calls.push({ read: table, where: { [col]: list } }),
          failRead ? { data: null, error: { code: 'XX000' } } : { data: all.filter((t) => list.includes(t.user_id)), error: null }),
      }),
      delete: () => ({ in: async (col, list) => (calls.push({ deleted: list }), { error: null }) }),
    }),
    rpc: async (name, args) => {
      calls.push({ rpc: name, args });
      if (name !== 'push_people') return { error: null };
      const kept = [...new Set(args.p_users)].filter((u) => args.p_kind === 'test' || !off.includes(u));
      return { data: kept.map((u) => ({ user_id: u, badge: u in badge ? badge[u] : 0 })), error: null };
    },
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
const countedAll = (db) => db.calls.filter((c) => c.rpc === 'count_push_send').map((c) => c.args)
  .sort((a, b) => a.p_user.localeCompare(b.p_user));

test('each phone gets the alert at its own build\'s Apple host, with the link a tap opens', async () => {
  const db = fakeDb([{ token: PHONE, sandbox: false }, { token: DEV, sandbox: true }]);
  const apple = fakeApple();
  const answer = await handle(ALERT, db, apple.send, jwt);
  assert.deepEqual(answer, { status: 200, body: { ok: true, people: 1, tokens: 2, delivered: 2, dead: 0 } });
  assert.deepEqual(apple.sent.map((s) => s.url).sort(),
    [`${HOSTS.live}/3/device/${PHONE}`, `${HOSTS.sandbox}/3/device/${DEV}`].sort());
  assert.deepEqual(apple.sent[0].headers,
    { authorization: 'bearer signed', 'apns-topic': TOPIC, 'apns-push-type': 'alert', 'apns-priority': '10' });
  assert.deepEqual(apple.sent[0].payload, { aps: { alert: { title: 'Fall Festival', body: 'Starts in an hour' },
    sound: 'default', badge: 0 }, kind: 'test', link: EVENT });
  assert.deepEqual(db.calls[0], { rpc: 'push_people', args: { p_users: [AVERY], p_kind: 'test' } });
  assert.deepEqual(db.calls[1], { read: 'push_tokens', where: { user_id: [AVERY] } });
  assert.deepEqual(counted(db), { p_user: AVERY, p_kind: 'test', p_tokens: 2, p_delivered: 2 });
});

test('a chat\'s alert carries its id and stacks with that chat\'s others', async () => {
  const chat = '99999999-8888-7777-6666-555555555555';
  const apple = fakeApple();
  await handle({ ...ALERT, link: undefined, chat }, fakeDb([{ token: PHONE, sandbox: false }]), apple.send, jwt);
  assert.deepEqual(apple.sent[0].payload, { aps: { alert: { title: 'Fall Festival', body: 'Starts in an hour' },
    sound: 'default', badge: 0, 'thread-id': chat }, kind: 'test', chat });
});

test('one call reaches many people: each phone carries its own app-icon number, and each person is counted', async () => {
  const db = fakeDb([{ token: PHONE, sandbox: false }, { user_id: BLAKE, token: DEV, sandbox: false }],
    { badge: { [AVERY]: 3, [BLAKE]: 1 } });
  const apple = fakeApple();
  const post = '11111111-2222-3333-4444-666666666666';
  const answer = await handle({ user_ids: [AVERY, BLAKE, AVERY], kind: 'comment', body: 'Ana Ruiz commented: "Hi"',
    post, thread: post }, db, apple.send, jwt);
  assert.deepEqual(answer.body, { ok: true, people: 2, tokens: 2, delivered: 2, dead: 0 });
  const to = Object.fromEntries(apple.sent.map((s) => [s.url.split('/').pop(), s.payload]));
  assert.deepEqual(to[PHONE], { aps: { alert: { body: 'Ana Ruiz commented: "Hi"' }, sound: 'default', badge: 3,
    'thread-id': post }, kind: 'comment', post }, 'no title: Apple shows the app\'s name');
  assert.equal(to[DEV].aps.badge, 1);
  assert.deepEqual(countedAll(db), [
    { p_user: AVERY, p_kind: 'comment', p_tokens: 1, p_delivered: 1 },
    { p_user: BLAKE, p_kind: 'comment', p_tokens: 1, p_delivered: 1 }]);
});

test('a kind push_people counts no number for (a morning, a final) leaves the badge out, so the phone keeps its own', async () => {
  const db = fakeDb([{ token: PHONE, sandbox: false }], { badge: { [AVERY]: null } });
  const apple = fakeApple();
  await handle({ user_ids: [AVERY], kind: 'event_today', body: 'Rocktoberfest is today at 4 PM.', link: EVENT }, db,
    apple.send, jwt);
  assert.deepEqual(apple.sent[0].payload.aps, { alert: { body: 'Rocktoberfest is today at 4 PM.' }, sound: 'default' });
});

test('someone who turned the kind off gets nothing and isn\'t counted; a test send reaches them anyway', async () => {
  const tokens = [{ token: PHONE, sandbox: false }, { user_id: BLAKE, token: DEV, sandbox: false }];
  const db = fakeDb(tokens, { off: [BLAKE] });
  const apple = fakeApple();
  const answer = await handle({ user_ids: [AVERY, BLAKE], kind: 'message', title: 'Maya Lund', body: 'Saturday it is' },
    db, apple.send, jwt);
  assert.deepEqual(answer.body, { ok: true, people: 1, tokens: 1, delivered: 1, dead: 0 });
  assert.deepEqual(apple.sent.map((s) => s.url.split('/').pop()), [PHONE]);
  assert.deepEqual(countedAll(db).map((c) => c.p_user), [AVERY]);
  const test = fakeApple();
  await handle({ user_ids: [AVERY, BLAKE], kind: 'test', body: 'Hello' }, fakeDb(tokens, { off: [BLAKE] }), test.send, jwt);
  assert.equal(test.sent.length, 2);
});

test('a moved Event\'s alert replaces the last one for it on the phone; long words are cut short of Apple\'s limit', async () => {
  const apple = fakeApple();
  await handle({ user_id: AVERY, kind: 'event_changed', body: 'é'.repeat(3000), link: EVENT, collapse: 'event-1' },
    fakeDb([{ token: PHONE, sandbox: false }]), apple.send, jwt);
  assert.equal(apple.sent[0].headers['apns-collapse-id'], 'event-1');
  assert.equal(Array.from(apple.sent[0].payload.aps.alert.body).length, 500);
  assert.ok(Buffer.byteLength(JSON.stringify(apple.sent[0].payload)) < 4096);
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
  assert.deepEqual(answer.body, { ok: true, people: 1, tokens: 5, delivered: 1, dead: 2 });
  assert.deepEqual(db.calls.find((c) => c.deleted).deleted.sort(), [DEV, OLD].sort());
  assert.deepEqual(counted(db), { p_user: AVERY, p_kind: 'test', p_tokens: 5, p_delivered: 1 });
});

test('after Log out the account has no phone: nothing goes to Apple, and the count says 0 delivered', async () => {
  const db = fakeDb([]);
  const apple = fakeApple();
  let signed = false;
  const answer = await handle(ALERT, db, apple.send, async () => (signed = true, 'signed'));
  assert.deepEqual(answer.body, { ok: true, people: 1, tokens: 0, delivered: 0, dead: 0 });
  assert.equal(apple.sent.length, 0);
  assert.equal(signed, false, 'no key needed for nobody');
  assert.deepEqual(counted(db), { p_user: AVERY, p_kind: 'test', p_tokens: 0, p_delivered: 0 });
});

test('a body without who, what or words, or a link the app doesn\'t open, is refused before anything is read', async () => {
  for (const bad of [null, { ...ALERT, user_id: 'avery' }, { ...ALERT, user_id: undefined, user_ids: [] },
    { ...ALERT, user_id: undefined, user_ids: [AVERY, 'x'] }, { ...ALERT, kind: '' }, { ...ALERT, title: 7 },
    { ...ALERT, body: undefined }, { ...ALERT, link: 'https://evil.example/e/1' }, { ...ALERT, chat: 'x' },
    { ...ALERT, post: 'x' }, { ...ALERT, collapse: 'x'.repeat(65) }, { ...ALERT, thread: 'a b' }]) {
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
