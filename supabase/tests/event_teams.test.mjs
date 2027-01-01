// The local teams that play in an Event, on its card (supabase/migrations/*_event_teams.sql, BP app team-pages 15):
// a row for each sport with a page here, the home side first, a co-op's schools A to Z, read by anyone. PGlite.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';
import { townDay } from './town_day.mjs';

const db = await realDatabase();
await db.exec(`
  insert into public.teams (id, name, short_name, local, school_name, town) values
    ('row-high', 'Row High', 'Row High', true, 'Row High School', null), ('row-east', 'Row East', 'East', true, null, null),
    ('row-abbey', 'Row Abbey', 'Abbey', true, null, null), ('row-coop', 'Row Co-op', 'Row Co-op', false, null, null),
    ('row-away', 'Row Away', 'Away', false, null, null),
    ('row-joes', 'Row Joes', 'Joes', true, null, 'St. Joseph'), ('row-nines', 'Row Nines', 'Nines', true, null, 'Sartell');
  insert into public.team_activities (team_id, name, kind, sort, coop) values
    ('row-high', 'Swim & Dive - Boys', 'sport', 1, null), ('row-high', 'Basketball - Boys', 'sport', 2, null),
    ('row-high', 'Speech', 'club', 3, null),
    ('row-east', 'Boys Swim & Dive', 'sport', 1, 'row-coop'), ('row-abbey', 'Boys Swim & Dive', 'sport', 1, 'row-coop'),
    ('row-east', 'Boys Basketball', 'sport', 2, null),
    ('row-away', 'Boys Basketball', 'sport', 1, null),
    ('row-joes', 'Baseball', 'sport', 1, null), ('row-nines', 'Baseball', 'sport', 1, null);
`);
const event = async (fields) => (await db.query(
  `insert into public.club_events (status, title, event_date, start_time, sport, team_ids, activity_name, activity_team, meet_teams)
   values ('approved', 'Rows', $1, '6 PM', $2, $3, $4, $5, $6) returning id`,
  [townDay(7), fields.sport ?? null, fields.team_ids ?? null, fields.activity_name ?? null, fields.activity_team ?? null,
   fields.meet_teams ?? null])).rows[0].id;
const teams = async (id) => {
  await db.exec('set role anon');
  try { return (await db.query('select card from private.event_cards($1)', [[id]])).rows[0].card.teams; }
  finally { await db.exec('reset role'); }
};
const shorts = async (fields) => (await teams(await event(fields))).map((r) => r.team.short);

test('one local team: its activity, and its school as team_season says it, for a signed-out reader', async () => {
  const [row, ...more] = await teams(await event({ sport: 'Boys Basketball', team_ids: ['row-away', 'row-high'] }));
  assert.deepEqual(more, [], 'the visitor with no page here gets no row');
  const activity = (await db.query(
    `select a.id, t.uuid from public.team_activities a join public.teams t on t.id = a.team_id
     where a.team_id = 'row-high' and a.name = 'Basketball - Boys'`)).rows[0];
  assert.deepEqual(row, { id: activity.id, name: 'Basketball - Boys', town: null,
    team: { id: activity.uuid, slug: 'row-high', name: 'Row High School', short: 'Row High', logo: null, colors: row.team.colors } });
  const page = (await db.query('select public.team_season($1) p', [activity.id])).rows[0].p;
  assert.deepEqual(row.team, page.team, 'the same school its own page opens with');
});

test('two local teams: the home side first, whichever that is', async () => {
  assert.deepEqual(await shorts({ sport: 'Boys Basketball', team_ids: ['row-high', 'row-east'] }), ['Row High', 'East']);
  assert.deepEqual(await shorts({ sport: 'Boys Basketball', team_ids: ['row-east', 'row-high'] }), ['East', 'Row High']);
});

test('a co-op gives each of its schools, A to Z, on its own side of the game', async () => {
  assert.deepEqual(await shorts({ sport: 'Boys Swim', team_ids: ['row-high', 'row-coop'] }), ['Row High', 'Abbey', 'East']);
  assert.deepEqual(await shorts({ sport: 'Boys Swim', team_ids: ['row-coop', 'row-high'] }), ['Abbey', 'East', 'Row High']);
});

test('a JV game has the same rows as the varsity one', async () => {
  assert.deepEqual(await shorts({ sport: 'Boys Basketball · JV', team_ids: ['row-high', 'row-east'] }), ['Row High', 'East']);
});

test("a town team's row says its town, at home and away", async () => {
  const rows = await teams(await event({ sport: 'Baseball', team_ids: ['row-nines', 'row-joes'] }));
  assert.deepEqual(rows.map((r) => [r.team.short, r.town]), [['Nines', 'Sartell'], ['Joes', 'St. Joseph']]);
});

test('a meet of many: the team it was found for first, then the rest as the meet names them', async () => {
  assert.deepEqual(await shorts({ activity_name: 'Boys Swim', activity_team: 'row-high', meet_teams: ['row-coop', 'row-away'] }),
    ['Row High', 'Abbey', 'East']);
  assert.deepEqual(await shorts({ activity_name: 'Boys Swim', meet_teams: ['row-coop', 'row-high'] }), ['Abbey', 'East', 'Row High']);
});

test('no rows: a game between schools with no page here, a club, an Event that is no sport', async () => {
  assert.deepEqual(await shorts({ sport: 'Boys Basketball', team_ids: ['row-away', 'row-coop'] }), []);
  assert.deepEqual(await shorts({ activity_name: 'Speech', activity_team: 'row-high' }), []);
  assert.deepEqual(await shorts({}), []);
});
