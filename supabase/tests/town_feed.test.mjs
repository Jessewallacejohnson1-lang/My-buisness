// Fixed stories for the Town feed function (supabase/migrations/*_town_feed*.sql), run in
// PGlite: Postgres compiled to WASM, so no Docker. Run: `npm install && npm test` in this
// folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import { realDatabase, migrations, people, adminClaims } from './fixture.mjs';
import { townDay } from './town_day.mjs';
import { CARD_KEYS } from './event_card.mjs';
import { inYardsticks } from './yardstick.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const db = await realDatabase();
const ADMIN = await adminClaims(db);
// The feed and the Event of the day as they read before codebase-health-2 03, for the stories about what an
// Event row says: each read's own answer, its Event card unpacked into the columns the card replaced (news' and
// posts' own as they come, with the old zeros). It reads the answer only; what each read sends beside the card is
// the card stories' (at the end).
const CARD_COLUMNS = `title text, event_date date, start_time text, location text, image_url text, category text,
  club_name text, source_name text, end_at timestamptz, all_day boolean, created_at timestamptz, going_count int,
  going boolean, cancelled boolean, friends_going jsonb, place_picture jsonb, description text, game jsonb, what text,
  source_url text, host_picture jsonb`;
const OLD_COLUMNS = `id uuid, title text, event_date date, start_time text, location text, image_url text, category text,
  club_name text, source_name text, end_at timestamptz, all_day boolean, created_at timestamptz, going_count int,
  rsvpd boolean, recurrence text, leaves_at timestamptz, reason text, reason_name text, score jsonb, heart_count int,
  hearted boolean, cancelled boolean, friends_going jsonb, place_picture jsonb, description text,
  club_id uuid, in_club boolean, game jsonb, what text`;
// An Event's from its card, else (news and posts) the row's own.
const either = (col) => (eotd) => (eotd ? `c.${col}` : `coalesce(c.${col}, f.${col})`);
const oldRow = (eotd) => `f.id, ${either('title')(eotd)}, c.event_date, c.start_time, ${either('location')(eotd)},
  ${either('image_url')(eotd)}, c.category, c.club_name, ${either('source_name')(eotd)}, c.end_at,
  coalesce(c.all_day, false), ${either('created_at')(eotd)}, coalesce(c.going_count, 0), coalesce(c.going, false),
  f.recurrence, f.leaves_at, f.reason, f.reason_name, f.score, f.heart_count, f.hearted,
  coalesce(c.cancelled, false), coalesce(c.friends_going, '[]'), ${either('place_picture')(eotd)},
  ${either('description')(eotd)}, f.club_id, f.in_club, c.game, c.what`;
await db.exec(`
  create function public.flat_town_feed(p_now timestamptz default now(), p_news boolean default false,
                                        p_later boolean default false)
  returns table (${OLD_COLUMNS}, kind text, source_url text, host_picture jsonb, poster jsonb)
  language sql stable as $$
    select ${oldRow(false)}, f.kind, coalesce(c.source_url, f.source_url), c.host_picture, f.poster
    from public.get_town_feed(p_now, p_news, p_later) with ordinality f
    left join lateral jsonb_to_record(f.card) as c(${CARD_COLUMNS}) on true
    order by f.ordinality
  $$;
  create function public.flat_event_of_the_day(p_now timestamptz default now())
  returns table (${OLD_COLUMNS})
  language sql stable as $$
    select ${oldRow(true)}
    from public.get_event_of_the_day(p_now) with ordinality f
    left join lateral jsonb_to_record(f.card) as c(${CARD_COLUMNS}) on true
    order by f.ordinality
  $$;`);
const CITY = 'City of St. Joseph';
const ME = '00000000-0000-0000-0000-00000000000a';

async function reset() {
  await db.exec(`reset role; delete from public.feed_actions;
                 refresh materialized view private.feed_item_stats;
                 delete from public.event_rsvps; delete from public.club_events;
                 delete from public.event_likes;
                 delete from public.town_profiles; delete from private.friendships;
                 delete from private.blocks; delete from public.club_members;
                 delete from public.clubs; delete from public.sources;
                 delete from public.board_items; delete from public.feed_mutes; delete from public.town_follows;
                 -- The stories name their own teams; the activities stay, matched by their ids.
                 set session_replication_role = replica; delete from public.teams; reset session_replication_role;
                 refresh materialized view private.town_key_rates;
                 reset request.jwt.claim.sub; reset request.jwt.claims;`);
}

// Created well before the stories' dates, so nothing is new unless a story says so.
async function add(title, date, more = {}) {
  // An About and a place, so no story's Event counts × 0.5 for a missing one (town-feed 78) unless it says so.
  const row = { source_name: CITY, start_time: null, end_at: null, all_day: false,
                shows_from: null, status: 'approved', submitted_by: null, category: null,
                created_at: '2026-09-01 12:00-05', location: 'Town hall',
                description: 'A neighbourly afternoon, open to everyone in town.', ...more };
  if (row.submitted_by) await people(db, row.submitted_by);
  const { rows } = await db.query(
    `insert into public.club_events (title, event_date, source_name, start_time, end_at,
       all_day, shows_from, status, submitted_by, category, created_at, location, description)
     values ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13) returning id`,
    [title, date, row.source_name, row.start_time, row.end_at, row.all_day,
     row.shows_from, row.status, row.submitted_by, row.category, row.created_at, row.location, row.description]);
  return rows[0].id;
}

async function signIn(id, interests = []) {
  await db.exec('reset role');
  await db.query(`insert into auth.users (id) values ($1) on conflict do nothing`, [id]);
  await db.query(`insert into public.town_profiles (user_id, interests) values ($1, $2)
                  on conflict (user_id) do update set interests = excluded.interests`, [id, interests]);
  await db.exec(`set role authenticated; set request.jwt.claim.sub = '${id}'`);
}

// Rows at a Town time ("2026-10-08 12:00"), Central time either side of DST.
async function feed(at) {
  const { rows } = await db.query(
    `select title, event_date::text as day, recurrence, rsvpd, leaves_at, reason, reason_name, score,
            cancelled, going_count, friends_going
     from public.flat_town_feed(($1::timestamp at time zone 'America/Chicago'))`, [at]);
  return rows;
}
const titles = async (at) => (await feed(at)).map((r) => r.title);
const label = async (...dates) =>
  (await db.query(`select public.town_feed_series_label($1::date[]) as l`, [dates])).rows[0].l;

test('an event with no end leaves two hours after it starts', async () => {
  await reset();
  await add('Bake sale', '2026-10-08', { start_time: '11 AM' });
  assert.deepEqual(await titles('2026-10-08 12:59'), ['Bake sale']);
  assert.deepEqual(await titles('2026-10-08 13:01'), []);
});

test('an event with no start or end leaves at midnight Town time', async () => {
  await reset();
  await add('Garage sale', '2026-10-08');
  await add('Fun run', '2026-10-08', { all_day: true, start_time: '9 AM' });
  assert.deepEqual(await titles('2026-10-08 23:59'), ['Fun run', 'Garage sale']);
  assert.deepEqual(await titles('2026-10-09 00:01'), []);
});

test('an event stays until its end, days after it started', async () => {
  await reset();
  await add('Art fair', '2026-10-06', { start_time: '10 AM', end_at: '2026-10-09 18:00-05' });
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Art fair']);
  assert.deepEqual(await titles('2026-10-09 18:01'), []);
});

test('an exhibit that opened months ago is still there until it closes', async () => {
  await reset();
  await add('Summer exhibit', '2026-06-01', { start_time: '10 AM', end_at: '2026-10-31 17:00-05' });
  await add('Long over', '2026-06-01', { start_time: '10 AM' });
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Summer exhibit']);
});

test('an event shows from its show-from day, or 14 days ahead', async () => {
  await reset();
  await add('Two weeks out', '2026-10-22', { start_time: '6 PM' });
  await add('Fifteen days out', '2026-10-23', { start_time: '6 PM' });
  await add('Big festival', '2026-11-20', { start_time: '6 PM', shows_from: '2026-10-01' });
  await add('Later festival', '2026-11-21', { start_time: '6 PM', shows_from: '2026-10-09' });
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Two weeks out', 'Big festival']);
});

test('only approved events a person posted or a source announced', async () => {
  await reset();
  await add('Pending', '2026-10-10', { status: 'pending' });
  await add('Seed row', '2026-10-10', { source_name: null });
  await add('Posted', '2026-10-10', { source_name: null, submitted_by: ME });
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Posted']);
});

test('soonest first, start times read in the Town, the ones you go to lower', async () => {
  await reset();
  const early = await add('Early', '2026-10-09', { start_time: '7:00 AM' });
  await add('Noon', '2026-10-09', { start_time: 'noon' });
  await add('Evening', '2026-10-09', { start_time: '19:30' });
  await add('Late', '2026-10-09', { start_time: '9pm' });
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Early', 'Noon', 'Evening', 'Late']);

  await db.query(`insert into public.event_rsvps (event_id, user_id) values ($1, $2)`, [early, ME]);
  await db.exec(`set request.jwt.claim.sub = '${ME}'`);
  const rows = await feed('2026-10-08 12:00');
  assert.deepEqual(rows.map((r) => r.title), ['Noon', 'Evening', 'Late', 'Early']);
  assert.equal(rows.at(-1).rsvpd, true);
});

test('a start after the clocks go back is still read in Central time', async () => {
  await reset();
  await add('Council', '2026-11-02', { start_time: '6 PM' });
  const [row] = await feed('2026-11-01 12:00');
  assert.equal(row.leaves_at.toISOString(), '2026-11-03T02:00:00.000Z');
});

test('a series shows once, at its next date, with how it repeats', async () => {
  await reset();
  await add('City Council Meeting', '2026-10-05', { start_time: '6 PM' });
  for (const d of ['2026-10-19', '2026-11-02', '2026-11-16', '2026-12-07', '2026-12-21'])
    await add('City Council Meeting', d, { start_time: '6 PM' });
  for (const d of ['2026-10-13', '2026-10-20', '2026-10-27'])
    await add('Trivia', d, { start_time: '7 PM', source_name: 'Bad Habit' });
  await add('Trivia', '2026-10-13', { start_time: '8 PM', source_name: 'Krewe' });
  const rows = await feed('2026-10-08 12:00');
  assert.deepEqual(rows.map((r) => [r.title, r.day, r.recurrence]), [
    ['Trivia', '2026-10-13', 'Every Tuesday'],
    ['Trivia', '2026-10-13', null],
    ['City Council Meeting', '2026-10-19', 'Every 1st & 3rd Monday'],
  ]);
});

test('how a series repeats, in words', async () => {
  assert.equal(await label('2026-10-10', '2026-10-24', '2026-11-07'), 'Every other Saturday');
  // A weekend festival on three days in a row is not "every day".
  assert.equal(await label('2026-10-09', '2026-10-10', '2026-10-11'), null);
  assert.equal(await label('2026-10-20', '2026-11-17', '2026-12-15'), 'Every 3rd Tuesday');
  assert.equal(await label('2026-10-12', '2026-11-09', '2026-12-14'), 'Every 2nd Monday');
  assert.equal(await label('2026-10-19', '2026-11-02', '2026-11-16', '2026-12-07'),
               'Every 1st & 3rd Monday');
  // A month missing its meeting, an irregular pair, one date: no pattern.
  assert.equal(await label('2026-10-19', '2026-11-02', '2026-11-16', '2026-12-21'), null);
  assert.equal(await label('2026-11-09', '2026-12-07'), null);
  assert.equal(await label('2026-10-20', '2026-12-15'), null);
  assert.equal(await label('2026-10-20'), null);
  // Two dates a week apart could be a two-day class: no label under three dates.
  assert.equal(await label('2026-10-13', '2026-10-20'), null);
});

test('start times written the ways the app reads them', async () => {
  await reset();
  const times = ['6PM', '7:00PM', '8 p.m.', '19:30:00', 'midnight', 'after dark'];
  for (const [i, t] of times.entries()) await add(`T${i}`, '2026-10-09', { start_time: t });
  const leaves = Object.fromEntries((await feed('2026-10-08 12:00'))
    .map((r) => [r.title, r.leaves_at.toISOString()]));
  assert.deepEqual(leaves, {
    T0: '2026-10-10T01:00:00.000Z', T1: '2026-10-10T02:00:00.000Z',
    T2: '2026-10-10T03:00:00.000Z', T3: '2026-10-10T02:30:00.000Z',
    T4: '2026-10-09T07:00:00.000Z', T5: '2026-10-10T05:00:00.000Z',
  });
});

test('signed out, the feed reads as the public role with the same counts', async () => {
  await reset();
  const id = await add('Bake sale', '2026-10-09', { start_time: '11 AM' });
  await add('Hidden draft', '2026-10-09', { status: 'pending', submitted_by: ME });
  await db.query(`insert into public.event_rsvps (event_id, user_id) values ($1, $2)`, [id, ME]);
  const counts = async () => (await db.query(
    `select title, going_count, rsvpd from public.flat_town_feed(
       ('2026-10-08 12:00'::timestamp at time zone 'America/Chicago'))`)).rows;
  await db.exec(`set role anon`);
  assert.deepEqual(await counts(), [{ title: 'Bake sale', going_count: 1, rsvpd: false }]);
  await db.exec(`reset role; set role authenticated; set request.jwt.claim.sub = '${ME}'`);
  // Your own draft is readable to you, but only approved events are in the feed.
  assert.deepEqual(await counts(), [{ title: 'Bake sale', going_count: 1, rsvpd: true }]);
});

test("every account's hearts are counted, and yours says you hearted it", async () => {
  await reset();
  const fair = await add('Fall fair', '2026-10-09', { start_time: '11 AM' });
  const quiz = await add('Quiz night', '2026-10-09', { start_time: '7 PM' });
  const OTHER = '00000000-0000-0000-0000-0000000000c3';
  await people(db, OTHER);
  await db.query(`insert into public.event_likes (event_id, user_id) values ($1, $2), ($1, $3), ($4, $3)`,
                 [fair, ME, OTHER, quiz]);
  const hearts = async () => (await db.query(
    `select title, heart_count, hearted from public.flat_town_feed(
       ('2026-10-08 12:00'::timestamp at time zone 'America/Chicago')) order by title`)).rows;
  await db.exec(`reset role; set role authenticated; set request.jwt.claim.sub = '${ME}'`);
  assert.deepEqual(await hearts(), [{ title: 'Fall fair', heart_count: 2, hearted: true },
                                    { title: 'Quiz night', heart_count: 1, hearted: false }]);
  // Signed out, the public key gets the same counts, and hearted nothing.
  await db.exec(`reset role; reset request.jwt.claim.sub; set role anon`);
  assert.deepEqual(await hearts(), [{ title: 'Fall fair', heart_count: 2, hearted: false },
                                    { title: 'Quiz night', heart_count: 1, hearted: false }]);
});

test('a heart moves nothing: the order is the recipe\'s', async () => {
  await reset();
  await add('Bake sale', '2026-10-09', { start_time: '11 AM' });
  const later = await add('Book swap', '2026-10-10', { start_time: '11 AM' });
  await db.query(`insert into public.event_likes (event_id, user_id) values ($1, $2)`, [later, ME]);
  await signIn(ME);
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Bake sale', 'Book swap']);
});

test('a called-off event leaves the feed, even one Hearted, yours included (inside-cards 16)', async () => {
  await reset();
  await add('Bake sale', '2026-10-09', { start_time: '11 AM' });
  // Today, a picked interest and new: it would lead the feed if it were on.
  const off = await add('Sartell Volleyball vs ROCORI', '2026-10-08',
                        { start_time: '7 PM', source_name: 'ROCORI High School', category: 'watch_sports',
                          created_at: '2026-10-07 12:00-05' });
  await db.query(`update public.club_events set cancelled_at = now() where id = $1`, [off]);
  await signIn(ME, ['watch_sports']);
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Bake sale']);
  await db.exec('reset role');
  await people(db, '00000000-0000-0000-0000-0000000000c4');
  await db.query(`insert into public.event_likes (event_id, user_id) values ($1, $2), ($1, $3)`,
                 [off, '00000000-0000-0000-0000-0000000000c4', ME]);
  await signIn(ME, ['watch_sports']);
  // Hearted by a neighbour and by you, it's still gone: the bell tells you (moved_notices).
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Bake sale']);
  // Back on its schedule, it is an event like any other again.
  await db.exec('reset role');
  await db.query(`update public.club_events set cancelled_at = null where id = $1`, [off]);
  await signIn(ME, ['watch_sports']);
  const [first] = await feed('2026-10-08 12:00');
  assert.deepEqual([first.title, first.cancelled], ['Sartell Volleyball vs ROCORI', false]);
});

test("a Hearted called-off date leaves, and its series' next live one shows", async () => {
  await reset();
  const off = await add('Trivia night', '2026-10-08', { start_time: '7 PM' });
  await add('Trivia night', '2026-10-15', { start_time: '7 PM' });
  await db.query(`update public.club_events set cancelled_at = now() where id = $1`, [off]);
  await people(db, '00000000-0000-0000-0000-0000000000c4');
  await db.query(`insert into public.event_likes (event_id, user_id) values ($1, $2)`,
                 [off, '00000000-0000-0000-0000-0000000000c4']);
  await signIn(ME);
  assert.deepEqual((await feed('2026-10-08 12:00')).map((r) => [r.day, r.cancelled]), [['2026-10-15', false]]);
});

// ---- The recipe (ticket 18): each neighbour's own order, by the playground's weights ----

const YOU = '00000000-0000-0000-0000-00000000000b';

test('a picked interest lifts an event, and only a picked one', async () => {
  await reset();
  await add('Choir concert', '2026-10-12', { start_time: '3 PM', category: 'live_music' });
  await add('Bake sale', '2026-10-09', { start_time: '11 AM', category: 'dining', source_name: 'Parish' });
  // Signed out, or with other picks, sooner wins.
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Bake sale', 'Choir concert']);
  await signIn(YOU, ['lakes_biking']);
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Bake sale', 'Choir concert']);
  await signIn(YOU, ['live_music']);
  const rows = await feed('2026-10-08 12:00');
  assert.deepEqual(rows.map((r) => [r.title, r.reason, r.reason_name]), [
    ['Choir concert', 'interest', 'live_music'],
    ['Bake sale', 'tomorrow', null],
  ]);
});

test('points halve for every 7 days an event is away', async () => {
  await reset();
  await add('Today', '2026-10-08', { start_time: '12 PM' });
  await add('A week out', '2026-10-15', { start_time: '12 PM', source_name: 'A' });
  await add('Two weeks out', '2026-10-22', { start_time: '12 PM', source_name: 'B' });
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  const soon = Object.fromEntries((await feed('2026-10-08 12:00')).map((r) => [r.title, r.score.soon]));
  assert.deepEqual(soon, { 'Today': 1, 'A week out': 0.5, 'Two weeks out': 0.25 });
});

test('what you are Going to sits lower, but stays; what you Hearted keeps its place (inside-cards 16)', async () => {
  await reset();
  const going = await add('Going', '2026-10-09', { start_time: '9 AM', source_name: 'A' });
  const hearted = await add('Hearted', '2026-10-09', { start_time: '10 AM', source_name: 'B' });
  await add('Neither', '2026-10-09', { start_time: '6 PM', source_name: 'C' });
  await db.query(`insert into public.event_rsvps (event_id, user_id) values ($1, $2)`, [going, YOU]);
  await db.query(`insert into public.event_likes (event_id, user_id) values ($1, $2)`, [hearted, YOU]);
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Going', 'Hearted', 'Neither']);
  await signIn(YOU);
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Hearted', 'Neither', 'Going']);
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  const acted = Object.fromEntries((await feed('2026-10-08 12:00')).map((r) => [r.title, [r.score.acted, r.score.pool]]));
  assert.deepEqual(acted, { Going: [0.4, null], Hearted: [1, 'discovery'], Neither: [1, 'discovery'] });
});

test('your Heart stops New, as Going does (inside-cards 16)', async () => {
  await reset();
  const fresh = { created_at: '2026-10-08 08:00-05' };
  const hearted = await add('Hearted', '2026-10-09', { start_time: '9 AM', source_name: 'A', ...fresh });
  await add('Fresh', '2026-10-09', { start_time: '10 AM', source_name: 'B', ...fresh });
  await db.query(`insert into public.event_likes (event_id, user_id) values ($1, $2)`, [hearted, YOU]);
  await signIn(YOU);
  const reasons = Object.fromEntries((await feed('2026-10-08 12:00')).map((r) => [r.title, r.reason]));
  assert.deepEqual(reasons, { Hearted: 'tomorrow', Fresh: 'new' });
});

test("nobody reads who is Going or hearted: only their own rows, and the counts stay", async () => {
  await reset();
  const fair = await add('Fall fair', '2026-10-09', { start_time: '11 AM' });
  const OTHER = '00000000-0000-0000-0000-0000000000c3';
  for (const t of ['event_rsvps', 'event_likes']) {
    await db.query(`insert into public.${t} (event_id, user_id) values ($1, $2), ($1, $3)`, [fair, YOU, OTHER]);
  }
  const who = async () => {
    const out = {};
    for (const t of ['event_rsvps', 'event_likes']) {
      out[t] = (await db.query(`select user_id from public.${t}`)).rows.map((r) => r.user_id);
    }
    return out;
  };
  const counts = async () => (await db.query(
    `select going_count, heart_count from public.flat_town_feed(
       ('2026-10-08 12:00'::timestamp at time zone 'America/Chicago'))`)).rows;
  await signIn(OTHER);
  assert.deepEqual(await who(), { event_rsvps: [OTHER], event_likes: [OTHER] });
  assert.deepEqual(await counts(), [{ going_count: 2, heart_count: 2 }]);
  await db.exec(`reset role; reset request.jwt.claim.sub; set role anon`);
  assert.deepEqual(await who(), { event_rsvps: [], event_likes: [] });
  assert.deepEqual(await counts(), [{ going_count: 2, heart_count: 2 }]);
  // The helpers sit in the private schema, which the API doesn't expose.
  await db.exec('reset role');
  const { rows } = await db.query(`select n.nspname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
                                   where p.proname in ('going_count', 'heart_count') order by 1`);
  assert.deepEqual(rows.map((r) => r.nspname), ['private', 'private']);
});

test("every interest the tagger gave an Event matches, and a second adds nothing; an untagged one matches by its category", async () => {
  await reset();
  const trivia = await add('Trivia at the taproom', '2026-10-09', { start_time: '7 PM' });
  await add('Pancake breakfast', '2026-10-09', { start_time: '8 AM', category: 'dining', source_name: 'Fire hall' });
  const council = await add('Council meeting', '2026-10-09', { start_time: '6 PM', source_name: 'Council' });
  await db.query(`update public.club_events set interests = '{bars,live_music,dining}', category = 'live_music',
                  interests_tagged_at = now() where id = $1`, [trivia]);
  // The writer guessed dining; the tagger said nothing fits, and the tagger wins.
  await db.query(`update public.club_events set category = 'dining', interests_tagged_at = now() where id = $1`, [council]);
  await signIn(YOU, ['bars', 'dining', 'live_music']);
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  const rows = await feed('2026-10-08 12:00');
  assert.deepEqual(rows.map((r) => [r.title, r.reason, r.reason_name, r.score.interest]),
                   [['Pancake breakfast', 'interest', 'dining', 3], ['Trivia at the taproom', 'interest', 'bars', 3],
                    ['Council meeting', 'tomorrow', null, 0]]);
});

test("importance is everyone's starting point: 0.75 a step above 1, a 5 worth 3, one not rated yet a 3 (feed-learns 04)", async () => {
  await reset();
  const at = { Parade: 5, 'Craft market': 4, Trivia: 3, Bingo: 2, 'Council meeting': 1, 'Book sale': null };
  const ids = {};
  for (const [n, title] of Object.keys(at).entries())
    ids[title] = await add(title, '2026-10-09', { start_time: `${9 + n}:00`, source_name: `Host ${n}` });
  for (const [title, level] of Object.entries(at))
    await db.query(`update public.club_events set importance = $2 where id = $1`, [ids[title], level]);
  await signIn(YOU);
  await tap('event_likes', ids['Council meeting'], YOU, '2026-10-07 12:00');  // routine business you Hearted
  await signIn(YOU);
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  const rows = await feed('2026-10-08 12:00');
  assert.deepEqual(Object.fromEntries(rows.map((r) => [r.title, r.score.importance])),
                   { Parade: 3, 'Craft market': 2.25, Trivia: 1.5, Bingo: 0.75, 'Council meeting': 0, 'Book sale': 1.5 });
  assert.deepEqual(rows.slice(0, 2).map((r) => r.title), ['Parade', 'Craft market']);
  assert.ok(rows.every((r) => r.score.draw === undefined), 'the Score line says importance, not the draw');
  assert.ok(rows.every((r) => r.reason !== 'importance'), 'importance is never the reason a card gives');
  await db.exec('reset role');
  await assert.rejects(db.query(`update public.club_events set importance = 6 where id = $1`, [ids.Parade]),
                       /importance/, 'five is the most');
});

// Hosts you've been into (ticket 30), learned from your taps since feed-learns 06: your own taps, `at` a Town time,
// before you sign in.
async function tap(table, event, who, at) {
  await db.exec('reset role');
  await db.query(`insert into public.${table} (event_id, user_id, created_at)
                  values ($1, $2, ($3::timestamp at time zone 'America/Chicago'))`, [event, who, at]);
}

test("a host you've been into lifts its other Events and is named; routine business neither teaches nor rises", async () => {
  await reset();
  const fair = await add('Craft fair', '2026-10-04', { start_time: '10 AM' });
  const zoo = await add('Zoo day', '2026-10-09', { start_time: '10 AM' });
  // Another host's routine business: a City meeting reaches only the City's followers (town-feed 27).
  const council = await add('Council meeting', '2026-10-09', { start_time: '9 AM', source_name: 'School board' });
  const meetingLastWeek = await add('Planning commission', '2026-10-01', { start_time: '6 PM', source_name: 'School board' });
  await add('Bingo', '2026-10-09', { start_time: '11 AM', source_name: "Sal's" });
  await db.query(`update public.club_events set importance = 1 where id in ($1, $2)`, [council, meetingLastWeek]);
  await tap('event_likes', fair, YOU, '2026-10-04 12:00');
  await tap('event_likes', meetingLastWeek, YOU, '2026-10-01 19:00');
  await tap('event_likes', council, YOU, '2026-10-07 12:00');  // routine business shows only to whoever's into it
  await tap('event_likes', zoo, YOU, '2026-10-07 12:00');
  await tap('event_rsvps', zoo, YOU, '2026-10-07 12:00');
  await signIn(YOU);
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  const rows = Object.fromEntries((await feed('2026-10-08 12:00')).map((r) => [r.title, r]));
  // The craft fair you hearted lifts the Zoo day; the Zoo day's own taps don't count for it, and
  // being Going still lowers it as ever.
  assert.deepEqual([rows['Zoo day'].reason, rows['Zoo day'].reason_name, rows['Zoo day'].score.learnedKey,
                    rows['Zoo day'].score.acted], ['learned', CITY, `host: ${CITY}`, 0.4]);
  assert.ok(rows['Zoo day'].score.learned > 0);
  assert.equal(rows['Council meeting'].score.learned, 0, 'a council meeting never rises');
  assert.equal(rows['Bingo'].score.learned, 0, 'a host you never tapped');
  // Hearts on the School board's meetings taught nothing: its other Event gets no lift.
  await db.exec('reset role');
  await add('Book fair', '2026-10-09', { start_time: '1 PM', source_name: 'School board' });
  assert.equal((await byTitle())['Book fair'].score.learned, 0);
});

test("a host you've been into lifts more the more you tapped, 60 days back and no further", async () => {
  await reset();
  await add('Zoo day', '2026-10-09', { start_time: '10 AM' });
  const market = await add('Market', '2026-08-10', { start_time: '8 AM' });
  const parade = await add('Parade', '2026-08-20', { start_time: '11 AM' });
  const spring = await add('Spring fling', '2026-08-01', { start_time: '1 PM' });
  const OTHER = '00000000-0000-0000-0000-0000000000c9';
  await people(db, OTHER);
  await tap('event_likes', parade, OTHER, '2026-08-20 12:00');
  await tap('event_likes', spring, YOU, '2026-08-01 14:00');
  const learned = async () => (await byTitle())['Zoo day'].score.learned;
  assert.equal(await learned(), 0, "a neighbour's heart and 68 days back don't count");
  await tap('event_likes', market, YOU, '2026-08-10 09:00');
  const one = await learned();
  assert.ok(one > 0, '59 days back counts');
  await tap('event_likes', parade, YOU, '2026-08-20 12:00');
  assert.ok(await learned() > one, 'a second Event of its host adds more');
});

// A game's host is its team (town-feed 39): games are made by `game` below, their teams by `teams`.
const [SJU, ROCORI] = ['SJU Athletics', 'ROCORI High School'];
async function teams(...rows) {
  await db.exec('reset role');
  for (const [id, short] of rows)
    await db.query(`insert into public.teams (id, name, short_name) values ($1, $2, $2)`, [id, short]);
}
async function byTitle(at = '2026-10-08 12:00') {
  await signIn(YOU);
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  return Object.fromEntries((await feed(at)).map((r) => [r.title, r]));
}

test("a team's games on two days lift its next game in that sport and name it; not its school's other sports", async () => {
  await reset();
  await teams(['saint-johns', "Saint John's"], ['augsburg', 'Augsburg'], ['bethel', 'Bethel'],
              ['st-olaf', 'St. Olaf'], ['concordia', 'Concordia']);
  const a = await game('SJU Soccer vs Augsburg', '2026-10-01', 'Soccer', ['saint-johns', 'augsburg'], { source_name: SJU });
  const b = await game('Bethel vs SJU Soccer', '2026-10-04', 'Soccer', ['bethel', 'saint-johns'], { source_name: SJU });
  await game('SJU Soccer vs St. Olaf', '2026-10-10', 'Soccer', ['saint-johns', 'st-olaf'], { source_name: SJU });
  await game('SJU Football vs Concordia', '2026-10-10', 'Football', ['saint-johns', 'concordia'], { source_name: SJU });
  await game('Augsburg Soccer vs Bethel', '2026-10-10', 'Soccer', ['augsburg', 'bethel'], { source_name: 'Augsburg Athletics' });
  await tap('event_likes', a, YOU, '2026-10-01 18:00');
  await tap('event_likes', b, YOU, '2026-10-04 18:00');
  const rows = await byTitle();
  const olaf = rows['SJU Soccer vs St. Olaf'];
  assert.deepEqual([olaf.reason, olaf.reason_name, olaf.score.learnedKey],
                   ['learned', "Saint John's Soccer", "team: Saint John's Soccer"]);
  assert.equal(rows['SJU Football vs Concordia'].score.learned, 0, "the school's other sport doesn't rise");
  assert.ok(rows['Augsburg Soccer vs Bethel'].score.learned < olaf.score.learned,
            'Augsburg and Bethel were in one tapped game each: a little');
});

test("a Sports pick follows the town's own teams' Big games and says its interest; no other game comes in by it or a Heart (onboarding 48, game-card 38)", async () => {
  await reset();
  await teams(['saint-johns', "Saint John's"], ['augsburg', 'Augsburg'], ['bethel', 'Bethel']);
  const sports = { source_name: SJU, category: 'watch_sports' };
  await game('SJU Soccer vs Augsburg', '2026-10-10', 'Soccer', ['saint-johns', 'augsburg'], sports);
  await game('Augsburg Soccer vs Bethel', '2026-10-10', 'Soccer', ['augsburg', 'bethel'],
             { ...sports, source_name: 'Augsburg Athletics' });
  await game('SJU JV Soccer at Bethel', '2026-10-10', 'Soccer', ['saint-johns', 'bethel'], { ...sports, followersOnly: true });
  const read = async (interests) => {
    await signIn(YOU, interests);
    await db.exec(`set request.jwt.claims = '${ADMIN}'`);
    return Object.fromEntries((await feed('2026-10-08 12:00')).map((r) => [r.title, r]));
  };
  // No Sports pick: an own team's game has no follow points.
  const without = await read(['live_music']);
  assert.equal(without['SJU Soccer vs Augsburg'].score.yours, 0);
  // Sports: the interest's 3 and the follow's 3 on an own team's game; its card says the interest.
  const withSports = await read(['watch_sports']);
  const own = withSports['SJU Soccer vs Augsburg'];
  assert.deepEqual([own.score.interest, own.score.yours, own.reason, own.reason_name], [3, 3, 'interest', 'watch_sports']);
  assert.deepEqual([own.score.follow, own.score.learned], [3, 0], 'the Score line counts it as a follow, not learned');
  // Two teams from away: the interest alone.
  assert.equal(withSports['Augsburg Soccer vs Bethel'].score.yours, 0);
  // A followers-only game stays for its followers.
  assert.equal(withSports['SJU JV Soccer at Bethel'], undefined);
  // An own team's game that isn't Big stays out of the Town feed, Sports pick or Heart or not (game-card 38): the
  // Block Party tab offers it. Routine business (importance 1) gets no follow points, which only Event of the day reads.
  await db.exec('reset role');
  const routine = await game('SJU Soccer scrimmage', '2026-10-10', 'Soccer', ['saint-johns', 'augsburg'],
                             { ...sports, importance: 1 });
  await db.query(`insert into public.event_likes (event_id, user_id) values ($1, $2)`, [routine, YOU]);
  assert.equal((await read(['watch_sports']))['SJU Soccer scrimmage'], undefined);
});

test('one tapped game lifts its team only a little, and its own day\'s JV game is another card', async () => {
  await reset();
  await teams(['saint-johns', "Saint John's"], ['augsburg', 'Augsburg'], ['st-olaf', 'St. Olaf']);
  const varsity = await game('SJU Soccer vs Augsburg', '2026-10-04', 'Soccer', ['saint-johns', 'augsburg'], { source_name: SJU });
  const jv = await game('SJU Soccer vs Augsburg (JV)', '2026-10-04', 'Soccer', ['saint-johns', 'augsburg'], { source_name: SJU });
  await game('SJU Soccer vs St. Olaf', '2026-10-10', 'Soccer', ['saint-johns', 'st-olaf'], { source_name: SJU });
  await tap('event_likes', varsity, YOU, '2026-10-04 18:00');
  const one = (await byTitle())['SJU Soccer vs St. Olaf'].score.learned;
  assert.ok(one > 0 && one < 1, `one game: ${one}`);
  await tap('event_likes', jv, YOU, '2026-10-04 18:00');
  assert.ok((await byTitle())['SJU Soccer vs St. Olaf'].score.learned > one, 'varsity and JV are two cards you hearted');
});

test("a school's games and its other Events stop lifting each other", async () => {
  await reset();
  await teams(['rocori', 'ROCORI'], ['st-peter', 'St. Peter'], ['albany', 'Albany'], ['sartell', 'Sartell']);
  const g1 = await game('ROCORI Football vs St. Peter', '2026-10-02', 'Football', ['rocori', 'st-peter'], { source_name: ROCORI });
  const g2 = await game('Albany vs ROCORI Football', '2026-10-05', 'Football', ['albany', 'rocori'], { source_name: ROCORI });
  const concert = await add('Band concert', '2026-10-03', { start_time: '7 PM', source_name: ROCORI });
  await add('Fall play', '2026-10-09', { start_time: '7 PM', source_name: ROCORI });
  await game('ROCORI Football vs Sartell', '2026-10-09', 'Football', ['rocori', 'sartell'], { source_name: ROCORI });
  await game('ROCORI Volleyball vs Sartell', '2026-10-10', 'Volleyball', ['rocori', 'sartell'], { source_name: ROCORI });
  await tap('event_rsvps', g1, YOU, '2026-10-02 12:00');
  await tap('event_likes', g2, YOU, '2026-10-05 21:00');
  let rows = await byTitle();
  assert.deepEqual([rows['ROCORI Football vs Sartell'].reason, rows['ROCORI Football vs Sartell'].reason_name],
                   ['learned', 'ROCORI Football']);
  assert.equal(rows['Fall play'].score.learned, 0, "the school's games don't lift its play");
  await tap('event_likes', concert, YOU, '2026-10-03 21:00');
  rows = await byTitle();
  assert.deepEqual([rows['Fall play'].reason, rows['Fall play'].reason_name], ['learned', ROCORI]);
  assert.equal(rows['ROCORI Volleyball vs Sartell'].score.learned, 0, "the school's concert doesn't lift its games");
});

test("a team's lift is spaced by school, sits under your own Going, and Not interested on the school beats it", async () => {
  await reset();
  await teams(['saint-johns', "Saint John's"], ['augsburg', 'Augsburg'], ['bethel', 'Bethel'],
              ['st-olaf', 'St. Olaf'], ['gustavus', 'Gustavus']);
  const a = await game('SJU Soccer vs Augsburg', '2026-10-01', 'Soccer', ['saint-johns', 'augsburg'], { source_name: SJU });
  const b = await game('SJU Soccer vs Bethel', '2026-10-04', 'Soccer', ['saint-johns', 'bethel'], { source_name: SJU });
  const olaf = await game('SJU Soccer vs St. Olaf', '2026-10-09', 'Soccer', ['saint-johns', 'st-olaf'], { source_name: SJU });
  await game('SJU Soccer vs Gustavus', '2026-10-11', 'Soccer', ['saint-johns', 'gustavus'], { source_name: SJU });
  await tap('event_likes', a, YOU, '2026-10-01 18:00');
  await tap('event_likes', b, YOU, '2026-10-04 18:00');
  let rows = await byTitle();
  const lift = rows['SJU Soccer vs St. Olaf'].score.learned;
  assert.ok(lift > 0);
  assert.deepEqual(['SJU Soccer vs St. Olaf', 'SJU Soccer vs Gustavus'].map((t) => [rows[t].score.learned, rows[t].score.spacing]),
                   [[lift, 1], [lift, 0.5]], 'the second from the school counts half');
  await tap('event_rsvps', olaf, YOU, '2026-10-08 09:00');
  rows = await byTitle();
  assert.deepEqual([rows['SJU Soccer vs St. Olaf'].score.learned, rows['SJU Soccer vs St. Olaf'].score.acted], [lift, 0.4],
                   'its own Going teaches its other games, not itself; the two before still lift it');
  assert.ok(rows['SJU Soccer vs Gustavus'].score.learned > lift, "St. Olaf's Going lifts the next game more");
  await notInterested(b, YOU, '2026-10-08 10:00');
  rows = await byTitle();
  const gustavus = rows['SJU Soccer vs Gustavus'];
  assert.ok(gustavus.score.learned > 0);
  assert.equal(gustavus.score.notInterested, 0.3);
});

test("a sport spelled two ways is one team's, and a team with no row is named by its calendar", async () => {
  await reset();
  const a = await game('ROCORI Girls Swim vs Sartell', '2026-10-01', 'Girls Swim', ['rocori', 'sartell'], { source_name: ROCORI });
  const b = await game('Sartell vs ROCORI', '2026-10-06', 'Girls Swimming and Diving', ['sartell', 'rocori'], { source_name: 'Sartell High School' });
  await game('ROCORI Girls Swim vs Tech', '2026-10-09', 'Girls Swim', ['rocori', 'tech'], { source_name: ROCORI });
  await tap('event_likes', a, YOU, '2026-10-01 20:00');
  await tap('event_likes', b, YOU, '2026-10-06 20:00');
  const tech = (await byTitle())['ROCORI Girls Swim vs Tech'];
  assert.deepEqual([tech.reason, tech.reason_name, tech.score.learnedKey], ['learned', ROCORI, `team: ${ROCORI}`]);
});

// Friends shape the feed (ticket 28). The helper names friends only on Events not over by the
// clock, so these stories date their Events from today rather than the fixed week above.
const day = townDay;
const nowTown = () => new Date().toLocaleString('sv-SE', { timeZone: 'America/Chicago' }).slice(0, 16);
const [ANNA, BEN, CAL, DEE] = ['c1', 'c2', 'c3', 'c4'].map((x) => `00000000-0000-0000-0000-0000000000${x}`);
const PHOTO = `https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/avatars/${ANNA}/me.jpg`;

async function neighbour(id, name, { photo = null, plans = true, anonymous = false } = {}) {
  await db.exec('reset role');
  await db.query(`insert into auth.users (id, is_anonymous) values ($1, $2)
                  on conflict (id) do update set is_anonymous = excluded.is_anonymous`, [id, anonymous]);
  await db.query(`insert into public.town_profiles (user_id, display_name, avatar_url, plans_to_friends)
                  values ($1, $2, $3, $4)`, [id, name, photo, plans]);
}
async function befriend(x, y) {
  await db.exec('reset role');
  const [a, b] = [x, y].sort();
  await db.query(`insert into private.friendships (a, b, requested_by) values ($1, $2, $1)`, [a, b]);
}
async function goes(event, who, at = null) {
  await db.exec('reset role');
  await db.query(`insert into public.event_rsvps (event_id, user_id, created_at)
                  values ($1, $2, coalesce($3::timestamptz, now()))`, [event, who, at]);
}

test('a friend Going lifts an Event and names them, newest Going first; three friends count once', async () => {
  await reset();
  const quiz = await add('Quiz night', day(2), { start_time: '7 PM' });
  await add('Craft fair', day(2), { start_time: '9 AM' });
  await neighbour(ANNA, '🎉 Anna  Lee', { photo: PHOTO });
  await neighbour(BEN, 'Ben Ortiz');
  await neighbour(CAL, 'Cal Ruiz', { photo: 'https://example.com/cal.jpg' });
  for (const f of [ANNA, BEN, CAL]) await befriend(ME, f);
  await goes(quiz, BEN, '2026-10-01 10:00-05');
  await goes(quiz, CAL, '2026-10-02 10:00-05');
  await goes(quiz, ANNA, '2026-10-03 10:00-05');
  await signIn(ME);
  const rows = await feed(nowTown());
  assert.deepEqual(rows.map((r) => r.title), ['Quiz night', 'Craft fair']);
  assert.deepEqual([rows[0].reason, rows[0].reason_name, rows[0].going_count], ['friend', 'Anna', 3]);
  // A photo counts only from the friend's own folder of our bucket.
  assert.deepEqual(rows[0].friends_going, [{ name: 'Anna', photo: PHOTO }, { name: 'Cal', photo: null },
                                           { name: 'Ben', photo: null }]);
  assert.deepEqual(rows[1].friends_going, []);
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  assert.deepEqual([(await feed(nowTown()))[0].score.friend, (await feed(nowTown()))[0].score.yours], [3, 3]);
});

test('every friend Going comes with the Event, not the first three, newest first (five-tabs 08)', async () => {
  await reset();
  const quiz = await add('Quiz night', day(2), { start_time: '7 PM' });
  const five = ['c1', 'c2', 'c3', 'c4', 'c5'].map((x) => `00000000-0000-0000-0000-0000000000${x}`);
  for (const [i, f] of five.entries()) {
    await neighbour(f, ['Anna', 'Ben', 'Cal', 'Dee', 'Eve'][i]);
    await befriend(ME, f);
    await goes(quiz, f, `2026-10-0${i + 1} 10:00-05`);
  }
  await signIn(ME);
  const row = (await feed(nowTown()))[0];
  assert.deepEqual(row.friends_going.map((f) => f.name), ['Eve', 'Dee', 'Cal', 'Ben', 'Anna']);
  assert.equal(row.reason_name, 'Eve');
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  assert.equal((await feed(nowTown()))[0].score.friend, 3, 'many friends lift it no more than three did');
});

test("a friend who hides their plans, a blocked friend and a stranger only count; an anonymous one doesn't (feed-learns 14)", async () => {
  await reset();
  const quiz = await add('Quiz night', day(3), { start_time: '7 PM' });
  await neighbour(ANNA, 'Anna Lee', { plans: false });
  await neighbour(BEN, 'Ben Ortiz');
  await neighbour(CAL, 'Cal Ruiz', { anonymous: true });
  await neighbour(DEE, 'Dee Park');
  for (const f of [ANNA, BEN, CAL]) await befriend(ME, f);
  await db.query(`insert into private.blocks (blocker_id, blocked_id) values ($1, $2)`, [BEN, ME]);
  for (const who of [ANNA, BEN, CAL, DEE]) await goes(quiz, who);
  await signIn(ME);
  const [row] = await feed(nowTown());
  assert.deepEqual([row.reason === 'friend', row.friends_going, row.going_count], [false, [], 3]);
});

test("a friend's Heart lifts nothing", async () => {
  await reset();
  const quiz = await add('Quiz night', day(3), { start_time: '7 PM' });
  await neighbour(ANNA, 'Anna Lee');
  await befriend(ME, ANNA);
  await db.query(`insert into public.event_likes (event_id, user_id) values ($1, $2)`, [quiz, ANNA]);
  await signIn(ME);
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  const [row] = await feed(nowTown());
  assert.deepEqual([row.reason === 'friend', row.friends_going, row.score.friend], [false, [], 0]);
});

test("a friend's past plans stay theirs, whatever clock the caller gives the feed", async () => {
  await reset();
  const club = await add('Book club', day(-3), { start_time: '7 PM' });
  await neighbour(ANNA, 'Anna Lee');
  await befriend(ME, ANNA);
  await goes(club, ANNA);
  await signIn(ME);
  const rows = await feed(`${day(-4)} 12:00`);
  assert.deepEqual(rows.map((r) => [r.title, r.friends_going, r.reason === 'friend']), [['Book club', [], false]]);
});

test('signed out or Anonymous, nobody has friends', async () => {
  await reset();
  const quiz = await add('Quiz night', day(3), { start_time: '7 PM' });
  await neighbour(ANNA, 'Anna Lee');
  await goes(quiz, ANNA);
  await db.exec(`set role anon`);
  const [row] = await feed(nowTown());
  assert.deepEqual([row.friends_going, row.going_count], [[], 1]);
});

test('the same host is spaced out: each further item from it counts half', async () => {
  await reset();
  await add('Cafe 1', '2026-10-09', { start_time: '8 AM', source_name: 'Cafe' });
  await add('Cafe 2', '2026-10-09', { start_time: '9 AM', source_name: 'Cafe' });
  await add('Cafe 3', '2026-10-09', { start_time: '10 AM', source_name: 'Cafe' });
  await add('Library', '2026-10-09', { start_time: '7 PM', source_name: 'Library' });
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Cafe 1', 'Library', 'Cafe 2', 'Cafe 3']);
});

test('the same creator never shows twice in a row: the next card from someone else moves up (town-feed 66)', async () => {
  await reset();
  await add('Cafe 1', '2026-10-09', { start_time: '8 AM', source_name: 'Cafe' });
  await add('Cafe 2', '2026-10-09', { start_time: '9 AM', source_name: 'Cafe' });
  await add('Cafe 3', '2026-10-09', { start_time: '10 AM', source_name: 'Cafe' });
  await add('Library', '2026-10-20', { start_time: '7 PM', source_name: 'Library' });
  await add('Park', '2026-10-21', { start_time: '7 PM', source_name: 'Park' });
  // By points: Cafe 1, Cafe 2, Library, Park, Cafe 3.
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Cafe 1', 'Library', 'Cafe 2', 'Park', 'Cafe 3']);
});

test('two left together at the bottom are put apart by the shortest move: the top card stays on top (town-feed 66)', async () => {
  await reset();
  await add('Fair', '2026-10-09', { start_time: '7 PM', source_name: 'Arts council' });
  await add('Sale', '2026-10-18', { start_time: '7 PM', source_name: 'Library' });
  await add('Board A', '2026-10-19', { start_time: '7 PM', source_name: 'Park' });
  await add('Board B', '2026-10-20', { start_time: '7 PM', source_name: 'Park' });
  // By points: Fair, Sale, Board A, Board B.
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Fair', 'Board A', 'Sale', 'Board B']);
});

test("a place's story and its Event are one creator, so they never touch (town-feed 66)", async () => {
  await reset();
  const KENNEDY = 'Kennedy Community School';
  for (const n of [1, 2, 3, 4, 5, 6, 7])
    await add(`Event ${n}`, '2026-10-12', { start_time: `${n} PM`, source_name: n === 1 ? KENNEDY : `Host ${n}` });
  await news('Storm shelter walls going up', '2026-10-08 17:00', { source_name: KENNEDY });
  await signIn(ME);
  // By points the fresh story is first and the Kennedy Event right under it (feed-learns 05): the next creator's card
  // moves up between them.
  assert.deepEqual(await newsTitles('2026-10-08 18:00'),
                   ['Storm shelter walls going up', 'Event 2', 'Event 1', 'Event 3', 'Event 4', 'Event 5', 'Event 6', 'Event 7']);
});

test("a story's spot never leaves more touching than the order it came in: here none (town-feed 66)", async () => {
  await reset();
  await add('Concert', '2026-10-08', { start_time: '6 PM', source_name: 'Hall' });
  await add('Story time', '2026-10-09', { start_time: '6:30 PM', source_name: 'Library' });
  for (const n of [1, 2, 3]) await add(`Cafe ${n}`, `2026-10-1${n - 1}`, { start_time: '6:30 PM', source_name: 'Cafe' });
  await add('Book sale', '2026-10-21', { start_time: '6:30 PM', source_name: 'Library' });
  await news('Library news', '2026-10-08 17:00', { source_name: 'Library' });
  await signIn(ME);
  // By points: Concert (live), Library news (fresh, feed-learns 05), Story time, Cafe 1, Cafe 2, Cafe 3, Book sale.
  assert.deepEqual(await newsTitles('2026-10-08 18:30'),
                   ['Concert', 'Library news', 'Cafe 1', 'Story time', 'Cafe 2', 'Book sale', 'Cafe 3']);
});

test('live cards stay on top: two from one creator are put apart only by a live card from someone else (town-feed 66)', async () => {
  await reset();
  // Live order among equals: the latest to start first.
  await add('Game A', '2026-10-08', { start_time: '6:15 PM', source_name: 'School' });
  await add('Game B', '2026-10-08', { start_time: '6:10 PM', source_name: 'School' });
  const concert = await add('Concert', '2026-10-08', { start_time: '6 PM', source_name: 'Hall' });
  await add('Late show', '2026-10-08', { start_time: '9 PM', source_name: 'Theater' });
  await signIn(YOU);
  assert.deepEqual(await titles('2026-10-08 18:30'), ['Game A', 'Concert', 'Game B', 'Late show']);
  await db.exec(`reset role; delete from public.club_events where id = '${concert}'`);
  await signIn(YOU);
  assert.deepEqual(await titles('2026-10-08 18:30'), ['Game A', 'Game B', 'Late show'], 'live stays on top, touching');
});

// New (town-feed 36): a view of yours `at` a Town time, as the app records it.
async function viewed(event, who, at) {
  await db.exec('reset role');
  await db.query(`insert into auth.users (id) values ($1) on conflict do nothing`, [who]);
  await db.query(`insert into public.feed_actions (user_id, item_id, action, at)
                  values ($1, $2, 'view', ($3::timestamp at time zone 'America/Chicago'))`, [who, event, at]);
}

test('posted since your last visit and not yet seen is New: 2 points, under yours', async () => {
  await reset();
  const old = await add('Old', '2026-10-09', { start_time: '10 AM', source_name: 'A' });
  await add('Posted since', '2026-10-09', { start_time: '6 PM', source_name: 'B', created_at: '2026-10-07 09:00-05' });
  const past = await add('Old craft fair', '2026-10-01', { start_time: '10 AM', source_name: 'C' });
  await add('Yours', '2026-10-09', { start_time: '7 PM', source_name: 'C', category: 'dining' });
  await tap('event_likes', past, YOU, '2026-10-01 12:00');
  // A first open: no last visit, and nothing came in the last 24 hours, so nothing is New.
  await signIn(YOU, ['dining']);
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  assert.ok((await feed('2026-10-08 12:00')).every((r) => r.reason !== 'new'));
  // You last looked on the 6th.
  await viewed(old, YOU, '2026-10-06 09:00');
  await signIn(YOU, ['dining']);
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  const rows = await feed('2026-10-08 12:00');
  // A learned lift is New's 2 at the most, so yours here is a picked Interest's 3 (with the heart's lift on top).
  assert.deepEqual(rows.map((r) => [r.title, r.reason, r.score.new]),
                   [['Yours', 'learned', 0], ['Posted since', 'new', 2], ['Old', 'tomorrow', 0]]);
  assert.equal(rows[1].score.newSpot, true);
});

test('New ends once you have seen it, and a view in the last 30 minutes is not a last visit', async () => {
  await reset();
  const old = await add('Old', '2026-10-09', { start_time: '10 AM', source_name: 'A' });
  const fresh = await add('Posted since', '2026-10-09', { start_time: '6 PM', source_name: 'B', created_at: '2026-10-07 09:00-05' });
  // Your only view is from this visit: no last visit yet.
  await viewed(old, YOU, '2026-10-08 11:50');
  await signIn(YOU);
  assert.ok((await feed('2026-10-08 12:00')).every((r) => r.reason !== 'new'));
  await viewed(old, YOU, '2026-10-06 09:00');
  await signIn(YOU);
  assert.equal((await feed('2026-10-08 12:00'))[0].reason, 'new');
  await viewed(fresh, YOU, '2026-10-08 11:55');
  await signIn(YOU);
  assert.ok((await feed('2026-10-08 12:00')).every((r) => r.reason !== 'new'));
});

test('your own posting is never New to you, only to everyone else', async () => {
  await reset();
  const old = await add('Old', '2026-10-09', { start_time: '10 AM', source_name: 'A' });
  await add('My yard sale', '2026-10-09', { start_time: '6 PM', source_name: null, submitted_by: YOU,
                                           created_at: '2026-10-07 09:00-05' });
  await viewed(old, YOU, '2026-10-06 09:00');
  await viewed(old, ME, '2026-10-06 09:00');
  await signIn(YOU);
  assert.ok((await feed('2026-10-08 12:00')).every((r) => r.reason !== 'new'), 'yours');
  await signIn(ME);
  assert.equal((await feed('2026-10-08 12:00'))[0].reason, 'new', 'a neighbour');
});

test('an Event is New from its show-from day, posted weeks before', async () => {
  await reset();
  const old = await add('Old', '2026-10-09', { start_time: '10 AM', source_name: 'A' });
  await add('Fall festival', '2026-10-20', { start_time: '10 AM', source_name: 'B', shows_from: '2026-10-07' });
  await viewed(old, YOU, '2026-10-06 09:00');
  await signIn(YOU);
  assert.equal((await feed('2026-10-08 12:00')).find((r) => r.title === 'Fall festival').reason, 'new');
  await db.exec(`reset role; update public.club_events set shows_from = '2026-10-05' where title = 'Fall festival'`);
  await signIn(YOU);
  assert.notEqual((await feed('2026-10-08 12:00')).find((r) => r.title === 'Fall festival').reason, 'new',
                  'in the feed before your last visit');
});

test("someone else's views make nothing New for you, and nobody reads anyone's views", async () => {
  await reset();
  const old = await add('Old', '2026-10-09', { start_time: '10 AM', source_name: 'A' });
  await add('Posted since', '2026-10-09', { start_time: '6 PM', source_name: 'B', created_at: '2026-10-07 09:00-05' });
  await viewed(old, ME, '2026-10-06 09:00');
  await signIn(YOU);
  assert.ok((await feed('2026-10-08 12:00')).every((r) => r.reason !== 'new'));
  await db.exec(`reset role; set role anon; reset request.jwt.claim.sub`);
  assert.deepEqual((await db.query('select * from private.my_seen(now())')).rows, [], 'signed out reads no views');
});

// New lasts a day (town-feed 38): in the feed in the last 24 hours counts even with no last visit,
// or a last visit since it came, until you've seen it.
test('in the feed in the last 24 hours is New with no last visit or a newer one, until you see it', async () => {
  await reset();
  const old = await add('Old', '2026-10-09', { start_time: '10 AM', source_name: 'A' });
  const found = await add('Found this morning', '2026-10-09', { start_time: '6 PM', source_name: 'B',
                                                                created_at: '2026-10-08 06:14-05' });
  await add('Found yesterday morning', '2026-10-09', { start_time: '7 PM', source_name: 'C',
                                                       created_at: '2026-10-07 06:14-05' });
  await add('Shows from today', '2026-10-20', { start_time: '10 AM', source_name: 'D', shows_from: '2026-10-08' });
  // A first open: no last visit.
  await signIn(YOU);
  let reasons = Object.fromEntries((await feed('2026-10-08 19:00')).map((r) => [r.title, r.reason]));
  assert.equal(reasons['Found this morning'], 'new');
  assert.equal(reasons['Shows from today'], 'new');
  assert.notEqual(reasons['Found yesterday morning'], 'new', '37 hours ago');
  // You looked at 1 PM without reaching it: still New at 7 PM.
  await viewed(old, YOU, '2026-10-08 13:00');
  await signIn(YOU);
  reasons = Object.fromEntries((await feed('2026-10-08 19:00')).map((r) => [r.title, r.reason]));
  assert.equal(reasons['Found this morning'], 'new');
  // Once it has been on your screen, it isn't.
  await viewed(found, YOU, '2026-10-08 18:50');
  await signIn(YOU);
  reasons = Object.fromEntries((await feed('2026-10-08 19:00')).map((r) => [r.title, r.reason]));
  assert.notEqual(reasons['Found this morning'], 'new');
});

test('signed out, a found Event in the feed in the last 24 hours is New', async () => {
  await reset();
  await add('Old', '2026-10-09', { start_time: '10 AM', source_name: 'A' });
  await add('Found this morning', '2026-10-09', { start_time: '6 PM', source_name: 'B',
                                                  created_at: '2026-10-08 06:14-05' });
  await add('Found 25 hours ago', '2026-10-09', { start_time: '7 PM', source_name: 'C',
                                                  created_at: '2026-10-07 18:00-05' });
  await db.exec(`reset role; reset request.jwt.claim.sub; set role anon`);
  const rows = await feed('2026-10-08 19:00');
  assert.deepEqual(rows.map((r) => [r.title, r.reason]),
                   [['Found this morning', 'new'], ['Old', 'tomorrow'], ['Found 25 hours ago', 'tomorrow']]);
});

test('the score breakdown is filled for the admin and null for everyone else', async () => {
  await reset();
  await add('Bake sale', '2026-10-09', { start_time: '12 PM', category: 'dining' });
  await signIn(YOU, ['dining']);
  assert.equal((await feed('2026-10-08 12:00'))[0].score, null);
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  const { score } = (await feed('2026-10-08 12:00'))[0];
  assert.deepEqual(score, {
    interest: 3, gender: 0, age: 0, yours: 0, new: 0, friend: 0, follow: 0, tapped: 0, town: 1, seen: 1, facts: 1, live: false,
    learned: 0, learnedX: 1, learnedKey: null, turn: 0,
    popular: 0, size: 0, sizeStep: 1, importance: 1.5, daysAway: 1,
    soon: 0.9057, acted: 1, notInterested: 1, spacing: 1, newSpot: false, pool: 'discovery', total: 4.9815, spot: 1, of: 1,
    // No roll, no top five (town-feed 73).
    top: null, topWeight: null,
  });
});

test('until 5 neighbours have seen it, 1 reader in 4 gives an Event 2 points, once 10 read the Feed that week (feed-learns 23)', async () => {
  await reset();
  const past = await add('Last week', '2026-10-01');
  await signIn(YOU);
  // Events until at least one falls in YOU's quarter and one doesn't (the hash of the Event and the reader).
  const inSlice = async (id) => (await db.query(
    `select ('x' || substr(md5($1::text || ':' || $2::text), 1, 8))::bit(32)::bigint / 4294967296.0 < 0.25 as yes`,
    [id, YOU])).rows[0].yes;
  const slice = { true: [], false: [] };
  for (let i = 0; !slice.true.length || !slice.false.length; i++) {
    await db.exec('reset role');
    const id = await add(`Event ${i}`, '2026-10-09', { start_time: '3 PM', source_name: `Host ${i}` });
    slice[await inSlice(id)].push(`Event ${i}`);
  }
  const turns = async () => {
    await signIn(YOU);
    await db.exec(`set request.jwt.claims = '${ADMIN}'`);
    return Object.fromEntries((await feed('2026-10-08 12:00')).filter((r) => r.title !== 'Last week')
      .map((r) => [r.title, r.score.turn]));
  };
  const all = (n, titles = [...slice.true, ...slice.false]) => Object.fromEntries(titles.map((t) => [t, n]));
  const view = async (who, item, at = '2026-10-07 12:00-05') => {
    await db.exec('reset role');
    await db.query(`insert into auth.users (id, email) values ($1::uuid, $1::text || '@example.com') on conflict do nothing`, [who]);
    await db.query(`insert into public.feed_actions (user_id, item_id, action, at) values ($1, $2, 'view', $3)`, [who, item, at]);
  };
  const neighbour = (i) => `00000000-0000-0000-0000-0000000023${String(i).padStart(2, '0')}`;
  for (let i = 0; i < 9; i++) await view(neighbour(i), past);
  // A view more than 7 days back, or from Jesse, isn't a reader this week.
  await view(neighbour(9), past, '2026-09-30 12:00-05');
  await db.exec('reset role');
  await db.query(`insert into auth.users (id, raw_app_meta_data) values ($1, '{"admin": true}')`, [neighbour(10)]);
  await view(neighbour(10), past);
  assert.deepEqual(await turns(), all(0), '9 readers this week: no small group yet');
  await view(neighbour(11), past);
  assert.deepEqual(await turns(), { ...all(2, slice.true), ...all(0, slice.false) }, 'the 10th: YOU\'s quarter gets 2 points');
  // Five neighbours see one: it has had its turn. Views after now don't count yet.
  const [first] = slice.true;
  const { rows: [{ id: firstId }] } = await db.query(`select id from public.club_events where title = $1`, [first]);
  for (let i = 0; i < 4; i++) await view(neighbour(i), firstId);
  await view(neighbour(4), firstId, '2026-10-08 18:00-05');
  assert.equal((await turns())[first], 2, '4 by now');
  await view(neighbour(5), firstId);
  assert.equal((await turns())[first], 0, '5 have seen it');
});

test('the admin\'s breakdown on a longer feed: same host halves, nothing moved when nothing is new', async () => {
  await reset();
  for (const [i, h] of ['8 AM', '9 AM', '10 AM', '11 AM', '12 PM'].entries())
    await add(`Meeting ${i + 1}`, '2026-10-09', { start_time: h });
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  const rows = await feed('2026-10-08 12:00');
  assert.deepEqual(rows.map((r) => [r.score.spot, r.score.spacing, r.score.newSpot]),
                   [[1, 1, false], [2, 0.5, false], [3, 0.25, false], [4, 0.125, false], [5, 0.0625, false]]);
  assert.ok(rows.every((r) => r.score.total > 0));
});

test('signed out, the public key gets the same recipe with no personal terms: how early it shows lifts nothing', async () => {
  await reset();
  await add('Concert', '2026-10-12', { start_time: '3 PM', category: 'live_music' });
  await add('Fair', '2026-10-14', { start_time: '10 AM', source_name: 'Fair board',
                                    shows_from: '2026-08-20' });
  await db.exec(`set role anon`);
  const rows = await feed('2026-10-08 12:00');
  assert.deepEqual(rows.map((r) => [r.title, r.reason, r.score]),
                   [['Concert', 'soon', null], ['Fair', 'soon', null]]);
});

// Views (ticket 20).
const refused = async (sql, params = []) => {
  await assert.rejects(db.query(sql, params));
  await db.exec('rollback').catch(() => {});
};

test('views: a person inserts only their own, and nobody reads them back', async () => {
  await reset();
  const event = await add('Trivia', '2026-10-09', { start_time: '7 PM' });
  await signIn(ME);
  await db.query(`insert into public.feed_actions (item_id, action) values ($1, 'view')`, [event]);
  await db.query(`insert into public.feed_actions (item_id, action) values ($1, 'open')`, [event]);
  await refused(`select * from public.feed_actions`);
  await refused(`insert into public.feed_actions (id, user_id, item_id, action)
                 values (gen_random_uuid(), $1, $2, 'view')`, [YOU, event]);
  await refused(`insert into public.feed_actions (id, item_id, action, at)
                 values (gen_random_uuid(), $1, 'view', now() - interval '1 year')`, [event]);
  await refused(`insert into public.feed_actions (item_id, action) values ($1, 'like')`, [event]);
  await refused(`insert into public.feed_actions (id, item_id, action) values (gen_random_uuid(), $1, 'view')`, [event]);
  // An Event that has gone is skipped, not refused, so the rest of the app's batch lands (feed-learns 02).
  await db.query(`insert into public.feed_actions (item_id, action)
                 values ('00000000-0000-0000-0009-00000000dead', 'view')`);
  await refused(`update public.feed_actions set action = 'open'`);
  await refused(`delete from public.feed_actions`);
  await db.exec(`set role anon; reset request.jwt.claim.sub`);
  await refused(`insert into public.feed_actions (item_id, action) values ($1, 'view')`, [event]);
  await db.exec('reset role');
  const { rows } = await db.query(`select user_id::text, action from public.feed_actions order by action`);
  assert.deepEqual(rows, [{ user_id: ME, action: 'open' }, { user_id: ME, action: 'view' }]);
});

test('the nightly clean-up deletes only views older than 90 days (Insights reach back 90, business-accounts 10)', async () => {
  await reset();
  const event = await add('Trivia', '2026-10-09', { start_time: '7 PM' });
  await db.exec('reset role');
  await db.query(`insert into auth.users (id) values ($1) on conflict do nothing`, [ME]);
  await db.query(`insert into public.feed_actions (id, user_id, item_id, action, at) values
                    (gen_random_uuid(), $1, $2, 'view', now() - interval '91 days'),
                    (gen_random_uuid(), $1, $2, 'view', now() - interval '89 days'),
                    (gen_random_uuid(), $1, $2, 'open', now() - interval '91 days')`, [ME, event]);
  await db.exec(`select private.feed_clean_up()`);
  const { rows } = await db.query(`select action, (now() - at) < interval '90 days' as recent
                                   from public.feed_actions order by action`);
  assert.deepEqual(rows, [{ action: 'open', recent: false }, { action: 'view', recent: true }]);
});

// The feed's speed is measured in yardsticks: one yardstick is the time a fixed query (yardstick.mjs) takes on the
// same machine, hashing, grouping and sorting 60,000 rows on no table. The feed reads 3.8 to 4.9
// yardsticks (Linux cloud box, 2026-11-01, idle or at a load of 11, while its milliseconds swung from
// 156 to 565). 10 keeps the headroom the old 100 ms budget gave the Mac's 40 ms; a feed with its
// indexes gone reads 32.
const FEED_YARDSTICKS = 10;

// A busy Town for the speed stories: about eight weeks, 200 events, 5,000 people, the reader's friends,
// views, follows and 60 days of taps.
async function fiveThousand() {
  await reset();
  // About eight weeks of a busy Town: 200 events, 5,000 people with three picks each,
  // 50,000 Going, 10,000 saves and 50,000 hearts.
  const picks = ['live_music', 'dining', 'lakes_biking', 'families_kids', 'bars', 'outdoors'];
  await db.query(`
    insert into public.club_events (status, title, event_date, source_name, start_time, category, created_at)
    select 'approved', 'Event ' || g, date '2026-10-08' + (g % 56), 'Host ' || (g % 40), (g % 12 + 1) || ' PM',
           ($1::text[])[g % 6 + 1], timestamptz '2026-09-01 12:00-05'
    from generate_series(1, 200) g`, [picks]);
  await db.exec(`insert into auth.users (id)
    select ('00000000-0000-0000-0001-' || lpad(g::text, 12, '0'))::uuid from generate_series(1, 5000) g on conflict do nothing`);
  await db.query(`
    insert into public.town_profiles (user_id, interests)
    select ('00000000-0000-0000-0001-' || lpad(g::text, 12, '0'))::uuid,
           array[($1::text[])[g % 6 + 1], ($1::text[])[(g + 1) % 6 + 1], ($1::text[])[(g + 2) % 6 + 1]]
    from generate_series(1, 5000) g`, [picks]);
  await db.exec(`
    insert into public.event_rsvps (event_id, user_id)
    select e.id, p.user_id from (select id, row_number() over (order by id) n from public.club_events) e
    join (select user_id, row_number() over (order by user_id) n from public.town_profiles) p
      on (p.n * 7 + e.n) % 20 = 0;
    insert into public.event_likes (event_id, user_id)
    select e.id, p.user_id from (select id, row_number() over (order by id) n from public.club_events) e
    join (select user_id, row_number() over (order by user_id) n from public.town_profiles) p
      on (p.n * 11 + e.n) % 20 = 0;
    analyze;`);
  const { rows: [{ n }] } = await db.query(`select count(*)::int n from public.event_rsvps`);
  assert.ok(n >= 45000, `${n} Going rows`);
  const { rows: [{ h }] } = await db.query(`select count(*)::int h from public.event_likes`);
  assert.ok(h >= 45000, `${h} hearts`);
  // The reader has 200 friends, named and Going to things (ticket 28).
  await db.exec(`
    update public.town_profiles set display_name = 'Neighbour ' || right(user_id::text, 4);
    insert into private.friendships (a, b, requested_by)
    select least(r, f), greatest(r, f), r
    from (select '00000000-0000-0000-0001-000000000042'::uuid r) x,
         (select user_id f from public.town_profiles
          where user_id <> '00000000-0000-0000-0001-000000000042' order by user_id limit 200) y;
    -- And 60 days of looking (town-feed 36): every Event seen 30 times, read for what's New.
    insert into public.feed_actions (user_id, item_id, action, at)
    select '00000000-0000-0000-0001-000000000042', e.id, 'view', timestamptz '2026-10-08 12:00-05' - g * interval '2 days'
    from public.club_events e, generate_series(1, 30) g;
    -- And follows (town-feed 37): 20 people who each posted an Event, 5 Places with 8 Events each, and
    -- 3 Groups with about 10 Events each.
    insert into public.town_follows (follower_id, target_type, target_id)
    select '00000000-0000-0000-0001-000000000042', 'profile', user_id from public.town_profiles
    where user_id <> '00000000-0000-0000-0001-000000000042' order by user_id limit 20;
    update public.club_events e set submitted_by = f.target_id, source_name = null
    from (select target_id, row_number() over (order by target_id) n from public.town_follows
          where target_type = 'profile') f
    where e.title = 'Event ' || (f.n * 9);
    insert into public.places (lat, lon, family, name, entry_id) select 45.5, -94.3, 'business', 'Place ' || g, 'speed-place-' || g from generate_series(1, 5) g;
    insert into public.town_follows (follower_id, target_type, target_id)
    select '00000000-0000-0000-0001-000000000042', 'place', id from public.places where entry_id like 'speed-place-%';
    update public.club_events set place_entry_id = 'speed-place-' || (split_part(title, ' ', 2)::int / 5 % 5 + 1)
    where split_part(title, ' ', 2)::int % 5 = 0;
    insert into public.clubs (status, name) select 'approved', 'Group ' || g from generate_series(1, 3) g;
    insert into public.club_members (club_id, user_id)
    select id, '00000000-0000-0000-0001-000000000042' from public.clubs where name like 'Group %';
    update public.club_events e set club_id = c.id
    from (select id, row_number() over (order by id) n from public.clubs where name like 'Group %') c
    where split_part(e.title, ' ', 2)::int % 7 = 0 and split_part(e.title, ' ', 2)::int / 7 % 3 + 1 = c.n;
    -- And games (town-feed 39): a third of the Events are four pairs of teams' soccer, and the reader
    -- hearted 12 of them.
    insert into public.teams (id, name, short_name) select 'team-' || g, 'Team ' || g, 'Team ' || g from generate_series(1, 8) g;
    update public.club_events set importance = 4, sport = 'Soccer', team_ids = array['team-' || (split_part(title, ' ', 2)::int % 4 + 1),
                                                                     'team-' || (split_part(title, ' ', 2)::int % 4 + 5)]
    where split_part(title, ' ', 2)::int % 3 = 1;
    insert into public.event_likes (event_id, user_id)
    select id, '00000000-0000-0000-0001-000000000042' from public.club_events where team_ids is not null order by title limit 12
    on conflict do nothing;
    -- And 60 days of taps to learn from (feed-learns 06): three tags on every Event, the reader's opens of 60 of them,
    -- one a day, 10 of those shared, and the Town's rates worked out from everyone's Going, saves and hearts.
    insert into private.card_tags (event_id, words)
    select id, array['tag ' || split_part(title, ' ', 2)::int % 30, 'tag ' || split_part(title, ' ', 2)::int % 17 + 30,
                     'tag ' || split_part(title, ' ', 2)::int % 7 + 50]
    from public.club_events;
    insert into public.feed_actions (user_id, item_id, action, at)
    select '00000000-0000-0000-0001-000000000042', e.id, a.action, timestamptz '2026-10-08 12:00-05' - e.n * interval '1 day'
    from (select id, row_number() over (order by title) n from public.club_events) e
    cross join (values ('open'), ('share')) a(action)
    where e.n <= 60 and (a.action = 'open' or e.n <= 10);
    refresh materialized view private.town_key_rates;
    analyze;`);
}

test('the feed is read in under 10 yardsticks with 5,000 people', async () => {
  await fiveThousand();
  await signIn('00000000-0000-0000-0001-000000000042');
  await feed('2026-10-08 12:00'); // warm up
  // The time is judged against a yardstick read on the same machine in the same seconds: a fixed
  // query that touches none of the feed's tables or functions, so only the machine's speed moves
  // it. A slow or busy machine slows both alike (run 41157284060 read 250.2 ms on a Swift-only
  // change; a building Mac read 489 ms at a load of 90 and 782 at 68, 2026-11-01), so a busy Mac is
  // timed too; a slower feed moves only the feed. Each pair is read back to back, and the median of
  // nine pairs is kept.
  const { ms, yard, ratio } = await inYardsticks(db, () =>
    db.query(`select * from public.get_town_feed(('2026-10-08 12:00'::timestamp at time zone 'America/Chicago'))`));
  console.log(`  get_town_feed with 5,000 people: median ${ms.toFixed(1)} ms, yardstick ${yard.toFixed(1)} ms, ` +
              `${ratio.toFixed(2)} yardsticks`);
  assert.ok(ratio < FEED_YARDSTICKS, `median ${ratio.toFixed(2)} yardsticks (${ms.toFixed(1)} ms against ` +
            `${yard.toFixed(1)} ms), budget ${FEED_YARDSTICKS}`);
  const reasons = (await feed('2026-10-08 12:00')).filter((r) => r.reason === 'follow').length;
  assert.ok(reasons > 20, `${reasons} Events lifted by a follow`);
  await db.exec(`reset role; delete from public.places where entry_id like 'speed-place-%'`);
});

test("each event carries its place's picture: a photo before a logo, else the place's Search logo", async () => {
  await reset();
  await db.exec(`delete from public.place_photos; delete from public.places;
    insert into public.place_photos (entry_id, url, source_url, position, kind, status, hue, width, height) values
      ('krewe', 'https://x/logo.webp', 'https://krewemn.com/', 0, 'logo', 'live', 20, 1024, 1024),
      ('krewe', 'https://x/food.webp', 'https://krewemn.com/', 1, 'photo', 'live', null, 1600, 1067),
      ('krewe', 'https://x/bar.webp', 'https://krewemn.com/menu', 2, 'photo', 'live', null, 1200, 1600),
      ('krewe', 'https://x/old.webp', 'https://krewemn.com/', 0, 'photo', 'retired', null, 1600, 900),
      ('kennedy', 'https://x/k.webp', 'https://kennedy.isd742.org/', 0, 'logo', 'live', 220, null, null);
    insert into public.places (lat, lon, family, name, entry_id, logo_url, search_logo) values
      (45.5, -94.3, 'business', 'Sal''s Bar & Grill', 'sals', 'https://x/pin.png', '{"url":"https://x/sals.webp","hue":7,"chroma":true}'),
      (45.5, -94.3, 'business', 'Coborn''s', 'coborns', 'https://x/coborns-pin.png', null),
      (45.5, -94.3, 'business', 'Grey Co', 'grey', null, '{"url":"https://x/grey.webp","hue":40,"chroma":false}');`);
  const pick = async (id) => (await db.query('select public.place_picture($1) as p', [id])).rows[0].p;
  assert.deepEqual(await pick('krewe'), { url: 'https://x/food.webp', kind: 'photo', credit: null,
                                          site: 'https://krewemn.com/', w: 1600, h: 1067,
                                          more: [{ url: 'https://x/bar.webp', kind: 'photo', credit: null,
                                                   site: 'https://krewemn.com/menu', w: 1200, h: 1600 }] },
                   "a photo wins over a logo in an earlier slot, brings its size and the place's other live photos");
  assert.deepEqual(await pick('kennedy'), { url: 'https://x/k.webp', kind: 'logo', hue: 220 });
  assert.deepEqual(await pick('sals'), { url: 'https://x/sals.webp', kind: 'logo', hue: 7 }, "Search's cut-out");
  assert.equal(await pick('coborns'), null, "never the map pin's logo on its white square");
  assert.deepEqual(await pick('grey'), { url: 'https://x/grey.webp', kind: 'logo', hue: null }, 'a grey logo has no hue');
  assert.equal(await pick('nowhere'), null);
  assert.equal(await pick(null), null);

  await db.query(`insert into public.club_events (status, title, event_date, source_name, place_entry_id, created_at)
                  values ('approved', 'Trivia', '2026-10-09', 'Krewe', 'krewe', '2026-09-01 12:00-05'),
                         ('approved', 'Walk', '2026-10-09', $1, null, '2026-09-01 12:00-05')`, [CITY]);
  await db.exec('set role anon');
  const { rows } = await db.query(`select title, place_picture
    from public.flat_town_feed(('2026-10-08 12:00'::timestamp at time zone 'America/Chicago')) order by title`);
  await db.exec('reset role');
  assert.deepEqual(rows.map((r) => [r.title, r.place_picture?.url ?? null]),
                   [['Trivia', 'https://x/food.webp'], ['Walk', null]], 'signed out too');
  await db.exec('delete from public.place_photos; delete from public.places;');
});

test("an event card shows its place's photo of what the event is, in season, taking turns (event-photos 07)", async () => {
  await reset();
  // Fixed photo ids here and fixed Event ids below: an Event's turn is md5(Event id || photo id),
  // and with random ids all 8 fall Events picked one photo about 1 run in 128 (CI run 41114834248).
  await db.exec(`delete from public.place_photos; delete from public.places;
    insert into public.place_photos (id, entry_id, url, source_url, position, kind, status, width, height, subjects, seasons, description)
    overriding system value values
      (701, 'arena', 'https://x/cover.webp', 'https://arena.org/', 0, 'photo', 'live', 1600, 1067, '{}', '{}', null),
      (702, 'arena', 'https://x/hockey-a.webp', 'https://arena.org/g', 1, 'scene', 'live', 1600, 1067, '{hockey}', '{}', 'Hockey game in play'),
      (703, 'arena', 'https://x/hockey-b.webp', 'https://arena.org/g', 2, 'scene', 'live', 1600, 1067, '{hockey}', '{}', 'Fans cheering a goal'),
      (704, 'arena', 'https://x/hockey-snow.webp', 'https://arena.org/g', 3, 'scene', 'live', 1600, 1067, '{hockey}', '{winter}', 'Pond hockey in the snow'),
      (705, 'arena', 'https://x/hoops-fall.webp', 'https://arena.org/g', 4, 'scene', 'live', 1600, 1067, '{basketball}', '{fall}', 'Game in the fall'),
      (706, 'arena', 'https://x/hockey-gone.webp', 'https://arena.org/g', 0, 'scene', 'retired', 1600, 1067, '{hockey}', '{}', 'Taken down');`);
  const subject = async (t, s, c) => (await db.query('select private.event_subject($1, $2, $3) as s', [t, s, c])).rows[0].s;
  assert.equal(await subject('Sauna, Yoga, Ice Bath, Cider', null, 'health'), 'sauna', 'the same list as scenes.py');
  assert.equal(await subject('Cathedral vs Foley · JV', 'Boys Basketball', 'watch_sports'), 'basketball');
  assert.equal(await subject('The Nolan Lecture', null, 'faith'), 'talk');
  assert.equal(await subject('Central Lakes Jazz Festival', null, 'live_music'), 'band');
  assert.equal(await subject('Organic Gardening Workshop', null, null), 'talk', 'organic is no organ: \\y is a word edge');
  assert.equal(await subject('7th Grade', null, 'watch_sports'), 'sports');
  assert.equal(await subject('Fall Picture Retakes', null, null), 'place');
  assert.equal(await subject('Varsity Jazz', null, 'art_theater'), 'dance', "a dance team's jazz meet is dance, not band");
  assert.equal(await subject('Conference Kick', null, 'art_theater'), 'dance');
  assert.equal(await subject('Fare for All', null, 'markets'), 'market', 'food boxes, not a dinner');
  const season = async (d) => (await db.query('select private.season_of($1::date) as s', [d])).rows[0].s;
  assert.deepEqual([await season('2026-11-30'), await season('2026-12-01'), await season('2027-02-28')], ['fall', 'winter', 'winter']);

  const add = async (title, date, sport = null, id = null) => (await db.query(
    `insert into public.club_events (status, id, title, event_date, sport, category, source_name, place_entry_id)
     values ('approved', coalesce($4::uuid, gen_random_uuid()), $1, $2, $3, 'watch_sports', 'Arena', 'arena') returning id`,
    [title, date, sport, id])).rows[0].id;
  const pic = async (id) => (await db.query('select public.event_picture($1) as p', [id])).rows[0].p;
  const winter = await pic(await add('Hockey vs Foley', '2026-12-10', 'Boys Hockey'));
  assert.equal(winter.url, 'https://x/hockey-snow.webp', "a photo made for the event's season before one for any");
  assert.equal(winter.credit, null);
  assert.equal(winter.site, 'https://arena.org/g', 'credited to its page like a place photo');
  assert.deepEqual(winter.more.map((m) => m.url), ['https://x/cover.webp'], "the Event page's more: the place's photos, no scenes");
  const fall = [];
  for (const [i, d] of ['2026-11-02', '2026-11-03', '2026-11-04', '2026-11-05', '2026-11-06', '2026-11-07', '2026-11-08', '2026-11-09'].entries())
    fall.push((await pic(await add(`Hockey vs ${d}`, d, null, `00000000-0000-0000-0007-00000000000${i + 1}`))).url);
  assert.deepEqual([...new Set(fall)].sort(), ['https://x/hockey-a.webp', 'https://x/hockey-b.webp'],
                   'out of season the any-season photos take turns, never the snow one nor a retired one');
  assert.equal((await pic(await add('Hoops vs Albany', '2026-12-12', 'Girls Basketball'))).url, 'https://x/cover.webp',
               'a fall photo never shows in winter: the place picture instead');
  assert.equal((await pic(await add('Fall Picture Retakes', '2026-11-02'))).url, 'https://x/cover.webp', 'no subject: the place picture');
  assert.equal((await db.query("select public.place_picture('arena') as p")).rows[0].p.url, 'https://x/cover.webp',
               'a scene is never the place cover');
  assert.equal(await pic('00000000-0000-0000-0000-000000000000'), null);

  await db.exec(`delete from public.club_events;
                  insert into public.club_events (status, title, event_date, sport, category, source_name, place_entry_id, created_at)
                  values ('approved', 'Hockey vs Sartell', '2026-10-09', 'Boys Hockey', 'watch_sports', 'Arena', 'arena', '2026-09-01 12:00-05')`);
  await db.exec('set role anon');
  const { rows } = await db.query(`select title, place_picture
    from public.flat_town_feed(('2026-10-08 12:00'::timestamp at time zone 'America/Chicago'))`);
  await db.exec('reset role');
  assert.ok(['https://x/hockey-a.webp', 'https://x/hockey-b.webp'].includes(rows[0].place_picture.url),
            'the Town feed card carries the scene, signed out too');
  await db.exec('delete from public.place_photos; delete from public.places;');
});

test("an exhibit whose title names nothing never shows another show's scene (event-photos 26)", async () => {
  await reset();
  await db.exec(`delete from public.place_photos; delete from public.places;
    insert into public.place_photos (id, entry_id, url, source_url, position, kind, status, width, height, subjects, seasons, description)
    overriding system value values
      (801, 'campus', 'https://x/campus.webp', 'https://campus.edu/', 0, 'photo', 'live', 1600, 1067, '{}', '{}', null),
      (802, 'campus', 'https://x/play.webp', 'https://campus.edu/t', 1, 'scene', 'live', 1600, 1067, '{theater}', '{}', 'A play on stage');`);
  const subject = async (...a) => (await db.query('select private.event_subject($1, $2, $3, $4, $5) as s', a)).rows[0].s;
  assert.equal(await subject('Bréagán', null, 'art_theater', null, 'Alice R. Rogers and Target Galleries'), 'art-gallery', 'its place says gallery');
  assert.equal(await subject('Reflection', null, 'art_theater', 'The senior art show opens', null), 'art-gallery', 'its About says art show');
  assert.equal(await subject('Artist Talk', null, 'art_theater', null, 'Gorecki Gallery'), 'talk', "the title's own subject wins");
  assert.equal(await subject('Bréagán', null, 'art_theater', null, null), 'theater', 'nothing says exhibit: its category');
  const add = async (title, location) => (await db.query(
    `insert into public.club_events (status, title, event_date, category, location, source_name, place_entry_id)
     values ('approved', $1, '2026-12-01', 'art_theater', $2, 'Campus', 'campus') returning id`, [title, location])).rows[0].id;
  const pic = async (id) => (await db.query('select public.event_picture($1) as p', [id])).rows[0].p;
  assert.equal((await pic(await add('Bréagán', 'Alice R. Rogers and Target Galleries'))).url, 'https://x/campus.webp',
               "an exhibit falls through to its place's picture, never the play");
  assert.equal((await pic(await add('Winter Showcase', 'Escher Auditorium'))).url, 'https://x/play.webp', 'a show still gets the play');
  await db.exec('delete from public.place_photos; delete from public.places;');
});

test('event_picture says a flyer shows whole, and never of anything else (event-photos 16)', async () => {
  await reset();
  await db.exec(`delete from public.place_photos; delete from public.places;
    insert into public.place_photos (entry_id, url, source_url, position, kind, status, width, height, subjects, seasons, whole) values
      ('hall', 'https://x/cover.webp', 'https://hall.org/', 0, 'photo', 'live', 1600, 1067, '{}', '{}', false),
      ('hall', 'https://x/poster.webp', 'https://hall.org/t', 1, 'scene', 'live', 1600, 960, '{theater}', '{}', true),
      ('shed', 'https://x/cover2.webp', 'https://shed.org/', 0, 'photo', 'live', 1600, 1067, '{}', '{}', false),
      ('shed', 'https://x/stage.webp', 'https://shed.org/t', 1, 'scene', 'live', 1600, 1067, '{theater}', '{}', false);`);
  const add = async (title, entry) => (await db.query(
    `insert into public.club_events (status, title, event_date, category, source_name, place_entry_id, created_at)
     values ('approved', $1, '2026-10-09', 'volunteering', 'Hall', $2, '2026-09-01 12:00-05') returning id`, [title, entry])).rows[0].id;
  const pic = async (id) => (await db.query('select public.event_picture($1) as p', [id])).rows[0].p;
  const own = async (id, kind, entry, whole) => db.query(
    `insert into public.place_photos (entry_id, event_id, url, source_url, kind, status, width, height, subjects, seasons, whole)
     values ($1, $2, 'https://x/' || $3 || '.webp', 'https://hall.org/e', $3, 'live', 1080, 1080, '{}', '{}', $4)`, [entry, id, kind, whole]);

  const markedScene = await pic(await add('The Spring Play', 'hall'));
  assert.equal(markedScene.url, 'https://x/poster.webp');
  assert.equal(markedScene.whole, true, 'a marked scene');
  assert.equal((await pic(await add('The Fall Play', 'shed'))).whole, undefined, 'a scene not marked says nothing');
  assert.equal((await pic(await add('Annual meeting', 'hall'))).whole, undefined, "a place's cover says nothing");

  const markedOwn = await add('Winter Gala', 'shed');
  await own(markedOwn, 'event', 'shed', true);
  assert.equal((await pic(markedOwn)).whole, true, "an Event's own graphic, marked");
  const plainOwn = await add('Bake sale', 'shed');
  await own(plainOwn, 'event', 'shed', false);
  assert.equal((await pic(plainOwn)).whole, undefined, "an Event's own photo says nothing");
  const flyer = await add('Music Bingo', 'shed');
  await own(flyer, 'flyer', 'shed', false);
  const asFlyer = await pic(flyer);
  assert.equal(asFlyer.url, 'https://x/flyer.webp');
  assert.equal(asFlyer.whole, true, 'kind flyer is always whole');
  assert.deepEqual(asFlyer.more.map((m) => m.url), ['https://x/cover2.webp'], "the Event page's next photos are the place's");
});

test("event_picture says when it is only the place's cover, and never of a photo of the Event (town-feed 40)", async () => {
  await reset();
  await db.exec(`delete from public.place_photos; delete from public.places;
    insert into public.place_photos (entry_id, url, source_url, position, kind, status, width, height, subjects, seasons) values
      ('hall', 'https://x/cover.webp', 'https://hall.org/', 0, 'photo', 'live', 1600, 1067, '{}', '{}'),
      ('hall', 'https://x/more.webp', 'https://hall.org/', 1, 'photo', 'live', 1600, 1067, '{}', '{}'),
      ('hall', 'https://x/stage.webp', 'https://hall.org/t', 2, 'scene', 'live', 1600, 1067, '{theater}', '{}'),
      ('shop', 'https://x/logo.webp', 'https://shop.org/', 0, 'logo', 'live', null, null, '{}', '{}');`);
  const add = async (title, entry) => (await db.query(
    `insert into public.club_events (status, title, event_date, category, source_name, place_entry_id, created_at)
     values ('approved', $1, '2026-10-09', 'volunteering', 'Hall', $2, '2026-09-01 12:00-05') returning id`, [title, entry])).rows[0].id;
  const pic = async (id) => (await db.query('select public.event_picture($1) as p', [id])).rows[0].p;

  const onCover = await pic(await add('Annual meeting', 'hall'));
  assert.equal(onCover.url, 'https://x/cover.webp');
  assert.equal(onCover.kind, 'photo', 'a build from before this still draws it');
  assert.equal(onCover.cover, true);
  assert.deepEqual(onCover.more.map((m) => m.url), ['https://x/more.webp'], "the Event page keeps the place's photos");
  assert.equal(onCover.logo, undefined, 'no logo, none said');

  // A cover brings its place's logo, for the small card (town-feed 102), signed out too.
  await db.exec(`insert into public.place_photos (entry_id, url, source_url, position, kind, status) values
      ('bar', 'https://x/bar.webp', 'https://bar.org/', 1, 'photo', 'live'),
      ('bar', 'https://x/bar-logo.webp', 'https://bar.org/', 0, 'logo', 'live');`);
  const band = await add('A band', 'bar');
  await db.exec('set role anon');
  const withLogo = await pic(band);
  await db.exec('reset role');
  assert.deepEqual([withLogo.url, withLogo.cover, withLogo.logo.url, withLogo.logo.kind],
                   ['https://x/bar.webp', true, 'https://x/bar-logo.webp', 'logo'], 'the photo as before, and the logo beside it');

  const scene = await pic(await add('The Fall Play', 'hall'));
  assert.equal(scene.url, 'https://x/stage.webp');
  assert.equal(scene.cover, undefined, 'a scene is of the Event');

  const own = await add('Annual meeting two', 'hall');
  await db.query(`insert into public.place_photos (entry_id, url, source_url, kind, status, event_id, width, height)
                  values ('hall', 'https://x/own.webp', 'https://hall.org/e', 'event', 'live', $1, 1600, 1067)`, [own]);
  assert.equal((await pic(own)).cover, undefined, "the Event's own photo is of the Event");

  const flyer = await add('Annual meeting three', 'hall');
  await db.query(`insert into public.place_photos (entry_id, url, source_url, kind, status, event_id, width, height)
                  values ('hall', 'https://x/flyer.webp', 'https://hall.org/f', 'flyer', 'live', $1, 1600, 1067)`, [flyer]);
  assert.equal((await pic(flyer)).cover, undefined, 'its flyer is of the Event');

  const logo = await pic(await add('Sale', 'shop'));
  assert.equal(logo.kind, 'logo');
  assert.equal(logo.cover, undefined, 'a logo is the white card already');
  assert.equal(await pic(await add('Somewhere', 'nowhere')), null);
  await db.exec('delete from public.place_photos; delete from public.places;');
});

test("an Event's own photo shows before any scene, credited, and is never its place's cover (event-photos 09)", async () => {
  await reset();
  await db.exec(`delete from public.place_photos; delete from public.places;
    insert into public.place_photos (entry_id, url, source_url, position, kind, status, width, height, subjects, seasons) values
      ('prep', 'https://x/prep.webp', 'https://sjprep.net/', 0, 'photo', 'live', 1600, 1067, '{}', '{}'),
      ('prep', 'https://x/stage.webp', 'https://sjprep.net/t', 1, 'scene', 'live', 1600, 1067, '{theater}', '{}');`);
  const add = async (title) => (await db.query(
    `insert into public.club_events (status, title, event_date, category, source_name, place_entry_id, created_at)
     values ('approved', $1, '2026-10-09', 'art_theater', 'Saint John''s Prep', 'prep', '2026-09-01 12:00-05') returning id`, [title])).rows[0].id;
  const own = (event, url, status = 'live', kind = 'event') => db.query(
    `insert into public.place_photos (entry_id, url, source_url, kind, status, event_id, credit, width, height)
     values ('prep', $2, 'https://www.facebook.com/SaintJohnsPrepMN/posts/1', $4, $3, $1, 'Saint John''s Prep', 1536, 2048)`,
    [event, url, status, kind]);
  const pic = async (id) => (await db.query('select public.event_picture($1) as p', [id])).rows[0].p;
  const fall = await add('Fall Play');
  const spring = await add('Spring Play');
  await own(fall, 'https://x/cast.webp');

  const p = await pic(fall);
  assert.deepEqual([p.url, p.credit, p.site, p.w, p.h], ['https://x/cast.webp', "Saint John's Prep",
    'https://www.facebook.com/SaintJohnsPrepMN/posts/1', 1536, 2048], 'its own photo before the scene, credited to its post');
  assert.deepEqual(p.more.map((m) => m.url), ['https://x/prep.webp'], "the Event page's more: the place's photos");
  assert.equal((await pic(spring)).url, 'https://x/stage.webp', "another Event never shows this one's photo");
  assert.equal((await db.query("select public.place_picture('prep') as p")).rows[0].p.url, 'https://x/prep.webp',
               "an Event's photo is never the place's cover, though it takes the cover's position");
  await assert.rejects(own(fall, 'https://x/second.webp'), /place_photos_one_per_piece/, 'one live photo per Event at one place in its set');
  await assert.rejects(own(null, 'https://x/loose.webp'), /place_photos_event_kind/, "an Event's photo names its Event");
  await assert.rejects(own(spring, 'https://x/scene.webp', 'live', 'scene'), /place_photos_event_kind/, 'a scene names none');

  await db.exec('set role anon');
  const { rows } = await db.query(`select title, place_picture
    from public.flat_town_feed(('2026-10-08 12:00'::timestamp at time zone 'America/Chicago')) order by title`);
  await db.exec('reset role');
  assert.deepEqual(rows.map((r) => [r.title, r.place_picture.url]),
                   [['Fall Play', 'https://x/cast.webp'], ['Spring Play', 'https://x/stage.webp']], 'the Town feed card, signed out too');

  await db.query("update public.place_photos set status = 'retired' where event_id = $1", [fall]);
  assert.equal((await pic(fall)).url, 'https://x/stage.webp', 'taken down on request: the scene again');
  await db.query('delete from public.club_events where id = $1', [fall]);
  assert.equal((await db.query('select count(*)::int as n from public.place_photos where event_id is not null')).rows[0].n, 0,
               'an Event deleted takes its photo with it');
  await db.exec('delete from public.place_photos; delete from public.places;');
});

test("an Event's own flyer shows after the scene of what it is, before its place's photo (Jesse, 2026-11-02)", async () => {
  await reset();
  await db.exec(`delete from public.place_photos; delete from public.places;
    insert into public.place_photos (entry_id, url, source_url, position, kind, status, width, height, subjects, seasons) values
      ('bakery', 'https://x/pastry.webp', 'https://bakery.example/', 0, 'photo', 'live', 1307, 1600, '{}', '{}'),
      ('bakery', 'https://x/tasting.webp', 'https://bakery.example/t', 1, 'scene', 'live', 1600, 1067, '{talk}', '{}');`);
  const add = async (title) => (await db.query(
    `insert into public.club_events (status, title, event_date, category, source_name, place_entry_id, created_at)
     values ('approved', $1, '2026-10-09', 'dining', 'Bakery', 'bakery', '2026-09-01 12:00-05') returning id`, [title])).rows[0].id;
  const flyer = (event) => db.query(
    `insert into public.place_photos (entry_id, url, source_url, kind, status, event_id, credit, width, height)
     values ('bakery', 'https://x/flyer.webp', 'https://www.facebook.com/bakery/posts/1', 'flyer', 'live', $1, 'Bakery', 1080, 1080)`,
    [event]);
  const pic = async (id) => (await db.query('select public.event_picture($1) as p', [id])).rows[0].p;
  const pizza = await add('Pizza night');
  const talk = await add('Bread baking workshop');
  await flyer(pizza);
  await flyer(talk);

  const p = await pic(pizza);
  assert.deepEqual([p.url, p.credit, p.site], ['https://x/flyer.webp', 'Bakery', 'https://www.facebook.com/bakery/posts/1'],
                   'no scene fits: its own flyer, credited to its post, not the pastry photo');
  assert.deepEqual(p.more.map((m) => m.url), ['https://x/pastry.webp'], "the Event page's more: the place's photos");
  assert.equal((await pic(talk)).url, 'https://x/tasting.webp', 'a scene of what it is beats its flyer');
  assert.equal((await db.query("select public.place_picture('bakery') as p")).rows[0].p.url, 'https://x/pastry.webp',
               "a flyer is never the place's cover");
  await assert.rejects(flyer(pizza), /place_photos_one_per_event/, 'one live picture per Event, flyer or photo');
  await assert.rejects(db.query(`insert into public.place_photos (entry_id, url, source_url, kind, status) values
    ('bakery', 'https://x/loose.webp', 'https://bakery.example/', 'flyer', 'live')`), /place_photos_event_kind/, 'a flyer names its Event');
  await db.exec('delete from public.place_photos; delete from public.places;');
});

test("one flyer with many Events: each its own photo, its flyer a swipe away (town-feed 59)", async () => {
  await reset();
  await db.exec(`delete from public.place_photos; delete from public.places;
    insert into public.place_photos (entry_id, url, source_url, position, kind, status, width, height, subjects, seasons) values
      ('bar', 'https://x/bar.webp', 'https://bar.example/', 0, 'photo', 'live', 1600, 1067, '{}', '{}');`);
  const add = async (title) => (await db.query(
    `insert into public.club_events (status, title, event_date, category, source_name, place_entry_id, created_at)
     values ('approved', $1, '2026-10-09', 'dining', 'Bar', 'bar', '2026-09-01 12:00-05') returning id`, [title])).rows[0].id;
  const put = (event, url, kind) => db.query(
    `insert into public.place_photos (entry_id, url, source_url, kind, status, event_id, credit, width, height)
     values ('bar', $2, 'https://www.instagram.com/p/1/', $3, 'live', $1, 'Bar', 1217, 1568)`, [event, url, kind]);
  const pic = async (id) => (await db.query('select public.event_picture($1) as p', [id])).rows[0].p;
  const memorial = await add('Memorial Liver Feed');
  const market = await add("Crafter's Market");
  const santa = await add('Santa Visits');
  const santa2 = await add('Santa Visits');
  for (const e of [memorial, market]) await put(e, 'https://x/month.webp', 'flyer');
  for (const e of [santa, santa2]) await put(e, 'https://x/santa.webp', 'flyer');
  await put(memorial, 'https://x/parade.webp', 'event');

  const m = await pic(memorial);
  assert.equal(m.url, 'https://x/parade.webp', 'its own photo first, beside its flyer');
  assert.deepEqual([m.flyer.url, m.flyer.whole, m.flyer.w, m.flyer.credit], ['https://x/month.webp', true, 1217, 'Bar'],
                   'the flyer comes along, whole, to swipe to');
  assert.equal(m.lineup, true, 'the flyer lists another Event: part of a lineup');
  const k = await pic(market);
  assert.equal(k.url, 'https://x/month.webp', 'no own photo: the flyer, as before');
  assert.equal(k.flyer, undefined, 'never the flyer twice');
  assert.equal(k.lineup, true, 'still part of the lineup');
  assert.equal((await pic(santa)).lineup, undefined, 'one series on its own flyer is no lineup');
  await db.query("update public.club_events set status = 'rejected' where id = $1", [market]);
  assert.equal((await pic(memorial)).lineup, undefined, "a hidden Event on the flyer makes no lineup");
  await assert.rejects(put(memorial, 'https://x/second.webp', 'event'), /place_photos_one_per_piece/,
                       'one live photo per place in its set');
  await db.exec('delete from public.place_photos; delete from public.places;');
});

test("an exhibit's pieces: the first leads its card, the rest follow in order, then its flyer (event-photos 25)", async () => {
  await reset();
  await db.exec('delete from public.place_photos; delete from public.places;');
  const show = (await db.query(
    `insert into public.club_events (status, title, event_date, category, source_name, place_entry_id, created_at)
     values ('approved', 'Bréagán', '2026-11-03', 'arts', 'Campus', 'sju', '2026-09-01 12:00-05') returning id`)).rows[0].id;
  const put = (url, position, kind = 'event', status = 'live', credit = null) => db.query(
    `insert into public.place_photos (entry_id, url, source_url, kind, status, event_id, position, credit, width, height)
     values ('sju', $1, 'https://gallery.example/show', $3, $4, $2, $5, $6, 1600, 1067) returning id`,
    [url, show, kind, status, position, credit]);
  const pic = async () => (await db.query('select public.event_picture($1) as p', [show])).rows[0].p;

  await put('https://x/horse.webp', 0);
  let p = await pic();
  assert.equal(p.url, 'https://x/horse.webp');
  assert.equal(p.pieces, undefined, 'one picture: no set');
  assert.equal(p.own, undefined, 'its row id stays inside');
  await put('https://x/hands.webp', 2);
  await put('https://x/coat.webp', 1, 'event', 'live', 'Chloe Briggs');
  await put('https://x/old.webp', 3, 'event', 'retired');
  await put('https://x/flyer.webp', 0, 'flyer');
  p = await pic();
  assert.equal(p.url, 'https://x/horse.webp', 'the first by position leads the card');
  assert.deepEqual(p.pieces.map((x) => x.url), ['https://x/coat.webp', 'https://x/hands.webp'], 'the rest in order, live only');
  assert.deepEqual([p.pieces[0].credit, p.pieces[0].w, p.pieces[0].kind], ['Chloe Briggs', 1600, 'photo'], 'each with its credit');
  assert.equal(p.flyer.url, 'https://x/flyer.webp', 'its flyer still comes along, last');
  for (let n = 4; n < 16; n++) await put(`https://x/piece-${n}.webp`, n);
  assert.equal((await pic()).pieces.length, 9, 'ten at most with the one leading');
  await assert.rejects(put('https://x/again.webp', 1), /place_photos_one_per_piece/, 'one live photo per place in the set');
  await assert.rejects(put('https://x/flyer-2.webp', 1, 'flyer'), /place_photos_one_per_event/, 'still one live flyer');
  await db.exec('delete from public.place_photos;');
});

test('a Christmas photo shows on a holiday event from November 1, on any from December 1 to January 6 (event-photos 07)', async () => {
  await reset();
  await db.exec(`delete from public.place_photos;
    insert into public.place_photos (entry_id, url, source_url, position, kind, status, subjects, seasons) values
      ('shop', 'https://x/cover.webp', 'https://shop.com/', 0, 'photo', 'live', '{}', '{}'),
      ('shop', 'https://x/sweaters.webp', 'https://shop.com/', 1, 'scene', 'live', '{shopping}', '{christmas}'),
      ('shop', 'https://x/racks.webp', 'https://shop.com/', 2, 'scene', 'live', '{shopping}', '{}');`);
  const pic = async (title, date) => (await db.query('select public.event_picture($1) as p', [(await db.query(
    `insert into public.club_events (status, title, event_date, source_name, place_entry_id) values ('approved', $1, $2, 'Shop', 'shop')
     returning id`, [title, date])).rows[0].id])).rows[0].p.url;
  assert.equal(await pic('Boo-tique Bash', '2026-10-28'), 'https://x/racks.webp', 'never on a Halloween party');
  assert.equal(await pic('Black Friday', '2026-11-27'), 'https://x/sweaters.webp', 'a holiday event in November: it goes first');
  assert.equal(await pic('Open House', '2026-11-08'), 'https://x/racks.webp', 'not on any November event');
  assert.equal(await pic('Open House', '2026-12-03'), 'https://x/sweaters.webp', 'on any event in December');
  assert.equal(await pic('Pink Friday', '2027-01-06'), 'https://x/sweaters.webp');
  assert.equal(await pic('Black Friday', '2027-01-07'), 'https://x/racks.webp', 'gone after Epiphany');
  await db.exec('delete from public.place_photos;');
});

test("a girls' game never shows a boys' photo, nor the other way (event-photos 07, round 2)", async () => {
  await reset();
  await db.exec(`delete from public.place_photos;
    insert into public.place_photos (entry_id, url, source_url, position, kind, status, subjects, seasons) values
      ('gym', 'https://x/cover.webp', 'https://gym.org/', 0, 'photo', 'live', '{}', '{}'),
      ('gym', 'https://x/boys.webp', 'https://gym.org/', 1, 'scene', 'live', '{basketball,boys}', '{}');`);
  const pic = async (title, sport) => (await db.query('select public.event_picture($1) as p', [(await db.query(
    `insert into public.club_events (status, title, event_date, sport, source_name, place_entry_id) values ('approved', $1, '2026-12-10', $2, 'Gym', 'gym')
     returning id`, [title, sport])).rows[0].id])).rows[0].p.url;
  assert.equal(await pic('Sartell vs Forestview · 7th Grade', 'Girls Basketball'), 'https://x/cover.webp', "a girls' game: the place's picture");
  assert.equal(await pic("Women's Basketball vs Bethel", null), 'https://x/cover.webp', 'women is girls, though it holds "men"');
  assert.equal(await pic('Sartell vs Foley', 'Boys Basketball'), 'https://x/boys.webp');
  assert.equal(await pic('Basketball Tournament', null), 'https://x/boys.webp', 'a game naming neither takes either');
  assert.equal(await pic('CSB Basketball Home Opener', null), 'https://x/cover.webp', "CSB's teams are women's");
  assert.equal(await pic('SJU Basketball', null), 'https://x/boys.webp', "SJU's are men's");
  assert.equal(await pic('CSB/SJU Basketball Night', null), 'https://x/boys.webp', 'naming both names neither');
  await db.exec('delete from public.place_photos;');
});

test('each event carries its own description, for the Event page\'s About', async () => {
  await reset();
  const fair = await add('Fall fair', '2026-10-09');
  await add('Council meeting', '2026-10-09', { description: null });
  await db.query(`update public.club_events set description = 'Apple cider and a hay ride.' where id = $1`, [fair]);
  await db.exec('set role anon');
  const { rows } = await db.query(`select title, description
    from public.flat_town_feed(('2026-10-08 12:00'::timestamp at time zone 'America/Chicago')) order by title`);
  await db.exec('reset role');
  assert.deepEqual(rows.map((r) => [r.title, r.description]),
                   [['Council meeting', null], ['Fall fair', 'Apple cider and a hay ride.']]);
});

test('each found event carries the page it was found on, for the Event page\'s link (2026-10-27)', async () => {
  await reset();
  const found = await add('Stitch and Sip', '2026-10-09');
  await add('Council meeting', '2026-10-09');
  await db.query(`update public.club_events set source_url = 'https://www.milkandhoneyciders.com/events' where id = $1`, [found]);
  await db.exec('set role anon');
  const { rows } = await db.query(`select title, kind, source_url
    from public.flat_town_feed(('2026-10-08 12:00'::timestamp at time zone 'America/Chicago')) order by title`);
  await db.exec('reset role');
  assert.deepEqual(rows.map((r) => [r.title, r.kind, r.source_url]),
                   [['Council meeting', 'event', null], ['Stitch and Sip', 'event', 'https://www.milkandhoneyciders.com/events']]);
});

test('each event says what it is in a few words, and the Event of the day says it too (event-card 05)', async () => {
  await reset();
  const talk = await add('Rev. Daniel Groody: Koch Chair Lecture', '2026-10-09', { start_time: '7 PM' });
  await add('Fall fair', '2026-10-09', { start_time: '10 AM' });
  await db.query(`update public.club_events set what = 'Lecture' where id = $1`, [talk]);
  await assert.rejects(db.query(`update public.club_events set what = '  ' where id = $1`, [talk]), 'no blank words');
  await assert.rejects(db.query(`update public.club_events set what = 'A very long way to say a lecture' where id = $1`, [talk]),
                       'one to three words, 24 characters at most');
  await db.exec('set role anon');
  const { rows } = await db.query(`select title, what
    from public.flat_town_feed(('2026-10-08 12:00'::timestamp at time zone 'America/Chicago')) order by title`);
  assert.deepEqual(rows.map((r) => [r.title, r.what]), [['Fall fair', null], ['Rev. Daniel Groody: Koch Chair Lecture', 'Lecture']]);
  const day = (await db.query(`select title, what, game
    from public.flat_event_of_the_day(('2026-10-09 18:00'::timestamp at time zone 'America/Chicago'))`)).rows;
  await db.exec('reset role');
  assert.deepEqual(day.map((r) => [r.title, r.what, r.game?.final ?? null]), [['Rev. Daniel Groody: Koch Chair Lecture', 'Lecture', null]]);
});

// Both at importance 4, so each says Big (game-card 48).
test('a game carries its sport, special night and both teams, the host first; any other Event none', async () => {
  await reset();
  const game = await add('SJU Football vs Concordia: Homecoming', '2026-10-09');
  const unseen = await add('Albany Volleyball vs Foley', '2026-10-09');
  await add('Fall fair', '2026-10-09');
  await db.exec(`insert into public.teams (id, name, short_name, logo_url, color) values
    ('saint-johns', 'Saint John''s', 'Saint John''s', 'https://x/sju.png', '#C20430'),
    ('concordia', 'Concordia', 'Concordia', null, null)`);
  await db.query(`update public.club_events set importance = 4, sport = 'Football', team_ids = array['saint-johns', 'concordia'],
    occasion = 'Homecoming' where id = $1`, [game]);
  // A team the writer named but no row yet (it always adds one): its id stands in for its name.
  await db.query(`update public.club_events set importance = 4, sport = 'Volleyball', team_ids = array['albany', 'foley'] where id = $1`,
                 [unseen]);
  await db.exec('set role anon');
  const { rows } = await db.query(`select title, game
    from public.flat_town_feed(('2026-10-08 12:00'::timestamp at time zone 'America/Chicago')) order by title`);
  await db.exec('reset role');
  // A team with a row carries its uuid (hello-drop 03); one with none, null. The uuid is random.
  const sju = rows.find((r) => r.title.startsWith('SJU')).game.teams[0];
  assert.match(sju.id, /^[0-9a-f-]{36}$/);
  const games = rows.map((r) => [r.title, r.game && { ...r.game, teams: r.game.teams.map(({ id, ...t }) => t) }]);
  assert.deepEqual(games, [
    ['Albany Volleyball vs Foley', { sport: 'Volleyball', occasion: null, teams: [
      { name: 'albany', short: 'albany', logo: null, color: null, local: false, colors: null, nickname: null, town: null },
      { name: 'foley', short: 'foley', logo: null, color: null, local: false, colors: null, nickname: null, town: null }], final: null, live: null, plays: null, big: true }],
    ['Fall fair', null],
    ['SJU Football vs Concordia: Homecoming', { sport: 'Football', occasion: 'Homecoming', teams: [
      { name: "Saint John's", short: "Saint John's", logo: 'https://x/sju.png', color: '#C20430', local: false, colors: null, nickname: null, town: null },
      { name: 'Concordia', short: 'Concordia', logo: null, color: null, local: false, colors: null, nickname: null, town: null }], final: null, live: null, plays: null, big: true }]]);
});

test("a game's final rides its game, host first, and keeps its card a day past the game", async () => {
  await reset();
  const game = await add('Sartell Girls Soccer vs Sauk Rapids-Rice', '2026-10-06', { start_time: '5 PM' });
  await add('Fall fair', '2026-10-07');
  await db.query(`update public.club_events set importance = 4, sport = 'Girls Soccer', team_ids = array['sartell', 'sauk-rapids-rice']
    where id = $1`, [game]);
  const at = async (t) => (await db.query(`select title, game, leaves_at, reason, reason_name
    from public.flat_town_feed(($1::timestamp at time zone 'America/Chicago')) order by title`, [t])).rows;
  // A game runs three hours, not two (Jesse at Check-in 2): on at 7:59, gone at 8 PM with no final yet.
  assert.deepEqual((await at('2026-10-06 19:59')).map((r) => r.title), ['Fall fair', 'Sartell Girls Soccer vs Sauk Rapids-Rice']);
  assert.deepEqual((await at('2026-10-06 20:30')).map((r) => r.title), ['Fall fair']);
  await db.query(`update public.club_events set final_score = array[6, 0] where id = $1`, [game]);
  const [row] = (await at('2026-10-06 20:30')).filter((r) => r.game);
  assert.deepEqual(row.game.final, [6, 0], 'in team_ids order, the host first');
  assert.deepEqual([row.reason, row.reason_name], ['final', null], 'its menu says Final score, not Happening today');
  assert.equal(row.leaves_at.toISOString(), '2026-10-08T01:00:00.000Z', 'a day past its 8 PM end');
  assert.deepEqual((await at('2026-10-07 19:59')).map((r) => r.title), ['Fall fair', 'Sartell Girls Soccer vs Sauk Rapids-Rice']);
  assert.deepEqual((await at('2026-10-07 20:01')).map((r) => r.title), ['Fall fair']);
  await assert.rejects(db.query(`update public.club_events set final_score = array[1] where id = $1`, [game]),
                       /club_events_final_score_pair/, 'two scores or none');
});

test("a back-to-back's next game takes the card from the last one's final the next day (game-card 24)", async () => {
  await reset();
  // CSB vs Lake Forest hockey, Friday 7 PM (4-1) and Saturday 2 PM, 2026-11-06 and 07.
  const title = 'Sartell Hockey vs Sauk Rapids-Rice';
  const fri = await add(title, '2026-10-09', { start_time: '7 PM' });
  const sat = await add(title, '2026-10-10', { start_time: '2 PM' });
  await db.query(`update public.club_events set importance = 4, sport = 'Hockey', team_ids = array['sartell', 'sauk-rapids-rice']
    where id = any($1)`, [[fri, sat]]);
  await db.query(`update public.club_events set final_score = array[4, 1] where id = $1`, [fri]);
  const at = async (t) => (await db.query(`select event_date, game from public.flat_town_feed(
    ($1::timestamp at time zone 'America/Chicago')) where title = $2`, [t, title])).rows
    .map((r) => [r.event_date.toISOString().slice(0, 10), r.game.final]);
  assert.deepEqual(await at('2026-10-09 22:30'), [['2026-10-09', [4, 1]]], "Friday night: Friday's final");
  assert.deepEqual(await at('2026-10-10 09:00'), [['2026-10-10', null]], "Saturday: Saturday's game");
  await db.query(`update public.club_events set live_score = '{"score": [1, 0]}' where id = $1`, [sat]);
  assert.deepEqual(await at('2026-10-10 14:30'), [['2026-10-10', null]], "Saturday's game while it's on");
  await db.query(`update public.club_events set final_score = array[2, 2] where id = $1`, [sat]);
  assert.deepEqual(await at('2026-10-10 18:00'), [['2026-10-10', [2, 2]]], "Saturday's final");
});

// The readers private.read_finals uses (20261021120000_game_finals.sql), on the sources' own JSON.
const schedules = JSON.parse(readFileSync(join(here, '..', '..', 'sources', 'scripts', 'samples', 'mshsl-schedules.json'), 'utf8'));
const csbHamline = JSON.parse(readFileSync(join(here, 'sidearm-csb-wsoc.json'), 'utf8'));
const leagueFinal = async (rows, uid, day, teams) => (await db.query(
  'select private.league_final($1::jsonb, $2, $3::date, $4::text[]) as f', [JSON.stringify(rows), uid, day, teams])).rows[0].f;
const sidearmFinal = async (file, day, host) => (await db.query(
  'select private.sidearm_final($1::jsonb, $2::date, $3) as f', [JSON.stringify(file), day, host])).rows[0].f;

test("a high school final is read from its lister's schedule: its row that day, the score its W, L or T agrees with", async () => {
  const sartell = schedules.sartell;
  // Sartell 6-0 Sauk Rapids-Rice girls soccer, Oct 6: Sartell's own row, Sartell the host.
  assert.deepEqual(await leagueFinal(sartell, 'mshsl:142:sartell|sauk rapids-rice:2', '2026-10-06',
                                     ['sartell', 'sauk-rapids-rice']), [6, 0]);
  // A loss: Sartell 0-2 Bemidji. The same row with Bemidji the host turns around.
  assert.deepEqual(await leagueFinal(sartell, 'mshsl:142:bemidji|sartell:1', '2026-09-17', ['sartell', 'bemidji']), [0, 2]);
  assert.deepEqual(await leagueFinal(sartell, 'mshsl:142:bemidji|sartell:1', '2026-09-17', ['bemidji', 'sartell']), [2, 0]);
  assert.deepEqual(await leagueFinal(sartell, 'mshsl:142:anoka|sartell:1', '2026-08-27', ['sartell', 'anoka']), [2, 2], 'a tie');
  assert.equal(await leagueFinal(sartell, 'mshsl:142:sartell|sauk rapids-rice:2', '2026-10-07',
                                 ['sartell', 'sauk-rapids-rice']), null, 'another day');
  // Tech's league name for itself is "St. Cloud": its row against Sartell (0-3) reads by the id's names.
  assert.deepEqual(await leagueFinal(schedules.tech, 'mshsl:142:sartell|st. cloud:1', '2026-09-15', ['sartell', 'st-cloud']), [3, 0]);
  const row = sartell.find((r) => r.event_date === '10/6/2026');
  const one = (change) => [{ ...row, ...change }];
  const uid = 'mshsl:142:sartell|sauk rapids-rice:2', teams = ['sartell', 'sauk-rapids-rice'];
  assert.equal(await leagueFinal(one({ scores: '', w_l: '' }), uid, '2026-10-06', teams), null, 'not entered yet');
  assert.equal(await leagueFinal(one({ w_l: 'L' }), uid, '2026-10-06', teams), null, 'a score its result disagrees with');
  assert.equal(await leagueFinal([row, { ...row, scores: '1-0' }], uid, '2026-10-06', teams), null, 'two that day');
  assert.equal(await leagueFinal({ error: 'down' }, uid, '2026-10-06', teams), null, 'not a schedule');
  assert.deepEqual((await db.query(`select array_agg(private.team_slug(n) order by o) as s from unnest(
    array['St. Cloud Apollo', 'Kimball Area', 'Apollo/Cathedral', 'St. John''s Prep', 'Sauk Rapids-Rice', 'St. Cloud'])
    with ordinality u(n, o)`)).rows[0].s, ['apollo', 'kimball', 'apollo-cathedral', 'st-johns-prep', 'sauk-rapids-rice', 'st-cloud'],
                   "the morning writer's team ids");
});

test("a college final is read from SIDEARM's file: complete, that day, the host first wherever it sits", async () => {
  // CSB 3-0 Hamline, Oct 14, as the file read back on 2026-10-20.
  assert.deepEqual(await sidearmFinal(csbHamline, '2026-10-14', 'benedict'), [3, 0]);
  assert.equal(await sidearmFinal(csbHamline, '2026-10-15', 'benedict'), null, 'the next game not played yet');
  const g = csbHamline.Game;
  assert.equal(await sidearmFinal({ Game: { ...g, IsComplete: false } }, '2026-10-14', 'benedict'), null, 'still on');
  assert.deepEqual(await sidearmFinal({ Game: { ...g, HomeTeam: g.VisitingTeam, VisitingTeam: g.HomeTeam } }, '2026-10-14', 'benedict'),
                   [3, 0], 'the host as visitors');
  assert.deepEqual(await sidearmFinal({ Game: { ...g, HomeTeam: { ...g.HomeTeam, Name: "#21 Saint John's", Score: 33 },
                                                VisitingTeam: { ...g.VisitingTeam, Name: 'Concordia', Score: 23 } } },
                                      '2026-10-14', 'john'), [33, 23], 'a ranked host');
  assert.equal(await sidearmFinal(csbHamline, '2026-10-14', 'john'), null, 'neither side ours');
});

// Live scores (game-card 03): SIDEARM's pushed Game to the card's live score, on the 2026-10-24 test's files.
const sjuLive = JSON.parse(readFileSync(join(here, 'sidearm-live-sju-msoc.json'), 'utf8'));
const sjuFinal = JSON.parse(readFileSync(join(here, 'sidearm-final-sju-msoc.json'), 'utf8'));
const csbOld = JSON.parse(readFileSync(join(here, 'sidearm-old-csb-wvball.json'), 'utf8'));
// SJU 27-3 Gustavus, 2026-10-31, as SIDEARM's file held it once the game was over (game-card 08).
const sjuFootball = JSON.parse(readFileSync(join(here, 'sidearm-final-sju-football.json'), 'utf8'));
const sidearmLiveAll = async (game, day, host, file) => (await db.query(
  'select private.sidearm_live($1::jsonb, $2::date, $3, $4) as l', [JSON.stringify(game), day, host, file])).rows[0].l;
// The score, period and clock; the period scores and the host's side have their own checks (game-card 05).
const sidearmLive = async (...args) => {
  const l = await sidearmLiveAll(...args);
  if (!l) return l;
  const { periods, host_home, drive, ...rest } = l;
  return rest;
};

test("a live score is read from SIDEARM's Game: host first, the sport's period and clock, another day's game none", async () => {
  // SJU 0-0 Carleton, 94 s into the first half: soccer's clock counts up, so its minute.
  assert.deepEqual(await sidearmLive(sjuLive, '2026-10-24', 'john', 'csbsju/msoc'),
                   { score: [0, 0], period: '1st half', clock: "2'", clock_s: 94, complete: false });
  assert.deepEqual(await sidearmLive({ Game: sjuFinal }, '2026-10-24', 'john', 'csbsju/msoc'),
                   { score: [2, 1], period: '2nd half', clock: "91'", clock_s: 5400, complete: true }, 'the file form too');
  assert.equal(await sidearmLive(csbOld, '2026-10-24', 'benedict', 'csb/wvball'), null,
               "the file still holding last week's game (Oct 17) before Saturday's began");
  assert.deepEqual(await sidearmLive(csbOld, '2026-10-17', 'benedict', 'csb/wvball'),
                   { score: [3, 0], period: 'Set 3', clock: null, clock_s: null, complete: true }, 'volleyball: the set, no clock');
  const away = { ...sjuLive, HomeTeam: { ...sjuLive.VisitingTeam, Score: 7 }, VisitingTeam: { ...sjuLive.HomeTeam, Score: 14 },
                 Period: 3, ClockSeconds: 252 };
  assert.deepEqual(await sidearmLive(away, '2026-10-24', 'john', 'csbsju/football'),
                   { score: [14, 7], period: 'Q3', clock: '4:12', clock_s: 252, complete: false }, 'the host away, football counting down');
  assert.equal((await sidearmLive({ ...away, Period: 5 }, '2026-10-24', 'john', 'csbsju/football')).period, 'OT');
  assert.equal((await sidearmLive({ ...away, Period: 2 }, '2026-10-24', 'john', 'csbsju/mbball')).period, '2nd half',
               "men's basketball plays halves");
  assert.equal((await sidearmLive({ ...away, Period: 2 }, '2026-10-24', 'john', 'csb/wbball')).period, 'Q2',
               "women's quarters");
  assert.equal(await sidearmLive({ ...sjuLive, HasStarted: false }, '2026-10-24', 'john', 'csbsju/msoc'), null, 'not started');
  assert.equal(await sidearmLive(sjuLive, '2026-10-24', 'benedict', 'csbsju/msoc'), null, 'the host on neither side');
  const sets = await sidearmLiveAll(csbOld, '2026-10-17', 'benedict', 'csb/wvball');
  assert.deepEqual([sets.periods[0], sets.periods[1].length, sets.host_home], [[25, 25, 25], 3, true],
                   "volleyball's sets, the host's first");
  assert.equal((await sidearmLiveAll(away, '2026-10-24', 'john', 'csbsju/football')).host_home, false, 'the host away');
});

test("a live football score carries the down, distance and spot of SIDEARM's newest play, and who has the ball", async () => {
  const drive = async (game, host = 'john') => (await sidearmLiveAll(game, '2026-10-31', host, 'csbsju/football')).drive;
  // The file's newest rows are "End of game." and "End of 4th quarter." (Type #), which name Gustavus; Saint
  // John's ran the last real play, 1st and 10 on the Gustavus 49: 51 yards from its own goal line.
  assert.deepEqual(await drive(sjuFootball), { down: 1, togo: '10', spot: 'GAC49', side: 0, ball: 51 });
  const play = (p) => ({ Game: { ...sjuFootball.Game, LastPlays: [{ ...sjuFootball.Game.LastPlays[2], ...p }] } });
  assert.deepEqual(await drive(play({ Down: 2, ToGo: '7', Spot: 'SJU34', Team: 'VisitingTeam' })),
                   { down: 2, togo: '7', spot: 'SJU34', side: 1, ball: 34 }, "Gustavus's ball in Saint John's half");
  assert.equal((await drive(play({ Spot: '50' }))).ball, 50, 'midfield names neither side');
  assert.equal((await drive(play({ Spot: 'XYZ20' }))).ball, null, "a spot naming neither team: the words, no ball");
  // After a touchdown the newest plays are the extra point and the kickoff, with no down: no bar, never the
  // scorer's last snap before them.
  const snap = { ...sjuFootball.Game.LastPlays[2], Down: 1, ToGo: 'Goal', Spot: 'GAC3', Team: 'HomeTeam' };
  const kick = { ...sjuFootball.Game.LastPlays[2], Type: 'Kickoff', Down: null, ToGo: null, Spot: 'SJU35' };
  assert.equal(await drive({ Game: { ...sjuFootball.Game, LastPlays: [kick, snap] } }), null, 'a kickoff has no down');
  assert.equal(await drive({ Game: { ...sjuFootball.Game, LastPlays: [] } }), null, 'no plays yet');
  const away = { Game: { ...sjuFootball.Game, HomeTeam: sjuFootball.Game.VisitingTeam, VisitingTeam: sjuFootball.Game.HomeTeam,
                         LastPlays: [{ ...sjuFootball.Game.LastPlays[2], Team: 'VisitingTeam' }] } };
  assert.deepEqual(await drive(away), { down: 1, togo: '10', spot: 'GAC49', side: 0, ball: 51 },
                   'the host away: still side 0, and the yards still from its own goal');
  assert.equal((await sidearmLiveAll(sjuFootball, '2026-10-31', 'john', 'csbsju/msoc')).drive, null, 'only football');
});

test('a pushed score lands on its game; two complete reads in a row make the final, and a final clears it', async () => {
  await reset();
  const game = await add('SJU Soccer vs Carleton', '2026-10-24', { start_time: '1 PM', source_name: 'SJU Athletics' });
  await add('SJU Soccer vs Carleton', '2026-10-31', { start_time: '1 PM', source_name: 'SJU Athletics' });
  await db.query(`update public.club_events set importance = 4, sport = 'Soccer', team_ids = array['saint-johns', 'carleton']
    where source_name = 'SJU Athletics'`);
  const record = async (g) => (await db.query('select public.record_live_score($1, $2::jsonb) as r',
                                              [game, JSON.stringify(g)])).rows[0].r;
  const row = async () => (await db.query('select live_score, final_score, final_checked_at from public.club_events where id = $1',
                                          [game])).rows[0];
  // Which games a listener joins: this one from 15 minutes before its start, by its school and sport's channel.
  const on = async (t) => (await db.query(`select id, grp from private.live_games(($1::timestamp at time zone 'America/Chicago'))`,
                                          [t])).rows;
  assert.deepEqual(await on('2026-10-24 12:40'), []);
  assert.deepEqual(await on('2026-10-24 12:50'), [{ id: game, grp: 'livestats/csbsju/msoc/game' }]);
  assert.equal(await record(csbOld), 'ignored', 'not its game');
  assert.equal(await record(sjuLive), 'live');
  const live = (await row()).live_score;
  assert.deepEqual([live.score, live.period, live.complete], [[0, 0], '1st half', false]);
  const at = live.at;
  await record(sjuLive);
  assert.equal((await row()).live_score.at, at, 'a push that changed nothing writes nothing, so realtime stays quiet');
  // A clock standing still (2026-10-31: football's, between plays): once 'at' is a minute old, the same push writes
  // it again, so the app doesn't hide a clock SIDEARM still shows as stale.
  await db.query(`update public.club_events set live_score = jsonb_set(live_score, '{at}', to_jsonb(now() - interval '61 seconds'))
    where id = $1`, [game]);
  const old = (await row()).live_score.at;
  await record(sjuLive);
  assert.ok(new Date((await row()).live_score.at) > new Date(old), 'a minute-old score SIDEARM confirms is written again');
  // The feed sends it in the game and keeps a game being played two more hours: still there at 5:30.
  await db.exec('set role anon');
  const feed = async (t) => (await db.query(`select game from public.flat_town_feed(($1::timestamp at time zone 'America/Chicago'))
    where game is not null`, [t])).rows;
  assert.deepEqual((await feed('2026-10-24 13:05'))[0].game.live.score, [0, 0]);
  assert.equal((await feed('2026-10-24 17:30')).length, 1);
  await db.exec('reset role');
  assert.equal(await record(sjuFinal), 'live', 'complete once is not yet final: the 2026-10-24 volleyball flickered');
  assert.equal((await row()).live_score.complete, true);
  assert.equal((await row()).final_checked_at, null);
  assert.equal(await record(sjuFinal), 'final');
  assert.deepEqual((await row()).final_score, [2, 1]);
  assert.ok((await row()).final_checked_at, "a final read live is read: the hello pill's team finals list it");
  assert.equal((await row()).live_score.complete, true, 'the last live score stays beside the final, for its period scores');
  assert.equal(await record(sjuLive), 'ignored', 'nothing moves a final');
  assert.deepEqual(await on('2026-10-24 13:30'), [], 'a final game is no longer listened to');
  // A doubleheader can't be told apart on one channel: neither is listened to.
  await db.query(`update public.club_events set final_score = null where id = $1`, [game]);
  await add('SJU Soccer vs Augsburg', '2026-10-24', { start_time: '4 PM', source_name: 'SJU Athletics' });
  await db.query(`update public.club_events set sport = 'Soccer', team_ids = array['saint-johns', 'augsburg']
    where title = 'SJU Soccer vs Augsburg'`);
  assert.deepEqual(await on('2026-10-24 13:30'), []);
});

test('scoring plays are kept as SIDEARM lists them: each play that changed the score, once, host first', async () => {
  await reset();
  const game = await add('SJU Football vs Gustavus Adolphus', '2026-10-24', { start_time: '1 PM', source_name: 'SJU Athletics' });
  await db.query(`update public.club_events set importance = 4, sport = 'Football', team_ids = array['saint-johns', 'gustavus-adolphus']
    where id = $1`, [game]);
  const record = async (g) => (await db.query('select public.record_live_score($1, $2::jsonb) as r',
                                              [game, JSON.stringify(g)])).rows[0].r;
  const plays = async () => (await db.query('select scoring_plays from public.club_events where id = $1', [game])).rows[0].scoring_plays;
  const play = (id, text, team, period, cs, home, away) => ({ Id: id, Narrative: text, Team: team, Type: 'TD', Period: period,
    ClockSeconds: cs, Score: home == null ? null : { HomeTeam: home, VisitingTeam: away } });
  // SJU at home, a touchdown in the first quarter; a kickoff that changed nothing stays out.
  const first = { ...sjuLive, Type: 'FootballGame', HomeTeam: { ...sjuLive.HomeTeam, Score: 7 }, VisitingTeam: { ...sjuLive.VisitingTeam, Name: 'Gustavus', Score: 0 },
                  Period: 1, ClockSeconds: 558,
                  LastPlays: [play('9', 'C. Kern 1 yd TD run (M. Olson kick)', 'HomeTeam', 1, 558, 7, 0),
                              play('8', 'Kickoff by Gustavus', 'VisitingTeam', 1, 900, null, null)] };
  assert.equal(await record(first), 'live');
  assert.deepEqual(await plays(), [{ id: '9', text: 'C. Kern 1 yd TD run (M. Olson kick)', period: 'Q1', clock: '9:18', side: 0, score: [7, 0] }]);
  // The same play pushed again, then a plays push (no team names): Gustavus scores, read with the host still home.
  await record(first);
  assert.equal(await record([play('12', 'A. Moen 7 yd TD run (T. Lund kick)', 'VisitingTeam', 1, 175, 7, 7)]), 'live');
  assert.deepEqual((await plays()).map((p) => [p.id, p.side, p.score]), [['9', 0, [7, 0]], ['12', 1, [7, 7]]], 'once each, oldest first');
  // SIDEARM corrects a play it already sent (2026-10-31: a field goal first sent with the score before it): the
  // correction takes the play's place, and a push that changes nothing writes nothing.
  assert.equal(await record([play('14', 'M. Hansen 35 yd FG', 'HomeTeam', 2, 314, 7, 7)]), 'live');
  assert.equal(await record([play('14', 'M. Hansen 35 yd FG', 'HomeTeam', 2, 314, 10, 7)]), 'live');
  assert.deepEqual((await plays()).map((p) => [p.id, p.score]), [['9', [7, 0]], ['12', [7, 7]], ['14', [10, 7]]],
                   'the correction, in its place');
  assert.equal(await record([play('14', 'M. Hansen 35 yd FG', 'HomeTeam', 2, 314, 10, 7)]), 'ignored', 'nothing new');
  // The feed sends them inside the game.
  await db.exec('set role anon');
  const [row] = (await db.query(`select game from public.flat_town_feed(('2026-10-24 13:30'::timestamp at time zone 'America/Chicago'))
    where game is not null`)).rows;
  await db.exec('reset role');
  assert.equal(row.game.plays.length, 3);
  // Volleyball keeps none: every point carries a score; its sets show instead.
  assert.deepEqual((await db.query(`select private.sidearm_scoring($1::jsonb, true, 'csb/wvball') as s`,
                                   [JSON.stringify(csbOld.LastPlays ?? csbOld.Game?.LastPlays ?? [])])).rows[0].s, []);
});

test("a goal SIDEARM rewrites as its words fill in stays one play, the newest words, in its place (game-card 13)", async () => {
  await reset();
  const game = await add('CSB Soccer vs Macalester', '2026-11-03', { start_time: '2 PM', source_name: 'CSB Athletics' });
  await db.query(`update public.club_events set sport = 'Soccer', team_ids = array['saint-benedict', 'macalester'],
    live_score = '{"host_home": true}' where id = $1`, [game]);
  const record = async (g) => (await db.query('select public.record_live_score($1, $2::jsonb) as r',
                                              [game, JSON.stringify(g)])).rows[0].r;
  const plays = async () => (await db.query('select scoring_plays from public.club_events where id = $1', [game])).rows[0].scoring_plays;
  const shot = (id, text, team, home, away) => ({ Id: id, Narrative: text, Team: team, Type: 'SHOT', Period: 1, ClockSeconds: 1740,
    Score: { HomeTeam: home, VisitingTeam: away } });
  // Tuesday's real pushes: Macalester's goal, then CSB's, its words filling in over three pushes.
  assert.equal(await record([shot('45+A54025FA', 'Shot by MAC Arredondo,Ava, low right, GOAL', 'VisitingTeam', 0, 1)]), 'live');
  assert.equal(await record([shot('73+FC3012F3', 'Shot by CSB , GOAL', 'HomeTeam', 1, 1)]), 'live');
  assert.equal(await record([shot('73+BEFCE2EA', 'Shot by CSB Warren,Veronica, high right, GOAL', 'HomeTeam', 1, 1)]), 'live');
  assert.equal(await record([shot('73+385945FD', 'Shot by CSB Warren,Veronica, high right, GOAL; Assist by CSB Fernholz,Gabby', 'HomeTeam', 1, 1)]), 'live');
  assert.deepEqual((await plays()).map((p) => [p.id, p.text]),
                   [['45', 'Shot by MAC Arredondo,Ava, low right, GOAL'],
                    ['73', 'Shot by CSB Warren,Veronica, high right, GOAL; Assist by CSB Fernholz,Gabby']], 'two goals, two plays');
  // A scorer SIDEARM renames (Augsburg's 88th, Casias then Paradiso) takes the place.
  assert.equal(await record([shot('260+F8BFA6D9', 'Shot by AUG Casias,Gio, low right, GOAL', 'VisitingTeam', 1, 2)]), 'live');
  assert.equal(await record([shot('260+1FECA06E', 'Shot by AUG Paradiso,Liam, low right, GOAL', 'VisitingTeam', 1, 2)]), 'live');
  assert.deepEqual((await plays()).map((p) => p.id), ['45', '73', '260']);
  assert.equal((await plays())[2].text, 'Shot by AUG Paradiso,Liam, low right, GOAL');
  assert.equal(await record([shot('260+1FECA06E', 'Shot by AUG Paradiso,Liam, low right, GOAL', 'VisitingTeam', 1, 2)]), 'ignored', 'the same words again');
});

// CSB 79-57 Augsburg, 2026-02-21: SIDEARM's game file once it was over, with every foul and a few baskets from its
// full play list (game-card 09). SIDEARM's own Personal Fouls per quarter: Saint Benedict 3, 3, 6, 5; Augsburg 3, 3, 10, 5.
const csbHoops = JSON.parse(readFileSync(join(here, 'sidearm-final-csb-wbball.json'), 'utf8'));

test("a live basketball score carries the period being played, how many make the game and its length (game-card 09)", async () => {
  const bar = async (game, file = 'csb/wbball') => {
    const l = await sidearmLiveAll(game, '2026-02-21', 'benedict', file);
    return [l.period, l.clock, l.period_n, l.regulation, l.period_s];
  };
  assert.deepEqual(await bar(csbHoops), ['Q4', '0:00', 4, 4, 600], "CSB's women: four 10-minute quarters");
  assert.deepEqual(await bar({ Game: { ...csbHoops.Game, Period: 5, ClockSeconds: 151 } }), ['OT', '2:31', 5, 4, 300],
                   'overtime is 5 minutes');
  const men = { Game: { ...csbHoops.Game, PeriodsRegulation: 2, Period: 2, ClockSeconds: 372,
                        Rules: { ...csbHoops.Game.Rules, PeriodMinutes: 20, PeriodName: 'Half' } } };
  assert.deepEqual(await bar(men, 'csbsju/mbball'), ['2nd half', '6:12', 2, 2, 1200], "SJU's men: two 20-minute halves");
  const l = await sidearmLiveAll(sjuFootball, '2026-10-31', 'john', 'csbsju/football');
  assert.deepEqual([l.period_n, l.regulation, l.period_s], [undefined, undefined, undefined], 'only basketball');
});

test("basketball keeps each team's fouls this quarter by play, as SIDEARM counts them, however the plays come (game-card 09)", async () => {
  await reset();
  const game = await add('CSB Basketball vs Augsburg', '2026-02-21', { start_time: '1 PM', source_name: 'CSB Athletics' });
  await db.query(`update public.club_events set importance = 4, sport = 'Basketball', team_ids = array['saint-benedict', 'augsburg']
    where id = $1`, [game]);
  const record = async (g) => (await db.query('select public.record_live_score($1, $2::jsonb) as r',
                                              [game, JSON.stringify(g)])).rows[0].r;
  const live = async () => (await db.query('select live_score from public.club_events where id = $1', [game])).rows[0].live_score;
  const fouls = async () => { const f = (await live()).fouls; return [f.period, f.ids[0].length, f.ids[1].length]; };
  // A Game push while it's on: that period, the clock mid-quarter, its newest plays.
  const at = (period, plays = []) => ({ Game: { ...csbHoops.Game, IsComplete: false, Period: period, ClockSeconds: 300,
                                                LastPlays: plays } });
  // Game pushes walking the game's plays in order, each with the newest five, as SIDEARM's LastPlays: at each
  // quarter's end the count is SIDEARM's own.
  const plays = csbHoops.Plays, ends = [];
  for (let i = 0; i < plays.length; i++) {
    await record(at(plays[i].Period, plays.slice(Math.max(0, i - 4), i + 1).reverse()));
    if (plays[i + 1]?.Period !== plays[i].Period) ends.push(await fouls());
  }
  assert.deepEqual(ends, [[1, 3, 3], [2, 3, 3], [3, 6, 10], [4, 5, 5]], "the host's and Augsburg's, each quarter");
  // A new quarter starts empty; a plays push of the whole list counts the same, and again changes nothing.
  await record(at(3));
  assert.deepEqual(await fouls(), [4, 5, 5], 'the period never goes back');
  await db.query('update public.club_events set live_score = null, scoring_plays = null where id = $1', [game]);
  assert.equal(await record(plays), 'ignored', 'no score yet: whose side a play is on is unknown');
  assert.equal(await live(), null, 'no score yet: the fouls wait for one');
  await record(at(3));
  assert.deepEqual(await fouls(), [3, 0, 0]);
  // Late in the 3rd: the plays so far.
  const sofar = plays.filter((p) => p.Period <= 3), before = (await live()).at;
  assert.equal(await record(sofar), 'live');
  assert.deepEqual(await fouls(), [3, 6, 10]);
  assert.equal((await live()).at, before, "a plays push keeps the score's time");
  assert.equal(await record({ Plays: sofar }), 'ignored', 'the same fouls again');
  // Overtime counts with the 4th quarter (the NCAA's rule).
  await record(at(4, plays.filter((p) => p.Period === 4)));
  const foul = plays.find((p) => p.Type === 'FOUL' && p.Team === 'VisitingTeam');
  await record(at(5, [{ ...foul, Id: 'ot-1', Period: 5 }]));
  assert.deepEqual(await fouls(), [4, 5, 6]);
  // SIDEARM rewrites a foul's words: the same place in its list, a new hash, still one foul (game-card 13).
  await record(at(5, [{ ...foul, Id: 'ot-1+5A603CF4', Period: 5 }]));
  assert.deepEqual(await fouls(), [4, 5, 6], 'a rewritten foul counts once');
  // The feed sends them inside the live score.
  await db.exec('set role anon');
  const [row] = (await db.query(`select game from public.flat_town_feed(('2026-02-21 14:30'::timestamp at time zone 'America/Chicago'))
    where game is not null`)).rows;
  await db.exec('reset role');
  assert.deepEqual(row.game.live.fouls.ids.map((s) => s.length), [5, 6]);
  assert.deepEqual([row.game.live.period_n, row.game.live.regulation, row.game.live.period_s], [5, 4, 300]);
});

test("a minute-old basketball score SIDEARM confirms is written again with its fouls and bar, so Bonus keeps counting", async () => {
  await reset();
  const game = await add('CSB Basketball vs Augsburg', '2026-02-21', { start_time: '1 PM', source_name: 'CSB Athletics' });
  await db.query(`update public.club_events set sport = 'Basketball', team_ids = array['saint-benedict', 'augsburg']
    where id = $1`, [game]);
  const live = async () => (await db.query('select live_score from public.club_events where id = $1', [game])).rows[0].live_score;
  // Mid-1st, the quarter's fouls so far: the clock then stands still (a timeout), and SIDEARM pushes the same Game.
  const push = { Game: { ...csbHoops.Game, IsComplete: false, Period: 1, ClockSeconds: 300,
                         LastPlays: csbHoops.Plays.filter((p) => p.Period === 1 && p.Type === 'FOUL') } };
  await db.query('select public.record_live_score($1, $2::jsonb)', [game, JSON.stringify(push)]);
  const before = await live();
  assert.deepEqual(before.fouls.ids.map((s) => s.length), [3, 3]);
  await db.query(`update public.club_events set live_score = jsonb_set(live_score, '{at}', to_jsonb(now() - interval '61 seconds'))
    where id = $1`, [game]);
  const old = (await live()).at;
  await db.query('select public.record_live_score($1, $2::jsonb)', [game, JSON.stringify(push)]);
  const after = await live();
  // Against the minute-old time, not the first push's: two pushes can land in the same millisecond.
  assert.ok(new Date(after.at) > new Date(old), 'written again');
  const { at: _a, ...kept } = before, { at: _b, ...now } = after;
  assert.deepEqual(now, kept, 'the fouls, period_n, regulation and period_s all kept');
});

test('one listener at a time: the games are handed out at most once in 50 seconds', async () => {
  await db.exec('delete from private.live_listener');
  const start = async () => (await db.query('select count(*)::int as n from public.start_live_scores()')).rows[0].n;
  const claimed = async () => (await db.query('select count(*)::int as n from private.live_listener')).rows[0].n;
  await start();
  assert.equal(await claimed(), 1);
  const until = (await db.query('select until from private.live_listener')).rows[0].until;
  await start();
  assert.deepEqual((await db.query('select until from private.live_listener')).rows[0].until, until, 'the second start does nothing');
  // Judged against the claim that ran out, a second in the past, never against the first claim: the
  // two claims can be under a millisecond apart on a fast Mac and read back as the same time.
  const ranOut = (await db.query(`update private.live_listener set until = now() - interval '1 second'
                                  returning until`)).rows[0].until;
  await start();
  const fresh = (await db.query('select until from private.live_listener')).rows[0].until;
  assert.ok(fresh - ranOut > 50000, `free again after it runs out: claimed ${fresh - ranOut} ms past the old claim`);
  for (const fn of ['public.start_live_scores()', 'public.record_live_score(uuid, jsonb)'])
    assert.equal((await db.query(`select has_function_privilege('anon', $1, 'execute') as ok`, [fn])).rows[0].ok, false,
                 `${fn}: the service role only`);
});

// Saint Ben's 1-1 Macalester, 2026-11-03, CSB 5-4 on kicks (game-card 15): SIDEARM's whole file, cut to its Game and
// its goals and kicks.
const shootoutFile = JSON.parse(readFileSync(join(here, 'sidearm-full-csb-wsoc-shootout.json'), 'utf8'));

test('penalty kicks are counted from the whole file: saved, missed and off the post stay out, the host comes first', async () => {
  const count = async (file, day = '2026-11-03', host = 'benedict') => (await db.query(
    'select private.sidearm_shootout($1::jsonb, $2::date, $3) as s', [JSON.stringify(file), day, host])).rows[0].s;
  assert.deepEqual(await count(shootoutFile), { shootout: { score: [5, 4], who: 'CSB' } }, "the real game's count");
  assert.deepEqual(await count(shootoutFile, '2026-11-03', 'macalester'), { shootout: { score: [4, 5], who: 'CSB' } },
                   'read for the other host: its count first, the winner the same');
  assert.equal(await count(shootoutFile, '2026-11-05'), null, 'the file has moved on: not this game');
  assert.equal(await count({ ...shootoutFile, Game: { ...shootoutFile.Game, IsComplete: false } }), null, 'still on');
  const kicks = shootoutFile.Plays.filter((p) => p.Type === 'SHOOTOUTKICK');
  // A kick that went in by every other word turns into a miss by its goalmouth, or off the post.
  const went = kicks.filter((p) => p.Team === 'HomeTeam' && !p.Narrative.includes('Shootout save by'));
  for (const [i, spot] of [[0, 'goalmouth:outleft'], [1, 'goalmouth:woodworkright'], [2, 'blocked']]) {
    const plays = kicks.map((p) => (p === went[i] ? { ...p, Qualifiers: ['onTarget', spot] } : p));
    assert.equal(await count({ ...shootoutFile, Plays: plays }), null, `${spot}: CSB 4, level, so it can't say yet`);
  }
  assert.deepEqual(await count({ ...shootoutFile, Plays: kicks.filter((p) => p !== kicks[0]) }),
                   { shootout: { score: [5, 3], who: 'CSB' } }, 'a kick the file no longer lists');
  assert.deepEqual(await count({ ...shootoutFile, Plays: shootoutFile.Plays.filter((p) => p.Type === 'GOAL') }),
                   { shootout: null }, 'a finished game with no kicks is a draw');
  assert.equal(await count({ ...shootoutFile, Plays: 'none' }), null, "no list can't say there were no kicks");
  const unknown = kicks.map((p) => (p === went[0] ? { ...p, Qualifiers: ['goalmouth:lowleft'] } : p));
  assert.equal(await count({ ...shootoutFile, Plays: unknown }), null, 'not on target: CSB 4, level');
});

test("a tie in overtime takes its penalty kicks with its final, and the job reads the ones that didn't land", async () => {
  await reset();
  await db.exec('delete from fake.calls; delete from fake.answer');
  const answer = async (status, body) => {
    await db.query('delete from fake.answer');
    await db.query('insert into fake.answer values ($1, $2)', [status, JSON.stringify(body)]);
  };
  const reads = async () => (await db.query('select uri from fake.calls')).rows.map((r) => r.uri);
  const game = await add('CSB Soccer vs Macalester', '2026-11-03', { start_time: '2 PM', source_name: 'CSB Athletics' });
  await db.query(`update public.club_events set sport = 'Soccer', team_ids = array['saint-benedict', 'macalester'] where id = $1`, [game]);
  const record = async (g) => (await db.query('select public.record_live_score($1, $2::jsonb) as r',
                                              [game, JSON.stringify(g)])).rows[0].r;
  const row = async () => (await db.query('select live_score, final_score from public.club_events where id = $1', [game])).rows[0];
  const push = (over = {}) => ({ Game: { ...shootoutFile.Game, HasStarted: true, ...over } });
  // A final takes two complete pushes in a row. Its one extra read comes with the second.
  await answer(200, shootoutFile);
  assert.equal(await record(push()), 'live');
  assert.deepEqual(await reads(), [], 'no read before the final');
  assert.equal(await record(push()), 'final');
  assert.deepEqual(await reads(), ['https://sidearmstats.com/csb/wsoc/game.json?detail=full']);
  let now = await row();
  assert.deepEqual(now.final_score, [1, 1], 'the score stays the tie it was');
  assert.deepEqual(now.live_score.shootout, { score: [5, 4], who: 'CSB' }, 'the kicks, in the one write');
  assert.equal(await record(push()), 'ignored', 'nothing after the final');

  // The read fails: the final still lands, with no word on kicks, and the job's next run with a file to spare reads them.
  const again = async () => {
    await db.query('update public.club_events set final_score = null, live_score = null, final_checked_at = null where id = $1', [game]);
    await db.query('delete from fake.calls');
  };
  await again();
  await answer(500, {});
  await record(push());
  assert.equal(await record(push()), 'final');
  now = await row();
  assert.deepEqual(now.final_score, [1, 1]);
  assert.equal('shootout' in now.live_score, false);
  const at = (await db.query(`select final_checked_at from public.club_events where id = $1`, [game])).rows[0].final_checked_at;
  const job = async (ran = '2026-11-03 18:00') => (await db.query(
    `select private.read_finals($1::timestamp at time zone 'America/Chicago') as r`, [ran])).rows[0].r;
  await job();
  assert.equal('shootout' in (await row()).live_score, false, 'it failed again: still no word');
  await answer(200, shootoutFile);
  assert.equal((await job()).files, 1);
  assert.deepEqual((await row()).live_score.shootout, { score: [5, 4], who: 'CSB' });
  assert.deepEqual((await db.query(`select final_checked_at from public.club_events where id = $1`, [game])).rows[0].final_checked_at, at,
                   "the final's read time stays, or the hello pill would drop twice");
  await db.query('delete from fake.calls');
  assert.equal((await job()).files, 0, 'answered: never read again');
  assert.deepEqual(await reads(), []);

  // A draw in regular time: no read when the final lands, one from the job, and no more once it's said.
  await again();
  await answer(200, { ...shootoutFile, Plays: [] });
  const regular = { Period: 2, HomeTeam: { ...shootoutFile.Game.HomeTeam, PeriodScores: [1, 0] },
                    VisitingTeam: { ...shootoutFile.Game.VisitingTeam, PeriodScores: [1, 0] } };
  await record(push(regular));
  assert.equal(await record(push(regular)), 'final');
  assert.deepEqual(await reads(), [], 'no overtime, so no read at the final');
  await job();
  assert.equal((await reads()).length, 1);
  assert.equal((await row()).live_score.shootout, null);
  await job();
  assert.equal((await reads()).length, 1, 'a draw is read once');

  // A final the job read itself, with no live score at all: the hello pill's read waits for the kicks, half an hour at
  // most, and the kicks bring a live score the app can read.
  const FAN = '00000000-0000-0000-0000-0000000000f5';
  await people(db, FAN);
  await db.query(`insert into public.teams (id, name, short_name, local) values
    ('saint-benedict', 'Saint Benedict', 'Saint Ben''s', true), ('macalester', 'Macalester', 'Macalester', false)
    on conflict (id) do nothing`);
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id)
    select $1, 'activity', id from public.team_activities where team_id = 'saint-benedict' and name ~ 'Soccer'`, [FAN]);
  const pill = async () => {
    await db.exec(`set request.jwt.claim.sub = '${FAN}'`);
    const rows = (await db.query(`select game, mine from public.my_team_finals('2026-01-01')`)).rows;
    await db.exec('reset request.jwt.claim.sub');
    return rows;
  };
  await again();
  await db.query(`update public.club_events set final_score = array[1, 1], final_checked_at = now() - interval '31 minutes' where id = $1`, [game]);
  assert.equal((await pill()).length, 1, 'half an hour on, with no word: it says what it knows');
  await db.query(`update public.club_events set final_checked_at = now() where id = $1`, [game]);
  assert.equal((await pill()).length, 0, 'a tied final waits for word on its kicks');
  await answer(200, shootoutFile);
  await job();
  now = await row();
  assert.deepEqual(now.live_score.shootout, { score: [5, 4], who: 'CSB' });
  assert.deepEqual([now.live_score.score, now.live_score.period, now.live_score.complete], [[1, 1], 'OT', true]);

  // The hello pill's read carries them, so it says beat, not tied.
  const finals = await pill();
  assert.deepEqual([finals.length, finals[0].mine], [1, 0]);
  assert.deepEqual(finals[0].game.final, [1, 1]);
  assert.deepEqual(finals[0].game.live.shootout, { score: [5, 4], who: 'CSB' });
});

test("a group's Event names the group and whether you're in it; found ones by its site or its name at its place", async () => {
  await reset();
  const GROUP = '00000000-0000-0000-0000-0000000000c1', QUILTS = '00000000-0000-0000-0000-0000000000c2';
  const PENDING = '00000000-0000-0000-0000-0000000000c3';
  await db.query(`insert into public.clubs (id, name, status, place_entry_id) values
      ($1, 'Rod and Gun Club', 'approved', 'legion'), ($2, 'Stitch and Sip', 'approved', 'cidery'),
      ($3, 'Book Club', 'pending', 'cidery')`, [GROUP, QUILTS, PENDING]);
  // The live migration's own line gives the Rod and Gun Club its website.
  await db.exec(`update public.clubs set entry_id = 'group-st-joe-rod-and-gun-club' where id = '${GROUP}'`);
  await db.exec(readFileSync(join(migrations, '20261019180000_group_join_on_cards.sql'), 'utf8')
    .match(/update public\.clubs set own_entry_id[^;]*;/)[0]);
  await db.query(`insert into public.sources (town, status, method, entry_id, url, name) values
      ('st-joseph-mn', 'active', 'fetch', 'st-joe-rod-gun-club', 'https://stjoerodandgunclub.org/events/?ical=1', 'St Joe Rod and Gun Club'),
      ('st-joseph-mn', 'active', 'fetch', 'cidery', 'https://cidery.example/events', 'Milk & Honey Ciders')`);
  const at = (title, more) => add(title, '2026-10-09', { start_time: '6 PM', ...more });
  await at('Monthly Meeting', { source_name: 'St Joe Rod and Gun Club' });
  const stitch = await at('Stitch and Sip', { source_name: 'Milk & Honey Ciders' });
  const bingo = await at('Plant Bingo', { source_name: 'Milk & Honey Ciders' });
  const posted = await at('Stitch and Sip', { source_name: null, submitted_by: ME });
  const reading = await at('Book Club', { source_name: 'Milk & Honey Ciders' });
  await db.query(`update public.club_events set place_entry_id = 'cidery' where id = any($1)`,
                 [[stitch, bingo, posted, reading]]);
  const posting = await at('Lions pancake breakfast', { source_name: null, submitted_by: ME });
  await db.query('update public.club_events set club_id = $1 where id = $2', [GROUP, posting]);

  const groups = async () => (await db.query(`select title, club_name, source_name, club_id, in_club
    from public.flat_town_feed(('2026-10-08 12:00'::timestamp at time zone 'America/Chicago'))
    order by title, source_name nulls first`)).rows.map((r) => [r.title.trim(), r.club_name, r.club_id, r.in_club]);
  await db.exec('set role anon');
  assert.deepEqual(await groups(), [
    ['Book Club', null, null, false],                 // a pending group is nobody's host
    ['Lions pancake breakfast', 'Rod and Gun Club', GROUP, false],  // posted by the group
    ['Monthly Meeting', 'Rod and Gun Club', GROUP, false],          // from the group's own site
    ['Plant Bingo', null, null, false],               // the place's own Event
    ['Stitch and Sip', null, null, false],            // a neighbour's posting with the name
    ['Stitch and Sip', 'Stitch and Sip', QUILTS, false],            // its name at its place
  ], 'signed out');

  await signIn(ME);
  await db.exec('reset role');
  await db.query('insert into public.club_members (club_id, user_id) values ($1, $2)', [GROUP, ME]);
  await db.exec('set role authenticated');
  const mine = await groups();
  assert.deepEqual(mine.filter((r) => r[2] === GROUP).map((r) => r[3]), [true, true], "you're in it");
  assert.deepEqual(mine.filter((r) => r[2] === QUILTS).map((r) => r[3]), [false]);
});

test("the Lions Club's Facebook page is its own: an Event the social watch reads there names the Group", async () => {
  // BP app nothing-scheduled 08. The morning sync writes the registry entry's page to sources under the entry's
  // name, and the social watch writes the page's Events with that name and the entry as their place.
  await reset();
  const registry = readFileSync(join(here, '..', '..', 'sources', 'st-joseph-mn.md'), 'utf8');
  const [, name, url] = registry.match(/^## (.+)\n```yaml\nid: st-joseph-lions-club\n[\s\S]*?url: (\S+)/m);
  const { rows: [{ id: lions }] } = await db.query(`insert into public.clubs (name, status, entry_id)
      values ('St. Joseph Lions Club', 'approved', 'group-st-joseph-lions-club') returning id`);
  await db.exec(readFileSync(join(migrations, '20261117034316_lions_club_own_page.sql'), 'utf8'));
  await db.query(`insert into public.sources (town, status, method, kind, entry_id, url, name)
      values ('st-joseph-mn', 'active', 'search_snippet', 'facebook', 'st-joseph-lions-club', $1, $2)`, [url, name]);
  const breakfast = await add('Pancake breakfast', '2026-10-09', { start_time: '8 AM', source_name: name });
  await db.query(`update public.club_events set place_entry_id = 'st-joseph-lions-club' where id = $1`, [breakfast]);
  await add('Fall fair', '2026-10-09', { start_time: '7 PM' });
  await db.exec('set role anon');
  const { rows } = await db.query(`select title, club_name, club_id
    from public.flat_town_feed(('2026-10-08 12:00'::timestamp at time zone 'America/Chicago')) order by title`);
  assert.equal(url, 'https://www.facebook.com/stjoelion');
  assert.deepEqual(rows.map((r) => [r.title, r.club_name, r.club_id]),
                   [['Fall fair', null, null], ['Pancake breakfast', 'St. Joseph Lions Club', lions]]);
});

// Event of the day (BP app daily-tab 14): the morning job's standouts, one per part of the day for
// each person, read from get_event_of_the_day.
async function standouts(day, ids) {
  await db.exec('reset role');
  for (const [i, id] of ids.entries())
    await db.query(`insert into public.daily_standouts (town, day, event_id, rank, why) values ('st-joseph-mn', $1, $2, $3, 'why')`,
                   [day, id, i + 1]);
}
async function tagged(id, interests, importance = 3) {
  await db.exec('reset role');
  await db.query(`update public.club_events set interests = $2, interests_tagged_at = now(), importance = $3 where id = $1`,
                 [id, interests, importance]);
}
const ofTheDay = async (at) => (await db.query(
  `select title, rsvpd from public.flat_event_of_the_day(($1::timestamp at time zone 'America/Chicago'))`, [at])).rows;
const picks = async (at) => (await ofTheDay(at)).map((r) => r.title);

async function busyFriday() {
  await reset();
  const e = {};
  for (const [title, start, interests] of [
    ['Pancake breakfast', '8 AM', ['dining']], ['Bird walk', '9 AM', ['outdoors']],
    ['Fix-It Clinic', '2 PM', ['books']],
    ['Watch party', '7 PM', ['watch_sports']], ['Theology on Tap', '8 PM', ['faith']],
    ['Late show', '10 PM', ['live_music']]]) {
    e[title] = await add(title, '2026-10-09', { start_time: start, source_name: title });
    await tagged(e[title], interests);
  }
  await db.exec(`update public.club_events set image_url = 'https://x/a.jpg'`);
  // The job's order: the game is the Town's top pick. The late show isn't a standout.
  await standouts('2026-10-09', [e['Watch party'], e['Pancake breakfast'], e['Theology on Tap'], e['Bird walk'], e['Fix-It Clinic']]);
  return e;
}

test('Event of the day: each part of the day gets the standout that fits you, else its top pick', async () => {
  await busyFriday();
  await db.exec('set role anon');
  assert.deepEqual(await picks('2026-10-09 07:00'), ['Pancake breakfast', 'Fix-It Clinic', 'Watch party'], 'signed out');
  await signIn(ME, []);
  assert.deepEqual(await picks('2026-10-09 07:00'), ['Pancake breakfast', 'Fix-It Clinic', 'Watch party'], 'no interests');
  await signIn(YOU, ['faith', 'outdoors']);
  assert.deepEqual(await picks('2026-10-09 07:00'), ['Bird walk', 'Theology on Tap'], 'and the pick that shares nothing waits');
  await signIn(ME, ['watch_sports', 'coffee']);
  assert.deepEqual(await picks('2026-10-09 07:00'), ['Watch party']);
});

test("Event of the day: Going keeps your pick, and Going to another standout doesn't take its spot", async () => {
  const e = await busyFriday();
  await signIn(YOU, ['faith']);
  await db.exec('reset role');
  await db.query('insert into public.event_rsvps (event_id, user_id) values ($1, $3), ($2, $3)',
                 [e['Theology on Tap'], e['Watch party'], YOU]);
  await db.exec('set role authenticated');
  assert.deepEqual(await ofTheDay('2026-10-09 07:00'), [{ title: 'Theology on Tap', rsvpd: true }]);
});

test('Event of the day: one that is over leaves, the next takes its spot, and none left is none', async () => {
  await busyFriday();
  await db.exec('set role anon');
  // Breakfast leaves at 10; the bird walk is the morning's next best until 11.
  assert.deepEqual(await picks('2026-10-09 10:30'), ['Bird walk', 'Fix-It Clinic', 'Watch party']);
  assert.deepEqual(await picks('2026-10-09 15:00'), ['Fix-It Clinic', 'Watch party']);
  assert.deepEqual(await picks('2026-10-09 21:30'), ['Theology on Tap']);
  // Every standout is over; the late show is still on but the job didn't pick it.
  assert.deepEqual(await picks('2026-10-09 22:30'), []);
});

test('Event of the day: a standout that repeats every week never shows, picked or not', async () => {
  const e = await busyFriday();
  // Theology on Tap turns out to be every Friday: it leaves the evening to the game, even for faith.
  for (const d of ['2026-10-16', '2026-10-23']) await add('Theology on Tap', d, { start_time: '8 PM', source_name: 'Theology on Tap' });
  await signIn(YOU, ['faith']);
  assert.deepEqual(await picks('2026-10-09 07:00'), ['Pancake breakfast', 'Fix-It Clinic', 'Watch party']);
});

test("Event of the day: a day the job wrote nothing is the feed's top Event, never routine business or a weekly regular", async () => {
  await reset();
  const council = await add('Council meeting', '2026-10-09', { start_time: '6 PM', source_name: 'City' });
  await tagged(council, [], 1);
  for (const d of ['2026-10-09', '2026-10-16', '2026-10-23']) await add('Trivia', d, { start_time: '7 PM', source_name: 'Taproom' });
  const fair = await add('Fall fair', '2026-10-09', { start_time: '5 PM', source_name: 'Fair board' });
  await tagged(fair, ['festivals'], 4);
  const bake = await add('Bake sale', '2026-10-09', { start_time: '10 AM', source_name: 'Church' });
  await tagged(bake, ['dining']);
  // Yesterday's standouts don't count for today.
  await standouts('2026-10-08', [bake]);
  await db.exec('set role anon');
  assert.deepEqual(await picks('2026-10-09 07:00'), ['Fall fair']);
  // The feed lowers an Event you're Going to, so yours comes first and keeps the spot.
  await signIn(ME, []);
  await db.exec('reset role');
  await db.query('insert into public.event_rsvps (event_id, user_id) values ($1, $2)', [bake, ME]);
  await db.exec('set role authenticated');
  assert.deepEqual(await picks('2026-10-09 07:00'), ['Bake sale']);
  // Nothing on today but routine business and a regular: no Event of the day.
  await db.exec('reset role');
  await db.query('delete from public.club_events where id = any($1)', [[fair, bake]]);
  await db.exec('set role anon');
  assert.deepEqual(await picks('2026-10-09 07:00'), []);
});

// Each person's own (BP app event-of-the-day 05, Jesse 2026-12-24: "yes to all 3"): from every Event of the day their Town
// feed may show them, not only the morning's picks. One off the list needs two things in common, or one you follow.
async function offTheList() {
  const e = await busyFriday();
  await schools();
  for (const [title, start, interests, importance, source] of [
    ['Jazz at the winery', '6 PM', ['live_music', 'bars'], 3], ['Open mic', '6 PM', ['live_music'], 3],
    ['Craft fair', '1 PM', ['crafts', 'markets', 'families_kids'], 3], ['Parish council', '7 PM', ['faith', 'volunteering'], 1],
    ['Food drive', '10 AM', ['volunteering'], 2, 'Lions Club']]) {
    e[title] = await add(title, '2026-10-09', { start_time: start, source_name: source ?? title });
    await tagged(e[title], interests, importance);
  }
  e.game = await game('Cathedral Volleyball vs Sartell', '2026-10-09', 'Volleyball', ['cathedral', 'sartell'], { importance: 3 });
  await tagged(e.game, ['watch_sports', 'high_school']);
  // The poster needs a photo of the Event.
  await db.query(`update public.club_events set image_url = 'https://x/' || id || '.jpg'`);
  return e;
}
const TOWN_PICKS = ['Pancake breakfast', 'Fix-It Clinic', 'Watch party'];

test('Event of the day: five people get their own, and one who told the app nothing the Town\'s (event-of-the-day 05)', async () => {
  await offTheList();
  const at = '2026-10-09 07:00';
  await db.exec('set role anon');
  assert.deepEqual(await picks(at), TOWN_PICKS, 'signed out');
  await signIn(ME, []);
  assert.deepEqual(await picks(at), TOWN_PICKS, 'signed in, told nothing');
  const five = {};
  await signIn(ME, ['live_music', 'bars']);
  five.music = await picks(at);
  assert.deepEqual(five.music, ['Jazz at the winery'], 'two Interests in common, and what shares nothing waits');
  assert.deepEqual(await picks('2026-10-09 20:30'), ['Watch party'], "yours over, the Town's");
  await signIn(ME, ['crafts', 'families_kids']);
  five.crafts = await picks(at);
  assert.deepEqual(five.crafts, ['Craft fair'], 'two Interests in common');
  await signIn(ME, ['faith', 'volunteering']);
  five.faith = await picks(at);
  assert.deepEqual(five.faith, ['Theology on Tap'], 'routine business never, however well it fits');
  await signIn(ME, ['outdoors']);
  five.outdoors = await picks(at);
  assert.deepEqual(five.outdoors, ['Bird walk'], "one of the morning's picks, on one Interest");
  await follow(ME, 'team', 'cathedral');
  await signIn(ME, []);
  five.follower = await picks(at);
  assert.deepEqual(five.follower, ['Cathedral Volleyball vs Sartell'], 'one team followed');
  assert.equal(new Set(Object.values(five).map((p) => p[0])).size, 5, 'five people, five posters: the app shows the first');
});

test("Event of the day: one shared Interest off the list doesn't beat the Town's pick, nor a game's two (event-of-the-day 05)", async () => {
  await offTheList();
  const at = '2026-10-09 07:00';
  await signIn(ME, ['live_music']);
  assert.deepEqual(await picks(at), TOWN_PICKS, 'one Interest');
  await signIn(ME, ['watch_sports', 'high_school']);
  assert.deepEqual(await picks(at), ['Watch party'], "Watch sports and High school are one thing in common, not two: the morning's Watch party, not the game");
});

test('Event of the day: Interests one tap picks are one thing in common; no photo of its own, or a show on its second day, never wins (event-of-the-day 05)', async () => {
  const e = await offTheList();
  const at = '2026-10-09 07:00';
  const jazz = ['Jazz at the winery'];
  await tagged(e['Open mic'], ['live_music', 'art_theater']);
  await signIn(ME, ['live_music', 'art_theater', 'crafts', 'talks']);
  assert.deepEqual(await picks(at), TOWN_PICKS, 'the Arts & music circle picks them all in one tap');
  await signIn(ME, ['live_music', 'bars']);
  assert.deepEqual(await picks(at), jazz);
  await db.exec('reset role');
  await db.query('update public.club_events set image_url = null where id = $1', [e['Jazz at the winery']]);
  await signIn(ME, ['live_music', 'bars']);
  assert.deepEqual(await picks(at), TOWN_PICKS, 'the app would pass over it and leave the evening empty');
  await db.exec('reset role');
  await db.query(`update public.club_events set image_url = 'https://x/jazz.jpg' where id = $1`, [e['Jazz at the winery']]);
  await add('Jazz at the Winery', '2026-10-08', { start_time: '6 PM', source_name: 'Another host' });
  await signIn(ME, ['live_music', 'bars']);
  assert.deepEqual(await picks(at), TOWN_PICKS, 'it ran the day before');
  // A morning's pick that is yours but has no photo is passed over by the app, so the Town's don't wait for it.
  await db.exec('reset role');
  await db.query('update public.club_events set image_url = null where id = $1', [e['Bird walk']]);
  await signIn(ME, ['outdoors']);
  assert.deepEqual(await picks(at), TOWN_PICKS, 'yours with no photo never takes a spot, nor holds one back');
  // Of two that fit, the one with a photo, or the app would show none that evening.
  await db.exec('reset role');
  await db.query('update public.club_events set image_url = null where id = $1', [e['Theology on Tap']]);
  await signIn(ME, ['faith', 'watch_sports']);
  assert.deepEqual(await picks(at), ['Watch party']);
  await db.exec('reset role');
  await db.query('update public.club_events set image_url = null where id = $1', [e['Watch party']]);
  await db.query(`update public.club_events set image_url = 'https://x/tap.jpg' where id = $1`, [e['Theology on Tap']]);
  await signIn(ME, ['faith', 'watch_sports']);
  assert.deepEqual(await picks(at), ['Theology on Tap'], 'ranked lower, with a photo');
});

test('Event of the day: once you have seen yours, the picks that share nothing are back on your next visit (event-of-the-day 05)', async () => {
  const e = await offTheList();
  await signIn(ME, ['live_music', 'bars']);
  assert.deepEqual(await picks('2026-10-09 07:00'), ['Jazz at the winery']);
  // Seen in the list the day before says nothing of the poster.
  await viewed(e['Jazz at the winery'], ME, '2026-10-08 18:00');
  await signIn(ME, ['live_music', 'bars']);
  assert.deepEqual(await picks('2026-10-09 07:00'), ['Jazz at the winery'], 'seen yesterday');
  await viewed(e['Jazz at the winery'], ME, '2026-10-09 07:05');
  await signIn(ME, ['live_music', 'bars']);
  assert.deepEqual(await picks('2026-10-09 07:20'), ['Jazz at the winery'], 'the visit you are on');
  assert.deepEqual(await picks('2026-10-09 08:00'), ['Pancake breakfast', 'Fix-It Clinic', 'Jazz at the winery'], 'the next');
  // Passed again in the list at 8:02: they stay.
  await viewed(e['Jazz at the winery'], ME, '2026-10-09 08:02');
  await signIn(ME, ['live_music', 'bars']);
  assert.deepEqual(await picks('2026-10-09 08:12'), ['Pancake breakfast', 'Fix-It Clinic', 'Jazz at the winery'], 'seen again');
});

test('Event of the day: your game that is over holds nothing back, as the app passes over it (event-of-the-day 05)', async () => {
  const e = await offTheList();
  await standouts('2026-10-09', []);
  await db.query(`delete from public.daily_standouts where event_id = $1`, [e['Watch party']]);
  await db.query(`insert into public.daily_standouts (town, day, event_id, rank, why) values ('st-joseph-mn', '2026-10-09', $1, 9, 'why')`, [e.game]);
  await signIn(ME, ['watch_sports']);
  assert.deepEqual(await picks('2026-10-09 07:00'), ['Cathedral Volleyball vs Sartell']);
  await db.exec('reset role');
  await db.query(`update public.club_events set final_score = '{3,1}' where id = $1`, [e.game]);
  await signIn(ME, ['watch_sports']);
  assert.ok((await picks('2026-10-09 07:00')).includes('Pancake breakfast'), 'its final is in');
});

test('Event of the day: a friend Going counts as one, and Going yourself moves nothing (event-of-the-day 05)', async () => {
  await reset();
  // Tomorrow, as friends Going are read against the real clock.
  const mic = await add('Open mic', day(1), { start_time: '6 PM', source_name: 'Open mic' });
  await tagged(mic, ['live_music']);
  const jam = await add('Jam night', day(1), { start_time: '6 PM', source_name: 'Jam night' });
  await tagged(jam, ['live_music']);
  const fair = await add('Fall fair', day(1), { start_time: '7 PM', source_name: 'Fair board' });
  await tagged(fair, ['festivals']);
  await db.query(`update public.club_events set image_url = 'https://x/a.jpg'`);
  await standouts(day(1), [fair]);
  const at = `${day(1)} 07:00`;
  await neighbour(ANNA, 'Anna Lee');
  await befriend(ME, ANNA);
  await goes(mic, ANNA);
  await signIn(ME, []);
  assert.deepEqual(await picks(at), ['Fall fair'], 'a friend Going alone');
  // To one of the morning's picks with no photo: the one with a photo keeps the evening.
  await db.exec('reset role');
  await db.query('update public.club_events set image_url = null where id = $1', [mic]);
  await db.query(`insert into public.daily_standouts (town, day, event_id, rank, why) values ('st-joseph-mn', $1, $2, 5, 'why')`, [day(1), mic]);
  await signIn(ME, []);
  assert.deepEqual(await picks(at), ['Fall fair'], 'a friend Going to one the app would pass over');
  await db.exec('reset role');
  await db.query('delete from public.daily_standouts where event_id = $1', [mic]);
  await db.query(`update public.club_events set image_url = 'https://x/a.jpg' where id = $1`, [mic]);
  await signIn(ME, ['live_music']);
  assert.deepEqual(await picks(at), ['Open mic'], 'a friend Going and one Interest: two in common');
  await goes(mic, ME);
  await signIn(ME, ['live_music']);
  assert.deepEqual(await picks(at), ['Open mic'], 'Going keeps it');
});

test('Event of the day: off the list, a followed page wins; a weekly regular and a host you said Not interested to do not (event-of-the-day 05)', async () => {
  await offTheList();
  const at = '2026-10-09 07:00';
  await db.query(`insert into public.town_pages (slug, name, source_name, town, kind) values ('lions-story', 'Lions Club', 'Lions Club', 'st-joseph-mn', 'club')`);
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id)
                  select $1, 'page', id from public.town_pages where slug = 'lions-story'`, [ME]);
  await signIn(ME, []);
  assert.deepEqual(await picks(at), ['Food drive'], 'one page followed');
  // Every Friday from now on: a regular.
  await db.exec('reset role');
  for (const d of ['2026-10-16', '2026-10-23']) await add('Jazz at the winery', d, { start_time: '6 PM', source_name: 'Jazz at the winery' });
  await signIn(ME, ['live_music', 'bars']);
  assert.deepEqual(await picks(at), ['Food drive'], 'a weekly regular never');
  // Another Event of the craft fair's host, said Not interested to.
  await db.exec('reset role');
  const other = await add('Craft class', '2026-10-12', { start_time: '1 PM', source_name: 'Craft fair' });
  await signIn(ME, ['crafts', 'families_kids']);
  assert.deepEqual(await picks(at), ['Food drive', 'Craft fair'], 'two of yours');
  await db.query('select public.set_not_interested($1)', [other]);
  assert.deepEqual(await picks(at), ['Food drive'], 'its host, said Not interested to');
  await db.exec(`reset role; delete from public.feed_actions; delete from public.town_follows; delete from public.town_pages where slug = 'lions-story'`);
});

test('Event of the day: neighbours read the standouts and never write them', async () => {
  const e = await busyFriday();
  await signIn(ME, []);
  const { rows } = await db.query('select count(*)::int as n from public.daily_standouts');
  assert.equal(rows[0].n, 5);
  await refused(`insert into public.daily_standouts (town, day, event_id, rank, why) values ('st-joseph-mn', '2026-10-09', $1, 9, 'mine')`,
                [e['Late show']]);
  // A delete under the read rule finds no row it may touch.
  await db.exec('set role authenticated');
  await db.query('delete from public.daily_standouts');
  await db.exec('reset role');
  assert.equal((await db.query('select count(*)::int as n from public.daily_standouts')).rows[0].n, 5);
});

// Town news (town-feed 35): published at a Town time, by a place, with a post to open.
async function news(title, published, more = {}) {
  const row = { category: 'business', source_name: 'The Wandering Cow', source_url: 'https://www.instagram.com/p/x/',
                status: 'published', starts_at: null, ends_on: null, interests: null, place_entry_id: null, ...more };
  await db.exec('reset role');
  await db.query(
    `insert into public.board_items (title, blurb, category, source_name, source_url, status, starts_at,
       published_at, interests, place_entry_id, ends_on)
     values ($1, $1 || ', in a line.', $2, $3, $4, $5, $6::timestamp at time zone 'America/Chicago',
             $7::timestamp at time zone 'America/Chicago', $8, $9, $10)`,
    [title, row.category, row.source_name, row.source_url, row.status, row.starts_at, published,
     row.interests, row.place_entry_id, row.ends_on]);
}
// The feed with news, as the app asks for it.
async function withNews(at) {
  const { rows } = await db.query(
    `select title, kind, reason, reason_name, source_url, description, place_picture
     from public.flat_town_feed(($1::timestamp at time zone 'America/Chicago'), true)`, [at]);
  return rows;
}
const newsTitles = async (at) => (await withNews(at)).map((r) => r.title);

test('an app that does not ask for news gets none, and signed out News is placed by its score too', async () => {
  await reset();
  await add('Bake sale', '2026-10-09', { start_time: '11 AM' });
  await news('Flight Friday', '2026-10-08 18:00', { interests: ['dining'] });
  await db.exec('set role anon');
  assert.deepEqual(await titles('2026-10-08 20:00'), ['Bake sale']);
  const rows = await withNews('2026-10-08 20:00');
  assert.deepEqual(rows.map((r) => [r.title, r.kind]), [['Flight Friday', 'news'], ['Bake sale', 'event']]);
  assert.equal(rows[0].source_url, 'https://www.instagram.com/p/x/');
  assert.equal(rows[0].description, 'Flight Friday, in a line.');
});

test('News lands by its score, your interests first, and at most one card in 5 is News (feed-learns 05)', async () => {
  await reset();
  await add('Fish fry dinner', '2026-10-08', { start_time: '7 PM', category: 'dining' });
  await add('Council meeting', '2026-10-20', { start_time: '6 PM' });
  await news('Taco Tuesday', '2026-10-08 17:00', { interests: ['dining'], source_name: 'Neighbors Route 75' });
  await news('Fall arrivals', '2026-10-08 17:50', { source_name: 'White Peony Boutique' });
  await news('Halloween cookies', '2026-10-08 17:40', { interests: ['coffee'], source_name: 'The Local Blend' });
  await signIn(ME, ['dining']);
  await news('Road closed', '2026-10-08 12:00', { category: 'road' });
  for (const n of [1, 2, 3, 4, 5, 6, 7]) await add(`Event ${n}`, '2026-10-12', { start_time: `${n} PM`, source_name: `Host ${n}` });
  const rows = await withNews('2026-10-08 18:00');
  // Fish fry dinner is live. Taco Tuesday is yours and fresh, so it leads the rest; the next two take every 5th card
  // after it, newest first; the six-hour-old road story has no spot left and waits for a later open.
  assert.deepEqual(rows.map((r) => r.title),
                   ['Fish fry dinner', 'Taco Tuesday', 'Event 1', 'Event 2', 'Event 3', 'Event 4', 'Fall arrivals', 'Event 5',
                    'Event 6', 'Event 7', 'Council meeting', 'Halloween cookies'],
                   'never two together: the stories past the spots wait for a later open');
  assert.deepEqual([rows[1].reason, rows[1].reason_name], ['interest', 'dining']);
  assert.equal(rows[6].reason, null);
});

test('a place\'s news spreads apart at the bottom, newest first', async () => {
  await reset();
  await news('Milkshake Monday', '2026-10-08 17:00');
  await news('Flight Friday', '2026-10-08 17:10');
  await news('Taco Tuesday', '2026-10-08 16:00', { source_name: 'Neighbors Route 75' });
  await db.exec('set role anon');
  assert.deepEqual(await newsTitles('2026-10-08 18:00'), ['Flight Friday', 'Taco Tuesday', 'Milkshake Monday']);
});

test('news leaves after 7 days, or once the day it is about is over', async () => {
  await reset();
  await news('Pumpkin Pie Shake', '2026-10-01 12:00');
  await news('Layer Up drop tonight', '2026-10-08 09:00', { starts_at: '2026-10-08 00:00' });
  await news('Life Saving Awards', '2026-10-08 09:00', { starts_at: '2026-10-05 00:00', category: 'announcement' });
  await db.exec('set role anon');
  assert.deepEqual((await newsTitles('2026-10-08 11:59')).sort(),
                   ['Layer Up drop tonight', 'Life Saving Awards', 'Pumpkin Pie Shake']);
  assert.deepEqual((await newsTitles('2026-10-08 12:01')).sort(), ['Layer Up drop tonight', 'Life Saving Awards']);
  assert.deepEqual(await newsTitles('2026-10-09 00:01'), ['Life Saving Awards']);
  assert.deepEqual(await newsTitles('2026-10-15 09:01'), []);
});

test('news with a date stays until midnight after it, up to 30 days (Jesse, 2026-11-06)', async () => {
  await reset();
  await news('Orchard open', '2026-10-08 09:00', { ends_on: '2026-10-25' });
  await news('Sign-up opens Oct 20', '2026-10-08 09:00', { starts_at: '2026-10-20 00:00' });
  await news('Sale ends tomorrow', '2026-10-08 09:00', { ends_on: '2026-10-09' });
  await news('Pass through spring', '2026-10-08 09:00', { ends_on: '2027-04-30' });
  await news('Over already', '2026-10-08 09:00', { ends_on: '2026-10-01' });
  await db.exec('set role anon');
  assert.deepEqual((await newsTitles('2026-10-09 23:59')).sort(),
                   ['Orchard open', 'Pass through spring', 'Sale ends tomorrow', 'Sign-up opens Oct 20']);
  assert.deepEqual((await newsTitles('2026-10-20 23:59')).sort(), ['Orchard open', 'Pass through spring', 'Sign-up opens Oct 20']);
  assert.deepEqual((await newsTitles('2026-10-21 00:01')).sort(), ['Orchard open', 'Pass through spring']);
  assert.deepEqual((await newsTitles('2026-10-25 23:59')).sort(), ['Orchard open', 'Pass through spring']);
  assert.deepEqual(await newsTitles('2026-10-26 00:01'), ['Pass through spring']);
  assert.deepEqual(await newsTitles('2026-11-07 07:00'), ['Pass through spring'], 'its 30th day');
  assert.deepEqual(await newsTitles('2026-11-07 11:00'), [], 'never past 30 days');
  const { rows: [card] } = await db.query(
    `select leaves_at from public.flat_town_feed(('2026-10-20 12:00'::timestamp at time zone 'America/Chicago'), true) where title = 'Orchard open'`);
  assert.equal(card.leaves_at.toISOString(), '2026-10-26T05:00:00.000Z', 'the card says when it goes');
});

test('a closing shows from a week before its day until midnight after its last, and other dated news as posted (Jesse, 2026-11-06)', async () => {
  await reset();
  // What apply_judged and the 12 live rows hold: posted long before, up a week before the day.
  await news('Offices Closed', '2026-11-19 00:00', { starts_at: '2026-11-26 00:00' });
  await news('Library Closed', '2026-11-18 00:00', { starts_at: '2026-11-25 00:00', ends_on: '2026-11-28' });
  await news('Long Closure', '2026-12-17 00:00', { starts_at: '2026-12-24 00:00', ends_on: '2027-01-03' });
  await news('Free pie', '2026-10-22 09:00', { starts_at: '2026-11-22 00:00' });
  await db.exec('set role anon');
  assert.deepEqual(await newsTitles('2026-11-17 23:59'), ['Free pie'], 'none yet, while other news shows');
  assert.deepEqual((await newsTitles('2026-11-18 00:01')).sort(), ['Free pie', 'Library Closed']);
  assert.deepEqual((await newsTitles('2026-11-19 00:01')).sort(), ['Free pie', 'Library Closed', 'Offices Closed']);
  assert.deepEqual((await newsTitles('2026-11-26 23:59')).sort(), ['Library Closed', 'Offices Closed']);
  assert.deepEqual(await newsTitles('2026-11-27 00:01'), ['Library Closed'], 'its one day is over');
  assert.deepEqual(await newsTitles('2026-11-28 23:59'), ['Library Closed']);
  assert.deepEqual(await newsTitles('2026-11-29 00:01'), [], 'its last day is over');
  assert.deepEqual(await newsTitles('2026-12-16 23:59'), []);
  assert.deepEqual(await newsTitles('2026-12-17 00:01'), ['Long Closure']);
  assert.deepEqual(await newsTitles('2027-01-03 23:59'), ['Long Closure']);
  assert.deepEqual(await newsTitles('2027-01-04 00:01'), []);
});

// A News counts from when the place posted it (town-feed 70; Jesse, 2026-11-16): its age, its order, its 7 days.
async function posted(title, postedAt, savedAt) {
  await db.exec('reset role');
  await db.query(`update public.board_items set posted_at = $2::timestamp at time zone 'America/Chicago',
                    created_at = $3::timestamp at time zone 'America/Chicago' where title = $1`, [title, postedAt, savedAt]);
}
test('a News counts from its post: its time, newest post first, gone 7 days after the post; one held back counts from its day', async () => {
  await reset();
  await news('Found late', '2026-11-10 07:00');
  await posted('Found late', '2026-11-06 12:00', '2026-11-10 07:00');
  await news('Found at once', '2026-11-09 08:00');
  await posted('Found at once', '2026-11-09 07:30', '2026-11-09 08:00');
  await news('No post time', '2026-11-08 08:00');
  // A closing written Nov 1 that goes up Nov 12: its post is old, but it is new on its day.
  await news('Offices Closed', '2026-11-12 00:00', { starts_at: '2026-11-26 00:00' });
  await posted('Offices Closed', '2026-10-31 09:00', '2026-11-01 06:00');
  await db.exec('set role anon');
  const at = async (now) => (await db.query(
    `select title, created_at from public.flat_town_feed(($1::timestamp at time zone 'America/Chicago'), true)`, [now])).rows;
  const rows = await at('2026-11-12 09:00');
  assert.deepEqual(rows.map((r) => r.title), ['Offices Closed', 'Found at once', 'No post time', 'Found late'],
                   'newest post first: the late find sorts by its post, under one posted after it');
  const when = Object.fromEntries(rows.map((r) => [r.title, new Date(r.created_at).toISOString()]));
  assert.equal(when['Found late'], '2026-11-06T18:00:00.000Z', 'its time is the post\'s');
  assert.equal(when['No post time'], '2026-11-08T14:00:00.000Z', 'no post time: when it went up, as before');
  assert.equal(when['Offices Closed'], '2026-11-12T06:00:00.000Z', 'held back: the day it goes up');
  assert.deepEqual((await at('2026-11-13 11:59')).map((r) => r.title).includes('Found late'), true);
  assert.deepEqual((await at('2026-11-13 12:01')).map((r) => r.title).includes('Found late'), false,
                   '7 days after its post, not after it was found');
  // A dated story's 30 days count from its post too.
  await news('Sale all month', '2026-11-10 07:00', { ends_on: '2026-12-31' });
  await posted('Sale all month', '2026-11-01 12:00', '2026-11-10 07:00');
  await db.exec('set role anon');
  assert.equal((await at('2026-12-01 11:59')).some((r) => r.title === 'Sale all month'), true);
  assert.equal((await at('2026-12-01 12:01')).some((r) => r.title === 'Sale all month'), false, '30 days after its post');
});

test('road work shows; unpublished news and news with no post to open stay out', async () => {
  await reset();
  await news('Fiber installation underway', '2026-10-08 17:00', { category: 'road', source_name: 'City of St. Joseph' });
  await news('Still being checked', '2026-10-08 17:00', { status: 'staging' });
  await news('No link', '2026-10-08 17:00', { source_url: ' ' });
  await news('Taco Tuesday', '2026-10-08 17:00', { source_name: 'Neighbors Route 75' });
  await db.exec('set role anon');
  assert.deepEqual((await newsTitles('2026-10-08 18:00')).sort(), ['Fiber installation underway', 'Taco Tuesday']);
});

test('a host you muted keeps its news out too', async () => {
  await reset();
  await news('Taco Tuesday', '2026-10-08 17:00', { source_name: 'Neighbors Route 75', interests: ['dining'] });
  await news('Flight Friday', '2026-10-08 17:00', { interests: ['dining'] });
  await signIn(ME, ['dining']);
  await db.exec('reset role');
  await db.query(`insert into public.feed_mutes (user_id, host, name) values ($1, 'Neighbors Route 75', 'Neighbors Route 75')`, [ME]);
  await db.exec('set role authenticated');
  assert.deepEqual(await newsTitles('2026-10-08 18:00'), ['Flight Friday']);
});

test('news takes the ••• too: Not interested hides that item alone, to you only; Mute its place, Events too (news-menu)', async () => {
  await reset();
  await add('Ice cream social', '2026-10-09', { start_time: '6 PM', source_name: 'The Wandering Cow' });
  await news('Flight Friday', '2026-10-08 17:00');
  await news('Milkshake Monday', '2026-10-08 16:00');
  await news('Taco Tuesday', '2026-10-08 17:00', { source_name: 'Neighbors Route 75' });
  const { rows: [{ id: flight }] } = await db.query(`select id from public.board_items where title = 'Flight Friday'`);
  const all = ['Flight Friday', 'Ice cream social', 'Milkshake Monday', 'Taco Tuesday'];
  await signIn(YOU);
  await db.query('select public.set_not_interested($1)', [flight]);
  assert.deepEqual((await newsTitles('2026-10-08 18:00')).sort(), ['Ice cream social', 'Milkshake Monday', 'Taco Tuesday']);
  // Someone else still sees it, and can't read your hide.
  await signIn('00000000-0000-0000-0000-0000000000c9');
  assert.deepEqual((await newsTitles('2026-10-08 18:00')).sort(), all);
  assert.deepEqual((await db.query('select item_id from public.news_hides')).rows, [], "nobody reads another's hides");
  // Undo brings it back.
  await signIn(YOU);
  await db.query('select public.set_not_interested($1, false)', [flight]);
  assert.deepEqual((await newsTitles('2026-10-08 18:00')).sort(), all);
  // Mute names the place as its card does, and takes its news and its Events.
  assert.equal((await db.query('select public.mute_host($1) as host', [flight])).rows[0].host, 'The Wandering Cow');
  assert.deepEqual((await db.query('select name from public.feed_mutes')).rows, [{ name: 'The Wandering Cow' }]);
  assert.deepEqual(await newsTitles('2026-10-08 18:00'), ['Taco Tuesday']);
  await db.exec('reset role; reset request.jwt.claim.sub; set role anon');
  await assert.rejects(db.query('select public.set_not_interested($1)', [flight]));
  await db.exec('reset role');
});

test('a news item shows its place\'s logo before its photo', async () => {
  await reset();
  await db.exec(`delete from public.place_photos; delete from public.places;
    insert into public.place_photos (entry_id, url, source_url, position, kind, status, width, height) values
      ('cow-wandering', 'https://x/cow-photo.webp', 'https://cow', 0, 'photo', 'live', 800, 600);
    insert into public.places (lat, lon, family, name, entry_id, search_logo) values
      (45.5, -94.3, 'business', 'The Wandering Cow', 'cow-wandering', '{"url": "https://x/cow-logo.webp", "hue": 19}');`);
  await news('Flight Friday', '2026-10-08 17:00', { place_entry_id: 'cow-wandering' });
  await news('Taco Tuesday', '2026-10-08 16:00', { source_name: 'Neighbors Route 75' });
  await db.exec('set role anon');
  const rows = await withNews('2026-10-08 18:00');
  assert.deepEqual(rows[0].place_picture, { url: 'https://x/cow-logo.webp', kind: 'logo', hue: 19 });
  assert.equal(rows[1].place_picture, null, 'no place: no picture, and the app shows its first letter');
  await db.exec('reset role; delete from public.place_photos; delete from public.places;');
});

test('an Event shows who puts it on: the logo of the place it was found on, else its group\'s place', async () => {
  await reset();
  await db.exec(`delete from public.place_photos; delete from public.places; delete from public.sources;
    insert into public.places (lat, lon, family, name, entry_id, search_logo) values
      (45.5, -94.3, 'business', 'The Wandering Cow', 'cow-wandering', '{"url": "https://x/cow-logo.webp", "hue": 19}');
    insert into public.sources (town, status, method, entry_id, url, name) values ('st-joseph-mn', 'active', 'fetch', 'cow-wandering', 'https://cow/events', 'The Wandering Cow');`);
  await add('Sundae Social', '2026-10-09', { start_time: '6 PM', source_name: 'The Wandering Cow' });
  await add('Bake sale', '2026-10-09', { start_time: '7 PM', source_name: 'Nobody Known' });
  await db.exec('set role anon');
  const { rows } = await db.query(`select title, host_picture
     from public.flat_town_feed(('2026-10-08 18:00'::timestamp at time zone 'America/Chicago'))`);
  const by = Object.fromEntries(rows.map((r) => [r.title, r.host_picture]));
  assert.deepEqual(by['Sundae Social'], { url: 'https://x/cow-logo.webp', kind: 'logo', hue: 19 },
    'sources has no read rule for neighbours, and the logo still shows');
  assert.equal(by['Bake sale'], null, 'no known host: the app shows its first letter');
  // A host the registry names differently (host-names): its entry, by the name the card shows.
  await db.exec(`reset role; insert into public.host_entries (name, entry_id) values ('Nobody Known', 'cow-wandering')`);
  await db.exec('set role anon');
  const again = await db.query(`select title, host_picture
     from public.flat_town_feed(('2026-10-08 18:00'::timestamp at time zone 'America/Chicago'))`);
  assert.equal(again.rows.find((r) => r.title === 'Bake sale').host_picture.url, 'https://x/cow-logo.webp');
  await db.exec('reset role; delete from public.host_entries;');
  await db.exec('reset role; delete from public.place_photos; delete from public.places; delete from public.sources;');
});

test('there is one get_town_feed, so every app\'s call finds it', async () => {
  // A later `create or replace function public.get_town_feed(p_now timestamptz ...)` with one
  // argument would make a second, and `{}` would fail as ambiguous for every app.
  const { rows } = await db.query(`select count(*)::int as n from pg_proc where proname = 'get_town_feed'`);
  assert.equal(rows[0].n, 1);
});

// Not interested and Mute (ticket 21). A Not interested row `at` a Town time, written as the
// database would; set_not_interested and mute_host as the app calls them.
async function notInterested(event, who, at) {
  await db.exec('reset role');
  await db.query(`insert into public.feed_actions (user_id, item_id, action, at)
                  values ($1, $2, 'not_interested', ($3::timestamp at time zone 'America/Chicago'))`, [who, event, at]);
}

test('Not interested keeps the item and every week of its series out; other hosts stay', async () => {
  await reset();
  const trivia = await add('Trivia', '2026-10-13', { start_time: '7 PM', source_name: "Loso's" });
  await add('Trivia', '2026-10-20', { start_time: '7 PM', source_name: "Loso's" });
  await add('Trivia', '2026-10-13', { start_time: '7 PM', source_name: 'Bad Habit' });
  await add('Bake sale', '2026-10-09', { start_time: '12 PM', source_name: 'Church' });
  await signIn(YOU);
  assert.equal((await titles('2026-10-08 12:00')).length, 3);
  await db.query('select public.set_not_interested($1)', [trivia]);
  const rows = await feed('2026-10-08 12:00');
  assert.deepEqual(rows.map((r) => r.title).sort(), ['Bake sale', 'Trivia']);
  // The next week's Trivia from the same host would take its place; it doesn't.
  assert.ok((await feed('2026-10-15 12:00')).every((r) => r.title !== 'Trivia' || r.day !== '2026-10-20'));
  // Undo takes it back.
  await db.query('select public.set_not_interested($1, false)', [trivia]);
  assert.equal((await titles('2026-10-08 12:00')).length, 3);
});

test("Not interested lowers its host's other Events × 0.3, and nothing else, for as long as it stands", async () => {
  await reset();
  const fair = await add('Craft fair', '2026-10-09', { start_time: '10 AM', source_name: 'Parks', category: 'arts' });
  await add('Zoo day', '2026-10-09', { start_time: '11 AM', source_name: 'Parks', category: 'outdoors' });
  await add('Gallery night', '2026-10-09', { start_time: '6 PM', source_name: 'Gallery', category: 'arts' });
  await add('Bingo', '2026-10-09', { start_time: '7 PM', source_name: "Sal's", category: 'games' });
  await notInterested(fair, YOU, '2026-10-08 12:00');
  const x = async (at) => {
    await signIn(YOU);
    await db.exec(`set request.jwt.claims = '${ADMIN}'`);
    return Object.fromEntries((await feed(at)).map((r) => [r.title, r.score.notInterested]));
  };
  assert.deepEqual(await x('2026-10-08 12:00'), { 'Zoo day': 0.3, 'Gallery night': 1, Bingo: 1 });
  // No fade (town-feed 36): 120 days on it still lowers.
  await db.exec(`reset role; update public.feed_actions set at = at - interval '120 days'`);
  assert.deepEqual(await x('2026-10-08 12:00'), { 'Zoo day': 0.3, 'Gallery night': 1, Bingo: 1 });
});

test('Not interested on a host beats its learned lift', async () => {
  await reset();
  const fair = await add('Craft fair', '2026-10-04', { start_time: '10 AM', source_name: 'Parks' });
  const movie = await add('Movie night', '2026-10-07', { start_time: '7 PM', source_name: 'Parks' });
  await add('Zoo day', '2026-10-09', { start_time: '10 AM', source_name: 'Parks' });
  await add('Bingo', '2026-10-09', { start_time: '10 AM', source_name: "Sal's" });
  await tap('event_likes', fair, YOU, '2026-10-04 12:00');
  await tap('event_likes', movie, YOU, '2026-10-07 12:00');
  await notInterested(movie, YOU, '2026-10-08 12:00');
  await signIn(YOU);
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  const rows = await feed('2026-10-08 12:00');
  const zoo = rows.find((r) => r.title === 'Zoo day');
  assert.ok(zoo.score.learned > 0);
  assert.equal(zoo.score.notInterested, 0.3);
  assert.deepEqual(rows.map((r) => r.title), ['Bingo', 'Zoo day'], 'the lift × 0.3 sits under a plain card');
});

test('a muted host never shows, to the one who muted it only; unmuting brings it back', async () => {
  await reset();
  const zoo = await add('Zoo day', '2026-10-09', { start_time: '10 AM', source_name: 'Parks' });
  await add('Movie night', '2026-10-10', { start_time: '7 PM', source_name: 'Parks' });
  await add('Bingo', '2026-10-09', { start_time: '10 AM', source_name: "Sal's" });
  await signIn(YOU);
  const { rows: [{ host }] } = await db.query('select public.mute_host($1) as host', [zoo]);
  assert.equal(host, 'Parks');
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Bingo']);
  assert.deepEqual((await db.query('select host, name from public.feed_mutes')).rows, [{ host: 'Parks', name: 'Parks' }]);
  // Someone else, and a signed-out read, still see Parks.
  await signIn('00000000-0000-0000-0000-0000000000c9');
  assert.equal((await titles('2026-10-08 12:00')).length, 3);
  assert.deepEqual((await db.query('select host from public.feed_mutes')).rows, [], "nobody reads another's mutes");
  await db.exec('reset role; reset request.jwt.claim.sub; set role anon');
  assert.equal((await titles('2026-10-08 12:00')).length, 3);
  // Unmute from the Muted list: a delete of your own row.
  await signIn(YOU);
  await db.query(`delete from public.feed_mutes where host = 'Parks'`);
  assert.equal((await titles('2026-10-08 12:00')).length, 3);
});

test("a group's Event mutes the group by the name its card shows; signed out can't hide or mute", async () => {
  await reset();
  await db.exec('reset role');
  const { rows: [{ id: club }] } = await db.query(`insert into public.clubs (name, status) values ('Rod and Gun Club', 'approved') returning id`);
  const shoot = await add('Trap shoot', '2026-10-09', { start_time: '10 AM' });
  await db.query('update public.club_events set club_id = $1, source_name = null where id = $2', [club, shoot]);
  await signIn(YOU);
  assert.equal((await db.query('select public.mute_host($1) as host', [shoot])).rows[0].host, club);
  assert.deepEqual((await db.query('select name from public.feed_mutes')).rows, [{ name: 'Rod and Gun Club' }]);
  await db.exec('reset role; reset request.jwt.claim.sub; set role anon');
  await assert.rejects(db.query('select public.set_not_interested($1)', [shoot]));
  await assert.rejects(db.query('select public.mute_host($1)', [shoot]));
  await db.exec('reset role');
});

// Onboarding ticket 19: under 18 never sees what its place keeps to 18+ or 21+.
async function born(id, birthday, interests = []) {
  await signIn(id, interests);
  await db.exec('reset role');
  await db.query('update public.town_profiles set birthday = $2 where user_id = $1', [id, birthday]);
  await db.exec(`set role authenticated; set request.jwt.claim.sub = '${id}'`);
}

test('under 18 never sees an Event or news its place or host keeps to 18+ or 21+', async () => {
  await reset();
  await db.exec(`delete from public.place_photos; delete from public.places;
    insert into public.places (lat, lon, family, name, entry_id, adults_only) values (45.5, -94.3, 'business', 'The Middy', 'middy', true),
      (45.5, -94.3, 'business', 'Sal''s Bar & Grill', 'bar-grill-sals', false);`);
  const middy = await add('Trivia night', '2026-10-09', { start_time: '7 PM', source_name: 'The Middy' });
  await add('Bingo Night', '2026-10-09', { start_time: '6 PM', source_name: "Sal's Bar and Grill" });
  const label = await add('Comedy show', '2026-10-09', { start_time: '8 PM', source_name: "Sal's Bar and Grill" });
  await add('Bake sale', '2026-10-09', { start_time: '11 AM' });
  await add('Haunted hayride', '2026-10-09', { start_time: '5 PM' });
  // Enough Events to leave News its two spots.
  for (const n of [1, 2, 3]) await add(`Walk ${n}`, '2026-10-09', { start_time: `${n} PM`, source_name: `Walkers ${n}` });
  await db.exec('reset role');
  await db.query(`update public.club_events set description = 'Tickets $18 and up at the door.' where title = 'Haunted hayride'`);
  await db.query(`update public.club_events set place_entry_id = 'middy' where id = $1`, [middy]);
  await db.query(`update public.club_events set place_entry_id = 'bar-grill-sals', description = 'Ages 21+ only.' where id = $1`, [label]);
  await news('Happy hour', '2026-10-08 17:00', { source_name: 'The Middy', place_entry_id: 'middy' });
  await news('Flight Friday', '2026-10-08 17:00');
  const walks = ['Walk 1', 'Walk 2', 'Walk 3'];
  const grown = ['Bake sale', 'Bingo Night', 'Comedy show', 'Haunted hayride', 'Trivia night', 'Flight Friday', 'Happy hour', ...walks];

  await db.exec('set role anon');
  assert.deepEqual((await newsTitles('2026-10-08 18:00')).sort(), [...grown].sort());
  await born(ME, '2010-03-01');   // 16
  assert.deepEqual((await newsTitles('2026-10-08 18:00')).sort(), ['Bake sale', 'Bingo Night', 'Flight Friday', 'Haunted hayride', ...walks].sort());
  assert.deepEqual((await titles('2026-10-08 18:00')).sort(), ['Bake sale', 'Bingo Night', 'Haunted hayride', ...walks].sort());
  await born(ME, '2008-10-08');   // 18 today
  assert.deepEqual((await newsTitles('2026-10-08 18:00')).sort(), [...grown].sort());
  await born(ME, '2008-10-09');   // 18 tomorrow
  assert.equal((await newsTitles('2026-10-08 18:00')).length, 7);
  await db.exec('reset role; update public.town_profiles set birthday = null');
  await db.exec(`set role authenticated; set request.jwt.claim.sub = '${ME}'`);
  assert.equal((await newsTitles('2026-10-08 18:00')).length, grown.length);
  await db.exec('reset role; delete from public.places');
});

test('a birthday is read by its own account only', async () => {
  await reset();
  const other = '00000000-0000-0000-0000-00000000000b';
  await born(ME, '1990-05-04');
  assert.deepEqual((await db.query('select birthday::text as b from public.town_profiles')).rows, [{ b: '1990-05-04' }]);
  await signIn(other);
  assert.deepEqual((await db.query('select birthday from public.town_profiles where user_id = $1', [ME])).rows, []);
  await db.exec('reset role');
  await assert.rejects(db.query(`update public.town_profiles set birthday = '1899-12-31' where user_id = $1`, [ME]));
});

// Followed activities (school-activities 03): an activity starred on a school's page, or the whole
// school, lifts its Events and says so; a followers-only Event reaches only them.
async function follow(who, type, team, activity) {
  await db.exec('reset role');
  const id = activity
    ? (await db.query(`select id from public.team_activities where team_id = $1 and name = $2`, [team, activity])).rows[0].id
    : (await db.query(`select uuid from public.teams where id = $1`, [team])).rows[0].uuid;
  await people(db, who);
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id) values ($1, $2, $3)`, [who, type, id]);
}
async function schools() {
  await db.exec(`reset role; insert into public.teams (id, name, short_name, local) values
    ('cathedral', 'Cathedral', 'Cathedral', true), ('sartell', 'Sartell', 'Sartell', true),
    ('apollo', 'Apollo', 'Apollo', true) on conflict do nothing`);
}
// A game, Big (Importance 4) unless the story says: only a Big game reaches whoever follows neither team (game-card 38).
async function game(title, date, sport, teams, more = {}) {
  const id = await add(title, date, { start_time: '7 PM', ...more });
  await db.query(`update public.club_events set sport = $2, team_ids = $3, followers_only = $4, importance = $5
                  where id = $1`, [id, sport, teams, more.followersOnly ?? false,
                                   more.importance ?? (more.followersOnly ? null : 4)]);
  return id;
}
const why = async (at) => Object.fromEntries((await feed(at)).map((r) => [r.title, [r.reason, r.reason_name]]));

test('an activity you follow lifts its games and says so; following the whole school covers every activity', async () => {
  await reset();
  await schools();
  await game('Cathedral Volleyball vs Sartell', '2026-10-09', 'Volleyball', ['cathedral', 'sartell']);
  await add('Fall fair', '2026-10-09', { start_time: '7 PM' });
  await follow(ME, 'activity', 'cathedral', 'Volleyball (girls)');
  await signIn(ME);
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  const rows = await feed('2026-10-08 12:00');
  assert.deepEqual(rows.map((r) => [r.title, r.reason, r.reason_name, r.score.follow]), [
    ['Cathedral Volleyball vs Sartell', 'follow', 'Cathedral Volleyball (girls)', 3],
    ['Fall fair', 'tomorrow', null, 0]]);
  await db.exec('reset request.jwt.claims');
  await db.exec(`reset role; delete from public.town_follows`);
  await follow(ME, 'team', 'cathedral');
  await signIn(ME);
  assert.deepEqual((await why('2026-10-08 12:00'))['Cathedral Volleyball vs Sartell'], ['follow', 'Cathedral']);
  await db.exec(`reset role; reset request.jwt.claim.sub; set role anon`);
  assert.deepEqual((await why('2026-10-08 12:00'))['Cathedral Volleyball vs Sartell'], ['tomorrow', null]);
});

test('a followers-only Event reaches only those following its activity or its school', async () => {
  await reset();
  await schools();
  await game('Cathedral Volleyball vs Sartell', '2026-10-09', 'Volleyball', ['cathedral', 'sartell'],
             { followersOnly: true });
  await add('Fall fair', '2026-10-09');
  const OTHER = '00000000-0000-0000-0000-00000000000b';
  const SCHOOL = '00000000-0000-0000-0000-00000000000c';
  await follow(ME, 'activity', 'cathedral', 'Volleyball (girls)');
  await follow(OTHER, 'activity', 'cathedral', 'Football');
  await follow(SCHOOL, 'team', 'sartell');
  await db.exec('set role anon');
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Fall fair'], 'signed out never sees it');
  await signIn(OTHER);
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Fall fair'], "another activity's follower doesn't");
  await signIn(ME);
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Cathedral Volleyball vs Sartell', 'Fall fair']);
  await signIn(SCHOOL);
  assert.deepEqual((await why('2026-10-08 12:00'))['Cathedral Volleyball vs Sartell'], ['follow', 'Sartell'],
                   'the other school, followed whole');
});

// Varsity only (game-card 46): a followed team's JV, squad and grade games stay out of the Town feed.
test("a followed school's JV, squad, grade and middle school games stay out of the Town feed; varsity and Big stay", async () => {
  await reset();
  await schools();
  const games = ['Cathedral Volleyball vs Sartell', 'Boys Hockey vs Sartell · JV', 'Boys Basketball vs Sartell · C2-squad',
                 'Girls Basketball vs Sartell · 8th Grade', 'Adapted Floor Hockey vs Sartell · CI'];
  for (const t of games) await game(t, '2026-10-09', 'Basketball', ['cathedral', 'sartell'], { followersOnly: true });
  const ms = await game('Wrestling vs Sartell', '2026-10-09', 'Wrestling', ['cathedral', 'sartell'], { followersOnly: true });
  await db.query(`update public.club_events set interests = '{watch_sports,middle_school}', interests_tagged_at = now()
                  where id = $1`, [ms]);
  await game('Football vs Sartell · JV', '2026-10-09', 'Football', ['cathedral', 'sartell'], { importance: 5 });
  await follow(ME, 'team', 'cathedral');
  await signIn(ME);
  assert.deepEqual((await titles('2026-10-08 12:00')).sort(),
                   ['Adapted Floor Hockey vs Sartell · CI', 'Cathedral Volleyball vs Sartell', 'Football vs Sartell · JV']);
});

// Hello pills only for what relates to you (added-pill 09; Jesse, 2027-01-01): "you might follow ROCORI, but you might
// not want anything to do with gymnastics". The card says which of a followed school's Events are one activity's.
test("a school followed whole marks its one sport's, band's or club's Events; its own, a parade and a starred one stay plain", async () => {
  await reset();
  await schools();
  await db.exec(`insert into public.teams (id, name, short_name, local, town) values
    ('joes', 'St. Joseph Joes', 'Joes', true, 'St. Joseph'), ('rogers', 'Rogers', 'Rogers', false, null) on conflict do nothing`);
  const DAY = '2026-10-09';
  const one = async (title, more) => {
    const id = await add(title, DAY, { start_time: '7 PM' });
    await db.query(`update public.club_events set activity_team = $2, activity_name = $3, interests = $4, interests_tagged_at = now(), importance = 4
                    where id = $1`, [id, more.team, more.activity ?? null, more.interests ?? []]);
  };
  await game('Cathedral Volleyball vs Sartell', DAY, 'Volleyball', ['cathedral', 'sartell']);
  await game('Cathedral Girls Basketball vs Sartell', DAY, 'Girls Basketball', ['cathedral', 'sartell']);
  await game('Joes vs Rogers', DAY, 'Baseball', ['joes', 'rogers']);
  await one('Fall Band Concert', { team: 'cathedral', activity: 'Band' });
  await one('Homecoming Parade', { team: 'cathedral', activity: 'Band' });
  await one('Football parade', { team: 'cathedral', interests: ['watch_sports'] });
  await one('Swim invite', { team: 'cathedral', interests: ['watch_sports'] });
  await one('Kindergarten Signing Day', { team: 'cathedral' });
  const marked = async () => Object.fromEntries((await db.query(
    `select f.card->>'title' as title, f.card->'one_activity' as one, f.reason_name as named
     from public.get_town_feed(('2026-10-08 12:00'::timestamp at time zone 'America/Chicago')) f where f.kind = 'event'`)).rows
    .map((r) => [r.title, [r.named, r.one]]));
  await follow(ME, 'team', 'cathedral');
  await follow(ME, 'team', 'joes');
  await follow(ME, 'activity', 'cathedral', 'Volleyball (girls)');
  await signIn(ME);
  assert.deepEqual(await marked(), {
    'Cathedral Volleyball vs Sartell': ['Cathedral Volleyball (girls)', null],
    'Cathedral Girls Basketball vs Sartell': ['Cathedral', true],
    'Joes vs Rogers': ['Joes', null],
    'Fall Band Concert': ['Cathedral', true],
    'Homecoming Parade': ['Cathedral', null],
    'Football parade': ['Cathedral', null],
    'Swim invite': ['Cathedral', true],
    'Kindergarten Signing Day': ['Cathedral', null] });
  await db.exec(`reset role; reset request.jwt.claim.sub; set role anon`);
  assert.ok(Object.values(await marked()).every(([, one]) => one === null), 'signed out, nothing is marked');
});

test("the hello pill's finals are your starred sports' and town teams', one row a game; a school followed whole has none", async () => {
  await reset();
  await schools();
  await db.exec(`insert into public.teams (id, name, short_name, local, town) values
    ('joes', 'St. Joseph Joes', 'Joes', true, 'St. Joseph'), ('rogers', 'Rogers', 'Rogers', false, null),
    ('st-cloud', 'St. Cloud', 'St. Cloud', false, null) on conflict do nothing`);
  const played = async (title, sport, teams, more = '') => {
    const id = await game(title, '2026-10-07', sport, teams);
    await db.query(`update public.club_events set final_score = array[3, 1], final_checked_at = now() ${more} where id = $1`, [id]);
  };
  await played('Cathedral Volleyball vs Sartell', 'Volleyball', ['cathedral', 'sartell']);
  await played('Sartell Girls Basketball vs Cathedral', 'Girls Basketball', ['sartell', 'cathedral']);
  await played('Sartell Wrestling vs St. Cloud', 'Wrestling', ['sartell', 'st-cloud']);
  await played('Rogers vs Joes', 'Baseball', ['rogers', 'joes']);
  await played('Cathedral Volleyball vs Apollo', 'Volleyball', ['cathedral', 'apollo'], ', cancelled_at = now()');
  const finals = async () => Object.fromEntries((await db.query(
    `select e.title, f.mine from public.my_team_finals(now() - interval '1 hour') f join public.club_events e on e.id = f.event_id`)).rows
    .map((r) => [r.title, r.mine]));
  await follow(ME, 'team', 'cathedral');
  await signIn(ME);
  assert.deepEqual(await finals(), {}, 'the whole school');
  await follow(ME, 'team', 'joes');
  await signIn(ME);
  assert.deepEqual(await finals(), { 'Rogers vs Joes': 1 }, 'a town team is its one sport');
  await follow(ME, 'activity', 'cathedral', 'Volleyball (girls)');
  await follow(ME, 'activity', 'cathedral', 'Wrestling');
  await signIn(ME);
  assert.deepEqual(await finals(), { 'Rogers vs Joes': 1, 'Cathedral Volleyball vs Sartell': 0, 'Sartell Wrestling vs St. Cloud': 1 },
    "a starred sport's, a co-op's side too");
  await follow(ME, 'activity', 'sartell', 'Volleyball (girls)');
  await signIn(ME);
  const { rows } = await db.query(`select mine from public.my_team_finals(now() - interval '1 hour') f
                                   join public.club_events e on e.id = f.event_id where e.title ~ 'Volleyball'`);
  assert.deepEqual(rows, [{ mine: 0 }], 'both sides starred: one row');
});

// A whole school followed (town-feed 67): the feed keeps a row only for its activities that play under another
// team's name, since the school's own id already names the rest.
test("following a school lifts the games its activities play under another team's name, and no other game", async () => {
  await reset();
  await schools();
  await db.exec(`insert into public.teams (id, name, short_name, local) values
    ('cathedral', 'Cathedral', 'Cathedral', true), ('st-cloud', 'St. Cloud', 'St. Cloud', false) on conflict do nothing`);
  // Cathedral's Girls Tennis and Wrestling play as the St. Cloud co-op (coop); its Girls Basketball is its own.
  await game('St. Cloud Girls Tennis vs Sartell', '2026-10-09', 'Girls Tennis', ['st-cloud', 'sartell']);
  await game('St. Cloud Wrestling vs Sartell', '2026-10-09', 'Wrestling', ['st-cloud', 'sartell']);
  await game('Cathedral Girls Basketball vs Sartell', '2026-10-09', 'Girls Basketball', ['cathedral', 'sartell']);
  await game('Apollo Football vs Sartell', '2026-10-09', 'Football', ['apollo', 'sartell']);
  await follow(ME, 'team', 'cathedral');
  await signIn(ME);
  assert.deepEqual(await why('2026-10-08 12:00'), {
    'St. Cloud Girls Tennis vs Sartell': ['follow', 'Cathedral'],
    'St. Cloud Wrestling vs Sartell': ['follow', 'Cathedral'],
    'Cathedral Girls Basketball vs Sartell': ['follow', 'Cathedral'],
    'Apollo Football vs Sartell': ['tomorrow', null] });
  await follow(ME, 'activity', 'cathedral', 'Girls Basketball');
  await signIn(ME);
  assert.deepEqual((await why('2026-10-08 12:00'))['Cathedral Girls Basketball vs Sartell'],
                   ['follow', 'Cathedral Girls Basketball'], 'a starred activity names itself before its school');
  // Two schools followed that share a game: the school the game names, before the one playing under its name.
  await follow(ME, 'team', 'apollo');
  await signIn(ME);
  assert.deepEqual(await why('2026-10-08 12:00'), {
    'St. Cloud Girls Tennis vs Sartell': ['follow', 'Apollo'],
    'St. Cloud Wrestling vs Sartell': ['follow', 'Apollo'],
    'Cathedral Girls Basketball vs Sartell': ['follow', 'Cathedral Girls Basketball'],
    'Apollo Football vs Sartell': ['follow', 'Apollo'] });
});

// A followed game names the side you follow (daily-tab 27): a co-op plays under another team's name, so the app
// can't find your side by the followed name. Only for the caller, and only a game lifted by a school or activity.
test("a followed game's card names the caller's side as game.mine, a co-op's team too", async () => {
  await reset();
  await schools();
  await db.exec(`insert into public.teams (id, name, short_name, local) values
    ('cathedral', 'Cathedral', 'Cathedral', true), ('st-cloud', 'St. Cloud', 'St. Cloud', false) on conflict do nothing`);
  await game('St. Cloud Wrestling vs Sartell', '2026-10-09', 'Wrestling', ['st-cloud', 'sartell']);
  await game('Cathedral Girls Basketball vs Sartell', '2026-10-09', 'Girls Basketball', ['cathedral', 'sartell']);
  await game('Apollo Football vs Sartell', '2026-10-09', 'Football', ['apollo', 'sartell']);
  // Found on Cathedral's own calendar: the school is named as the Event's activity_team, but plays as St. Cloud.
  const listed = await game('Cathedral-listed Wrestling vs Tech', '2026-10-09', 'Wrestling', ['st-cloud', 'tech']);
  await db.query(`update public.club_events set activity_team = 'cathedral' where id = $1`, [listed]);
  await follow(ME, 'team', 'cathedral');
  const uuid = async (id) => (await db.query('select uuid from public.teams where id = $1', [id])).rows[0].uuid;
  const [stCloud, cathedral] = [await uuid('st-cloud'), await uuid('cathedral')];
  const games = async () => (await db.query(`select title, game from public.flat_town_feed(
    ('2026-10-08 12:00'::timestamp at time zone 'America/Chicago'))`)).rows;
  await signIn(ME);
  const mine = Object.fromEntries((await games()).map((r) => [r.title, r.game?.mine ?? null]));
  assert.deepEqual(mine, { 'St. Cloud Wrestling vs Sartell': stCloud, 'Cathedral Girls Basketball vs Sartell': cathedral,
                           'Apollo Football vs Sartell': null, 'Cathedral-listed Wrestling vs Tech': stCloud });
  await db.exec('reset role; reset request.jwt.claim.sub; set role anon');
  assert.ok((await games()).every((r) => r.game.mine === undefined), 'signed out, no side');
});

// The follow check's speed (town-feed 67). Live, a neighbour who followed a whole school had activity_has_event
// asked about each of its 45 activities for each of 1,421 school Events: 16 s a read, past the 8 s a signed-in
// read gets, so their feed stopped for two days. The check now runs only for an activity whose team the Event
// names and whose name could be the Event's. Judged against the same Town read by a neighbour who follows
// nothing, back to back, so the machine's speed moves both alike: 26 times as long before the change, 1.5 to
// 1.6 after (Mac, 2026-11-14, four runs). The bar is twice the after.
const FOLLOWER_TIMES = 3;
test('following a school and an activity keeps the feed near the speed of following nothing', async () => {
  await reset();
  // 700 games in eight weeks, spread over the ten local schools and ten sports, as a real season is.
  const SCHOOLS = ['apollo', 'cathedral', 'kennedy', 'rocori', 'saint-benedict', 'saint-johns', 'sartell',
                   'sauk-rapids-rice', 'tech', 'apollo-cathedral'];
  const SPORTS = ['Girls Soccer', 'Boys Soccer', 'Football', 'Volleyball', 'Girls Tennis', 'Wrestling',
                  'Girls Basketball', 'Boys Basketball', 'Girls Swimming', 'Boys Hockey'];
  await db.query(`insert into public.teams (id, name, short_name, local)
                  select s, s, s, true from unnest($1::text[]) s on conflict do nothing`, [SCHOOLS]);
  await db.query(`
    insert into public.club_events (status, title, event_date, source_name, start_time, sport, team_ids, created_at,
                                    importance)
    select 'approved', 'Game ' || g, date '2026-10-08' + (g % 56), 'School ' || (g % 10), (g % 12 + 1) || ' PM',
           ($2::text[])[(g / 7) % 10 + 1],
           array[($1::text[])[g % 10 + 1], ($1::text[])[(g % 10 + 1 + (g / 10) % 9) % 10 + 1]],
           timestamptz '2026-09-01 12:00-05',
           -- Big, so following nothing reads the same 700 (game-card 38): the bar is about the follow's cost.
           4
    from generate_series(1, 700) g`, [SCHOOLS, SPORTS]);
  await db.exec('analyze');
  const FAN = '00000000-0000-0000-0000-00000000000b';
  const NOBODY = '00000000-0000-0000-0000-00000000000c';
  await follow(FAN, 'team', 'apollo');
  await follow(FAN, 'activity', 'apollo', 'Girls Soccer');
  const read = async (who) => {
    await signIn(who);
    const t0 = performance.now();
    const { rows } = await db.query(
      `select reason from public.get_town_feed(('2026-10-08 12:00'::timestamp at time zone 'America/Chicago'))`);
    return { ms: performance.now() - t0, follows: rows.filter((r) => r.reason === 'follow').length };
  };
  await read(NOBODY); // warm up
  const pairs = [];
  for (let i = 0; i < 5; i++) {
    const nobody = await read(NOBODY);
    const fan = await read(FAN);
    pairs.push({ fan: fan.ms, nobody: nobody.ms, follows: fan.follows });
  }
  const mid = (xs) => xs.sort((a, b) => a - b)[2];
  const times = mid(pairs.map((p) => p.fan / p.nobody));
  console.log(`  get_town_feed following a school and an activity: median ${mid(pairs.map((p) => p.fan)).toFixed(1)} ms, ` +
              `following nothing ${mid(pairs.map((p) => p.nobody)).toFixed(1)} ms, ${times.toFixed(2)} times as long`);
  assert.ok(pairs[0].follows > 20, `${pairs[0].follows} Events lifted by the follows`);
  assert.ok(times < FOLLOWER_TIMES, `${times.toFixed(2)} times as long as following nothing, bar ${FOLLOWER_TIMES}`);
});

test("a concert lands on its activity by Bound's name: Choir is never Chamber Choir, Drama is Theatre/Drama", async () => {
  await reset();
  await schools();
  for (const [title, name] of [['Fall Choir Concert', 'Choir'], ['The SpongeBob Musical', 'Drama']]) {
    const id = await add(title, '2026-10-09', { start_time: '7 PM', source_name: 'Apollo High School' });
    await db.query(`update public.club_events set followers_only = true, activity_team = 'apollo', activity_name = $2
                    where id = $1`, [id, name]);
  }
  const CHAMBER = '00000000-0000-0000-0000-00000000000b';
  await follow(ME, 'activity', 'apollo', 'Choir');
  await follow(ME, 'activity', 'apollo', 'Theatre/Drama');
  await follow(CHAMBER, 'activity', 'apollo', 'Chamber Choir');
  await signIn(ME);
  assert.deepEqual(await why('2026-10-08 12:00'), {
    'Fall Choir Concert': ['follow', 'Apollo Choir'], 'The SpongeBob Musical': ['follow', 'Apollo Theatre/Drama'] });
  await signIn(CHAMBER);
  assert.deepEqual(await titles('2026-10-08 12:00'), []);
});

test('what you follow says so before an interest it matches', async () => {
  await reset();
  await schools();
  await game('Cathedral Volleyball vs Sartell', '2026-10-09', 'Volleyball', ['cathedral', 'sartell'],
             { category: 'watch_sports' });
  await follow(ME, 'activity', 'cathedral', 'Volleyball (girls)');
  await signIn(ME, ['watch_sports']);
  assert.deepEqual((await why('2026-10-08 12:00'))['Cathedral Volleyball vs Sartell'],
                   ['follow', 'Cathedral Volleyball (girls)']);
});

// A followers-only Event (BP app event-of-the-day 01; school-activities 03 before it: never, "even for its followers").
test("Event of the day: a followers-only game is its follower's; a followers-only Event that is not sports is nobody's, its follower included", async () => {
  await reset();
  await schools();
  await game('Cathedral Volleyball at Sartell', '2026-10-09', 'Volleyball', ['cathedral', 'sartell'],
             { followersOnly: true });
  await follow(ME, 'activity', 'cathedral', 'Volleyball (girls)');
  await signIn(ME);
  assert.deepEqual(await titles('2026-10-09 12:00'), ['Cathedral Volleyball at Sartell']);
  assert.deepEqual(await picks('2026-10-09 12:00'), ['Cathedral Volleyball at Sartell'], 'the game, for its follower');
  await db.exec('reset role');
  const banquet = await add('Volleyball banquet', '2026-10-09', { start_time: '6 PM', source_name: 'Cathedral' });
  await db.query(`update public.club_events set followers_only = true, activity_team = 'cathedral',
                  activity_name = 'Volleyball (girls)' where id = $1`, [banquet]);
  await standouts('2026-10-09', [banquet]);
  await signIn(ME);
  assert.ok((await titles('2026-10-09 12:00')).includes('Volleyball banquet'), 'the banquet is in its follower\'s Town feed');
  assert.deepEqual(await picks('2026-10-09 12:00'), [], 'the banquet is the only standout: no Event of the day');
});

// Games leave the Town feed (BP app game-card 38, Jesse 2026-11-30: "leaves town feed but people can find games in bp
// tab"): a game reaches it only for whoever follows one of its teams, or that sport of one, unless it is a Big game.
test('a game reaches the Town feed only for its teams\' followers unless it is Big, far away too; Going or a friend never keeps one; no middle school game; Later Events the same; the Event of the day\'s game is its followers\' too (game-card 38, 46; town-feed 92; event-of-the-day 01)', async () => {
  await reset();
  await schools();
  const plain = await game('Cathedral Volleyball vs Sartell', day(1), 'Volleyball', ['cathedral', 'sartell'],
                           { importance: 3 });
  await game('Sartell Football vs Apollo: Homecoming', day(1), 'Football', ['sartell', 'apollo'], { importance: 4 });
  await game('Apollo Football at Cathedral: Section Final', day(1), 'Football', ['apollo', 'cathedral'],
             { importance: 5, followersOnly: true });
  const young = await game('Sartell 7th Grade Volleyball vs Apollo', day(1), 'Volleyball', ['sartell', 'apollo'],
                           { importance: 2 });
  await tagged(young, ['watch_sports', 'middle_school'], 2);
  const hockey = await game('Apollo Hockey vs Sartell', day(1), 'Hockey', ['apollo', 'sartell'], { importance: 3 });
  await add('Fall fair', day(1), { start_time: '7 PM' });
  const BIG = ['Apollo Football at Cathedral: Section Final', 'Fall fair', 'Sartell Football vs Apollo: Homecoming'];
  const seen = async (interests = []) => { await signIn(ME, interests); return (await titles(nowTown())).sort(); };
  const plus = (...more) => [...BIG, ...more].sort();
  assert.deepEqual(await seen(), BIG, 'following nothing: the Big games, a far-away one too, and no other game');
  await follow(ME, 'activity', 'cathedral', 'Volleyball (girls)');
  assert.deepEqual(await seen(), plus('Cathedral Volleyball vs Sartell'), 'following its sport at Cathedral');
  await db.exec('reset role; delete from public.town_follows');
  await follow(ME, 'team', 'sartell');
  assert.deepEqual(await seen(), plus('Apollo Hockey vs Sartell', 'Cathedral Volleyball vs Sartell'),
                   'following Sartell: every varsity game it plays, no middle school game (game-card 46)');
  await db.exec('reset role; delete from public.town_follows');
  assert.deepEqual(await seen(['middle_school']), BIG, 'a middle school game, even for whoever picked it (game-card 46)');
  // Going, a Heart, a friend Going: none keeps a game (Jesse: "town feed is more new things").
  await goes(plain, ME);
  await neighbour(ANNA, 'Anna Lee');
  await befriend(ME, ANNA);
  await goes(hockey, ANNA);
  await db.query(`insert into public.event_likes (event_id, user_id) values ($1, $2)`, [plain, ME]);
  assert.deepEqual(await seen(), BIG, 'Going, a friend Going, a Heart');
  await db.exec('reset role; delete from public.event_rsvps; delete from public.event_likes');
  // Later Events go by the same rule since the mix (town-feed 92): a game not yet at its show-from day is there for its
  // teams' followers, and a Big one for everyone.
  await game('Cathedral Volleyball vs Apollo', day(29), 'Volleyball', ['cathedral', 'apollo'], { importance: 3 });
  await game('Apollo Football vs Cathedral', day(29), 'Football', ['apollo', 'cathedral']);
  await signIn(ME);
  assert.deepEqual((await later(nowTown())).sort(), ['Apollo Football vs Cathedral'], 'Later Events: the Big game only');
  await follow(ME, 'team', 'apollo');
  await signIn(ME);
  assert.deepEqual((await later(nowTown())).sort(), ['Apollo Football vs Cathedral', 'Cathedral Volleyball vs Apollo'],
                   "Later Events: and your team's");
  await db.exec('reset role; delete from public.town_follows');
  // The Event of the day went by "they stay" (Jesse, 2026-11-30) until the Block Party tab left; now the day's
  // standout game is for its teams' followers there too (event-of-the-day 01, Jesse 2026-12-23).
  await standouts(day(1), [plain]);
  await signIn(ME);
  assert.deepEqual(await picks(`${day(1)} 12:00`), [], 'following nothing: no game');
  await follow(ME, 'activity', 'cathedral', 'Volleyball (girls)');
  await signIn(ME);
  assert.deepEqual(await picks(`${day(1)} 12:00`), ['Cathedral Volleyball vs Sartell'], 'following its team');
});

// A meet is for every school of ours in it (BP app town-feed 95; Jesse, 2026-12-18): the league lists Apollo at Sartell's
// CLC Dance Team, so a follower of Apollo, or of Apollo's dance team, sees it; one of a school not in it, of another
// Apollo team or of nothing doesn't.
test('a meet reaches the followers of every school in it, and nobody else (town-feed 95)', async () => {
  await reset();
  await schools();
  const meet = await add('CLC Dance Team', day(1), { start_time: '7 PM', source_name: 'Sartell High School' });
  await db.query(`update public.club_events set followers_only = true, activity_team = 'sartell', activity_name = 'Dance',
                  meet_teams = '{apollo,sartell}' where id = $1`, [meet]);
  const seen = async (type, team, activity) => {
    await db.exec('reset role; delete from public.town_follows');
    if (type) await follow(ME, type, team, activity);
    await signIn(ME);
    return why(nowTown());
  };
  assert.deepEqual(await seen(), {}, 'following nothing');
  assert.deepEqual(await seen('team', 'cathedral'), {}, 'following a school not in it');
  assert.deepEqual(await seen('team', 'apollo'), { 'CLC Dance Team': ['follow', 'Apollo'] }, 'a school in it, not its host');
  assert.deepEqual(await seen('activity', 'apollo', 'Dance'), { 'CLC Dance Team': ['follow', 'Apollo Dance'] },
                   "that school's team in it");
  assert.deepEqual(await seen('activity', 'apollo', 'Wrestling'), {}, 'another of its teams');
  assert.deepEqual(await seen('team', 'sartell'), { 'CLC Dance Team': ['follow', 'Sartell'] }, 'its host, as before');
});

// A game or meet is the Event of the day only for its own people (BP app event-of-the-day 01; Jesse, 2026-12-23: games
// "should only really show to people who are following or are interested in that type of sports. But like things for
// the community are more events of the day"). Each story: a sports Event the job ranked first and the Fall fair second,
// both in the evening. The Town feed's own rule for games is the stories' above and does not move.
const FRIDAY = '2026-10-09';
const NOON = `${FRIDAY} 12:00`;
const FAIR = ['Fall fair'];
async function gameNight(title = 'Cathedral Volleyball vs Sartell', more = {}) {
  await reset();
  await schools();
  const g = await game(title, FRIDAY, 'Volleyball', ['cathedral', 'sartell'], { importance: 3, category: 'watch_sports', ...more });
  const fair = await add('Fall fair', FRIDAY, { start_time: '6 PM', source_name: 'Fair board' });
  await tagged(fair, ['festivals']);
  await db.exec(`update public.club_events set image_url = 'https://x/a.jpg'`);
  await standouts(FRIDAY, [g, fair]);
  return { g, fair };
}
// The picks of someone who follows this and picked these Interests; `null` is a signed-out phone.
async function picksOf(who, { interests = [], follows = [] } = {}) {
  await db.exec('reset role; delete from public.town_follows');
  if (who === null) { await db.exec('reset request.jwt.claim.sub; set role anon'); return picks(NOON); }
  for (const f of follows) await follow(who, ...f);
  await signIn(who, interests);
  return picks(NOON);
}

test("Event of the day: a plain game is for its teams' followers and a Watch sports pick; everyone else gets the community Event", async () => {
  await gameNight();
  const GAME = ['Cathedral Volleyball vs Sartell'];
  assert.deepEqual(await picksOf(null), FAIR, 'signed out');
  assert.deepEqual(await picksOf(ME), FAIR, 'following nothing, no Interests');
  assert.deepEqual(await titles(NOON), FAIR, 'and their Town feed is as before: no plain game');
  assert.deepEqual(await picksOf(ME, { interests: ['festivals', 'high_school'] }), FAIR, 'Interests, none of them Watch sports');
  assert.deepEqual(await picksOf(ME, { follows: [['activity', 'cathedral', 'Volleyball (girls)']] }), GAME, 'a Star on the home team');
  assert.deepEqual(await picksOf(ME, { follows: [['activity', 'sartell', 'Volleyball (girls)']] }), GAME, 'a Star on the visiting team');
  assert.deepEqual(await picksOf(ME, { follows: [['team', 'sartell']] }), GAME, 'a school follow');
  assert.deepEqual(await picksOf(ME, { follows: [['activity', 'cathedral', 'Football']] }), FAIR, "a Star on another of the school's teams");
  assert.deepEqual(await picksOf(ME, { interests: ['watch_sports'] }), GAME, 'Watch sports, following nothing');
  assert.deepEqual(await titles(NOON), FAIR, "and the Town feed keeps its own rule: a Watch sports pick's feed has no plain game");
});

test('Event of the day: a Big game is everyone\'s, a followers-only one too', async () => {
  for (const followersOnly of [false, true]) {
    await gameNight('Sartell Volleyball vs Cathedral: Section Final', { importance: 4, followersOnly });
    const GAME = ['Sartell Volleyball vs Cathedral: Section Final'];
    assert.deepEqual(await picksOf(null), GAME, `signed out (followers only ${followersOnly})`);
    assert.deepEqual(await picksOf(ME), GAME, `following nothing (followers only ${followersOnly})`);
  }
});

test('Event of the day: a followers-only away game is for its follower and a Watch sports pick, nobody else', async () => {
  await gameNight('Cathedral Volleyball at Sartell', { followersOnly: true });
  const GAME = ['Cathedral Volleyball at Sartell'];
  assert.deepEqual(await picksOf(null), FAIR, 'signed out');
  assert.deepEqual(await picksOf(ME), FAIR, 'following nothing');
  assert.deepEqual(await picksOf(ME, { follows: [['team', 'cathedral']] }), GAME, 'its follower');
  assert.deepEqual(await picksOf(ME, { interests: ['watch_sports'] }), GAME, 'Watch sports, following nothing');
  assert.deepEqual(await titles(NOON), FAIR, 'whose Town feed still has no followers-only game');
});

test('Event of the day: a meet goes as a game does, with a list of its schools or only its host', async () => {
  for (const [teams, followersOnly] of [['{apollo,sartell}', true], [null, true], [null, false]]) {
    await reset();
    await schools();
    const meet = await add('Sartell Nordic Skiing Invitational', FRIDAY,
                           { start_time: '5 PM', source_name: 'Sartell High School', category: 'watch_sports' });
    await db.query(`update public.club_events set followers_only = $3, activity_team = 'sartell',
                    activity_name = 'Nordic Ski Racing, Boys', meet_teams = $2 where id = $1`, [meet, teams, followersOnly]);
    const fair = await add('Fall fair', FRIDAY, { start_time: '6 PM', source_name: 'Fair board' });
    await tagged(fair, ['festivals']);
    await standouts(FRIDAY, [meet, fair]);
    const MEET = ['Sartell Nordic Skiing Invitational'];
    const says = ` (schools ${teams}, followers only ${followersOnly})`;
    assert.deepEqual(await picksOf(null), FAIR, 'signed out' + says);
    assert.deepEqual(await picksOf(ME), FAIR, 'following nothing' + says);
    assert.deepEqual(await picksOf(ME, { follows: [['team', 'sartell']] }), MEET, 'following its host' + says);
    if (teams) assert.deepEqual(await picksOf(ME, { follows: [['team', 'apollo']] }), MEET, 'following a school in it' + says);
    assert.deepEqual(await picksOf(ME, { follows: [['team', 'cathedral']] }), FAIR, 'following a school not in it' + says);
    assert.deepEqual(await picksOf(ME, { interests: ['watch_sports'] }), MEET, 'Watch sports' + says);
  }
});

test("Event of the day: below varsity is nobody's, a game or a meet, followed or not", async () => {
  const fan = { follows: [['team', 'cathedral'], ['team', 'sartell']], interests: ['watch_sports'] };
  for (const title of ['Cathedral Volleyball vs Sartell · JV', 'Cathedral Volleyball vs Sartell · C-squad',
                       'Cathedral Volleyball vs Sartell · 8th']) {
    await gameNight(title, { followersOnly: true, importance: 2 });
    assert.deepEqual(await picksOf(ME, fan), FAIR, title);
  }
  // A meet's title has no " · JV": "Central Lakes JV Conference Swim Meet".
  await gameNight();
  const meet = await add('Central Lakes JV Conference Swim Meet', FRIDAY,
                         { start_time: '5 PM', source_name: 'Sartell High School', category: 'watch_sports' });
  await db.query(`update public.club_events set followers_only = true, activity_team = 'sartell',
                  activity_name = 'Swimming and Diving, Boys' where id = $1`, [meet]);
  // Without the varsity game, which is its follower's, picked or not (05).
  await db.exec(`delete from public.daily_standouts; delete from public.club_events where title = 'Cathedral Volleyball vs Sartell'`);
  await standouts(FRIDAY, [meet]);
  assert.deepEqual(await picksOf(ME, fan), [], 'a JV meet, the only standout');
  // Big or not.
  await db.exec('reset role');
  await db.query(`update public.club_events set importance = 4 where id = $1`, [meet]);
  assert.deepEqual(await picksOf(ME, fan), [], 'a Big JV meet');
  assert.deepEqual(await picksOf(null), [], 'a Big JV meet, signed out');
});

test('Event of the day: with only games on the list for the evening, whoever follows nothing has no evening pick', async () => {
  const { g } = await gameNight();
  const bake = await add('Bake sale', FRIDAY, { start_time: '10 AM', source_name: 'Church' });
  await tagged(bake, ['dining']);
  await db.exec(`delete from public.daily_standouts`);
  await standouts(FRIDAY, [g, bake]);
  const at = async (time, who, more) => { await picksOf(who, more); return picks(`${FRIDAY} ${time}`); };
  assert.deepEqual(await at('07:00', null), ['Bake sale'], 'signed out: the morning, and no evening');
  assert.deepEqual(await at('15:00', null), [], 'once the morning is over, nothing');
  assert.deepEqual(await at('07:00', ME, { interests: ['watch_sports'] }), ['Cathedral Volleyball vs Sartell'],
                   'a Watch sports pick has the game, and the bake sale waits (05)');
});

test("Event of the day: a day the job wrote nothing, a plain game is never the fallback but for its own people", async () => {
  await gameNight();
  await db.exec(`delete from public.daily_standouts`);
  // The game is Importance 3 and the fair 2, so the game is the feed's top Event of the two.
  await db.query(`update public.club_events set importance = 2 where title = 'Fall fair'`);
  assert.deepEqual(await picksOf(null), FAIR, 'signed out: the next Event that is not a game');
  assert.deepEqual(await picksOf(ME), FAIR, 'following nothing');
  assert.deepEqual(await picksOf(ME, { follows: [['team', 'cathedral']] }), ['Cathedral Volleyball vs Sartell'], 'its follower');
  await db.exec(`reset role; delete from public.club_events where title = 'Fall fair'`);
  assert.deepEqual(await picksOf(null), [], 'nothing but the game: no Event of the day');
});

test('Event of the day: what you follow counts as one more shared Interest, a team or a Place', async () => {
  // The fair is ranked first here; the game wins the evening only for its follower.
  const { g, fair } = await gameNight();
  await db.exec(`delete from public.daily_standouts`);
  await standouts(FRIDAY, [fair, g]);
  assert.deepEqual(await picksOf(ME, { interests: ['watch_sports', 'festivals'] }), FAIR, 'an Interest each: the higher rank');
  assert.deepEqual(await picksOf(ME, { interests: ['watch_sports', 'festivals'], follows: [['team', 'cathedral']] }),
                   ['Cathedral Volleyball vs Sartell'], 'an Interest each and a follow of the game');
  // A community Event at a Place you follow, against one ranked above it.
  await reset();
  const sale = await atPlace('Trunk show', FRIDAY, { start_time: '6 PM' });
  const other = await add('Fall fair', FRIDAY, { start_time: '6 PM', source_name: 'Fair board' });
  await db.exec(`update public.club_events set image_url = 'https://x/a.jpg'`);
  await standouts(FRIDAY, [other, sale]);
  await signIn(ME);
  assert.deepEqual(await picks(NOON), FAIR, 'following nothing: the higher rank');
  await followPlace(ME);
  await signIn(ME);
  assert.deepEqual(await picks(NOON), ['Trunk show'], 'following its Place');
});

// Report (ticket 22). The app calls report_event; the queue calls list_reports and resolve_reports.
const reportAs = async (who, event, reason) => {
  await signIn(who);
  return (await db.query('select public.report_event($1, $2) as recheck', [event, reason])).rows[0].recheck;
};

test('a reported Event never shows to its reporter, lowers nothing, and others still see it', async () => {
  await reset();
  const scam = await add('Free iPhones', '2026-10-09', { start_time: '10 AM', source_name: 'Parks', category: 'arts' });
  await add('Zoo day', '2026-10-09', { start_time: '11 AM', source_name: 'Parks', category: 'arts' });
  await reportAs(YOU, scam, 'scam');
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  const rows = await feed('2026-10-08 12:00');
  assert.deepEqual(rows.map((r) => [r.title, r.score.notInterested]), [['Zoo day', 1]]);
  await signIn(ME);
  assert.deepEqual((await titles('2026-10-08 12:00')).sort(), ['Free iPhones', 'Zoo day']);
  // Undo brings it back to its reporter; the report stays.
  await signIn(YOU);
  await db.query('select public.set_not_interested($1, false)', [scam]);
  assert.equal((await titles('2026-10-08 12:00')).length, 2);
  await db.exec('reset role');
  assert.equal((await db.query('select count(*)::int as n from public.reports')).rows[0].n, 1);
});

// Backlog 26 added Wrong info's note and whether the post check kept it: still never who sent it.
test('a report holds the Event, the reason, the time and a note only, and no neighbour can read it', async () => {
  await reset();
  const fair = await add('Craft fair', '2026-10-09', { start_time: '10 AM' });
  await reportAs(YOU, fair, 'violence');
  await assert.rejects(db.query('select * from public.reports'), /permission denied/);
  assert.deepEqual((await db.query('select * from public.list_reports()')).rows, []);
  await db.exec('reset role');
  const { rows } = await db.query(`select column_name from information_schema.columns
                                   where table_name = 'reports' order by ordinal_position`);
  assert.deepEqual(rows.map((r) => r.column_name), ['id', 'event_id', 'reason', 'at', 'note', 'note_ok']);
  await assert.rejects(reportAs(YOU, fair, 'not_a_reason'), /reports_reason_check/);
});

test('Wrong info and Wrong photo hide nothing and only reach the queue', async () => {
  await reset();
  const fair = await add('Craft fair', '2026-10-09', { start_time: '10 AM' });
  assert.equal(await reportAs(YOU, fair, 'wrong_info'), false);
  assert.equal(await reportAs(YOU, fair, 'wrong_photo'), false);
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Craft fair']);
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  assert.deepEqual((await db.query('select title, reasons, reports from public.list_reports()')).rows,
    [{ title: 'Craft fair', reasons: ['wrong_info', 'wrong_photo'], reports: 2 }]);
});

test("only a neighbour's posting, reported by a signed-in account, goes back to the AI, and once", async () => {
  await reset();
  const found = await add('City meeting', '2026-10-09', { start_time: '6 PM' });
  const posted = await add('Garage sale', '2026-10-09', { start_time: '8 AM', submitted_by: ME, source_name: null });
  assert.equal(await reportAs(YOU, found, 'scam'), false);
  const ANON = '00000000-0000-0000-0000-0000000000d1';
  await db.exec('reset role');
  await db.query('insert into auth.users (id, is_anonymous) values ($1, true) on conflict do nothing', [ANON]);
  assert.equal(await reportAs(ANON, posted, 'scam'), false);
  assert.equal(await reportAs(YOU, posted, 'scam'), true);
  // The app can't claim the re-check; moderate-post (the service role) claims it once.
  await assert.rejects(db.query('select public.claim_recheck($1)', [posted]), /permission denied/);
  await db.exec('reset role; set role service_role');
  const claim = async (id) => (await db.query('select public.claim_recheck($1) as c', [id])).rows[0].c;
  assert.deepEqual([await claim(posted), await claim(posted), await claim(found)], [true, false, false]);
  await db.exec('reset role');
  assert.equal(await reportAs(ME, posted, 'bullying'), false, 'already re-checked');
});

test('the admin keeps a reported Event or takes it down for everyone', async () => {
  await reset();
  const fair = await add('Craft fair', '2026-10-09', { start_time: '10 AM' });
  const sale = await add('Garage sale', '2026-10-09', { start_time: '8 AM' });
  await reportAs(YOU, fair, 'scam');
  await reportAs(YOU, sale, 'nudity');
  await signIn(ME);
  await assert.rejects(db.query('select public.resolve_reports($1, true)', [fair]), /admin only/);
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  await db.query('select public.resolve_reports($1, false)', [fair]);
  await db.query('select public.resolve_reports($1, true)', [sale]);
  assert.deepEqual((await db.query('select * from public.list_reports()')).rows, []);
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Craft fair']);
  await db.exec('reset role');
  assert.deepEqual((await db.query('select status, review_reason from public.club_events where id = $1', [sale])).rows,
    [{ status: 'rejected', review_reason: 'reported' }]);
});

// Places, people and Groups you follow (town-feed 37): each lifts its Events once and says so by name.
// Unfollow stays on the profile or page (Jesse, 2026-10-27).
const PEONY = 'White Peony Boutique';
async function followPlace(who, name = PEONY, entry = 'white-peony') {
  await db.exec('reset role');
  const { rows: [{ id }] } = await db.query(
    `insert into public.places (lat, lon, family, name, entry_id) values (45.5, -94.3, 'business', $1, $2) returning id`, [name, entry]);
  await people(db, who);
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id) values ($1, 'place', $2)`, [who, id]);
}
async function atPlace(title, date, more = {}) {
  const id = await add(title, date, { start_time: '7 PM', source_name: PEONY, ...more });
  await db.query(`update public.club_events set place_entry_id = 'white-peony' where id = $1`, [id]);
  return id;
}
async function lifted(at) {
  const { rows } = await db.query(
    `select title, reason, reason_name, score, friends_going
     from public.flat_town_feed(($1::timestamp at time zone 'America/Chicago'))`, [at]);
  return rows;
}
const noPlaces = () => db.exec('reset role; delete from public.places; delete from public.sources;');

test('a Place you follow lifts its Events and says so', async () => {
  await reset();
  await atPlace('Fall open house', '2026-10-12');
  await add('Fall fair', '2026-10-09', { start_time: '7 PM' });
  await signIn(ME);
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Fall fair', 'Fall open house'], 'not followed: soonest first');
  await followPlace(ME);
  await signIn(ME);
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  const [top, next] = await lifted('2026-10-08 12:00');
  assert.deepEqual([top.title, top.reason, top.reason_name, top.score.follow, top.score.pool],
                   ['Fall open house', 'follow', PEONY, 3, 'yours']);
  assert.deepEqual([next.title, next.reason, next.score.follow], ['Fall fair', 'tomorrow', 0]);
  await db.exec('reset request.jwt.claims');
  await db.exec('reset role; reset request.jwt.claim.sub; set role anon');
  assert.deepEqual((await lifted('2026-10-08 12:00')).map((r) => [r.title, r.reason]),
                   [['Fall fair', 'tomorrow'], ['Fall open house', 'soon']], 'signed out follows nothing');
  await noPlaces();
});

// A church's own round (town-feed 78; Jesse, 2026-11-19): an importance 1 Event reaches only those who follow its place, have
// a friend Going, or are Going or Hearted it; its special days reach everyone.
test("routine business reaches only its place's followers; the rest of its Events reach everyone", async () => {
  await reset();
  const mass = await atPlace('Weekday Mass', '2026-10-09', { start_time: '8 AM' });
  await atPlace('Christmas Eve Mass', '2026-10-10');
  await db.query('update public.club_events set importance = 1 where id = $1', [mass]);
  await signIn(ME);
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Christmas Eve Mass'], 'not followed: its special day only');
  await followPlace(ME);
  await signIn(ME);
  assert.deepEqual((await titles('2026-10-08 12:00')).sort(), ['Christmas Eve Mass', 'Weekday Mass'], 'followed: both');
  await noPlaces();
  await tap('event_likes', mass, YOU, '2026-10-07 12:00');
  await signIn(YOU);
  assert.ok((await titles('2026-10-08 12:00')).includes('Weekday Mass'), 'Hearted: it stays');
});

// What it is and where (town-feed 78; Jesse, 2026-11-19: "things don't have information ... are lower in the feed").
test('an Event with no About or no place counts half for each', async () => {
  await reset();
  await add('Full', '2026-10-09', { start_time: '7 PM' });
  await add('Short About', '2026-10-09', { start_time: '7 PM', description: 'A weekly gathering.' });
  await add('No place', '2026-10-09', { start_time: '7 PM', location: null });
  await add('Neither', '2026-10-09', { start_time: '7 PM', location: ' ', description: null });
  await signIn(YOU);
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  const by = Object.fromEntries((await feed('2026-10-08 12:00')).map((r) => [r.title, r.score.facts]));
  assert.deepEqual(by, { Full: 1, 'Short About': 0.5, 'No place': 0.5, Neither: 0.25 });
  assert.deepEqual((await feed('2026-10-08 12:00')).map((r) => r.title).slice(-1), ['Neither'], 'the least it says, last');
});

// Two businesses, one Event (town-feed 58): following the business it was made with lifts it as following its host
// does, once, by that business's name; muting that business keeps it out.
test('a business an Event was made with lifts it for its followers, once, and its mute keeps it out', async () => {
  await reset();
  const brunch = await add('Cider brunch', '2026-10-12', { start_time: '10 AM', source_name: 'The North Table' });
  await add('Fall fair', '2026-10-09', { start_time: '7 PM' });
  await db.query(`update public.club_events set collab_entry_ids = '{white-peony}' where id = $1`, [brunch]);
  await followPlace(ME);
  await signIn(ME);
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  const [top] = await lifted('2026-10-08 12:00');
  assert.deepEqual([top.title, top.reason, top.reason_name, top.score.follow], ['Cider brunch', 'follow', PEONY, 3]);
  await db.exec('reset request.jwt.claims; reset role');
  await db.query('update public.club_events set place_entry_id = $2 where id = $1', [brunch, 'white-peony']);
  await signIn(ME);
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  assert.equal((await lifted('2026-10-08 12:00'))[0].score.follow, 3, 'host and partner followed: lifted once');
  await db.exec('reset request.jwt.claims; reset role');
  await db.query(`insert into public.feed_mutes (user_id, host, name) values ($1, $2, $2)`, [ME, PEONY]);
  await db.query('update public.club_events set place_entry_id = null where id = $1', [brunch]);
  await signIn(ME);
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Fall fair'], 'the business it was made with is muted');
  await noPlaces();
});

// The host, not the building (right-host): Kennedy's musical in Apollo's auditorium reached nobody who follows Kennedy.
test('a Place you follow lifts what it puts on in another building, once; the building it is in, as before', async () => {
  await reset();
  await db.query(`insert into public.sources (town, status, method, entry_id, url, name) values
    ('st-joseph-mn', 'active', 'fetch', 'white-peony', 'https://peony.example', $1)`, [PEONY]);
  const away = await add('Trunk show', '2026-10-12', { start_time: '10 AM', source_name: PEONY });
  await add('Fall fair', '2026-10-09', { start_time: '7 PM' });
  const score = async () => {
    await signIn(ME);
    await db.exec(`set request.jwt.claims = '${ADMIN}'`);
    const row = (await feed('2026-10-08 12:00')).find((r) => r.title === 'Trunk show');
    await db.exec('reset request.jwt.claims; reset role');
    return [row.reason === 'follow', row.reason === 'follow' ? row.reason_name : null, row.score.follow];
  };
  assert.deepEqual(await score(), [false, null, 0], 'who follows nothing gets no lift');
  await followPlace(ME);
  await db.query(`update public.club_events set place_entry_id = 'krewe' where id = $1`, [away]);
  assert.deepEqual(await score(), [true, PEONY, 3], "the followed Place's Event, held at Krewe");
  await db.query(`update public.club_events set place_entry_id = 'white-peony' where id = $1`, [away]);
  assert.deepEqual(await score(), [true, PEONY, 3], 'its host and its building: lifted once');
  await db.query(`update public.club_events set place_entry_id = 'krewe', source_name = 'Krewe' where id = $1`, [away]);
  assert.deepEqual(await score(), [false, null, 0], "somebody else's Event somewhere else");
  await db.exec(`reset role; delete from public.sources where entry_id = 'white-peony'`);
  await noPlaces();
});

test('a followed Place is still spaced out, and a host you have been into lifts it no more', async () => {
  await reset();
  const old = await atPlace('Summer sale', '2026-09-20');
  for (const d of ['2026-10-09', '2026-10-10', '2026-10-11']) await atPlace(`Open house ${d.slice(-2)}`, d);
  await followPlace(ME);
  await db.query(`insert into public.event_likes (event_id, user_id, created_at) values ($1, $2, '2026-09-19')`, [old, ME]);
  await signIn(ME);
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  const rows = await lifted('2026-10-08 12:00');
  assert.deepEqual(rows.map((r) => [r.title, r.score.yours, r.score.spacing]), [
    ['Open house 09', 3, 1], ['Open house 10', 3, 0.5], ['Open house 11', 3, 0.25]]);
  await db.exec('reset request.jwt.claims');
  await noPlaces();
});

test('a person you follow lifts what they posted; one who can no longer be found lifts nothing', async () => {
  await reset();
  const SAM = '00000000-0000-0000-0000-0000000000e1';
  await db.query(`insert into auth.users (id) values ($1) on conflict do nothing`, [SAM]);
  await db.query(`insert into public.town_profiles (user_id, display_name) values ($1, 'Sam Lee')`, [SAM]);
  await add('Porch concert', '2026-10-12', { start_time: '7 PM', source_name: null, submitted_by: SAM });
  await add('Fall fair', '2026-10-09', { start_time: '7 PM' });
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id) values ($1, 'profile', $2)`, [ME, SAM]);
  await signIn(ME);
  const [top] = await lifted('2026-10-08 12:00');
  assert.deepEqual([top.title, top.reason, top.reason_name], ['Porch concert', 'follow', 'Sam Lee']);
  await db.exec('reset role');
  await db.query(`update auth.users set banned_until = now() + interval '1 day' where id = $1`, [SAM]);
  await signIn(ME);
  assert.deepEqual((await lifted('2026-10-08 12:00')).map((r) => [r.title, r.reason]),
                   [['Fall fair', 'tomorrow'], ['Porch concert', 'soon']]);
  await db.exec('reset role');
  await db.query('delete from auth.users where id = $1', [SAM]);
});

test("a Group you're in lifts its Events and those found for it", async () => {
  await reset();
  await db.exec('reset role');
  const { rows: [{ id: club }] } = await db.query(
    `insert into public.clubs (name, status, own_entry_id) values ('Book Club', 'approved', 'book-club') returning id`);
  await db.query(`insert into public.sources (town, status, method, entry_id, url, name) values ('st-joseph-mn', 'active', 'fetch', 'book-club', 'https://books', 'Book Club site')`);
  const POSTER = '00000000-0000-0000-0000-0000000000e2';
  const own = await add('Book swap', '2026-10-12', { start_time: '7 PM', source_name: null, submitted_by: POSTER });
  await db.query('update public.club_events set club_id = $1 where id = $2', [club, own]);
  await add('Author talk', '2026-10-13', { start_time: '7 PM', source_name: 'Book Club site' });
  await add('Fall fair', '2026-10-09', { start_time: '7 PM' });
  // Someone else's Event to put between the Group's two, so Fall fair, the soonest, stays first (town-feed 66).
  await add('Bake sale', '2026-10-20', { start_time: '7 PM', source_name: 'Bakery' });
  await signIn(ME);
  assert.equal((await titles('2026-10-08 12:00'))[0], 'Fall fair', 'not in the Group: soonest first');
  await db.exec('reset role');
  await db.query('insert into public.club_members (club_id, user_id) values ($1, $2)', [club, ME]);
  await signIn(ME);
  assert.deepEqual((await lifted('2026-10-08 12:00')).map((r) => [r.title, r.reason, r.reason_name]), [
    ['Book swap', 'follow', 'Book Club'], ['Fall fair', 'tomorrow', null], ['Author talk', 'follow', 'Book Club'],
    ['Bake sale', 'soon', null]]);
  const { rows } = await db.query(`select title, club_name, in_club
     from public.flat_town_feed(('2026-10-08 12:00'::timestamp at time zone 'America/Chicago'))`);
  assert.deepEqual(rows.filter((r) => r.club_name).map((r) => [r.title, r.club_name, r.in_club]),
                   [['Book swap', 'Book Club', true], ['Author talk', 'Book Club', true]], "the card's Join reads the same Group");
  await noPlaces();
});

test('a muted Place you follow stays out; Not interested still lowers its other Events', async () => {
  await reset();
  const first = await atPlace('Open house', '2026-10-09');
  await atPlace('Trunk show', '2026-10-12');
  await add('Fall fair', '2026-10-12', { start_time: '6 PM' });
  await followPlace(ME);
  await notInterested(first, ME, '2026-10-08 09:00');
  await signIn(ME);
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  const by = Object.fromEntries((await lifted('2026-10-08 12:00')).map((r) => [r.title, [r.score.yours, r.score.notInterested]]));
  assert.deepEqual(by, { 'Trunk show': [3, 0.3], 'Fall fair': [0, 1] });
  await db.exec('reset request.jwt.claims');
  await db.query(`select public.mute_host($1)`, [first]);
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Fall fair']);
  await noPlaces();
});

test("an activity you follow names the game before the Place it's at; a Place never opens a followers-only Event", async () => {
  await reset();
  await schools();
  const home = await game('Cathedral Volleyball vs Sartell', '2026-10-09', 'Volleyball', ['cathedral', 'sartell'],
                          { source_name: PEONY });
  await db.query(`update public.club_events set place_entry_id = 'white-peony' where id = $1`, [home]);
  const jv = await game('Cathedral Volleyball at Sartell', '2026-10-09', 'Volleyball', ['cathedral', 'sartell'],
                        { source_name: PEONY, followersOnly: true });
  await db.query(`update public.club_events set place_entry_id = 'white-peony' where id = $1`, [jv]);
  await followPlace(ME);
  await signIn(ME);
  assert.deepEqual((await lifted('2026-10-08 12:00')).map((r) => [r.title, r.reason_name]),
                   [['Cathedral Volleyball vs Sartell', PEONY]]);
  await follow(ME, 'activity', 'cathedral', 'Volleyball (girls)');
  await signIn(ME);
  assert.deepEqual((await lifted('2026-10-08 12:00')).map((r) => [r.title, r.reason_name]), [
    ['Cathedral Volleyball vs Sartell', 'Cathedral Volleyball (girls)'],
    ['Cathedral Volleyball at Sartell', 'Cathedral Volleyball (girls)']]);
  await noPlaces();
});

test("your own posting is never lifted by what it's at, and a Group's Event never names who posted it", async () => {
  await reset();
  await db.exec('reset role');
  const { rows: [{ id: club }] } = await db.query(`insert into public.clubs (name, status) values ('Book Club', 'approved') returning id`);
  const SAM = '00000000-0000-0000-0000-0000000000e3';
  await db.query(`insert into auth.users (id) values ($1) on conflict do nothing`, [SAM]);
  await db.query(`insert into public.town_profiles (user_id, display_name) values ($1, 'Sam Lee')`, [SAM]);
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id) values ($1, 'profile', $2)`, [ME, SAM]);
  await db.query('insert into public.club_members (club_id, user_id) values ($1, $2)', [club, ME]);
  const mine = await add('My book swap', '2026-10-12', { start_time: '7 PM', source_name: null, submitted_by: ME });
  const sams = await add("Sam's book swap", '2026-10-13', { start_time: '7 PM', source_name: null, submitted_by: SAM });
  await db.query('update public.club_events set club_id = $1 where id = any($2)', [club, [mine, sams]]);
  await signIn(ME);
  assert.deepEqual(Object.fromEntries((await lifted('2026-10-08 12:00')).map((r) => [r.title, [r.reason, r.reason_name]])), {
    'My book swap': ['soon', null], "Sam's book swap": ['follow', 'Book Club'] });
  await db.exec('reset role');
  await db.query('delete from auth.users where id = $1', [SAM]);
});

test('a place you follow and a friend Going add up, and the Score line names both', async () => {
  await reset();
  // Friends Going counts only Events not over by the real clock, so this one is days from now.
  const show = await atPlace('Trunk show', day(3));
  await followPlace(ME);
  const FRIEND = '00000000-0000-0000-0000-0000000000e4';
  await neighbour(FRIEND, 'Kate Moss');
  await befriend(ME, FRIEND);
  await goes(show, FRIEND);
  await signIn(ME);
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  const [row] = await lifted(`${day(0)} 12:00`);
  assert.deepEqual([row.reason, row.score.follow, row.score.friend, row.score.yours, row.friends_going.length],
                   ['follow', 3, 3, 6, 1]);
  await db.exec('reset request.jwt.claims; reset role');
  await db.query('delete from auth.users where id = $1', [FRIEND]);
  await noPlaces();
});

// The City, its boards and Joetown (town-feed 27): a page you follow lifts the Events carrying its name, a
// board its meetings; a City meeting (importance 1) reaches only the City's or that board's followers, lower.
async function followPage(who, slug) {
  await db.exec('reset role');
  await people(db, who);
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id)
                  select $1, 'page', id from public.town_pages where slug = $2`, [who, slug]);
}
async function followBoard(who, name) {
  await db.exec('reset role');
  await people(db, who);
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id)
                  select $1, 'board', id from public.city_boards where name = $2`, [who, name]);
}
async function meeting(title, date) {
  const id = await add(title, date, { start_time: '6 PM' });
  await db.query('update public.club_events set importance = 1 where id = $1', [id]);
  return id;
}
const reasons = async (at) => (await feed(at)).map((r) => [r.title, r.reason, r.reason_name]);

test("a City meeting reaches only those who follow the City or its board, and sits lower for them", async () => {
  await reset();
  await meeting('City Council Meeting', '2026-10-09');
  await add('Fall fair', '2026-10-09', { start_time: '6 PM', source_name: 'Arts council' });
  const [CITYFAN, BOARDFAN, PARKFAN] = ['00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000f2',
                                        '00000000-0000-0000-0000-0000000000f3'];
  await followPage(CITYFAN, 'city');
  await followBoard(BOARDFAN, 'City Council');
  await followBoard(PARKFAN, 'Park Board');
  await db.exec('set role anon');
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Fall fair'], 'signed out: no meetings');
  await signIn(PARKFAN);
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Fall fair'], "another board's follower doesn't get it");
  await signIn(BOARDFAN);
  assert.deepEqual(await reasons('2026-10-08 12:00'), [['Fall fair', 'tomorrow', null],
    ['City Council Meeting', 'follow', 'City Council']], 'lifted, and still under the fair at x 0.3');
  await signIn(CITYFAN);
  assert.deepEqual(await reasons('2026-10-08 12:00'), [['Fall fair', 'tomorrow', null],
    ['City Council Meeting', 'follow', CITY]]);
});

test('a City meeting you are Going to or Hearted stays in your feed, followed or not; Going sits lower', async () => {
  await reset();
  const council = await meeting('City Council Meeting', '2026-10-09');
  const parks = await meeting('Park Board', '2026-10-10');
  await goes(council, ME);
  await db.query('insert into public.event_likes (event_id, user_id) values ($1, $2)', [parks, ME]);
  await add('Fall fair', '2026-10-09', { start_time: '6 PM', source_name: 'Arts council' });
  // Someone else's Event, so the City's two can be put apart (town-feed 66).
  await add('Book sale', '2026-10-20', { start_time: '6 PM', source_name: 'Library' });
  await signIn(ME);
  // The board you Hearted keeps its place; the council you're Going to sinks under it.
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Fall fair', 'Park Board', 'Book sale', 'City Council Meeting']);
  await signIn(YOU);
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Fall fair', 'Book sale'], "someone else's Going brings it to nobody else");
});

test("a City meeting that matches no board reaches only the City's followers", async () => {
  await reset();
  await meeting('Special Meeting', '2026-10-09');
  const [CITYFAN, BOARDFAN] = ['00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000f2'];
  await followPage(CITYFAN, 'city');
  await followBoard(BOARDFAN, 'City Council');
  await signIn(BOARDFAN);
  assert.deepEqual(await titles('2026-10-08 12:00'), []);
  await signIn(CITYFAN);
  assert.deepEqual(await reasons('2026-10-08 12:00'), [['Special Meeting', 'follow', CITY]]);
});

test('a City meeting reaches those who picked Town meetings, lifted by it, as following the City does (onboarding 21)', async () => {
  await reset();
  const council = await meeting('City Council Meeting', '2026-10-09');
  await db.query(`update public.club_events set interests = '{town_meetings}', interests_tagged_at = now() where id = $1`, [council]);
  const compost = await meeting('Compost site open', '2026-10-09');
  await db.query(`update public.club_events set interests = '{outdoors}', interests_tagged_at = now() where id = $1`, [compost]);
  await add('Fall fair', '2026-10-09', { start_time: '6 PM', source_name: 'Arts council' });
  await signIn(ME, ['town_meetings', 'live_music', 'outdoors']);
  assert.deepEqual(await reasons('2026-10-08 12:00'), [['Fall fair', 'tomorrow', null],
    ['City Council Meeting', 'interest', 'town_meetings']], 'in, under the fair at x 0.3; the compost site hours stay the City\'s');
  await signIn(YOU, ['live_music', 'outdoors', 'dining']);
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Fall fair'], 'not picked and following nothing City: out');
});

test('an Event for college students reaches only those who picked College, or are Going or Hearted it (onboarding 21)', async () => {
  await reset();
  const dogs = await add('Therapy Dogs', '2026-10-09', { start_time: '7 PM', source_name: 'CSB SJU Libraries' });
  await db.query(`update public.club_events set interests = '{books,campus,college}', interests_tagged_at = now() where id = $1`, [dogs]);
  const choir = await add('Christmas with CSB SJU', '2026-10-09', { start_time: '7 PM', source_name: 'CSB SJU' });
  await db.query(`update public.club_events set interests = '{live_music,campus}', interests_tagged_at = now() where id = $1`, [choir]);
  await signIn(ME, ['college', 'live_music', 'outdoors']);
  assert.deepEqual((await titles('2026-10-08 12:00')).sort(), ['Christmas with CSB SJU', 'Therapy Dogs']);
  await signIn(YOU, ['campus', 'live_music', 'outdoors']);
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Christmas with CSB SJU'], 'Campus alone: the public concert only');
  await db.exec('reset role');
  await db.query('insert into public.event_likes (event_id, user_id) values ($1, $2)', [dogs, YOU]);
  await signIn(YOU, ['campus', 'live_music', 'outdoors']);
  assert.deepEqual((await titles('2026-10-08 12:00')).sort(), ['Christmas with CSB SJU', 'Therapy Dogs'], 'Hearted, it stays');
  await db.exec('reset role; set role anon; reset request.jwt.claim.sub');
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Christmas with CSB SJU'], 'signed out: the public concert only');
});

test("Campus lifts CSB and SJU's Events, spaced as one host's so a dozen campus calendars can't fill the top (onboarding 21)", async () => {
  await reset();
  for (const n of [1, 2, 3, 4]) {
    const id = await add(`Campus ${n}`, '2026-10-09', { start_time: '6 PM', source_name: `CSB calendar ${n}` });
    await db.query(`update public.club_events set interests = '{live_music,campus}', interests_tagged_at = now() where id = $1`, [id]);
  }
  for (const n of [1, 2]) {
    const id = await add(`Trivia ${n}`, '2026-10-09', { start_time: '6 PM', source_name: `Taproom ${n}` });
    await db.query(`update public.club_events set interests = '{games}', interests_tagged_at = now() where id = $1`, [id]);
  }
  await signIn(ME, ['campus', 'games', 'outdoors']);
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Campus 1', 'Trivia 1', 'Trivia 2', 'Campus 2', 'Campus 3', 'Campus 4'],
                   'the second campus Event counts 0.8, the third 0.64, as if from one calendar');
});

test("the City's and Joetown's other Events lift for their followers; a Place you follow is named first", async () => {
  await reset();
  await add('Pilates class', '2026-10-12', { start_time: '6 PM' });
  await add('Winterwalk', '2026-10-12', { start_time: '5 PM', source_name: 'JoeTown' });
  const fest = await add('Fall Fest', '2026-10-12', { start_time: '4 PM', source_name: 'JoeTown' });
  await db.query(`update public.club_events set place_entry_id = 'white-peony' where id = $1`, [fest]);
  await add('Bingo', '2026-10-09', { start_time: '6 PM', source_name: "Sal's" });
  await signIn(ME);
  assert.equal((await titles('2026-10-08 12:00'))[0], 'Bingo', 'following nothing: soonest first');
  await followPage(ME, 'city');
  await followPage(ME, 'town');
  await followPlace(ME);
  await signIn(ME);
  const by = Object.fromEntries((await reasons('2026-10-08 12:00')).map(([t, r, n]) => [t, [r, n]]));
  assert.deepEqual(by, { 'Pilates class': ['follow', CITY], Winterwalk: ['follow', 'Joetown'],
                         'Fall Fest': ['follow', PEONY], Bingo: ['tomorrow', null] });
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Fall Fest', 'Pilates class', 'Bingo', 'Winterwalk'],
                   "Joetown's second Event counts half, as any host's");
  await noPlaces();
});

// The mix (town-feed 92): past "You're all caught up", the Events of the next 30 days, each once a round, in a new
// mixed order each round. Later Events are the Events of those 30 days not yet at their show-from day, under the list's
// rules; get_town_more gives each round's order of what the phone holds.
async function later(at) {
  const { rows } = await db.query(
    `select title from public.flat_town_feed(($1::timestamp at time zone 'America/Chicago'), false, true)`, [at]);
  return rows.map((r) => r.title);
}
const MIX_AT = '2026-10-08 12:00';
// What the phone holds, as it sends it: the list's Events in the list's order (no News, no posts), then the later ones.
async function holds(at = MIX_AT) {
  const read = async (late) => (await db.query(
    `select id from public.get_town_feed(($1::timestamp at time zone 'America/Chicago'), $2, $3) where kind = 'event'`,
    [at, !late, late])).rows.map((r) => r.id);
  return [...(await read(false)), ...(await read(true))];
}
// One round's order, read `draw` seconds past `at`: p_now pinned, so the same draw gives the same order.
async function mix(round, shown, last = [], at = MIX_AT, draw = 0) {
  const { rows } = await db.query(
    `select m.kind, m.id, e.title, e.source_name as host, cardinality(e.team_ids) = 2 and e.sport is not null as game
     from public.get_town_more(p_round => $1, p_shown => $2::uuid[], p_last => $3::uuid[],
                               p_now => ($4::timestamp at time zone 'America/Chicago') + $5 * interval '1 second')
          with ordinality m(kind, id, n)
     left join public.club_events e on e.id = m.id
     order by m.n`, [round, shown, last, at, draw]);
  for (const r of rows) assert.equal(r.kind, 'again', 'a round is the Events the phone holds, again');
  return rows;
}
const october = (n) => `2026-10-${String(n).padStart(2, '0')}`;

test('later Events: every Event of the next 30 days not yet at its show-from day, soonest first, under the ranked list\'s rules (town-feed 92)', async () => {
  await reset();
  await add('Next week', '2026-10-12', { start_time: '6 PM' });
  await add('Craft fair', '2026-11-05', { start_time: '10 AM' });
  await add('Concert', '2026-11-01', { start_time: '7 PM', source_name: 'Choir' });
  await add('Muted bingo', '2026-10-31', { start_time: '6 PM', source_name: "Sal's" });
  const hidden = await add('Hidden trivia', '2026-10-30', { start_time: '6 PM', source_name: 'Taproom' });
  // 25 more inside the 30 days, and the day after them.
  for (let n = 1; n <= 25; n += 1) await add(`Soon ${String(n).padStart(2, '0')}`, n <= 9 ? october(22 + n) : `2026-11-0${Math.min(n - 9, 7)}`, { source_name: `Host ${n}` });
  await add('Day 31', '2026-11-08', { start_time: '10 AM', source_name: 'Fair board' });
  await add('Far', '2027-01-05', { start_time: '10 AM', source_name: 'Fair board' });
  await signIn(ME);
  await db.query('select public.set_not_interested($1)', [hidden]);
  await db.exec('reset role');
  await db.query(`insert into public.feed_mutes (user_id, host, name) values ($1, $2, $2)`, [ME, "Sal's"]);
  await db.exec('set role authenticated');
  assert.deepEqual(await titles(MIX_AT), ['Next week'], 'the ranked list keeps its own window');
  const rows = await later(MIX_AT);
  assert.equal(rows.length, 27, 'every one of the 30 days: no cut at 20');
  assert.deepEqual(rows.slice(0, 2), ['Soon 01', 'Soon 02'], 'soonest first');
  assert.ok(rows.includes('Concert') && rows.includes('Craft fair'));
  assert.ok(!rows.includes('Day 31') && !rows.includes('Far'), 'nothing past the 30 days');
  assert.ok(!rows.includes('Hidden trivia') && !rows.includes('Muted bingo'), 'Not interested and Mute keep theirs out');
  assert.ok(!rows.includes('Next week'), 'nothing already in the ranked list');
  await db.exec('reset role; reset request.jwt.claim.sub; set role anon');
  const out = await later(MIX_AT);
  assert.equal(out.length, 29, 'signed out: the same, with nothing hidden');
  await db.exec('reset role');
});

test('the mix: a round holds every Event of the next 30 days once, the list\'s and those not in it yet; none past 30 days, over, called off, muted, hidden or a game you don\'t follow (town-feed 92)', async () => {
  await reset();
  await schools();
  await add('Bake sale', '2026-10-09', { start_time: '9 AM', source_name: 'Church' });
  await add('Book club', '2026-10-10', { start_time: '6 PM', source_name: 'Library' });
  for (let n = 0; n < 10; n += 1) await add(`Night ${n}`, october(9 + n), { start_time: '8 PM', source_name: `Host ${n}` });
  for (const d of ['2026-10-13', '2026-10-20', '2026-10-27']) await add('Trivia', d, { start_time: '7 PM', source_name: 'Taproom' });
  // In the list (its show-from day has come) but 43 days out.
  await add('Gala', '2026-11-20', { start_time: '6 PM', source_name: 'Arts council', shows_from: '2026-10-01' });
  // Not yet at their show-from day: new to you.
  await add('Harvest dinner', '2026-10-30', { start_time: '5 PM', source_name: 'Legion' });
  await add('Craft fair', '2026-11-06', { start_time: '10 AM', source_name: 'Quilters' });
  await add('Far fair', '2026-11-12', { start_time: '10 AM', source_name: 'Fair board' });
  await game('Cathedral Volleyball vs Sartell', '2026-10-25', 'Volleyball', ['cathedral', 'sartell'], { importance: 3 });
  const hockey = await game('Sartell Hockey vs Apollo', '2026-10-26', 'Hockey', ['sartell', 'apollo'], { importance: 3 });
  await game('Apollo Football vs Sartell: Homecoming', '2026-10-24', 'Football', ['apollo', 'sartell']);
  // On the phone from its 7 AM read; by noon the walk is over, the concert called off, the bar muted, the show hidden.
  await add('Morning walk', '2026-10-08', { start_time: '7 AM', end_at: '2026-10-08 09:00-05', source_name: 'Walkers' });
  const off = await add('Concert', '2026-10-15', { start_time: '7 PM', source_name: 'Choir' });
  await add('Loud night', '2026-10-11', { start_time: '9 PM', source_name: 'Loud bar' });
  const quilt = await add('Quilt show', '2026-10-12', { start_time: '1 PM', source_name: 'Quilt guild' });
  await follow(ME, 'team', 'cathedral');
  await signIn(ME);
  const phone = await holds('2026-10-08 07:00');
  assert.ok(!phone.includes(hockey), "a game you don't follow never reaches the phone, past the line either");
  await db.query('select public.set_not_interested($1)', [quilt]);
  await db.exec('reset role');
  await db.query(`insert into public.feed_mutes (user_id, host, name) values ($1, 'Loud bar', 'Loud bar')`, [ME]);
  await db.query('update public.club_events set cancelled_at = now() where id = $1', [off]);
  await signIn(ME);
  const others = ['Bake sale', 'Book club', 'Craft fair', 'Harvest dinner',
                  ...Array.from({ length: 10 }, (_, n) => `Night ${n}`), 'Trivia'].sort();
  const rounds = [];
  for (const round of [0, 1, 2, 3]) {
    const rows = await mix(round, phone);
    rounds.push(rows);
    assert.deepEqual(rows.filter((r) => !r.game).map((r) => r.title).sort(), others,
                     `round ${round}: every other Event once, one card a series, the new ones too`);
    assert.equal(new Set(rows.map((r) => r.id)).size, rows.length, 'each once');
  }
  assert.deepEqual([...new Set(rounds.flat().filter((r) => r.game).map((r) => r.title))].sort(),
                   ['Apollo Football vs Sartell: Homecoming', 'Cathedral Volleyball vs Sartell'],
                   "your team's game and the Big one, never a game you don't follow");
  assert.deepEqual((await mix(0, [...phone, ...phone].reverse())).filter((r) => !r.game).map((r) => r.title).sort(), others,
                   'an id sent twice still comes once');
  await db.exec('reset role');
});

test('the mix never puts the same host twice in a row (town-feed 66), round after round', async () => {
  await reset();
  const hosts = ['Taproom', 'Library', 'Legion'];
  for (let n = 0; n < 24; n += 1) await add(`Night ${n}`, october(9 + (n % 20)), { start_time: '7 PM', source_name: hosts[n % 3] });
  await db.exec('set role anon');
  const phone = await holds();
  assert.equal(phone.length, 24);
  for (let draw = 0; draw < 20; draw += 1) {
    for (const round of [0, 1]) {
      const rows = await mix(round, phone, [], MIX_AT, draw);
      assert.equal(rows.length, 24);
      const twice = rows.filter((r, i) => i > 0 && r.host === rows[i - 1].host);
      assert.deepEqual(twice, [], `draw ${draw}, round ${round}`);
    }
  }
  await db.exec('reset role');
});

test("the mix: the last 20 shown never come in the next round's first 20, nor in a small round's first half (town-feed 92)", async () => {
  await reset();
  for (let n = 0; n < 50; n += 1) await add(`Show ${n}`, october(9 + (n % 23)), { start_time: '7 PM', source_name: `Host ${n}` });
  await db.exec('set role anon');
  const phone = await holds();
  assert.equal(phone.length, 50);
  for (let draw = 0; draw < 20; draw += 1) {
    const first = (await mix(0, phone, phone.slice(-20), MIX_AT, draw)).map((r) => r.id);
    assert.equal(first.length, 50);
    assert.deepEqual(first.slice(0, 20).filter((id) => phone.slice(-20).includes(id)), [], `round 0, draw ${draw}: past the list's tail`);
    const next = (await mix(1, phone, first.slice(-20), MIX_AT, draw)).map((r) => r.id);
    assert.deepEqual(next.slice(0, 20).filter((id) => first.slice(-20).includes(id)), [], `round 1, draw ${draw}: past the round before`);
  }
  await db.exec('reset role');
  // 24 Events: half the round, 12, held back from its first 12 spots.
  await reset();
  for (let n = 0; n < 24; n += 1) await add(`Show ${n}`, october(9 + (n % 20)), { start_time: '7 PM', source_name: `Host ${n}` });
  await db.exec('set role anon');
  const small = await holds();
  for (let draw = 0; draw < 20; draw += 1) {
    const ten = (await mix(0, small, small.slice(-10), MIX_AT, draw)).map((r) => r.id);
    assert.deepEqual(ten.slice(0, 12).filter((id) => small.slice(-10).includes(id)), [], `the last 10, draw ${draw}`);
    const twenty = (await mix(0, small, small.slice(-20), MIX_AT, draw)).map((r) => r.id);
    assert.deepEqual(twenty.slice(0, 12).filter((id) => small.slice(-12).includes(id)), [],
                     `of the last 20, the 12 nearest the seam, draw ${draw}`);
  }
  await db.exec('reset role');
});

test('the mix: over 200 draws the Events new to you come earlier than the list\'s, and a game never gets that lift (town-feed 92)', async () => {
  await reset();
  await schools();
  for (let n = 0; n < 20; n += 1) await add(`Listed ${n}`, october(9 + (n % 12)), { start_time: '7 PM', source_name: `Host ${n}` });
  for (let n = 0; n < 8; n += 1) await add(`Coming ${n}`, october(23 + n), { start_time: '7 PM', source_name: `Later host ${n}` });
  await game('Apollo Football vs Sartell', '2026-10-27', 'Football', ['apollo', 'sartell']);
  await game('Sartell Football vs Apollo', '2026-11-03', 'Football', ['sartell', 'apollo']);
  await db.exec('set role anon');
  const phone = await holds();
  assert.equal(phone.length, 30, '20 from the list, 8 new, the 2 Big games new too');
  const spots = { Listed: [], Coming: [], game: [] };
  for (let draw = 0; draw < 200; draw += 1) {
    (await mix(0, phone, [], MIX_AT, draw)).forEach((r, i) => spots[r.game ? 'game' : r.title.split(' ')[0]].push(i));
  }
  const mean = (xs) => xs.reduce((a, b) => a + b, 0) / xs.length;
  assert.equal(spots.Listed.length, 200 * 20);
  assert.ok(mean(spots.Coming) < mean(spots.Listed) - 3, `new ${mean(spots.Coming)} against the list's ${mean(spots.Listed)}`);
  assert.ok(mean(spots.game) > mean(spots.Coming) + 3, `a new game ${mean(spots.game)} against new Events ${mean(spots.Coming)}`);
  await db.exec('reset role');
});

test('the mix: at most one card in five a game, the rest wait for the next round (town-feed 92)', async () => {
  await reset();
  await schools();
  for (let n = 0; n < 14; n += 1) await add(`Night ${n}`, october(9 + n), { start_time: '7 PM', source_name: `Host ${n}` });
  const games = [];
  for (let n = 0; n < 10; n += 1) {
    games.push(await game(`Cathedral Volleyball vs Sartell ${n}`, october(9 + 2 * n), 'Volleyball', ['cathedral', 'sartell'],
                          { importance: 3 }));
  }
  await follow(ME, 'team', 'cathedral');
  await signIn(ME);
  const phone = await holds();
  assert.equal(phone.length, 24, 'a school follower holds all ten games');
  const seen = new Set();
  for (let round = 0; round < 8; round += 1) {
    const rows = await mix(round, phone);
    const at = rows.map((r, i) => (r.game ? i : null)).filter((i) => i !== null);
    assert.ok(at.length >= 1 && at.length <= 4, `round ${round}: ${at.length} games beside 14 other Events`);
    at.forEach((i, k) => k > 0 && assert.ok(i - at[k - 1] >= 5, `round ${round}: games at ${at}`));
    assert.equal(rows.length, 14 + at.length, 'every other Event still comes');
    rows.filter((r) => r.game).forEach((r) => seen.add(r.id));
  }
  assert.ok(seen.size > 4, `the games left out come in later rounds: ${seen.size} of 10 in 8 rounds`);
  await db.exec('reset role');
});

test('the mix: a round of 11 shows once and the feed ends; 12 go round again (town-feed 92)', async () => {
  await reset();
  for (let n = 0; n < 11; n += 1) await add(`Night ${n}`, october(9 + n), { start_time: '7 PM', source_name: `Host ${n}` });
  await db.exec('set role anon');
  const eleven = await holds();
  assert.equal((await mix(0, eleven)).length, 11);
  assert.deepEqual(await mix(1, eleven), [], '5 Events on repeat is not a feed');
  assert.deepEqual(await mix(2, eleven), []);
  await db.exec('reset role');
  await add('Night 11', october(21), { start_time: '7 PM', source_name: 'Host 11' });
  await db.exec('set role anon');
  const twelve = await holds();
  assert.equal((await mix(1, twelve)).length, 12);
  assert.deepEqual(await mix(0, []), [], 'nothing sent, nothing drawn');
  await db.exec('reset role');
});

test('the mix: games never decide whether a round goes again; 10 other Events end the feed on every draw, 12 never do (town-feed 94)', async () => {
  await reset();
  await schools();
  for (let n = 0; n < 10; n += 1) await add(`Night ${n}`, october(9 + n), { start_time: '7 PM', source_name: `Host ${n}` });
  for (let n = 0; n < 6; n += 1) {
    await game(`Cathedral Volleyball vs Sartell ${n}`, october(9 + 2 * n), 'Volleyball', ['cathedral', 'sartell'], { importance: 3 });
  }
  await follow(ME, 'team', 'cathedral');
  await signIn(ME);
  const ten = await holds();
  assert.equal(ten.length, 16, '10 other Events and 6 games');
  const sizes = new Set();
  for (let draw = 0; draw < 30; draw += 1) {
    sizes.add((await mix(0, ten, [], MIX_AT, draw)).length);
    assert.deepEqual(await mix(1, ten, [], MIX_AT, draw), [], `draw ${draw}: 10 other Events, whatever the games`);
  }
  assert.ok(sizes.size > 1, `the cap leaves out a different number of games by the draw: ${[...sizes]}`);
  await db.exec('reset role');
  await add('Night 10', october(20), { start_time: '7 PM', source_name: 'Host 10' });
  await add('Night 11', october(21), { start_time: '7 PM', source_name: 'Host 11' });
  await signIn(ME);
  const twelve = await holds();
  for (let draw = 0; draw < 30; draw += 1) {
    assert.ok((await mix(1, twelve, [], MIX_AT, draw)).length >= 12, `draw ${draw}: 12 other Events go round again`);
  }
  await db.exec('reset role');
});

// The ads past the line (town-feed 108): a business's level 1 News with no last day.
async function laterAds(at = MIX_AT, news = true) {
  const { rows } = await db.query(
    `select id, title from public.get_town_feed(($1::timestamp at time zone 'America/Chicago'), $2, true) where kind = 'news'
     order by title`, [at, news]);
  return rows;
}
async function ad(title, host, more = {}) {
  await news(title, '2026-10-07 09:00', { source_name: host, ...more });
  await db.query('update public.board_items set importance = $2 where title = $1', [title, more.importance ?? 1]);
}
// A round of the mix with the ads among its Events.
async function mixWithAds(round, shown, draw = 0) {
  const { rows } = await db.query(
    `select m.kind, m.id, coalesce(e.source_name, b.source_name) as host
     from public.get_town_more(p_round => $1, p_shown => $2::uuid[],
                               p_now => ('${MIX_AT}'::timestamp at time zone 'America/Chicago') + $3 * interval '1 second')
          with ordinality m(kind, id, n)
     left join public.club_events e on e.id = m.id
     left join public.board_items b on b.id = m.id
     order by m.n`, [round, shown, draw]);
  return rows;
}

test('the later read brings the ads to an app that asks: level 1 News of a business you do not follow, with no last day, seen or not (town-feed 108)', async () => {
  await reset();
  await ad('Skip the line', "Bo's");
  await ad('Book the taproom', 'Taproom');
  await ad('Best tea', PEONY, { place_entry_id: 'white-peony' });
  await ad('Muted ad', 'Loud bar');
  await ad('Hidden ad', 'Quilt guild');
  await ad('Dated deal', 'Fair board', { ends_on: '2026-10-20' });
  await ad('Today only', 'Fair board', { starts_at: '2026-10-08 00:00' });
  await ad('Road closed', 'City', { category: 'road' });
  await ad('New menu', 'Library cafe', { importance: 2 });
  await ad('Taken down', 'Baker', { status: 'archived' });
  await followPlace(ME);
  await db.query(`insert into public.feed_mutes (user_id, host, name) values ($1, 'Loud bar', 'Loud bar')`, [ME]);
  await db.query(`insert into public.news_hides (user_id, item_id) select $1, id from public.board_items where title = 'Hidden ad'`, [ME]);
  await db.query(`insert into public.news_views (user_id, item_id) select $1, id from public.board_items where title = 'Skip the line'`, [ME]);
  await signIn(ME);
  assert.deepEqual((await laterAds()).map((r) => r.title), ['Book the taproom', 'Skip the line']);
  const above = await newsTitles(MIX_AT);
  assert.ok(above.includes('Best tea'), 'a follower has it above the line');
  assert.ok(!above.includes('Book the taproom') && !above.includes('Skip the line'), 'nobody else does');
  assert.deepEqual(await laterAds(MIX_AT, false), [], 'an app from before them gets none');
  await db.exec('reset role; reset request.jwt.claim.sub; set role anon');
  assert.deepEqual((await laterAds()).map((r) => r.title),
                   ['Best tea', 'Book the taproom', 'Hidden ad', 'Muted ad', 'Skip the line'], 'signed out: every one');
  await db.exec('reset role');
});

test('the mix spreads the ads: each once a round, at most 1 card in 15 over the rounds, never by its own host, gone once hidden, muted or taken down (town-feed 108)', async () => {
  await reset();
  for (let n = 0; n < 60; n += 1) await add(`Night ${n}`, october(9 + (n % 20)), { start_time: '7 PM', source_name: n < 6 ? "Bo's" : `Host ${n}` });
  const titles4 = ['Skip the line', 'Book the taproom', 'Two weeks of yoga', 'Best tea'];
  for (const [i, t] of titles4.entries()) await ad(t, ["Bo's", 'Taproom', 'Studio', 'Tea room'][i]);
  await db.exec('set role anon');
  const events = await holds();
  assert.equal(events.length, 60);
  const ads = (await laterAds()).map((r) => r.id);
  assert.equal(ads.length, 4);
  const plain = await mixWithAds(0, events);
  assert.ok(plain.every((r) => r.kind === 'again'), 'an app from before the ads sends none and gets none');
  const orders = new Set();
  let waited = 0;
  for (let draw = 0; draw < 25; draw += 1) {
    const rounds = [await mixWithAds(0, [...events, ...ads], draw), await mixWithAds(1, [...events, ...ads], draw)];
    for (const round of rounds) {
      const shown = round.filter((r) => r.kind === 'news').map((r) => r.id);
      assert.equal(new Set(shown).size, shown.length, 'each once');
      assert.deepEqual(round.filter((r) => r.kind === 'again').length, 60, 'the Events all stay');
      assert.ok(shown.length >= 3, "only Bo's ad may wait a round, for its own Event beside it");
      waited += 4 - shown.length;
      orders.add(shown.join());
    }
    const both = rounds.flat();
    const at = both.flatMap((r, i) => (r.kind === 'news' ? [i] : []));
    at.slice(1).forEach((spot, i) => assert.ok(spot - at[i] >= 15, `draw ${draw}: an ad at ${at[i]} and at ${spot}`));
    assert.ok([7, 21].includes(at[0]), 'the first after 7 Events, or 14 on when that one waits');
    both.forEach((r, i) => assert.ok(r.kind !== 'news' || (both[i - 1].host !== r.host && both[i + 1]?.host !== r.host),
                                     `draw ${draw}: ${r.host} beside itself`));
  }
  assert.ok(orders.size > 3, 'a new order each round');
  assert.ok(waited > 0, "Bo's waited at least once in 50 rounds");
  // Fewer than 14 Events: no ad, or it would be more than 1 card in 15.
  assert.ok((await mixWithAds(0, [...events.slice(0, 13), ...ads])).every((r) => r.kind === 'again'));
  // None of the 14 is Bo's: beside one, Bo's ad waits a round, and the feed's order moves with each run's new ids.
  const { rows: bos } = await db.query(`select id from public.club_events where source_name = 'Bo''s'`);
  const others = events.filter((id) => !bos.some((r) => r.id === id));
  assert.equal(others.length, 54);
  assert.equal((await mixWithAds(0, [...others.slice(0, 14), ...ads])).filter((r) => r.kind === 'news').length, 1);
  await db.exec('reset role');
  await people(db, ME);
  await db.query(`insert into public.feed_mutes (user_id, host, name) values ($1, 'Taproom', 'Taproom')`, [ME]);
  await db.query(`insert into public.news_hides (user_id, item_id) select $1, id from public.board_items where title = 'Skip the line'`, [ME]);
  await db.query(`update public.board_items set status = 'archived' where title = 'Best tea'`);
  await signIn(ME);
  const { rows: [{ id: yoga }] } = await db.query(`select id from public.board_items where title = 'Two weeks of yoga'`);
  assert.deepEqual((await mixWithAds(0, [...events, ...ads])).filter((r) => r.kind === 'news').map((r) => r.id), [yoga]);
  await db.exec('reset role');
});

test('the mix answers an app from before it: its old arguments and no p_last get its own list again, and no Places (town-feed 92)', async () => {
  await reset();
  await noPlaces();
  await db.exec('reset role');
  await db.query(`insert into public.places (lat, lon, family, name, entry_id, primary_type, search_logo)
                  values (45.5, -94.3, 'business', 'Cafe', 'cafe', 'cafe', '{"url":"https://x/cafe.webp"}')`);
  for (let n = 1; n <= 12; n += 1) await add(`Night ${n}`, day(n), { start_time: '7 PM', source_name: `Host ${n}` });
  await db.exec('set role anon');
  const { rows } = await db.query(`select id from public.get_town_feed(p_news => true) where kind = 'event'`);
  const list = rows.map((r) => r.id);
  for (const round of [0, 1]) {
    const { rows: got } = await db.query(
      `select kind, id from public.get_town_more(p_round => $1, p_opened => '{}'::uuid[], p_shown => $2::uuid[])`, [round, list]);
    assert.deepEqual(new Set(got.map((r) => r.kind)), new Set(['again']), `round ${round}: no Places`);
    assert.deepEqual(got.map((r) => r.id).sort(), [...list].sort());
  }
  assert.deepEqual((await db.query('select * from public.get_town_more()')).rows, []);
  await db.exec('reset role');
  const { rows: [{ n }] } = await db.query(`select count(*)::int as n from pg_proc where proname = 'get_town_more'`);
  assert.equal(n, 1, 'one get_town_more for PostgREST to pick');
  await noPlaces();
});

// Feed load (20261102155729_feed_once_per_open.sql): Event of the day reads only its slice of the Town
// feed, never the whole of it, and gives exactly what it gave when it read the whole feed.
const SHE = '00000000-0000-0000-0000-0000000000c1';
async function busyWeekend() {
  await reset();
  const e = {};
  const on = async (title, day, start, host, interests = null, importance = 3) => {
    e[title] = await add(title, day, { start_time: start, source_name: host });
    if (interests) await tagged(e[title], interests, importance);
    return e[title];
  };
  // Friday Oct 9, with the morning's picks.
  await on('Bake sale', '2026-10-09', '8 AM', 'Church', ['dining']);
  await on('Pancake breakfast', '2026-10-09', '9 AM', 'Legion', ['dining']);
  await on('Quilt show', '2026-10-09', '1 PM', 'Quilters', ['arts']);
  await on('Fix-It Clinic', '2026-10-09', '2 PM', 'Library', ['books']);
  await on('Parade', '2026-10-09', '3 PM', 'JoeTown', ['festivals'], 4);
  await on('Campus lecture', '2026-10-09', '4 PM', 'CSB', ['campus', 'books']);
  await on('Fall fair', '2026-10-09', '5 PM', 'Fair board', ['festivals'], 4);
  await on('Loud night', '2026-10-09', '9 PM', 'Loud bar', ['bars']);
  await on('Halloween party', '2026-10-09', '8 PM', 'Taproom', ['bars', 'live_music']);
  await on('Council meeting', '2026-10-09', '6 PM', 'City', [], 1);
  // The rest of each host's Events, which the feed's spacing reads, and a weekly regular.
  for (const d of ['2026-10-09', '2026-10-16', '2026-10-23']) await add('Trivia', d, { start_time: '7 PM', source_name: 'Taproom' });
  await on('Taproom brunch', '2026-10-10', '10 AM', 'Taproom', ['dining']);
  await on('Taproom show', '2026-10-10', '7 PM', 'Taproom', ['live_music'], 4);
  await on('Rummage sale', '2026-10-10', '9 AM', 'Church', ['dining']);
  await on('Campus concert', '2026-10-10', '2 PM', 'SJU', ['campus', 'live_music'], 4);
  await on('Campus play', '2026-10-12', '7 PM', 'CSB', ['campus', 'arts'], 4);
  await on('Fair cleanup', '2026-10-10', '8 AM', 'Fair board', ['outdoors']);
  await on('Legion fish fry', '2026-10-10', '5 PM', 'Legion', ['dining'], 4);
  await on('Second quilt show', '2026-10-13', '1 PM', 'Quilters', ['arts']);
  // Called off, and Hearted: out of the feed all the same, so never a pick.
  await db.query(`update public.club_events set cancelled_at = now() where id = $1`, [e.Parade]);
  await people(db, SHE);
  await db.query(`insert into public.event_likes (event_id, user_id) values ($1, $2)`, [e.Parade, SHE]);
  await standouts('2026-10-09', [e.Parade, e['Fall fair'], e['Quilt show'], e['Loud night'], e['Bake sale'],
                                 e['Campus lecture'], e['Pancake breakfast'], e['Halloween party']]);
  // Saturday Oct 10 has no picks; Sunday Oct 11 has nothing on.
  return e;
}

// Each viewer as the stories read them: signed out, a neighbour with a hidden Event, a muted host and
// a Going, and the admin (the Score line).
async function asViewer(who, e) {
  if (who === 'out') { await db.exec('reset role; reset request.jwt.claim.sub; reset request.jwt.claims; set role anon'); return; }
  await signIn(ME, ['dining', 'campus', 'arts']);
  await db.exec('reset role');
  await db.query(`insert into public.feed_mutes (user_id, host, name) values ($1, 'Loud bar', 'Loud bar') on conflict do nothing`, [ME]);
  await db.query(`insert into public.feed_actions (user_id, item_id, action, at)
                  values ($1, $2, 'not_interested', timestamptz '2026-10-01 12:00-05') on conflict do nothing`, [ME, e['Quilt show']]);
  await db.query(`insert into public.event_rsvps (event_id, user_id) values ($1, $2) on conflict do nothing`, [e['Taproom brunch'], ME]);
  await db.exec(`set role authenticated; ${who === 'admin' ? `set request.jwt.claims = '${ADMIN}'` : 'reset request.jwt.claims'}`);
}
const MOMENTS = ['00:00', '07:00', '10:30', '15:00', '18:30', '21:30', '23:30']
  .flatMap((t) => ['2026-10-09', '2026-10-10', '2026-10-11'].map((d) => `${d} ${t}`));
// The new functions through the lens (above): an Event's card unpacked into the old columns. A news row's
// category left the answer with codebase-health-2 03 (no app read it), so the old feed's is read as none.
const rowsOf = async (fn, at) => (await db.query(
  `select * from public.${fn}(($1::timestamp at time zone 'America/Chicago'))`, [at])).rows;

test('feed-load: Event of the day picks what it did when it read the whole feed: signed out, signed in, admin, every day and time', async () => {
  const e = await busyWeekend();
  const seen = {};
  for (const who of ['out', 'in', 'admin']) {
    await asViewer(who, e);
    for (const at of MOMENTS) {
      const now = await rowsOf('flat_event_of_the_day', at);
      seen[`${who} ${at}`] = now.map((r) => r.title);
    }
  }
  await db.exec('reset role; reset request.jwt.claims');
  // The stories reach every way a pick goes: picks that fit, a called-off pick, a hidden one, a muted
  // host's, one that's over, a day with no picks, a day with nothing on.
  assert.deepEqual(seen['out 2026-10-09 07:00'], ['Bake sale', 'Quilt show', 'Fall fair']);
  assert.deepEqual(seen['in 2026-10-09 07:00'], ['Bake sale', 'Campus lecture', 'Fall fair'],
                   'not the hidden quilt show, nor the muted loud night; the cancelled parade never');
  assert.deepEqual(seen['in 2026-10-09 10:30'], ['Pancake breakfast', 'Campus lecture', 'Fall fair'],
                   'the bake sale is over: the next morning pick takes its spot');
  assert.deepEqual(seen['out 2026-10-10 00:00'], ['Campus concert'],
                   "no picks: the feed's top Event; the Taproom show counts half behind its host's other Events");
  assert.deepEqual(seen['in 2026-10-10 00:00'], ['Taproom brunch'], 'no picks: the one you are Going to');
  assert.deepEqual(seen['out 2026-10-11 07:00'], [], 'nothing on');
  assert.ok(seen['admin 2026-10-09 07:00'].length === 3);
});

test('feed-load: get_town_feed is private.town_feed', async () => {
  await db.exec('reset role; reset request.jwt.claims');
  // A later migration that gives get_town_feed a body of its own again would leave Event of the day
  // reading the old one: change private.town_feed instead.
  const { rows: [{ def }] } = await db.query(`select pg_get_functiondef('public.get_town_feed(timestamptz, boolean, boolean, int, uuid[])'::regprocedure) as def`);
  assert.match(def, /private\.town_feed\(p_now, p_news, null, p_later, p_top_seed, p_last_top\)/);
});

// Calls to each function during one read, counted by Postgres itself (track_functions): the counts
// after it less those before it.
async function callsDuring(sql, as, names = ['get_town_feed', 'town_feed']) {
  const counts = async () => Object.fromEntries((await db.query(`select funcname, calls::int from pg_stat_xact_user_functions
    where funcname in (${names.map((n) => `'${n}'`).join(', ')})`)).rows.map((r) => [r.funcname, r.calls]));
  await db.exec(`reset role; begin; set local track_functions = 'all'`);
  const was = await counts();
  await db.exec(as);
  await db.query(sql);
  await db.exec('reset role');
  const now = await counts();
  await db.exec('commit');
  return Object.fromEntries(Object.entries(now).map(([f, n]) => [f, n - (was[f] ?? 0)]).filter(([, n]) => n > 0));
}

test('feed-load: with 5,000 people, Event of the day never works out the whole feed', async () => {
  await fiveThousand();
  const READER = '00000000-0000-0000-0001-000000000042';
  const at = '2026-10-08 12:00', morning = '2026-10-08 07:00';
  const eotd = (fn, when = at) => db.query(`select * from public.${fn}(($1::timestamp at time zone 'America/Chicago'))`, [when]);
  const q = (fn, when = morning) => `select * from public.${fn}(('${when}'::timestamp at time zone 'America/Chicago'))`;
  await signIn(READER);
  const as = `set role authenticated; set request.jwt.claim.sub = '${READER}'`;
  // heart_count runs once for each Event a read works out: Postgres's own count, the same on any machine.
  const worked = async (fn, when) => (await callsDuring(q(fn, when), as, ['heart_count'])).heart_count;
  // No picks written (Daily's other days, or a morning the job didn't run): the day's Events.
  assert.equal((await eotd('get_event_of_the_day')).rows.length, 1);
  const noPicks = [await worked('get_event_of_the_day', at), await worked('get_town_feed', at)];
  // The morning's picks: four of the day's Events.
  await db.exec('reset role');
  const { rows: today } = await db.query(`select id from public.club_events where event_date = '2026-10-08' order by title limit 4`);
  await standouts('2026-10-08', today.map((r) => r.id));
  await signIn(READER);
  const picked = (await eotd('flat_event_of_the_day', morning)).rows;
  assert.ok(picked.length >= 1);
  // Postgres's own count: it never runs the whole feed.
  assert.deepEqual(await callsDuring(q('get_event_of_the_day'), as), { town_feed: 1 });
  assert.deepEqual(await callsDuring(q('get_town_feed'), as), { get_town_feed: 1, town_feed: 1 });
  // Each read works out a slice, fewer Events than the whole feed, either way.
  const picks = [await worked('get_event_of_the_day', morning), await worked('get_town_feed', morning)];
  assert.ok(noPicks[0] < noPicks[1], `no picks: ${noPicks[0]} Events worked out against the feed's ${noPicks[1]}`);
  assert.ok(picks[0] < picks[1], `picks: ${picks[0]} Events worked out against the feed's ${picks[1]}`);
  console.log(`  Events worked out, Event of the day against the feed: no picks ${noPicks.join(' of ')}, picks ${picks.join(' of ')}`);
  await db.exec(`reset role; delete from public.places where entry_id like 'speed-place-%'`);
});

// Posts (town-feed 29, BP app references/post-screen): a neighbour's own words, maybe a photo, for 7
// days once the check said yes. The app asks with p_news, as it does for news.
async function post(by, words, more = {}) {
  await db.exec('reset role');
  const row = { at: '2026-10-08 09:00', status: 'approved', friendsOnly: false, tagged: null, photo: null, aspect: null,
                atNames: null, ...more };
  const { rows } = await db.query(
    `insert into public.club_events (kind, title, submitted_by, status, created_at, friends_only, tagged, image_url, image_aspect,
                                     at_names)
     values ('post', $1, $2, $3, ($4::timestamp at time zone 'America/Chicago'), $5, $6, $7, $8, $9) returning id`,
    [words, by, row.status, row.at, row.friendsOnly, row.tagged, row.photo, row.aspect,
     row.atNames && JSON.stringify(row.atNames)]);
  return rows[0].id;
}
async function posts(at, news = true) {
  const { rows } = await db.query(
    `select title, kind, poster, event_date, leaves_at from public.flat_town_feed(($1::timestamp at time zone 'America/Chicago'), $2)
     where kind = 'post'`, [at, news]);
  return rows;
}
const postTitles = async (at) => (await posts(at)).map((r) => r.title);

test('a neighbour\'s post shows for 7 days with who posted it, and only to an app that asks', async () => {
  await reset();
  await neighbour(ANNA, 'Anna Lee', { photo: PHOTO });
  await post(ANNA, 'Anyone up for sledding?');
  await signIn(ME);
  const [row] = await posts('2026-10-08 12:00');
  assert.equal(row.title, 'Anyone up for sledding?');
  assert.equal(row.event_date, null);
  assert.deepEqual(row.poster, { id: ANNA, name: 'Anna Lee', photo: PHOTO, tagged: [], friends_only: false, comments: 0 });
  assert.deepEqual(await posts('2026-10-08 12:00', false), [], 'an older app never gets a row with no date');
  assert.deepEqual(await postTitles('2026-10-15 08:59'), ['Anyone up for sledding?']);
  assert.deepEqual(await postTitles('2026-10-15 09:01'), [], 'gone after 7 days');
  assert.deepEqual(await postTitles('2026-10-08 08:59'), [], 'nor before it was posted');
});

test('a pending or refused post never shows, except a pending one to its poster', async () => {
  await reset();
  await neighbour(ANNA, 'Anna Lee');
  await post(ANNA, 'Waiting', { status: 'pending' });
  await post(ANNA, 'Refused', { status: 'rejected' });
  await signIn(ME);
  assert.deepEqual(await postTitles('2026-10-08 12:00'), []);
  await signIn(ANNA);
  assert.deepEqual(await postTitles('2026-10-08 12:00'), [], 'the feed shows only what the check passed');
});

test('a Friends-only post reaches the poster and their friends, and no one else', async () => {
  await reset();
  await neighbour(ANNA, 'Anna Lee');
  await neighbour(BEN, 'Ben Ortiz');
  await post(ANNA, 'Just for friends', { friendsOnly: true });
  await post(ANNA, 'For the Town', { at: '2026-10-08 08:00' });
  await signIn(ME);
  assert.deepEqual(await postTitles('2026-10-08 12:00'), ['For the Town']);
  assert.deepEqual((await db.query(`select title from public.club_events where kind = 'post'`)).rows.map((r) => r.title),
                   ['For the Town'], 'not even a plain read hands it over');
  await befriend(ME, ANNA);
  await signIn(ME);
  assert.deepEqual((await postTitles('2026-10-08 12:00')).sort(), ['For the Town', 'Just for friends']);
  await signIn(ANNA);
  assert.deepEqual((await postTitles('2026-10-08 12:00')).sort(), ['For the Town', 'Just for friends']);
  assert.deepEqual((await posts('2026-10-08 12:00')).map((r) => [r.title, r.poster.friends_only]).sort(),
                   [['For the Town', false], ['Just for friends', true]], 'and its card says who can see it');
  await signIn(BEN);
  assert.deepEqual(await postTitles('2026-10-08 12:00'), ['For the Town']);
  await db.exec(`reset role; reset request.jwt.claim.sub; set role anon`);
  assert.deepEqual(await postTitles('2026-10-08 12:00'), ['For the Town'], 'signed out sees the Town\'s only');
});

test('a post from someone you blocked, or who blocked you, or a nameless account, stays out', async () => {
  await reset();
  await neighbour(ANNA, 'Anna Lee');
  await neighbour(BEN, 'Ben Ortiz');
  await neighbour(CAL, '');
  await post(ANNA, 'From Anna');
  await post(BEN, 'From Ben');
  await post(CAL, 'From nobody');
  await db.query(`insert into private.blocks (blocker_id, blocked_id) values ($1, $2), ($3, $1)`, [ME, ANNA, BEN]);
  await signIn(ME);
  assert.deepEqual(await postTitles('2026-10-08 12:00'), []);
});

test('Not interested keeps out that post alone, even when two photo posts share no words', async () => {
  await reset();
  await neighbour(ANNA, 'Anna Lee');
  const one = await post(ANNA, '', { photo: 'https://example.com/a.jpg' });
  await post(ANNA, '', { photo: 'https://example.com/b.jpg', at: '2026-10-08 08:00' });
  await db.query(`insert into auth.users (id) values ($1) on conflict do nothing`, [ME]);
  await db.query(`insert into public.feed_actions (user_id, item_id, action, at)
                  values ($1, $2, 'not_interested', now())`, [ME, one]);
  await signIn(ME);
  assert.equal((await posts('2026-10-08 12:00')).length, 1);
});

test('a second post from the same neighbour counts half, as a host\'s second Event does', async () => {
  await reset();
  await neighbour(ANNA, 'Anna Lee');
  await neighbour(BEN, 'Ben Ortiz');
  await post(ANNA, 'A');
  await post(ANNA, 'B');
  await post(BEN, 'C');
  await signIn(ME);
  assert.deepEqual(await postTitles('2026-10-08 12:00'), ['A', 'C', 'B']);
});

test('your own post and a friend\'s rise above a stranger\'s; points halve each day', async () => {
  await reset();
  await neighbour(ANNA, 'Anna Lee');
  await neighbour(BEN, 'Ben Ortiz');
  await post(BEN, 'Stranger, just now', { at: '2026-10-08 11:00' });
  await post(BEN, 'Stranger, yesterday', { at: '2026-10-07 11:00' });
  await post(ANNA, 'Friend, this morning', { at: '2026-10-08 10:00' });
  await befriend(ME, ANNA);
  await db.exec('reset role');
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id) values ($1, 'profile', $2)`, [ME, ANNA]);
  await neighbour(ME, 'Me Myself');
  await post(ME, 'Mine, two days ago', { at: '2026-10-06 11:00' });
  await signIn(ME);
  // Friend: (1 + 3 yours + 2 new) × 0.94; stranger now: (1 + 2 new) × 0.97; mine: (1 + 3) × 0.25;
  // stranger yesterday: 1 × 0.5, not New any more.
  assert.deepEqual(await postTitles('2026-10-08 12:00'),
                   ['Friend, this morning', 'Stranger, just now', 'Mine, two days ago', 'Stranger, yesterday']);
});

test('the poster names the friends they tagged, in their order', async () => {
  await reset();
  await neighbour(ANNA, 'Anna Lee');
  await neighbour(BEN, 'Ben Ortiz');
  await neighbour(CAL, 'Cal Ng');
  await post(ANNA, 'Sledding', { tagged: [CAL, BEN] });
  await signIn(ME);
  const [row] = await posts('2026-10-08 12:00');
  assert.deepEqual(row.poster.tagged, [{ id: CAL, name: 'Cal Ng' }, { id: BEN, name: 'Ben Ortiz' }]);
  await signIn(CAL);
  const [mine] = await posts('2026-10-08 12:00');
  assert.deepEqual(mine.poster.tagged, [{ id: CAL, name: 'Cal Ng' }, { id: BEN, name: 'Ben Ortiz' }],
                   'a friend tagged sees their own name on it too');
});

test('a post sends its @names still good for the reader (town-feed 60): a blocked one is plain words', async () => {
  await reset();
  await neighbour(ANNA, 'Anna Lee');
  await neighbour(BEN, 'Ben Ortiz');
  await neighbour(CAL, 'Cal Ng');
  await post(ANNA, 'Thanks @Ben Ortiz and @Cal Ng', { atNames: [{ kind: 'user', id: BEN, name: 'Ben Ortiz' },
                                                                { kind: 'user', id: CAL, name: 'Cal Ng' }] });
  await post(ANNA, 'No names');
  await signIn(ME);
  const rows = await posts('2026-10-08 12:00');
  assert.deepEqual(rows.find((r) => r.title.startsWith('Thanks')).poster.at_names,
                   [{ kind: 'user', id: BEN, name: 'Ben Ortiz' }, { kind: 'user', id: CAL, name: 'Cal Ng' }]);
  assert.equal('at_names' in rows.find((r) => r.title === 'No names').poster, false, 'none: no key');
  await db.exec(`reset role; insert into private.blocks (blocker_id, blocked_id) values ('${CAL}', '${ME}')`);
  await signIn(ME);
  assert.deepEqual((await posts('2026-10-08 12:00')).find((r) => r.title.startsWith('Thanks')).poster.at_names,
                   [{ kind: 'user', id: BEN, name: 'Ben Ortiz' }]);
  await db.exec('reset role; delete from private.blocks');
});

test('a post with a photo sends its shape, so the card is the right size before the photo loads', async () => {
  await reset();
  await neighbour(ANNA, 'Anna Lee');
  await post(ANNA, 'Burger night', { photo: 'https://example.com/p.jpg', aspect: 0.8 });
  await signIn(ME);
  const [row] = await posts('2026-10-08 12:00');
  assert.ok(Math.abs(row.poster.aspect - 0.8) < 1e-6);
});

// The Event card (BP app codebase-health-2, tickets 02 and 03): the Town feed and Daily's Event of the day send
// each Event's card whole, beside only their own, read here as PostgREST hands an RPC's rows to the app
// (json_agg).
// What every feed row sends: news' and posts' columns, the feed's own, and the card (null on news and posts).
const FEED_KEYS = ['card', 'club_id', 'created_at', 'description', 'heart_count', 'hearted', 'id', 'image_url', 'in_club',
  'kind', 'leaves_at', 'location', 'place_picture', 'poster', 'reason', 'reason_name', 'recurrence', 'score',
  'source_name', 'source_url', 'title'];
const asTheAppReads = async (sql, params = []) => JSON.parse((await db.query(
  `select coalesce(json_agg(t), '[]')::text as body from (${sql}) t`, params)).rows[0].body);

test('the Town feed sends a full Event card: photo, found link, about, host, game, friends, hearts', async () => {
  await reset();
  // SJU Athletics' registry entry, as host_entries names it (live, and here from its migration).
  await db.exec(`delete from public.place_photos; delete from public.places;
    insert into public.sources (town, status, method, entry_id, url, name) values ('st-joseph-mn', 'active', 'fetch', 'activities-athletic-sju', 'https://gojohnnies.com/', 'SJU Athletics');
    insert into public.clubs (name, status, own_entry_id) values ('Johnnie Football Boosters', 'approved', 'activities-athletic-sju');
    insert into public.place_photos (entry_id, url, source_url, position, kind, status, hue, width, height) values
      ('activities-athletic-sju', 'https://x/sju-logo.webp', 'https://gojohnnies.com/', 0, 'logo', 'live', 20, null, null),
      ('clemens-field', 'https://x/field.webp', 'https://csbsju.edu/', 1, 'photo', 'live', null, 1600, 1067);
    insert into public.teams (id, name, short_name, logo_url) values
      ('saint-johns', 'Saint John''s', 'SJU', 'https://x/sju.png'), ('concordia', 'Concordia', 'Concordia', null);`);
  const id = await add('SJU Football vs Concordia', day(2), { source_name: 'SJU Athletics', start_time: '1 PM',
                                                             category: 'sports' });
  await db.query(`update public.club_events set location = 'Clemens Field', image_url = 'https://x/flyer.jpg',
      end_at = $2::date + time '21:00', place_entry_id = 'clemens-field', description = 'Homecoming against the Cobbers.',
      what = 'Football game', source_url = 'https://gojohnnies.com/sports/football/schedule', sport = 'Football',
      team_ids = '{saint-johns,concordia}', occasion = 'Homecoming', importance = 4
    where id = $1`, [id, day(2)]);
  // A neighbour's Heart, counted on the card (inside-cards 16).
  await people(db, BEN);
  await db.query(`insert into public.event_likes (event_id, user_id) values ($1, $2)`, [id, BEN]);
  await neighbour(ANNA, 'Anna Lee', { photo: PHOTO });
  await befriend(ME, ANNA);
  await goes(id, ANNA);
  await goes(id, ME);
  await signIn(ME);
  const rows = await asTheAppReads(`select * from public.get_town_feed(($1::timestamp at time zone 'America/Chicago'), true)`,
                                   [nowTown()]);
  await db.exec('reset role; delete from public.place_photos;');
  const row = rows.find((r) => r.id === id);
  const { card } = row;
  assert.equal(typeof card, 'object', 'one nested value, never a string the app has to parse again');
  assert.deepEqual(Object.keys(card).sort(), CARD_KEYS);
  assert.deepEqual([card.id, card.title, card.event_date, card.start_time, card.location, card.image_url, card.category],
                   [id, 'SJU Football vs Concordia', day(2), '1 PM', 'Clemens Field', 'https://x/flyer.jpg', 'sports']);
  assert.equal(new Date(card.end_at).toISOString(), `${day(2)}T21:00:00.000Z`);
  assert.deepEqual([card.club_name, card.source_name], ['Johnnie Football Boosters', 'SJU Athletics']);
  assert.deepEqual([card.going_count, card.going, card.cancelled, card.all_day], [2, true, false, false]);
  assert.deepEqual([card.heart_count, card.hearted], [1, false]);
  assert.equal(card.place_picture.url, 'https://x/field.webp');
  assert.deepEqual(card.host_picture, { url: 'https://x/sju-logo.webp', kind: 'logo', hue: 20 });
  assert.deepEqual([card.description, card.what, card.source_url],
                   ['Homecoming against the Cobbers.', 'Football game', 'https://gojohnnies.com/sports/football/schedule']);
  assert.deepEqual([card.game.sport, card.game.occasion, card.game.teams.map((t) => t.name), card.game.final],
                   ['Football', 'Homecoming', ["Saint John's", 'Concordia'], null]);
  assert.deepEqual(card.friends_going, [{ name: 'Anna', photo: PHOTO }]);
  // Beside the card, only the feed's own (codebase-health-2 03): news' and posts' columns are empty on an Event.
  assert.deepEqual(Object.keys(row).sort(), FEED_KEYS);
  assert.deepEqual([row.title, row.location, row.image_url, row.source_name, row.created_at, row.place_picture,
                    row.description, row.source_url, row.poster], [null, null, null, null, null, null, null, null, null]);
  assert.deepEqual([row.kind, row.heart_count, row.hearted], ['event', 1, false]);
});

test('the Town feed sends a bare Event card with empties, and none with news or a post', async () => {
  await reset();
  await neighbour(ANNA, 'Anna Lee');
  const id = await add('Porch jam', '2026-10-09', { source_name: null, submitted_by: ANNA, location: null, description: null });
  await news('Road work on Minnesota St', '2026-10-08 09:00', { category: 'road' });
  await post(ANNA, 'Anyone up for sledding?');
  await signIn(ME);
  const rows = await asTheAppReads(
    `select * from public.get_town_feed(('2026-10-08 12:00'::timestamp at time zone 'America/Chicago'), true)`);
  await db.exec('reset role');
  assert.deepEqual(rows.map((r) => r.kind).sort(), ['event', 'news', 'post']);
  const by = Object.fromEntries(rows.map((r) => [r.kind, r]));
  const { card } = by.event;
  assert.deepEqual(Object.keys(card).sort(), CARD_KEYS);
  assert.deepEqual(card, {
    id, title: 'Porch jam', event_date: '2026-10-09', start_time: null, location: null, image_url: null, category: null,
    club_name: null, source_name: null, end_at: null, all_day: false, created_at: card.created_at,
    going_count: 0, going: false, heart_count: 0, hearted: false, cancelled: false, place_picture: null,
    host: { target_type: 'profile', target_id: ANNA, name: 'Anna Lee', kind: null, picture: null, picture_kind: 'photo' },
    host_picture: null, teams: [], collabs: [], description: null, price: null, ages: null, signup_by: null, lat: null, lng: null, no_place: false,
    what: null, source_url: null, game: null, friends_going: [], live_kind: false, friends_going_at: null, recurrence: null, friends_only: false,
  });
  assert.ok(!Number.isNaN(Date.parse(card.created_at)));
  assert.deepEqual([by.news.card, by.post.card], [null, null]);
  // News and posts keep their own columns; every row sends the same keys.
  assert.deepEqual(rows.map((r) => Object.keys(r).sort()), [FEED_KEYS, FEED_KEYS, FEED_KEYS]);
  assert.deepEqual([by.news.title, by.news.source_name, by.post.title], ['Road work on Minnesota St', 'The Wandering Cow', 'Anyone up for sledding?']);
  assert.equal(by.event.title, null, "an Event's title is its card's");
});

test("Daily's Event of the day sends the Event card, with the found link and host picture it never had", async () => {
  await reset();
  await db.exec(`delete from public.daily_standouts; delete from public.place_photos; delete from public.places;
    insert into public.places (lat, lon, family, name, entry_id, search_logo) values
      (45.5, -94.3, 'business', 'The Wandering Cow', 'cow-wandering', '{"url": "https://x/cow-logo.webp", "hue": 19}');
    insert into public.sources (town, status, method, entry_id, url, name) values ('st-joseph-mn', 'active', 'fetch', 'cow-wandering', 'https://cow/events', 'The Wandering Cow');`);
  const id = await add('Sundae Social', '2026-10-09', { start_time: '6 PM', source_name: 'The Wandering Cow' });
  await db.query(`update public.club_events set source_url = 'https://cow/events/sundae' where id = $1`, [id]);
  await db.exec('set role anon');
  const rows = await asTheAppReads(
    `select * from public.get_event_of_the_day(('2026-10-09 07:00'::timestamp at time zone 'America/Chicago'))`);
  await db.exec('reset role; delete from public.places;');
  assert.deepEqual(rows.map((r) => r.card.title), ['Sundae Social']);
  // Beside the card, only the feed's own (codebase-health-2 03).
  assert.deepEqual(Object.keys(rows[0]).sort(), ['card', 'club_id', 'heart_count', 'hearted', 'id', 'in_club',
                                                 'leaves_at', 'reason', 'reason_name', 'recurrence', 'score']);
  const { card } = rows[0];
  assert.deepEqual(Object.keys(card).sort(), CARD_KEYS);
  assert.equal(card.source_url, 'https://cow/events/sundae');
  assert.deepEqual(card.host_picture, { url: 'https://x/cow-logo.webp', kind: 'logo', hue: 19 });
  assert.deepEqual([card.going, card.going_count, card.friends_going], [false, 0, []], 'signed out');
});

// Fresh every open (town-feed 41; Jesse, 2026-11-05).
const set = async (id, fields) => {
  await db.exec('reset role');
  for (const [k, v] of Object.entries(fields)) await db.query(`update public.club_events set ${k} = $1 where id = $2`, [v, id]);
};
const NOW = '2026-10-08 12:00';
const twoDays = '2026-10-10';

test('a card you have seen sinks each open you saw it, with no floor (town-feed 55), and never leaves', async () => {
  await reset();
  const first = await add('First', twoDays, { start_time: '10 AM', source_name: 'A' });
  await add('Second', twoDays, { start_time: '11 AM', source_name: 'B' });
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  assert.deepEqual(await titles(NOW), ['First', 'Second']);
  await viewed(first, YOU, '2026-10-05 09:00');
  await signIn(YOU);
  await db.exec(`set request.jwt.claims = '${JSON.stringify({ ...JSON.parse(ADMIN), sub: YOU })}'`);
  let rows = await feed(NOW);
  assert.deepEqual(rows.map((r) => r.title), ['Second', 'First']);
  assert.equal(rows[1].score.seen, 0.6);
  await viewed(first, YOU, '2026-10-06 09:00');
  await viewed(first, YOU, '2026-10-07 09:00');
  await signIn(YOU);
  await db.exec(`set request.jwt.claims = '${JSON.stringify({ ...JSON.parse(ADMIN), sub: YOU })}'`);
  rows = await feed(NOW);
  assert.ok(Math.abs(rows[1].score.seen - 0.216) < 1e-9, '0.6 three times: no floor stops it at 0.3');
  assert.equal(rows.length, 2);
  await db.exec('reset request.jwt.claims');
});

test('a view again the same day counts as another open, 10 minutes or more on', async () => {
  await reset();
  const first = await add('First', twoDays, { start_time: '10 AM', source_name: 'A' });
  await viewed(first, YOU, '2026-10-08 09:00');
  await viewed(first, YOU, '2026-10-08 09:05');
  await viewed(first, YOU, '2026-10-08 09:20');
  await db.exec('reset role');
  const { rows } = await db.query(`select times from public.feed_actions where item_id = $1`, [first]);
  assert.deepEqual(rows, [{ times: 2 }], 'still one row a day');
  await signIn(YOU);
  assert.deepEqual((await db.query(`select times from private.my_seen(($1::timestamp at time zone 'America/Chicago'))`, [NOW])).rows, [{ times: 2 }]);
});

test('seeing one date of a repeating Event is seeing them all, and only its first date is New', async () => {
  await reset();
  const monday = await add('Reflection', '2026-10-05', { start_time: '10 AM', source_name: 'Gallery' });
  await add('Reflection', '2026-10-09', { start_time: '10 AM', source_name: 'Gallery', created_at: '2026-10-08 06:00-05' });
  await add('Brand new', '2026-10-09', { start_time: '10 AM', source_name: 'Other', created_at: '2026-10-08 06:00-05' });
  await add('Old', '2026-10-10', { start_time: '10 AM', source_name: 'Third' });
  await db.exec('set role anon');
  assert.deepEqual((await feed(NOW)).map((r) => [r.title, r.reason === 'new']),
                   [['Brand new', true], ['Reflection', false], ['Old', false]], 'a daily exhibit reads New only once');
  await viewed(monday, YOU, '2026-10-05 12:00');
  await signIn(YOU);
  assert.deepEqual((await titles(NOW)), ['Brand new', 'Old', 'Reflection'], 'seen last week, sunk this week');
});

test('on its own day a real happening comes back once; an exhibit does not', async () => {
  await reset();
  const bingo = await add('Bingo', '2026-10-08', { start_time: '7 PM', source_name: 'Hall' });
  const show = await add('Bréagán', '2026-10-08', { start_time: '2 PM', source_name: 'Gallery' });
  await set(show, { what: 'Art exhibit' });
  await add('Tomorrow', '2026-10-09', { start_time: '7 PM', source_name: 'Other' });
  await viewed(bingo, YOU, '2026-10-05 12:00');
  await viewed(show, YOU, '2026-10-05 12:00');
  await signIn(YOU);
  assert.deepEqual(await titles('2026-10-08 09:00'), ['Bingo', 'Tomorrow', 'Bréagán']);
  await viewed(bingo, YOU, '2026-10-08 09:30');
  await signIn(YOU);
  assert.deepEqual(await titles('2026-10-08 10:00'), ['Tomorrow', 'Bréagán', 'Bingo'], 'seen today, it sinks again');
});

test("a friend's Going since you saw it brings a card back, until you see it again", async () => {
  await reset();
  const friend = '00000000-0000-0000-0000-0000000000e7';
  const when = day(3);
  const show = await add('Show', when, { start_time: '7 PM', source_name: 'A' });
  await add('Other', when, { start_time: '7 PM', source_name: 'B' });
  await neighbour(friend, 'Kate Moss');
  await befriend(ME, friend);
  await viewed(show, ME, `${day(0)} 08:00`);
  await signIn(ME);
  assert.deepEqual(await titles(`${day(0)} 12:00`), ['Other', 'Show']);
  await goes(show, friend, `${day(0)} 09:00-05`);
  await signIn(ME);
  assert.deepEqual(await titles(`${day(0)} 12:00`), ['Show', 'Other'], 'back, with the friend lift');
  await db.exec(`reset role; update public.club_events set start_time = '7 PM' where id = '${show}'`);
  await viewed(show, ME, `${day(1)} 08:00`);
  await signIn(ME);
  const again = (await feed(`${day(1)} 12:00`)).find((r) => r.title === 'Show');
  assert.equal(again.friends_going.length, 1);
  await db.exec('reset role');
  await db.query('delete from auth.users where id = $1', [friend]);
});

test('live: up to 3 on right now lead, your Going first, then the most yours, then most Going, then importance (town-feed 56)', async () => {
  await reset();
  const LIVE = ['Concert', 'Game', 'Talk', 'Bingo'];
  const ids = {};
  for (const t of LIVE) ids[t] = await add(t, '2026-10-08', { start_time: t === 'Game' ? '6:15 PM' : '6 PM', source_name: `Host ${t}` });
  await add('Later tonight', '2026-10-08', { start_time: '9 PM', source_name: 'Late' });
  await set(ids.Game, { importance: 4 });
  await set(ids.Talk, { lat: 45.56, lng: -94.32 });
  await signIn(YOU);
  await goes(ids.Bingo, YOU);
  await neighbour(ME, 'Mia Lee');
  await goes(ids.Concert, ME);
  await signIn(YOU);
  const rows = await titles('2026-10-08 18:30');
  assert.deepEqual(rows.slice(0, 3), ['Bingo', 'Talk', 'Concert'], 'your Going, then your town, then most Going; importance only after');
  await db.exec('reset role');
});

test('live: a host you said Not interested to never leads', async () => {
  await reset();
  const other = await add('Other night', '2026-10-01', { start_time: '6 PM', source_name: 'A' });
  await add('Concert', '2026-10-08', { start_time: '6 PM', source_name: 'A' });
  await add('Festival', '2026-10-09', { start_time: '6 PM', source_name: 'B' });
  await signIn(YOU);
  assert.equal((await titles('2026-10-08 18:30'))[0], 'Concert');
  await db.query(`select public.set_not_interested($1)`, [other]);
  assert.equal((await titles('2026-10-08 18:30'))[0], 'Festival');
});

test('live: a card stays on top while it is on, however often you have seen it (town-feed 56)', async () => {
  await reset();
  const concert = await add('Concert', '2026-10-08', { start_time: '6 PM', source_name: 'A' });
  await add('Festival', '2026-10-09', { start_time: '6 PM', source_name: 'B' });
  await set(concert, { importance: 3 });
  await signIn(YOU);
  assert.equal((await titles('2026-10-08 18:30'))[0], 'Concert');
  await viewed(concert, YOU, '2026-10-08 18:31');
  await signIn(YOU);
  assert.equal((await titles('2026-10-08 18:45'))[0], 'Concert', 'seen on one open, still live');
  await viewed(concert, YOU, '2026-10-08 18:46');
  await signIn(YOU);
  assert.equal((await titles('2026-10-08 19:00'))[0], 'Concert', 'seen on two, still on top');
});

test('live: only what runs under 12 hours leads (town-feed 56)', async () => {
  await reset();
  await add('All-day market', '2026-10-08', { start_time: '8 AM', end_at: '2026-10-08 21:00-05', source_name: 'A' });
  await add('Concert', '2026-10-08', { start_time: '6 PM', end_at: '2026-10-08 21:00-05', source_name: 'B' });
  await add('Later', '2026-10-10', { start_time: '6 PM', source_name: 'C' });
  await signIn(YOU);
  await db.exec(`set request.jwt.claims = '${JSON.stringify({ ...JSON.parse(ADMIN), sub: YOU })}'`);
  const rows = await feed('2026-10-08 18:30');
  assert.deepEqual(rows.filter((r) => r.score.live).map((r) => r.title), ['Concert'], '13 hours is too long to lead');
  await db.exec('reset role; reset request.jwt.claims');
});

test('live: an interest beats your town among those on now (town-feed 56)', async () => {
  await reset();
  const yoga = await add('Yoga', '2026-10-08', { start_time: '6 PM', source_name: 'A' });
  const talk = await add('Talk', '2026-10-08', { start_time: '6 PM', source_name: 'B' });
  await set(talk, { lat: 45.56, lng: -94.32 });
  await db.query(`update public.club_events set interests = '{wellness}', category = 'wellness', interests_tagged_at = now()
                  where id = $1`, [yoga]);
  await signIn(YOU, ['wellness']);
  assert.deepEqual((await titles('2026-10-08 18:30')).slice(0, 2), ['Yoga', 'Talk']);
  await db.exec('reset role');
});

test('starting soon: after what is on now, what starts within the hour takes the top, soonest first (happening-now 02)', async () => {
  await reset();
  await add('On A', '2026-10-08', { start_time: '6 PM', source_name: 'A' });
  await add('On B', '2026-10-08', { start_time: '6 PM', source_name: 'B' });
  await add('In 40', '2026-10-08', { start_time: '7:10 PM', source_name: 'C' });
  await add('In 20', '2026-10-08', { start_time: '6:50 PM', source_name: 'D' });
  const fav = await add('Favourite', '2026-10-09', { start_time: '6 PM', source_name: 'E' });
  await set(fav, { importance: 4 });
  await db.query(`update public.club_events set interests = '{wellness}', category = 'wellness', interests_tagged_at = now()
                  where id = $1`, [fav]);
  await signIn(YOU, ['wellness']);
  const rows = await titles('2026-10-08 18:30');
  assert.deepEqual(rows.slice(0, 3).slice(0, 2).sort(), ['On A', 'On B']);
  assert.equal(rows[2], 'In 20', 'the third spot: the soonest to start');
  assert.equal(rows[3], 'Favourite', 'the top stays 3: In 40 waits on its points');
  await db.exec('reset role');
});

test('starting soon: not 61 minutes out, not a meeting, not a host you said Not interested to (happening-now 02)', async () => {
  const setup = async () => {
    await reset();
    const fav = await add('Favourite', '2026-10-09', { start_time: '6 PM', source_name: 'E' });
    await set(fav, { importance: 4 });
    await db.query(`update public.club_events set interests = '{wellness}', category = 'wellness', interests_tagged_at = now()
                    where id = $1`, [fav]);
  };
  const first = async () => { await signIn(YOU, ['wellness']); const t = (await titles('2026-10-08 18:30'))[0]; await db.exec('reset role'); return t; };
  await setup();
  await add('In 59', '2026-10-08', { start_time: '7:29 PM', source_name: 'A' });
  assert.equal(await first(), 'In 59', 'within the hour beats the points');
  await setup();
  await add('In 61', '2026-10-08', { start_time: '7:31 PM', source_name: 'A' });
  assert.equal(await first(), 'Favourite', '61 minutes out stays out');
  await setup();
  const council = await add('Council', '2026-10-08', { start_time: '6:40 PM', source_name: CITY });
  await set(council, { what: 'Meeting', importance: 1 });
  assert.equal(await first(), 'Favourite', 'a meeting in 10 minutes stays out');
  await setup();
  const other = await add('Other night', '2026-10-01', { start_time: '6 PM', source_name: 'A' });
  await add('Concert', '2026-10-08', { start_time: '6:45 PM', source_name: 'A' });
  await signIn(YOU, ['wellness']);
  await db.query(`select public.set_not_interested($1)`, [other]);
  await db.exec('reset role');
  assert.equal(await first(), 'Favourite', 'a Not interested host stays out');
});

// A part of a long Event (happening-now 04): the Fall exhibit runs all month; its 3 PM Artist talk makes its card
// live. The Favourite has the points to lead otherwise.
async function exhibitWithTalk({ ends = null, title = 'Artist talk', sameAs = false } = {}) {
  await reset();
  const fav = await add('Favourite', '2026-10-09', { start_time: '6 PM', source_name: 'E' });
  await set(fav, { importance: 4 });
  await db.query(`update public.club_events set interests = '{wellness}', category = 'wellness', interests_tagged_at = now()
                  where id = $1`, [fav]);
  const exhibit = await add('Fall exhibit', '2026-10-01', { start_time: '10 AM', end_at: '2026-10-31 17:00-05', source_name: 'Gallery' });
  await db.query(`insert into public.event_parts (event_id, title, starts_at, ends_at, source_url, source_line, same_as)
                  values ($1, $2, '2026-10-08 15:00-05', $3, 'https://gallery.example/', 'Artist talk Thursday at 3 PM', $4)`,
                 [exhibit, title, ends, sameAs ? fav : null]);
  return exhibit;
}
const partFeed = async (at) => {
  await signIn(YOU, ['wellness']);
  const { rows } = await db.query(
    `select f.card->>'title' as title, f.card->'part' as part
     from public.get_town_feed(($1::timestamp at time zone 'America/Chicago')) f where f.kind = 'event'`, [at]);
  await db.exec('reset role');
  return rows;
};
const lead = async (at) => (await partFeed(at))[0].title;

test('a part: an exhibit with a 3 PM talk is live from 3 to 4 PM and leads, with the talk on its card (happening-now 04)', async () => {
  await exhibitWithTalk();
  const rows = await partFeed('2026-10-08 15:30');
  assert.equal(rows[0].title, 'Fall exhibit', 'on now: it leads');
  assert.deepEqual(rows[0].part, { title: 'Artist talk', starts_at: '2026-10-08T20:00:00+00:00', ends_at: '2026-10-08T21:00:00+00:00', live: true },
                   'no stated end: 1 hour');
  assert.equal(rows.length, 2, 'one card for the Event, never a second for its part');
  assert.equal(await lead('2026-10-08 15:59'), 'Fall exhibit');
  assert.equal(await lead('2026-10-08 16:00'), 'Favourite', 'over at 4 PM');
  assert.equal(await lead('2026-10-08 13:30'), 'Favourite', 'not live before it');
  assert.equal(await lead('2026-10-08 14:40'), 'Fall exhibit', 'within the hour it takes a starting-soon spot');
  assert.equal((await partFeed('2026-10-08 16:00'))[1].part, null, 'a part that is over leaves the card');
});

test('a part: a stated end of 3:30 leaves at 3:30 (happening-now 04)', async () => {
  await exhibitWithTalk({ ends: '2026-10-08 15:30-05' });
  assert.equal(await lead('2026-10-08 15:29'), 'Fall exhibit');
  assert.equal(await lead('2026-10-08 15:30'), 'Favourite');
});

test('a part: not a real happening, or an Event of its own, never makes its Event live (happening-now 04)', async () => {
  await exhibitWithTalk({ title: 'Holiday sale' });
  assert.equal(await lead('2026-10-08 15:30'), 'Favourite', 'a sale is no happening (live_kind)');
  await exhibitWithTalk({ sameAs: true });
  const rows = await partFeed('2026-10-08 15:30');
  assert.equal(rows[0].title, 'Favourite', 'its own card is the one');
  assert.equal(rows.find((r) => r.title === 'Fall exhibit').part, null);
});

test('a part: one running 12 hours or longer never reaches the card, nor makes it live (happening-now review)', async () => {
  await exhibitWithTalk({ ends: '2026-10-09 03:00-05' });
  const rows = await partFeed('2026-10-08 15:30');
  assert.equal(rows[0].title, 'Favourite');
  assert.equal(rows.find((r) => r.title === 'Fall exhibit').part, null, 'no "Now · Artist talk" for a 12-hour part');
});

// An Event's parts as its page reads them (get_event_parts, happening-now review): finished on the server, by start.
test('an Event page reads its finished parts: by start, an hour when no end, one with its own Event listed too, live marked', async () => {
  const exhibit = await exhibitWithTalk();
  const fav = (await db.query(`select id from public.club_events where title = 'Favourite'`)).rows[0].id;
  await db.query(`insert into public.event_parts (event_id, title, starts_at, ends_at, source_url, source_line, same_as)
                  values ($1, 'Holiday sale', '2026-10-08 10:00-05', null, 'x', 'Holiday sale 10 AM', null),
                         ($1, 'Overnight vigil', '2026-10-09 18:00-05', '2026-10-10 08:00-05', 'x', 'Vigil 6 PM to 8 AM', null),
                         ($1, 'Dance night', '2026-10-09 20:00-05', null, 'x', 'Dance night 8 PM', $2)`, [exhibit, fav]);
  await db.exec(`set role anon; set request.jwt.claims = '{"role": "anon"}'`);
  try {
    const { rows } = await db.query(`select title, starts_at, ends_at, live from public.get_event_parts($1)`, [exhibit]);
    assert.deepEqual(rows.map((r) => r.title), ['Holiday sale', 'Artist talk', 'Overnight vigil', 'Dance night'],
      'by start; the part that is an Event of its own is a line on the page too (WinterWalk\'s Tree Lighting, Jesse 2026-11-15)');
    assert.deepEqual(rows.map((r) => r.live), [false, true, false, false],
      'a sale is no happening, 14 hours is too long, and a part with its own card is never live here (its card is)');
    assert.equal(rows[1].ends_at.getTime() - rows[1].starts_at.getTime(), 3600e3, 'no stated end: 1 hour');
  } finally {
    await db.exec('reset role; reset request.jwt.claims');
  }
});

test('parts that start together list the shortest first: Santa\'s arrival above the 4-to-6 sampling (WinterWalk, Jesse 2026-11-15)', async () => {
  const exhibit = await exhibitWithTalk();
  await db.query(`insert into public.event_parts (event_id, title, starts_at, ends_at, source_url, source_line)
                  values ($1, 'Chair massages', '2026-10-08 16:00-05', '2026-10-08 18:00-05', 'x', 'Chair massages 4-6 pm'),
                         ($1, 'Santa arrives', '2026-10-08 16:00-05', null, 'x', 'Santa arrives at 4 pm')`, [exhibit]);
  const { rows } = await db.query(`select title from public.get_event_parts($1) where starts_at = '2026-10-08 16:00-05'`, [exhibit]);
  assert.deepEqual(rows.map((r) => r.title), ['Santa arrives', 'Chair massages'], 'a moment (an hour) before a two-hour slot, not A to Z');
});

test('an Event the caller may not read shows none of its parts, nor does the raw table (happening-now review)', async () => {
  const exhibit = await exhibitWithTalk();
  await db.query(`update public.club_events set status = 'pending' where id = $1`, [exhibit]);
  await db.exec(`set role anon; set request.jwt.claims = '{"role": "anon"}'`);
  try {
    assert.deepEqual((await db.query(`select * from public.get_event_parts($1)`, [exhibit])).rows, []);
    assert.deepEqual((await db.query(`select title from public.event_parts`)).rows, [], 'a pending Event\'s parts stay hidden');
  } finally {
    await db.exec('reset role; reset request.jwt.claims');
  }
});

test('what can be live: a real happening with a start, never a place being open, nor routine business', async () => {
  await reset();
  const kinds = [
    ['Concert', 'Concert', 3, true], ['Talk', 'Talk', 3, true], ['Gallery reception', 'Gallery reception', 3, true],
    ['Basketball', 'Basketball game', 3, true], ['Market', 'Holiday market', 3, true], ['Bingo', 'Bingo night', 3, true],
    ['Bréagán', 'Art exhibit', 3, false], ['Treasure sale', 'Church sale', 3, false], ['Open house', 'Open house', 3, false],
    ['Dysport', 'Promotion', 3, false], ['Hooplah', 'Holiday shopping', 3, false], ['Board', 'Board meeting', 3, false],
    ['Saleh talk', 'Talk', 3, true], ['Council', 'Meeting', 1, false], ['Trivia', 'Trivia', 1, false],
  ];
  for (const [title, what, importance, want] of kinds) {
    const { rows: [{ live }] } = await db.query(`select private.is_live_kind($1, $2, $3, false, '7 PM', '2026-10-08', null) as live`, [what, title, importance]);
    assert.equal(live, want, title);
  }
  const q = (args) => db.query(`select private.is_live_kind(${args}) as live`);
  assert.equal((await q(`null, 'Sidewalk Sale', 3, false, '7 PM', '2026-10-08', null`)).rows[0].live, false, 'its title until tagged');
  assert.equal((await q(`'Concert', 'x', 3, true, null, '2026-10-08', null`)).rows[0].live, false, 'all day');
  assert.equal((await q(`'Concert', 'x', 3, false, null, '2026-10-08', null`)).rows[0].live, false, 'no start');
  assert.equal((await q(`'Festival', 'x', 2, false, '7 PM', '2026-10-08', '2026-10-09 01:00-05'`)).rows[0].live, true, 'past midnight');
  assert.equal((await q(`'Festival', 'x', 2, false, '7 PM', '2026-10-08', '2026-10-13 21:00-05'`)).rows[0].live, false, 'over days');
});

test('your town counts more, by its own map point or its place: within 4.5 miles', async () => {
  await reset();
  const here = await add('Here', twoDays, { start_time: '10 AM', source_name: 'A' });
  const place = await add('At a place here', twoDays, { start_time: '10 AM', source_name: 'B' });
  const far = await add('St. Cloud', twoDays, { start_time: '10 AM', source_name: 'C' });
  await add('Nowhere known', twoDays, { start_time: '10 AM', source_name: 'D' });
  await set(here, { lat: 45.5807, lng: -94.3925 });
  await set(far, { lat: 45.5579, lng: -94.1632 });
  await db.query(`insert into public.places (lat, lon, family, name, entry_id) values (45.56, -94.32, 'business', 'A shop', 'shop-41')`);
  await set(place, { place_entry_id: 'shop-41' });
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  const rows = await feed(NOW);
  assert.deepEqual(Object.fromEntries(rows.map((r) => [r.title, r.score.town])),
                   { Here: 1.5, 'At a place here': 1.5, 'St. Cloud': 1, 'Nowhere known': 1 });
  await db.exec(`reset request.jwt.claims; reset role; delete from public.places where entry_id = 'shop-41'`);
});

test('each further card of a kind counts 0.8, so one kind can not fill the top', async () => {
  await reset();
  for (const n of [1, 2, 3]) await add(`Market ${n}`, twoDays, { start_time: `${n} PM`, source_name: `Market ${n}`, category: 'markets' });
  await add('Concert', twoDays, { start_time: '4 PM', source_name: 'Hall', category: 'live_music' });
  await db.exec('set role anon');
  assert.deepEqual(await titles(NOW), ['Market 1', 'Concert', 'Market 2', 'Market 3']);
});

test('News you have seen leaves the feed, and see_news takes only your own', async () => {
  await reset();
  await add('Event', twoDays, { start_time: '1 PM', source_name: 'A' });
  await news('First story', '2026-10-08 11:00', { source_name: 'One' });
  await news('Second story', '2026-10-08 10:00', { source_name: 'Two' });
  const { rows: [{ id }] } = await db.query(`select id from public.board_items where title = 'First story'`);
  await signIn(YOU);
  assert.deepEqual(await newsTitles(NOW), ['First story', 'Event', 'Second story']);
  await db.query(`select public.see_news($1::uuid[])`, [[id, '00000000-0000-0000-0000-000000000999']]);
  assert.deepEqual(await newsTitles(NOW), ['Second story', 'Event']);
  assert.equal((await db.query(`select * from public.news_views`)).rows.length, 1);
  await signIn(ME);
  assert.deepEqual(await newsTitles(NOW), ['First story', 'Event', 'Second story'], 'yours is yours');
  assert.deepEqual((await db.query(`select * from public.news_views`)).rows, [], 'nobody reads anyone else');
  await db.exec('set role anon; reset request.jwt.claim.sub');
  await assert.rejects(db.query(`select public.see_news($1::uuid[])`, [[id]]), 'signed out sends none');
  await db.exec('reset role; delete from public.news_views');
});

test('middle school sports and Knowledge Bowl go only to those who picked it, follow it, have a friend Going, or are Going; a concert stays', async () => {
  await reset();
  const game = await add('Girls Basketball · MS', day(2), { start_time: '4 PM', source_name: 'Kennedy' });
  await db.query(`update public.club_events set interests = '{watch_sports,middle_school}', interests_tagged_at = now() where id = $1`, [game]);
  const band = await add('6th Grade Band', day(2), { start_time: '7 PM', source_name: 'Kennedy' });
  await db.query(`update public.club_events set interests = '{live_music,middle_school}', interests_tagged_at = now() where id = $1`, [band]);
  const bowl = await add('JH Knowledge Bowl', day(2), { start_time: '9 AM', source_name: 'Kennedy' });
  await db.query(`update public.club_events set interests = '{games,middle_school}', interests_tagged_at = now(), what = 'Knowledge bowl' where id = $1`, [bowl]);
  await add('Concert', day(2), { start_time: '7 PM', source_name: 'Hall' });
  // A K-8 school's Knowledge Bowl with no grade tag, whose words say "Quiz competition", is middle school's too; a high
  // school's stays everyone's (watch-every-place 50).
  const quiz = await add('Knowledge Bowl', day(3), { start_time: '2 PM', source_name: 'Kennedy Community School' });
  await db.query(`update public.club_events set interests = '{games,families_kids}', interests_tagged_at = now(),
                  what = 'Quiz competition', activity_name = 'Knowledge Bowl' where id = $1`, [quiz]);
  const high = await add('Sartell Knowledge Bowl vs North Branch', day(2), { start_time: '9 AM', source_name: 'Sartell' });
  await db.query(`update public.club_events set interests = '{games,high_school}', interests_tagged_at = now() where id = $1`, [high]);
  const at = `${day(0)} 12:00`;
  await db.exec('set role anon');
  assert.deepEqual((await titles(at)).sort(), ['6th Grade Band', 'Concert', 'Sartell Knowledge Bowl vs North Branch'], 'signed out');
  await signIn(YOU, ['watch_sports']);
  assert.deepEqual((await titles(at)).sort(), ['6th Grade Band', 'Concert', 'Sartell Knowledge Bowl vs North Branch'],
    'a sports fan who did not pick it');
  await signIn(YOU, ['middle_school']);
  assert.ok((await titles(at)).includes('Girls Basketball · MS'), 'picked Middle school');
  assert.ok((await titles(at)).includes('JH Knowledge Bowl'), 'picked Middle school');
  assert.ok((await titles(at)).includes('Knowledge Bowl'), 'picked Middle school: the K-8 one too');
  await signIn(YOU);
  await goes(game, YOU);
  await signIn(YOU);
  assert.ok((await titles(at)).includes('Girls Basketball · MS'), 'Going');
  await db.exec('reset role; delete from public.event_rsvps');
  const friend = '00000000-0000-0000-0000-0000000000e8';
  await neighbour(friend, 'Kate Moss');
  await befriend(YOU, friend);
  await goes(game, friend);
  await signIn(YOU);
  assert.ok((await titles(at)).includes('Girls Basketball · MS'), 'a friend Going');
  await db.exec('reset role');
  await db.query('delete from auth.users where id = $1', [friend]);
});

test('what you have seen never moves the Event of the day', async () => {
  await reset();
  const a = await add('Morning market', '2026-10-08', { start_time: '8 AM', source_name: 'A' });
  await add('Morning walk', '2026-10-08', { start_time: '9 AM', source_name: 'B' });
  await signIn(YOU);
  const before = (await rowsOf('flat_event_of_the_day', '2026-10-08 07:00')).map((r) => r.title);
  await viewed(a, YOU, '2026-10-08 06:00');
  await viewed(a, YOU, '2026-10-08 06:30');
  await signIn(YOU);
  assert.deepEqual((await rowsOf('flat_event_of_the_day', '2026-10-08 07:00')).map((r) => r.title), before);
});

test('an Exhibition game is live; an exhibition is not', async () => {
  const q = (game) => db.query(`select private.is_live_kind('Exhibition game', 'Exhibition', 1, false, '7 PM', '2026-10-08', null, $1) as live`, [game]);
  assert.equal((await q(true)).rows[0].live, true);
  assert.equal((await q(false)).rows[0].live, false);
});

test('the later list leaves out middle school sports', async () => {
  await reset();
  for (const n of [1, 2, 3]) {
    const id = await add(`Game ${n}`, '2026-11-01', { start_time: '4 PM', source_name: `School ${n}`, shows_from: '2026-10-20' });
    await db.query(`update public.club_events set interests = '{watch_sports,middle_school}', interests_tagged_at = now() where id = $1`, [id]);
  }
  await add('Concert', '2026-11-02', { start_time: '7 PM', source_name: 'Hall', shows_from: '2026-10-20' });
  await db.exec('set role anon');
  const { rows } = await db.query(`select card->>'title' as title from public.get_town_feed(($1::timestamp at time zone 'America/Chicago'), true, true)`, [NOW]);
  assert.deepEqual(rows.map((r) => r.title), ['Concert']);
});

test('seen counts the last 60 days', async () => {
  await reset();
  const old = await add('Yearly fair', twoDays, { start_time: '10 AM', source_name: 'A' });
  await add('Other', twoDays, { start_time: '11 AM', source_name: 'B' });
  await viewed(old, YOU, '2026-07-01 09:00');
  await signIn(YOU);
  assert.deepEqual(await titles(NOW), ['Yearly fair', 'Other']);
});

// Hockey (game-card 09): SIDEARM's real files. Bethel 1-2 UW-Superior, 2026-10-31, as SIDEARM's own scorer writes one, with
// Saint John's in Bethel's place since the job follows only ours; and Providence 5-6 UConn, 2026-11-05, scored by Genius.
const bethelFile = JSON.parse(readFileSync(join(here, 'sidearm-final-bethel-mhockey.json'), 'utf8'));
const providenceFile = JSON.parse(readFileSync(join(here, 'sidearm-final-providence-mhockey.json'), 'utf8'));
const hockeyFile = { ...bethelFile, Game: { ...bethelFile.Game, HomeTeam: { ...bethelFile.Game.HomeTeam, Name: "#15 Saint John's" } } };

async function hockeyGame() {
  await reset();
  await db.exec(`insert into public.teams (id, name, short_name, logo_url) values
    ('saint-johns', 'Saint John''s', 'Saint John''s', 'https://x/sju.png'), ('uw-superior', 'UW-Superior', 'UW-Superior', 'https://x/uws.png')`);
  const game = await add('SJU Hockey vs UW-Superior', '2026-10-31', { start_time: '7 PM', source_name: 'SJU Athletics' });
  await db.query(`update public.club_events set importance = 4, sport = 'Hockey', team_ids = array['saint-johns', 'uw-superior'] where id = $1`, [game]);
  const record = async (g) => (await db.query('select public.record_live_score($1, $2::jsonb) as r',
                                              [game, JSON.stringify(g)])).rows[0].r;
  const row = async () => (await db.query('select live_score, scoring_plays, final_score from public.club_events where id = $1', [game])).rows[0];
  // A Game push while it's on: the rink's clock counting down, the newest five plays, as SIDEARM's LastPlays.
  const push = (plays, i) => ({ Game: { ...hockeyFile.Game, IsComplete: false, Period: plays[i].Period,
                                        ClockSeconds: 1200 - Math.max(plays[i].ClockSeconds, 0),
                                        LastPlays: plays.slice(Math.max(0, i - 4), i + 1).reverse() } });
  return { game, record, row, push };
}

test("a hockey game is followed in each school's file, its periods P1 to P3 then OT, the clock as the rink's reads (game-card 09)", async () => {
  await reset();
  const file = async (source) => (await db.query(`select private.sidearm_file($1, 'Hockey') as f`, [source])).rows[0].f;
  assert.equal(await file('SJU Athletics'), 'csbsju/mhockey');
  assert.equal(await file('CSB Athletics'), 'csb/whockey');
  const at = async (period, clock) => {
    const l = await sidearmLiveAll({ Game: { ...hockeyFile.Game, Period: period, ClockSeconds: clock } }, '2026-10-31', 'john', 'csbsju/mhockey');
    return [l.period, l.clock, l.clock_s, l.period_n, l.regulation];
  };
  assert.deepEqual(await at(2, 511), ['P2', '8:31', 511, 2, undefined], 'no quarter bar: regulation is basketball’s');
  assert.deepEqual(await at(4, 151), ['OT', '2:31', 151, 4, undefined]);
  const away = { Game: { ...hockeyFile.Game, HomeTeam: bethelFile.Game.VisitingTeam, VisitingTeam: hockeyFile.Game.HomeTeam } };
  assert.deepEqual((await sidearmLiveAll(away, '2026-10-31', 'john', 'csbsju/mhockey')).score, [1, 2], 'ours first when away');
});

test("hockey keeps every save and power-play line however the plays come, and its goals read from a null Team (game-card 09)", async () => {
  const { record, row, push } = await hockeyGame();
  const plays = hockeyFile.Plays;
  for (let i = 0; i < plays.length; i++) await record(push(plays, i));
  const { live_score: live, scoring_plays: goals } = await row();
  assert.deepEqual(live.ice.saves.map((s) => s.length), [55, 22], 'every save, from the newest five each push');
  assert.deepEqual([live.ice.saves[0].length + 1, live.ice.saves[1].length + 2], [56, 24], "with the goals, SIDEARM's own shots on goal");
  const lines = live.ice.power;
  assert.equal(lines.filter((l) => l.start).length, 9, "SIDEARM's 0-6 and 1-3: 9 power plays");
  assert.equal(lines.filter((l) => !l.start).length, 9);
  assert.deepEqual(lines[0], { id: '14', side: 0, start: true, at: 188 }, 'Bethel, in our place, 3:08 into the 1st');
  assert.deepEqual(lines.at(-1), { id: '131', side: 1, start: false, at: 1789 }, 'the clock runs on across periods');
  assert.deepEqual(goals.map((g) => [g.id, g.side, g.period, g.clock, g.score]),
                   [['28', 0, 'P1', '12:53', [1, 0]], ['37', 1, 'P1', '11:58', [1, 1]], ['211', 1, 'P3', '9:27', [1, 2]]],
                   'each goal once, its side from its Player, the clock as the rink read it');
  assert.equal(goals[1].text.startsWith('Goal by SUP Gibbs,Jordan (POWER-PLAY)'), true);

  // The whole list as a plays push counts the same, keeps the score's time, and again changes nothing.
  const before = live.at;
  assert.equal(await record({ Plays: plays }), 'ignored', 'all seen already');
  await db.query(`update public.club_events set live_score = live_score - 'ice' where id = (select id from public.club_events limit 1)`);
  assert.equal(await record({ Plays: plays }), 'live');
  const again = (await row()).live_score;
  assert.deepEqual(again.ice.saves.map((s) => s.length), [55, 22]);
  assert.equal(again.at, before);

  // SIDEARM rewrites a play's words: the same place, a new hash. A save rewritten as wide stops counting.
  const save = plays.find((p) => p.Type === 'Shot' && / save /.test(p.Narrative) && p.Team === 'HomeTeam');
  await record({ Plays: [{ ...save, Id: `${save.Id.split('+')[0]}+5A603CF4`, Narrative: 'Shot by BET Hull,Ethan WIDE.' }] });
  assert.deepEqual((await row()).live_score.ice.saves.map((s) => s.length), [54, 22]);

  // Overtime's plays: no clock, "[NaN:NaN] " on the words, the Team sometimes only on the Player.
  await record({ Plays: [
    { Id: '500+AA', Type: 'Shot', Team: null, Player: { Team: 'VisitingTeam' }, Period: 4, ClockSeconds: -1, Narrative: '[NaN:NaN] Shot by SUP Gibbs,Jordan MISSED, save Altman,Beau.' },
    { Id: '501+AB', Type: 'Period', Team: 'HomeTeam', Period: 4, ClockSeconds: -1, Narrative: '[NaN:NaN] Start of power play for BET.' },
    { Id: '502+AC', Type: 'Goal', Team: null, Player: { Team: 'VisitingTeam' }, Period: 4, ClockSeconds: -1,
      Score: { HomeTeam: 1, VisitingTeam: 3 }, Narrative: '[NaN:NaN] Goal by SUP Reed,AJ (EVEN STRENGTH).' }] });
  const ot = await row();
  assert.deepEqual(ot.live_score.ice.saves.map((s) => s.length), [54, 23]);
  assert.deepEqual(ot.live_score.ice.power.at(-1), { id: '501', side: 0, start: true, at: null }, 'no second in overtime');
  const last = ot.scoring_plays.at(-1);
  assert.deepEqual([last.period, last.clock, last.text], ['OT', null, 'Goal by SUP Reed,AJ (EVEN STRENGTH).']);

  // The feed sends them inside the live score, for the page.
  await db.exec('set role anon');
  const [feed] = (await db.query(`select game from public.flat_town_feed(('2026-10-31 19:30'::timestamp at time zone 'America/Chicago'))
    where game is not null`)).rows;
  await db.exec('reset role');
  assert.deepEqual(feed.game.live.ice.saves.map((s) => s.length), [54, 23]);
  assert.equal(feed.game.live.period_n, 3);
});

test("a file scored by Genius says its power plays in other words, and a penalty shot that scored is a scoring play (game-card 09)", async () => {
  await reset();
  const ice = (await db.query('select private.sidearm_ice($1::jsonb, true, null) as i', [JSON.stringify(providenceFile.Plays)])).rows[0].i;
  assert.deepEqual(ice.saves.map((s) => s.length), [33, 19]);
  assert.equal(ice.power.filter((l) => l.start).length, 11, "SIDEARM's 0-5 and 2-6");
  assert.equal(ice.power.filter((l) => !l.start).length, 11);
  const goals = (await db.query('select private.sidearm_scoring($1::jsonb, true, $2) as g', [JSON.stringify(providenceFile.Plays), 'csbsju/mhockey'])).rows[0].g;
  assert.equal(goals.length, 11, '5 and 6');
  assert.equal(goals.filter((g) => /^GOAL by /.test(g.text)).length, 10);
  assert.deepEqual(goals[0].side, 1, 'the 11th, a penalty shot, is a Shot play: its Team null, its Player a UConn one');
  assert.equal(goals[0].text.startsWith('CON Muldowney, Joey PENALTY SHOT GOAL'), true);
  assert.equal((await db.query(`select private.sidearm_ice('[]'::jsonb, null, '{"saves":[["1"],[]],"power":[]}'::jsonb) as i`)).rows[0].i.saves[0][0], '1',
               "whose side unknown: what's kept");
});

test("a hockey final brings SIDEARM's own shots on goal; a failed read leaves the count from the plays (game-card 09)", async () => {
  const shots = async (file, day = '2026-10-31', host = 'john') => (await db.query(
    'select private.sidearm_shots($1::jsonb, $2::date, $3) as s', [JSON.stringify(file), day, host])).rows[0].s;
  assert.deepEqual(await shots(hockeyFile), { shots: [56, 24] });
  assert.deepEqual(await shots(hockeyFile, '2026-10-31', 'superior'), { shots: [24, 56] }, 'ours first');
  assert.equal(await shots(hockeyFile, '2026-11-06'), null, 'the file has moved on: not this game');
  assert.equal(await shots({ ...hockeyFile, Game: { ...hockeyFile.Game, IsComplete: false } }), null, 'still on');
  assert.equal(await shots({ Game: hockeyFile.Game }), null, 'no totals');

  const { record, row, push } = await hockeyGame();
  await record(push(hockeyFile.Plays, 40));
  await db.exec('delete from fake.answer');
  await db.query('insert into fake.answer values (200, $1)', [JSON.stringify(hockeyFile)]);
  assert.equal(await record({ Game: hockeyFile.Game }), 'live', 'SIDEARM says complete once: not yet');
  assert.equal(await record({ Game: hockeyFile.Game }), 'final');
  const done = await row();
  assert.deepEqual(done.final_score, [1, 2]);
  assert.deepEqual(done.live_score.shots, [56, 24]);

  const failed = await hockeyGame();
  await db.exec('delete from fake.answer');
  await db.exec(`insert into fake.answer values (500, 'no')`);
  await failed.record(failed.push(hockeyFile.Plays, 6));
  await failed.record({ Game: hockeyFile.Game });
  assert.equal(await failed.record({ Game: hockeyFile.Game }), 'final');
  const kept = await failed.row();
  assert.equal(kept.live_score.shots, undefined);
  assert.equal(kept.live_score.ice.saves[0].length > 0, true, 'the plays keep counting for it');
});

// Friday's two real games, listened to from the first push (2026-11-06): SIDEARM's whole files at the final.
const fridayFiles = [
  { name: 'Saint John\'s 1-6 UW-Superior', source: 'SJU Athletics', ours: 'saint-johns', them: 'uw-superior', host: 'john', sport: 'csbsju/mhockey',
    file: JSON.parse(readFileSync(join(here, 'sidearm-final-csbsju-mhockey.json'), 'utf8')), shots: [36, 31], score: [1, 6], powerPlays: 9, goals: 7 },
  { name: 'Saint Benedict 4-1 Lake Forest', source: 'CSB Athletics', ours: 'saint-benedict', them: 'lake-forest', host: 'benedict', sport: 'csb/whockey',
    file: JSON.parse(readFileSync(join(here, 'sidearm-final-csb-whockey.json'), 'utf8')), shots: [42, 18], score: [4, 1], powerPlays: 4, goals: 5 },
];

for (const f of fridayFiles) {
  test(`${f.name}, every play in turn: its shots, power plays, goals and final (game-card 09)`, async () => {
    await reset();
    await db.exec(`insert into public.teams (id, name, short_name, logo_url) values
      ('${f.ours}', 'Ours', 'Ours', 'https://x/a.png'), ('${f.them}', 'Them', 'Them', 'https://x/b.png')`);
    const game = await add(f.name, '2026-11-06', { start_time: '7 PM', source_name: f.source });
    await db.query(`update public.club_events set sport = 'Hockey', team_ids = array['${f.ours}', '${f.them}'] where id = $1`, [game]);
    const record = async (g) => (await db.query('select public.record_live_score($1, $2::jsonb) as r', [game, JSON.stringify(g)])).rows[0].r;
    const row = async () => (await db.query('select live_score, scoring_plays, final_score from public.club_events where id = $1', [game])).rows[0];
    const plays = f.file.Plays;
    for (let i = 0; i < plays.length; i++) {
      await record({ Game: { ...f.file.Game, IsComplete: false, Period: plays[i].Period, ClockSeconds: 1200 - plays[i].ClockSeconds,
                             LastPlays: plays.slice(Math.max(0, i - 4), i + 1).reverse() } });
    }
    const { live_score: live, scoring_plays: goals } = await row();
    const score = live.score;
    assert.deepEqual([live.ice.saves[0].length + score[0], live.ice.saves[1].length + score[1]], f.shots, "saves and goals are SIDEARM's own shots on goal");
    assert.equal(live.ice.power.filter((l) => l.start).length, f.powerPlays, "SIDEARM's own count of power plays");
    assert.equal(live.ice.power.filter((l) => !l.start).length, f.powerPlays);
    assert.equal(goals.length, f.goals);
    await db.exec('delete from fake.answer');
    await db.query('insert into fake.answer values (200, $1)', [JSON.stringify(f.file)]);
    await record({ Game: f.file.Game });
    assert.equal(await record({ Game: f.file.Game }), 'final');
    const done = await row();
    assert.deepEqual(done.final_score, f.score);
    assert.deepEqual(done.live_score.shots, f.shots);
  });
}

test("a hockey file open before the puck is not on yet, and a period just over reads 0:00 until the next begins (game-card 09)", async () => {
  await reset();
  const { file, host, sport } = fridayFiles[1];
  const start = { Narrative: 'Game START.', Period: 1, ClockSeconds: 0 };
  const end = (period) => ({ Narrative: 'Period END.', Period: period, ClockSeconds: 1200 });
  const live = (period, clock, last) => sidearmLiveAll({ Game: { ...file.Game, IsComplete: false, Period: period, ClockSeconds: clock, LastPlays: last } }, '2026-11-06', host, sport);
  assert.equal(await live(1, 0, [start]), null, "SJU's, half an hour early");
  assert.equal(await live(1, 1200, [start]), null, "Hamline's, the same with its clock set");
  assert.equal((await live(1, 1200, [{ Narrative: 'Faceoff', Period: 1 }, { Narrative: 'Period START.', Period: 1 }, start])).clock, '20:00', 'the puck is down');
  assert.equal((await live(2, 1200, [end(2)])).clock_s, 0, "CSB's after the 2nd");
  assert.equal((await live(1, 0, [end(1)])).clock_s, 0, "SJU's after the 1st");
  assert.equal((await live(3, 1200, [end(2)])).clock_s, 1200, 'the next period set up, its clock full');
  // The live-scores backup sends the whole file's plays oldest first (iOS main b9a02a91), "Game START." always first.
  const faceoff = { Narrative: 'Faceoff', Period: 1 }, begins = (period) => ({ Narrative: 'Period START.', Period: period });
  assert.equal((await live(1, 1100, [start, begins(1), faceoff])).clock, '18:20', 'the puck is down, read oldest first');
  assert.equal((await live(2, 1200, [start, begins(1), end(1), begins(2), end(2)])).clock_s, 0, 'after the 2nd, read oldest first');
  assert.equal((await live(2, 1200, [start, begins(1), end(1)])).clock_s, 1200, 'the 2nd set up, read oldest first');
});

test('the live-scores backup, a whole file with its plays oldest first, reads a hockey game as the pushes do (game-card 09)', async () => {
  await reset();
  const f = fridayFiles[1];
  await db.exec(`insert into public.teams (id, name, short_name, logo_url) values
    ('${f.ours}', 'Ours', 'Ours', 'https://x/a.png'), ('${f.them}', 'Them', 'Them', 'https://x/b.png')`);
  const plays = f.file.Plays, k = plays.findIndex((p) => p.Period === 2) + 40;
  const at = (i, last) => ({ Game: { ...f.file.Game, IsComplete: false, Period: plays[i].Period, ClockSeconds: 1200 - plays[i].ClockSeconds, LastPlays: last } });
  const game = async (title) => {
    const id = await add(title, '2026-11-06', { start_time: '7 PM', source_name: f.source });
    await db.query(`update public.club_events set sport = 'Hockey', team_ids = array['${f.ours}', '${f.them}'] where id = $1`, [id]);
    return id;
  };
  const record = async (id, g) => (await db.query('select public.record_live_score($1, $2::jsonb) as r', [id, JSON.stringify(g)])).rows[0].r;
  const live = async (id) => (await db.query('select live_score from public.club_events where id = $1', [id])).rows[0].live_score;
  const pushed = await game('Pushed'), backup = await game('Backup');
  for (let i = 0; i <= k; i++) await record(pushed, at(i, plays.slice(Math.max(0, i - 4), i + 1).reverse()));
  assert.equal(await record(backup, at(k, plays.slice(0, k + 1))), 'live', 'on, though its first play is "Game START."');
  const [p, b] = [await live(pushed), await live(backup)];
  assert.equal(b.period, 'P2');
  assert.deepEqual(b.score, p.score);
  assert.deepEqual(b.ice, p.ice, 'the same saves and power plays');
});

// Following on the Block Party tab (BP app daily-tab 23): a post's row says who you follow, and the places you
// follow have their own News read, since the feed rations News.
test("a post from you or someone you follow says follow with their name; a stranger's says nothing", async () => {
  await reset();
  await neighbour(ANNA, 'Anna Lee');
  await neighbour(BEN, 'Ben Ortiz');
  await neighbour(ME, 'Me Myself');
  await post(ANNA, 'From Anna');
  await post(BEN, 'From Ben', { at: '2026-10-08 08:00' });
  await post(ME, 'From me', { at: '2026-10-08 07:00' });
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id) values ($1, 'profile', $2)`, [ME, ANNA]);
  await signIn(ME);
  const { rows } = await db.query(
    `select title, reason, reason_name from public.flat_town_feed(('2026-10-08 12:00'::timestamp at time zone 'America/Chicago'), true)
     where kind = 'post' order by title`);
  assert.deepEqual(rows.map((r) => [r.title, r.reason, r.reason_name]),
                   [['From Anna', 'follow', 'Anna Lee'], ['From Ben', null, null], ['From me', 'follow', 'Me Myself']]);
});

const followingNews = async (at) => (await db.query(
  `select title, kind, reason, reason_name, source_name, source_url, leaves_at
   from public.get_following_news(($1::timestamp at time zone 'America/Chicago'))`, [at])).rows;

test("News from the places you follow: every live story of theirs, newest first, seen or not; muted, hidden, gone and signed out stay out", async () => {
  await reset();
  await followPlace(ME);
  const peony = { source_name: PEONY, place_entry_id: 'white-peony' };
  await news('Fall arrivals', '2026-10-08 09:00', peony);
  await news('Layer up', '2026-10-07 18:00', peony);
  await news('Flight Friday', '2026-10-08 10:00');                       // The Wandering Cow, not followed
  await news('Old news', '2026-09-20 10:00', peony);                     // left after 7 days
  await news('Hidden', '2026-10-08 11:00', peony);
  await db.query(`insert into public.news_views (user_id, item_id) select $1, id from public.board_items where title = 'Fall arrivals'`, [ME]);
  await db.query(`insert into public.news_hides (user_id, item_id) select $1, id from public.board_items where title = 'Hidden'`, [ME]);
  await signIn(ME);
  const rows = await followingNews('2026-10-08 12:00');
  assert.deepEqual(rows.map((r) => [r.title, r.kind, r.reason, r.reason_name]),
                   [['Fall arrivals', 'news', 'follow', PEONY], ['Layer up', 'news', 'follow', PEONY]],
                   'the seen story stays: this is not the feed');
  assert.equal(rows[0].source_url, 'https://www.instagram.com/p/x/');
  // In the Town feed the seen one is gone, and the stranger's place is there: the two reads differ on purpose.
  assert.deepEqual((await withNews('2026-10-08 12:00')).filter((r) => r.kind === 'news').map((r) => r.title),
                   ['Flight Friday', 'Layer up']);
  await db.exec('reset role');
  await db.query(`insert into public.feed_mutes (user_id, host, name) values ($1, $2, $2)`, [ME, PEONY]);
  await signIn(ME);
  assert.deepEqual(await followingNews('2026-10-08 12:00'), [], 'a muted place');
  await db.exec('reset role; reset request.jwt.claim.sub; set role anon');
  assert.deepEqual(await followingNews('2026-10-08 12:00'), [], 'signed out, nobody follows anything');
});

test("a News shows its post's own live photo and its shape, in the feed and Following; taken down, the white card again (town-feed 53)", async () => {
  await reset();
  await db.exec('delete from public.place_photos');
  await followPlace(ME);
  const peony = { source_name: PEONY, place_entry_id: 'white-peony' };
  await news('Fall arrivals', '2026-10-08 09:00', peony);
  await news('Layer up', '2026-10-08 08:00', peony);
  const id = (await db.query("select id from public.board_items where title = 'Fall arrivals'")).rows[0].id;
  const photo = (status, url = 'https://x/news/arrivals.webp', newsId = id, kind = 'news') => db.query(
    `insert into public.place_photos (entry_id, url, source_url, kind, status, news_id, credit, width, height)
     values ('white-peony', $1, 'https://www.instagram.com/p/x/', $4, $2, $3, $5, 720, 960)`, [url, status, newsId, kind, PEONY]);
  await photo('live');
  await assert.rejects(photo('live', 'https://x/news/second.webp'), /place_photos_one_per_news/, 'one live photo per News');
  await assert.rejects(photo('live', 'https://x/news/loose.webp', null), /place_photos_news_kind/, "a News's photo names its News");
  await assert.rejects(photo('live', 'https://x/news/scene.webp', id, 'scene'), /place_photos_news_kind/, 'a scene names none');
  const read = async () => {
    await signIn(ME);
    const feed = (await db.query(
      `select title, image_url, poster from public.flat_town_feed(('2026-10-08 12:00'::timestamp at time zone 'America/Chicago'), true)
       where kind = 'news' order by title`)).rows.map((r) => [r.title, r.image_url, r.poster]);
    const following = (await db.query(
      `select title, image_url, poster from public.get_following_news(('2026-10-08 12:00'::timestamp at time zone 'America/Chicago'))
       order by title`)).rows.map((r) => [r.title, r.image_url, r.poster]);
    await db.exec('reset role; reset request.jwt.claim.sub');
    return { feed, following };
  };
  const shown = [['Fall arrivals', 'https://x/news/arrivals.webp', { aspect: 0.75 }], ['Layer up', null, null]];
  assert.deepEqual(await read(), { feed: shown, following: shown }, 'its photo and shape; a News with none sends neither');
  assert.equal((await db.query("select public.place_picture('white-peony') as p")).rows[0].p, null,
               "a News's photo is never its place's picture");
  await db.query("update public.place_photos set status = 'retired' where news_id = $1", [id]);
  const white = [['Fall arrivals', null, null], ['Layer up', null, null]];
  assert.deepEqual(await read(), { feed: white, following: white }, 'taken down on request');
  await db.query('delete from public.board_items where id = $1', [id]);
  assert.equal((await db.query('select count(*)::int as n from public.place_photos where news_id is not null')).rows[0].n, 0,
               'a News deleted takes its photo with it');
  await db.exec('delete from public.place_photos');
});

test("a News with several pictures is one card: its first, flagged when it's the post's graphic, every one for its page (town-feed 77)", async () => {
  await reset();
  await db.exec('delete from public.place_photos');
  await followPlace(ME);
  const peony = { source_name: PEONY, place_entry_id: 'white-peony' };
  await news('Black Friday at Peony', '2026-10-08 09:00', peony);
  const id = (await db.query("select id from public.board_items where title = 'Black Friday at Peony'")).rows[0].id;
  const photo = (url, position, whole = false) => db.query(
    `insert into public.place_photos (entry_id, url, source_url, kind, status, news_id, credit, width, height, position, whole)
     values ('white-peony', $1, 'https://www.facebook.com/p/x/', 'news', 'live', $2, $3, 1080, 1350, $4, $5)`,
    [url, id, PEONY, position, whole]);
  await photo('https://x/news/slide-1.webp', 0, true);
  await photo('https://x/news/slide-3.webp', 2);
  await photo('https://x/news/slide-2.webp', 1);
  await assert.rejects(photo('https://x/news/again.webp', 1), /place_photos_one_per_news/, 'one live picture per position');
  const read = async () => {
    await signIn(ME);
    const feed = (await db.query(
      `select title, image_url, poster from public.flat_town_feed(('2026-10-08 12:00'::timestamp at time zone 'America/Chicago'), true)
       where kind = 'news'`)).rows.map((r) => [r.title, r.image_url, r.poster]);
    const following = (await db.query(
      `select title, image_url, poster from public.get_following_news(('2026-10-08 12:00'::timestamp at time zone 'America/Chicago'))`
    )).rows.map((r) => [r.title, r.image_url, r.poster]);
    await db.exec('reset role; reset request.jwt.claim.sub');
    return { feed, following };
  };
  const slides = ['https://x/news/slide-1.webp', 'https://x/news/slide-2.webp', 'https://x/news/slide-3.webp'];
  const card = [['Black Friday at Peony', slides[0], { aspect: 0.8, flyer: true, photos: slides }]];
  assert.deepEqual(await read(), { feed: card, following: card }, 'one row, the first picture, flagged, all three in order');
  await db.query("update public.place_photos set status = 'retired' where url = $1", [slides[0]]);
  const next = [['Black Friday at Peony', slides[1], { aspect: 0.8, photos: slides.slice(1) }]];
  assert.deepEqual(await read(), { feed: next, following: next }, 'the graphic taken down: the next picture leads, a photo');
  await db.query("update public.place_photos set status = 'retired' where url = $1", [slides[2]]);
  const one = [['Black Friday at Peony', slides[1], { aspect: 0.8 }]];
  assert.deepEqual(await read(), { feed: one, following: one }, 'one left: no swipe');
  await db.exec('delete from public.place_photos');
});

test('News from the places you follow: 10 at most, the newest', async () => {
  await reset();
  await followPlace(ME);
  for (let i = 0; i < 12; i++) {
    await news(`Story ${i}`, `2026-10-08 ${String(i).padStart(2, '0')}:00`, { source_name: PEONY, place_entry_id: 'white-peony' });
  }
  await signIn(ME);
  const rows = await followingNews('2026-10-08 12:00');
  assert.equal(rows.length, 10);
  assert.deepEqual([rows[0].title, rows[9].title], ['Story 11', 'Story 2']);
});

// Town-feed 52: an Event for women or men moves up for them, by its mark or its Going crowd; nothing else moves.
async function answered(id, gender) {
  await signIn(id);
  await db.exec('reset role');
  await db.query('update public.town_profiles set gender = $2 where user_id = $1', [id, gender]);
  await db.exec(`set role authenticated; set request.jwt.claim.sub = '${id}'`);
}
async function going(event, ...who) {
  await db.exec('reset role');
  for (const [n, gender] of who.entries()) {
    const id = `00000000-0000-0000-0000-0000000052${String(n).padStart(2, '0')}`;
    await db.query(`insert into auth.users (id) values ($1) on conflict do nothing`, [id]);
    await db.query(`insert into public.town_profiles (user_id, gender) values ($1, $2)
                    on conflict (user_id) do update set gender = excluded.gender`, [id, gender]);
    await db.query(`insert into public.event_rsvps (event_id, user_id) values ($1, $2) on conflict do nothing`, [event, id]);
  }
}

test("an Event marked for your gender moves up; the other gender's feed and no answer's are as before (town-feed 52)", async () => {
  await reset();
  await add('Book club', '2026-10-12', { start_time: '3 PM', source_name: 'Library' });
  const marked = await add('Women in Religion', '2026-10-14', { start_time: '3 PM', source_name: 'CSB SJU Campus Events' });
  await db.query(`update public.club_events set for_gender = 'female' where id = $1`, [marked]);
  const before = ['Book club', 'Women in Religion'];
  await signIn(ME);
  assert.deepEqual(await titles('2026-10-08 12:00'), before, 'no answer: as before');
  await answered(ME, 'male');
  assert.deepEqual(await titles('2026-10-08 12:00'), before, 'the other gender: as before, never lower');
  await answered(ME, 'female');
  const rows = await feed('2026-10-08 12:00');
  assert.deepEqual(rows.map((r) => r.title), ['Women in Religion', 'Book club']);
  assert.notEqual(rows[0].reason, 'interest', 'the card says no reason for it');
  await db.exec('reset role');
  await assert.rejects(db.query(`update public.club_events set for_gender = 'women'`), /club_events_for_gender/);
});

test('a Going crowd that leans to your gender lifts it, once 10 who answered are Going; a crowd like the town lifts nothing', async () => {
  await reset();
  await add('Book club', '2026-10-12', { start_time: '3 PM', source_name: 'Library' });
  const yoga = await add('Sunrise yoga', '2026-10-14', { start_time: '3 PM', source_name: 'Studio' });
  await going(yoga, ...Array(9).fill('female'));
  await answered(ME, 'female');
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Book club', 'Sunrise yoga'], 'nine who answered are too few (feed-learns 14)');
  await going(yoga, ...Array(10).fill('female'));   // the same nine, and a tenth
  await answered(ME, 'female');
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Sunrise yoga', 'Book club']);
  // For a woman: 11 of 11 answered are women, b = 12/13, s = (10 + 2b) / 12, lean = (s − b) / (1 − b) = 0.83, 2.5 points.
  // For a man (you, and one more): b = 3/7 and none of the crowd, so s < b: nothing.
  await db.exec('reset role');
  await db.query(`insert into auth.users (id) values ('00000000-0000-0000-0000-000000005299') on conflict do nothing`);
  await db.query(`insert into public.town_profiles (user_id, gender) values ('00000000-0000-0000-0000-000000005299', 'male')`);
  await answered(ME, 'male');
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Book club', 'Sunrise yoga'], 'for men: nothing');
});

test("nobody reads anyone's gender: the lean is the caller's own, and none without an answer", async () => {
  await reset();
  const yoga = await add('Sunrise yoga', '2026-10-14', { start_time: '3 PM', source_name: 'Studio' });
  await going(yoga, 'female', 'female', 'female');
  await signIn(ME);
  assert.deepEqual((await db.query('select * from private.gender_lean($1)', [[yoga]])).rows, []);
  assert.deepEqual((await db.query('select gender from public.town_profiles where gender is not null')).rows, [],
    "another neighbour's answer stays theirs");
});

// feed-learns 14: only neighbours count. An anonymous, test, banned or admin account's Going teaches the Feed nothing:
// not the gender crowd, the top five's Going, the morning's importance signals or the Town's rates. A card's Going count
// leaves out all but admin (Jesse is a neighbour), and the caller always sees their own Going in it.
test("made-up accounts' Going moves no card; Jesse's shows on the card but teaches nothing (feed-learns 14)", async () => {
  await reset();
  await add('Book club', '2026-10-12', { start_time: '3 PM', source_name: 'Library' });
  const yoga = await add('Sunrise yoga', '2026-10-14', { start_time: '3 PM', source_name: 'Studio' });
  // Twelve women Going of each kind that isn't a neighbour, each with a past open of a yoga card too.
  const [{ id: past }] = (await db.query(`insert into public.club_events (title, event_date, source_name, status, interests,
                                           interests_tagged_at) values ('Yoga in the park', '2026-10-01', 'Studio', 'approved',
                                           '{fitness}', now()) returning id`)).rows;
  const kinds = { anonymous: `is_anonymous = true`, test: `raw_app_meta_data = '{"test": true}'`,
                  banned: `banned_until = now() + interval '1 year'`, admin: `raw_app_meta_data = '{"admin": true}'` };
  const made = {};
  for (const [k, [kind, set]] of Object.entries(Object.entries(kinds))) {
    made[kind] = Array.from({ length: 12 }, (_, i) => `00000000-0000-0000-00${k}0-0000000014${String(i).padStart(2, '0')}`);
    await db.exec('reset role');
    for (const id of made[kind]) {
      await db.query(`insert into auth.users (id) values ($1)`, [id]);
      await db.query(`update auth.users set ${set} where id = $1`, [id]);
      await db.query(`insert into public.town_profiles (user_id, gender) values ($1, 'female')`, [id]);
      await db.query(`insert into public.event_rsvps (event_id, user_id) values ($1, $2)`, [yoga, id]);
      await db.query(`insert into public.feed_actions (user_id, item_id, action, at) values ($1, $2, 'open', now())`, [id, past]);
    }
  }
  await answered(ME, 'female');
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Book club', 'Sunrise yoga'], '48 who are not neighbours lift nothing');
  const lean = async () => (await db.query('select lean from private.gender_lean($1)', [[yoga]])).rows[0].lean;
  const townGoing = async () => (await db.query('select n from private.town_going($1)', [[yoga]])).rows[0]?.n ?? 0;
  const goingOnCard = async () => (await feed('2026-10-08 12:00')).find((r) => r.title === 'Sunrise yoga').going_count;
  const signals = async () => {
    await db.exec(`reset role; set role watch; set request.jwt.claims = '{"role": "watch"}'`);
    const { rows: [r] } = await db.query('select going, seen, tapped from public.importance_signals($1::uuid[])', [[past]]);
    const { rows: [y] } = await db.query('select going from public.importance_signals($1::uuid[])', [[yoga]]);
    await db.exec(`reset role; reset request.jwt.claims; refresh materialized view private.town_key_rates`);
    const { rows: [t] } = await db.query(`select cards from private.town_key_rates where kind = '' and key = ''`);
    await answered(ME, 'female');
    return { going: y.going, seen: r.seen, townCards: t.cards };
  };
  assert.deepEqual([await lean(), await townGoing(), await signals()], [0, 0, { going: 0, seen: 0, townCards: 0 }]);
  assert.equal(await goingOnCard(), 12, "the card counts Jesse's twelve, and no one else's");
  // An anonymous account Going sees its own Going on the card.
  await signIn(made.anonymous[0]);
  assert.equal(await goingOnCard(), 13, 'and its own');
  // Ten real neighbours: the same Going now lifts it for a woman, and counts everywhere.
  await db.exec('reset role');
  for (let i = 0; i < 10; i++) {
    const id = `00000000-0000-0000-0000-0000000014${String(80 + i)}`;
    await db.query(`insert into auth.users (id, email) values ($1, $2)`, [id, `n${i}@example.com`]);
    await db.query(`insert into public.town_profiles (user_id, gender) values ($1, 'female')`, [id]);
    await db.query(`insert into public.event_rsvps (event_id, user_id) values ($1, $2)`, [yoga, id]);
    await db.query(`insert into public.feed_actions (user_id, item_id, action, at) values ($1, $2, 'open', now())`, [id, past]);
  }
  await answered(ME, 'female');
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Sunrise yoga', 'Book club']);
  // The Town's rates: each neighbour's two cards, the open and the Going.
  assert.deepEqual([await townGoing(), await signals()], [10, { going: 10, seen: 10, townCards: 20 }]);
  assert.equal(await goingOnCard(), 22, "ten neighbours and Jesse's twelve");
  // A ban ends: that account is a neighbour again.
  await db.exec('reset role');
  await db.query(`update auth.users set banned_until = now() - interval '1 day' where id = any($1)`, [made.banned]);
  await answered(ME, 'female');
  assert.equal(await townGoing(), 22);
});

test("under 18 never sees an Event whose age mark starts at 18 or older (town-feed 52)", async () => {
  await reset();
  const marks = { 'Pub crawl': '21+', 'Wine walk': '19+', 'Young adults night': 'Ages 18–30', 'Teen dance': 'Ages 13–17',
                  'Story time': 'Ages 12 and under', 'Kids art': '6+' };
  for (const [title, ages] of Object.entries(marks)) {
    const id = await add(title, '2026-10-09', { start_time: '7 PM', source_name: title });
    await db.exec('reset role');
    await db.query(`update public.club_events set ages = $2 where id = $1`, [id, ages]);
  }
  await born(ME, '2010-03-01');   // 16
  assert.deepEqual((await titles('2026-10-08 18:00')).sort(), ['Kids art', 'Story time', 'Teen dance']);
  await born(ME, '1990-03-01');
  assert.deepEqual((await titles('2026-10-08 18:00')).sort(), Object.keys(marks).sort());
});

// Nobody can sign up any more (signups_closed_by; BP app watch-every-place 49): out of the feed and its later list, for
// everyone but whoever is Going or Hearted it; back once it opens.
test('an Event whose sign-ups closed leaves the feed and its later list, except for those Going or who Hearted it', async () => {
  await reset();
  await people(db, ME);
  const full = await add('Advent Sacred Pause', '2026-12-02', { shows_from: '2026-11-18' });
  const later = await add('Centering Prayer Retreat', '2026-12-20', { shows_from: '2026-12-06' });
  await add('Open House', '2026-12-03', { shows_from: '2026-11-18' });
  const titles = async (over) => (await db.query(
    `select title from public.flat_town_feed('2026-11-23 12:00-06', false, $1)`, [over])).rows.map((r) => r.title).sort();
  const mark = (by) => db.query('update public.club_events set signups_closed_by = $2 where id = any($1)', [[full, later], by]);
  assert.deepEqual([await titles(false), await titles(true)], [['Advent Sacred Pause', 'Open House'], ['Centering Prayer Retreat']]);
  await mark('page');
  assert.deepEqual([await titles(false), await titles(true)], [['Open House'], []]);
  await db.query('insert into public.event_rsvps (event_id, user_id) values ($1, $2)', [full, ME]);
  await db.query('insert into public.event_likes (event_id, user_id) values ($1, $2)', [later, ME]);
  await signIn(ME);
  assert.deepEqual([await titles(false), await titles(true)], [['Advent Sacred Pause', 'Open House'], ['Centering Prayer Retreat']]);
  await db.exec('reset role; reset request.jwt.claim.sub; reset request.jwt.claims');
  assert.deepEqual(await titles(false), ['Open House'], 'nobody else');
  await mark(null);
  assert.deepEqual(await titles(false), ['Advent Sacred Pause', 'Open House'], 'it opened again');
  await assert.rejects(mark('someone'), /signups_closed_by_check/);
});

// News on the Events' scale, and must-know alerts (BP app feed-learns 05; Jesse, 2026-11-29).
async function rateNews(title, importance, mustKnow = false) {
  await db.exec('reset role');
  await db.query('update public.board_items set importance = $2, must_know = $3 where title = $1', [title, importance, mustKnow]);
}
const eightShows = async () => {
  for (const n of [1, 2, 3, 4, 5, 6, 7, 8]) await add(`Show ${n}`, '2026-10-10', { start_time: `${n} PM`, source_name: `Host ${n}` });
};

test('News lands by its score: an important story sits above a normal Event, a small one under it (feed-learns 05)', async () => {
  await reset();
  await eightShows();
  await news('Small deal', '2026-10-08 17:00', { source_name: 'Shop' });
  await news('Big news', '2026-10-08 17:00', { source_name: 'Paper', category: 'announcement' });
  await rateNews('Small deal', 2);
  await rateNews('Big news', 5);
  await db.exec('set role anon');
  const titles_ = await newsTitles('2026-10-08 18:00');
  const at = (t) => titles_.indexOf(t);
  assert.ok(at('Big news') < at('Show 1'), `${titles_}`);
  assert.ok(at('Small deal') > at('Show 3'), `${titles_}`);
});

test('at most one card in 5 is News, however many score high (feed-learns 05)', async () => {
  await reset();
  await eightShows();
  for (const n of [1, 2, 3, 4]) await news(`Story ${n}`, `2026-10-08 17:0${n}`, { source_name: `Paper ${n}` });
  await db.exec('set role anon');
  const kinds = (await withNews('2026-10-08 18:00')).map((r) => r.title.startsWith('Story'));
  const spots = kinds.flatMap((k, i) => (k ? [i] : []));
  assert.deepEqual(spots, [0, 5, 10], `${kinds}: the fourth waits for a later open`);
});

test('level 1 News reaches only those who follow its place (feed-learns 05)', async () => {
  await reset();
  await db.exec(`delete from public.places;
    insert into public.places (lat, lon, family, name, entry_id) values (45.5, -94.3, 'business', 'St. Joseph Church', 'sj-church');`);
  await add('Show', '2026-10-10');
  await news('Choir practice moves', '2026-10-08 17:00', { source_name: 'St. Joseph Church', place_entry_id: 'sj-church' });
  await rateNews('Choir practice moves', 1);
  await signIn(ME);
  assert.deepEqual(await newsTitles('2026-10-08 18:00'), ['Show']);
  await db.exec('reset role');
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id)
                  select $1, 'place', id from public.places where entry_id = 'sj-church'`, [ME]);
  await signIn(ME);
  assert.ok((await newsTitles('2026-10-08 18:00')).includes('Choir practice moves'), 'a follower sees it');
  await db.exec('reset role; delete from public.town_follows; delete from public.places;');
});

test("an outlet's game story reaches its teams' followers at any level, everyone at 4 or after a Big game (area-news 05)", async () => {
  await reset();
  await schools();
  await add('Show', '2026-10-10');
  await news('Sartell tops Cathedral in OT', '2026-10-08 07:00', { source_name: 'WJON', category: 'school' });
  await db.exec(`reset role; update public.board_items set team_ids = '{sartell,cathedral}' where title = 'Sartell tops Cathedral in OT'`);
  await rateNews('Sartell tops Cathedral in OT', 3);
  const OTHER = '00000000-0000-0000-0000-00000000000b';
  await follow(ME, 'team', 'sartell');
  await people(db, OTHER);
  const sees = async (who) => {
    await signIn(who);
    return (await newsTitles('2026-10-08 18:00')).includes('Sartell tops Cathedral in OT');
  };
  assert.equal(await sees(ME), true, 'a follower of a school sees its level 3 game story');
  assert.equal(await sees(OTHER), false, 'a neighbour who follows neither team does not');
  await follow(OTHER, 'activity', 'cathedral', 'Volleyball (girls)');
  assert.equal(await sees(OTHER), true, "an activity's follower sees its school's game story");
  await db.exec('reset role; delete from public.town_follows');
  assert.equal(await sees(OTHER), false);
  await rateNews('Sartell tops Cathedral in OT', 4);
  assert.equal(await sees(OTHER), true, 'level 4: everyone');
  await rateNews('Sartell tops Cathedral in OT', 3);
  await game('Cathedral Volleyball vs Sartell', '2026-10-06', 'Volleyball', ['cathedral', 'sartell']);
  assert.equal(await sees(OTHER), true, 'its Big game two days before: everyone');
  await db.exec(`reset role; update public.club_events set importance = 3 where title = 'Cathedral Volleyball vs Sartell'`);
  assert.equal(await sees(OTHER), false, 'a game that was not Big: followers only');
  await db.exec('reset role; delete from public.town_follows;');
});

test('a must-know places by its score inside the 1-in-5 cap, and stays for your first two looks (news 02)', async () => {
  await reset();
  await eightShows();
  await news('Snow emergency', '2026-10-08 06:00', { source_name: CITY, category: 'announcement' });
  await news('Boil-water notice', '2026-10-08 09:00', { source_name: 'Stearns County', category: 'announcement' });
  await rateNews('Snow emergency', 4, true);
  await rateNews('Boil-water notice', 4, true);
  await db.exec('set role anon');
  const t = await newsTitles('2026-10-08 18:00');
  const at = [t.indexOf('Boil-water notice'), t.indexOf('Snow emergency')].sort((a, b) => a - b);
  assert.ok(at[0] >= 0 && at[1] - at[0] >= 5, `never two together, nor first outside the cap: ${t}`);
  await signIn(ME);
  const { rows: [{ id }] } = await db.query(`select id from public.board_items where title = 'Snow emergency'`);
  await db.query(`select public.see_news($1::uuid[])`, [[id]]);
  assert.ok((await newsTitles('2026-10-08 18:00')).includes('Snow emergency'), 'seen once, a fast scroll gets it again');
  await db.exec('reset role');
  await db.query(`update public.news_views set at = at - interval '20 minutes', last_at = coalesce(last_at, at) - interval '20 minutes'`);
  await signIn(ME);
  await db.query(`select public.see_news($1::uuid[])`, [[id]]);
  assert.ok(!(await newsTitles('2026-10-08 18:00')).includes('Snow emergency'), 'seen twice, it is out of the feed');
  await db.exec('reset role; delete from public.news_views;');
});

test('Big News takes the first News spot and stays for your first three looks: big, big, small (news 02)', async () => {
  await reset();
  await eightShows();
  await news('Fresh deal', '2026-10-08 17:30', { source_name: 'Shop' });
  await news('Annual Food Drive', '2026-10-07 09:00', { source_name: 'Minnesota Street Market' });
  await rateNews('Fresh deal', 5);
  await db.query(`update public.board_items set big_news_on = '2026-10-08' where title = 'Annual Food Drive'`);
  const { rows: [{ id }] } = await db.query(`select id from public.board_items where title = 'Annual Food Drive'`);
  const firstNews = async (who, at = '2026-10-08 18:00') => {
    await signIn(who);
    const { rows } = await db.query(`select title, kind, poster from public.get_town_feed(
      ($1::timestamp at time zone 'America/Chicago'), true)`, [at]);
    return rows.find((r) => r.kind === 'news' && r.title === 'Annual Food Drive') ?? rows.find((r) => r.kind === 'news');
  };
  const isFirst = async (who, at) => {
    await signIn(who);
    const { rows } = await db.query(`select title from public.get_town_feed(
      ($1::timestamp at time zone 'America/Chicago'), true) where kind = 'news'`, [at]);
    return rows[0]?.title === 'Annual Food Drive';
  };
  // A look, `ago` minutes after the last one.
  const look = async (ago = 0) => {
    await db.exec('reset role');
    await db.query(`update public.news_views set at = at - make_interval(mins => $1),
                      last_at = coalesce(last_at, at) - make_interval(mins => $1)`, [ago]);
    await signIn(ME);
    await db.query(`select public.see_news($1::uuid[])`, [[id]]);
    await db.exec('reset role');
    return (await db.query(`select times from public.news_views where item_id = $1`, [id])).rows[0].times;
  };
  assert.ok(await isFirst(ME, '2026-10-08 18:00'), 'first of the News, over a better story');
  assert.equal((await firstNews(ME)).poster?.small, undefined, 'big at the first look');
  assert.equal(await look(), 1);
  assert.equal(await look(), 1, 'a look within 10 minutes of the last is the same look');
  assert.equal((await firstNews(ME)).poster?.small, undefined, 'big at the second look');
  assert.equal(await look(11), 2);
  const third = await firstNews(ME);
  assert.equal(third.title, 'Annual Food Drive', 'still there');
  assert.equal(third.poster?.small, true, 'small at the third look');
  assert.equal(await look(11), 3);
  assert.notEqual((await firstNews(ME)).title, 'Annual Food Drive', 'after three looks it leaves');
  // Big on its day and the next only; then it is ordinary News.
  const OTHER_ = '00000000-0000-0000-0000-0000000002b1';
  assert.ok(await isFirst(OTHER_, '2026-10-09 17:00'), 'the next day too');
  assert.ok(!(await isFirst(OTHER_, '2026-10-10 12:00')), 'two days on, by its score');
  await db.exec('reset role; delete from public.news_views;');
});

test('a must-know older than 24 hours is never put on top (feed-learns 05)', async () => {
  await reset();
  await eightShows();
  await news('Old notice', '2026-10-06 09:00', { source_name: CITY, category: 'announcement' });
  await db.exec('set role anon');
  assert.notEqual((await newsTitles('2026-10-08 18:00'))[0], 'Old notice');
  await rateNews('Old notice', 3, true);
  await db.exec('set role anon');
  assert.notEqual((await newsTitles('2026-10-08 18:00'))[0], 'Old notice', 'past its 24 hours: not on top');
});

test('the admin Score line on News shows importance, must-know and its score (feed-learns 05)', async () => {
  await reset();
  await add('Show', '2026-10-10');
  await news('Snow emergency', '2026-10-08 17:00', { source_name: CITY, category: 'announcement' });
  await rateNews('Snow emergency', 4, true);
  await signIn(YOU);
  const read = async () => (await db.query(`select title, score from public.get_town_feed(
    ('2026-10-08 18:00'::timestamp at time zone 'America/Chicago'), true)`)).rows.find((r) => r.title === 'Snow emergency').score;
  assert.equal(await read(), null, 'only the admin');
  await db.exec(`set request.jwt.claims = '${ADMIN}'`);
  const s = await read();
  assert.equal(s.importance, 4);
  assert.equal(s.mustKnow, true);
  assert.ok(s.total > 0 && s.spot === 1, JSON.stringify(s));
  await db.exec('reset role; reset request.jwt.claims');
});

test("a place's better story leads its others, whatever came first, and a must-know reaches everyone (feed-learns 05)", async () => {
  await reset();
  await eightShows();
  await news('Road closed for weeks', '2026-10-08 12:00', { source_name: CITY, category: 'road' });
  await news('Leaf pickup', '2026-10-08 17:00', { source_name: CITY, category: 'announcement' });
  await rateNews('Road closed for weeks', 5);
  await rateNews('Leaf pickup', 2);
  await db.exec('set role anon');
  const t = await newsTitles('2026-10-08 18:00');
  assert.ok(t.indexOf('Road closed for weeks') < t.indexOf('Leaf pickup') || !t.includes('Leaf pickup'), `${t}`);
  await news('Water main break', '2026-10-08 17:30', { source_name: 'Church of Saint Joseph', category: 'announcement' });
  await rateNews('Water main break', 1, true);
  await db.exec('set role anon');
  assert.ok((await newsTitles('2026-10-08 18:00')).includes('Water main break'), 'a must-know is never held back as level 1');
});

// BP app owner-judge 06: the age lift.
async function aged(title, date, ages) {
  const id = await add(title, date, { start_time: '3 PM' });
  await db.query('update public.club_events set ages = $2 where id = $1', [id, ages]);
  return id;
}

test('a teen never gets a 21+ Event, and a Teens one moves up for them (owner-judge 06)', async () => {
  await reset();
  await add('Book club', '2026-10-12', { start_time: '3 PM' });
  await aged('Youth night', '2026-10-14', 'Teens');
  await aged('Wine tasting', '2026-10-13', '21+');
  await signIn(ME);
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Book club', 'Wine tasting', 'Youth night'], 'no birthday: as before');
  await born(ME, '2011-03-01');   // 15
  const rows = await feed('2026-10-08 12:00');
  assert.deepEqual(rows.map((r) => r.title), ['Youth night', 'Book club']);
  assert.notEqual(rows[0].reason, 'interest', 'the card says no reason for it');
});

test("a parent's Kids Event moves up; an adult who didn't pick Families & kids loses nothing (owner-judge 06)", async () => {
  await reset();
  await add('Book club', '2026-10-12', { start_time: '3 PM' });
  await aged('Story time', '2026-10-14', 'Kids');
  await aged('Lego club', '2026-10-15', 'Ages 6–14');
  await born(ME, '1990-05-05');
  const before = ['Book club', 'Story time', 'Lego club'];
  assert.deepEqual(await titles('2026-10-08 12:00'), before, 'an adult: everything, as before');
  await born(ME, '1990-05-05', ['families_kids']);
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Story time', 'Lego club', 'Book club'], 'a parent');
  await born(ME, '2011-03-01', ['families_kids']);
  assert.deepEqual(await titles('2026-10-08 12:00'), before, 'a teen who picked it is no parent');
});

test('Older adults move up from 65; Adults, All ages and "10+" lift nobody (owner-judge 06, 08)', async () => {
  await reset();
  await add('Book club', '2026-10-12', { start_time: '3 PM' });
  await aged('Meat raffle', '2026-10-14', 'Adults');
  await aged('Balance class', '2026-10-15', 'Older adults');
  await aged('Robotics', '2026-10-13', '10+');
  const plain = ['Book club', 'Robotics', 'Meat raffle', 'Balance class'];
  await born(ME, '1962-01-01');   // 64
  assert.deepEqual(await titles('2026-10-08 12:00'), plain);
  await born(ME, '1960-01-01');   // 66
  assert.deepEqual(await titles('2026-10-08 12:00'), ['Balance class', 'Book club', 'Robotics', 'Meat raffle']);
  await born(ME, '2011-03-01');   // 15: no lift, and an Adults word hides nothing
  assert.deepEqual(await titles('2026-10-08 12:00'), plain);
});
