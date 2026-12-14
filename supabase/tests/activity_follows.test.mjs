// Fixed stories for following a school's activity (supabase/migrations/*_activity_follows.sql, BP app
// docs/plans/school-activities, ticket 02): what can be followed, the school's page listing its
// activities with each one's next event and your star, and an activity's coming events. PGlite, like
// the others: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';
import { townDay } from './town_day.mjs';

const ME = '00000000-0000-0000-0000-00000000000a';
const db = await realDatabase();
await people(db, ME);
await db.exec(`
  insert into public.teams (id, name, short_name, local, school_name) values
    ('apollo', 'Apollo', 'Apollo', true, 'Apollo High School')
  on conflict (id) do nothing;
  insert into public.teams (id, name, short_name, local) values
    ('tech', 'Tech', 'Tech', true),
    ('cathedral', 'Cathedral', 'Cathedral', true), ('apollo-cathedral', 'Apollo-Cathedral', 'Apollo-Cathedral', true),
    ('rocori', 'ROCORI', 'ROCORI', true), ('sartell', 'Sartell', 'Sartell', true),
    ('sauk-rapids-rice', 'Sauk Rapids-Rice', 'Sauk Rapids-Rice', true),
    ('saint-benedict', 'Saint Benedict', 'Saint Benedict', true), ('saint-johns', 'Saint John''s', 'Saint John''s', true),
    ('albany', 'Albany', 'Albany', false)
  on conflict (id) do nothing;
`);
const soon = townDay;
const apollo = (await db.query(`select uuid from public.teams where id = 'apollo'`)).rows[0].uuid;
const id = async (team, name) =>
  (await db.query(`select id from public.team_activities where team_id = $1 and name = $2`, [team, name])).rows[0].id;
const as = async (who, sql, args = []) => {
  await db.exec(`set role authenticated; select set_config('request.jwt.claims', '${JSON.stringify({ sub: who })}', false)`);
  try { return (await db.query(sql, args)).rows; } finally { await db.exec('reset role; reset request.jwt.claims'); }
};

