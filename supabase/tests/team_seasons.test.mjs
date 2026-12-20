// A team's own page (supabase/migrations/*_team_seasons.sql, BP app docs/plans/team-pages, ticket 01): the season the
// school publishes, a college's own finals counting at once after the last game read (Jesse, 2026-12-08: "college
// updates live. highschool is tracked morning after game day"), the next game, the photos of its sport, and each shown
// player's line, a hidden one never. Run: `npm test` here.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';
import { townDay } from './town_day.mjs';

const db = await realDatabase();
await db.exec(`
  insert into public.teams (id, name, short_name, local, school_name, photo_entries) values
    ('saint-johns', 'Saint John''s', 'Saint John''s', true, 'Saint John''s University', '{sju}'),
    ('sartell', 'Sartell', 'Sartell', true, 'Sartell High School', '{sartell-high-school}')
  on conflict (id) do update set photo_entries = excluded.photo_entries;
  insert into public.teams (id, name, short_name, local, logo_url) values
    ('depauw', 'DePauw', 'DePauw', false, 'https://x/depauw.webp'), ('hanover', 'Hanover', 'Hanover', false, null),
    ('uw-whitewater', 'UW-Whitewater', 'UW-Whitewater', false, null), ('tech', 'Tech', 'Tech', true, null)
  on conflict (id) do nothing;
`);
const activity = async (team, name) => (await db.query(`insert into public.team_activities (team_id, name, kind, sort)
  values ($1, $2, 'sport', 99) on conflict (team_id, name) do update set kind = 'sport' returning id`, [team, name])).rows[0].id;
const FOOTBALL = await activity('saint-johns', 'Football');
const SARTELL = await activity('sartell', 'Football');
const page = async (id) => (await db.query('select public.team_season($1) p', [id])).rows[0].p;
const game = (teams, date, score = null, sport = 'Football') => db.query(`insert into public.club_events
  (title, status, team_ids, sport, event_date, start_time, final_score) values ('g', 'approved', $1, $2, $3, '12 PM', $4)
  returning id`, [teams, sport, date, score]);

await db.query(`insert into public.team_seasons (team_id, activity_id, season, wins, losses, conf_name, conf_wins,
  conf_losses, games, tabs, live, source_url) values ('saint-johns', $1, '2026', 11, 0, 'MIAC', 9, 0, $2, $3, true,
  'https://gojohnnies.com/sports/football/stats/2026')`, [FOOTBALL,
  JSON.stringify([{ date: '2026-09-05', opponent: 'UW-La Crosse', team_id: null, home: true, us: 24, them: 21 },
                  { date: '2026-11-28', opponent: 'Hanover College', team_id: 'hanover', home: true, us: 52, them: 14 }]),
  JSON.stringify([{ name: 'Passing', cols: ['GP', 'YDS', 'TD'], sort: 'YDS', leader: 'Passing', unit: 'yds', also: 'TD' }])]);
await db.query(`insert into public.player_season_stats (team_id, activity_id, season, uni, name, pkey, pos, stats,
  hidden, source_url) values ('saint-johns', $1, '2026', '1', 'Trey Feeney', 'Trey Feeney', 'QB',
  '{"Passing":{"GP":12,"YDS":4972,"TD":58}}', false, 'x'), ('saint-johns', $1, '2026', '9', 'Hidden Player',
  'Hidden Player', null, '{"Passing":{"GP":1,"YDS":1,"TD":0}}', true, 'x')`,
  [FOOTBALL]);

test("a college's season: the read record, its own final after the last game read counts at once, newest first", async () => {
  await game(['saint-johns', 'depauw'], '2026-12-05', [45, 14]);
  // A final from before the last game read is already in the school's record.
  await game(['saint-johns', 'hanover'], '2026-11-28', [52, 14]);
  const p = await page(FOOTBALL);
  assert.equal(p.season.wins, 12);
  assert.equal(p.season.losses, 0);
  assert.equal(p.season.conf, 'MIAC');
  assert.deepEqual(p.results.map((r) => [r.date, r.other, r.us, r.them]),
    [['2026-12-05', 'DePauw', 45, 14], ['2026-11-28', 'Hanover', 52, 14], ['2026-09-05', 'UW-La Crosse', 24, 21]]);
  assert.match(p.results[0].logo, /depauw/);
  assert.equal(p.season.points_for, 121);
});

