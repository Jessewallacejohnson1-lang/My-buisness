// Each activity's Events are worked out once and kept (BP app docs/plans/fast-reads, ticket 01): a read looks the
// pairs up and never asks activity_has_event of every Event in the Town. Run: `npm test` here.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';
import { inYardsticks } from './yardstick.mjs';

const db = await realDatabase();

// A Team page's season read 2.2 s on the live database with 4,023 Events (2026-12-30): activity_has_event ran on
// every one to keep a team's 21. From the kept pairs it reads 0.6 yardsticks here (15.5 ms against 25.6, M4 Air,
// 2026-12-30); asking every Event again read 8.0 (207.4 ms against 25.8).
const SEASON_YARDSTICKS = 2;

// The Town as the live database had it: about 4,000 Events, 2,300 of them games between 20 schools with 27
// activities each, and one team's 21 games to come.
async function fourThousand() {
  const activities = ['Basketball - Boys', 'Basketball - Girls', 'Hockey - Boys', 'Hockey - Girls', 'Soccer - Boys',
    'Soccer - Girls', 'Tennis - Boys', 'Tennis - Girls', 'Golf - Boys', 'Golf - Girls', 'Swim & Dive - Boys',
    'Swim & Dive - Girls', 'Track & Field - Boys', 'Track & Field - Girls', 'Cross Country - Boys',
    'Cross Country - Girls', 'Football', 'Volleyball', 'Baseball', 'Softball', 'Wrestling', 'Gymnastics', 'Robotics',
    'Speech', 'Knowledge Bowl', 'Band', 'Choir'];
  const sports = ['Girls Basketball', 'Boys Hockey', 'Girls Hockey', 'Boys Soccer', 'Girls Soccer', 'Football',
    'Volleyball', 'Baseball', 'Softball', 'Wrestling', 'Boys Tennis', 'Girls Golf'];
  await db.query(`insert into public.teams (id, name, short_name, local, school_name)
    select 'speed-' || g, 'Speed ' || g, 'Speed ' || g, true, 'Speed ' || g || ' High School' from generate_series(1, 20) g`);
  await db.query(`insert into public.team_activities (team_id, name, kind, sort)
    select 'speed-' || g, n.name, 'sport', n.sort from generate_series(1, 20) g, unnest($1::text[]) with ordinality n(name, sort)`,
    [activities]);
  await db.query(`
    insert into public.club_events (status, title, event_date, start_time, source_name, sport, team_ids)
    select 'approved', 'Event ' || g, (now() at time zone 'America/Chicago')::date + (g % 120) - 30, (g % 12 + 1) || ' PM',
           'Host ' || (g % 40),
           case when g % 7 < 4 then ($1::text[])[g % 12 + 1] end,
           case when g % 7 < 4 then array['speed-' || (g % 20 + 1), 'speed-' || ((g % 20 + 1 + g / 20 % 19) % 20 + 1)] end
    from generate_series(1, 4000) g`, [sports]);
  await db.exec(`
    insert into public.club_events (status, title, event_date, start_time, sport, team_ids)
    select 'approved', 'Boys Basketball', (now() at time zone 'America/Chicago')::date + g, '7 PM', 'Boys Basketball',
           array['speed-1', 'speed-' || (g % 19 + 2)]
    from generate_series(1, 21) g;
    analyze;`);
  const { rows: [{ id }] } = await db.query(`select id from public.team_activities
                                             where team_id = 'speed-1' and name = 'Basketball - Boys'`);
  return id;
}

test('a Team page\'s season is read in under 2 yardsticks with 4,000 Events in the Town', async () => {
  const team = await fourThousand();
  const season = async () => (await db.query('select public.team_season($1) p', [team])).rows[0].p;
  await db.exec('set role anon'); // signed out, the read that failed at 3 s
  try {
    const p = await season(); // warm up
    assert.equal(p.schedule.length, 21, 'its 21 games, each a row of the schedule');
    assert.equal(p.next.other.name, 'Speed 3');
    const { ms, yard, ratio } = await inYardsticks(db, season);
    console.log(`  team_season with 4,000 Events: median ${ms.toFixed(1)} ms, yardstick ${yard.toFixed(1)} ms, ` +
                `${ratio.toFixed(2)} yardsticks`);
    assert.ok(ratio < SEASON_YARDSTICKS, `median ${ratio.toFixed(2)} yardsticks (${ms.toFixed(1)} ms against ` +
              `${yard.toFixed(1)} ms), budget ${SEASON_YARDSTICKS}`);
  } finally {
    await db.exec('reset role');
  }
});
