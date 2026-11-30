// An Event's limits are written once, in sources/scripts/writer_wins.py's FIELDS (BP app codebase-health-3 12). This
// story holds the database's constraints on what it is (club_events_what_short) and who it is for
// (club_events_ages_shape, club_events_for_gender) to that table: what it allows is taken, one past it refused. Run:
// `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { realDatabase } from './fixture.mjs';

const script = fileURLToPath(new URL('../../sources/scripts/writer_wins.py', import.meta.url));
const FIELDS = JSON.parse(execFileSync('python3', [script, 'fields'], { encoding: 'utf8' }));

test("the database takes what FIELDS allows for what it is and who it is for, and refuses one past it", async () => {
  const db = await realDatabase();
  await db.query(`select public.apply_judged($1, '[]', '[]', '[]')`, [JSON.stringify([{
    plan: 2, status: 'approved', title: 'Plant Bingo', event_date: '2030-01-07', start_time: '4 PM', end_at: null, all_day: false,
    location: 'Milk & Honey Ciders', description: null, source_name: 'Milk & Honey Ciders', source_url: 'u',
    source_uid: 'bingo', category: 'bars', shows_from: '2029-12-10' }])]);
  const set = (column, value) => db.query(`update public.club_events set ${column} = $1`, [value]);

  const what = FIELDS.what.max;
  await set('what', 'a'.repeat(what));
  await assert.rejects(set('what', 'a'.repeat(what + 1)), /club_events_what_short/, `"what" past ${what} letters`);
  await assert.rejects(set('what', ' '), /club_events_what_short/, 'an empty "what"');

  for (const word of [...FIELDS.ages.words, ...FIELDS.ages.shapes]) await set('ages', word);
  for (const word of ['Everyone', '21 and up', 'Ages 6-14']) {
    await assert.rejects(set('ages', word), /club_events_ages_shape/, `${word} is no age or word of FIELDS`);
  }

  for (const word of FIELDS.for_gender.words) await set('for_gender', word);
  await assert.rejects(set('for_gender', 'women'), /club_events_for_gender/);
});
