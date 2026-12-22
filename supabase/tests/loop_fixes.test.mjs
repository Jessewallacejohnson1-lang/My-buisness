// Fixed stories for the Learning loops' own server fixes (BP app .claude/skills/app-health-loop): each calls a function
// as its Miss's read did, in PGlite with the fixture's stand-ins. Run: `npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';
import { readFileSync } from 'node:fs';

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

// Town data loop 487: Duluth East vs Spring Lake Park on Dec 29 came in twice, from MSHSL (Sartell's page) and from
// Bound (Apollo's page), so the Town feed showed it twice. Bound's copy comes out; MSHSL's b51c227f stays, as game_watch.py picks
// (supabase/migrations/20261222110534_loop_doubled_duluth_east.sql).
test('the doubled Duluth East game on Dec 29 shows once', async () => {
  const kept = 'b51c227f-c5f4-4fbb-ad75-25156c312c5f', doubled = 'bea18213-259d-483c-b9c6-ff8b8eaa2728';
  await db.query(`delete from public.club_events where id in ($1, $2)`, [kept, doubled]);
  await db.query(`insert into public.club_events (id, title, event_date, start_time, status, source_name, source_uid)
      values ($1, 'Spring Lake Park Hoops vs Duluth East', '2026-12-29', '1:30 PM', 'approved', 'Sartell High School',
              'mshsl:121:duluth east|spring lake park:1'),
             ($2, 'Duluth East Basketball vs Spring Lake', '2026-12-29', '1:30 PM', 'approved', 'Apollo High School',
              'bound:h20261124110756868ffc61c480df946')`, [kept, doubled]);
  await db.exec(readFileSync(new URL('../migrations/20261222110534_loop_doubled_duluth_east.sql', import.meta.url), 'utf8'));
  const { rows } = await db.query(`select id, status, review_reason from public.club_events where id in ($1, $2) order by id`,
                                  [kept, doubled]);
  assert.deepEqual(rows.map((r) => [r.id, r.status, r.review_reason]),
                   [[kept, 'approved', null], [doubled, 'rejected', 'other']]);
});
