// Fixed stories for school_feed (supabase/migrations/*_school_feed.sql, BP app school-feed 02): a school's page as a
// feed, the Events team_page picks for the school as Town cards with their activity: coming soonest first with
// yesterday's finals on top, then 30 days back newest first, read by anyone. PGlite: `npm install && npm test` here.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { migrations, realDatabase } from './fixture.mjs';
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

test("pages (school-feed 06): the first n rows as cards, the rest light, filled by id, join up to the whole feed", async () => {
  const whole = await feed();
  await db.exec('set role anon');
  try {
    const read = async (...args) => (await db.query(`select public.school_feed($1, $2, $3::uuid[]) f`, [uuid, ...args])).rows[0].f;
    const first = await read(2, null);
    const rows = [...first.coming, ...first.past];
    const all = [...whole.coming, ...whole.past];
    assert.deepEqual(rows.map((r) => r.id), all.map((c) => c.id), 'every row, in the same order and the same lists');
    assert.equal(first.coming.length, whole.coming.length);
    assert.deepEqual(rows.slice(0, 2), all.slice(0, 2), 'the first two whole cards');
    assert.deepEqual(rows.slice(2).map((r) => Object.keys(r).sort()), rows.slice(2).map(() => ['activity', 'event_date', 'id']),
      'the rest only id, activity and day');
    assert.deepEqual(rows.map((r) => r.event_date), all.map((c) => c.event_date), "a light row's day is its card's");

    const { cards } = await read(null, rows.slice(2).map((r) => r.id));
    const byId = new Map(cards.map((c) => [c.id, c]));
    assert.deepEqual(rows.map((r, i) => (i < 2 ? r : { ...byId.get(r.id), activity: r.activity })), all,
      'filled by id, the rows are the whole feed');
    assert.deepEqual((await read(0, null)).coming.map((r) => r.id), whole.coming.map((c) => c.id), 'none as cards: rows alone');
  } finally { await db.exec('reset role'); }

  // By id, only this school's own approved Events of the 30 days back on: not another school's, a pending one or an older one.
  const { rows: other } = await db.query(`insert into public.club_events (status, title, sport, team_ids, event_date, start_time)
    values ('approved', 'Tech only', 'Girls Soccer', array['tech', 'albany'], $1, '6 PM') returning id`, [townDay(2)]);
  const { rows: hidden } = await db.query(`select id from public.club_events where title in ('G+1 pending', 'G-40')`);
  await db.exec('set role anon');
  try {
    const ids = [...other, ...hidden].map((r) => r.id);
    assert.equal(hidden.length, 2);
    assert.deepEqual((await db.query(`select public.school_feed($1, null, $2::uuid[]) f`, [uuid, ids])).rows[0].f, { cards: [] });
  } finally { await db.exec('reset role'); }
});

test("team_activities' stored sport_base and sport_gender follow a change to either function (school-feed 06)", () => {
  // Postgres never recomputes a stored column when the function behind it changes: the migration that changes one
  // must refresh the rows (`update public.team_activities set name = name`), or activity_has_event reads old values.
  const since = '20261221201823_school_feed_pages.sql';
  const late = readdirSync(migrations).filter((f) => f.endsWith('.sql') && f > since);
  const stale = late.filter((f) => {
    const sql = readFileSync(join(migrations, f), 'utf8').toLowerCase();
    return /function\s+private\.sport_(base|gender)\s*\(/.test(sql) && !/update\s+public\.team_activities\s+set\s+name\s*=\s*name/.test(sql);
  });
  assert.deepEqual(stale, [], 'these change sport_base or sport_gender without refreshing team_activities');
});
