// The Hunt in the Ledger (BP app watch-every-place 80): its Misses and runs go in as `hunt`, beside the other loops, and
// the morning job reads them as `watch` with theirs.
// PGlite, like the others: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';

const db = await realDatabase();

test('the Ledger takes the Hunt: a Miss and a run of `hunt`, every loop it knew, and still none it does not know', async () => {
  await db.query(`insert into private.learned (loop, kind, key, seen_at, quote) values
    ('hunt', 'part', 'part|sjprep.net', now(), 'Every Brilliant Thing; Alice by Heart')`);
  await db.query(`insert into private.learned_runs (loop, use_before) values ('hunt', 41)`);
  for (const loop of ['town_data', 'agents', 'app_health', 'feedback', 'search', 'departments']) {
    await db.query(`insert into private.learned (loop, kind, key, seen_at) values ($1, 'x', 'y', now())`, [loop]);
    await db.query(`insert into private.learned_runs (loop) values ($1)`, [loop]);
  }
  await assert.rejects(db.query(`insert into private.learned (loop, kind, key, seen_at) values ('the-hunt', 'x', 'y', now())`),
                       /check constraint/);
  await assert.rejects(db.query(`insert into private.learned_runs (loop) values ('the-hunt')`), /check constraint/);
  await db.exec('set role watch');
  const got = (await db.query(`select public.learned_since(now() - interval '1 day') as l`)).rows[0].l;
  await db.exec('reset role');
  assert.equal(got.learned.find((m) => m.loop === 'hunt').key, 'part|sjprep.net');
  assert.ok(got.loops.includes('hunt'));
});
