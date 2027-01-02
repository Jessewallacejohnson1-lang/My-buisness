// Two Events of one activity on one day at one time (BP app docs/plans/fast-reads, ticket 08). A school's page, an
// activity's Events and an activity's games are ordered by day and time, and that never said which of the two comes
// first, or which is kept where a list is cut: the database gave whichever it read first, so one read could answer
// one way today and another tomorrow. The rule, one for all of them: after the order each read has, the Event's
// title, then its id. So a game comes before its "· JV" twin, whose title is the same with the level after it. The
// school feed names an Event of two activities by the first in the school's list; when both hold one place there, by
// the activity's name, then its id. Run: `npm test` here.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';
import { signedIn } from './as.mjs';
import { townDay } from './town_day.mjs';

const db = await realDatabase();
const as = signedIn(db);

// One school. Each tied list is added with its titles out of order, and its ids in another order again, so neither
// the order the rows went in nor their ids gives the order by title.
const A = (n) => `00000000-0000-0000-0000-0000000008a${n}`;
const E = (n) => `00000000-0000-0000-0000-00000008e${String(n).padStart(3, '0')}`;
const [GIRLS, BOYS, HOCKEY, CHOIR, BAND] = [A(1), A(2), A(3), A(4), A(5)];
await db.exec(`
  insert into public.teams (id, name, short_name, local, school_name) values
    ('tie-high', 'Tie High', 'Tie High', true, 'Tie High School'), ('tie-away', 'Away', 'Away', false, null);
  -- Choir goes in before Band and has the lower id; both hold place 5 in the school's list.
  insert into public.team_activities (id, team_id, name, kind, sort) values
    ('${GIRLS}', 'tie-high', 'Basketball - Girls', 'sport', 1), ('${BOYS}', 'tie-high', 'Basketball - Boys', 'sport', 2),
    ('${HOCKEY}', 'tie-high', 'Hockey - Girls', 'sport', 3),
    ('${CHOIR}', 'tie-high', 'Choir', 'arts', 5), ('${BAND}', 'tie-high', 'Band', 'arts', 5);
`);
const game = (id, title, sport, day) => db.query(
  `insert into public.club_events (id, status, title, event_date, start_time, sport, team_ids)
   values ($1, 'approved', $2, $3, '7 PM', $4, '{tie-high,tie-away}')`, [id, title, day, sport]);
// Girls basketball: 22 games to come, all in 3 days at 7 PM. "vs Away 01" twice (the higher id goes in first, the
// lower last), and "vs Away 21" down to "vs Away 02" between them.
const girls = (n) => `Tie High Girls Basketball vs Away ${String(n).padStart(2, '0')}`;
await game(E(900), girls(1), 'Girls Basketball', townDay(3));
for (let n = 21; n >= 2; n--) await game(E(100 + 21 - n), girls(n), 'Girls Basketball', townDay(3));
await game(E(1), girls(1), 'Girls Basketball', townDay(3));
// Boys basketball: a game and its JV twin, the JV game first in and with the lower id.
await game(E(201), 'Tie High Boys Basketball vs Away · JV', 'Boys Basketball · JV', townDay(3));
await game(E(202), 'Tie High Boys Basketball vs Away', 'Boys Basketball', townDay(3));
// Girls hockey: six games played, all 3 days ago at 7 PM, none to come. "Played B" twice.
for (const [id, letter] of [[301, 'D'], [302, 'C'], [399, 'B'], [303, 'A'], [304, 'E'], [300, 'B']]) {
  await game(E(id), `Played ${letter}`, 'Girls Hockey', townDay(-3));
}
// One concert of two activities.
await db.query(
  `insert into public.club_events (id, status, title, event_date, start_time, activity_name, activity_team)
   values ($1, 'approved', 'Winter concert', $2, '7 PM', 'Band/Choir', 'tie-high')`, [E(401), townDay(5)]);
// A second Event of two activities at one place in the list, the other way round: Art Club goes in before Yearbook
// and has the lower id. Whichever of the two a read met first, one of the two Events was named by the wrong one.
const [ART, YEARBOOK] = [A(7), A(8)];
await db.exec(`insert into public.team_activities (id, team_id, name, kind, sort) values
  ('${ART}', 'tie-high', 'Art Club', 'club', 7), ('${YEARBOOK}', 'tie-high', 'Yearbook', 'club', 7)`);
await db.query(
  `insert into public.club_events (id, status, title, event_date, start_time, activity_name, activity_team)
   values ($1, 'approved', 'Open studio', $2, '7 PM', 'Yearbook/Art Club', 'tie-high')`, [E(402), townDay(5)]);
