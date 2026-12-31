// Every Promise proves it can fail (BP app learning-loops 30 and 31). A Promise is one file under supabase/promises:
// a plain sentence about a Department that must always be true, the read that lists what breaks it, and a bad
// example. Here each bad example goes into the real schema and the check must list its rows, as many as it says and
// no others; without it the check lists nothing. Each check runs as the nightly Promise check runs it live (sources/scripts/promise_check.py): the same
// text, as the dashboard's read role, in a transaction that may not write. So a migration that breaks a Promise's
// read, or remakes a function without its grant to that role, fails here before it is live.
// PGlite, like the others: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { migrations, realDatabase } from './fixture.mjs';
import { townDay } from './town_day.mjs';

const script = fileURLToPath(new URL('../../sources/scripts/promise_check.py', import.meta.url));
// Each Promise with the read the check sends (`sql`) and what is wrong with its file (`problems`): one reader, the script's.
const PROMISES = JSON.parse(execFileSync('python3', [script, '--promises'], { encoding: 'utf8' }));

// The teams' logo files are in live Storage alone. Here each one a team names is put in, as live has it.
const logoFiles = `insert into storage.objects (bucket_id, name)
  select split_part(p, '/', 1), substr(p, strpos(p, '/') + 1)
  from (select split_part(logo_url, '/storage/v1/object/public/', 2) as p from public.teams where logo_url is not null) x
  where p <> ''`;
const db = await realDatabase();
await db.exec(logoFiles);

// Every check, key and trigger whose name starts `promised_`, dropped (inside the story's transaction, undone after).
const takeAway = String.raw`do $$ declare r record; begin
  for r in select conrelid::regclass as t, conname from pg_constraint where conname like 'promised\_%' and conrelid <> 0 loop
    execute format('alter table %s drop constraint %I', r.t, r.conname);
  end loop;
  for r in select c.oid::regclass as i from pg_class c join pg_index x on x.indexrelid = c.oid
           where c.relname like 'promised\_%' and x.indisunique loop
    execute format('drop index %s', r.i);
  end loop;
  for r in select tgrelid::regclass as t, tgname from pg_trigger where tgname like 'promised\_%' and not tgisinternal loop
    execute format('drop trigger %I on %s', r.tgname, r.t);
  end loop;
end $$;`;

// What a Promise's check lists, after `before` (SQL) is put in; all of it undone after. { n, ids } as the nightly
// check reads it, and with `by` the count for each first word of an id (a page's school). `first`: SQL that stands for
// a migration, run before the `promised_` checks are taken away.
async function listed(promise, before = '', { on = db, by = false, first = '' } = {}) {
  await on.exec('begin');
  try {
    await on.exec(first);
    if (before) await on.exec(takeAway);
    await on.exec(before);
    await on.exec('set local role supabase_read_only_user; set local transaction_read_only = on');
    if (by) {
      const { rows } = await on.query(`select split_part(id, ' ', 1) as school, count(*)::int as n from (${promise.check}) c group by 1`);
      return Object.fromEntries(rows.map((r) => [r.school, r.n]));
    }
    const { n, ids } = (await on.exec(promise.sql)).at(-1).rows[0];
    return { n: Number(n), ids };
  } finally {
    await on.exec('rollback');
  }
}

test('there are Promises, and each file is whole: a Department, a sentence, where it came from, one check, a bad example, no Town', () => {
  assert.ok(PROMISES.length >= 1);
  assert.deepEqual(PROMISES.filter((p) => p.problems.length).map((p) => `${p.key}: ${p.problems.join('; ')}`), []);
});

