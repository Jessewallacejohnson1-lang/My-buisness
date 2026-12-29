// Each night's Promise answers (BP app learning-loops 30 and 32). The Nightly job on Jesse's Mac runs the Promise check
// (sources/scripts/promise_check.py) and keeps its answers as the owner, one per Promise and night, through
// private.keep_promise_answers; the Screen walk keeps its screens' answers the same way. The morning job reads them as
// `watch` for the Learned block's Departments line, in public.learned_since, as it reads the Ledger. An answer is
// kept, broken or not checked: not checked is never kept, and it always says why.
// PGlite, like the others: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';

const db = await realDatabase();

// An answer as promise_check.py --json prints it.
const answer = (name, more = {}) => ({ key: `schools-and-teams|${name}`, department: 'Schools and teams',
  sentence: `${name} holds.`, from: 'school-feed 08', answer: 'kept', count: 0, ids: [], why: null, seconds: 2.1, ...more });
const broken = (name, count, more = {}) => answer(name, { answer: 'broken', count,
  ids: ['k 1', 'k 2', 'k 3', 'k 4', 'k 5'].slice(0, count), ...more });
const unchecked = (name, why = 'the read took over 10 s') => answer(name, { answer: 'not checked', count: null, why });
// The Nightly job's write, as the owner: how many answers it kept.
const keep = async (at, answers) =>
  (await db.query('select private.keep_promise_answers($1, $2::jsonb) as n', [at, JSON.stringify(answers)])).rows[0].n;
// The morning job's read, as PostgREST calls POST /rpc/learned_since with the Watch key.
async function morning(since, role = 'watch') {
  await db.exec(`discard plans; set role ${role}`);
  try {
    return (await db.query('select public.learned_since($1) as l', [since])).rows[0].l.promises;
  } finally {
    await db.exec('reset role');
  }
}
const short = (rows) => rows.map((r) => [r.key.split('|')[1], r.night, r.answer, r.count, r.nights, r.was]);
const NIGHT1 = '2026-12-29T11:02:00Z', NIGHT2 = '2026-12-30T11:02:00Z';  // 5:02 AM in St. Joseph
const REPORT0 = '2026-12-28T12:10:00Z', REPORT1 = '2026-12-29T12:10:00Z', REPORT2 = '2026-12-30T12:10:00Z';

test('a night\'s answers are kept, one per Promise, and the morning job reads them as watch', async () => {
  const n = await keep(NIGHT1, [answer('logo-file'), broken('own-games', 50), unchecked('every-game')]);
  assert.equal(n, 3);
  const rows = await morning(REPORT0);
  assert.deepEqual(short(rows), [['every-game', '2026-12-29', 'not checked', null, 1, null],
                                 ['logo-file', '2026-12-29', 'kept', 0, 1, null],
                                 ['own-games', '2026-12-29', 'broken', 50, 1, null]]);
  const own = rows[2];
  assert.deepEqual([own.department, own.sentence, own.ids, own.why, own.still],
                   ['Schools and teams', 'own-games holds.', ['k 1', 'k 2', 'k 3', 'k 4', 'k 5'], null, null]);
  assert.equal(new Date(own.checked_at).toISOString(), '2026-12-29T11:02:00.000Z');
  assert.equal(rows[0].why, 'the read took over 10 s', 'a Promise not checked says why');
});

test('the next night: how many nights in a row a Promise has had its answer, and its answer the night before', async () => {
  await keep(NIGHT2, [broken('logo-file', 2), broken('own-games', 48), unchecked('every-game')]);
  assert.deepEqual(short(await morning(REPORT1)), [['every-game', '2026-12-30', 'not checked', null, 2, 'not checked'],
                                                   ['logo-file', '2026-12-30', 'broken', 2, 1, 'kept'],
                                                   ['own-games', '2026-12-30', 'broken', 48, 2, 'broken']]);
  // A morning job that missed a morning reads each Promise once: its newest answer.
  assert.deepEqual(short(await morning(REPORT0)).map((r) => r[1]), ['2026-12-30', '2026-12-30', '2026-12-30']);
  // A night the check did not run has no rows; the night after it goes on counting from the last night it has.
  await keep('2027-01-01T11:02:00Z', [unchecked('every-game'), answer('own-games')]);
  assert.deepEqual(short(await morning('2026-12-31T12:10:00Z')), [['every-game', '2027-01-01', 'not checked', null, 3, 'not checked'],
                                                                  ['own-games', '2027-01-01', 'kept', 0, 1, 'broken']]);
  await db.exec(`delete from private.promise_answers where night = '2027-01-01'`);
});

test('a night checked twice keeps one answer per Promise, the newer; the night is the day in St. Joseph', async () => {
  // By hand at 9:30 PM in St. Joseph on Dec 30: 3:30 AM on Dec 31 in UTC, still the night of Dec 30.
  assert.equal(await keep('2026-12-31T03:30:00Z', [answer('own-games')]), 1);
  const { rows } = await db.query(`select night::text, answer, nights, was from private.promise_answers
                                   where key = 'schools-and-teams|own-games' order by night`);
  assert.deepEqual(rows, [{ night: '2026-12-29', answer: 'broken', nights: 1, was: null },
                          { night: '2026-12-30', answer: 'kept', nights: 1, was: 'broken' }]);
  assert.deepEqual(short(await morning(REPORT2)), [['own-games', '2026-12-30', 'kept', 0, 1, 'broken']],
                   'only what was checked since the last report');
});

