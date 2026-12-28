// An away game read live keeps the card's order, the home team first (supabase/migrations/*_away_games_right_way_round.sql,
// BP app docs/plans/team-pages/issues/12-finals-stored-backwards.md). Run: `npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';

const db = await realDatabase();
const add = async (title, teams, date = '2026-12-12') => (await db.query(`insert into public.club_events
    (title, status, team_ids, source_name, sport, event_date, start_time)
  values ($1, 'approved', $2, 'SJU Athletics', 'Basketball', $3, '7:15 PM') returning id`, [title, teams, date])).rows[0].id;
// UW-Stevens Point 75, SJU 82 (2026-12-12), cut down to what the readers use; SIDEARM names SJU the visitor.
const stats = (name) => ({ Players: [], Totals: { Values: { Points: '1' } },
                           PlayerGroups: { Players: { Values: [{ Uni: '1', Name: name, Points: '1' }] } } });
const file = (over = {}) => ({ Game: { HasStarted: true, IsComplete: true, Date: '12/12/2026', Period: 2, PeriodsRegulation: 2, ClockSeconds: 0,
  Rules: { PeriodMinutes: 20, OTMinutes: 5 },
  HomeTeam: { Id: 'UWSP', Name: 'UW-Stevens Point', Score: 75, PeriodScores: [37, 38] },
  VisitingTeam: { Id: 'SJU', Name: "Saint John's", Score: 82, PeriodScores: [44, 38] },
  LastPlays: [{ Id: '455', Period: 2, ClockSeconds: 19, Team: 'VisitingTeam', Type: 'FT', Action: 'GOOD', IsScoringPlay: true, Narrative: 'FT GOOD',
                Score: { HomeTeam: 75, VisitingTeam: 82 } }], ...over },
  Stats: { HomeTeam: stats('POINTER,PAT'), VisitingTeam: stats('JOHNNIE,JACK') } });
const read = async (id, game) => (await db.query(`select public.record_live_read($1, 'school', $2::jsonb) as r`, [id, JSON.stringify(game)])).rows[0].r;
const row = async (id) => (await db.query(`select final_score, live_score, player_stats from public.club_events where id = $1`, [id])).rows[0];

test('an away game: score, halves, player stats and final all put the home team first, as the card does', async () => {
  const id = await add('UW-Stevens Point Basketball vs SJU', ['uw-stevens-point', 'saint-johns']);
  assert.equal(await read(id, file()), 'live');
  assert.equal(await read(id, file()), 'final');
  const r = await row(id);
  assert.deepEqual(r.final_score, [75, 82]);
  assert.deepEqual([r.live_score.score, r.live_score.periods], [[75, 82], [[37, 38], [44, 38]]]);
  assert.match(r.player_stats[0].rows[0].name, /pointer/i);
  assert.match(r.player_stats[1].rows[0].name, /johnnie/i);
});

test('away with our school first on the card (a tournament), and at home: our school stays first', async () => {
  const away = await add('SJU Basketball vs UW-Stevens Point', ['saint-johns', 'uw-stevens-point']);
  await read(away, file());
  assert.deepEqual((await row(away)).live_score.score, [82, 75]);
  const g = file().Game;
  const home = await add('SJU Basketball vs UW-Stevens Point', ['saint-johns', 'uw-stevens-point']);
  await read(home, file({ HomeTeam: g.VisitingTeam, VisitingTeam: g.HomeTeam }));
  assert.deepEqual((await row(home)).live_score.score, [82, 75]);
});

test('football away: the ball is with the side the card lists', async () => {
  const id = await add('UW-Whitewater Football vs SJU', ['uw-whitewater', 'saint-johns']);
  await db.query(`update public.club_events set sport = 'Football' where id = $1`, [id]);
  await read(id, file({ LastPlays: [{ Id: '9', Type: 'RUSH', Down: 1, ToGo: '10', Spot: 'SJU25', Team: 'VisitingTeam' }], IsComplete: false,
                        HomeTeam: { Id: 'UWW', Name: 'UW-Whitewater', Score: 31, PeriodScores: [31] },
                        VisitingTeam: { Id: 'SJU', Name: "Saint John's", Score: 14, PeriodScores: [14] } }));
  const { score, drive } = (await row(id)).live_score;
  assert.deepEqual([score, drive.side, drive.ball], [[31, 14], 1, 75], 'SJU second, 75 yards from the first team\'s own goal');
});

test('a file with neither school in it is still no game of ours', async () => {
  const id = await add('UW-Stevens Point Basketball vs SJU', ['uw-stevens-point', 'saint-johns']);
  assert.equal(await read(id, file({ VisitingTeam: { Id: 'HAM', Name: 'Hamline', Score: 3, PeriodScores: [3] } })), 'failed');
  assert.equal((await row(id)).live_score, null);
});
