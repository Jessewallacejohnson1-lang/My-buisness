// The database a story starts from (fixture.mjs) is the one the migrations leave, whether the file built it
// or started from npm test's saved copy: a copy keeps the data, and this keeps the session the build left.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';

const db = await realDatabase();

test('a story starts in the session the migrations leave: UTC, function bodies unchecked', async () => {
  const { rows: [session] } = await db.query(
    `select current_setting('TimeZone') as zone, current_setting('check_function_bodies') as bodies`);
  assert.deepEqual(session, { zone: 'UTC', bodies: 'off' });
});
