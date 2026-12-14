// The Event calendar's order asks the database for less (BP app launch-ready 36): event_care works out the reader's
// follows once, and my_learned stops early for a reader with no taps. Neither may move a number: each reader's points
// and fits are the same as the functions they replaced (made again here from their migrations, as `*_was`).
// Run: `npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { realDatabase, people, migrations } from './fixture.mjs';

const db = await realDatabase();
const YOU = '00000000-0000-0000-0000-00000000036a';
const PAL = '00000000-0000-0000-0000-00000000036b';
const NEW = '00000000-0000-0000-0000-00000000036c';
const NOW = `('2026-12-05 09:00'::timestamp at time zone 'America/Chicago')`;

// The replaced functions, renamed, from the migrations that made them.
const read = (file, from, to) => {
  const s = readFileSync(join(migrations, file), 'utf8');
  const start = s.indexOf(from);
  return s.slice(start, s.indexOf(to, start));
};
await db.exec(read('20261130175128_feed_graph.sql', 'create or replace function private.my_learned', '\nrevoke')
  .replace('private.my_learned(', 'private.my_learned_was('));
await db.exec(read('20261206025514_calendar_for_you.sql', 'create function private.event_care', 'revoke all')
  .replace('private.event_care(', 'private.event_care_was(').replace('private.my_learned(', 'private.my_learned_was('));
await db.exec(`grant execute on function private.my_learned_was(timestamptz, uuid[]) to anon, authenticated;
               grant execute on function private.event_care_was(uuid[], timestamptz) to anon, authenticated`);

async function add(title, date, extra = {}) {
  const e = { source_name: title, interests: ['games'], importance: 3, location: 'Town hall', lat: 45.5645,
              lng: -94.3185, description: 'A neighbourly evening, open to everyone in town.', ...extra };
  const { rows: [{ id }] } = await db.query(
    `insert into public.club_events (kind, title, event_date, start_time, status, interests_tagged_at, created_at,
                                     source_name, interests, importance, location, lat, lng, description, club_id,
                                     team_ids, place_entry_id, ages, sport)
     values ('event', $1, $2, '7 PM', 'approved', now(), '2026-11-01 12:00-05', $3, $4, $5, $6, $7, $8, $9, $10, $11,
             $12, $13, $14) returning id`,
    [title, date, e.source_name, e.interests, e.importance, e.location, e.lat, e.lng, e.description, e.club_id ?? null,
     e.team_ids ?? null, e.place_entry_id ?? null, e.ages ?? null, e.sport ?? null]);
  return id;
}

async function both(who) {
  await db.exec('reset role');
  if (who) await db.exec(`set role authenticated; set request.jwt.claim.sub = '${who}';
                          set request.jwt.claims = '${JSON.stringify({ sub: who })}'`);
  else await db.exec('set role anon');
  const ask = (fn) => db.query(
    `select e.title, c.points, c.fits from ${fn}(array(select id from public.club_events), ${NOW}) c
     join public.club_events e on e.id = c.event_id order by e.title`);
  const [now, was] = [(await ask('private.event_care')).rows, (await ask('private.event_care_was')).rows];
  await db.exec('reset role; reset request.jwt.claim.sub; reset request.jwt.claims');
  return { now, was };
}

test("each reader's points and fits are the same as before", async () => {
  await db.exec('reset role');
  await people(db, YOU, PAL, NEW);
  await db.query(`insert into public.town_profiles (user_id, interests, birthday) values ($1, $2, '1992-06-10')`,
                 [YOU, ['live_music', 'families_kids', 'watch_sports']]);
  await db.query(`insert into public.town_profiles (user_id, display_name, plans_to_friends) values ($1, 'Pal', true)`, [PAL]);
  await db.query(`insert into public.town_profiles (user_id) values ($1)`, [NEW]);

  // A Group YOU is in, with an Event of its own; a Place and a school YOU follows; a friend Going; past taps.
  const { rows: [{ id: club }] } = await db.query(
    `insert into public.clubs (name, status) values ('Knitters', 'approved') returning id`);
  await db.query('insert into public.club_members (club_id, user_id) values ($1, $2)', [club, YOU]);
  await add('Knit night', '2026-12-06', { club_id: club });
  await db.query(`insert into public.places (lat, lon, family, name, entry_id) values (45.565, -94.32, 'business',
                  'Cafe 36', 'lr36-cafe')`);
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id)
                  select $1, 'place', id from public.places where entry_id = 'lr36-cafe'`, [YOU]);
  await add('Open mic', '2026-12-07', { place_entry_id: 'lr36-cafe', location: null });
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id)
                  select $1, 'team', uuid from public.teams where id = 'saint-johns'`, [YOU]);
  await add('Johnnies hockey', '2026-12-08', { interests: ['watch_sports'], team_ids: ['saint-johns', 'saint-benedict'], sport: 'Hockey' });
  const concert = await add('Winter concert', '2026-12-07', { interests: ['live_music'], importance: 4 });
  await db.query(`insert into private.friendships (a, b, requested_by) values ($1, $2, $1)`, [YOU, PAL].sort());
  await db.query(`insert into public.event_rsvps (event_id, user_id) values ($1, $2)`, [concert, PAL]);
  await db.query(`update public.club_events set end_at = now() + interval '1 day' where id = $1`, [concert]);
  await add('Story time', '2026-12-06', { interests: ['families_kids'], ages: 'Kids', importance: 2 });
  await add('Far fair', '2026-12-08', { lat: 45.21, lng: -94.02, importance: 4 });
  await add('Says little', '2026-12-08', { description: 'Hi', location: null });
  await add('Poetry night', '2026-12-09');
  await db.query(`insert into private.card_tags (event_id, words) select id, '{poetry}' from public.club_events
                  where title = 'Poetry night'`);
  for (let i = 0; i < 4; i++) {
    const past = await add(`Poetry ${i}`, '2026-11-20', { source_name: `Past host ${i}` });
    await db.query(`insert into private.card_tags (event_id, words) values ($1, '{poetry}')`, [past]);
    await db.query(`insert into public.feed_actions (user_id, item_id, action, at)
                    values ($1, $2, 'open', ${NOW} - interval '5 days')`, [YOU, past]);
  }
  await db.exec('refresh materialized view private.town_key_rates');

  for (const [who, label] of [[YOU, 'a follower with taps'], [NEW, 'a new account'], [PAL, 'a friend'], [null, 'signed out']]) {
    const { now, was } = await both(who);
    assert.ok(now.length >= 12, `${label}: ${now.length} rows`);
    assert.deepEqual(now, was, label);
  }
  // The story reaches the parts it guards: YOU's Group, follows, friend and taps each lift an Event.
  const { now } = await both(YOU);
  const pts = Object.fromEntries(now.map((r) => [r.title, r]));
  for (const t of ['Knit night', 'Open mic', 'Johnnies hockey', 'Winter concert', 'Poetry night'])
    assert.ok(pts[t].fits, `${t} fits YOU`);
});
