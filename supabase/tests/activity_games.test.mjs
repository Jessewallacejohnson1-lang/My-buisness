// Fixed stories for activity_games (supabase/migrations/*_activity_games.sql, BP app friends 18): a starred
// program's games for its tab on the Friends tab, coming soonest first, then the last finals newest first, five
// at most, each as the game card event_cards draws, read by anyone. PGlite: `npm install && npm test` here.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';
import { townDay } from './town_day.mjs';

const db = await realDatabase();
await db.exec(`
  insert into public.teams (id, name, short_name, local, school_name) values
    ('apollo', 'Apollo', 'Apollo', true, 'Apollo High School')
  on conflict (id) do nothing;
  insert into public.teams (id, name, short_name, local) values
    ('tech', 'Tech', 'Tech', true), ('albany', 'Albany', 'Albany', false)
  on conflict (id) do nothing;
`);
const soccer = (await db.query(
  `select id from public.team_activities where team_id = 'apollo' and name = 'Girls Soccer'`)).rows[0].id;
const games = async () => {
  await db.exec('set role anon');
  try { return (await db.query(`select public.activity_games($1) g`, [soccer])).rows[0].g; }
  finally { await db.exec('reset role'); }
};

test("a program's games: coming soonest first, then finals newest first, five at most, as game cards", async () => {
  assert.deepEqual(await games(), [], 'no games yet is an empty list');
  await db.query(`insert into public.club_events (status, title, sport, team_ids, event_date, start_time) values
    ('approved', 'G+9', 'Girls Soccer', array['apollo', 'albany'], $1, '7 PM'),
    ('approved', 'G+2', 'Girls Soccer', array['apollo', 'tech'], $2, '5 PM'),
    ('approved', 'G+5', 'Girls Soccer', array['apollo', 'albany'], $3, '6 PM'),
    ('approved', 'G-1', 'Girls Soccer', array['apollo', 'albany'], $4, '6 PM'),
    ('approved', 'G-4', 'Girls Soccer', array['apollo', 'tech'], $5, '6 PM'),
    ('approved', 'G-8', 'Girls Soccer', array['apollo', 'tech'], $6, '6 PM'),
    ('pending', 'G+1 pending', 'Girls Soccer', array['apollo', 'tech'], $7, '6 PM')`,
    [townDay(9), townDay(2), townDay(5), townDay(-1), townDay(-4), townDay(-8), townDay(1)]);
  await db.query(`insert into public.club_events (status, title, event_date, start_time, activity_team, activity_name)
    values ('approved', 'Soccer banquet', $1, '6 PM', 'apollo', 'Girls Soccer')`, [townDay(3)]);
  const got = await games();
  assert.deepEqual(got.map((c) => c.title), ['G+2', 'G+5', 'G+9', 'G-1', 'G-4'],
    'three coming, then the two newest finals; the banquet is no game, the pending game is not shown');
  assert.ok(got.every((c) => c.game), 'each card carries its game');
});
