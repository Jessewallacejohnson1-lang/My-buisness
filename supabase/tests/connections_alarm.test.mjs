// Jesse's phone hears before the live database runs out of connections (BP app
// docs/plans/backlog/issues/149-database-connections-ran-out.md): one ntfy push a day, through the live_alarm channel
// live_dark_alarm uses, and the day's highest count kept with who held it. Web calls are faked.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';

const db = await realDatabase();
await db.exec(`insert into vault.decrypted_secrets values ('live_alarm', 'bp-test-topic')`);

// Central time on a winter day (UTC-6).
const at = (local) => new Date(Date.parse(`${local}:00-06:00`)).toISOString();
const story = () => db.exec(`delete from private.connection_days; delete from fake.calls; delete from fake.answer;
  insert into fake.answer values (200, '{"id":"x"}');`);
const check = (local, held, refused = 0, usable = 87) =>
  db.query('select private.connections_alarm($1, $2, $3, $4)', [JSON.stringify(held), usable, refused, at(local)]);
const pushes = async () => (await db.query('select content from fake.calls')).rows.map((c) => JSON.parse(c.content));
const days = async () => (await db.query(`select day::text, peak, usable, held, sent_at is not null as sent, why
  from private.connection_days order by day`)).rows;

test('a usual day sends nothing and keeps its highest count', async () => {
  await story();
  await check('2026-12-29 10:00', { authenticator: 7, supabase_storage_admin: 15 });
  await check('2026-12-29 10:01', { authenticator: 31, supabase_storage_admin: 15 });
  await check('2026-12-29 10:02', { authenticator: 31 });
  await check('2026-12-29 10:03', { authenticator: 69 });
  assert.deepEqual(await pushes(), []);
  assert.deepEqual(await days(), [{ day: '2026-12-29', peak: 69, usable: 87, held: { authenticator: 69 }, sent: false, why: null }]);
});

test('70 of 87 sends one push that day, and one the next', async () => {
  await story();
  await check('2026-12-29 23:58', { authenticator: 55, supabase_storage_admin: 15 });
  await check('2026-12-29 23:59', { authenticator: 60, supabase_storage_admin: 15 });
  assert.deepEqual(await pushes(), [{ topic: 'bp-test-topic', title: 'The database is almost full',
    message: '70 of 87 connections in use. Neighbors may not be able to sign in. Tell Claude: backlog 149.',
    priority: 4, tags: ['warning'] }]);
  await check('2026-12-30 00:00', { authenticator: 75 });
  assert.equal((await pushes()).length, 2);
  assert.deepEqual((await days()).map((d) => [d.day, d.peak, d.sent]), [['2026-12-29', 75, true], ['2026-12-30', 75, true]]);
});

test('jobs turned away send it too, with the count back down', async () => {
  await story();
  await check('2026-12-29 10:00', { authenticator: 20 }, 4);
  assert.deepEqual((await pushes()).map((p) => [p.title, p.message]), [['The database was full',
    '20 of 87 connections in use, and 4 jobs were turned away. Neighbors may not be able to sign in. Tell Claude: backlog 149.']]);
});

test('a failed send says why and the next minute tries again', async () => {
  await story();
  await db.exec(`update fake.answer set status = 502, content = 'bad gateway'`);
  await check('2026-12-29 10:00', { authenticator: 80 });
  assert.match((await days())[0].why, /502/);
  await db.exec(`update fake.answer set status = 200`);
  await check('2026-12-29 10:01', { authenticator: 80 });
  await check('2026-12-29 10:02', { authenticator: 80 });
  assert.equal((await pushes()).length, 1);
  assert.deepEqual((await days()).map((d) => [d.sent, d.why]), [[true, null]]);
});

test('the check reads the real counts', async () => {
  await story();
  await db.query('select private.connections_check()');
  const [day] = await days();
  assert.equal(day.peak, Object.values(day.held).reduce((a, b) => a + b, 0));
  assert.ok(day.usable > 0);
});

test('runs every minute, closed to neighbours', async () => {
  assert.deepEqual((await db.query(`select sched, cmd from fake.schedules where name = 'connections'`)).rows,
    [{ sched: '* * * * *', cmd: 'select private.connections_check()' }]);
  for (const fn of ['private.connections_check()', 'private.connections_alarm(jsonb, int, int, timestamptz)']) {
    assert.equal((await db.query(`select has_function_privilege('anon', $1, 'execute') as can`, [fn])).rows[0].can, false);
  }
});
