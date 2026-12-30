// Following many school activities costs the Town feed no time (BP app docs/plans/fast-reads, ticket 03): which
// Events are an activity's is looked up in the kept pairs, not worked out again for each Event on each read.
// Run: `npm test` here.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';
import { YARDSTICK } from './yardstick.mjs';

const db = await realDatabase();

const NOW = `('2026-10-08 12:00'::timestamp at time zone 'America/Chicago')`;
const FAN = '00000000-0000-0000-0000-00000000004b';
const NOBODY = '00000000-0000-0000-0000-00000000004c';

// The Town as the live database had it on 2026-12-30: about 4,000 Events, 2,300 of them games between 20 schools
// with 27 activities each. Every game is Big, so a reader who follows nothing reads the same Events as one who
// follows 45 activities (game-card 38): the two times differ only by what following costs.
async function fourThousand() {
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
    insert into public.club_events (status, title, event_date, start_time, source_name, sport, team_ids, importance,
                                    created_at, location, description)
    select 'approved', 'Event ' || g, date '2026-10-08' + (g % 120) - 30, (g % 12 + 1) || ' PM', 'Host ' || (g % 40),
           case when g % 7 < 4 then ($1::text[])[g % 12 + 1] end,
           case when g % 7 < 4 then array['many-' || (g % 20 + 1), 'many-' || ((g % 20 + 1 + g / 20 % 19) % 20 + 1)] end,
           case when g % 7 < 4 then 4 end,
           timestamptz '2026-09-01 12:00-05', 'Town hall', 'A neighbourly afternoon, open to everyone in town.'
    from generate_series(1, 4000) g`, [sports]);
  await db.query('insert into auth.users (id) values ($1), ($2) on conflict do nothing', [FAN, NOBODY]);
  await db.query(`insert into public.town_profiles (user_id) values ($1), ($2)`, [FAN, NOBODY]);
  // town-feed 67's case, 45 activities: every one of a school's 27 and 18 of another's, each starred.
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id)
    select $1, 'activity', a.id from public.team_activities a
    where a.team_id = 'many-1' or (a.team_id = 'many-2' and a.sort <= 18)`, [FAN]);
  await db.exec('analyze');
}

// Live, 2026-11-13: a neighbour whose follows came to 45 activities had the check asked 63,945 times a read, 16 s,
// and their feed stopped for two days (town-feed 67). That fix asked it of fewer pairs; this one asks it of none.
// Nine rounds, each a yardstick and then both readers back to back (who goes first swaps). The fastest of each is
// kept, since a busy machine only ever adds time; what following costs is the two fastest reads apart, in the
// fastest yardstick.
// The feed as it was and this one, side by side in one database on a quiet M4 Air (2026-12-30): following 45 cost 3.2
// yardsticks before (16.25 against 13.03) and 0.2 after (12.75 against 12.57). This story cannot tell those two
// apart, and it did not fail on the feed as it was: alone at a load of 6 to 10 it read 4.27 and 2.75 on that feed and
// 2.46 and -1.86 on this one, and beside a full `npm test` -2.28 and -7.49. The bar is 20: more than twice the
// widest of those swings. What it fails on: a feed that asks the check of every followed activity for every Event, as
// before town-feed 67, reads 449 more (16.3 s a read).
const FOLLOWING_YARDSTICKS = 20;
test('following 45 school activities costs the Town feed under 20 yardsticks more than following nothing', async () => {
  await fourThousand();
  const read = async (who) => {
    await db.exec(`reset role; set role authenticated; set request.jwt.claim.sub = '${who}'`);
    const t0 = performance.now();
    const { rows } = await db.query(`select reason, reason_name from public.get_town_feed(${NOW})`);
    return { ms: performance.now() - t0, rows };
  };
  const fastest = (xs) => Math.min(...xs);
  try {
    const plain = (await read(NOBODY)).rows; // warm up, and the answers
    const mine = (await read(FAN)).rows;
    const rounds = [];
    for (let i = 0; i < 9; i++) {
      const t0 = performance.now();
      await db.query(YARDSTICK);
      const yard = performance.now() - t0;
      const first = await read(i % 2 ? FAN : NOBODY);
      const second = await read(i % 2 ? NOBODY : FAN);
      rounds.push({ yard, fan: (i % 2 ? first : second).ms, nobody: (i % 2 ? second : first).ms });
    }
    const yard = fastest(rounds.map((r) => r.yard));
    const fan = fastest(rounds.map((r) => r.fan));
    const nobody = fastest(rounds.map((r) => r.nobody));
    const more = (fan - nobody) / yard;
    console.log(`  get_town_feed following 45 activities: fastest ${fan.toFixed(1)} ms, ${(fan / yard).toFixed(2)} yardsticks; ` +
                `following nothing ${nobody.toFixed(1)} ms, ${(nobody / yard).toFixed(2)} yardsticks; yardstick ` +
                `${yard.toFixed(1)} ms; ${more.toFixed(2)} yardsticks more`);
    // The same Events for both, and the follower's are named for what they follow.
    assert.equal(mine.length, plain.length, 'both read the same Events');
    assert.equal(plain.filter((r) => r.reason === 'follow').length, 0);
    const followed = mine.filter((r) => r.reason === 'follow');
    assert.ok(followed.length > 20, `${followed.length} Events lifted by the follows`);
    assert.ok(followed.every((r) => /^Many [12] /.test(r.reason_name)), 'each named for a starred activity');
    assert.ok(more < FOLLOWING_YARDSTICKS, `${more.toFixed(2)} yardsticks more than following nothing, budget ${FOLLOWING_YARDSTICKS}`);
  } finally {
    await db.exec('reset role; reset request.jwt.claim.sub');
  }
});
