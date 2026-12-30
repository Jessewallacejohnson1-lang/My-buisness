// Fixed stories for the City and Joetown pages (supabase/migrations/*_city_pages.sql, BP app
// docs/plans/follows, ticket 04): a page and a board each round-trip as a follow, the count is real,
// an Anonymous caller can't follow, the City's page lists its boards with each one's next meeting, a
// board's meetings, the Following list, and a meeting's Event page naming its board. PGlite, like the
// others: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';
import { signedIn } from './as.mjs';
import { townDay } from './town_day.mjs';
import { CARD_KEYS } from './event_card.mjs';

const db = await realDatabase();
const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const [ANA, BEN, CAL, ANON] = [1, 2, 3, 4].map(id);
const soon = townDay;
const page = async (slug) => (await db.query(`select id from public.town_pages where town = 'st-joseph-mn' and slug = $1`,
                                             [slug])).rows[0].id;
const board = async (name) => (await db.query(`select id from public.city_boards where name = $1`, [name])).rows[0].id;
const [CITY, JOETOWN] = [await page('city'), await page('town')];
const [COUNCIL, PARKS] = [await board('City Council'), await board('Park Board')];

async function reset() {
  await db.exec(`reset role; reset request.jwt.claims;
    delete from private.friend_requests; delete from private.friendships;
    delete from public.town_follows; delete from public.club_events; delete from public.town_profiles;
    delete from auth.users;`);
  for (const [who, name] of [[ANA, 'Ana Lee'], [BEN, 'Ben Ortiz'], [CAL, 'Cal Ruiz']]) {
    await db.query('insert into auth.users (id) values ($1)', [who]);
    await db.query('insert into public.town_profiles (user_id, display_name) values ($1, $2)', [who, name]);
  }
  await db.query('insert into auth.users (id, is_anonymous) values ($1, true)', [ANON]);
}

const as = signedIn(db);
const follow = async (who, type, target, o) => (await as(who, 'select public.follow_target($1, $2) as r', [type, target], o))[0].r;
const unfollow = async (who, type, target) => (await as(who, 'select public.unfollow_target($1, $2) as r', [type, target]))[0].r;
const card = async (who, type, target) => (await as(who, 'select * from public.follow_card($1, $2)', [type, target]))[0];
const event = (title, source, days, o = {}) => db.query(
  `insert into public.club_events (title, status, source_name, importance, event_date, start_time, location, cancelled_at)
   values ($1, 'approved', $2, $3, $4, $5, $6, $7) returning id`,
  [title, source, o.importance ?? 1, soon(days), o.time ?? '18:00', o.location ?? null, o.cancelled ?? null])
  .then((r) => r.rows[0].id);

// The host an Event's card carries (BP app codebase-health-3 10; its only reader since 22 dropped `event_host`), only
// `keys` of it; undefined for none.
const hostOf = async (e, keys) => {
  const host = (await as(CAL, 'select card from private.event_cards($1)', [[e]]))[0]?.card?.host;
  return host ? Object.fromEntries(keys.map((k) => [k, host[k]])) : undefined;
};

test('the City, Joetown and a board each round-trip as a follow, twice each way', async () => {
  await reset();
  for (const [type, target] of [['page', CITY], ['page', JOETOWN], ['board', COUNCIL]]) {
    assert.equal(await follow(ANA, type, target), true);
    assert.equal(await follow(ANA, type, target), true);
    assert.equal((await card(ANA, type, target)).following, true);
    assert.equal(await unfollow(ANA, type, target), false);
    assert.equal(await unfollow(ANA, type, target), false);
    assert.equal((await card(ANA, type, target)).following, false);
  }
  await assert.rejects(follow(ANA, 'page', COUNCIL), /not_followable/, "a board's id is no page");
  await assert.rejects(follow(ANA, 'board', id(999)), /not_followable/);
});

test('the count is real: only those who follow, and never the people', async () => {
  await reset();
  await follow(ANA, 'page', CITY);
  await follow(BEN, 'page', CITY);
  await follow(BEN, 'board', PARKS);
  assert.deepEqual(await card(CAL, 'page', CITY), { following: false, followers: 2, friends: [], friends_count: 0 });
  assert.equal((await card(CAL, 'page', JOETOWN)).followers, 0);
  assert.equal((await card(CAL, 'board', PARKS)).followers, 1);
  assert.equal((await card(CAL, 'board', COUNCIL)).followers, 0, "a board's follow is that board's alone");
});

