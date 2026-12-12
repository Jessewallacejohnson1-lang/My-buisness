// Jesse's phone buzzes only when a game will still fail (BP app docs/plans/learning-loops/issues/28-game-watch-phone.md):
// the Mac's day run (private.game_day_runs) left something, or the Mac didn't run by 1 hour 45 minutes before the
// start. One ntfy push per game and slot, through the live_alarm channel live_dark_alarm uses. Web calls are faked.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';

const db = await realDatabase();
await db.exec(`insert into vault.decrypted_secrets values ('live_alarm', 'bp-test-topic')`);

// Central time on a winter day (UTC-6).
const at = (local) => new Date(Date.parse(`${local}:00-06:00`)).toISOString();
const story = () => db.exec(`delete from private.game_day_runs; delete from private.game_alerts; delete from fake.calls;
  delete from fake.answer; insert into fake.answer values (200, '{"id":"x"}'); delete from public.club_events;`);
const game = async (title, day = '2026-12-12', time = '12 PM', more = {}) => (await db.query(`insert into public.club_events
  (title, status, team_ids, source_name, sport, event_date, start_time)
  values ($1, $2, $3, $4, 'Football', $5, $6) returning id`,
  [title, more.status ?? 'approved', more.teams ?? '{saint-johns,uw-whitewater}', more.source ?? 'SJU Athletics', day, time])).rows[0].id;
// left: "check: why: the Miss" per Miss, '; ' between, turned into game_day.py's [{check, why, miss}] here.
const ran = (id, slot, left = null, capped = false, fixed = 0, state = 'done') => db.query(`insert into private.game_day_runs
  (event_id, slot, state, fixed, left_why, capped) values ($1, $2, $6, $3, $4, $5)
  on conflict (event_id, slot) do update set state = excluded.state, fixed = excluded.fixed, left_why = excluded.left_why,
  capped = excluded.capped`,
  [id, slot, fixed, left && JSON.stringify(Array.isArray(left) ? left : left.split('; ').map((x) => {
    const [check, why, ...miss] = x.split(': ');
    return { check, why, miss: miss.join(': ') };
  })), capped, state]);
const alarm = (local) => db.query('select private.game_watch_alarm($1)', [at(local)]);
const pushes = async () => (await db.query('select uri, content from fake.calls')).rows
  .map((c) => ({ uri: c.uri, ...JSON.parse(c.content) }));
const said = async () => (await pushes()).map((p) => p.message);

test('a fix that worked, and a game with nothing left, send nothing', async () => {
  await story();
  const a = await game('UW-Whitewater vs SJU');
  const b = await game('SJU vs St. Olaf');
  await ran(a, 'day_before', null, false, 1);
  await ran(b, 'day_before');
  await alarm('2026-12-11 15:00');
  assert.deepEqual(await pushes(), []);
});

test('the fix failed: one push, the game and its time first, then why', async () => {
  await story();
  const a = await game('UW-Whitewater vs SJU');
  await ran(a, 'two_hours', 'logo: the fix failed: UW-Whitewater has no logo; '
    + 'status: the fix failed: waiting_logo: not in the Town feed, not followed live');
  await alarm('2026-12-12 10:00');
  await alarm('2026-12-12 10:01');
  assert.deepEqual(await pushes(), [{ uri: 'https://ntfy.sh/', topic: 'bp-test-topic', title: 'Game watch',
    message: 'UW-Whitewater vs SJU, Sat 12 PM: UW-Whitewater has no logo, the fix failed. 1 more problem.',
    priority: 4, tags: ['warning'] }]);
});

