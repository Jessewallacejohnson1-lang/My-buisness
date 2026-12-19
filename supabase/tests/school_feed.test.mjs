// Fixed stories for school_feed (supabase/migrations/*_school_feed.sql, BP app school-feed 02): a school's page as a
// feed, the Events team_page picks for the school as Town cards with their activity: coming soonest first with
// yesterday's finals on top, then 30 days back newest first, read by anyone. PGlite: `npm install && npm test` here.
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
const { rows: [{ uuid }] } = await db.query(`select uuid from public.teams where id = 'apollo'`);
const soccer = (await db.query(
  `select id from public.team_activities where team_id = 'apollo' and name = 'Girls Soccer'`)).rows[0].id;
const feed = async () => {
  await db.exec('set role anon');
  try { return (await db.query(`select public.school_feed($1) f`, [uuid])).rows[0].f; }
  finally { await db.exec('reset role'); }
};

test("a school's feed: coming soonest first under yesterday's final, then 30 days back newest first, as cards", async () => {
  assert.deepEqual(await feed(), { coming: [], past: [] }, 'nothing yet is two empty lists');
  await db.query(`insert into public.club_events (status, title, sport, team_ids, event_date, start_time, final_score)
    values ('approved', 'G+5', 'Girls Soccer', array['apollo', 'albany'], $1, '6 PM', null),
           ('approved', 'G+0 late', 'Girls Soccer', array['apollo', 'tech'], $2, '7 PM', null),
           ('approved', 'G+0 early', 'Girls Soccer', array['apollo', 'tech'], $2, '11 AM', null),
           ('approved', 'G-1 final', 'Girls Soccer', array['apollo', 'albany'], $3, '6 PM', '{2,1}'),
           ('approved', 'G-3', 'Girls Soccer', array['apollo', 'tech'], $4, '6 PM', '{0,1}'),
           ('approved', 'G-20', 'Girls Soccer', array['apollo', 'tech'], $5, '6 PM', '{3,1}'),
           ('approved', 'G-40', 'Girls Soccer', array['apollo', 'tech'], $6, '6 PM', '{3,1}'),
           ('pending', 'G+1 pending', 'Girls Soccer', array['apollo', 'tech'], $7, '6 PM', null)`,
    [townDay(5), townDay(0), townDay(-1), townDay(-3), townDay(-20), townDay(-40), townDay(1)]);
  await db.query(`insert into public.club_events (status, title, event_date, start_time, activity_team, activity_name)
    values ('approved', 'Soccer banquet', $1, '6 PM', 'apollo', 'Girls Soccer')`, [townDay(3)]);

  const { coming, past } = await feed();
  assert.deepEqual(coming.map((c) => c.title), ['G-1 final', 'G+0 early', 'G+0 late', 'Soccer banquet', 'G+5'],
    "yesterday's final first, then by day and real start time (11 AM before 7 PM); the pending game is not shown");
  assert.deepEqual(past.map((c) => c.title), ['G-3', 'G-20'], 'newest first, nothing older than 30 days');
  assert.ok([...coming, ...past].every((c) => c.activity === soccer), 'each card carries its activity');
  assert.ok(coming[0].game && coming[3].game == null, 'a game carries its game, the banquet none');
});

test('a team that is not local has no feed', async () => {
  const { rows: [{ uuid: albany }] } = await db.query(`select uuid from public.teams where id = 'albany'`);
  await db.exec('set role anon');
  const { rows: [{ f }] } = await db.query(`select public.school_feed($1) f`, [albany]);
  await db.exec('reset role');
  assert.equal(f, null);
});
