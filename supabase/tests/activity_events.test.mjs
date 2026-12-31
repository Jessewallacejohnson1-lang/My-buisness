// Each activity's Events are worked out once and kept (BP app docs/plans/fast-reads, ticket 01): a read looks the
// pairs up and never asks activity_has_event of every Event in the Town. Run: `npm test` here.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { migrations, realDatabase } from './fixture.mjs';
import { inYardsticks } from './yardstick.mjs';

const db = await realDatabase();

// The kept pairs against the check, which stays the one truth. These stories are the only ones that look at the table.
await db.exec(`
  insert into public.teams (id, name, short_name, local) values
    ('kept-high', 'Kept High', 'Kept High', true), ('kept-east', 'Kept East', 'Kept East', true),
    ('kept-coop', 'Kept Co-op', 'Kept Co-op', true), ('kept-away', 'Kept Away', 'Kept Away', false);
  insert into public.team_activities (team_id, name, kind, sort) values
    ('kept-high', 'Basketball - Boys', 'sport', 1), ('kept-high', 'Basketball - Girls', 'sport', 2),
    ('kept-high', 'Hockey - Girls', 'sport', 3), ('kept-high', 'Robotics', 'club', 4), ('kept-high', 'Speech', 'club', 5),
    ('kept-high', 'Marching Band', 'arts', 6),
    ('kept-east', 'Basketball - Boys', 'sport', 1), ('kept-east', 'Wrestling', 'sport', 2), ('kept-east', 'Choir', 'arts', 3);
`);
const event = async (fields) => (await db.query(
  `insert into public.club_events (status, title, event_date, sport, team_ids, activity_name, activity_team, meet_teams)
   values ('approved', $1, current_date + 7, $2, $3, $4, $5, $6) returning id`,
  [fields.title ?? 'An Event', fields.sport ?? null, fields.team_ids ?? null, fields.activity_name ?? null,
   fields.activity_team ?? null, fields.meet_teams ?? null])).rows[0].id;
const change = (id, set, params = []) => db.query(`update public.club_events set ${set} where id = $1`, [id, ...params]);
// The activities the table keeps for an Event.
const kept = async (id) => (await db.query(
  `select a.team_id || ' ' || a.name as activity from private.activity_events k
   join public.team_activities a on a.id = k.activity_id where k.event_id = $1 order by 1`, [id])).rows.map((r) => r.activity);
// Every activity with every Event, asked of the check itself: each pair the table lacks, and each it holds that the
// check refuses. The check's no is false or null (an activity with no co-op), as a read's `where` takes it.
const wrong = async () => (await db.query(
  `select a.team_id || ' ' || a.name as activity, e.title, case when k.event_id is null then 'missing' else 'extra' end as fault
   from public.team_activities a cross join public.club_events e
   left join private.activity_events k on k.activity_id = a.id and k.event_id = e.id
   where (public.activity_has_event(a, e) is true) <> (k.event_id is not null)`)).rows;
// What a story expects, then the table against the check for every pair.
const keeps = async (id, activities) => {
  assert.deepEqual(await kept(id), activities);
  assert.deepEqual(await wrong(), []);
};

test('an Event added is kept under each activity it belongs to', async () => {
  const game = await event({ sport: 'Boys Basketball', team_ids: ['kept-high', 'kept-east'] });
  await keeps(game, ['kept-east Basketball - Boys', 'kept-high Basketball - Boys']);
  // One that belongs to no activity keeps nothing.
  await keeps(await event({ title: 'Farmers market' }), []);
});

test("an Event whose sport changes moves to the other team's page at once", async () => {
  const game = await event({ sport: 'Boys Basketball', team_ids: ['kept-high', 'kept-away'] });
  await keeps(game, ['kept-high Basketball - Boys']);
  await change(game, `sport = 'Girls Basketball'`);
  await keeps(game, ['kept-high Basketball - Girls']);
});

test('an Event whose teams change leaves the old team and joins the new one', async () => {
  const game = await event({ sport: 'Boys Basketball', team_ids: ['kept-high', 'kept-away'] });
  await change(game, `team_ids = '{kept-away,kept-east}'`);
  await keeps(game, ['kept-east Basketball - Boys']);
});

test('an Event whose activity name changes moves to that activity', async () => {
  const meeting = await event({ activity_name: 'Robotics', activity_team: 'kept-high' });
  await keeps(meeting, ['kept-high Robotics']);
  await change(meeting, `activity_name = 'Speech'`);
  await keeps(meeting, ['kept-high Speech']);
});