test('the day before never buzzes (the night still has its chance); the 2-hour slot once, run again or not', async () => {
  await story();
  const a = await game('UW-Whitewater vs SJU');
  await ran(a, 'day_before', 'logo: the fix failed: UW-Whitewater has no logo', true);
  await alarm('2026-12-11 15:00');
  assert.deepEqual(await pushes(), [], 'a failed or capped day_before run sends nothing');
  await ran(a, 'two_hours', 'logo: not fixed in the day: UW-Whitewater has no logo');
  await alarm('2026-12-12 10:00');
  await ran(a, 'two_hours', 'logo: not fixed in the day: UW-Whitewater has no logo');
  await alarm('2026-12-12 10:16');
  assert.deepEqual(await said(), ['UW-Whitewater vs SJU, Sat 12 PM: UW-Whitewater has no logo, not fixed in the day.']);
});

test('a title or a Miss with ": " in it reads whole', async () => {
  await story();
  const a = await game('Homecoming: UW-Whitewater vs SJU');
  await ran(a, 'two_hours', [{ check: 'sport', why: 'the fix failed', miss: "its sport reads '#15 Hockey': not followed live" }]);
  await alarm('2026-12-12 10:00');
  assert.deepEqual(await said(),
    ["Homecoming: UW-Whitewater vs SJU, Sat 12 PM: its sport reads '#15 Hockey': not followed live, the fix failed."]);
});

test('each reason in plain words', async () => {
  await story();
  const kinds = [
    ['stats: not fixed in the day: CSB Athletics is not a source the live scores follow',
      'CSB Athletics is not a source the live scores follow, not fixed in the day.'],
    ["sport: the loops' weekly Claude cap is reached: its sport reads '#15 Hockey': not followed live",
      "its sport reads '#15 Hockey': not followed live, the loops' weekly Claude cap is reached."],
    ['start: no unattended sign-in (learning-loops 23 step 1): no start time',
      'no start time, the Mac has no Claude sign-in.']];
  for (const [i, [left]] of kinds.entries()) await ran(await game(`Game ${i}`), 'two_hours', left);
  await alarm('2026-12-12 10:00');
  assert.deepEqual((await said()).sort(), kinds.map(([, words], i) => `Game ${i}, Sat 12 PM: ${words}`).sort());
});

test("the day's 3 fixes used: one push for every capped game", async () => {
  await story();
  for (const [t, time] of [['CSB vs Bethel', '3 PM'], ['SJU vs Trine', '1 PM'], ['CSB vs Carleton', '5 PM']]) {
    await ran(await game(t, '2026-12-12', time), 'two_hours', "logo: the day's 3 fixes are used: x has no logo", true);
  }
  await alarm('2026-12-12 11:00');
  await alarm('2026-12-12 11:01');
  assert.deepEqual(await said(), ["SJU vs Trine, Sat 1 PM: today's 3 fixes are used. 2 more games wait too."]);
  await ran(await game('CSB vs Gustavus', '2026-12-12', '6 PM'), 'two_hours', "logo: the day's 3 fixes are used: y", true);
  await alarm('2026-12-12 16:00');
  assert.equal((await said()).length, 1, 'a game capped later the same day: no second cap push');
  await ran(await game('SJU vs Bethel', '2026-12-13', '1 PM'), 'two_hours', "logo: the day's 3 fixes are used: z", true);
  await alarm('2026-12-13 11:00');
  assert.deepEqual((await said()).slice(1), ["SJU vs Bethel, Sun 1 PM: today's 3 fixes are used."], 'the next day: its own');
});

test('the Mac was asleep: no 2-hour run by 1 hour 45 minutes before the start, one push', async () => {
  await story();
  const a = await game('SJU vs St. Olaf', '2026-12-12', '12 PM');
  await alarm('2026-12-12 10:14');
  assert.deepEqual(await pushes(), [], 'before its time');
  await alarm('2026-12-12 10:15');
  await alarm('2026-12-12 10:16');
  assert.deepEqual(await said(), ['SJU vs St. Olaf, Sat 12 PM: the Mac was asleep, so no check 2 hours before.']);
  await ran(a, 'two_hours', 'logo: the fix failed: x has no logo');
  await alarm('2026-12-12 10:30');
  assert.equal((await pushes()).length, 1, 'the late run is the same slot: no second push');
});