test("a high school's season waits for the morning's read: its own finals don't add to it", async () => {
  await db.query(`insert into public.team_seasons (team_id, activity_id, season, wins, losses, games, live, source_url)
    values ('sartell', $1, '2026', 7, 3, '[{"date":"2026-10-17","opponent":"Tech","team_id":"tech","home":false,
    "us":17,"them":21}]', false, 'x')`, [SARTELL]);
  await game(['sartell', 'tech'], '2026-10-31', [28, 7]);
  const p = await page(SARTELL);
  assert.equal(p.season.wins, 7);
  assert.equal(p.results.length, 1);
});

test('the next game is the soonest without a final, its card with it; a JV game is not the team', async () => {
  await game(['uw-whitewater', 'saint-johns'], townDay(3));
  await game(['saint-johns', 'uw-whitewater'], townDay(1), null, 'Football · JV');
  const p = await page(FOOTBALL);
  assert.equal(p.next.date, townDay(3));
  assert.equal(p.next.home, false);
  assert.equal(p.next.other.name, 'UW-Whitewater');
});

test("a co-op team's next game is its co-op's game: Cathedral Girls Hockey plays as St. Cloud (team-pages 05)", async () => {
  await db.exec(`insert into public.teams (id, name, short_name, local) values
    ('cathedral', 'Cathedral', 'Cathedral', true), ('st-cloud', 'St. Cloud', 'St. Cloud', true),
    ('alexandria', 'Alexandria', 'Alexandria', false) on conflict (id) do nothing`);
  const HOCKEY = await activity('cathedral', 'Girls Hockey');
  await db.query(`update public.team_activities set coop = 'st-cloud' where id = $1`, [HOCKEY]);
  await game(['alexandria', 'st-cloud'], townDay(1), null, 'Girls Hockey');
  const p = await page(HOCKEY);
  assert.equal(p.next.date, townDay(1));
  assert.equal(p.next.home, false);
  assert.equal(p.next.other.name, 'Alexandria');
});

test("a meet sport's duals and meets go out apart as meets, decimals kept; results keeps only the untagged (team-pages 04)", async () => {
  const SWIM = await activity('sartell', 'Swim & Dive - Girls');
  await db.query(`insert into public.team_seasons (team_id, activity_id, season, wins, losses, games, scoring, live,
    source_url) values ('sartell', $1, '2026-27', 1, 0, $2, 'points', false, 'x')`, [SWIM, JSON.stringify([
    { kind: 'dual', date: '2026-10-13', opponent: 'Tech', team_id: 'tech', home: null, us: 134.63, them: 134 },
    { kind: 'meet', date: '2026-10-31', name: 'Central Lakes Conference Meet', round: 'Conference', place: 1, of: 11,
      score: '563', check: 'wjon' }])]);
  const p = await page(SWIM);
  assert.deepEqual(p.results, []);
  assert.deepEqual(p.meets.map((m) => [m.kind, m.date]), [['meet', '2026-10-31'], ['dual', '2026-10-13']]);
  assert.equal(p.meets[1].us, 134.63);
  assert.equal(p.meets[1].other, 'Tech');
  assert.equal(p.meets[0].place, 1);
  assert.equal(p.season.wins, 1);
});

test("a meet sport's Schedule: duals, meets with their place, a two-day meet once, meets to come with their time and Event (team-pages 11)", async () => {
  const NORDIC = await activity('sartell', 'Nordic Ski Racing - Girls');
  await db.query(`insert into public.team_seasons (team_id, activity_id, season, wins, losses, games, scoring, live,
    source_url) values ('sartell', $1, '2026-27', 1, 0, $2, 'points', false, 'x')`, [NORDIC, JSON.stringify([
    { kind: 'dual', date: '2026-12-10', opponent: 'Tech', team_id: 'tech', home: null, us: 134.63, them: 134 },
    { kind: 'meet', date: '2026-12-12', start: '2026-12-11', name: 'Section 8 Meet', round: 'Section', place: 2,
      of: 10, score: '306', check: 'mshsl', time: '10 AM' },
    { kind: 'meet', date: townDay(5), name: 'Wirth Park Invite', round: null, place: null, of: null, score: null,
      check: 'coming', time: '9 AM' },
    { kind: 'meet', date: townDay(5), name: 'Mount Itasca Invite', round: null, place: null, of: null, score: null,
      check: 'coming', time: '11 AM' }])]);
  // A meet's Event names one school, as the league's do (activity_team, no pair of teams).
  const { rows: [ev] } = await db.query(`insert into public.club_events (title, status, activity_team, sport,
    event_date, start_time) values ('Mount Itasca Invite', 'approved', 'sartell', 'Nordic Ski Racing - Girls', $1,
    '11 AM') returning id`, [townDay(5)]);
  const p = await page(NORDIC);
  assert.deepEqual(p.schedule.map((r) => [r.kind, r.date, r.other?.name ?? r.name]), [
    ['dual', '2026-12-10', 'Tech'], ['meet', '2026-12-11', 'Section 8 Meet'],
    ['meet', townDay(5), 'Wirth Park Invite'], ['meet', townDay(5), 'Mount Itasca Invite']]);
  assert.equal(p.schedule[0].us, 134.63, 'a dual keeps its decimals');
  assert.deepEqual([p.schedule[1].end, p.schedule[1].place, p.schedule[1].of, p.schedule[1].score], ['2026-12-12', 2, 10, '306']);
  assert.equal(p.schedule[2].id, null, 'a meet the app has no Event for opens nothing');
  assert.equal(p.schedule[3].id, ev.id, "the day's Event goes to the meet it names");
  assert.equal(p.schedule[3].time, '11 AM');
  assert.equal(p.meets.length, 4, 'an older app still gets its meets');
});

