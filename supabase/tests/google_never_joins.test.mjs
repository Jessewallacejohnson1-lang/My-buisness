// Fixed stories for google_never_joins (supabase/migrations/*_google_never_joins.sql), run in PGlite: Google may be an
// account's first way in, and never a second one. Run: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';

const db = await realDatabase();
const id = '00000000-0000-0000-0000-00000000000a';

// An account as GoTrue makes it: its row first, then the identity it signed up with, in one transaction.
async function account(password, ...providers) {
  await db.query('delete from auth.users');
  await db.query(`insert into auth.users (id, email, encrypted_password) values ($1, 'avery@example.com', $2)`, [id, password]);
  for (const p of providers) await identity(p);
}
const identity = (provider) =>
  db.query('insert into auth.identities (user_id, provider, provider_id) values ($1, $2, $2)', [id, provider]);
const providers = async () =>
  (await db.query('select provider from auth.identities order by provider')).rows.map((r) => r.provider);
const refused = { code: 'PT409' };

test('a new Google account goes in, whether GoTrue keeps no password as empty or as null', async () => {
  for (const none of ['', null]) {
    await account(none, 'google');
    assert.deepEqual(await providers(), ['google']);
  }
});

test("a stranger's email account with that address is never joined, and is left as it was", async () => {
  await account('a stranger', 'email');
  await assert.rejects(identity('google'), refused);
  assert.deepEqual(await providers(), ['email']);
  assert.equal((await db.query('select encrypted_password p from auth.users')).rows[0].p, 'a stranger');
});

test('nor an account with a password and no identity, nor one with a phone', async () => {
  await account('a password');
  await assert.rejects(identity('google'), refused);
  await account('', 'phone');
  await assert.rejects(identity('google'), refused);
});

test("nor a Google account by another provider, Apple's to come", async () => {
  await account('', 'google');
  await assert.rejects(identity('apple'), refused);
});

test('a returning Google sign-in, an email sign-up and a Google account that adds a password or a phone are untouched', async () => {
  await account('', 'google');
  await db.query(`update auth.identities set identity_data = '{"name":"Avery"}'`);
  await db.query(`update auth.users set encrypted_password = 'set since'`);
  await identity('phone');
  await identity('email');
  assert.deepEqual(await providers(), ['email', 'google', 'phone']);
  await account('averys own', 'email');
  assert.deepEqual(await providers(), ['email']);
});
