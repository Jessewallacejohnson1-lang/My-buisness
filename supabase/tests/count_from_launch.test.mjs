// Fixed stories for what Insights counts from Launch day (supabase/migrations/*_count_from_launch.sql, BP app
// docs/plans/business-accounts, ticket 10), run in PGlite: a Place or Organizer page's opens and taps and a card seen
// outside the Town feed go in insight_actions as the app sends them, once per person, thing and kind a Town day; every
// follow and unfollow leaves a dated line in follow_log; nobody reads either through the API. Run: `npm test` here.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const as = signedIn(db);
const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const [ANNA, BEN] = [id(1), id(2)];
const [KREWE, CITY, FAIR, POST, STORY, GONE] = [id(800), id(810), id(700), id(701), id(600), id(999)];

async function reset() {
  await db.exec(`reset role; reset request.jwt.claims;
    delete from public.insight_actions; delete from public.town_follows;
    delete from public.club_events; delete from public.board_items; delete from public.places;
    delete from public.town_pages; delete from public.town_profiles; delete from auth.users;
    delete from public.follow_log;`);
  for (const [who, name] of [[ANNA, 'Anna Lee'], [BEN, 'Ben Ortiz']]) {
    await db.query('insert into auth.users (id) values ($1)', [who]);
    await db.query('insert into public.town_profiles (user_id, display_name) values ($1, $2)', [who, name]);
  }
  await db.query(`insert into public.places (id, name, lat, lon, family, primary_type, entry_id)
                  values ($1, 'Krewe', 45.5, -94.3, 'food', 'restaurant', 'krewe')`, [KREWE]);
  await db.query(`insert into public.town_pages (id, town, slug, name, kind, source_name)
                  values ($1, 'st-joseph-mn', 'city', 'City of St. Joseph', 'City government', 'City of St. Joseph')`, [CITY]);
  await db.query(`insert into public.club_events (id, title, kind) values ($1, 'Fair', 'event'), ($2, 'Hi', 'post')`,
                 [FAIR, POST]);
  await db.query(`insert into public.board_items (id, title, category, source_name)
                  values ($1, 'New menu', 'business', 'Krewe')`, [STORY]);
}

// One batch as the app sends it: signed in, only the thing and the kind, in one insert.
const send = (who, rows) => as(who,
  `insert into public.insight_actions (target_type, target_id, action)
   select * from unnest($1::text[], $2::uuid[], $3::text[])`,
  [rows.map((r) => r[0]), rows.map((r) => r[1]), rows.map((r) => r[2])]);
const saved = async () => (await db.query(
  'select user_id, target_type, target_id, action from public.insight_actions order by 1, 2, 3, 4')).rows
  .map((r) => [r.user_id, r.target_type, r.target_id, r.action]);
const follow = (who, type, target) => as(who, 'select public.follow_target($1, $2)', [type, target]);
const unfollow = (who, type, target) => as(who, 'select public.unfollow_target($1, $2)', [type, target]);
const lines = async () => (await db.query(
  `select target_id, follower_id, followed, at is not null as dated from public.follow_log order by at, followed desc`)).rows
  .map((r) => [r.target_id, r.follower_id, r.followed, r.dated]);

test("a Place page's and an Organizer page's opens and taps are saved once a Town day each", async () => {
  await reset();
  await send(ANNA, [['place', KREWE, 'open'], ['place', KREWE, 'open'], ['place', KREWE, 'directions'],
                    ['place', KREWE, 'website'], ['place', KREWE, 'facebook'], ['place', KREWE, 'instagram'],
                    ['place', KREWE, 'phone'], ['page', CITY, 'open']]);
  await send(ANNA, [['place', KREWE, 'directions'], ['page', CITY, 'open']]);
  await send(BEN, [['place', KREWE, 'open']]);
  assert.deepEqual(await saved(), [
    [ANNA, 'page', CITY, 'open'],
    [ANNA, 'place', KREWE, 'directions'], [ANNA, 'place', KREWE, 'facebook'], [ANNA, 'place', KREWE, 'instagram'],
    [ANNA, 'place', KREWE, 'open'], [ANNA, 'place', KREWE, 'phone'], [ANNA, 'place', KREWE, 'website'],
    [BEN, 'place', KREWE, 'open'],
  ]);
});

