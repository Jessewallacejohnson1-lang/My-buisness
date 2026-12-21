// The signals the morning re-rate reads (BP app feed-learns 08): Going, Hearts, comments, how many places post a card,
// and how many people saw it and did more than see it, the admin's own taps left out. Only the Watch key and the service
// key may read them.
// Run: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';

const db = await realDatabase();
const [A, B, C, JESSE] = ['a', 'b', 'c', 'd'].map((x) => `00000000-0000-0000-0000-00000000000${x}`);

test('a card\'s signals count each person once, and the admin is not the Town', async () => {
  await people(db, A, B, C, JESSE);
  await db.query(`update auth.users set raw_app_meta_data = '{"admin": true}' where id = $1`, [JESSE]);
  const { rows: [{ id: ev }] } = await db.query(`insert into public.club_events (title, event_date, source_name, status)
                                                values ('Tree lighting', '2026-12-04', 'City of St. Joseph', 'approved') returning id`);
  const { rows: [{ id: news }] } = await db.query(`insert into public.board_items (title, category, source_name, source_url, status)
                                                  values ('New bakery', 'business', 'Bakery', 'https://x/p', 'published') returning id`);
  for (const who of [A, B, JESSE]) await db.query('insert into public.event_rsvps (event_id, user_id) values ($1, $2)', [ev, who]);
  await db.query('insert into public.event_likes (event_id, user_id) values ($1, $2)', [ev, A]);
  await db.query('insert into public.news_likes (item_id, user_id) values ($1, $2), ($1, $3)', [news, A, JESSE]);
  await db.query(`insert into public.event_comments (event_id, user_id, body) values ($1, $2, 'See you there')`, [ev, B]);
  // Newsleaders twice, on two pages: one place.
  for (const [src, url] of [['City of St. Joseph', 'a'], ['Newsleaders', 'b'], ['Newsleaders', 'c'], ['Bad Habit Brewing', 'd']])
    await db.query(`insert into public.event_mentions (event_id, source_name, source_url, trust, sure) values ($1, $2, $3, 'official', true)`,
                   [ev, src, `https://x/${url}`]);
  const tap = (who, item, action, at = 'now()') => db.query(
    `insert into public.feed_actions (user_id, item_id, action, at) values ($1, $2, $3, ${at})`, [who, item, action]);
  await tap(A, ev, 'view'); await tap(A, ev, 'open'); await tap(B, ev, 'view'); await tap(C, ev, 'view');
  await tap(JESSE, ev, 'open'); await tap(C, ev, 'not_interested');
  await db.query(`insert into public.news_views (user_id, item_id, at) values ($1, $3, now() - interval '61 days'), ($2, $3, now())`, [B, C, news]);
  await db.query(`insert into public.news_actions (user_id, item_id, action) values ($1, $2, 'open')`, [C, news]);

  await db.exec(`set role watch; set request.jwt.claims = '{"role": "watch"}'`);
  const { rows } = await db.query('select * from public.importance_signals($1::uuid[]) order by going desc', [[ev, news]]);
  await db.exec('reset role; reset request.jwt.claims');
  assert.deepEqual(rows.map(({ id, ...r }) => r), [
    { going: 2, hearts: 1, comments: 1, places: 3, seen: 3, tapped: 1 },
    { going: 0, hearts: 1, comments: 0, places: 0, seen: 1, tapped: 1 },
  ], 'a tap older than 60 days, a Not interested and the admin count for nothing');
});

// feed-learns 12: a proof account or a simulator sign-up carries the Test mark, in app_metadata since loopholes 24.
test('a test install is not the Town either', async () => {
  const SIM = '00000000-0000-0000-0000-00000000000e';
  await people(db, SIM);
  await db.query(`update auth.users set raw_app_meta_data = '{"test": true}' where id = $1`, [SIM]);
  const { rows: [{ id: ev }] } = await db.query(`insert into public.club_events (title, event_date, source_name, status)
                                                values ('Tuba night', '2026-12-05', 'Tuba club', 'approved') returning id`);
  await db.query('insert into public.event_rsvps (event_id, user_id) values ($1, $2)', [ev, SIM]);
  await db.query('insert into public.event_likes (event_id, user_id) values ($1, $2)', [ev, SIM]);
  await db.query(`insert into public.event_comments (event_id, user_id, body) values ($1, $2, 'Test')`, [ev, SIM]);
  await db.query(`insert into public.feed_actions (user_id, item_id, action, at) values ($1, $2, 'open', now())`, [SIM, ev]);
  await db.exec(`set role watch; set request.jwt.claims = '{"role": "watch"}'`);
  const { rows } = await db.query('select * from public.importance_signals($1::uuid[])', [[ev]]);
  await db.exec('reset role; reset request.jwt.claims');
  assert.deepEqual(rows.map(({ id, ...r }) => r), [{ going: 0, hearts: 0, comments: 0, places: 0, seen: 0, tapped: 0 }]);
});

test('only the Watch key and the service key read the signals', async () => {
  for (const role of ['anon', 'authenticated']) {
    await db.exec(`set role ${role}`);
    await assert.rejects(db.query(`select * from public.importance_signals('{}'::uuid[])`), /permission denied/);
    await db.exec('reset role');
  }
});
