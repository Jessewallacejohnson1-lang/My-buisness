// Fixed stories for how many posts one Town feed reads (supabase/town_feed.sql, BP app feed-learns 18): yours and those
// of the people you follow, at any age of the week, then the newest 200 of everyone else's. Run in PGlite:
// `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';

const db = await realDatabase();
const ME = '00000000-0000-0000-0000-0000000000b2';
const PAL = '00000000-0000-0000-0000-0000000000d4';
const STRANGERS = Array.from({ length: 11 }, (_, i) => `00000000-0000-0000-0000-0000000001${String(i).padStart(2, '0')}`);
await people(db, ME, PAL, ...STRANGERS);
await db.query(`insert into public.town_profiles (user_id, display_name) select u, 'Neighbour ' || i
                from unnest($1::uuid[]) with ordinality t(u, i)`, [[ME, PAL, ...STRANGERS]]);
await db.query(`insert into public.town_follows (follower_id, target_type, target_id) values ($1, 'profile', $2)`, [ME, PAL]);
let n = 0;

/** An approved post of `who`'s, `hours` old. */
async function posted(who, hours) {
  const id = `00000000-0000-0000-0000-${String(++n).padStart(12, '0')}`;
  await db.query(`insert into public.club_events (id, submitted_by, category, kind, title, status, created_at)
                  values ($1, $2, 'other', 'post', 'Post ' || $4, 'approved', $3)`,
                 [id, who, new Date(Date.now() - hours * 3600e3).toISOString(), String(n)]);
  return id;
}

async function feedPosts(who) {
  await db.exec(`reset role; set role ${who ? 'authenticated' : 'anon'};`);
  await db.query(`select set_config('request.jwt.claims', $1, false)`,
                 [who ? JSON.stringify({ sub: who, role: 'authenticated', is_anonymous: false }) : '']);
  const rows = (await db.query(`select id from public.get_town_feed(now(), true) where kind = 'post'`)).rows;
  await db.exec('reset role');
  return new Set(rows.map((r) => r.id));
}

test('a Feed reads your own and followed posts, then the newest 200 of everyone else\'s', async () => {
  await db.exec('reset role; delete from public.club_events');
  const mine = await posted(ME, 150);
  const pal = await posted(PAL, 140);
  // 209 strangers' posts, 19 each (the day's limit is 10 a person, but these spread over the week), half an hour apart.
  const others = [];
  for (let i = 0; i < 209; i++) others.push(await posted(STRANGERS[i % 11], 0.5 * (i + 1)));

  const seen = await feedPosts(ME);
  assert.ok(seen.has(mine), 'your own post, however old in the week');
  assert.ok(seen.has(pal), 'a followed neighbour\'s, however old in the week');
  assert.deepEqual(others.filter((id) => seen.has(id)), others.slice(0, 200), 'the 200 newest strangers\' posts');
  assert.equal(seen.size, 202);

  const out = await feedPosts(null);
  assert.deepEqual([...out].sort(), others.slice(0, 200).sort(),
                   'signed out, the newest 200 of all: the older posts of the week drop out');
});

const inSlice = async (post, reader) => (await db.query(
  `select ('x' || substr(md5($1::text || ':' || $2::text), 1, 8))::bit(32)::bigint / 4294967296.0 < 0.25 as yes`,
  [post, reader])).rows[0].yes;
const order = async (who) => {
  await db.exec(`reset role; set role authenticated`);
  await db.query(`select set_config('request.jwt.claims', $1, false)`,
                 [JSON.stringify({ sub: who, role: 'authenticated', is_anonymous: false })]);
  const rows = (await db.query(`select id from public.get_town_feed(now(), true) where kind = 'post'`)).rows.map((r) => r.id);
  await db.exec('reset role');
  return rows;
};
const view = (who, item, hours = 1) => db.query(
  `insert into public.feed_actions (user_id, item_id, action, at) values ($1, $2, 'view', now() - make_interval(hours => $3))`,
  [who, item, hours]);