test("an Anonymous caller can't follow a page or a board", async () => {
  await reset();
  await assert.rejects(follow(ANON, 'page', CITY, { anonymous: true }), /real account/);
  await assert.rejects(follow(ANON, 'board', COUNCIL, { anonymous: true }), /real account/);
  assert.equal((await db.query('select count(*)::int n from public.town_follows')).rows[0].n, 0);
});

test("the City's page lists its boards A to Z, each with its next meeting and your Follow", async () => {
  await reset();
  await event('City Council Meeting', 'City of St. Joseph', 9);
  await event('City Council Work Session', 'City of St. Joseph', 2, { time: '17:00' });
  await event('City Council Meeting', 'City of St. Joseph', -3);
  await event('City Council Meeting', 'City of St. Joseph', 1, { cancelled: new Date().toISOString() });
  await event('Park Board Meeting', 'City of St. Joseph', 5);
  await event('Board of Appeal and Equalization', 'City of St. Joseph', 4);
  await event('Winterwalk', 'JoeTown', 6, { importance: 3, location: 'Downtown' });
  await follow(ANA, 'board', PARKS);

  const [{ p: city }] = await as(ANA, `select public.town_page('st-joseph-mn', 'city') p`);
  assert.equal(city.id, CITY);
  assert.equal(city.name, 'City of St. Joseph');
  assert.deepEqual(city.boards.map((b) => [b.name, b.next?.date ?? null, b.following]), [
    ['City Council', soon(2), false],
    ['Economic Development Authority', null, false],
    ['Joint Planning Board', null, false],
    ['Park Board', soon(5), true],
    ['Planning Commission', null, false],
  ]);
  assert.equal(city.boards[0].next.time, '17:00');
  assert.deepEqual(city.events.map((e) => e.title),
                   ['City Council Work Session', 'Board of Appeal and Equalization', 'Park Board Meeting',
                    'City Council Meeting'], "its own coming Events, soonest first, none past or canceled");

  const [{ p: joetown }] = await as(ANA, `select public.town_page('st-joseph-mn', 'town') p`);
  assert.equal(joetown.name, 'Joetown');
  assert.equal(joetown.picture_kind, 'town');
  assert.deepEqual(joetown.boards, [], 'Joetown has no boards');
  assert.deepEqual(joetown.events.map((e) => [e.title, e.location]), [['Winterwalk', 'Downtown']]);

  await db.exec('set role anon');
  const signedOut = (await db.query(`select public.town_page('st-joseph-mn', 'city') p`)).rows[0].p;
  await db.exec('reset role');
  assert.equal(signedOut.boards.find((b) => b.name === 'Park Board').following, false, 'signed out follows nothing');
});

test("a board's meetings: its own, coming, soonest first", async () => {
  await reset();
  await event('City Council Meeting', 'City of St. Joseph', 9, { location: 'City Hall' });
  await event('City Council Work Session', 'City of St. Joseph', 2);
  await event('City Council Meeting', 'City of St. Joseph', -1);
  await event('Park Board Meeting', 'City of St. Joseph', 3);
  await db.exec('set role anon');
  const meetings = (await db.query('select public.board_meetings($1) m', [COUNCIL])).rows[0].m;
  await db.exec('reset role');
  assert.deepEqual(meetings.map((m) => [m.title, m.date, m.location]), [
    ['City Council Work Session', soon(2), null],
    ['City Council Meeting', soon(9), 'City Hall'],
  ]);
});