test("an Event whose activity's team changes moves to that school", async () => {
  const concert = await event({ activity_name: 'Choir', activity_team: 'kept-high' });
  await keeps(concert, []);
  await change(concert, `activity_team = 'kept-east'`);
  await keeps(concert, ['kept-east Choir']);
});

test("a meet whose teams change is kept under each school the league lists", async () => {
  const meet = await event({ sport: 'Wrestling', activity_team: 'kept-away' });
  await keeps(meet, []);
  await change(meet, `meet_teams = '{kept-east}'`);
  await keeps(meet, ['kept-east Wrestling']);
  await change(meet, 'meet_teams = null');
  await keeps(meet, []);
});

test('an Event deleted leaves every activity', async () => {
  const game = await event({ sport: 'Boys Basketball', team_ids: ['kept-high', 'kept-east'] });
  await db.query('delete from public.club_events where id = $1', [game]);
  await keeps(game, []);
});

test('a new score, photo or time on an Event runs nothing', async () => {
  const game = await event({ sport: 'Boys Basketball', team_ids: ['kept-high', 'kept-away'] });
  // A pair the check refuses, put in by hand: the upkeep would take it out the moment it ran for this Event.
  await db.query(`insert into private.activity_events (activity_id, event_id)
    select id, $1 from public.team_activities where team_id = 'kept-high' and name = 'Speech'`, [game]);
  await change(game, `final_score = '{61,58}', live_score = '{"home":61}', image_url = 'https://x/game.jpg',
                      start_time = '7 PM', event_date = current_date + 8, title = 'Moved a day'`);
  // A write that sets the fields the check reads to what they were (the morning job writes every field) runs nothing too.
  await change(game, 'sport = sport, team_ids = team_ids, activity_name = activity_name, activity_team = activity_team, meet_teams = meet_teams');
  assert.deepEqual(await kept(game), ['kept-high Basketball - Boys', 'kept-high Speech']);
  // And a field the check reads does run it: the stray pair goes.
  await change(game, `sport = 'Girls Basketball'`);
  await keeps(game, ['kept-high Basketball - Girls']);
});

test('an activity added gets the Events already in the app, the same day', async () => {
  const meeting = await event({ activity_name: 'Chess Club', activity_team: 'kept-high' });
  await keeps(meeting, []);
  await db.exec(`insert into public.team_activities (team_id, name, kind, sort) values ('kept-high', 'Chess Club', 'club', 7)`);
  await keeps(meeting, ['kept-high Chess Club']);
});

test('a renamed activity keeps its Events when the name still fits, and loses them when it does not', async () => {
  const meeting = await event({ activity_name: 'Chess Club', activity_team: 'kept-high' });
  await db.exec(`update public.team_activities set name = 'Chess Club (grades 9-12)' where team_id = 'kept-high' and name = 'Chess Club'`);
  await keeps(meeting, ['kept-high Chess Club (grades 9-12)']);
  await db.exec(`update public.team_activities set name = 'Debate' where team_id = 'kept-high' and name like 'Chess Club%'`);
  await keeps(meeting, []);
});

test("an activity added, renamed or deleted moves its sisters' Events: the check looks at the whole school", async () => {
  // With no Band at the school, a Band concert is the Marching Band's.
  const concert = await event({ activity_name: 'Band', activity_team: 'kept-high' });
  await keeps(concert, ['kept-high Marching Band']);
  await db.exec(`insert into public.team_activities (team_id, name, kind, sort) values ('kept-high', 'Band', 'arts', 8)`);
  await keeps(concert, ['kept-high Band']);
  await db.exec(`update public.team_activities set name = 'Jazz Ensemble' where team_id = 'kept-high' and name = 'Band'`);
  await keeps(concert, ['kept-high Marching Band']);
  await db.exec(`update public.team_activities set name = 'Band' where team_id = 'kept-high' and name = 'Jazz Ensemble'`);
  await keeps(concert, ['kept-high Band']);
  await db.exec(`delete from public.team_activities where team_id = 'kept-high' and name = 'Band'`);
  await keeps(concert, ['kept-high Marching Band']);
});

test("an activity moved to a co-op gets the co-op's games, and loses them when it leaves", async () => {
  const game = await event({ sport: 'Girls Hockey', team_ids: ['kept-coop', 'kept-away'] });
  await keeps(game, []);
  await db.exec(`update public.team_activities set coop = 'kept-coop' where team_id = 'kept-high' and name = 'Hockey - Girls'`);
  await keeps(game, ['kept-high Hockey - Girls']);
  await db.exec(`update public.team_activities set coop = null where team_id = 'kept-high' and name = 'Hockey - Girls'`);
  await keeps(game, []);
});