// Two strangers' posts: `lifted` in ME's quarter, `plain` not and an hour newer, so it leads without a turn.
async function liftedAndPlain() {
  let lifted, plain;
  for (let i = 0; !lifted || !plain; i++) {
    const id = await posted(STRANGERS[i % 2], i % 2 ? 2 : 3);
    if (i % 2 === 0 && !lifted && await inSlice(id, ME)) lifted = id;
    if (i % 2 === 1 && !plain && !await inSlice(id, ME)) plain = id;
  }
  await db.query(`delete from public.club_events where id <> all($1::uuid[])`, [[lifted, plain]]);
  return [lifted, plain];
}

// Town-feed 101: a post's fair turn, as an Event's (feed-learns 23). Until 5 neighbours have seen it, 1 reader in 4 who
// doesn't follow its poster gives it 2 points, once 10 neighbours read the Feed that week.
test('until 5 neighbours have seen it, 1 reader in 4 gives a stranger\'s post 2 points, once 10 read the Feed that week', async () => {
  await db.exec('reset role; delete from public.club_events; delete from public.feed_actions');
  const [lifted, plain] = await liftedAndPlain();
  assert.deepEqual(await order(ME), [plain, lifted], 'nobody reads the Feed this week: no small group, the newer leads');
  const readers = Array.from({ length: 10 }, (_, i) => `00000000-0000-0000-0000-0000000101${String(i).padStart(2, '0')}`);
  await people(db, ...readers);
  for (const r of readers.slice(0, 9)) await view(r, plain);
  assert.deepEqual(await order(ME), [plain, lifted], '9 readers this week: still none');
  await view(readers[9], plain);
  assert.deepEqual(await order(ME), [lifted, plain], 'the 10th: the post in ME\'s quarter gets its 2 points');
  for (const r of readers.slice(0, 5)) await view(r, lifted);
  assert.deepEqual(await order(ME), [plain, lifted], '5 neighbours have seen it: its turn is over');
});

// Backlog 114: an open poll keeps that turn until 20 neighbours have seen it, so a 3-day poll gets votes past day 1.
// Voted on or ended, it is a plain post again: its turn ends at 5.
test('an open poll you haven\'t voted on keeps its turn until 20 neighbours have seen it', async () => {
  await db.exec('reset role; delete from public.club_events; delete from public.feed_actions');
  const [lifted, plain] = await liftedAndPlain();
  await db.query(`insert into public.polls (post_id, choices, days) values ($1, '{Yes,No}', 3)`, [lifted]);
  const readers = Array.from({ length: 20 }, (_, i) => `00000000-0000-0000-0000-0000001140${String(i).padStart(2, '0')}`);
  await people(db, ...readers);
  for (const r of readers.slice(0, 10)) await view(r, plain);
  for (const r of readers.slice(0, 4)) await view(r, lifted);
  await db.query(`insert into public.poll_votes (post_id, user_id, choice) values ($1, $2, 0)`, [lifted, ME]);
  assert.deepEqual(await order(ME), [lifted, plain], 'ME voted, 4 have seen it: a plain post still in its turn');
  await db.query(`delete from public.poll_votes`);
  for (const r of readers.slice(4, 6)) await view(r, lifted);
  assert.deepEqual(await order(ME), [lifted, plain], '6 neighbours have seen the open poll: it keeps its turn');

  await db.query(`insert into public.poll_votes (post_id, user_id, choice) values ($1, $2, 0)`, [lifted, ME]);
  assert.deepEqual(await order(ME), [plain, lifted], 'ME voted: a plain post, seen by 6, no turn');
  await db.query(`delete from public.poll_votes`);

  // A day older, both: a 1-day poll has ended; the order without a turn is the same.
  await db.query(`update public.polls set days = 1`);
  await db.exec(`update public.club_events set created_at = created_at - interval '24 hours'`);
  assert.deepEqual(await order(ME), [plain, lifted], 'the poll has ended: a plain post, no turn');
  await db.exec(`update public.club_events set created_at = created_at + interval '24 hours'; update public.polls set days = 3`);
  assert.deepEqual(await order(ME), [lifted, plain], 'open again, not voted: its turn back');

  for (const r of readers.slice(6)) await view(r, lifted);
  assert.deepEqual(await order(ME), [plain, lifted], '20 neighbours have seen it: its turn is over');
});