test('the Following list names pages and boards, and a meeting names its board, else the City', async () => {
  await reset();
  await follow(ANA, 'page', JOETOWN);
  await follow(ANA, 'board', COUNCIL);
  assert.deepEqual((await as(ANA, 'select target_type, name, kind, picture_kind from public.my_follows()')), [
    { target_type: 'board', name: 'City Council', kind: 'City of St. Joseph', picture_kind: null },
    { target_type: 'page', name: 'Joetown', kind: "St. Joseph's events", picture_kind: 'town' },
  ]);

  const council = await event('City Council Meeting', 'City of St. Joseph', 3);
  const appeal = await event('Board of Appeal and Equalization', 'City of St. Joseph', 4);
  const host = (e) => hostOf(e, ['target_type', 'target_id', 'name', 'kind']);
  assert.deepEqual(await host(council), { target_type: 'board', target_id: COUNCIL, name: 'City Council',
                                          kind: 'City of St. Joseph' });
  assert.deepEqual(await host(appeal), { target_type: 'page', target_id: CITY, name: 'City of St. Joseph',
                                         kind: 'City government' });
});

test("a campus calendar is a page: a follow round-trips, it lists its own Events, and its Event names it", async () => {
  await reset();
  const LIBRARIES = await page('csbsju-libraries');
  assert.equal(await follow(ANA, 'page', LIBRARIES), true);
  assert.equal((await card(BEN, 'page', LIBRARIES)).followers, 1);
  const clinic = await event('Fix-It Clinic', 'CSB SJU Libraries', 2, { importance: 3, time: '3 PM' });
  await event('Women in Politics', 'CSB SJU Campus Events', 2, { importance: 3 });
  const read = (await as(CAL, `select public.town_page('st-joseph-mn', 'csbsju-libraries') as p`))[0].p;
  assert.deepEqual([read.name, read.kind, read.picture_kind, read.picture_credit, read.events.map((e) => e.title), read.boards],
                   ['CSB SJU Libraries', 'College', 'photo', 'csbsju.edu', ['Fix-It Clinic'], []]);
  assert.deepEqual((await as(CAL, 'select public.town_page_by_id($1) as p', [LIBRARIES]))[0].p, read, 'by its id, the same');
  assert.deepEqual(await hostOf(clinic, ['target_type', 'target_id', 'name']),
                   { target_type: 'page', target_id: LIBRARIES, name: 'CSB SJU Libraries' });
  assert.equal((await db.query(`select count(*)::int n from public.town_pages where kind = 'College'`)).rows[0].n, 7,
               'CSB SJU, its campus calendar, libraries, Outdoor U, School of Theology, Music and the Literary Arts Institute');
});

// An Event page names who its Town card names (BP app inside-cards 32): the source's page, else the place its name
// finds, before the venue; the venue only when the source has neither.
test("an Event page names the host its card names, not the venue it is held at", async () => {
  await reset();
  const [VENUE, POSTER] = ['00000000-0000-0000-0000-000000000901', '00000000-0000-0000-0000-000000000902'];
  await db.exec(`delete from public.places where entry_id in ('test-venue', 'test-poster');
    delete from public.host_entries where name in ('Test Poster', 'Unknown Club')`);
  await db.query(`insert into public.places (id, name, lat, lon, family, primary_type, entry_id) values
                  ($1, 'The Venue', 45.5, -94.3, 'food', 'bar', 'test-venue'),
                  ($2, 'Test Poster', 45.5, -94.3, 'food', 'cafe', 'test-poster')`, [VENUE, POSTER]);
  await db.exec(`insert into public.host_entries (name, entry_id) values ('Test Poster', 'test-poster'),
                                                                         ('Unknown Club', 'no-such-place')`);
  const at = async (source) => {
    const id = await event('Night out', source, 2);
    await db.query(`update public.club_events set place_entry_id = 'test-venue' where id = $1`, [id]);
    return hostOf(id, ['target_type', 'name']);
  };
  assert.deepEqual(await at('CSB SJU Libraries'), { target_type: 'page', name: 'CSB SJU Libraries' }, 'its page');
  assert.deepEqual(await at('Test Poster'), { target_type: 'place', name: 'Test Poster' }, 'the place its name finds');
  assert.deepEqual(await at('Unknown Club'), { target_type: 'place', name: 'The Venue' }, 'neither: the venue');
  assert.deepEqual(await at('City of St. Joseph'), { target_type: 'page', name: 'City of St. Joseph' }, 'the City');
  await db.query(`insert into public.places (id, name, lat, lon, family, primary_type, entry_id) values
                  ('00000000-0000-0000-0000-000000000903', 'A City Place', 45.5, -94.3, 'food', 'city_hall', 'city-of-st-joseph')
                  on conflict do nothing`);
  assert.deepEqual(await at('JoeTown'), { target_type: 'page', name: 'Joetown' },
                   'a page beats the place its name finds, whatever the names');
  await db.exec(`delete from public.places where id = '00000000-0000-0000-0000-000000000903'`);
  await db.exec(`delete from public.places where entry_id in ('test-venue', 'test-poster');
    delete from public.host_entries where name in ('Test Poster', 'Unknown Club')`);
});

