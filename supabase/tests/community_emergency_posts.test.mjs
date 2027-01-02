// A neighbour's emergency post on Community (supabase/migrations/*_neighbour_emergency_posts.sql, BP app friends 38):
// add_emergency_story writes its story only under friends 29's rules on whose posts may go, only the server calls it,
// and a report takes a post's story out of every neighbour's read until the Review queue's Keep.
// Run in PGlite: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const as = signedIn(db);
const ADULT = '00000000-0000-0000-0000-0000000000d1';
const TEEN = '00000000-0000-0000-0000-0000000000d2';
const NO_AGE = '00000000-0000-0000-0000-0000000000d3';
const READER = '00000000-0000-0000-0000-0000000000d4';
await people(db, ADULT, TEEN, NO_AGE, READER);
await db.query(`insert into public.town_profiles (user_id, display_name, birthday) values
                ($1, 'Ann', '1980-05-01'), ($2, 'Tim', current_date - interval '15 years'), ($3, 'Ned', null),
                ($4, 'Rae', '1990-01-01')`, [ADULT, TEEN, NO_AGE, READER]);

let n = 0;
const id = () => `00000000-0000-0000-0000-${String(++n).padStart(12, '0')}`;
async function post(who, set = {}) {
  const p = id();
  await db.query(`insert into public.club_events (id, submitted_by, category, kind, title, status)
                  values ($1, $2, 'other', 'post', 'Fire on College Ave, stay back', 'approved')`, [p, who]);
  for (const [col, v] of Object.entries(set)) await db.query(`update public.club_events set ${col} = $2 where id = $1`, [p, v]);
  return p;
}
const add = async (p, missing = false) =>
  (await as('service', `select public.add_emergency_story($1, $2) as ok`, [p, missing]))[0].ok;
const story = async (p) => (await db.query(`select why from public.community_stories where post_id = $1`, [p])).rows[0]?.why;
const seen = async (who, p) => (await as(who, `select post_id from public.community_stories where post_id = $1`, [p])).length;

test('a town-wide emergency by an adult becomes a Community story, once', async () => {
  const p = await post(ADULT);
  assert.equal(await add(p), true);
  assert.equal(await story(p), 'emergency');
  assert.equal(await add(p), false);
  assert.equal(await seen(READER, p), 1);
  assert.equal(await seen(null, p), 1);
});

test("whose posts may not go: under 18, no birthday, Friends-only, a Group's, a business's, pending", async () => {
  const club = (await db.query(`insert into public.clubs (name, status) values ('Runners', 'approved') returning id`)).rows[0].id;
  for (const p of [await post(TEEN), await post(NO_AGE), await post(ADULT, { friends_only: true }),
                   await post(ADULT, { club_id: club }), await post(ADULT, { as_place: 'bad-habit' }),
                   await post(ADULT, { status: 'pending' })]) {
    assert.equal(await add(p), false);
    assert.equal(await story(p), undefined);
  }
});

test('nor a post by someone blocked, reported, banned, anonymous or nameless, nor a reported post', async () => {
  const cases = [
    [`insert into private.blocks (blocker_id, blocked_id) values ('${READER}', $1)`],
    [`insert into private.person_reports (person_id, reason) values ($1, 'scam')`],
    [`update auth.users set banned_until = now() + interval '1 day' where id = $1`],
    [`update auth.users set is_anonymous = true where id = $1`],
    [`update public.town_profiles set display_name = '123' where user_id = $1`],
  ];
  for (const [i, [sql]] of cases.entries()) {
    const who = `00000000-0000-0000-0000-0000000001${String(i).padStart(2, '0')}`;
    await people(db, who);
    await db.query(`insert into public.town_profiles (user_id, display_name, birthday) values ($1, 'Liz', '1970-01-01')`, [who]);
    await db.query(sql, [who]);
    const p = await post(who);
    assert.equal(await add(p), false, sql);
  }
  const reported = await post(ADULT);
  await db.query(`insert into public.reports (event_id, reason) values ($1, 'scam')`, [reported]);
  assert.equal(await add(reported), false);
});

test('only the server writes one', async () => {
  const p = await post(ADULT);
  await assert.rejects(as(ADULT, `select public.add_emergency_story($1, false)`, [p]));
  await assert.rejects(as(null, `select public.add_emergency_story($1, true)`, [p]));
  assert.equal(await story(p), undefined);
});

test("a report takes it off Community at once; the Review queue's Keep brings it back", async () => {
  const p = await post(ADULT);
  await add(p);
  await db.query(`insert into public.reports (event_id, reason) values ($1, 'scam')`, [p]);
  assert.deepEqual([await seen(READER, p), await seen(null, p)], [0, 0]);
  await db.query(`delete from public.reports where event_id = $1`, [p]); // resolve_reports' Keep
  assert.equal(await seen(READER, p), 1);
  // A News story never hides for a report.
  const news = id();
  await db.query(`insert into public.board_items (id, title, category, source_name) values ($1, 'Food drive', 'business', 'Krewe')`, [news]);
  await db.query(`insert into public.community_stories (news_id) values ($1)`, [news]);
  assert.equal((await as(READER, `select 1 from public.community_stories where news_id = $1`, [news])).length, 1);
});

test('its own poster still reads a reported one, so Take out of Community still takes it out', async () => {
  const p = await post(ADULT);
  await add(p);
  await db.query(`insert into public.reports (event_id, reason) values ($1, 'scam')`, [p]);
  assert.equal(await seen(ADULT, p), 1);
  await as(ADULT, `delete from public.community_stories where post_id = $1`, [p]);
  await db.query(`delete from public.reports where event_id = $1`, [p]);
  assert.equal(await seen(READER, p), 0);
});

test('an emergency leaves 2 days after it was posted, a missing person 7, for everyone; another post story stays', async () => {
  const old = await post(ADULT);
  await add(old);
  const gone = await post(ADULT);
  await add(gone, true);
  assert.equal(await story(gone), 'missing person');
  await db.query(`update public.club_events set created_at = now() - interval '6 days 23 hours' where id = $1`, [gone]);
  assert.equal(await seen(READER, gone), 1);
  await db.query(`update public.club_events set created_at = now() - interval '7 days 1 hour' where id = $1`, [gone]);
  assert.equal(await seen(READER, gone), 0);
  const picked = await post(ADULT);
  await db.query(`insert into public.community_stories (post_id, why) values ($1, 'neighbour post; two checks agreed')`, [picked]);
  await db.query(`update public.club_events set created_at = now() - interval '47 hours' where id = $1`, [old]);
  assert.equal(await seen(READER, old), 1);
  await db.query(`update public.club_events set created_at = now() - interval '49 hours' where id = any($1)`, [[old, picked]]);
  assert.deepEqual([await seen(READER, old), await seen(ADULT, old), await seen(READER, picked)], [0, 0, 1]);
});
