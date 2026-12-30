// An activity's games, an activity's Events and a day's games in a Town of 4,000 Events (BP app
// docs/plans/fast-reads, ticket 07): activity_games, activity_events and get_day_games look each activity's Events up
// in the kept pairs, and none works out again which Events are whose. Run: `npm test` here.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';
import { signedIn } from './as.mjs';
import { townDay } from './town_day.mjs';
import { inYardsticks } from './yardstick.mjs';

const db = await realDatabase();
const as = signedIn(db);
const FAN = '00000000-0000-0000-0000-0000000007a1';

// The Town as the live database had it on 2026-12-30 (fast-reads 01's): about 4,000 Events, 2,300 of them games
// between 20 schools with 27 activities each. The days go round every 119 and the sports every 12, so a day holds
// every sport and an activity's games fall on days of their own.
const activities = ['Basketball - Boys', 'Basketball - Girls', 'Hockey - Boys', 'Hockey - Girls', 'Soccer - Boys',
  'Soccer - Girls', 'Tennis - Boys', 'Tennis - Girls', 'Golf - Boys', 'Golf - Girls', 'Swim & Dive - Boys',
  'Swim & Dive - Girls', 'Track & Field - Boys', 'Track & Field - Girls', 'Cross Country - Boys',
  'Cross Country - Girls', 'Football', 'Volleyball', 'Baseball', 'Softball', 'Wrestling', 'Gymnastics', 'Robotics',
  'Speech', 'Knowledge Bowl', 'Band', 'Choir'];
const sports = ['Girls Basketball', 'Boys Hockey', 'Girls Hockey', 'Boys Soccer', 'Girls Soccer', 'Football',
  'Volleyball', 'Baseball', 'Softball', 'Wrestling', 'Boys Tennis', 'Girls Golf'];
await db.query(`insert into public.teams (id, name, short_name, local, school_name)
  select 'many-' || g, 'Many ' || g, 'Many ' || g, true, 'Many ' || g || ' High School' from generate_series(1, 20) g`);
await db.query(`insert into public.team_activities (team_id, name, kind, sort)
  select 'many-' || g, n.name, 'sport', n.sort from generate_series(1, 20) g, unnest($1::text[]) with ordinality n(name, sort)`,
  [activities]);
await db.query(`
  insert into public.club_events (status, title, event_date, start_time, source_name, sport, team_ids, activity_name,
                                  activity_team, interests, interests_tagged_at, importance)
  select 'approved', 'Event ' || g, (now() at time zone 'America/Chicago')::date + (g % 119) - 30, (g % 12 + 1) || ' PM',
         'Host ' || (g % 40),
         case when g % 7 < 4 then ($1::text[])[g % 12 + 1] end,
         case when g % 7 < 4 then array['many-' || (g % 20 + 1), 'many-' || ((g % 20 + 1 + g / 20 % 19) % 20 + 1)] end,
         -- One Event in 7 is an activity's own: a concert, a banquet, a club's meeting.
         case when g % 7 = 4 then ($2::text[])[g / 7 % 27 + 1] end,
         case when g % 7 = 4 then 'many-' || (g % 20 + 1) end,
         case when g % 7 < 4 then array['watch_sports', 'high_school'] else '{}' end, now(), 3
  from generate_series(1, 4000) g`, [sports, activities]);
// A day of its own, far past the Town's last, for the order a starred activity gives a day's games.
const DAY = townDay(200);
await db.query(`
  insert into public.club_events (status, title, event_date, start_time, source_name, sport, team_ids, interests,
                                  interests_tagged_at, importance)
  values ('approved', 'Starred, late', $1, '8 PM', 'Host 1', 'Girls Basketball', '{many-1,many-5}', '{watch_sports,high_school}', now(), 3),
         ('approved', 'Same school, another sport', $1, '5 PM', 'Host 1', 'Volleyball', '{many-1,many-6}', '{watch_sports,high_school}', now(), 3),
         ('approved', 'Other schools, early', $1, '4 PM', 'Host 1', 'Boys Hockey', '{many-3,many-4}', '{watch_sports,high_school}', now(), 3)`,
  [DAY]);
