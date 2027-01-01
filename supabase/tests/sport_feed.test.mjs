// A sport's own feed (supabase/migrations/*_sport_feed.sql, BP app school-search 15): its coming games, finals, other
// Events and News as Town cards, read by anyone. Run: `npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const as = signedIn(db);
const FAN = '00000000-0000-0000-0000-0000000015a1';

async function event(title, { sport = null, teams = null, days = 0, start = '7 PM', level = 'high_school', tags = null,
                              category = 'watch_sports', more = '' } = {}) {
  await db.exec('reset role');
  const { rows: [{ id }] } = await db.query(
    `insert into public.club_events (kind, title, event_date, start_time, source_name, status, description, location,
                                     category, interests, interests_tagged_at, sport, team_ids, importance)
     values ('event', $1, (now() at time zone 'America/Chicago')::date + $2::int, $3, 'Bound', 'approved',
             'A home game.', 'The gym', $4, array[$4, $5], now(), $6, $7, 3)
     returning id`, [title, days, start, category, level, sport, teams]);
  if (more) await db.query(`update public.club_events set ${more} where id = $1`, [id]);
  if (tags) await db.query('insert into private.card_tags (event_id, words) values ($1, $2)', [id, tags]);
  return id;
}
const game = (title, teams, o = {}) => event(title, { sport: 'Boys Basketball', teams, ...o });
const feed = async (who, words = ['basketball']) =>
  (await as(who, 'select public.sport_feed($1) f', [words]))[0].f;
const titles = (rows) => rows.map((r) => r.card.title);

await db.exec(`reset role; insert into public.teams (id, name, short_name, local) values
  ('sartell', 'Sartell', 'Sartell', true), ('apollo', 'Apollo', 'Apollo', true), ('tech', 'Tech', 'Tech', true),
  ('sju', 'SJU', 'SJU', true), ('st-olaf', 'St. Olaf', 'St. Olaf', false) on conflict do nothing`);
await game('Apollo vs Tech', ['apollo', 'tech'], { start: '7:15 PM' });
await game('Sartell vs Tech', ['sartell', 'tech'], { start: '7:30 PM' });
await game('SJU vs St. Olaf', ['sju', 'st-olaf'], { start: '8 PM', level: 'campus' });
await game('Tech at Sartell, away', ['tech', 'sartell'], { days: 2, more: 'followers_only = true' });
await game('Apollo vs Sartell in 13', ['apollo', 'sartell'], { days: 13 });
await game('Apollo vs Sartell in 14', ['apollo', 'sartell'], { days: 14 });
await game('Apollo vs Tech · JV', ['apollo', 'tech'], { more: 'followers_only = true' });
// Below varsity: today's, sent in no order, one with its teams turned round; then those that must stay out.
const below = (title, level, o = {}) => event(title, { sport: `Boys Basketball · ${level}`, teams: ['apollo', 'tech'],
                                                       more: 'followers_only = true', ...o });
await below('AT C2', 'C2-squad', { start: '4 PM' });
await below('AT C', 'C-squad', { start: '4 PM' });
await below('AT JV', 'JV', { teams: ['tech', 'apollo'], start: '5:45 PM' });
const atB = await below('AT B', 'B-squad', { start: '5:45 PM' });
await below('AT 9th', '9th');
await below('AT JV tomorrow', 'JV', { days: 1 });
await below('AT JV called off', 'JV', { more: 'cancelled_at = now()' });
await below('AT JV yesterday', 'JV', { days: -1, more: `final_score = '{50,48}'` });
await event('AT girls JV', { sport: 'Girls Basketball · JV', teams: ['apollo', 'tech'] });
await below('ST JV', 'JV', { teams: ['sartell', 'sju'] });
await game('Doubleheader, second', ['apollo', 'sartell'], { days: 13, start: '8:30 PM' });
await below('AS JV in 13', 'JV', { teams: ['apollo', 'sartell'], days: 13 });
await game('North vs South · MS', ['apollo', 'tech'], { level: 'middle_school' });
await game('Called off', ['apollo', 'tech'], { more: 'cancelled_at = now()' });
await game('Friends only', ['apollo', 'tech'], { more: 'friends_only = true' });
await game('Final yesterday', ['apollo', 'tech'], { days: -1, more: `final_score = '{61,58}'` });
await game('Final 10 back', ['apollo', 'tech'], { days: -10, more: `final_score = '{40,38}'` });
await game('Final 11 back', ['apollo', 'tech'], { days: -11, more: `final_score = '{40,38}'` });
await game('Yesterday, no final', ['apollo', 'tech'], { days: -1 });
await event('Girls Hockey game', { sport: 'Girls Hockey', teams: ['apollo', 'tech'] });
await event('Holiday Classic', { tags: ['boysbasketball'], days: 3, more: 'followers_only = true' });
await event('Classic in 20', { tags: ['basketball'], days: 20 });
await event('Youth hoops', { tags: ['basketball'], days: 40, category: 'play_sports' });
await event('Family night', { tags: ['basketball'], days: 1, category: 'families_kids', more: 'followers_only = true' });
await event('Skin care class', { tags: ['skincare'], days: 1, category: 'health' });
await event('Film night', { tags: ['soundtrack'], days: 1, category: 'arts' });
await event('Section meet', { tags: ['trackandfield'], days: 1 });
await event('Alpine race', { tags: ['alpineskiing'], days: 1 });
await event('Golf scramble', { tags: ['boysgolf'], days: 1 });
await db.exec(`reset role;
  insert into public.board_items (id, title, blurb, category, source_name, source_url, status, published_at, created_at) values
    ('00000000-0000-0000-0000-0000000015b1', 'Sartell tops Tech', 'A win.', 'school', 'Sartell', 'https://example.com/1', 'published', now() - interval '20 days', now() - interval '20 days'),
    ('00000000-0000-0000-0000-0000000015b2', 'Old hoops story', 'Long ago.', 'school', 'Sartell', 'https://example.com/2', 'published', now() - interval '40 days', now() - interval '40 days'),
    ('00000000-0000-0000-0000-0000000015b3', 'Hockey story', 'Ice.', 'school', 'Sartell', 'https://example.com/3', 'published', now() - interval '1 day', now() - interval '1 day');
  insert into private.card_tags (news_id, words) values
    ('00000000-0000-0000-0000-0000000015b1', array['girlsbasketball']),
    ('00000000-0000-0000-0000-0000000015b2', array['basketball']),
    ('00000000-0000-0000-0000-0000000015b3', array['hockey'])`);
