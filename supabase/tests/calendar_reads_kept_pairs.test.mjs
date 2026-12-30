// The Event calendar and who may see a school Event read each activity's kept Events (BP app docs/plans/fast-reads,
// ticket 04): private.events_shown_to, private.calendar_games_out and private.event_care look the pairs up and no
// longer work out, on each read, whether an Event is a followed activity's. No answer may change: each reader's seen
// Events, kept school games and calendar points are the same as the functions they replaced (made again here from
// their migrations, as `*_was`). Run: `npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { realDatabase, people, migrations } from './fixture.mjs';
import { inYardsticks } from './yardstick.mjs';

const db = await realDatabase();
const FAN = '00000000-0000-0000-0000-0000000004a1';
const SCHOOLS = '00000000-0000-0000-0000-0000000004a2';
const NEW = '00000000-0000-0000-0000-0000000004a3';
const NOW = `('2026-12-05 09:00'::timestamp at time zone 'America/Chicago')`;

// The replaced functions, renamed, from the migrations that last made them before this ticket.
const read = (file, from, to) => {
  const s = readFileSync(join(migrations, file), 'utf8');
  const start = s.indexOf(from);
  assert.ok(start >= 0, `${file} makes ${from}`);
  return s.slice(start, s.indexOf(to, start) + to.length);
};
const was = (file, name, from, to) =>
  db.exec(read(file, `${from} private.${name}(`, to).replace(`private.${name}(`, `private.${name}_was(`));
await was('20261219030451_meets_every_school.sql', 'events_shown_to', 'CREATE OR REPLACE FUNCTION', '\n$function$;');
await was('20261219030451_meets_every_school.sql', 'event_care', 'CREATE OR REPLACE FUNCTION', '\n$function$;');
await was('20261214033356_calendar_follower_reads_less.sql', 'calendar_games_out', 'create or replace function', '\n$$;');
await db.exec(`grant execute on function private.events_shown_to_was(uuid[], timestamptz, boolean, boolean) to anon, authenticated;
               grant execute on function private.event_care_was(uuid[], timestamptz) to anon, authenticated;
               grant execute on function private.calendar_games_out_was(uuid[]) to anon, authenticated`);

// Every read of the three functions, the replaced one and this one, as one reader.
async function both(who) {
  await db.exec('reset role');
  if (who) await db.exec(`set role authenticated; set request.jwt.claim.sub = '${who}';
                          set request.jwt.claims = '${JSON.stringify({ sub: who })}'`);
  else await db.exec('set role anon');
  const ids = 'array(select id from public.club_events)';
  const reads = {
    shown: (v) => `select id from private.events_shown_to${v}(${ids}, ${NOW}) id order by id`,
    // As a Town's page and the Town feed ask: without the reach rules, without the dated ones.
    'shown, no reach': (v) => `select id from private.events_shown_to${v}(${ids}, ${NOW}, false) id order by id`,
    'shown, not dated': (v) => `select id from private.events_shown_to${v}(${ids}, ${NOW}, true, false) id order by id`,
    games: (v) => `select id from private.calendar_games_out${v}(${ids}) id order by id`,
    care: (v) => `select c.event_id, c.points, c.fits from private.event_care${v}(${ids}, ${NOW}) c order by c.event_id`,
  };
  const out = {};
  for (const [name, sql] of Object.entries(reads))
    out[name] = { now: (await db.query(sql(''))).rows, was: (await db.query(sql('_was'))).rows };
  await db.exec('reset role; reset request.jwt.claim.sub; reset request.jwt.claims');
  return out;
}

async function add(title, e) {
  const { rows: [{ id }] } = await db.query(
    `insert into public.club_events (kind, title, event_date, start_time, status, interests_tagged_at, source_name,
                                     interests, importance, team_ids, sport, activity_team, activity_name, meet_teams)
     values ('event', $1, '2026-12-08', '7 PM', 'approved', now(), $2, $3, 3, $4, $5, $6, $7, $8) returning id`,
    [title, e.host, ['watch_sports', e.young ? 'middle_school' : 'high_school'], e.team_ids ?? null, e.sport ?? null,
     e.activity_team ?? null, e.activity_name ?? null, e.meet_teams ?? null]);
  return id;
}