await people(db, FAN);
await db.query(`insert into public.town_profiles (user_id) values ($1)`, [FAN]);
// launch-ready 37's reader: 25 of one school's 27 activities, each starred, and no school followed whole. Volleyball
// and Football are the two left out.
await db.query(`insert into public.town_follows (follower_id, target_type, target_id)
  select $1, 'activity', a.id from public.team_activities a
  where a.team_id = 'many-1' and a.name not in ('Volleyball', 'Football')`, [FAN]);
await db.exec('analyze');
const activity = async (name) => (await db.query(
  `select id from public.team_activities where team_id = 'many-1' and name = $1`, [name])).rows[0].id;
const basketball = await activity('Basketball - Girls');
// What each read must hold, read from the Events themselves: every game here is one of its two schools' activities.
const mine = `e.status = 'approved' and e.cancelled_at is null and e.team_ids @> '{many-1}'`;
const TODAY = `(now() at time zone 'America/Chicago')::date`;
const whens = (rows) => rows.map((r) => `${r.date} ${r.time}`);

// fast-reads 08 lists every function that may still ask the check; until it lands this holds these three.
test("none of an activity's games, an activity's Events and a day's games asks the slow check", async () => {
  const { rows } = await db.query(
    `select p.proname from pg_proc p
     where p.pronamespace = 'public'::regnamespace and p.proname in ('activity_games', 'activity_events', 'get_day_games')
       and p.prosrc like '%activity_has_event%' order by 1`);
  assert.deepEqual(rows.map((r) => r.proname), [], 'read the kept pairs and not the check');
});

// No story held this before: day_games.test.mjs follows whole schools only.
test("a starred activity's game comes first in a day's games; its school's other games keep their place", async () => {
  const titles = async (who) =>
    (await as(who, 'select card from public.get_day_games($1::date)', [DAY])).map((r) => r.card.title);
  assert.deepEqual(await titles(null), ['Other schools, early', 'Same school, another sport', 'Starred, late'],
    'signed out: by start time');
  assert.deepEqual(await titles(FAN), ['Starred, late', 'Other schools, early', 'Same school, another sport'],
    'Girls Basketball is starred and Volleyball is not');
});

// A starred program's tab on the Friends tab reads its games. activity_games asked activity_has_event of every Event
// in the Town to keep one activity's: 10.72 to 11.19 yardsticks (279 to 324 ms against 26 to 29 alone, M4 Air,
// 2026-12-30). From the kept pairs 0.28 to 0.32 (8 ms against 26); what is left is the five cards.
const GAMES_YARDSTICKS = 2;

test("an activity's games are read in under 2 yardsticks with 4,000 Events in the Town", async () => {
  const games = async () => (await as(null, 'select public.activity_games($1) g', [basketball]))[0].g;
  const got = await games(); // warm up, and the answer
  const { rows: all } = await db.query(
    `select e.event_date::text as date, e.start_time as time, e.event_date >= ${TODAY} as coming
     from public.club_events e where ${mine} and e.sport = 'Girls Basketball'
     order by e.event_date, e.start_time`);
  const coming = all.filter((r) => r.coming), past = all.filter((r) => !r.coming).reverse();
  assert.ok(coming.length > 5 && past.length > 0, `${coming.length} games to come, ${past.length} played`);
  assert.deepEqual(whens(got.map((c) => ({ date: c.event_date, time: c.start_time }))), whens(coming.slice(0, 5)),
    "the school's next five girls basketball games, soonest first, and no other activity's");
  assert.ok(got.every((c) => c.game && c.game.teams.some((t) => t.short === 'Many 1')), 'each a game card of the school');
  const t = await inYardsticks(db, games);
  console.log(`  activity_games, 4,000 Events: ${t.ms.toFixed(1)} ms, yardstick ${t.yard.toFixed(1)} ms, ` +
              `${t.ratio.toFixed(2)} yardsticks; ${got.length} cards of ${all.length} games`);
  assert.ok(t.ratio < GAMES_YARDSTICKS, `median ${t.ratio.toFixed(2)} yardsticks (${t.ms.toFixed(1)} ms against ` +
            `${t.yard.toFixed(1)} ms), budget ${GAMES_YARDSTICKS}`);
});