test('no answers since the last report: the morning job reads none, and the rest of the block still reads', async () => {
  await db.exec('discard plans; set role watch');
  const { l } = (await db.query('select public.learned_since($1) as l', ['2027-02-01T12:00:00Z'])).rows[0];
  await db.exec('reset role');
  assert.deepEqual(l.promises, []);
  assert.deepEqual(Object.keys(l).sort(), ['learned', 'loops', 'promises', 'runs']);
});

test('what an answer must be: one of the three, why when not checked, 5 ids at most; a screen\'s still is kept', async () => {
  await db.exec('delete from private.promise_answers');
  await assert.rejects(keep(NIGHT1, [answer('a', { answer: 'fine' })]), /check constraint/);
  await assert.rejects(keep(NIGHT1, [answer('a', { answer: 'not checked', count: null, why: null })]), /check constraint/,
                       'not checked with no why');
  await assert.rejects(keep(NIGHT1, [answer('a', { answer: 'kept', count: null })]), /check constraint/,
                       'kept or broken with no count');
  await assert.rejects(keep(NIGHT1, [answer('a', { answer: 'kept', count: 3 })]), /check constraint/, 'kept with rows that break it');
  await assert.rejects(keep(NIGHT1, [answer('a', { answer: 'broken', count: 0 })]), /check constraint/, 'broken by no row');
  assert.deepEqual((await db.query('select count(*)::int as n from private.promise_answers')).rows, [{ n: 0 }]);
  const walk = { key: 'schools-and-teams|school-page-opens', department: 'Schools and teams', answer: 'broken', count: 1,
                 sentence: 'The school page opens and shows its games.', still: 'docs/night/2026-12-29/screen-walk/school.png' };
  await keep(NIGHT1, [walk, answer('many', { answer: 'broken', count: 9, ids: ['1', '2', '3', '4', '5', '6', '7'] }),
                      unchecked('long', 'x'.repeat(300))]);
  const rows = await morning(REPORT0);
  assert.deepEqual(rows.map((r) => [r.key.split('|')[1], r.ids, r.still, r.why?.length ?? null]),
                   [['long', [], null, 200], ['many', ['1', '2', '3', '4', '5'], null, null],
                    ['school-page-opens', [], 'docs/night/2026-12-29/screen-walk/school.png', null]]);
  await db.exec('delete from private.promise_answers');
});

test('only the owner keeps answers; the Mac\'s read role reads them; no one in the app sees them', async () => {
  await keep(NIGHT1, [broken('own-games', 50)]);
  const one = JSON.stringify([answer('logo-file')]);
  for (const role of ['watch', 'supabase_read_only_user']) {
    assert.deepEqual(short(await morning(REPORT0, role)), [['own-games', '2026-12-29', 'broken', 50, 1, null]], role);
    await db.exec(`set role ${role}`);
    for (const sql of [`select private.keep_promise_answers(now(), '${one}')`, 'delete from private.promise_answers',
                       `update private.promise_answers set answer = 'kept', count = 0`,
                       `insert into private.promise_answers (night, key, department, sentence, answer, count, checked_at)
                        values (current_date, 'a|b', 'A', 'B.', 'kept', 0, now())`]) {
      await assert.rejects(db.query(sql), /permission denied|read-only/, `${role}: ${sql}`);
    }
    await db.exec('reset role');
  }
  for (const role of ['anon', 'authenticated']) {
    await db.exec(`set role ${role}`);
    await assert.rejects(db.query('select * from private.promise_answers'), /permission denied/, role);
    await assert.rejects(db.query(`select private.keep_promise_answers(now(), '${one}')`), /permission denied/, role);
    await db.exec('reset role');
  }
  await db.exec('delete from private.promise_answers');
});

test('the Ledger takes the Department loop: a Miss and a run of `departments`, and still no loop it does not know', async () => {
  await db.query(`insert into private.learned (loop, kind, key, seen_at, quote) values
    ('departments', 'unchecked', 'schools-and-teams|every-game', now(), 'not checked 2 nights: the read took over 10 s')`);
  await db.query(`insert into private.learned_runs (loop, use_before) values ('departments', 41)`);
  for (const loop of ['town_data', 'agents', 'app_health', 'feedback', 'search']) {
    await db.query(`insert into private.learned_runs (loop) values ($1)`, [loop]);
  }
  await assert.rejects(db.query(`insert into private.learned (loop, kind, key, seen_at) values ('department-loop', 'x', 'y', now())`),
                       /check constraint/);
  await assert.rejects(db.query(`insert into private.learned_runs (loop) values ('department-loop')`), /check constraint/);
  await db.exec('delete from private.learned; delete from private.learned_runs');
});