test("each reader's seen Events, kept school games and calendar points are the same as before", async () => {
  await db.exec('reset role');
  await people(db, FAN, SCHOOLS, NEW);
  for (const who of [FAN, SCHOOLS, NEW])
    await db.query(`insert into public.town_profiles (user_id, interests, birthday) values ($1, '{watch_sports}', '1985-03-02')`, [who]);

  // The schools whose activities play as a co-op, which the migrations name but don't make.
  await db.exec(`insert into public.teams (id, name, short_name, local)
                 select distinct team_id, team_id, team_id, false from public.team_activities on conflict (id) do nothing`);
  // A game for each of 90 real activities (every co-op one, then the rest by name): its team (the co-op's or its own)
  // against another local school, high school or middle school by turns, named by its sport; every third middle
  // school one named only by its activity, as a school's calendar writes them (launch-ready 37's Town).
  const { rows: acts } = await db.query(
    `select a.id, a.name, a.team_id, coalesce(a.coop, a.fielded_by, a.team_id) as side,
            (select t.id from public.teams t where t.local and t.id <> coalesce(a.coop, a.fielded_by, a.team_id)
             order by t.id limit 1) as other
     from public.team_activities a order by (a.fielded_by is null and a.coop is null), a.team_id, a.name limit 90`);
  let n = 0;
  for (const a of acts) {
    const young = n % 2 === 1, byName = young && n % 3 === 0;
    await add(`${a.side} ${a.name} vs ${a.other}`, {
      host: a.side, young, team_ids: [a.side, a.other], sport: byName ? null : a.name,
      activity_team: byName ? a.side : null, activity_name: byName ? a.name : null });
    n++;
  }
  // FAN stars 25 of them, co-ops among them; SCHOOLS follows the three whole schools with the fewest activities that
  // play under another team's name.
  const starred = acts.filter((_, i) => i % 3 === 0).slice(0, 25);
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id)
                  select $1, 'activity', id from public.team_activities where id = any($2)`, [FAN, starred.map((a) => a.id)]);
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id)
                  select $1, 'team', uuid from public.teams where id in (
                    select team_id from public.team_activities where fielded_by is not null or coop is not null
                    group by team_id order by count(*), team_id limit 3)`, [SCHOOLS]);

  // A middle school meet of a starred activity: no two teams, its school only among the meet's (town-feed 95).
  const star = starred[0];
  const meet = await add(`${star.name} league meet`, { host: 'League', young: true, sport: star.name, meet_teams: [star.side, 'meet-guest'] });
  // A middle school game between two other schools that lists the starred activity's school as a meet does. No
  // reader writes a game this way today; the calendar's school games never counted a meet's teams, and still don't.
  const others = (await db.query(`select id from public.teams where local and id <> $1 order by id limit 2`, [star.side])).rows.map((r) => r.id);
  const odd = await add(`${others[0]} vs ${others[1]} ${star.name}`, { host: others[0], young: true, team_ids: others, sport: star.name, meet_teams: [star.side] });

  const none = await both(NEW);
  for (const [who, label] of [[FAN, 'a fan of 25 activities'], [SCHOOLS, 'a follower of three schools'],
                              [NEW, 'a new account'], [null, 'signed out']]) {
    const r = await both(who);
    for (const [name, { now, was }] of Object.entries(r)) assert.deepEqual(now, was, `${label}: ${name}`);
    assert.ok(r.games.was.length >= 20, `${label}: ${r.games.was.length} games left out`);
    assert.equal(r.care.was.length, acts.length + 2, `${label}: points for every Event`);
    // The story reaches the parts it guards: each follower keeps games, sees middle school Events and gets a follow's
    // points where a new account doesn't.
    if (who === FAN || who === SCHOOLS) {
      const points = (x) => x.care.was.reduce((sum, c) => sum + c.points, 0);
      assert.ok(r.games.was.length < none.games.was.length, `${label} keeps games`);
      assert.ok(r.shown.was.length > none.shown.was.length, `${label} sees middle school Events`);
      assert.ok(points(r) > points(none), `${label} gets a follow's points`);
    }
    if (who === FAN) {
      const seen = r.shown.now.map((x) => x.id), out = r.games.now.map((x) => x.id);
      assert.ok(seen.includes(meet) && !none.shown.now.some((x) => x.id === meet), 'the fan sees the meet of a starred activity');
      assert.ok(seen.includes(odd), 'the game that lists the school as a meet does is the starred activity\'s');
      assert.ok(out.includes(odd), 'and the calendar still leaves it out, as it counts a game\'s two teams only');
    }
  }
});

// fast-reads 08 lists every function that may still ask the check; until it lands this holds these three.
test('none of the three asks the slow check', async () => {
  const { rows } = await db.query(
    `select p.proname from pg_proc p
     where p.pronamespace = 'private'::regnamespace and p.proname in ('events_shown_to', 'calendar_games_out', 'event_care')
       and p.prosrc like '%activity_has_event%' order by 1`);
  assert.deepEqual(rows.map((r) => r.proname), [], 'read the kept pairs (private.activity_events_of) and not the check');
});

