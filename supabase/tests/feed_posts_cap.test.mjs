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