// Wrestling: one meet the league lists, and three Events on its day that name no meet. "at A gym" twice (the higher id
// goes in first), "at B gym" between them.
const WRESTLING = A(6);
await db.query(`insert into public.team_activities (id, team_id, name, kind, sort) values ($1, 'tie-high', 'Wrestling', 'sport', 6)`,
  [WRESTLING]);
await db.query(`insert into public.team_seasons (team_id, activity_id, season, games, scoring, live, source_url)
  values ('tie-high', $1, '2026-27', $2, 'points', false, 'x')`, [WRESTLING, JSON.stringify([
  { kind: 'meet', date: townDay(7), name: 'Tie Invite', round: null, place: null, of: null, score: null, check: 'coming', time: '9 AM' }])]);
for (const [id, gym] of [[503, 'A'], [501, 'B'], [502, 'A']]) {
  await db.query(
    `insert into public.club_events (id, status, title, event_date, start_time, sport, activity_team)
     values ($1, 'approved', $2, $3, '9 AM', 'Wrestling', 'tie-high')`, [E(id), `Wrestling at ${gym} gym`, townDay(7)]);
}
// A start time is text ("9 AM"), and as text "10 AM" and "1 PM" come before it. Each read orders by the time it says
// (private.start_minutes; BP app fast-reads 10): six games on one day to come, and six on one day played, added out
// of order, so the one a list of five leaves out is told by the time too.
const [LACROSSE, SOFTBALL] = [A(9), '00000000-0000-0000-0000-0000000008b1'];
const clock = ['8 AM', '9 AM', '10 AM', '11:30 AM', '12 PM', '1 PM'];
await db.exec(`
  insert into public.teams (id, name, short_name, local, school_name) values
    ('clock-high', 'Clock High', 'Clock High', true, 'Clock High School');
  insert into public.team_activities (id, team_id, name, kind, sort) values
    ('${LACROSSE}', 'clock-high', 'Lacrosse - Girls', 'sport', 1), ('${SOFTBALL}', 'clock-high', 'Softball', 'sport', 2)`);
for (const time of ['10 AM', '1 PM', '8 AM', '12 PM', '9 AM', '11:30 AM']) {
  for (const [sport, day] of [['Girls Lacrosse', 4], ['Softball', -4]]) {
    await db.query(
      `insert into public.club_events (status, title, event_date, start_time, sport, team_ids)
       values ('approved', 'Clock High vs Away', $1, $2, $3, '{clock-high,tie-away}')`, [townDay(day), time, sport]);
  }
}
const { rows: [clockHigh] } = await db.query(`select uuid from public.teams where id = 'clock-high'`);
const { rows: [school] } = await db.query(`select uuid from public.teams where id = 'tie-high'`);

const girlsInOrder = [E(1), E(900), ...Array.from({ length: 20 }, (_, i) => E(100 + 19 - i))]; // 01, 01, 02 … 21
const titled = (rows) => rows.map((r) => `${r.title} ${r.id.slice(-3)}`);
const want = (ids, titles) => ids.map((id, i) => `${titles[i]} ${id.slice(-3)}`);
const girlsTitles = [1, 1, ...Array.from({ length: 20 }, (_, i) => i + 2)].map(girls);

test("a school's page names an activity's next Event by title, then id, when two share its day, time and level", async () => {
  const [{ p }] = await as(null, 'select public.team_page($1) p', [school.uuid]);
  const next = (id) => p.activities.find((a) => a.id === id).next;
  assert.deepEqual(next(GIRLS), { id: E(1), title: girls(1), date: townDay(3), time: '7 PM' },
    'the first title of the 22, and of its two the lower id');
  assert.equal(next(BOYS).title, 'Tie High Boys Basketball vs Away', 'varsity before JV, as before');
});

test("an activity's Events that share a day and a time come by title, then id, and the 20 kept are the first of them", async () => {
  const [{ e }] = await as(null, 'select public.activity_events($1) e', [GIRLS]);
  assert.deepEqual(titled(e), want(girlsInOrder.slice(0, 20), girlsTitles), '20 of the 22: "vs Away 20" and "21" are cut');
  const [{ e: boys }] = await as(null, 'select public.activity_events($1) e', [BOYS]);
  assert.deepEqual(titled(boys), ['Tie High Boys Basketball vs Away 202', 'Tie High Boys Basketball vs Away · JV 201'],
    'a game before its JV twin');
});