test('an activity deleted takes its pairs with it', async () => {
  const meeting = await event({ activity_name: 'Speech', activity_team: 'kept-high' });
  await keeps(meeting, ['kept-high Speech']);
  await db.exec(`delete from public.team_activities where team_id = 'kept-high' and name = 'Speech'`);
  await keeps(meeting, []);
});

test("a club's new meeting times or note run nothing: the check reads neither", async () => {
  const meeting = await event({ activity_name: 'Robotics', activity_team: 'kept-high' });
  await db.query(`insert into private.activity_events (activity_id, event_id)
    select id, $1 from public.team_activities where team_id = 'kept-high' and name = 'Marching Band'`, [meeting]);
  await db.exec(`update public.team_activities set meets = '[{"day":"Tue"}]', note = 'Room 12', name = name where team_id = 'kept-high'`);
  assert.deepEqual(await kept(meeting), ['kept-high Marching Band', 'kept-high Robotics']);
  await db.exec(`update public.team_activities set sort = sort + 10 where team_id = 'kept-high'`);
  await keeps(meeting, ['kept-high Robotics']);
});

test('an activity moved to another school leaves the old school\'s Events and gets the new one\'s', async () => {
  await db.exec(`insert into public.team_activities (team_id, name, kind, sort) values ('kept-high', 'Math Team', 'club', 30)`);
  const here = await event({ activity_name: 'Math Team', activity_team: 'kept-high' });
  const there = await event({ activity_name: 'Math Team', activity_team: 'kept-east' });
  await keeps(here, ['kept-high Math Team']);
  await keeps(there, []);
  await db.exec(`update public.team_activities set team_id = 'kept-east' where team_id = 'kept-high' and name = 'Math Team'`);
  await keeps(here, []);
  await keeps(there, ['kept-east Math Team']);
});

// A later migration that changes what a name's sport is: private.sport_base as it was, with wrestling now called
// grappling. Postgres never works a stored column out again when its function changes, so team_activities' stored
// sport_base stays 'wrestling' until the rows are refreshed (school_feed.test.mjs, school-feed 06).
const WRESTLING_IS_GRAPPLING = `
  do $do$ begin
    execute replace(pg_get_functiondef('private.sport_base(text)'::regprocedure), 'private.sport_base(', 'private.sport_base_was(');
  end $do$;
  create or replace function private.sport_base(p text) returns text language sql immutable set search_path = '' as
    $$ select replace(private.sport_base_was(p), 'wrestling', 'grappling') $$;`;
const REFRESH = 'update public.team_activities set name = name';
const KEEP = 'select private.activity_events_keep()';

for (const [order, steps] of [['the pairs worked out first, then the rows refreshed', [KEEP, REFRESH]],
                              ['the rows refreshed first, then the pairs worked out', [REFRESH, KEEP]]]) {
  test(`a migration that changes what a name's sport is leaves the kept pairs right: ${order}`, async () => {
    const meet = await event({ title: `Grappling, ${order}`, sport: 'Grappling', team_ids: ['kept-east', 'kept-away'] });
    await keeps(meet, []);
    await db.exec('begin');
    try {
      await db.exec(WRESTLING_IS_GRAPPLING);
      for (const step of steps) await db.exec(step);
      await keeps(meet, ['kept-east Wrestling']);
    } finally {
      await db.exec('rollback');
    }
  });
}

// What no trigger sees. The upkeep runs when a row changes, so a change to the check itself needs two things by hand.
test('a migration that remakes the check or one of its helpers also works every pair out again', () => {
  const since = '20261230172700_activity_events_kept.sql';
  const late = readdirSync(migrations).filter((f) => f.endsWith('.sql') && f > since);
  const stale = late.filter((f) => leavesThePairsBehind(readFileSync(join(migrations, f), 'utf8')));
  assert.deepEqual(stale, [], 'these change what belongs to an activity and leave the kept pairs as they were: ' +
    'end each with `select private.activity_events_keep();`');
});