test("a wrestling tournament the league lists as a team is its meet row, never a game (team-pages 11)", async () => {
  await db.exec(`insert into public.teams (id, name, short_name, local) values
    ('kiffmeyer-duels', 'Kiffmeyer Duels', 'Kiffmeyer Duels', false) on conflict (id) do nothing`);
  const WRESTLING = await activity('sartell', 'Wrestling');
  await db.query(`insert into public.team_seasons (team_id, activity_id, season, wins, losses, games, live,
    source_url) values ('sartell', $1, '2026-27', 1, 0, $2, false, 'x')`, [WRESTLING, JSON.stringify([
    { date: '2026-12-03', opponent: 'Tech', team_id: 'tech', home: true, us: 42, them: 30 },
    { kind: 'meet', date: townDay(6), name: 'Kiffmeyer Duels', round: null, place: null, of: null, score: null,
      check: 'coming', time: '9 AM' }])]);
  const { rows: [{ id }] } = await game(['sartell', 'kiffmeyer-duels'], townDay(6), null, 'Wrestling');
  const p = await page(WRESTLING);
  assert.deepEqual(p.schedule.map((r) => [r.kind, r.other?.name ?? r.name, r.id]),
    [[null, 'Tech', null], ['meet', 'Kiffmeyer Duels', id]]);
  assert.equal(p.next, null, 'a tournament is no next game');
  assert.equal(p.meets, null, 'a game sport sends no meets');
});

test("a meet team with no duals sends no season, so an older app shows no 0-0 (team-pages 04)", async () => {
  const XC = await activity('sartell', 'Cross Country (girls)');
  await db.query(`insert into public.team_seasons (team_id, activity_id, season, wins, losses, games, scoring, live,
    source_url) values ('sartell', $1, '2026', 0, 0, $2, 'points', false, 'x')`, [XC, JSON.stringify([
    { kind: 'meet', date: '2026-11-07', name: 'State Meet', round: 'State', place: 7, of: null, score: null }])]);
  const p = await page(XC);
  assert.equal(p.season, null);
  assert.equal(p.meets.length, 1);
});

test("a game team sends no meets, so its page says Next game, not Next meet (team-pages 05)", async () => {
  assert.equal((await page(FOOTBALL)).meets, null);
});

test("the season says whether its sport is scored as Meets: a gymnastics team's before its first meet, not football's (codebase-health-4 10)", async () => {
  const GYM = await activity('sartell', 'Gymnastics');
  await db.query(`insert into public.team_seasons (team_id, activity_id, season, games, scoring, live, source_url)
    values ('sartell', $1, '2026-27', '[]', 'score', false, 'x')`, [GYM]);
  const gym = await page(GYM);
  assert.equal(gym.scoring, 'score');
  assert.deepEqual(gym.meets, [], 'a meet team with no meet read yet still says Next meet, in an older app too');
  assert.equal(gym.season, null);
  const football = await page(FOOTBALL);
  assert.equal(football.scoring, null);
  assert.equal(football.meets, null);
  await assert.rejects(db.query(`update public.team_seasons set scoring = 'goals' where activity_id = $1`, [GYM]));
});

test("the players shown, never a hidden one, and the tabs they're read by", async () => {
  const p = await page(FOOTBALL);
  assert.deepEqual(p.players.map((x) => x.name), ['Trey Feeney']);
  assert.equal(p.tabs[0].sort, 'YDS');
});