test("an activity's games that share a day and a time come by title, then id, to come and played, and the 5 kept are the first", async () => {
  const [{ g }] = await as(null, 'select public.activity_games($1) g', [GIRLS]);
  assert.deepEqual(titled(g), want(girlsInOrder.slice(0, 5), girlsTitles), 'the next 5 of the 22 to come');
  const [{ g: played }] = await as(null, 'select public.activity_games($1) g', [HOCKEY]);
  assert.deepEqual(titled(played), ['Played A 303', 'Played B 300', 'Played B 399', 'Played C 302', 'Played D 301'],
    '5 of the 6 played: "Played E" is cut');
});

test("a school's feed names an Event of two activities at one place in the school's list by the activity's name, then id", async () => {
  const [{ f }] = await as(null, 'select public.school_feed($1) f', [school.uuid]);
  const concert = f.coming.find((c) => c.id === E(401));
  // A school has one activity of a name (the table's key), so the id after the name never decides here.
  assert.equal(concert.activity, BAND, 'Band before Choir, though Choir went in first and has the lower id');
});

// The same rule for what fast-reads 08 left out (its fix pass): the rest of a school's page, and a Team page's season.
test("a school's page lists Events that share a day, a time and a place in the list by title, then id", async () => {
  const [{ p }] = await as(null, 'select public.team_page($1) p', [school.uuid]);
  assert.deepEqual(p.events.map((e) => e.id),
    [...girlsInOrder, E(202), E(201), E(401), E(402), E(502), E(503), E(501)],
    'the 22 girls games by title then id, the boys game before its JV twin, the concert, the studio, then wrestling: A, A, B');
});

test("a school's page keeps the first 5 games by title, then id, when more share the day and the time", async () => {
  const [{ p }] = await as(null, 'select public.team_page($1) p', [school.uuid]);
  assert.deepEqual(p.games.map((g) => g.id), [E(202), E(201), ...girlsInOrder.slice(0, 3)],
    'the boys game, its JV twin, then girls "vs Away 01" twice (the lower id first) and "02"');
});

test("a school's page names an Event of two activities at one place in the list by the activity's name, then id", async () => {
  const [{ p }] = await as(null, 'select public.team_page($1) p', [school.uuid]);
  const named = (id) => p.events.find((e) => e.id === id).activity;
  assert.deepEqual([named(E(401)), named(E(402))], [BAND, ART],
    'Band before Choir, as the school feed names it, and Art Club before Yearbook');
});

test("a Team page's season names the next game by title, then id, when two share its day and time", async () => {
  const [{ s }] = await as(null, 'select public.team_season($1) s', [GIRLS]);
  assert.equal(s.next.id, E(1), 'the first title of the 22, and of its two the lower id');
});

test("a Team page's schedule lists games that share a day and a time by title, then id", async () => {
  const [{ s }] = await as(null, 'select public.team_season($1) s', [GIRLS]);
  assert.deepEqual(s.schedule.map((r) => r.id), girlsInOrder);
});

test("a Team page's meet takes the Event first by title, then id, when several on its day name no meet", async () => {
  const [{ s }] = await as(null, 'select public.team_season($1) s', [WRESTLING]);
  assert.deepEqual(s.schedule.map((r) => [r.kind, r.name, r.id]), [['meet', 'Tie Invite', E(502)]],
    '"at A gym" before "at B gym", and of the two "at A gym" the lower id');
});

test("a school's page, a Team page's season and Search name the day's earliest game as next, not the first as text", async () => {
  const [{ p }] = await as(null, 'select public.team_page($1) p', [clockHigh.uuid]);
  assert.equal(p.activities.find((a) => a.id === LACROSSE).next.time, '8 AM');
  assert.deepEqual(p.games.map((g) => g.time), clock.slice(0, 5));
  assert.deepEqual(p.events.map((e) => e.time), clock);
  const [{ s }] = await as(null, 'select public.team_season($1) s', [LACROSSE]);
  assert.equal(s.next.time, '8 AM');
  // The day and time under the activity in Search.
  const [{ n }] = await as(null, `select public.activities_next('{clock-high}') n`);
  assert.equal(n.find((x) => x.id === LACROSSE).time, '8 AM');
});

test("an activity's games and Events of one day come by the time they say, and the 5 kept are the first, or the last played", async () => {
  const times = async (activity) => (await as(null, 'select public.activity_games($1) g', [activity]))[0].g.map((c) => c.start_time);
  assert.deepEqual(await times(LACROSSE), clock.slice(0, 5));
  assert.deepEqual(await times(SOFTBALL), clock.slice(1).reverse());
  const [{ e }] = await as(null, 'select public.activity_events($1) e', [LACROSSE]);
  assert.deepEqual(e.map((x) => x.time), clock);
});
