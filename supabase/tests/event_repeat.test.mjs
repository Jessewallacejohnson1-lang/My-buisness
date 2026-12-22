// Fixed stories for Repeat on a new Event (supabase/migrations/*_event_repeat.sql; BP app backlog 100): each date of a
// repeating Event is its own row with one series link, and the instant check counts the whole series as one of the
// day's 10, so an Every day series of 93 dates goes through whole, while a series can't carry other Events past the
// 10. Run: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';
import { signedIn } from './as.mjs';
import { townDay } from './town_day.mjs';

const db = await realDatabase();
const as = signedIn(db);
const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const series = (n) => `00000000-0000-0000-5e71-${String(n).padStart(12, '0')}`;
const [HOST, OTHER, PAL] = [1, 2, 3].map(id);
await people(db, HOST, OTHER, PAL);
await db.query(`insert into public.town_profiles (user_id, display_name)
                select unnest($1::uuid[]), unnest(array['Hana Host', 'Olly Other', 'Pat Pal'])`, [[HOST, OTHER, PAL]]);

let n = 1000;
/** `who` inserts pending Events through the app's own rules, as New event's Share does: one insert for every date. */
async function newEvents(who, rows) {
  const full = rows.map((extra) => ({ id: id(++n), submitted_by: who, kind: 'event', category: 'other',
    title: 'Holiday Lights Walk', event_date: townDay(3), start_time: '18:00', location: 'Millstream Park', ...extra }));
  const cols = Object.keys(full[0]);
  const values = full.flatMap(Object.values);
  const tuples = full.map((_, r) => `(${cols.map((_, c) => `$${r * cols.length + c + 1}`).join(', ')})`);
  await as(who, `insert into public.club_events (${cols.join(', ')}) values ${tuples.join(', ')}`, values);
  return full.map((r) => r.id);
}
const claim = async (event, who = HOST) =>
  (await db.query('select public.claim_submit($1, $2) as ok', [event, who])).rows[0].ok;
/** Every day for `days` days from 3 days on, one series. */
const everyDay = (link, days, extra = {}) =>
  Array.from({ length: days }, (_, d) => ({ series_id: link, event_date: townDay(3 + d), ...extra }));
const clear = () => db.query('delete from public.club_events where submitted_by = any ($1)', [[HOST, OTHER, PAL]]);

test('an Every day series of 93 dates goes through the check whole, as one of the day\'s 10', async () => {
  await clear();
  const dates = await newEvents(HOST, everyDay(series(1), 93));
  for (const ev of dates) assert.equal(await claim(ev), true, `date ${ev}`);
  // 9 one-offs still go: the series was one.
  for (let i = 0; i < 9; i++) assert.equal(await claim((await newEvents(HOST, [{ title: `One-off ${i}` }]))[0]), true, `one-off ${i}`);
  assert.equal(await claim((await newEvents(HOST, [{ title: 'Eleventh' }]))[0]), false, 'the 11th is refused');
});

test('a series that starts with the day\'s 10 used waits, every date of it', async () => {
  await clear();
  for (let i = 0; i < 10; i++) assert.equal(await claim((await newEvents(HOST, [{ title: `One-off ${i}` }]))[0]), true);
  const dates = await newEvents(HOST, everyDay(series(2), 3));
  for (const ev of dates) assert.equal(await claim(ev), false, 'not counted yet, so it counts as the 11th');
});

test('a series carries only its own Event: one title, one poster, a day each, 93 dates at most', async () => {
  await clear();
  for (let i = 0; i < 9; i++) await claim((await newEvents(HOST, [{ title: `One-off ${i}` }]))[0]);
  const [first, second] = await newEvents(HOST, everyDay(series(3), 2));
  assert.equal(await claim(first), true, 'the series is the 10th');
  assert.equal(await claim(second), true, 'its next date rides on it');
  const [renamed] = await newEvents(HOST, [{ series_id: series(3), title: 'Something else', event_date: townDay(20) }]);
  assert.equal(await claim(renamed), false, 'another title in the series counts, and the 10 are used');
  const [sameDay] = await newEvents(HOST, [{ series_id: series(3), event_date: townDay(3) }]);
  assert.equal(await claim(sameDay), false, 'a second row on a day the series has');
  const [theirs] = await newEvents(OTHER, [{ series_id: series(3), event_date: townDay(30) }]);
  assert.equal(await claim(theirs, OTHER), false, 'nobody else\'s row joins the series');
  const [after] = await newEvents(HOST, [{ series_id: series(3), event_date: townDay(31) }]);
  assert.equal(await claim(after), true, 'its own next date still rides on it');

  await clear();
  for (let i = 0; i < 9; i++) await claim((await newEvents(HOST, [{ title: `One-off ${i}` }]))[0]);
  const long = await newEvents(HOST, everyDay(series(4), 94));
  for (const ev of long.slice(0, 93)) assert.equal(await claim(ev), true);
  assert.equal(await claim(long[93]), false, 'a 94th date counts, and the 10 are used');
});

test('on a fresh day too, a link carries only one Event: other titles under it are refused, not counted once', async () => {
  await clear();
  const [first, second] = await newEvents(HOST, everyDay(series(7), 2));
  assert.equal(await claim(first), true);
  const others = await newEvents(HOST, Array.from({ length: 5 }, (_, i) =>
    ({ series_id: series(7), title: `Spam ${i}`, event_date: townDay(40 + i) })));
  for (const ev of others) assert.equal(await claim(ev), false, 'another title under the link');
  assert.equal(await claim(second), true, 'the series\' own date still goes');
  const long = await newEvents(HOST, everyDay(series(8), 94));
  for (const ev of long.slice(0, 93)) assert.equal(await claim(ev), true);
  assert.equal(await claim(long[93]), false, 'a 94th date, with the day\'s 10 far from used');
});

test('a post never carries a series', async () => {
  await clear();
  const [post] = await newEvents(HOST, [{ kind: 'post', title: 'Hello', event_date: null, start_time: null,
                                          location: null, series_id: series(5) }]);
  assert.equal(await claim(post), false);
});

test('each date is its own Event: canceled alone, the rest stay', async () => {
  await clear();
  const dates = await newEvents(HOST, everyDay(series(6), 3, { friends_only: false }));
  for (const ev of dates) { assert.equal(await claim(ev), true); }
  await db.query(`update public.club_events set status = 'approved' where id = any ($1)`, [dates]);
  await db.query(`update public.club_events set cancelled_at = now() where id = $1`, [dates[1]]);
  const left = (await db.query(`select id from public.club_events where series_id = $1 and cancelled_at is null order by event_date`,
    [series(6)])).rows.map((r) => r.id);
  assert.deepEqual(left, [dates[0], dates[2]]);
});