test("photos: the team's action photo first, then the school's scenes of the sport, never another sport's", async () => {
  await db.exec(`insert into public.place_photos (entry_id, kind, url, status, subjects, added_at, source_url, position) values
    ('sju', 'scene', 'https://x/qb.webp', 'live', '{football}', now() - interval '2 days', 'x', 101),
    ('sju', 'scene', 'https://x/hoops.webp', 'live', '{basketball,boys}', now(), 'x', 102),
    ('sju', 'scene', 'https://x/bennies.webp', 'live', '{football,girls}', now(), 'x', 103),
    ('team-saint-johns', 'action', 'https://x/action.webp', 'live', '{football,boys}', now() - interval '9 days', 'x', 101)`);
  const p = await page(FOOTBALL);
  assert.deepEqual(p.photos.map((x) => x.url), ['https://x/action.webp', 'https://x/qb.webp']);
});

test("photos: a club's own photo shows on its page only, never a sister club's (school-feed 04)", async () => {
  const club = async (name) => (await db.query(`insert into public.team_activities (team_id, name, kind, sort)
    values ('sartell', $1, 'club', 99) on conflict (team_id, name) do update set kind = 'club' returning id`, [name])).rows[0].id;
  const [robotics, yearbook] = [await club('Robotics'), await club('Yearbook')];
  await db.query(`insert into public.place_photos (entry_id, kind, url, status, subjects, added_at, source_url, position)
    values ('sartell-high-school', 'scene', 'https://x/robots.webp', 'live', array['activity-' || $1], now(), 'x', 104)`, [robotics]);
  assert.deepEqual((await page(robotics)).photos.map((x) => x.url), ['https://x/robots.webp']);
  assert.deepEqual((await page(yearbook)).photos, []);
});

test('a team with no season read: no record, its own finals as results', async () => {
  const TECH = await activity('tech', 'Football');
  await game(['tech', 'sartell'], '2026-10-24', [10, 3]);
  const p = await page(TECH);
  assert.equal(p.season, null);
  assert.deepEqual(p.results.map((r) => [r.other, r.us, r.them]), [['Sartell', 7, 28], ['Sartell', 10, 3]]);
});

test("the morning's Watch key writes a season and players, and can never show a hidden player again", async () => {
  await db.exec('set role watch');
  try {
    await db.query(`insert into public.player_season_stats (team_id, activity_id, season, name, pkey, stats, source_url)
      values ('saint-johns', $1, '2026', 'Hidden Player', 'Hidden Player', '{"Passing":{"YDS":"2"}}', 'y')
      on conflict (team_id, activity_id, season, pkey) do update set stats = excluded.stats, read_at = now()`, [FOOTBALL]);
    await db.query(`update public.team_seasons set wins = 12 where activity_id = $1`, [FOOTBALL]);
    await assert.rejects(db.query(`update public.player_season_stats set hidden = false where name = 'Hidden Player'`));
  } finally { await db.exec('reset role'); }
  const row = (await db.query(`select hidden, stats from public.player_season_stats where name = 'Hidden Player'`)).rows[0];
  assert.equal(row.hidden, true);
  assert.equal(row.stats.Passing.YDS, '2');
});

test('two sisters with one short name both show, each with her own line (team-pages 06)', async () => {
  const SRR = await activity('sartell', 'Girls Soccer');
  await db.query(`insert into public.team_seasons (team_id, activity_id, season, live, source_url)
    values ('sartell', $1, '2026', false, 'x')`, [SRR]);
  await db.exec('set role watch');
  try {
    for (const [uni, pkey, goals] of [['2', 'ath-1', '4'], ['43', 'ath-2', '9'], ['2', 'ath-1', '5']]) {
      await db.query(`insert into public.player_season_stats (team_id, activity_id, season, uni, name, pkey, stats,
        source_url) values ('sartell', $1, '2026', $2, 'S. Bauer', $3, $4, 'x')
        on conflict (team_id, activity_id, season, pkey) do update set stats = excluded.stats`,
        [SRR, uni, pkey, JSON.stringify({ Scoring: { G: goals } })]);
    }
  } finally { await db.exec('reset role'); }
  const p = await page(SRR);
  assert.deepEqual(p.players.map((x) => [x.name, x.uni, x.stats.Scoring.G]).sort(),
    [['S. Bauer', '2', '5'], ['S. Bauer', '43', '9']]);
});
