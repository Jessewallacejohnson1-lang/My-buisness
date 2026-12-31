// The Event calendar and who may see a school Event read each activity's kept Events (BP app docs/plans/fast-reads,
// ticket 04): private.events_shown_to, private.calendar_games_out and private.event_care look the pairs up and do not
// work out, on each read, whether an Event is a followed activity's. The first story says what each reader sees, keeps
// and is given points for; the second holds the speed. (The move itself was proved against the bodies it replaced,
// side by side, 2026-12-30: ticket 04.) Run: `npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';
import { signedIn } from './as.mjs';
import { inYardsticks } from './yardstick.mjs';

const db = await realDatabase();
const as = signedIn(db);
const FAN = '00000000-0000-0000-0000-0000000004a1';
const SCHOOL = '00000000-0000-0000-0000-0000000004a2';
const NEW = '00000000-0000-0000-0000-0000000004a3';
const NOW = `('2026-12-05 09:00'::timestamp at time zone 'America/Chicago')`;

// Cal High plays basketball itself; its hockey is Lakes and its soccer is Crush, each a co-op, a team of its own.
const [BASKETBALL, HOCKEY, SOCCER] = [1, 2, 3].map((n) => `00000000-0000-0000-0000-0000000004b${n}`);
await db.exec(`
  insert into public.teams (id, name, short_name, local) values
    ('cal-high', 'Cal High', 'Cal High', true), ('lakes', 'Lakes', 'Lakes', true), ('crush', 'Crush', 'Crush', true),
    ('cal-other', 'Other', 'Other', true), ('cal-guest', 'Guest', 'Guest', true);
  insert into public.team_activities (id, team_id, name, kind, sort, coop) values
    ('${BASKETBALL}', 'cal-high', 'Basketball - Boys', 'sport', 1, null),
    ('${HOCKEY}', 'cal-high', 'Hockey - Boys', 'sport', 2, 'lakes'),
    ('${SOCCER}', 'cal-high', 'Soccer - Girls', 'sport', 3, 'crush')`);
await people(db, FAN, SCHOOL, NEW);
for (const who of [FAN, SCHOOL, NEW])
  await db.query(`insert into public.town_profiles (user_id, interests, birthday) values ($1, '{watch_sports}', '1985-03-02')`, [who]);
await db.query(`insert into public.town_follows (follower_id, target_type, target_id)
  select $1::uuid, 'activity', unnest($2::uuid[]) union all
  select $3::uuid, 'team', uuid from public.teams where id = 'cal-high'`, [FAN, [BASKETBALL, HOCKEY], SCHOOL]);

// Each Event by a short name. "young" is middle school, which only its followers see.
const title = {};
async function add(name, { young = false, team_ids = null, sport = null, activity_team = null, activity_name = null, meet_teams = null }) {
  const { rows: [{ id }] } = await db.query(
    `insert into public.club_events (kind, title, event_date, start_time, status, interests_tagged_at, source_name,
                                     interests, importance, team_ids, sport, activity_team, activity_name, meet_teams)
     values ('event', $1, '2026-12-08', '7 PM', 'approved', now(), 'Host of ' || $1, $2, 3, $3, $4, $5, $6, $7) returning id`,
    [name, ['watch_sports', young ? 'middle_school' : 'high_school'], team_ids, sport, activity_team, activity_name, meet_teams]);
  title[id] = name;
}
await add('own basketball', { team_ids: ['cal-high', 'cal-other'], sport: 'Boys Basketball' });
await add('own volleyball', { team_ids: ['cal-high', 'cal-other'], sport: 'Volleyball' });
await add('others basketball', { team_ids: ['cal-other', 'cal-guest'], sport: 'Boys Basketball' });
await add('co-op hockey', { young: true, team_ids: ['lakes', 'cal-guest'], sport: 'Boys Hockey' });
await add('co-op soccer', { young: true, team_ids: ['crush', 'cal-guest'], sport: 'Girls Soccer' });
await add('co-op volleyball', { young: true, team_ids: ['lakes', 'cal-guest'], sport: 'Volleyball' });
// Named only by its activity, as a school's calendar writes them (launch-ready 37); a meet, its school only among
// the meet's (town-feed 95); and a game between two others that lists the co-op as a meet does, which no reader
// writes today: its followers see it, and the calendar leaves it out, as it counts a game's two teams only.
await add('hockey by name', { young: true, team_ids: ['lakes', 'cal-guest'], activity_team: 'lakes', activity_name: 'Hockey - Boys' });
await add('hockey meet', { young: true, sport: 'Boys Hockey', meet_teams: ['lakes', 'cal-guest'] });
await add('hockey, lists the co-op', { young: true, team_ids: ['cal-other', 'cal-guest'], sport: 'Boys Hockey', meet_teams: ['lakes'] });

const all = Object.values(title).sort();
const mine = () => `array(select id from public.club_events where id = any('{${Object.keys(title).join()}}'))`;
const names = async (who, sql) => (await as(who, sql)).map((r) => title[r.id]).sort();
const highSchool = ['own basketball', 'own volleyball', 'others basketball'];
const games = all.filter((t) => !['hockey by name', 'hockey meet'].includes(t));
const readers = {
  'a fan of the basketball and the hockey': {
    who: FAN, follows: ['own basketball', 'co-op hockey', 'hockey by name', 'hockey meet', 'hockey, lists the co-op'] },
  'a follower of the whole school': {
    who: SCHOOL, follows: ['own basketball', 'own volleyball', 'co-op hockey', 'co-op soccer', 'hockey by name', 'hockey meet',
                           'hockey, lists the co-op'] },
  'a new account': { who: NEW, follows: [] },
  'signed out': { who: null, follows: [] },
};
for (const [reader, { who, follows }] of Object.entries(readers)) {
  test(`${reader}: the school Events they see, the games the calendar leaves out, and the points a follow gives`, async () => {
    const shown = (rest) => names(who, `select id from private.events_shown_to(${mine()}, ${NOW}${rest}) id`);
    assert.deepEqual(await shown(''), all.filter((t) => highSchool.includes(t) || follows.includes(t)),
      "high school's for everyone, middle school's for its followers");
    // As a Town's page and the Town feed ask: without the reach rules, without the dated ones.
    assert.deepEqual(await shown(', false'), all);
    assert.deepEqual(await shown(', true, false'), all);
    assert.deepEqual(await names(who, `select id from private.calendar_games_out(${mine()}) id`),
      games.filter((t) => !follows.includes(t) || t === 'hockey, lists the co-op'));
    const care = async (x) => Object.fromEntries((await as(x, `select event_id, points from private.event_care(${mine()}, ${NOW})`))
      .map((r) => [title[r.event_id], r.points]));
    const [theirs, plain] = [await care(who), await care(NEW)];
    assert.deepEqual(Object.keys(theirs).sort(), all, 'points for every Event');
    if (who) assert.deepEqual(all.filter((t) => theirs[t] > plain[t]), all.filter((t) => follows.includes(t)));
  });
}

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