await people(db, FAN);
await db.query(`insert into public.town_follows (follower_id, target_type, target_id)
                select $1, 'team', uuid from public.teams where id = 'sartell'`, [FAN]);

test('coming games: by day, college before high school, then start time; an away game too; no JV, C-squad, middle school, called off, friends-only, other sport or day 14', async () => {
  const f = await feed(null);
  assert.deepEqual(titles(f.games), ['SJU vs St. Olaf', 'Apollo vs Tech', 'Sartell vs Tech', 'Tech at Sartell, away',
                                     'Apollo vs Sartell in 13', 'Doubleheader, second']);
  assert.deepEqual(f.games.map((r) => r.level), [1, 2, 2, 2, 2, 2]);
  assert.equal(f.games[0].card.game.teams.length, 2, 'each card carries its game');
});

const levels = (f, title) => f.games.find((r) => r.card.title === title).levels.map((l) => [l.level, l.card.title]);

test("a varsity game carries that day's lower games of its two teams and sport, JV first; read by anyone, though Town keeps them for followers", async () => {
  const f = await feed(null);
  assert.deepEqual(levels(f, 'Apollo vs Tech'), [['JV', 'AT JV'], ['B-squad', 'AT B'], ['C-squad', 'AT C'], ['C2-squad', 'AT C2']]);
  assert.deepEqual(levels(f, 'Sartell vs Tech'), [], 'another pair has none');
  assert.equal(f.games.find((r) => r.card.title === 'Apollo vs Tech').levels[0].card.game.teams.length, 2, 'each opens as its own game');
});

test('a lower game with no varsity game that day, 9th grade, a called-off one and a past one show nowhere, and Scores stay varsity', async () => {
  const all = JSON.stringify(await feed(null));
  for (const out of ['AT 9th', 'AT JV tomorrow', 'AT JV called off', 'AT JV yesterday', 'AT girls JV', 'ST JV']) {
    assert.ok(!all.includes(out), out);
  }
});

test('two games of one pair on a day carry the lower games once, on the first', async () => {
  const f = await feed(null);
  assert.deepEqual(levels(f, 'Apollo vs Sartell in 13'), [['JV', 'AS JV in 13']]);
  assert.deepEqual(levels(f, 'Doubleheader, second'), []);
});

test('a lower game a neighbour hid is gone for them alone', async () => {
  await as(FAN, 'select public.set_not_interested($1)', [atB]);
  assert.deepEqual(levels(await feed(FAN), 'Apollo vs Tech').map((l) => l[0]), ['JV', 'C-squad', 'C2-squad']);
  assert.equal(levels(await feed(null), 'Apollo vs Tech').length, 4);
});

test("a followed team's game comes first inside its level", async () => {
  assert.deepEqual(titles((await feed(FAN)).games).slice(0, 3), ['SJU vs St. Olaf', 'Sartell vs Tech', 'Apollo vs Tech']);
});

test('scores: finals from 10 days back, newest day first; a past game with no final is nowhere', async () => {
  const f = await feed(null);
  assert.deepEqual(titles(f.scores), ['Final yesterday', 'Final 10 back']);
  assert.ok(![...f.games, ...f.events].some((r) => r.card.title === 'Yesterday, no final'));
});

test("the sport's other Events come by Tag: one to watch for 13 days, followers-only or not; one to join for 60; a followers-only one that is neither stays out", async () => {
  const f = await feed(null);
  assert.deepEqual(f.events.map((r) => [r.card.title, r.watch]), [['Holiday Classic', true], ['Youth hoops', false]]);
});

test('a Tag names a sport by its own word: track takes trackandfield and not soundtrack, skiing takes alpineskiing, ski not skincare, golf takes boysgolf', async () => {
  assert.deepEqual(titles((await feed(null, ['track'])).events), ['Section meet']);
  assert.deepEqual(titles((await feed(null, ['ski', 'skiing'])).events), ['Alpine race']);
  assert.deepEqual(titles((await feed(null, ['golf'])).events), ['Golf scramble']);
});

test("a word that is no sport's asks nothing: not another Tag, not an empty word", async () => {
  for (const words of [['soundtrack'], ['skincare'], [''], [], ['%']]) {
    assert.deepEqual(await feed(null, words), { games: [], scores: [], events: [], news: [] }, JSON.stringify(words));
  }
});

test("the sport's News of the last 30 days, as the Town feed's News row", async () => {
  const { news } = await feed(null);
  assert.deepEqual(news.map((n) => n.title), ['Sartell tops Tech']);
  assert.equal(news[0].kind, 'news');
  assert.equal(news[0].source_url, 'https://example.com/1');
});

test('nobody reads the Tags themselves, and the Tag helper answers ids alone', async () => {
  await assert.rejects(as(null, 'select * from private.card_tags'));
  const rows = await as(null, `select * from private.sport_tagged(array['hockey'])`);
  assert.deepEqual(Object.keys(rows[0]).sort(), ['event_id', 'news_id']);
});
