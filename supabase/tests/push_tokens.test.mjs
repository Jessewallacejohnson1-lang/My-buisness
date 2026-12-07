// Fixed stories for push_tokens (supabase/migrations/*_push_tokens.sql, BP app docs/plans/notifications, ticket 02):
// a phone's token is the account's that registered it last, a person reads only their own, Log out takes the phone's
// away, a deleted account's go with it, and only the service key counts a send. Run: `npm install && npm test` here.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const as = signedIn(db);
const AVERY = '00000000-0000-0000-0000-00000000000a';
const BLAKE = '00000000-0000-0000-0000-00000000000b';
const PHONE = 'ab'.repeat(32);
const IPAD = 'cd'.repeat(32);
await people(db, AVERY, BLAKE);

const owners = async () =>
  (await db.query('select token, user_id, sandbox from public.push_tokens order by token')).rows;
const register = (who, token, sandbox = false) =>
  as(who, 'select public.register_push_token($1, $2)', [token, sandbox]);

test('a person reads their own tokens and never another account\'s', async () => {
  await db.exec('delete from public.push_tokens');
  await register(AVERY, PHONE);
  await register(BLAKE, IPAD, true);
  assert.deepEqual((await as(AVERY, 'select token from public.push_tokens')).map((r) => r.token), [PHONE]);
  assert.deepEqual((await as(BLAKE, 'select token, sandbox from public.push_tokens')), [{ token: IPAD, sandbox: true }]);
  assert.deepEqual(await as(null, 'select public.push_tokens.token from public.push_tokens').catch((e) => e.message),
    'permission denied for table push_tokens', 'signed out reads nothing');
});

test('nobody writes the table straight, only through the functions', async () => {
  await db.exec('delete from public.push_tokens');
  for (const sql of [
    `insert into public.push_tokens (token, user_id, sandbox) values ('${PHONE}', '${AVERY}', false)`,
    `update public.push_tokens set user_id = '${AVERY}'`,
    'delete from public.push_tokens',
  ]) {
    await assert.rejects(as(AVERY, sql), /permission denied/, sql);
  }
});

test('the phone is the account\'s that registered it last, and its build kind follows', async () => {
  await db.exec('delete from public.push_tokens');
  await register(AVERY, PHONE.toUpperCase(), true);
  assert.deepEqual(await owners(), [{ token: PHONE, user_id: AVERY, sandbox: true }], 'kept lowercase');
  await register(BLAKE, PHONE, false);
  assert.deepEqual(await owners(), [{ token: PHONE, user_id: BLAKE, sandbox: false }], 'Blake signed in on that phone');
  await assert.rejects(register(null, IPAD), /permission denied/, 'signed out registers nothing');
  await assert.rejects(register(AVERY, 'not a token'), /push_tokens_token_check/);
});

test('Log out takes only this phone away, and only from its own account', async () => {
  await db.exec('delete from public.push_tokens');
  await register(AVERY, PHONE);
  await register(AVERY, IPAD);
  await as(BLAKE, 'select public.forget_push_token($1)', [PHONE]);
  assert.equal((await owners()).length, 2, 'Blake can\'t take Avery\'s phone away');
  await as(AVERY, 'select public.forget_push_token($1)', [PHONE]);
  assert.deepEqual((await owners()).map((r) => r.token), [IPAD]);
});

test('a deleted account\'s tokens and send counts go with it', async () => {
  const GONE = '00000000-0000-0000-0000-00000000000c';
  await people(db, GONE);
  await register(GONE, 'ef'.repeat(32));
  await as('service', 'select public.count_push_send($1, $2, 1, 1)', [GONE, 'test']);
  await db.query('delete from auth.users where id = $1', [GONE]);
  assert.equal((await db.query('select count(*)::int n from public.push_tokens where user_id = $1', [GONE])).rows[0].n, 0);
  assert.equal((await db.query('select count(*)::int n from private.push_sends where user_id = $1', [GONE])).rows[0].n, 0);
});

test('only the service key counts a send', async () => {
  await db.exec('delete from private.push_sends');
  await as('service', 'select public.count_push_send($1, $2, 2, 1)', [AVERY, 'test']);
  assert.deepEqual((await db.query('select kind, tokens, delivered from private.push_sends')).rows,
    [{ kind: 'test', tokens: 2, delivered: 1 }]);
  await assert.rejects(as(AVERY, 'select public.count_push_send($1, $2, 1, 1)', [AVERY, 'fake']), /permission denied/);
  await assert.rejects(as(AVERY, 'select * from private.push_sends'), /permission denied/);
});
