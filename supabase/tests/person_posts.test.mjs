// Fixed stories for a person's own posts on their Profile (supabase/migrations/*_person_posts.sql, BP app backlog 71):
// every post they made as themselves, newest first, with the Town feed's rules on who sees what. Run in PGlite:
// `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';

const db = await realDatabase();
const ME = '00000000-0000-0000-0000-0000000000b2';
const PAL = '00000000-0000-0000-0000-0000000000d4';
const YOU = '00000000-0000-0000-0000-0000000000c3';
await people(db, ME, PAL, YOU);
await db.query(`insert into public.town_profiles (user_id, display_name) values
  ($1, 'Marlene Ostendorf'), ($2, 'Sam Rivera'), ($3, 'Ana Nguyen')`, [ME, PAL, YOU]);
await db.exec(`insert into private.friendships (a, b, requested_by) values ('${[ME, PAL].sort().join("', '")}', '${ME}')`);
let n = 0;

async function as(role, sub) {
  await db.exec(`reset role; set role ${role};`);
  await db.query(`select set_config('request.jwt.claims', $1, false)`, [sub ? JSON.stringify({ sub, role, is_anonymous: false }) : '']);
}

/** An approved post of `who`'s, `hours` old, unless `extra` says otherwise. */
async function posted(who, words, hours, extra = {}) {
  await db.exec('reset role');
  const id = `00000000-0000-0000-0000-${String(++n).padStart(12, '0')}`;
  const row = { id, submitted_by: who, category: 'other', kind: 'post', title: words, status: 'approved',
                created_at: new Date(Date.now() - hours * 3600e3).toISOString(), ...extra };
  const cols = Object.keys(row);
  await db.query(`insert into public.club_events (${cols.join(', ')}) values (${cols.map((_, i) => `$${i + 1}`).join(', ')})`,
                 Object.values(row));
  return id;
}
const page = async (person, who = YOU, role = 'authenticated') => {
  await as(role, who);
  const rows = (await db.query(`select id, kind, poster->>'name' as name, leaves_at > created_at as leaves
                                from public.get_person_posts($1)`, [person])).rows;
  await db.exec('reset role');
  return rows;
};
const ids = async (person, who, role) => (await page(person, who, role)).map((r) => r.id);

test('the poster sees all their posts, newest first, at any age, as the Town feed sends a post', async () => {
  await db.exec('reset role; delete from public.club_events');
  const old = await posted(ME, 'Art walk last month', 24 * 30);
  const friends = await posted(ME, 'Just friends', 2, { friends_only: true });
  const now = await posted(ME, 'Downtown was packed tonight', 1);
  await posted(PAL, 'Someone else\'s post', 1);
  assert.deepEqual(await ids(ME, ME), [now, friends, old]);
  const [row] = await page(ME, ME);
  assert.deepEqual([row.kind, row.name, row.leaves], ['post', 'Marlene Ostendorf', true]);
});

test('a friend sees the Friends-only post, a stranger and the signed-out don\'t', async () => {
  await db.exec('reset role; delete from public.club_events');
  const open = await posted(ME, 'Sledding on the big hill', 3);
  const friends = await posted(ME, 'Just friends', 2, { friends_only: true });
  assert.deepEqual(await ids(ME, PAL), [friends, open], 'a friend');
  assert.deepEqual(await ids(ME, YOU), [open], 'a stranger');
  assert.deepEqual(await ids(ME, null, 'anon'), [open], 'signed out');
});

test('never a held, refused or Event row, nor a post made as a Place or a page', async () => {
  await db.exec('reset role; delete from public.club_events');
  const shown = await posted(ME, 'Mine', 1);
  await posted(ME, 'Waiting for the check', 1, { status: 'pending' });
  await posted(ME, 'Refused', 1, { status: 'rejected' });
  await posted(ME, 'An Event, not a post', 1, { kind: 'event', event_date: '2026-12-05', start_time: '19:00', location: 'Millstream Park' });
  await posted(ME, 'Posted as my Place', 1, { as_place: 'sample-place' });
  await posted(ME, 'Not yet', -1);
  assert.deepEqual(await ids(ME, ME), [shown]);
});

test('Not interested, a mute and a block keep them off, as in the Town feed', async () => {
  await db.exec('reset role; delete from public.club_events');
  const a = await posted(ME, 'One', 1);
  const b = await posted(ME, 'Two', 2);
  await db.query(`insert into public.feed_actions (user_id, item_id, action) values ($1, $2, 'not_interested')`, [YOU, a]);
  assert.deepEqual(await ids(ME, YOU), [b], 'Not interested');
  await db.exec('delete from public.feed_actions');

  await db.query(`insert into public.feed_mutes (user_id, host, name) values ($1, $2, 'Marlene Ostendorf')`, [YOU, ME]);
  assert.deepEqual(await ids(ME, YOU), [], 'muted');
  await db.exec('delete from public.feed_mutes');

  await db.exec(`insert into private.blocks (blocker_id, blocked_id) values ('${ME}', '${YOU}')`);
  assert.deepEqual(await ids(ME, YOU), [], 'blocked by the poster');
  await db.exec('delete from private.blocks');
  assert.deepEqual(await ids(ME, YOU), [a, b]);
});

test('a post carries its comment count, as the Town feed\'s', async () => {
  await db.exec('reset role; delete from public.event_comments; delete from public.club_events');
  const p = await posted(ME, 'Who has a sled?', 1);
  await db.query(`insert into public.event_comments (event_id, user_id, body, status) values ($1, $2, 'Me!', 'shown')`, [p, PAL]);
  await as('authenticated', YOU);
  const [row] = (await db.query(`select poster->>'comments' as comments from public.get_person_posts($1)`, [ME])).rows;
  await db.exec('reset role');
  assert.equal(row.comments, '1');
});
