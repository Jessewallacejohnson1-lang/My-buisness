// Fixed stories for Interested on a post's ••• (supabase/migrations/*_post_interested.sql, BP app backlog 80), run in
// PGlite. Run: `npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';
import { signedIn } from './as.mjs';

const [ANNA, BEN] = ['a', 'b'].map((x) => `00000000-0000-0000-0000-00000000000${x}`);
const POST = '00000000-0000-0000-0000-000000000101';
const db = await realDatabase();
const as = signedIn(db);
await people(db, ANNA, BEN);
await db.exec(`insert into public.club_events (id, title) values ('${POST}', 'Snow day at the park')`);
const kept = async () => (await db.query(`select user_id, action from public.feed_actions where action = 'interested'
  order by user_id`)).rows.map((r) => [r.user_id, r.action]);

test('Interested is kept once per person, beside Not interested, and taken back', async () => {
  await as(ANNA, 'select public.set_interested($1)', [POST]);
  await as(ANNA, 'select public.set_interested($1)', [POST]);
  await as(BEN, 'select public.set_not_interested($1)', [POST]);
  assert.deepEqual(await kept(), [[ANNA, 'interested']]);
  await as(ANNA, 'select public.set_interested($1, false)', [POST]);
  assert.deepEqual(await kept(), []);
  assert.equal((await db.query(`select count(*)::int as n from public.feed_actions where action = 'not_interested'`)).rows[0].n, 1);
});

test('signed out, Interested is refused', async () => {
  await assert.rejects(as(null, 'select public.set_interested($1)', [POST]));
});