// The Town as the live database had it on 2026-12-30: about 4,000 Events, 2,300 of them games between 20 schools with
// 27 activities each, dated from the 1st of this month so the calendar holds every one. Each game is a school game
// below Big, high school and middle school by turns: the calendar leaves it out unless its reader follows it, and a
// middle school one is seen only by its followers.
async function fourThousand(fan, nobody) {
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
    insert into public.club_events (kind, status, title, event_date, start_time, source_name, sport, team_ids, importance,
                                    interests, interests_tagged_at, created_at, location, description)
    select 'event', 'approved', 'Event ' || g,
           date_trunc('month', (now() at time zone 'America/Chicago')::date)::date + (g % 120), (g % 12 + 1) || ' PM',
           'Host ' || (g % 40),
           case when g % 7 < 4 then ($1::text[])[g % 12 + 1] end,
           case when g % 7 < 4 then array['many-' || (g % 20 + 1), 'many-' || ((g % 20 + 1 + g / 20 % 19) % 20 + 1)] end,
           3,
           case when g % 7 >= 4 then '{games}'::text[] when g % 2 = 0 then '{watch_sports,high_school}'
                else '{watch_sports,middle_school}' end,
           now(), now() - interval '30 days', 'Town hall', 'A neighbourly afternoon, open to everyone in town.'
    from generate_series(1, 4000) g`, [sports]);
  await people(db, fan, nobody);
  await db.query(`insert into public.town_profiles (user_id, interests, birthday)
                  values ($1, '{watch_sports}', '1985-03-02'), ($2, '{watch_sports}', '1985-03-02')`, [fan, nobody]);
  // launch-ready 37's case, 25 activities: 25 of one school's 27, each starred.
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id)
    select $1, 'activity', a.id from public.team_activities a where a.team_id = 'many-1' and a.sort <= 25`, [fan]);
  await db.exec('refresh materialized view concurrently private.town_calendar_copy; analyze');
}

// Live, 2026-12-30: the signed-in calendar read averaged 622 ms, the slowest read a neighbour waits on after a Team
// page's season. Each of the three functions read the caller's follows again for every Event it was asked about, and
// asked the check of each likely pair. On the story database (M4 Air, the same day, the functions as they were and
// these side by side) this read took 42.25 yardsticks for this reader and 27.02 for one who follows nothing; it now
// takes 4.24 and 4.01. This story read 42.61 on the functions as they were and failed, and 6.07 on these, both at a
// load over 100. The bar is 15: about three times what it reads now, about a third of what it read.
const CALENDAR_YARDSTICKS = 15;
test('the signed-in Event calendar of a reader who follows 25 school activities reads in under 15 yardsticks', async () => {
  const MANY = '00000000-0000-0000-0000-0000000004a4', NOBODY = '00000000-0000-0000-0000-0000000004a5';
  await db.exec('reset role');
  await fourThousand(MANY, NOBODY);
  const as = (who) => db.exec(`reset role; set role authenticated; set request.jwt.claim.sub = '${who}';
                               set request.jwt.claims = '${JSON.stringify({ sub: who })}'`);
  const calendar = async () => (await db.query('select public.get_town_calendar_mine(now(), true) as m')).rows[0].m;
  try {
    await as(NOBODY);
    const plain = await calendar();
    await as(MANY);
    const mine = await calendar(); // warm up, and the answer
    const t = await inYardsticks(db, calendar);
    console.log(`  get_town_calendar_mine with its order, following 25 activities: ${t.ms.toFixed(1)} ms, yardstick ` +
                `${t.yard.toFixed(1)} ms, ${t.ratio.toFixed(2)} yardsticks; ${mine.ids.length} Events (${plain.ids.length} following nothing)`);
    // The follower keeps school games a reader who follows nothing doesn't, and each is one of the starred school's.
    const kept = mine.ids.filter((id) => !plain.ids.includes(id));
    await db.exec('reset role');
    const { rows: [n] } = await db.query(
      `select count(*)::int as games, count(*) filter (where team_ids @> '{many-1}')::int as theirs
       from public.club_events where id = any($1)`, [kept]);
    assert.ok(n.games > 100, `${n.games} school games kept by the follows`);
    assert.equal(n.theirs, n.games, 'each one a game of the starred school');
    assert.ok(plain.ids.every((id) => mine.ids.includes(id)), 'and nothing a reader who follows nothing sees is lost');
    assert.ok(t.ratio < CALENDAR_YARDSTICKS, `${t.ratio.toFixed(2)} yardsticks, budget ${CALENDAR_YARDSTICKS}`);
  } finally {
    await db.exec('reset role; reset request.jwt.claim.sub; reset request.jwt.claims');
  }
});
