// One News card (BP app docs/plans/codebase-health-3, ticket 02): when a News shows, the time it says and when it
// leaves are worked out once, and the Town feed, Following and Liked all say the same. The cases are
// news_cases.json, which the watch's self-test (sources/scripts/write_judged.py) reads too, so neither side can
// drift. Run: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { realDatabase, people } from './fixture.mjs';

const db = await realDatabase();
const ME = '00000000-0000-0000-0000-00000000000a';
const { cases } = JSON.parse(readFileSync(new URL('./news_cases.json', import.meta.url)));

// A story from a place I follow, hearted by me, so all three reads may show it.
async function story(c) {
  await db.exec(`reset role; reset request.jwt.claim.sub;
                 delete from public.news_likes; delete from public.board_items; delete from public.town_follows;
                 delete from public.places; delete from auth.users;`);
  await people(db, ME);
  const { rows: [{ id: place }] } = await db.query(
    `insert into public.places (lat, lon, family, name, entry_id) values (45.5, -94.3, 'business', 'White Peony', 'white-peony')
     returning id`);
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id) values ($1, 'place', $2)`, [ME, place]);
  const { rows: [{ id }] } = await db.query(
    `insert into public.board_items (title, blurb, category, source_name, source_url, status, place_entry_id,
                                     created_at, published_at, posted_at, starts_at, ends_on, importance)
     values ('Fall arrivals', 'New sweaters are in.', $1, 'White Peony', 'https://www.instagram.com/p/x/', 'published',
             'white-peony', $2, $3, $4, $5, $6, $7) returning id`,
    [c.category, c.created_at, c.published_at, c.posted_at ?? null, c.starts_at ?? null, c.ends_on ?? null, c.importance ?? null]);
  await db.query('insert into public.news_likes (user_id, item_id) values ($1, $2)', [ME, id]);
  return id;
}

// What each read says of the story at a moment: [created_at, leaves_at] as ms, or null when it isn't there.
async function reads(id, at) {
  await db.exec(`set role authenticated; set request.jwt.claim.sub = '${ME}'`);
  const one = async (sql, params) => {
    const { rows } = await db.query(sql, params);
    const r = rows.find((x) => x.id === id);
    return r ? [Date.parse(r.created_at), Date.parse(r.leaves_at)] : null;
  };
  const out = {
    feed: await one(`select id, created_at::text, leaves_at::text from public.get_town_feed($1::timestamptz, true)`, [at]),
    following: await one(`select id, created_at::text, leaves_at::text from public.get_following_news($1::timestamptz)`, [at]),
    liked: await one(`select (news->>'id')::uuid as id, news->>'created_at' as created_at, news->>'leaves_at' as leaves_at
                      from public.get_my_likes(($1::timestamptz at time zone 'America/Chicago')::date, $1::timestamptz)
                      where news is not null`, [at]),
  };
  await db.exec('reset role; reset request.jwt.claim.sub');
  return out;
}

const minute = 60_000;
const iso = (ms) => new Date(ms).toISOString();
const every = (v) => ({ feed: v, following: v, liked: v });

for (const c of cases) {
  test(`a News ${c.name}: the Town feed, Following and Liked agree`, async () => {
    const id = await story(c);
    const up = Math.max(Date.parse(c.published_at), Date.parse(c.shows_at ?? c.published_at));
    if (c.shows_at === null) {
      assert.deepEqual(await reads(id, iso(up + minute)), every(null), 'no read shows it');
      return;
    }
    const card = [Date.parse(c.shows_at), Date.parse(c.leaves_at)];
    assert.deepEqual(await reads(id, iso(up - minute)), every(null), 'not before it goes up');
    assert.deepEqual(await reads(id, iso(up + minute)), every(card), 'its time and when it leaves, in all three');
    assert.deepEqual(await reads(id, iso(card[1] - minute)), every(card), 'still there a minute before it leaves');
    assert.deepEqual(await reads(id, iso(card[1] + minute)), every(null), 'gone from all three at the same moment');
  });
}

// Their order stays as it was (the spec leaves the carousel's order out): newest found first, so a story the morning
// found late, posted days before, still leads one found yesterday, and Following's 10 are the same 10.
test('Following and Liked keep newest found first', async () => {
  const late = await story({ category: 'business', created_at: '2026-11-20T13:00:00Z', published_at: '2026-11-20T13:00:00Z',
                             posted_at: '2026-11-17T15:00:00Z' });
  const { rows: [{ id: soon }] } = await db.query(
    `insert into public.board_items (title, blurb, category, source_name, source_url, status, place_entry_id,
                                     created_at, published_at, posted_at)
     values ('Gift cards', 'Buy one, get one.', 'business', 'White Peony', 'https://www.instagram.com/p/y/', 'published',
             'white-peony', '2026-11-19T13:00:00Z', '2026-11-19T13:00:00Z', '2026-11-19T12:00:00Z') returning id`);
  await db.query('insert into public.news_likes (user_id, item_id) values ($1, $2)', [ME, soon]);
  await db.exec(`set role authenticated; set request.jwt.claim.sub = '${ME}'`);
  const at = '2026-11-20T14:00:00Z';
  const following = (await db.query('select id from public.get_following_news($1::timestamptz)', [at])).rows.map((r) => r.id);
  const liked = (await db.query(`select (news->>'id')::uuid as id from public.get_my_likes('2026-11-20', $1::timestamptz)
                                 where news is not null`, [at])).rows.map((r) => r.id);
  await db.exec('reset role; reset request.jwt.claim.sub');
  assert.deepEqual(following, [late, soon], 'Following: found last, first');
  assert.deepEqual(liked, [late, soon], 'Liked: the same');
});

// A Newsroom's News (BP app post-card 02): the Town feed, Following and Liked send "newsroom": true in its poster, so
// the app keeps the News card; a business's sends nothing, which the app reads as false.
test('a Newsroom News carries newsroom: true, a business News carries none', async () => {
  const shop = await story({ category: 'business', created_at: '2026-11-20T13:00:00Z', published_at: '2026-11-20T13:00:00Z' });
  const { rows: [{ id: city }] } = await db.query(
    `insert into public.board_items (title, blurb, category, source_name, source_url, status, place_entry_id,
                                     created_at, published_at, newsroom)
     values ('Road closed', 'Minnesota St. is closed Monday.', 'road', 'City of St. Joseph', 'https://www.facebook.com/p/z/',
             'published', 'white-peony', '2026-11-20T13:00:00Z', '2026-11-20T13:00:00Z', true) returning id`);
  await db.query('insert into public.news_likes (user_id, item_id) values ($1, $2)', [ME, city]);
  await db.exec(`set role authenticated; set request.jwt.claim.sub = '${ME}'`);
  const at = '2026-11-20T14:00:00Z';
  const marks = async (sql) => Object.fromEntries((await db.query(sql, [at])).rows.map((r) => [r.id, r.newsroom ?? null]));
  const reads = {
    feed: await marks(`select id, poster->>'newsroom' as newsroom from public.get_town_feed($1::timestamptz, true) where kind = 'news'`),
    following: await marks(`select id, poster->>'newsroom' as newsroom from public.get_following_news($1::timestamptz)`),
    liked: await marks(`select (news->>'id')::uuid as id, news->'poster'->>'newsroom' as newsroom
                        from public.get_my_likes('2026-11-20', $1::timestamptz) where news is not null`),
  };
  await db.exec('reset role; reset request.jwt.claim.sub');
  for (const [read, got] of Object.entries(reads)) {
    assert.deepEqual(got, { [shop]: null, [city]: 'true' }, `${read}: the City's is a Newsroom, the shop's isn't`);
  }
});

