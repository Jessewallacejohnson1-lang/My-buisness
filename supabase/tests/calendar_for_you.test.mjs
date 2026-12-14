// The Event calendar's day, ordered for you (BP app feed-learns 24): get_calendar_order gives each public Event of the
// next 14 Town days the Town feed's care points (private.event_care) and whether it fits you, for the Live that goes
// first. The first story is the tripwire: every Event both read gets the points the Town feed's Score line adds up to,
// so a change to one recipe without the other fails here. Run: `npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people, adminClaims } from './fixture.mjs';

const db = await realDatabase();
const ADMIN = await adminClaims(db);
const YOU = '00000000-0000-0000-0000-00000000024a';
const PAL = '00000000-0000-0000-0000-00000000024b';
// Saturday Dec 5 2026, 9 AM in the Town: the order runs Dec 5 to Dec 18.
const NOW = `('2026-12-05 09:00'::timestamp at time zone 'America/Chicago')`;
const ABOUT = 'A neighbourly evening, open to everyone in town.';

async function reset() {
  await db.exec(`reset role; delete from public.feed_actions; delete from public.event_rsvps; delete from public.event_likes;
                 delete from public.town_follows; delete from private.friendships; delete from public.club_events;
                 delete from public.places where entry_id like 'cal24-%'; delete from public.town_profiles;
                 delete from auth.users; refresh materialized view private.town_key_rates;
                 reset request.jwt.claim.sub; reset request.jwt.claims;`);
  await people(db, YOU, PAL);
  // A parent (Families & kids) who loves live music.
  await db.query(`insert into public.town_profiles (user_id, interests, birthday) values ($1, $2, '1992-06-10')`,
                 [YOU, ['live_music', 'families_kids']]);
  // A friend whose Going their friends see (friends_going's rule).
  await db.query(`insert into public.town_profiles (user_id, display_name, plans_to_friends) values ($1, 'Pal Lee', true)`,
                 [PAL]);
}

// An Event at 7 PM on its day, in downtown St. Joseph unless it says, from its own host unless it says.
async function add(title, date, { host = title, interests = ['games'], importance = 3, ages = null, about = ABOUT,
                                 location = 'Town hall', lat = 45.5645, lng = -94.3185, place = null, tags = null,
                                 followersOnly = false, cancelled = false } = {}) {
  await db.exec('reset role');
  const { rows: [{ id }] } = await db.query(
    `insert into public.club_events (kind, title, event_date, start_time, source_name, status, interests,
                                     interests_tagged_at, importance, ages, description, location, lat, lng,
                                     place_entry_id, followers_only, cancelled_at, created_at)
     values ('event', $1, $2, '7 PM', $3, 'approved', $4, now(), $5, $6, $7, $8, $9, $10, $11, $12,
             case when $13 then now() end, '2026-11-01 12:00-05') returning id`,
    [title, date, host, interests, importance, ages, about, location, lat, lng, place, followersOnly, cancelled]);
  if (tags) await db.query(`insert into private.card_tags (event_id, words) values ($1, $2)`, [id, tags]);
  return id;
}

async function place(entry, lat = 45.5650, lon = -94.3200) {
  await db.exec('reset role');
  const { rows: [{ id }] } = await db.query(
    `insert into public.places (lat, lon, family, name, entry_id) values ($1, $2, 'business', $3, $3) returning id`,
    [lat, lon, entry]);
  return id;
}

async function signIn(who, admin = false) {
  if (who == null) return db.exec('set role anon');
  await db.exec(`set role authenticated; set request.jwt.claim.sub = '${who}';
                 set request.jwt.claims = '${admin ? ADMIN : JSON.stringify({ sub: who })}'`);
}

// The calendar's order as `who` reads it (null: signed out), by title.
async function order(who = YOU, at = NOW) {
  await signIn(who);
  const { rows } = await db.query(
    `select e.title, o.points, o.fits from public.get_calendar_order(${at}) o join public.club_events e on e.id = o.id`);
  await db.exec('reset role; reset request.jwt.claim.sub; reset request.jwt.claims');
  return Object.fromEntries(rows.map((r) => [r.title, r]));
}

