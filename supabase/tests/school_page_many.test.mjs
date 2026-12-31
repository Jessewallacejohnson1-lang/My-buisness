// A school's page and each activity's next Event in a Town of 4,000 Events (BP app docs/plans/fast-reads, ticket 05):
// both look each activity's Events up in the kept pairs, and neither works out again which Events are whose.
// Run: `npm test` here.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';
import { townDay } from './town_day.mjs';
import { inYardsticks } from './yardstick.mjs';

const db = await realDatabase();

// The Town as the live database had it on 2026-12-30: about 4,000 Events, 2,300 of them games between 20 schools
// with 27 activities each (540; live had 537), and one team's 21 games to come, one a day at 7 PM from tomorrow.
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
  insert into public.club_events (status, title, event_date, start_time, source_name, sport, team_ids)
  select 'approved', 'Event ' || g, (now() at time zone 'America/Chicago')::date + (g % 120) - 30, (g % 12 + 1) || ' PM',
         'Host ' || (g % 40),
         case when g % 7 < 4 then ($1::text[])[g % 12 + 1] end,
         case when g % 7 < 4 then array['many-' || (g % 20 + 1), 'many-' || ((g % 20 + 1 + g / 20 % 19) % 20 + 1)] end
  from generate_series(1, 4000) g`, [sports]);
await db.exec(`
  insert into public.club_events (status, title, event_date, start_time, sport, team_ids)
  select 'approved', 'Boys Basketball', (now() at time zone 'America/Chicago')::date + g, '7 PM', 'Boys Basketball',
         array['many-1', 'many-' || (g % 19 + 2)]
  from generate_series(1, 21) g;
  analyze;`);
const { rows: [school] } = await db.query(`select uuid from public.teams where id = 'many-1'`);
const { rows: mine } = await db.query(`select id, name from public.team_activities where team_id = 'many-1'`);
const activity = (name) => mine.find((a) => a.name === name).id;

// The copy behind activities_next is rebuilt every 5 minutes for every local school at once. That build took 1,175 ms
// on the live database (2026-12-30): it put each Event's name through sport_base again, paired each of the 537
// activities with its school's Events to come, and asked activity_has_event of them in turn. Here that read 22 to 33
// yardsticks (580 ms against 26 alone, M4 Air, 2026-12-30); from the kept pairs 0.7 to 0.9 (20 ms against 26).
const BUILD_YARDSTICKS = 5;

test("each activity's next Event is built for every school in under 5 yardsticks with 4,000 Events in the Town", async () => {
  const build = async () => (await db.query(
    'select private.activities_next_build(array(select id from public.teams where local)) b')).rows[0].b;
  const b = await build(); // warm up
  assert.deepEqual(b.find((r) => r.id === activity('Basketball - Boys')),
                   { id: activity('Basketball - Boys'), date: townDay(1), time: '7 PM' }, "tomorrow's game, the first of its 21");
  assert.equal(b.find((r) => r.id === activity('Robotics')), undefined, 'none coming: left out');
  const { ms, yard, ratio } = await inYardsticks(db, build);
  console.log(`  activities_next_build with 4,000 Events: median ${ms.toFixed(1)} ms, yardstick ${yard.toFixed(1)} ms, ` +
              `${ratio.toFixed(2)} yardsticks`);
  assert.ok(ratio < BUILD_YARDSTICKS, `median ${ratio.toFixed(2)} yardsticks (${ms.toFixed(1)} ms against ` +
            `${yard.toFixed(1)} ms), budget ${BUILD_YARDSTICKS}`);
});

// A signed-out neighbour's school page stopped at 3 s before school-search 06 (2026-11-13): team_page asked
// activity_has_event of every activity with every Event to come, which reads 158 yardsticks here (9.4 s). Asked only
// of the likely pairs, as that ticket left it, 1.4 to 2.5 (36 ms against 26 alone); from the kept pairs 0.1 to 0.15
// (4 ms against 27).
const PAGE_YARDSTICKS = 1;

test("a school's page is read in under 1 yardstick with 4,000 Events in the Town", async () => {
  const page = async () => (await db.query('select public.team_page($1) p', [school.uuid])).rows[0].p;
  await db.exec('set role anon'); // signed out, the read that stopped at 3 s
  try {
    const p = await page(); // warm up
    assert.equal(p.activities.length, 27);
    const boys = p.activities.find((a) => a.name === 'Basketball - Boys');
    assert.deepEqual([boys.next.title, boys.next.date, boys.next.time], ['Boys Basketball', townDay(1), '7 PM']);
    assert.equal(p.activities.find((a) => a.name === 'Robotics').next, null);
    const { ms, yard, ratio } = await inYardsticks(db, page);
    console.log(`  team_page with 4,000 Events: median ${ms.toFixed(1)} ms, yardstick ${yard.toFixed(1)} ms, ` +
                `${ratio.toFixed(2)} yardsticks`);
    assert.ok(ratio < PAGE_YARDSTICKS, `median ${ratio.toFixed(2)} yardsticks (${ms.toFixed(1)} ms against ` +
              `${yard.toFixed(1)} ms), budget ${PAGE_YARDSTICKS}`);
  } finally {
    await db.exec('reset role');
  }
});