// BP app break-it 52: Liked's News says its comment count, in the Community stories' words (none sent at 0).
test('a liked News carries its comment count', async () => {
  const quiet = await story({ category: 'business', created_at: '2026-11-20T13:00:00Z', published_at: '2026-11-20T13:00:00Z' });
  const { rows: [{ id: busy }] } = await db.query(
    `insert into public.board_items (title, blurb, category, source_name, source_url, status, place_entry_id,
                                     created_at, published_at)
     values ('Road closed', 'Minnesota St. is closed Monday.', 'road', 'City of St. Joseph', 'https://www.facebook.com/p/z/',
             'published', 'white-peony', '2026-11-20T13:00:00Z', '2026-11-20T13:00:00Z') returning id`);
  await db.query('insert into public.news_likes (user_id, item_id) values ($1, $2)', [ME, busy]);
  await db.query(`insert into public.event_comments (news_id, user_id, body, status) values ($1, $2, 'Which block?', 'shown')`,
                 [busy, ME]);
  await db.exec(`set role authenticated; set request.jwt.claim.sub = '${ME}'`);
  const { rows } = await db.query(`select (news->>'id')::uuid as id, news->'poster'->>'comments' as comments
                                   from public.get_my_likes('2026-11-20', '2026-11-20T14:00:00Z'::timestamptz)
                                   where news is not null`);
  await db.exec('reset role; reset request.jwt.claim.sub; delete from public.event_comments');
  assert.deepEqual(Object.fromEntries(rows.map((r) => [r.id, r.comments])), { [busy]: '1', [quiet]: null });
});
