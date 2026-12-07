// The signed-out Event calendar is a copy built every 5 minutes (BP app town-feed 83): a signed-out read takes it,
// card for card what a signed-out build gives; a signed-in read builds its own. Run: `npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const as = signedIn(db);
const YOU = '00000000-0000-0000-0000-00000000083a';

async function add(title, days) {
  await db.exec('reset role');
  await db.query(
    `insert into public.club_events (kind, title, event_date, start_time, source_name, status, description, location)
     values ('event', $1, (now() at time zone 'America/Chicago')::date + $2::int, '7 PM', $1, 'approved',
             'A neighbourly evening, open to everyone in town.', 'Town hall')`, [title, days]);
}
const refresh = () => db.exec('reset role; refresh materialized view concurrently private.town_calendar_copy');
const titles = (rows) => rows.map((r) => r.card.title);

await people(db, YOU);
await add('Bingo night', 3);
await add('Art walk', 5);
await refresh();

test('a signed-out read is the copy, card for card what a signed-out build gives', async () => {
  const read = await as(null, 'select card from public.get_town_calendar()');
  const built = await as(null, 'select card from private.town_calendar_build(now())');
  assert.deepEqual(titles(read), ['Bingo night', 'Art walk']);
  assert.deepEqual(read, built);
});

test('a new Event reaches signed-out readers at the next refresh; a signed-in reader sees it at once', async () => {
  await add('Fish fry', 4);
  assert.deepEqual(titles(await as(null, 'select card from public.get_town_calendar()')), ['Bingo night', 'Art walk']);
  assert.deepEqual(titles(await as(YOU, 'select card from public.get_town_calendar()')),
                   ['Bingo night', 'Fish fry', 'Art walk']);
  await refresh();
  assert.deepEqual(titles(await as(null, 'select card from public.get_town_calendar()')),
                   ['Bingo night', 'Fish fry', 'Art walk']);
});

test('a read for another time than now builds, and no one may read the copy itself', async () => {
  await add('Pancake breakfast', 6);
  const later = await as(null, `select card from public.get_town_calendar(now() + interval '1 hour')`);
  assert.ok(titles(later).includes('Pancake breakfast'));
  await assert.rejects(as(null, 'select * from private.town_calendar_copy'));
  await assert.rejects(as(YOU, 'select * from private.town_calendar_copy'));
});

test('the job refreshes the copy every 5 minutes', async () => {
  const [{ cmd }] = (await db.query(`select cmd from fake.schedules where name = 'town-calendar'`)).rows;
  assert.match(cmd, /refresh materialized view concurrently private\.town_calendar_copy/);
});