// A school's own Event names its school's page, with its card's picture (BP app inside-cards 33).
test("a school's own Event names its school, with its card's logo, before the venue", async () => {
  await reset();
  await db.exec(`delete from public.teams where id in ('test-high', 'test-away');
    delete from public.places where entry_id = 'test-venue';
    delete from public.host_entries where entry_id = 'test-high-school';
    delete from public.place_photos where entry_id = 'test-high-school';
    insert into public.teams (id, name, short_name, local, school_name, logo_url, aliases) values
      ('test-high', 'Test High', 'Test', true, 'Test High School', 'https://pic/team-logo', '{Test Athletics}'),
      ('test-away', 'Away', 'Away', false, 'Away High School', 'https://pic/away', '{}');
    insert into public.places (id, name, lat, lon, family, primary_type, entry_id) values
      ('00000000-0000-0000-0000-000000000901', 'The Field', 45.5, -94.3, 'food', 'bar', 'test-venue');`);
  const at = async (source, venue = false) => {
    const id = await event('Fall concert', source, 2);
    if (venue) await db.query(`update public.club_events set place_entry_id = 'test-venue' where id = $1`, [id]);
    return hostOf(id, ['target_type', 'name', 'picture', 'picture_kind']);
  };
  const school = { target_type: 'team', name: 'Test High School', picture: 'https://pic/team-logo', picture_kind: 'logo' };
  assert.deepEqual(await at('Test High School'), school, 'no logo of its own on the card: the team logo');
  assert.deepEqual(await at('test athletics'), school, 'another of its names, any case');
  assert.deepEqual(await at('Test High School', true), school, 'before the venue');
  assert.equal(await at('Away High School'), undefined, 'a school from out of town has no page');
  assert.equal((await at('Away High School', true)).name, 'The Field', 'so its venue, as before');
  await db.exec(`insert into public.host_entries (name, entry_id) values ('Test High School', 'test-high-school');
    insert into public.place_photos (entry_id, url, source_url, kind, status, position) values
      ('test-high-school', 'https://pic/card-logo', 'https://test.example/', 'logo', 'live', 1)`);
  assert.equal((await at('Test High School')).picture, 'https://pic/card-logo', "the card's logo when it has one");
  await db.query(`insert into public.places (id, name, lat, lon, family, primary_type, entry_id) values
                  ('00000000-0000-0000-0000-000000000902', 'Test High Place', 45.5, -94.3, 'food', 'cafe', 'test-high-school')`);
  assert.equal((await at('Test High School', true)).name, 'Test High Place', 'a place of its own still comes first');
  await db.exec(`delete from public.places where entry_id = 'test-high-school'`);
  const [{ uuid }] = (await db.query(`select uuid from public.teams where id = 'test-high'`)).rows;
  const { target_id } = await hostOf(await event('Game', 'Test High School', 3), ['target_id']);
  assert.equal(target_id, uuid, 'the team a follow keys by');
  await db.exec(`delete from public.teams where id in ('test-high', 'test-away');
    delete from public.places where entry_id = 'test-venue';
    delete from public.host_entries where entry_id = 'test-high-school';
    delete from public.place_photos where entry_id = 'test-high-school';`);
});

// Every door to the Event page carries its card (BP app inside-cards 27): a Town page's Events and a board's meetings
// each send the Event card, so a page opened from one shows your heart and its count before any other read, even for
// an Event outside the Town feed's window. The row's own keys stay for apps from before it.
const heart = (who, e) => db.query('insert into public.event_likes (event_id, user_id) values ($1, $2)', [e, who]);