test('an Event, post or News card seen outside the Town feed is saved once a Town day, and again the next', async () => {
  await reset();
  await send(ANNA, [['event', FAIR, 'seen'], ['event', FAIR, 'seen'], ['event', POST, 'seen'], ['news', STORY, 'seen']]);
  assert.deepEqual(await saved(), [[ANNA, 'event', FAIR, 'seen'], [ANNA, 'event', POST, 'seen'],
                                   [ANNA, 'news', STORY, 'seen']]);
  await db.query(`delete from public.insight_actions`);
  await db.query(`insert into public.insight_actions (user_id, target_type, target_id, action, at) values
                  ($1, 'event', $2, 'seen', '2026-12-12 23:30-06'), ($1, 'event', $2, 'seen', '2026-12-13 00:10-06')`,
                 [ANNA, FAIR]);
  assert.equal((await saved()).length, 2, 'two Town days, two rows');
  // The Town feed's own counts don't move: a seen card is not a feed view.
  const feed = await db.query('select (select count(*) from public.feed_actions) + (select count(*) from public.news_views) n');
  assert.equal(Number(feed.rows[0].n), 0);
});

test('a thing that has gone is skipped and the rest of the batch still lands', async () => {
  await reset();
  await send(ANNA, [['place', GONE, 'open'], ['event', GONE, 'seen'], ['place', KREWE, 'open']]);
  assert.deepEqual(await saved(), [[ANNA, 'place', KREWE, 'open']]);
});

test('a kind that does not fit is refused: a page is not seen, a card is not opened here, no unknown kinds', async () => {
  await reset();
  await assert.rejects(send(ANNA, [['place', KREWE, 'seen']]), /insight_actions_kind_fits/);
  await assert.rejects(send(ANNA, [['event', FAIR, 'open']]), /insight_actions_kind_fits/);
  await assert.rejects(send(ANNA, [['place', KREWE, 'stare']]), /insight_actions_action_check/);
});

test("one account can't read another's rows, nor its own, nor write in someone else's name", async () => {
  await reset();
  await send(ANNA, [['place', KREWE, 'open']]);
  await follow(ANNA, 'place', KREWE);
  for (const table of ['insight_actions', 'follow_log']) {
    await assert.rejects(as(BEN, `select * from public.${table}`), /permission denied/, `${table}: not another's`);
    await assert.rejects(as(ANNA, `select * from public.${table}`), /permission denied/, `${table}: not even your own`);
    await assert.rejects(as(null, `select * from public.${table}`), /permission denied/, `${table}: not signed out`);
  }
  await assert.rejects(as(BEN, `insert into public.insight_actions (user_id, target_type, target_id, action)
                                values ($1, 'place', $2, 'open')`, [ANNA, KREWE]), /permission denied/);
  await assert.rejects(as(null, `insert into public.insight_actions (target_type, target_id, action)
                                 values ('place', $1, 'open')`, [KREWE]), /permission denied/);
  await assert.rejects(as(BEN, `insert into public.follow_log (target_type, target_id, followed)
                                values ('place', $1, true)`, [KREWE]), /permission denied/);
  assert.equal((await saved()).length, 1);
});

test('an unfollow leaves its dated line; following twice is one line; a person followed leaves none', async () => {
  await reset();
  await follow(ANNA, 'place', KREWE);
  await follow(ANNA, 'place', KREWE);
  await follow(ANNA, 'page', CITY);
  await unfollow(ANNA, 'place', KREWE);
  await unfollow(ANNA, 'place', KREWE);
  await follow(ANNA, 'profile', BEN);
  await unfollow(ANNA, 'profile', BEN);
  assert.deepEqual(await lines(), [[KREWE, ANNA, true, true], [CITY, ANNA, true, true], [KREWE, ANNA, false, true]]);
  const { rows } = await db.query('select count(*)::int n from public.town_follows where target_id = $1', [KREWE]);
  assert.equal(rows[0].n, 0, 'the follow itself is gone, its line stays');
});

test("a deleted account's follows end as unfollow lines with no name, and its counted rows go", async () => {
  await reset();
  await follow(BEN, 'place', KREWE);
  await send(BEN, [['place', KREWE, 'open']]);
  await db.query('delete from auth.users where id = $1', [BEN]);
  assert.deepEqual(await lines(), [[KREWE, null, true, true], [KREWE, null, false, true]]);
  assert.deepEqual(await saved(), []);
});