// Fix 1 of the Department loop makes a Promise's bad rows impossible: the database refuses them. Its bad example shows
// the app without that check, and only Jesse changes a Promise's file, so a check, key or trigger named `promised_…` is
// taken away before a bad example goes in.
test('a check, a key and a trigger named promised_… are taken away before a bad example goes in', async () => {
  const whole = PROMISES.find((p) => p.key === 'schools-and-teams|page-whole');
  const refuses = `alter table public.teams add constraint promised_page_whole_colours check (local is not true or colors is not null) not valid;
    create unique index promised_one_no on public.teams (local) where short_name like 'No %';
    create function public.refuse_no_logo() returns trigger language plpgsql as $$ begin raise exception 'a local team needs its logo'; end $$;
    create trigger promised_page_whole_logo before insert on public.teams for each row when (new.local and new.logo_url is null) execute function public.refuse_no_logo();`;
  await db.exec('begin');
  await assert.rejects(db.exec(refuses + whole.bad), /promised_page_whole_colours|needs its logo/, 'the database refuses the bad example');
  await db.exec('rollback');
  for (const one of refuses.split(/;\n\s*(?=create unique|create function)/)) {  // each alone refuses it: the check, the key, the trigger
    await db.exec('begin');
    await assert.rejects(db.exec(one + ';' + whole.bad), /promised_|needs its logo/, one);
    await db.exec('rollback');
  }
  assert.equal((await listed(whole, whole.bad, { first: refuses })).n, whole.bad_rows);
  const kept = 'alter table public.teams add constraint page_whole_colours check (local is not true or colors is not null) not valid;';
  await assert.rejects(listed(whole, whole.bad, { first: kept }), /page_whole_colours/, 'a check by any other name stays');
});

for (const promise of PROMISES) {
  test(`${promise.key}: lists nothing on clean rows, and lists its bad example`, async () => {
    assert.deepEqual(await listed(promise), { n: 0, ids: [] }, `on clean rows: ${promise.sentence}`);
    const bad = await listed(promise, promise.bad);
    assert.equal(bad.n, promise.bad_rows, `its bad example's ${promise.bad_rows}, no more and no fewer: ${JSON.stringify(bad)}`);
    assert.equal(bad.ids.length, Math.min(bad.n, 5), 'at most 5 ids');
    assert.deepEqual(await listed(promise), { n: 0, ids: [] }, 'the bad example is gone after');
  });
}

// The kept pairs' Promise by name (BP app fast-reads 02): its bad example holds one pair the table lacks and one it
// holds that the check refuses, and each is listed as what it is.
const keptPairs = PROMISES.find((p) => p.key === 'schools-and-teams|kept-pairs');

test('schools-and-teams|kept-pairs: its bad example is listed as one extra pair and one missing pair', async () => {
  const { ids } = await listed(keptPairs, keptPairs.bad);
  assert.deepEqual(ids.sort(), [
    'extra 00000000-0000-0000-0000-0000000000b2 00000000-0000-0000-0000-0000000000e1', // the boys game under the girls team
    'missing 00000000-0000-0000-0000-0000000000b2 00000000-0000-0000-0000-0000000000e2', // the girls game, not under its own
  ]);
});

// The check and the fill read team_activities' stored sport_base and sport_gender, and Postgres never works a stored
// column out again when its function changes (school_feed.test.mjs, school-feed 06). A migration that remakes either
// function and leaves the rows as they were makes both sides of the Promise wrong the same way, so it names the rows.
test('schools-and-teams|kept-pairs: lists an activity whose stored sport or side is behind its name', async () => {
  const was = (f) => `execute replace(pg_get_functiondef('private.${f}(text)'::regprocedure), 'private.${f}(', 'private.${f}_was(');`;
  const behind = String.raw`
    insert into public.teams (id, name, short_name, local) values ('stale-high', 'Stale High', 'Stale High', true);
    insert into public.team_activities (id, team_id, name, kind, sort) values
      ('00000000-0000-0000-0000-0000000000c1', 'stale-high', 'Quidditch', 'sport', 1),
      ('00000000-0000-0000-0000-0000000000c2', 'stale-high', 'Lads Curling', 'sport', 2),
      ('00000000-0000-0000-0000-0000000000c3', 'stale-high', 'Boys Curling', 'sport', 3);
    do $do$ begin ${was('sport_base')} ${was('sport_gender')} end $do$;
    create or replace function private.sport_base(p text) returns text language sql immutable set search_path = '' as
      $$ select replace(private.sport_base_was(p), 'quidditch', 'broomball') $$;
    create or replace function private.sport_gender(p text) returns text language sql immutable set search_path = '' as
      $$ select case when lower(p) ~ '\mlads\M' then 'boys' else private.sport_gender_was(p) end $$;`;
  assert.deepEqual(await listed(keptPairs, '', { first: behind }), { n: 2, ids: [
    'stale 00000000-0000-0000-0000-0000000000c1', 'stale 00000000-0000-0000-0000-0000000000c2'] });
  // Refreshed, as the migration must: nothing is listed.
  assert.deepEqual(await listed(keptPairs, '', { first: `${behind} update public.team_activities set name = name;` }), { n: 0, ids: [] });
});

