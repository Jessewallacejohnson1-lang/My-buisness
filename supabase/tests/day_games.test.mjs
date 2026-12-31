// Today's games on Search's Sports page (BP app game-card 45): every public game of a day, school games too, whatever
// the Event calendar leaves out; a followed team's first, then by start time. Run: `npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const as = signedIn(db);
const FAN = '00000000-0000-0000-0000-0000000045a1';

async function game(title, teams, { start = '7 PM', level = 'high_school', days = 0, more = '' } = {}) {
  await db.exec('reset role');
  const { rows } = await db.query(
    `insert into public.club_events (kind, title, event_date, start_time, source_name, status, description, location,
                                     interests, interests_tagged_at, sport, team_ids, importance)
     values ('event', $1, (now() at time zone 'America/Chicago')::date + $2::int, $3, 'Bound', 'approved',
             'A home game.', 'The gym', array['watch_sports', $4], now(), 'Boys Basketball', $5, 3)
     returning id`, [title, days, start, level, teams]);
  if (more) await db.query(`update public.club_events set ${more} where id = $1`, [rows[0].id]);
  return rows[0].id;
}
const titles = async (who) => (await as(who, 'select card from public.get_day_games()')).map((r) => r.card.title);

await db.exec(`reset role; insert into public.teams (id, name, short_name, local) values
  ('sartell', 'Sartell', 'Sartell', true), ('apollo', 'Apollo', 'Apollo', true), ('tech', 'Tech', 'Tech', true),
  ('rocori', 'ROCORI', 'ROCORI', true), ('sju', 'SJU', 'SJU', true), ('st-olaf', 'St. Olaf', 'St. Olaf', false),
  ('north', 'North', 'North', true), ('south', 'South', 'South', true) on conflict do nothing`);
await game('Apollo vs Tech', ['apollo', 'tech'], { start: '7:15 PM' });
await game('ROCORI vs Apollo', ['rocori', 'apollo'], { start: '6 PM' });
await game('Sartell vs Tech', ['sartell', 'tech'], { start: '7:30 PM' });
await game('SJU vs St. Olaf', ['sju', 'st-olaf'], { start: '8 PM', level: 'campus' });
await game('North vs South · MS', ['north', 'south'], { start: '4 PM', level: 'middle_school' });
await game('Sartell JV vs Tech', ['sartell', 'tech'], { more: 'followers_only = true' });
await game('Tech vs ROCORI, called off', ['tech', 'rocori'], { more: 'cancelled_at = now()' });
await game('Apollo vs Sartell tomorrow', ['apollo', 'sartell'], { days: 1 });
await people(db, FAN);
await db.query(`insert into public.town_follows (follower_id, target_type, target_id)
                select $1, 'team', uuid from public.teams where id in ('sartell', 'north')`, [FAN]);

test("a day's games, school games the calendar leaves out too, college first, then high school, each by start time; none for followers alone, called off or another day; middle school's for its followers", async () => {
  assert.deepEqual(await titles(null), ['SJU vs St. Olaf', 'ROCORI vs Apollo', 'Apollo vs Tech', 'Sartell vs Tech']);
  const cal = (await as(null, 'select card from public.get_town_calendar()')).map((r) => r.card.title);
  assert.ok(!cal.includes('Apollo vs Tech'), 'the Event calendar leaves it out');
});

test("a followed team's game comes first inside its level", async () => {
  assert.deepEqual(await titles(FAN),
                   ['SJU vs St. Olaf', 'Sartell vs Tech', 'ROCORI vs Apollo', 'Apollo vs Tech', 'North vs South · MS']);
});

test('each game carries its level: 1 college, 2 high school, 3 middle school', async () => {
  const rows = await as(FAN, 'select card, level from public.get_day_games()');
  assert.deepEqual(rows.map((r) => r.level), [1, 2, 2, 2, 3]);
});

test('a game from a host you muted stays out', async () => {
  await db.exec('reset role');
  await db.query(`insert into public.feed_mutes (user_id, host, name) values ($1, 'Bound', 'Bound')`, [FAN]);
  assert.deepEqual(await titles(FAN), []);
  await db.exec('reset role; delete from public.feed_mutes');
});

test('each card carries its game, for the chip', async () => {
  const [{ card }] = await as(null, 'select card from public.get_day_games() limit 1');
  assert.equal(card.game.teams.length, 2);
});

// A school's hockey plays as a co-op, a team of its own shared by schools, so its games never name the school. The Event
// calendar and who may see an Event counted these as the school's follower's; this list did not (BP app fast-reads 10).
test("a followed school's co-op games come first too, and the co-op's games of another sport do not", async () => {
  const NEIGHBOR = '00000000-0000-0000-0000-0000000045a2';
  await db.exec(`reset role; insert into public.teams (id, name, short_name, local) values
    ('coop-high', 'Coop High', 'Coop High', true), ('lakes', 'Lakes', 'Lakes', true);
    insert into public.team_activities (team_id, name, kind, sort, coop) values
    ('coop-high', 'Hockey - Boys', 'sport', 1, 'lakes')`);
  await game('Lakes vs Tech hockey', ['lakes', 'tech'], { start: '9 PM', more: `sport = 'Boys Hockey'` });
  await game('Lakes vs Tech basketball', ['lakes', 'tech'], { start: '10 PM' });
  await people(db, NEIGHBOR);
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id)
                  select $1, 'team', uuid from public.teams where id = 'coop-high'`, [NEIGHBOR]);
  assert.deepEqual(await titles(NEIGHBOR),
                   ['SJU vs St. Olaf', 'Lakes vs Tech hockey', 'ROCORI vs Apollo', 'Apollo vs Tech', 'Sartell vs Tech',
                    'Lakes vs Tech basketball']);
});