// A migration's text makes the check or one of its four helpers again and never works the pairs out.
function leavesThePairsBehind(migration) {
  const sql = migration.toLowerCase();
  // The name with or without its schema, quoted or not, spaces round the dot or none.
  return /function\s+(?:"?\w+"?\s*\.\s*)?"?(?:activity_has_event|sport_base|sport_gender|activity_may_have|slash_bases)"?\s*\(/.test(sql)
    && !/select\s+private\.activity_events_keep\(\s*\)/.test(sql);
}

test('that guard sees the check and its helpers however a migration writes their names', () => {
  const remade = (name) => `create or replace function ${name}(p text) returns text language sql as $$ select p $$;`;
  for (const name of ['public.activity_has_event', 'activity_has_event', '"public"."activity_has_event"', 'public."activity_has_event"',
                      'PUBLIC . ACTIVITY_HAS_EVENT', 'private.sport_base', 'sport_base', '"private"."sport_base"',
                      'private.sport_gender', 'sport_gender', 'private."sport_gender"', 'private.activity_may_have',
                      'activity_may_have', '"activity_may_have"', 'private.slash_bases', 'slash_bases', '"private".slash_bases']) {
    assert.ok(leavesThePairsBehind(remade(name)), `${name}, remade with no keep, is let by`);
    assert.ok(!leavesThePairsBehind(`${remade(name)}\nselect private.activity_events_keep();`), `${name}, remade with the keep`);
  }
  // Another function whose name only starts or ends the same is not one of the five.
  for (const name of ['private.sport_base_of_place', 'public.my_activity_has_event', 'private.activity_events_keep']) {
    assert.ok(!leavesThePairsBehind(remade(name)), `${name} is not the check or a helper`);
  }
});

// The cause cannot come back unseen (BP app fast-reads 08). Three tickets each made one read ask the check of fewer
// pairs (school-search 06, town-feed 67, launch-ready 37) and each time another read was left asking it of every Event
// in the Town: a Team page's season read 2.2 s on 2026-12-30. So everything in the database that names the check is
// listed here, by its whole definition: a function (its header and body, quoted or not), a view, a row rule. Only the
// kept pairs' own fill may ask it, and only the upkeep may ask the fill. The nightly Promise asks both from its file
// (promises/schools-and-teams/kept-pairs.sql), which is not in the database. `self` is the one function left off the
// list, by its whole signature: another of its name with other arguments is listed like any read.
const naming = async (name, self) => (await db.query(
  `select 'function ' || n.nspname || '.' || p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')' as what
   from pg_proc p join pg_namespace n on n.oid = p.pronamespace join pg_language l on l.oid = p.prolang
   where p.prokind in ('f', 'p') and l.lanname not in ('internal', 'c') and p.oid <> $2::regprocedure
     and pg_get_functiondef(p.oid) ilike '%' || $1 || '%'
   union all
   select 'view ' || schemaname || '.' || viewname from pg_views where definition ilike '%' || $1 || '%'
   union all
   select 'view ' || schemaname || '.' || matviewname from pg_matviews where definition ilike '%' || $1 || '%'
   union all
   select 'row rule ' || policyname || ' on ' || schemaname || '.' || tablename from pg_policies
   where coalesce(qual, '') || ' ' || coalesce(with_check, '') ilike '%' || $1 || '%'
   order by 1`, [name, self])).rows.map((r) => r.what);
const THE_CHECK = 'public.activity_has_event(public.team_activities, public.club_events)';
const THE_FILL = 'private.activity_events_checked(uuid[], uuid[])';
const READ_THE_KEPT_PAIRS = 'A read never asks which Events are an activity\'s one Event at a time: that was the 2.2 s ' +
  'Team page (BP app fast-reads). Read the kept pairs instead: private.activity_events from a function that runs as ' +
  'its owner, or private.activity_events_of(<activities>) from one that runs as its caller. See supabase/README.md, ' +
  '"Which Events are an activity\'s". Only the kept pairs\' fill and upkeep may be listed here.';

test('no read asks the slow check: only the kept pairs\' own fill and upkeep do', async () => {
  assert.deepEqual(await naming('activity_has_event', THE_CHECK),
    ['function private.activity_events_checked(p_activities uuid[], p_events uuid[])'], READ_THE_KEPT_PAIRS);
  assert.deepEqual(await naming('activity_events_checked', THE_FILL),
    ['function private.activity_events_keep(p_activities uuid[], p_events uuid[])'], READ_THE_KEPT_PAIRS);
  // And the list does see a read that asks it, whatever it is made of: made here and taken back.
  await db.exec('begin');
  try {
    await db.exec(`
      -- One named as the check is, with other arguments: only the check itself is left off the list.
      create function public.activity_has_event(p_activity uuid) returns setof uuid language sql stable as $$
        select e.id from public.team_activities a, public.club_events e
        where a.id = p_activity and public.activity_has_event(a, e) $$;
      create function public.throwaway_read(p_activity uuid) returns setof uuid language plpgsql stable as $$
      begin
        return query select e.id from public.team_activities a, public.club_events e
                     where a.id = p_activity and public.activity_has_event(a, e);
      end $$;
      create view public.throwaway_view as
        select a.id as activity, e.id as event from public.team_activities a, public.club_events e
        where public.activity_has_event(a, e);
      create policy throwaway_rule on public.club_events for select
        using (exists (select 1 from public.team_activities a where public.activity_has_event(a, club_events)));`);
    assert.deepEqual(await naming('activity_has_event', THE_CHECK),
      ['function private.activity_events_checked(p_activities uuid[], p_events uuid[])',
       'function public.activity_has_event(p_activity uuid)',
       'function public.throwaway_read(p_activity uuid)', 'row rule throwaway_rule on public.club_events',
       'view public.throwaway_view']);
  } finally {
    await db.exec('rollback');
  }
});

test('the check reads only the fields whose change works the pairs out again', async () => {
  const { rows: [{ prosrc }] } = await db.query(`select prosrc from pg_proc
    where proname = 'activity_has_event' and pronamespace = 'public'::regnamespace`);
  const read = (alias) => [...new Set([...prosrc.matchAll(new RegExp(`\\b[${alias}]\\.(\\w+)`, 'g'))].map((m) => m[1]))].sort();
  // An Event's five (the trigger activity_events_of_changed_event), and an activity's or a sister's
  // (private.activity_events_of_activities; sport_base and sport_gender are stored from the name, and it watches
  // them too: a refresh after their function changed moves them alone).
  assert.deepEqual(read('e'), ['activity_name', 'activity_team', 'meet_teams', 'sport', 'team_ids'],
    'activity_has_event reads another field of an Event: add it to the trigger activity_events_of_changed_event');
  assert.deepEqual(read('ar'), ['coop', 'fielded_by', 'name', 'sort', 'sport_base', 'sport_gender', 'team_id'],
    'activity_has_event reads another field of an activity: add it to private.activity_events_of_activities');
});

// A Team page's season read 2.2 s on the live database with 4,023 Events (2026-12-30): activity_has_event ran on
// every one to keep a team's 21. From the kept pairs it reads 0.6 yardsticks here alone (15.5 ms against 25.6, M4
// Air, 2026-12-30) and 0.7 beside a full `npm test` (49.5 against 66.6); asking every Event again read 8.0 (207.4 ms
// against 25.8).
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

// The nightly Promise check reads "the kept pairs are right" on the live database, where a read is stopped at 10 s
// (sources/scripts/promise_check.py; BP app fast-reads 02). Nearly all of its time is activity_events_checked, the
// check asked of likely pairs: 33 yardsticks here alone (1,652 ms against 40 ms, M4 Air, 2026-12-30) and 61 beside a
// full `npm test` (3,555 against 58). Asked of every activity with every Event it would be 4.4 million checks, not
// the few thousand likely ones.
const PROMISE_YARDSTICKS = 150;

test('the Promise that the kept pairs are right lists nothing with 4,000 Events, in under 150 yardsticks', async () => {
  const script = fileURLToPath(new URL('../../sources/scripts/promise_check.py', import.meta.url));
  const promise = JSON.parse(execFileSync('python3', [script, '--promises'], { encoding: 'utf8' }))
    .find((p) => p.key === 'schools-and-teams|kept-pairs');
  const { rows: [town] } = await db.query(`select (select count(*)::int from public.club_events) as events,
    (select count(*)::int from public.team_activities) as activities, (select count(*)::int from private.activity_events) as pairs`);
  assert.ok(town.events >= 4000 && town.pairs >= 4000, `the Town of the story above: ${JSON.stringify(town)}`);
  // As the nightly check sends it: the same text, as the dashboard's read role, in a transaction that may not write.
  const read = async () => {
    await db.exec('begin');
    try {
      await db.exec('set local role supabase_read_only_user; set local transaction_read_only = on');
      return (await db.exec(promise.sql)).at(-1).rows[0];
    } finally {
      await db.exec('rollback');
    }
  };
  assert.deepEqual(await read(), { n: 0, ids: [] }, 'every pair the triggers kept is right'); // and the warm-up
  const { ms, yard, ratio } = await inYardsticks(db, read, 3); // seconds each: three pairs, not nine
  console.log(`  the kept-pairs Promise with ${town.events} Events, ${town.activities} activities and ${town.pairs} pairs: ` +
              `median ${ms.toFixed(1)} ms, yardstick ${yard.toFixed(1)} ms, ${ratio.toFixed(2)} yardsticks`);
  assert.ok(ratio < PROMISE_YARDSTICKS, `median ${ratio.toFixed(2)} yardsticks (${ms.toFixed(1)} ms against ` +
            `${yard.toFixed(1)} ms), budget ${PROMISE_YARDSTICKS}`);
});
