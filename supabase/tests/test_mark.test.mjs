// The Test mark lives in app_metadata, which only the master key writes (BP app docs/plans/loopholes, ticket 24).
// A neighbour can write their own user_metadata: a `test` there made them unseen in neighbour search and Friend
// suggestions while they still saw everyone. Run: `npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { realDatabase, migrations } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const as = signedIn(db);
const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const [ANA, BEN, SAM] = [id(1), id(2), id(3)];

async function seed() {
  await db.exec('reset role; delete from public.town_profiles; delete from auth.users');
  for (const [who, name] of [[ANA, 'Ana Lee'], [BEN, 'Ben Ortiz'], [SAM, 'Sam Test']]) {
    await db.query('insert into auth.users (id) values ($1)', [who]);
    await db.query('insert into public.town_profiles (user_id, display_name) values ($1, $2)', [who, name]);
  }
}
const mark = (who, column) => db.query(`update auth.users set ${column} = '{"test": true}' where id = $1`, [who]);
const search = async (who, words) => (await as(who, 'select display_name from public.search_neighbors($1)', [words]))
  .map((r) => r.display_name);
const neighbours = async () => (await db.query('select id from private.neighbours order by id')).rows.map((r) => r.id);

test('a test mark in their own user_metadata leaves a neighbour an ordinary neighbour', async () => {
  await seed();
  await mark(SAM, 'raw_app_meta_data');   // a proof account, marked with the master key
  await mark(BEN, 'raw_user_meta_data');  // Ben sent the mark himself
  assert.deepEqual(await search(ANA, 'ben'), ['Ben Ortiz'], 'neighbours still find him');
  assert.deepEqual(await search(BEN, 'sam'), [], 'and he sees no Test account');
  assert.deepEqual(await search(ANA, 'sam'), [], 'the real Test account stays out of search');
  assert.deepEqual(await search(SAM, 'ben'), ['Ben Ortiz'], 'and still sees everyone');
  assert.deepEqual(await neighbours(), [ANA, BEN], 'he counts as a neighbour; the Test account does not');
});

test('every account marked before the change is still a Test account after it', async () => {
  await seed();
  await mark(SAM, 'raw_user_meta_data');  // marked the old way, at sign-up
  await db.query(`update auth.users set raw_app_meta_data = '{"provider": "email"}' where id = $1`, [SAM]);
  await db.exec(readFileSync(join(migrations, '20261221150746_test_mark_in_app_metadata.sql'), 'utf8'));
  assert.deepEqual(await search(ANA, 'sam'), []);
  assert.deepEqual(await neighbours(), [ANA, BEN]);
  const { rows: [{ app }] } = await db.query('select raw_app_meta_data app from auth.users where id = $1', [SAM]);
  assert.deepEqual(app, { provider: 'email', test: true }, 'what app_metadata held stays');
});