// An activity's row on its school's page opens its Events to come. activity_events asked the check of every approved
// Event to come in the Town: 3.40 to 3.48 yardsticks (86 to 88 ms against 25). From the kept pairs 0.03 to 0.05 (1 ms).
const EVENTS_YARDSTICKS = 1;

test("an activity's Events to come are read in under 1 yardstick with 4,000 Events in the Town", async () => {
  const events = async () => (await as(null, 'select public.activity_events($1) e', [basketball]))[0].e;
  const got = await events(); // warm up, and the answer
  // Its games and its own Events (a banquet, a meeting), named for the activity at its school.
  const { rows: all } = await db.query(
    `select e.id, e.event_date::text as date, e.start_time as time, e.sport is null as own
     from public.club_events e
     where e.status = 'approved' and e.cancelled_at is null and e.event_date >= ${TODAY}
       and ((e.team_ids @> '{many-1}' and e.sport = 'Girls Basketball')
            or (e.activity_team = 'many-1' and e.activity_name = 'Basketball - Girls'))
     order by e.event_date, e.start_time`);
  assert.ok(all.length > 20 && all.some((r) => r.own), `${all.length} Events to come, ${all.filter((r) => r.own).length} its own`);
  assert.deepEqual(whens(got), whens(all.slice(0, 20)), "the activity's next 20 Events, soonest first");
  assert.ok(got.every((e) => all.some((r) => r.id === e.id)), "and no other activity's");
  const t = await inYardsticks(db, events);
  console.log(`  activity_events, 4,000 Events: ${t.ms.toFixed(1)} ms, yardstick ${t.yard.toFixed(1)} ms, ` +
              `${t.ratio.toFixed(2)} yardsticks; ${got.length} rows of ${all.length} Events to come`);
  assert.ok(t.ratio < EVENTS_YARDSTICKS, `median ${t.ratio.toFixed(2)} yardsticks (${t.ms.toFixed(1)} ms against ` +
            `${t.yard.toFixed(1)} ms), budget ${EVENTS_YARDSTICKS}`);
});

// Search's Sports page reads the day's games. To put a followed game first, get_day_games asked the check of every
// activity its reader stars for every game of the day, likely or not: 34 games by 25 activities here, 4.77 to 4.86
// yardsticks (122 to 131 ms against 25 to 27). From the kept pairs 0.88 to 0.98 (24 to 27 ms against 27); what is left
// is who may see each game and the 34 cards.
const DAY_YARDSTICKS = 2;

test("a day's games for a reader who stars 25 school activities are read in under 2 yardsticks", async () => {
  const day = () => as(FAN, 'select card, level from public.get_day_games()');
  const got = await day(); // warm up, and the answer
  const { rows: all } = await db.query(
    `select e.start_time, e.team_ids @> '{many-1}' and e.sport not in ('Volleyball', 'Football') as starred
     from public.club_events e where e.event_date = ${TODAY} and e.sport is not null`);
  const hour = (t) => Number(t.split(' ')[0]) % 12;
  const order = (rows) => rows.map((r) => `${r.starred ? 'starred' : 'other'} ${r.start_time}`);
  assert.ok(all.length >= 15 && all.some((r) => r.starred), `${all.length} games today, ${all.filter((r) => r.starred).length} of a starred activity`);
  assert.deepEqual(
    order(got.map((r) => ({ start_time: r.card.start_time,
                            starred: r.card.game.teams.some((t) => t.short === 'Many 1') && !['Volleyball', 'Football'].includes(r.card.game.sport) }))),
    order(all.sort((a, b) => b.starred - a.starred || hour(a.start_time) - hour(b.start_time))),
    "every game of the day, a starred activity's first, then by start time");
  const t = await inYardsticks(db, day);
  console.log(`  get_day_games, starring 25 activities: ${t.ms.toFixed(1)} ms, yardstick ${t.yard.toFixed(1)} ms, ` +
              `${t.ratio.toFixed(2)} yardsticks; ${got.length} games`);
  assert.ok(t.ratio < DAY_YARDSTICKS, `median ${t.ratio.toFixed(2)} yardsticks (${t.ms.toFixed(1)} ms against ` +
            `${t.yard.toFixed(1)} ms), budget ${DAY_YARDSTICKS}`);
});
