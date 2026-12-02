// One Series key (BP app docs/plans/codebase-health-3, ticket 13): a Series (one Event on many dates) is its title and
// host, worked out once by private.series_key, which the Town feed, the Event calendar's Not interested and the Event
// card's "Every Tuesday" all ask. The cases are series_cases.json, which the watch's Importance self-test
// (sources/scripts/importance.py) reads too, so neither side can drift. Run: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { realDatabase, people } from './fixture.mjs';
import { signedIn } from './as.mjs';
import { townDay } from './town_day.mjs';

const db = await realDatabase();
const as = signedIn(db);
const ME = '00000000-0000-0000-0000-00000000000a';
const { cases } = JSON.parse(readFileSync(new URL('./series_cases.json', import.meta.url)));

test('every shared case keys as the watch keys it', async () => {
  for (const c of cases) {
    const { rows: [{ key }] } = await db.query('select private.series_key($1, $2::uuid, $3, $4::uuid) as key',
                                               [c.title, c.club_id, c.source_name, c.submitted_by]);
    assert.equal(key, c.key, c.why);
  }
});

// Three weekly dates of one Event, the middle one's title with a doubled space.
async function weekly() {
  await db.exec(`reset role; reset request.jwt.claims; delete from public.feed_actions; delete from public.club_events;
                 delete from auth.users;`);
  await people(db, ME);
  const ids = [];
  for (const [title, days] of [['Trivia Night', 3], ['Trivia  Night', 10], ['Trivia Night', 17]]) {
    const { rows: [{ id }] } = await db.query(
      `insert into public.club_events (title, event_date, start_time, source_name, status, kind, location, description,
                                       importance, created_at)
       values ($1, $2, '7 PM', 'Bad Habit', 'approved', 'event', 'Bad Habit Brewing',
               'Teams of four, six rounds, prizes for the top three.', 3, '2026-09-01 12:00-05') returning id`,
      [title, townDay(days)]);
    ids.push(id);
  }
  return ids;
}

test('a date whose title has a doubled space is one of its Series in every reader', async () => {
  const ids = await weekly();
  const feed = (await as(ME, `select card->>'title' as title from public.get_town_feed(now())`)).map((r) => r.title);
  assert.deepEqual(feed, ['Trivia Night'], 'the Town feed shows the Series once');
  const cards = await as(ME, 'select id, card->>\'recurrence\' as recurrence from private.event_cards($1::uuid[])', [ids]);
  assert.equal(new Set(cards.map((c) => c.recurrence)).size, 1, 'every date says the same repeat');
  assert.ok(cards[0].recurrence?.startsWith('Every '), 'the card says how it repeats');

  await db.query(`insert into public.feed_actions (user_id, item_id, action) values ($1, $2, 'not_interested')`, [ME, ids[0]]);
  const calendar = await as(ME, 'select card->>\'title\' as title from public.get_town_calendar(now())');
  assert.deepEqual(calendar, [], 'Not interested to one date takes the whole Series out of the calendar');
});