// The spec's evals 1 to 3 (learning-loops 30), on the real rows of 2026-12-28 (promise_cases.json says what they are).
// Eval 4, a check made to time out, is in promise_check.py --selftest.
const CASES = JSON.parse(readFileSync(new URL('./promise_cases.json', import.meta.url), 'utf8'));
const ownGames = PROMISES.find((p) => p.key === 'schools-and-teams|own-games');
const pages = await realDatabase();
for (const t of CASES.teams) {
  await pages.query(`insert into public.teams (id, name, short_name, local, school_name, town, logo_url, color, colors)
    values ($1, $2, $3, $4, $5, $6, $7, $8, $9)
    on conflict (id) do update set local = excluded.local, school_name = excluded.school_name, town = excluded.town,
      logo_url = excluded.logo_url, color = excluded.color, colors = excluded.colors`, t);
}
await pages.exec(logoFiles);
for (const [days, ...event] of CASES.events) {
  await pages.query(`insert into public.club_events
    (status, event_date, title, sport, team_ids, meet_teams, activity_team, activity_name, start_time)
    values ('approved', $1, $2, $3, $4, $5, $6, $7, $8)`, [townDay(days), ...event]);
}
// Kennedy's page as it stood: the 19 teams it listed as Apollo's. The database refuses such a row since school-feed 08.
const kennedyRows = `alter table public.team_activities drop constraint team_activities_own_teams_only;
  insert into public.team_activities (team_id, name, note, kind, fielded_by, sort, coop)
  select 'kennedy', r ->> 0, r ->> 1, 'sport', 'apollo', (r ->> 2)::int, r ->> 3
  from jsonb_array_elements('${JSON.stringify(CASES.kennedy_rows).replaceAll("'", "''")}'::jsonb) r`;
// The page's rule as it stood before school-feed 08: the newest earlier migration that makes it. A page reads each
// activity's kept Events (fast-reads 06), so the pairs are worked out again by that rule, as a migration that remakes
// it must (activity_events.test.mjs).
const ruleBefore = readFileSync(`${migrations}/20261221201823_school_feed_pages.sql`, 'utf8')
  .match(/CREATE OR REPLACE FUNCTION public\.activity_has_event[\s\S]*?^\$function\$;/m)[0]
  + '\nselect private.activity_events_keep();';

test("eval 1: Kennedy's page with its 19 borrowed team rows: the school-page Promise lists the 50 coming games", async () => {
  assert.deepEqual(await listed(ownGames, kennedyRows, { on: pages, by: true }), { kennedy: 50 });
  assert.equal((await listed(ownGames, kennedyRows, { on: pages })).n, 50, 'as the nightly check counts it');
});

test('eval 2: Cathedral, Sartell and Apollo before the fix: the same Promise lists their games between other schools', async () => {
  // School-feed 08 counted 16 that night (Apollo 3). The rows read the next day give Apollo a fourth by the same rule.
  assert.deepEqual(await listed(ownGames, ruleBefore, { on: pages, by: true }), { apollo: 4, cathedral: 9, sartell: 4 });
});

test('eval 3: the 19 pages after the fix: every Schools and teams Promise lists nothing', async () => {
  const { rows: [page] } = await pages.query(`select count(*)::int as pages, sum(jsonb_array_length(f -> 'coming'))::int as coming
    from public.teams t, lateral public.school_feed(t.uuid, 0) f where t.local`);
  assert.ok(page.pages === 19 && page.coming >= CASES.events.length, `the 19 pages of that night hold its Events: ${JSON.stringify(page)}`);
  const ours = PROMISES.filter((p) => p.department === 'Schools and teams');
  assert.ok(ours.length >= 6, 'at least 6 Promises');
  for (const promise of ours) assert.deepEqual(await listed(promise, '', { on: pages }), { n: 0, ids: [] }, promise.sentence);
});