// The Town feed's Score line for each Event, read as YOU with the admin's claims.
async function scoreLines() {
  await signIn(YOU, true);
  const { rows } = await db.query(
    `select f.card->>'title' as title, f.score from public.get_town_feed(${NOW}) f where f.kind = 'event'`);
  await db.exec('reset role; reset request.jwt.claim.sub; reset request.jwt.claims');
  return Object.fromEntries(rows.map((r) => [r.title, r.score]));
}

// What the Score line's care parts add up to: event_care's recipe.
const care = (s) => (1 + s.friend + s.follow + s.interest + s.gender + s.age + s.importance + s.learned)
  * s.town * s.facts * s.notInterested * s.learnedX;

test("every Event gets the points the Town feed's Score line adds up to (the tripwire)", async () => {
  await reset();
  await add('Jazz night', '2026-12-05', { interests: ['live_music'] });
  await add('Story time', '2026-12-06', { interests: ['families_kids'], ages: 'Kids', importance: 2 });
  const concert = await add('Winter concert', '2026-12-07', { interests: ['art_theater'], importance: 4 });
  await db.query(`insert into private.friendships (a, b, requested_by) values ($1, $2, $1)`, [YOU, PAL].sort());
  await db.query(`insert into public.event_rsvps (event_id, user_id) values ($1, $2)`, [concert, PAL]);
  // friends_going counts only Events not over by the real clock, so the concert ends after it,
  // not on NOW's fixed date (it went red on 2026-12-08, the day after the concert).
  await db.query(`update public.club_events set end_at = now() + interval '1 day' where id = $1`, [concert]);
  await place('cal24-cafe');
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id)
                  select $1, 'place', id from public.places where entry_id = 'cal24-cafe'`, [YOU]);
  await add('Open mic', '2026-12-07', { place: 'cal24-cafe', location: null });
  await add('Far fair', '2026-12-08', { lat: 45.21, lng: -94.02, importance: 4 });
  await add('Says little', '2026-12-08', { about: 'Hi', location: null });
  await add('Poetry night', '2026-12-09', { tags: ['poetry'] });
  for (let i = 0; i < 4; i++) {
    const past = await add(`Poetry ${i}`, '2026-11-20', { tags: ['poetry'], host: `Past host ${i}` });
    await db.query(`insert into public.feed_actions (user_id, item_id, action, at)
                    values ($1, $2, 'open', ${NOW} - interval '5 days')`, [YOU, past]);
  }
  const dull = await add('Dull talk', '2026-12-10', { host: 'Dull host' });
  await add('Dull fair', '2026-12-11', { host: 'Dull host' });
  await signIn(YOU);
  await db.query('select public.set_not_interested($1)', [dull]);
  await db.exec('reset role; reset request.jwt.claim.sub; reset request.jwt.claims');
  await add('Big game', '2026-12-12', { interests: ['watch_sports'], importance: 5 });

  const lines = await scoreLines();
  const mine = await order();
  const both = Object.keys(lines).filter((t) => t in mine);
  assert.ok(both.length >= 9, `compared ${both.join(', ')}`);
  for (const title of both)
    assert.ok(Math.abs(mine[title].points - care(lines[title])) < 1e-3,
              `${title}: calendar ${mine[title].points}, Town feed ${care(lines[title])} from ${JSON.stringify(lines[title])}`);
  // Each part the recipe reads moved at least one Event, so the tripwire covers it.
  const moved = (part, at = 0) => both.some((t) => lines[t][part] !== at);
  for (const part of ['interest', 'age', 'friend', 'follow', 'learned', 'importance'])
    assert.ok(moved(part), `no Event moved by ${part}`);
  for (const part of ['town', 'facts', 'notInterested']) assert.ok(moved(part, 1), `no Event moved by ${part}`);
});

test('the next 14 Town days only, and only the public Events the calendar shows', async () => {
  await reset();
  for (const [title, date] of [['Yesterday', '2026-12-04'], ['Today', '2026-12-05'], ['Thirteen on', '2026-12-18'],
                               ['Fourteen on', '2026-12-19']]) await add(title, date);
  await add('For followers', '2026-12-06', { followersOnly: true });
  await add('Called off', '2026-12-06', { cancelled: true });
  assert.deepEqual(Object.keys(await order()).sort(), ['Thirteen on', 'Today']);
  assert.deepEqual(Object.keys(await order(null)).sort(), ['Thirteen on', 'Today']);
});

test('signed out: importance, in town and says little only, and nothing fits', async () => {
  await reset();
  await add('Big night', '2026-12-06', { importance: 5, interests: ['live_music'] });
  await add('Small night', '2026-12-06', { importance: 2 });
  await add('Far night', '2026-12-06', { importance: 5, lat: 45.21, lng: -94.02 });
  await add('Says little', '2026-12-06', { importance: 5, about: 'Hi' });
  const out = await order(null);
  assert.deepEqual(Object.fromEntries(Object.entries(out).map(([t, r]) => [t, [r.points, r.fits]])), {
    'Big night': [(1 + 0.75 * 4) * 1.5, false],
    'Small night': [(1 + 0.75) * 1.5, false],
    'Far night': [1 + 0.75 * 4, false],
    'Says little': [(1 + 0.75 * 4) * 1.5 * 0.5, false],
  });
});

test('it fits you through an Interest, your age, a friend Going or a follow; being big alone does not', async () => {
  await reset();
  // friends_going counts only Events not yet over by the real clock, so this story runs on today's clock and
  // tomorrow's date, not NOW's fixed Saturday (it went red on 2026-12-07, the day after its old date).
  const { rows: [{ day }] } = await db.query(
    `select ((now() at time zone 'America/Chicago')::date + 1)::text as day`);
  await add('Jazz night', day, { interests: ['live_music'] });
  await add('Kids craft', day, { ages: 'Kids', importance: 2 });
  const pals = await add('Pal night', day);
  await db.query(`insert into private.friendships (a, b, requested_by) values ($1, $2, $1)`, [YOU, PAL].sort());
  await db.query(`insert into public.event_rsvps (event_id, user_id) values ($1, $2)`, [pals, PAL]);
  await place('cal24-hall');
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id)
                  select $1, 'place', id from public.places where entry_id = 'cal24-hall'`, [YOU]);
  await add('Hall night', day, { place: 'cal24-hall' });
  await add('Town parade', day, { importance: 5 });
  const mine = await order(YOU, 'now()');
  assert.deepEqual(Object.fromEntries(Object.entries(mine).map(([t, r]) => [t, r.fits])), {
    'Jazz night': true, 'Kids craft': true, 'Pal night': true, 'Hall night': true, 'Town parade': false,
  });
  assert.ok(mine['Town parade'].points > mine['Kids craft'].points, 'a 5 the whole Town turns out for still counts');
});

