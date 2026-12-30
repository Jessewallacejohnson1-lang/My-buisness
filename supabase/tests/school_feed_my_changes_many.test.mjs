// A school's feed and "what changed for me" in a Town of 4,000 Events (BP app docs/plans/fast-reads, ticket 06):
// both look each activity's Events up in the kept pairs, and neither works out again which Events are whose.
// Run: `npm test` here.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';
import { signedIn } from './as.mjs';
import { inYardsticks } from './yardstick.mjs';

const db = await realDatabase();
const as = signedIn(db);
const FAN = '00000000-0000-0000-0000-0000000006a1';
const NOBODY = '00000000-0000-0000-0000-0000000006a2';

// The Town as the live database had it on 2026-12-30 (fast-reads 01's): about 4,000 Events, 2,300 of them games
// between 20 schools with 27 activities each. 142 of the games moved or were called off in the last two days: 104
// changed games to come, where live had 116 that day.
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
  insert into public.club_events (status, title, event_date, start_time, source_name, sport, team_ids, moved_at, cancelled_at)
  select 'approved', 'Event ' || g, (now() at time zone 'America/Chicago')::date + (g % 120) - 30, (g % 12 + 1) || ' PM',
         'Host ' || (g % 40),
         case when g % 7 < 4 then ($1::text[])[g % 12 + 1] end,
         case when g % 7 < 4 then array['many-' || (g % 20 + 1), 'many-' || ((g % 20 + 1 + g / 20 % 19) % 20 + 1)] end,
         case when g % 56 = 0 then now() - interval '1 day' end,
         case when g % 56 = 28 then now() - interval '2 days' end
  from generate_series(1, 4000) g`, [sports]);
await people(db, FAN, NOBODY);
await db.query(`insert into public.town_profiles (user_id) values ($1), ($2)`, [FAN, NOBODY]);
// launch-ready 37's case, as fast-reads 04 took it: 25 of one school's 27 activities, each starred.
await db.query(`insert into public.town_follows (follower_id, target_type, target_id)
  select $1, 'activity', a.id from public.team_activities a where a.team_id = 'many-1' and a.sort <= 25`, [FAN]);
await db.exec('analyze');
const { rows: [school] } = await db.query(`select uuid from public.teams where id = 'many-1'`);
// What each read must hold, counted from the Events themselves: every game here is one of its two schools' activities.
const { rows: [town] } = await db.query(`
  select count(*) filter (where changed is not null and event_date >= today)::int as changed,
         count(*) filter (where changed is not null and event_date >= today and mine)::int as changed_mine,
         count(*) filter (where mine and cancelled_at is null and event_date >= today)::int as coming,
         count(*) filter (where mine and cancelled_at is null and event_date < today and event_date >= today - 30)::int as past
  from (select e.*, coalesce(e.cancelled_at, e.moved_at) as changed, e.team_ids @> '{many-1}' as mine,
               (now() at time zone 'America/Chicago')::date as today
        from public.club_events e) e`);

// fast-reads 08 lists every function that may still ask the check; until it lands this holds these two.
test('neither the school feed nor "what changed for me" asks the slow check', async () => {
  const { rows } = await db.query(
    `select p.proname from pg_proc p
     where p.pronamespace = 'public'::regnamespace and p.proname in ('school_feed', 'get_my_changes')
       and p.prosrc like '%activity_has_event%' order by 1`);
  assert.deepEqual(rows.map((r) => r.proname), [], 'read the kept pairs and not the check');
});

// The bell is read on every app open (102 reads on 2026-12-29, 187 ms each in the database). For each changed Event
// to come that names a team, get_my_changes asked activity_has_event of every activity its reader follows, likely or
// not: 104 Events by 25 activities here, 13.1 to 13.6 yardsticks (350 ms against 26 alone, M4 Air, 2026-12-30). From
// the kept pairs 0.63 to 0.67 (17 ms against 26).
const CHANGES_YARDSTICKS = 3;

test('"what changed for me" for a reader who follows 25 school activities reads in under 3 yardsticks', async () => {
  const changes = () => as(FAN, 'select * from public.get_my_changes()');
  const rows = await changes(); // warm up, and the answer
  assert.ok(town.changed > 100, `${town.changed} changed Events to come in the Town`);
  assert.ok(town.changed_mine >= 5, `${town.changed_mine} of them the starred school's games`);
  assert.equal(rows.length, town.changed_mine, "each changed game of the starred school, and no other school's");
  assert.ok(rows.every((r) => /^Many 1 /.test(r.followed) && r.card.game), 'each named by its starred activity');
  assert.deepEqual(await as(NOBODY, 'select * from public.get_my_changes()'), [], 'a reader who follows nothing hears nothing');
  const t = await inYardsticks(db, changes);
  console.log(`  get_my_changes, following 25 activities, ${town.changed} changed Events to come: ${t.ms.toFixed(1)} ms, ` +
              `yardstick ${t.yard.toFixed(1)} ms, ${t.ratio.toFixed(2)} yardsticks; ${rows.length} rows`);
  assert.ok(t.ratio < CHANGES_YARDSTICKS, `median ${t.ratio.toFixed(2)} yardsticks (${t.ms.toFixed(1)} ms against ` +
            `${t.yard.toFixed(1)} ms), budget ${CHANGES_YARDSTICKS}`);
});

// A school's page asks its feed with the first 20 rows as cards (TeamPageModel.firstCards). school-feed 06 had cut
// the check to the likely pairs, so this red is small: 2.17 to 2.21 yardsticks (56 ms against 26) as that ticket left
// it, 0.75 to 0.78 (19 ms against 26) from the kept pairs. About half of what is left is the 20 cards.
const FEED_YARDSTICKS = 1.5;

test("a school's feed, its first 20 rows as cards, is read in under 1.5 yardsticks with 4,000 Events in the Town", async () => {
  const feed = async () => (await as(null, 'select public.school_feed($1, 20) f', [school.uuid]))[0].f;
  const f = await feed(); // warm up, and the answer
  assert.ok(town.coming > 100 && town.past > 30, `${town.coming} games of the school to come, ${town.past} in the 30 days back`);
  assert.deepEqual([f.coming.length, f.past.length], [town.coming, town.past],
    "every game of the school's not called off, from 30 days back on, and no other school's");
  assert.ok([...f.coming, ...f.past].every((c) => c.activity), 'each row with its activity');
  assert.ok(f.coming.slice(0, 20).every((c) => c.title) && f.coming.slice(20).every((c) => !c.title), 'the first 20 as cards');
  const t = await inYardsticks(db, feed);
  console.log(`  school_feed, 20 cards, 4,000 Events: ${t.ms.toFixed(1)} ms, yardstick ${t.yard.toFixed(1)} ms, ` +
              `${t.ratio.toFixed(2)} yardsticks; ${f.coming.length} coming, ${f.past.length} past`);
  assert.ok(t.ratio < FEED_YARDSTICKS, `median ${t.ratio.toFixed(2)} yardsticks (${t.ms.toFixed(1)} ms against ` +
            `${t.yard.toFixed(1)} ms), budget ${FEED_YARDSTICKS}`);
});
