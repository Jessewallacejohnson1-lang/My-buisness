// Apple and Google join an email account with the same address (supabase/migrations/*_apple_google_join.sql, BP app
// onboarding 60): google_never_joins is gone, so GoTrue's own rule decides. Run: `npm install && npm test` here.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';

const db = await realDatabase();
const id = '00000000-0000-0000-0000-00000000000a';

test('a Google or Apple way in joins an email account with a password', async () => {
  await db.query(`insert into auth.users (id, email, encrypted_password) values ($1, 'avery@example.com', 'hers')`, [id]);
  for (const p of ['email', 'google', 'apple']) {
    await db.query('insert into auth.identities (user_id, provider, provider_id) values ($1, $2, $2)', [id, p]);
  }
  const rows = (await db.query('select provider from auth.identities order by provider')).rows;
  assert.deepEqual(rows.map((r) => r.provider), ['apple', 'email', 'google']);
});