// Every follow path both reads take (codebase-health-4 09): one rule, private.followed_names, so an Event posted as a
// Place or an Organizer's page lifts for that Place's or page's followers in the calendar as in the Town feed, never
// for the poster's, and nobody's own posting lifts for them.
test('every follow path lifts the same in both reads, an Event posted as a Place or page included', async () => {
  await reset();
  const STUDIO = '00000000-0000-0000-0000-0000000024c2';
  const SEWING = '00000000-0000-0000-0000-0000000024c3';
  // The City's page is the migrations' own; an Organizer's page is the story's.
  const { rows: [{ id: CITY }] } = await db.query(`select id from public.town_pages where slug = 'city'`);
  await db.query(`delete from public.town_pages where id = $1`, [STUDIO]);
  await db.query(`insert into public.town_pages (id, town, slug, name, kind, source_name)
                  values ($1, 'st-joseph-mn', 'studio', 'Paint Studio', 'Organizer', 'Paint Studio')`, [STUDIO]);
  await db.query(`delete from public.clubs where id = $1`, [SEWING]);
  // A Group that meets at the gym: the calendar shows its found Events (a Group's own stay in the Group).
  await db.query(`insert into public.clubs (id, name, status, place_entry_id)
                  values ($1, 'Sewing circle', 'approved', 'cal24-gym')`, [SEWING]);
  await db.query(`insert into public.club_members (club_id, user_id) values ($1, $2)`, [SEWING, YOU]);
  for (const entry of ['cal24-cafe', 'cal24-bakery', 'cal24-shop', 'cal24-gym']) await place(entry);
  const follow = (type, target) => db.query(
    `insert into public.town_follows (follower_id, target_type, target_id) values ($1, $2, $3)`, [YOU, type, target]);
  const placeId = async (entry) => (await db.query('select id from public.places where entry_id = $1', [entry])).rows[0].id;
  await follow('profile', PAL);
  await follow('place', await placeId('cal24-cafe'));
  await follow('place', await placeId('cal24-bakery'));
  await follow('place', await placeId('cal24-shop'));
  await follow('page', STUDIO);
  await follow('page', CITY);
  await follow('board', (await db.query(`select id from public.city_boards where name = 'City Council'`)).rows[0].id);
  const set = (id, sql, args = []) => db.query(`update public.club_events set ${sql} where id = $1`, [id, ...args]);

  // Each path that lifts.
  await add('At the cafe', '2026-12-07', { place: 'cal24-cafe', location: null });
  await set(await add('Made with the bakery', '2026-12-07', { place: 'cal24-gym', location: null }),
            `collab_entry_ids = array['cal24-bakery']`);
  await set(await add("Pal's open house", '2026-12-08', { host: null }), 'submitted_by = $2', [PAL]);
  await set(await add('Shop sale', '2026-12-08', { host: null, place: 'cal24-gym', location: null }),
            `submitted_by = $2, as_place = 'cal24-shop'`, [PAL]);
  await set(await add('Studio night', '2026-12-09', { host: null }), 'submitted_by = $2, as_page = $3', [PAL, STUDIO]);
  await add('Paint Studio class', '2026-12-09', { host: 'Paint Studio' });
  await add('City Council Meeting', '2026-12-10', { host: 'City of St. Joseph', importance: 1 });
  await add('Sewing circle', '2026-12-10', { host: 'Gym', place: 'cal24-gym', location: null });
  // And those that don't: a Place the reader doesn't follow, posted by a neighbour they follow, credits the Place,
  // never the neighbour (an Owner's Place post), and their own posting, even at a Place they follow.
  await set(await add('Gym open house', '2026-12-11', { host: null, place: 'cal24-gym', location: null }),
            `submitted_by = $2, as_place = 'cal24-gym'`, [PAL]);
  await set(await add('My own cafe night', '2026-12-11', { host: null, place: 'cal24-cafe', location: null }),
            'submitted_by = $2', [YOU]);

  const lifts = ['At the cafe', 'Made with the bakery', "Pal's open house", 'Shop sale', 'Studio night',
                 'Paint Studio class', 'City Council Meeting', 'Sewing circle'];
  const none = ['Gym open house', 'My own cafe night'];
  const lines = await scoreLines();
  const mine = await order();
  for (const title of [...lifts, ...none]) {
    assert.ok(title in lines && title in mine, `${title}: Town feed ${title in lines}, calendar ${title in mine}`);
    assert.equal(lines[title].follow, lifts.includes(title) ? 3 : 0, `${title}: the Town feed's follow lift`);
    // The Score line leaves out a City meeting's x 0.3 (town-feed 27), which both recipes take.
    const feed = care(lines[title]) * (title === 'City Council Meeting' ? 0.3 : 1);
    assert.ok(Math.abs(mine[title].points - feed) < 1e-3,
              `${title}: calendar ${mine[title].points}, Town feed ${feed} from ${JSON.stringify(lines[title])}`);
  }
});
