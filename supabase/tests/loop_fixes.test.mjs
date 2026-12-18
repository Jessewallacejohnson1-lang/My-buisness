// Fixed stories for the Learning loops' own server fixes (BP app .claude/skills/app-health-loop): each calls a function
// as its Miss's read did, in PGlite with the fixture's stand-ins. Run: `npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';

const db = await realDatabase();

// App health loop 300 and 302: on 2026-12-17 the town-files job failed twice at its 30 s wait, while the function
// finished 30.8 s and 43.4 s after the job started with all 24 files kept
// (supabase/migrations/20261218123814_loop_town_files_wait.sql).
test('the town-files job waits out a slow run that still finishes, inside the database\'s own 120 s limit', async () => {
  await db.exec('delete from fake.calls; delete from fake.answer;');
  await db.query(`insert into fake.answer (status, content) values (200, '{"kept":["places.json"],"failed":[]}')`);
  await db.query('select private.wake_town_files()');
  const { waits } = (await db.query(`select current_setting('fake.curlopt_timeout')::int as waits`)).rows[0];
  assert.ok(waits > 44 && waits < 120, `the job waits ${waits} s`);
  assert.equal((await db.query('select count(*)::int n from fake.calls')).rows[0].n, 1);
});

test('the town-files function refusing: the run still fails with the status', async () => {
  await db.exec('delete from fake.calls; delete from fake.answer;');
  await db.query(`insert into fake.answer (status, content) values (502, '{"kept":[],"failed":["places.json"]}')`);
  await assert.rejects(db.query('select private.wake_town_files()'), /town-files answered 502/);
});