test('a slot the day job has started (busy on another game) is the Mac awake', async () => {
  await story();
  await ran(await game('SJU vs St. Olaf', '2026-12-12', '12 PM'), 'two_hours', null, false, 0, 'started');
  await alarm('2026-12-12 10:20');
  assert.deepEqual(await pushes(), []);
});

test('the Mac ran in time, or could not have run: no asleep push', async () => {
  await story();
  await ran(await game('SJU vs St. Olaf', '2026-12-12', '12 PM'), 'two_hours');
  await game('Late game', '2026-12-12', '10:30 PM');           // its 2-hour slot opens after the day job's 8 PM
  const early = await game('Early game', '2026-12-12', '7 AM'); // the day job starts at 6 AM
  await game('Copy of a shown game', '2026-12-12', '12 PM', { status: 'pending' }); // the Game watch skips it
  await game('No time', '2026-12-12', 'TBA');
  for (const t of ['05:20', '10:20', '20:50', '21:00']) await alarm(`2026-12-12 ${t}`);
  assert.deepEqual(await said(), []);
  await db.query('delete from public.club_events where id = $1', [early]);
  await game('Early game', '2026-12-12', '7:30 AM');
  await alarm('2026-12-12 06:30');
  assert.deepEqual(await said(), ['Early game, Sat 7:30 AM: the Mac was asleep, so no check 2 hours before.']);
});

test('a game already started or cancelled, or a high school game: same rule, nothing old sent', async () => {
  await story();
  await ran(await game('Over', '2026-12-12', '9 AM'), 'two_hours', 'logo: the fix failed: x has no logo');
  const off = await game('Off', '2026-12-12', '3 PM');
  await db.query(`update public.club_events set cancelled_at = now() where id = $1`, [off]);
  await ran(off, 'two_hours', 'logo: the fix failed: x has no logo');
  await ran(await game('Cathedral vs Sauk Rapids', '2026-12-12', '7 PM', { source: 'Cathedral Crusaders', teams: '{cathedral,sauk-rapids}' }),
    'two_hours', 'logo: the fix failed: Sauk Rapids has no logo');
  await alarm('2026-12-12 11:00');
  assert.deepEqual(await said(), ['Cathedral vs Sauk Rapids, Sat 7 PM: Sauk Rapids has no logo, the fix failed.']);
});

test('under 120 characters, however long the title', async () => {
  await story();
  await ran(await game('A'.repeat(150)), 'two_hours', 'logo: the fix failed: x has no logo');
  await alarm('2026-12-12 10:00');
  const [m] = await said();
  assert.ok(m.length < 120 && m.startsWith('AAAA'), m);
});

test('ntfy down: kept unsent with why, and the next minute tries again', async () => {
  await story();
  await ran(await game('UW-Whitewater vs SJU'), 'two_hours', 'logo: the fix failed: UW-Whitewater has no logo');
  await db.exec(`update fake.answer set status = 502, content = 'bad gateway'`);
  await alarm('2026-12-12 10:00');
  assert.match((await db.query('select why from private.game_alerts where sent_at is null')).rows[0].why, /502/);
  await db.exec(`update fake.answer set status = 200`);
  await alarm('2026-12-12 10:01');
  await alarm('2026-12-12 10:02');
  assert.equal((await pushes()).length, 1, 'one sent (a failed try leaves no call: its block rolls back)');
});

test('runs every minute beside live-dark, which stays as it is', async () => {
  const jobs = (await db.query(`select name, sched, cmd from fake.schedules where name in ('live-dark', 'game-watch-alarm')
    order by name`)).rows;
  assert.deepEqual(jobs, [
    { name: 'game-watch-alarm', sched: '* * * * *', cmd: 'select private.game_watch_alarm()' },
    { name: 'live-dark', sched: '* * * * *', cmd: 'select private.live_dark_alarm()' }]);
});
