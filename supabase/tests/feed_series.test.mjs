// The signed-in Town feed works out half as many Events (BP app launch-ready 35): only what can still be on the feed,
// only the games that can pass its game and Varsity rules for this reader, and each series' wording from a 5-minute
// copy. The same feed as before, for every reader and roll, with the copy fresh and with it stale. Run: `npm test` in
// this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { realDatabase, people, migrations } from './fixture.mjs';
import { signedIn } from './as.mjs';
import { townDay } from './town_day.mjs';

const db = await realDatabase();
const as = signedIn(db);
const [FAN, SCHOOL, PLAIN, COLLEGE, TEEN] = ['a', 'b', 'c', 'd', 'e'].map((x) => `00000000-0000-0000-0000-0000000035${x}0`);

// The feed as it was: town_feed from the migration before this one, as private.town_feed_old.
const before = readFileSync(join(migrations, '20261209043750_feed_card_copy.sql'), 'utf8');
const old = before.match(/create function private\.town_feed\([\s\S]*?\n\$\$;\n/)[0]
  .replace('create function private.town_feed(', 'create function private.town_feed_old(');
await db.exec(old);
await db.exec('grant execute on function private.town_feed_old to anon, authenticated');

await people(db, FAN, SCHOOL, PLAIN, COLLEGE, TEEN);
await db.query(`insert into public.town_profiles (user_id, display_name, interests, birthday) values
  ($1, 'Fan', '{sports}', null), ($2, 'School', '{sports,music}', null), ($3, 'Plain', '{dining}', null),
  ($4, 'College', '{college,town_meetings}', null), ($5, 'Teen', '{middle_school,sports}', $6)`,
  [FAN, SCHOOL, PLAIN, COLLEGE, TEEN, townDay(-14 * 365)]);
await db.exec(`
  insert into public.teams (id, name, short_name, local, school_name) values
    ('apollo', 'Apollo', 'Apollo', true, 'Apollo High School') on conflict (id) do nothing;
  insert into public.teams (id, name, short_name, local) values
    ('tech', 'Tech', 'Tech', true), ('albany', 'Albany', 'Albany', false) on conflict (id) do nothing;`);
const soccer = (await db.query(`select id from public.team_activities where team_id = 'apollo' and name = 'Girls Soccer'`))
  .rows[0].id;
const tech = (await db.query(`select uuid from public.teams where id = 'tech'`)).rows[0].uuid;
await db.query(`insert into public.town_follows (follower_id, target_type, target_id) values
  ($1, 'activity', $2), ($3, 'team', $4), ($5, 'team', $4)`, [FAN, soccer, SCHOOL, tech, TEEN]);

const ABOUT = 'A neighbourly evening, open to everyone in town, with something for every age.';
async function add(title, days, more = {}) {
  const cols = { title, event_date: townDay(days), start_time: '7 PM', source_name: more.source ?? title, status: 'approved',
                 description: ABOUT, location: 'Town hall', ...more };
  delete cols.source;
  const keys = Object.keys(cols);
  await db.query(`insert into public.club_events (${keys.join(', ')}) values (${keys.map((_, i) => `$${i + 1}`).join(', ')})`,
                 keys.map((k) => cols[k]));
}
// A weekly series over the last weeks and the next; a one-off; a show that runs on; a game finished yesterday.
for (const d of [-35, -28, -21, -14, -7, 0, 7, 14]) await add('Legion bingo', d, { source: 'Legion' });
await add('Winter concert', 3);
await add('Art show', -20, { end_at: new Date(Date.now() + 10 * 86400e3).toISOString(), start_time: null, all_day: true });
await add('Long ago fair', -40);
const game = (days, title, teams, more = {}) =>
  add(title, days, { source: 'MSHSL', sport: 'Girls Soccer', team_ids: teams, start_time: '5 PM', ...more });
await game(-1, 'Apollo Girls Soccer vs Albany', ['apollo', 'albany'], { final_score: [2, 1] });
await game(2, 'Apollo Girls Soccer vs Tech', ['apollo', 'tech']);
await game(4, 'Tech Girls Soccer vs Albany', ['tech', 'albany']);
await game(5, 'Apollo vs Tech · JV', ['apollo', 'tech']);
await game(6, 'Albany vs Tech, the final', ['albany', 'tech'], { importance: 5 });
await game(9, 'Sartell vs Albany', ['albany', 'sartell']);
await add('Apollo banquet', 8, { followers_only: true, activity_team: 'apollo' });
await add('Campus lecture', 3, { interests: ['college'], interests_tagged_at: new Date().toISOString() });
await add('Middle school meet', 5, { interests: ['middle_school', 'watch_sports'], interests_tagged_at: new Date().toISOString(),
                                     team_ids: ['tech', 'albany'], source: 'Tech Middle School' });

const NOW = new Date().toISOString();
// But `one_activity`, which the feed says since added-pill 09 (its own story is in town_feed.test.mjs).
const read = (fn, who, roll, later = false) => as(who,
  `select id, recurrence, reason, reason_name, leaves_at, score, card - 'one_activity' as card from private.${fn}($1::timestamptz, true, null, $2, $3, null)`,
  [NOW, later, roll]);
const titles = (rows) => rows.map((r) => r.card?.title).filter(Boolean);

async function sameForEveryone(label) {
  for (const who of [null, FAN, SCHOOL, PLAIN, COLLEGE, TEEN]) {
    for (const [roll, later] of [[1, false], [2, false], [null, false], [null, true]]) {
      const was = await read('town_feed_old', who, roll, later);
      if (!later) assert.ok(was.length > 0, `${label}: ${who} has a feed`);
      assert.deepEqual(await read('town_feed', who, roll, later), was, `${label}: ${who}, roll ${roll}, later ${later}`);
    }
  }
}

test('with the copy not built yet, the feed works the wording out and is the same as before for everyone', async () => {
  assert.equal((await db.query('select count(*)::int as n from private.feed_series_copy')).rows[0].n, 0);
  await sameForEveryone('stale');
});

test('with the copy fresh, the same feed as before for everyone', async () => {
  await db.exec('refresh materialized view concurrently private.feed_series_copy');
  await sameForEveryone('fresh');
});

test('what the rules keep still shows: a followed game, the Big game, the weekly wording, a running show', async () => {
  const fan = titles(await read('town_feed', FAN, 1));
  const plain = titles(await read('town_feed', PLAIN, 1));
  assert.ok(fan.includes('Apollo Girls Soccer vs Tech'), 'the activity followed');
  assert.ok(!plain.includes('Apollo Girls Soccer vs Tech'), 'not followed: no game');
  assert.ok(plain.includes('Albany vs Tech, the final'), 'a Big game for all');
  assert.ok(!titles(await read('town_feed', SCHOOL, 1)).includes('Apollo vs Tech · JV'), 'Varsity only, followed or not');
  assert.ok(plain.includes('Art show'), 'started weeks ago, runs on');
  const bingo = (await read('town_feed', PLAIN, 1)).find((r) => r.card?.title === 'Legion bingo');
  assert.ok(bingo?.recurrence, 'the weekly wording, from its past weeks');
});

test('the copy is the same for everyone: no reader can read it, only through feed_series', async () => {
  await assert.rejects(as(PLAIN, 'select * from private.feed_series_copy'));
  assert.ok((await as(PLAIN, 'select * from private.feed_series(now())')).length > 0);
});
