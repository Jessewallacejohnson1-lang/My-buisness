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

// Town data loop 630: three Bad Habit Events' mentions linked badhabitbrewing.com, a site that does not exist; the
// brewery's calendar is badhabitbeer.com/events (supabase/migrations/20261227113931_loop_bad_habit_mention_links.sql).
test("Bad Habit's three mentions open the brewery's own calendar", async () => {
  const ids = ['4f138db2-1c7e-4c2a-a970-4afc46f62c3c', 'a3831a11-62d7-4c99-b3c0-424bdbf0f1ea', '386dd848-9d3b-4b34-9243-5c1e2acd04e8'];
  await db.query(`delete from public.club_events where id = any($1)`, [ids]);
  for (const [i, id] of ids.entries()) {
    await db.query(`insert into public.club_events (id, title, event_date, status, source_name, source_url)
        values ($1, $2, '2026-12-30', 'approved', 'Bad Habit Brewing', 'https://www.badhabitbeer.com/events')`, [id, `Bad Habit ${i}`]);
    await db.query(`insert into public.event_mentions (event_id, source_name, source_url, trust, sure)
        values ($1, 'Bad Habit Brewing', 'https://badhabitbrewing.com', 'official', true)`, [id]);
  }
  await db.query(`insert into public.event_mentions (event_id, source_name, source_url, trust, sure)
      values ($1, 'Bad Habit Brewing', 'https://www.instagram.com/p/DhTb5-Oj9-8/', 'official', true)`, [ids[0]]);
  await db.exec(readFileSync(new URL('../migrations/20261227113931_loop_bad_habit_mention_links.sql', import.meta.url), 'utf8'));
  const { rows } = await db.query(`select source_url, count(*)::int n from public.event_mentions where event_id = any($1)
                                   group by 1 order by 1`, [ids]);
  assert.deepEqual(rows.map((r) => [r.source_url, r.n]),
                   [['https://www.badhabitbeer.com/events', 3], ['https://www.instagram.com/p/DhTb5-Oj9-8/', 1]]);
});

// BP app backlog 172: UW-Stout's new name made a second team with no logo, so its hockey game against SJU on Jan 8 waited
// (supabase/migrations/20270102012156_uw_stout_new_name.sql).
test("UW-Stout Polytechnic is UW-Stout: its game shows with the logo, under either name, as one team", async () => {
  await db.exec('alter table public.club_events enable trigger game_waits_for_logos');
  const waiting = 'fe8c5b0f-d88e-44d4-bce8-0748805b0a1e', rejected = '4bbcb1a2-d1a9-4258-a682-3526e4a5b4a0';
  await db.query(`delete from public.club_events where id = any($1)`, [[waiting, rejected]]);
  await db.query(`insert into public.teams (id, name, short_name, logo_url) values
      ('saint-johns', 'Saint John''s', 'SJU', 'https://x/sju.webp'), ('uw-stout', 'UW-Stout', 'UW-Stout', 'https://x/stout.webp'),
      ('uw-stout-polytechnic', 'UW-Stout Polytechnic', 'UW-Stout Polytechnic', null)
      on conflict (id) do update set logo_url = excluded.logo_url`);
  await db.query(`insert into public.club_events (id, title, event_date, status, source_name, sport, team_ids) values
      ($1, 'UW-Stout Polytechnic Hockey vs SJU', '2027-01-08', 'approved', 'SJU Athletics', 'Hockey', '{uw-stout-polytechnic,saint-johns}'),
      ($2, 'SJU Hockey vs UW-Stout Polytechnic', '2026-11-12', 'rejected', 'SJU Athletics', 'Hockey', '{saint-johns,uw-stout-polytechnic}')`,
                 [waiting, rejected]);
  const games = async () => (await db.query(`select status, team_ids from public.club_events where id = any($1) order by event_date`,
                                            [[waiting, rejected]])).rows;
  assert.deepEqual((await games()).map((r) => r.status), ['rejected', 'waiting_logo'], 'no logo: the game waits');
  const sql = readFileSync(new URL('../migrations/20270102012156_uw_stout_new_name.sql', import.meta.url), 'utf8');
  await db.exec(sql);
  await db.exec(sql);
  assert.deepEqual(await games(), [{ status: 'rejected', team_ids: ['saint-johns', 'uw-stout'] },
                                   { status: 'approved', team_ids: ['uw-stout', 'saint-johns'] }]);
  const { rows } = await db.query(`select id, aliases from public.teams where id like 'uw-stout%'`);
  assert.deepEqual(rows, [{ id: 'uw-stout', aliases: ['UW-Stout Polytechnic'] }]);
  await db.exec('alter table public.club_events disable trigger game_waits_for_logos');
});