test("a Town page's Events each send the Event card, with your heart and its count", async () => {
  await reset();
  const winterwalk = await event('Winterwalk', 'JoeTown', 40, { importance: 3, location: 'Downtown' });
  await event('Shop Small Crawl', 'JoeTown', 3, { importance: 3 });
  await heart(ANA, winterwalk);
  await heart(BEN, winterwalk);
  const [{ p }] = await as(ANA, `select public.town_page('st-joseph-mn', 'town') p`);
  assert.deepEqual(p.events.map((e) => [e.title, e.card.id === e.id]), [['Shop Small Crawl', true], ['Winterwalk', true]]);
  for (const e of p.events) assert.deepEqual(Object.keys(e.card).sort(), CARD_KEYS);
  assert.deepEqual(p.events.map((e) => [e.card.hearted, e.card.heart_count]), [[false, 0], [true, 2]]);
  assert.deepEqual(Object.keys(p.events[1]).sort(), ['card', 'date', 'id', 'location', 'recurrence', 'time', 'title'],
                   'the row keeps its own keys for apps from before the card');

  await db.exec('set role anon');
  const signedOut = (await db.query(`select public.town_page('st-joseph-mn', 'town') p`)).rows[0].p;
  await db.exec('reset role');
  assert.deepEqual(signedOut.events.map((e) => [e.card.hearted, e.card.heart_count]), [[false, 0], [false, 2]],
                   'signed out: the count, never a heart of its own');
});

test("a Town page leaves out an Event whose sign-ups closed, but for whoever is Going or Hearted it, until they open", async () => {
  await reset();
  const going = await event('Paint night', 'JoeTown', 3, { importance: 3 });
  const hearted = await event('Retreat', 'JoeTown', 4, { importance: 3 });
  await event('Winterwalk', 'JoeTown', 5, { importance: 3 });
  await db.query(`update public.club_events set signups_closed_by = 'catalog' where id = any($1)`, [[going, hearted]]);
  await db.query('insert into public.event_rsvps (event_id, user_id) values ($1, $2)', [going, ANA]);
  await heart(ANA, hearted);
  const read = async (who) => (await as(who, `select public.town_page('st-joseph-mn', 'town') p`))[0].p.events.map((e) => e.title);
  const all = ['Paint night', 'Retreat', 'Winterwalk'];
  assert.deepEqual(await read(ANA), all);
  assert.deepEqual(await read(BEN), ['Winterwalk']);
  await db.query('update public.club_events set signups_closed_by = null');
  assert.deepEqual(await read(BEN), all);
});

test("a board's meetings each send the Event card, with your heart and its count", async () => {
  await reset();
  const far = await event('City Council Meeting', 'City of St. Joseph', 45, { location: 'City Hall' });
  await event('City Council Work Session', 'City of St. Joseph', 2);
  await heart(ANA, far);
  await heart(CAL, far);
  await heart(BEN, far);
  const [{ m }] = await as(ANA, 'select public.board_meetings($1) m', [COUNCIL]);
  assert.deepEqual(m.map((e) => [e.title, e.card.id === e.id]),
                   [['City Council Work Session', true], ['City Council Meeting', true]]);
  for (const e of m) assert.deepEqual(Object.keys(e.card).sort(), CARD_KEYS);
  assert.deepEqual(m.map((e) => [e.card.hearted, e.card.heart_count]), [[false, 0], [true, 3]]);
  assert.deepEqual(Object.keys(m[1]).sort(), ['card', 'date', 'id', 'location', 'recurrence', 'time', 'title'],
                   'the row keeps its own keys for apps from before the card');
});