test("an activity of a local school can be followed; anything else can't", async () => {
  const soccer = await id('apollo', 'Girls Soccer');
  assert.equal((await db.query(`select private.followable('activity', $1) ok`, [soccer])).rows[0].ok, true);
  assert.equal((await db.query(`select private.followable('activity', gen_random_uuid()) ok`)).rows[0].ok, false);
  await db.exec(`update public.teams set local = false where id = 'tech'`);
  const techSoccer = await id('tech', 'Boys Soccer');
  assert.equal((await db.query(`select private.followable('activity', $1) ok`, [techSoccer])).rows[0].ok, false);
  await db.exec(`update public.teams set local = true where id = 'tech'`);
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id) values ($1, 'activity', $2)`,
    [ME, soccer]);
});

test("the school's page lists its activities in order, each with its next game and your star", async () => {
  await db.query(`insert into public.club_events (status, title, sport, team_ids, event_date, start_time) values
    ('approved', 'Apollo Girls Soccer vs Albany', 'Girls Soccer', array['apollo', 'albany'], $1, '7 PM'),
    ('approved', 'Apollo Girls Soccer vs Tech', 'Girls Soccer', array['apollo', 'tech'], $2, '5 PM'),
    ('approved', 'Apollo Girls Soccer vs Foley', 'Girls Soccer', array['apollo', 'albany'], $3, '6 PM')`,
    [soon(9), soon(2), soon(-3)]);
  const [page] = await as(ME, `select public.team_page($1) p`, [apollo]);
  assert.equal(page.p.name, 'Apollo High School', "the school's own name; game cards keep Apollo");
  const acts = page.p.activities;
  assert.equal(acts.length, 67);
  assert.deepEqual(acts.slice(0, 2).map((a) => a.name), ['Adapted Soccer', 'Girls Soccer']);
  const soccer = acts.find((a) => a.name === 'Girls Soccer');
  assert.equal(soccer.note, 'St. Cloud Crush co-op');
  assert.equal(soccer.following, true);
  assert.deepEqual([soccer.next.title, soccer.next.date, soccer.next.time], ['Apollo Girls Soccer vs Tech', soon(2), '5 PM']);
  const boys = acts.find((a) => a.name === 'Boys Soccer');
  assert.equal(boys.next, null, 'no game yet: "No events yet"');
  assert.equal(boys.following, false);
  const [signedOut] = await as(null, `select public.team_page($1) p`, [apollo]);
  assert.equal(signedOut.p.activities.find((a) => a.name === 'Girls Soccer').following, false);
});

test("an activity's coming events, soonest first, never a cancelled one", async () => {
  await db.query(`update public.club_events set cancelled_at = now() where title = 'Apollo Girls Soccer vs Albany'`);
  const rows = await as(ME, `select public.activity_events($1) e`, [await id('apollo', 'Girls Soccer')]);
  assert.deepEqual(rows[0].e.map((e) => e.title), ['Apollo Girls Soccer vs Tech']);
  const none = await as(ME, `select public.activity_events($1) e`, [await id('apollo', 'Boys Soccer')]);
  assert.deepEqual(none[0].e, []);
});

test('Kennedy has its logo and colours, navy first', async () => {
  const { rows } = await db.query(`select colors, logo_url like '%kennedy-community-school/logo-%' logo from public.teams where id = 'kennedy'`);
  assert.deepEqual(rows[0], { colors: ['#1B2859', '#1C532F', '#CDCECF'], logo: true });
});

test("the school's games stay what everyone sees; an activity's own list has every level, its concerts too", async () => {
  await db.exec('delete from public.club_events');
  await db.query(`insert into public.club_events (status, title, sport, team_ids, event_date, start_time, followers_only) values
    ('approved', 'Apollo Girls Soccer vs Tech', 'Girls Soccer', array['apollo', 'tech'], $1, '7 PM', false),
    ('approved', 'Apollo Girls Soccer vs Tech · JV', 'Girls Soccer', array['apollo', 'tech'], $1, '5 PM', true)`, [soon(2)]);
  await db.query(`insert into public.club_events (status, title, event_date, start_time, followers_only, activity_team, activity_name)
    values ('approved', 'Fall Choir Concert', $1, '7 PM', true, 'apollo', 'Choir')`, [soon(3)]);
  const [page] = await as(ME, `select public.team_page($1) p`, [apollo]);
  assert.deepEqual(page.p.games.map((g) => g.time), ['7 PM'], 'the JV game stays off the games list');
  assert.equal(page.p.activities.find((a) => a.name === 'Girls Soccer').next.title, 'Apollo Girls Soccer vs Tech · JV');
  assert.equal(page.p.activities.find((a) => a.name === 'Choir').next.title, 'Fall Choir Concert');
  assert.equal(page.p.activities.find((a) => a.name === 'Chamber Choir').next, null);
  const [soccer] = await as(ME, `select public.activity_events($1) e`, [await id('apollo', 'Girls Soccer')]);
  assert.deepEqual(soccer.e.map((e) => e.title), ['Apollo Girls Soccer vs Tech · JV', 'Apollo Girls Soccer vs Tech']);
});

test("the school's page carries its events from yesterday on, each once, on the first of its activities", async () => {
  await db.exec('delete from public.club_events');
  await db.query(`insert into public.club_events (status, title, sport, team_ids, event_date, start_time) values
    ('approved', 'Apollo Girls Soccer vs Tech', 'Girls Soccer', array['apollo', 'tech'], $1, '5 PM'),
    ('approved', 'Apollo Girls Soccer vs Albany', 'Girls Soccer', array['apollo', 'albany'], $2, '6 PM'),
    ('approved', 'Apollo Girls Soccer vs Foley', 'Girls Soccer', array['apollo', 'albany'], $3, '6 PM')`,
    [soon(2), soon(-1), soon(-2)]);
  await db.query(`insert into public.club_events (status, title, event_date, start_time, activity_team, activity_name)
    values ('approved', 'Winter Concert', $1, '7 PM', 'apollo', 'Band/Choir/Orchestra')`, [soon(3)]);
  const [page] = await as(null, `select public.team_page($1) p`, [apollo]);
  const order = page.p.activities.map((a) => a.id);
  assert.deepEqual(page.p.events.map((e) => [e.title, e.date]), [
    ['Apollo Girls Soccer vs Albany', soon(-1)], ['Apollo Girls Soccer vs Tech', soon(2)], ['Winter Concert', soon(3)]],
    "yesterday's game stays, the day before's doesn't");
  const concert = page.p.events[2];
  const concertActs = page.p.activities.filter((a) => a.next?.title === 'Winter Concert').map((a) => a.id);
  assert.ok(concertActs.length > 1, "Band's, Choir's and Orchestra's");
  assert.equal(concert.activity, concertActs.sort((a, b) => order.indexOf(a) - order.indexOf(b))[0], 'the first of them');
  const soccer = page.p.activities.find((a) => a.name === 'Girls Soccer');
  assert.equal(soccer.next.title, 'Apollo Girls Soccer vs Tech', "an activity's next is still from today");
  assert.equal(page.p.events[0].activity, soccer.id);
});

test("Search's next day for each activity of the schools asked, signed out too", async () => {
  const rows = await as(null, `select public.activities_next(array['apollo', 'albany']) n`);
  const soccer = await id('apollo', 'Girls Soccer');
  const byId = Object.fromEntries(rows[0].n.map((r) => [r.id, r]));
  assert.deepEqual(byId[soccer], { id: soccer, date: soon(2), time: '5 PM' }, "yesterday's game isn't next");
  assert.equal(byId[await id('apollo', 'Boys Soccer')], undefined, 'none coming: left out');
  assert.equal(rows[0].n.length, 1 + 3, 'Girls Soccer, then Band, Choir and Orchestra for the concert');
  const none = await as(null, `select public.activities_next(array['cathedral']) n`);
  assert.deepEqual(none[0].n, []);
});

test("a co-op's game is on each member school's page, once, and in Search's next day (school-search 08)", async () => {
  await db.exec('delete from public.club_events');
  // As Apollo's Bound feed writes them: the co-op and its opponent, Apollo the host; a meet under Apollo alone.
  await db.query(`insert into public.club_events (status, title, sport, team_ids, activity_team, event_date, start_time) values
    ('approved', 'St. Cloud Girls Hockey vs Fergus Falls', 'Hockey, Girls', array['st-cloud', 'fergus-falls'], 'apollo', $1, '7 PM'),
    ('approved', 'Rogers Holiday Matness', 'Wrestling', null, 'apollo', $2, '9 AM')`, [soon(4), soon(5)]);
  const tech = (await db.query(`select uuid from public.teams where id = 'tech'`)).rows[0].uuid;
  const [techPage] = await as(null, `select public.team_page($1) p`, [tech]);
  const next = (p, name) => p.p.activities.find((a) => a.name === name).next?.title;
  assert.equal(next(techPage, 'Girls Hockey'), 'St. Cloud Girls Hockey vs Fergus Falls', "Tech plays on St. Cloud's team");
  assert.equal(next(techPage, 'Wrestling'), undefined, "a meet Apollo's feed lists under Apollo alone is Apollo's");
  assert.deepEqual(techPage.p.events.map((e) => e.title), ['St. Cloud Girls Hockey vs Fergus Falls']);

  const [apolloPage] = await as(null, `select public.team_page($1) p`, [apollo]);
  assert.equal(next(apolloPage, 'Girls Hockey'), 'St. Cloud Girls Hockey vs Fergus Falls');
  assert.equal(next(apolloPage, 'Wrestling'), 'Rogers Holiday Matness', 'its own meets stay');
  assert.deepEqual(apolloPage.p.events.map((e) => e.title), ['St. Cloud Girls Hockey vs Fergus Falls', 'Rogers Holiday Matness'],
                   'a game naming the school and its co-op is listed once');

  const [{ n }] = await as(null, `select public.activities_next(array['tech']) n`);
  assert.deepEqual(n, [{ id: await id('tech', 'Girls Hockey'), date: soon(4), time: '7 PM' }]);
});

test("Search's next days are a copy built every 5 minutes, what a build gives (BP app launch-ready 15)", async () => {
  const refresh = () => db.exec('reset role; refresh materialized view concurrently private.activities_next_copy');
  const sorted = (n) => [...n].sort((a, b) => a.id.localeCompare(b.id));
  await refresh();
  for (const teams of [['apollo', 'tech'], ['tech'], ['cathedral'], ['albany']]) {
    const [{ n }] = await as(null, 'select public.activities_next($1) n', [teams]);
    const { rows: [{ b }] } = await db.query('select private.activities_next_build($1) b', [teams]);
    assert.deepEqual(sorted(n), sorted(b), teams.join());
  }
  // No teams named: every local team's, the town's one file (launch-ready 32); each asked list's rows are in it as they are.
  const [{ n: all }] = await as(null, 'select public.activities_next(null) n');
  const { rows: [{ b: built }] } = await db.query('select private.activities_next_build(array(select id from public.teams where local)) b');
  assert.ok(all.length > 1, 'more than one team has a game ahead');
  assert.deepEqual(sorted(all), sorted(built));
  for (const teams of [['apollo', 'tech'], ['cathedral', 'kennedy']]) {
    const [{ n }] = await as(null, 'select public.activities_next($1) n', [teams]);
    for (const row of n) assert.deepEqual(all.find((r) => r.id === row.id), row, teams.join());
  }
  await db.query(`insert into public.club_events (status, title, sport, team_ids, activity_team, event_date, start_time)
                  values ('approved', 'Tech Boys Soccer vs Sartell', 'Soccer, Boys', array['tech', 'sartell'], 'tech', $1, '4 PM')`,
                 [soon(1)]);
  const boys = await id('tech', 'Boys Soccer');
  const next = async () => (await as(null, `select public.activities_next(array['tech']) n`))[0].n.find((r) => r.id === boys);
  assert.equal(await next(), undefined, 'a new game waits for the next refresh');
  await refresh();
  assert.deepEqual(await next(), { id: boys, date: soon(1), time: '4 PM' });
  await assert.rejects(as(null, 'select * from private.activities_next_copy'), 'no one may read the copy itself');
  const [{ cmd }] = (await db.query(`select cmd from fake.schedules where name = 'activities-next'`)).rows;
  assert.match(cmd, /refresh materialized view concurrently private\.activities_next_copy/);
});

test("a school's activity row shows its next varsity game; a JV one only when no varsity game is ahead (team-pages 05)", async () => {
  const hockey = await id('tech', 'Girls Hockey');
  const boys = await id('tech', 'Boys Hockey');
  const row = async (act) => (await db.query(`select private.activities_next_build(array['tech']) b`)).rows[0].b
    .find((r) => r.id === act);
  await db.query(`insert into public.club_events (status, title, sport, team_ids, event_date, start_time) values
    ('approved', 'Girls Hockey vs Fergus Falls · JV', 'Girls Hockey · JV', array['st-cloud', 'fergus-falls'], $1, '5 PM'),
    ('approved', 'Girls Hockey vs Sartell · JV', 'Girls Hockey · JV', array['st-cloud', 'sartell'], $2, '5 PM'),
    ('approved', 'Boys Hockey vs Sartell · C-squad', 'Boys Hockey · C-squad', array['tech', 'sartell'], $2, '4 PM')`,
    [soon(4), soon(2)]);
  const v = await row(hockey);
  assert.deepEqual([v.date, v.time], [soon(4), '7 PM'], 'the varsity game, not the JV one before it or at 5 PM');
  const c = await row(boys);
  assert.deepEqual([c.date, c.time], [soon(2), '4 PM'], 'no varsity game ahead: the C-squad one shows');
  const tech = (await db.query(`select uuid from public.teams where id = 'tech'`)).rows[0].uuid;
  const [{ p }] = await as(null, `select public.team_page($1) p`, [tech]);
  const next = (name) => p.activities.find((a) => a.name === name).next;
  assert.deepEqual([next('Girls Hockey').date, next('Girls Hockey').time], [soon(4), '7 PM'], 'the school page says so too');
  assert.deepEqual([next('Boys Hockey').date, next('Boys Hockey').time], [soon(2), '4 PM']);
});