// BP app break-it 18: "Coming up" leaves out an Event of today that is over.
test('an Event ends at its own end, else 2 hours after its start (3 for a game), else with its day', async () => {
  await reset();
  const row = (title, date, o = {}) => db.query(
    `insert into public.club_events (title, status, source_name, event_date, start_time, all_day, end_at, team_ids, final_score)
     values ($1, 'approved', 'City of St. Joseph', $2, $3, $4, $5, $6, $7)`,
    [title, date, o.time ?? null, o.allDay ?? false, o.end ?? null, o.teams ?? null, o.final ?? null]);
  await row('Meeting', '2027-01-05', { time: '6PM' });
  await row('Game', '2027-01-05', { time: '6PM', teams: ['a', 'b'] });
  await row('Game with its final in', '2027-01-05', { time: '6PM', teams: ['a', 'b'], final: [3, 1] });
  await row('All day', '2027-01-05', { time: '9AM', allDay: true });
  await row('No time we can read', '2027-01-05', { time: '7pm-9pm' });
  await row('Its own end', '2027-01-05', { time: '9AM', end: '2027-01-05 10:00-06' });
  await row('Summer meeting', '2027-07-06', { time: '6PM' });
  await row('Tomorrow, with a wrong end', '2027-01-06', { time: '6PM', end: '2027-01-01 10:00-06' });
  const coming = async (title, at) => (await db.query(
    `select private.event_not_over(e, $2::timestamptz) c from public.club_events e where e.title = $1`, [title, at])).rows[0].c;
  assert.equal(await coming('Meeting', '2027-01-05 19:59-06'), true, 'a 6 PM meeting is still on at 7:59');
  assert.equal(await coming('Meeting', '2027-01-05 20:00-06'), false, 'and over at 8');
  assert.equal(await coming('Game', '2027-01-05 20:30-06'), true, 'a game runs three hours');
  assert.equal(await coming('Game', '2027-01-05 21:00-06'), false);
  assert.equal(await coming('Game with its final in', '2027-01-05 18:30-06'), false, 'a final in is over');
  assert.equal(await coming('All day', '2027-01-05 23:59-06'), true, 'an all-day Event lasts its day');
  assert.equal(await coming('No time we can read', '2027-01-05 23:59-06'), true, 'so does a start that does not read');
  assert.equal(await coming('Its own end', '2027-01-05 09:59-06'), true);
  assert.equal(await coming('Its own end', '2027-01-05 10:00-06'), false, 'its own end wins');
  assert.equal(await coming('Summer meeting', '2027-07-06 19:59-05'), true, 'in summer time too');
  assert.equal(await coming('Summer meeting', '2027-07-06 20:00-05'), false);
  assert.equal(await coming('Tomorrow, with a wrong end', '2027-01-05 12:00-06'), true, 'only an Event of today is tested');
});

test("Coming up, a board's next meeting and its meetings leave out today's Events that are over", async () => {
  await reset();
  const over = await event('City Council Work Session', 'City of St. Joseph', 0, { time: '8AM' });
  const on = await event('City Council Meeting', 'City of St. Joseph', 0, { time: '9AM' });
  const untimed = await event('Park Board Meeting', 'City of St. Joseph', 0);
  await event('City Council Meeting', 'City of St. Joseph', 1);
  // By its own end, so the story reads the same at any hour.
  await db.query(`update public.club_events set end_at = now() - interval '1 minute' where id = $1`, [over]);
  await db.query(`update public.club_events set end_at = now() + interval '1 hour' where id = $1`, [on]);
  await db.query(`update public.club_events set start_time = null where id = $1`, [untimed]);

  const [{ p: city }] = await as(ANA, `select public.town_page('st-joseph-mn', 'city') p`);
  assert.deepEqual(city.events.map((e) => [e.title, e.date]).sort(), [
    ['City Council Meeting', soon(0)], ['City Council Meeting', soon(1)], ['Park Board Meeting', soon(0)],
  ], 'the one that ended this morning is gone; the one on now and the one with no time stay');
  const next = (name) => city.boards.find((b) => b.name === name).next;
  assert.equal(next('City Council').time, '9AM', "the Council's next meeting is the one on now, not the one that ended");
  assert.equal(next('Park Board').date, soon(0));

  await db.query(`update public.club_events set end_at = now() - interval '1 minute' where id = $1`, [on]);
  const [{ p: later }] = await as(ANA, `select public.town_page('st-joseph-mn', 'city') p`);
  assert.equal(later.boards.find((b) => b.name === 'City Council').next.date, soon(1), 'once that ends, tomorrow is next');
  const [{ m }] = await as(ANA, 'select public.board_meetings($1) m', [COUNCIL]);
  assert.deepEqual(m.map((e) => [e.title, e.date]), [['City Council Meeting', soon(1)]], "a board's own page, the same");
});
