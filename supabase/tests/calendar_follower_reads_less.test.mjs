// The Event calendar stays fast for a reader who follows many teams (BP app launch-ready 37): calendar_games_out and
// events_shown_to ask activity_has_event only about an activity whose team the game names. No answer may change: each
// reader's kept school games and seen Events are the same as the functions they replaced (made again here from their
// migrations, as `*_was`). Run: `npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { realDatabase, people, migrations } from './fixture.mjs';

const db = await realDatabase();
const FAN = '00000000-0000-0000-0000-00000000037a';
const SCHOOLS = '00000000-0000-0000-0000-00000000037b';
const NEW = '00000000-0000-0000-0000-00000000037c';
const NOW = `('2026-12-05 09:00'::timestamp at time zone 'America/Chicago')`;

// The replaced functions, renamed, from the migrations that made them.
const read = (file, from, to) => {
  const s = readFileSync(join(migrations, file), 'utf8');
  const start = s.indexOf(from);
  return s.slice(start, s.indexOf(to, start) + to.length);
};
await db.exec(read('20261130040246_who_may_see_an_event.sql', 'create or replace function private.events_shown_to', '\n$$;')
  .replace('private.events_shown_to(', 'private.events_shown_to_was('));
await db.exec(read('20261208151536_calendar_school_games.sql', 'create function private.calendar_games_out', '\n$$;')
  .replace('private.calendar_games_out(', 'private.calendar_games_out_was('));
await db.exec(`grant execute on function private.events_shown_to_was(uuid[], timestamptz, boolean, boolean) to anon, authenticated;
               grant execute on function private.calendar_games_out_was(uuid[]) to anon, authenticated`);

async function both(who) {
  await db.exec('reset role');
  if (who) await db.exec(`set role authenticated; set request.jwt.claims = '${JSON.stringify({ sub: who })}'`);
  else await db.exec('set role anon');
  const ask = async (sql) => (await db.query(sql)).rows.map((r) => r.id).sort();
  const ids = 'array(select id from public.club_events)';
  const out = {
    games: await ask(`select id from private.calendar_games_out(${ids}) id`),
    gamesWas: await ask(`select id from private.calendar_games_out_was(${ids}) id`),
    shown: await ask(`select id from private.events_shown_to(${ids}, ${NOW}) id`),
    shownWas: await ask(`select id from private.events_shown_to_was(${ids}, ${NOW}) id`),
  };
  await db.exec('reset role; reset request.jwt.claims');
  return out;
}

test("each reader's kept school games and seen Events are the same as before", async () => {
  await db.exec('reset role');
  await people(db, FAN, SCHOOLS, NEW);
  for (const who of [FAN, SCHOOLS, NEW])
    await db.query(`insert into public.town_profiles (user_id, interests, birthday) values ($1, '{watch_sports}', '1985-03-02')`, [who]);

  // The schools whose activities play as a co-op, which the migrations name but don't make. Not local here, so none is
  // every game's opponent below.
  await db.exec(`insert into public.teams (id, name, short_name, local)
                 select distinct team_id, team_id, team_id, false from public.team_activities on conflict (id) do nothing`);
  // A game for each of 90 real activities (every one a co-op or another school fields, then the rest by name): its team
  // (the co-op's, the fielder's or its own) against another local school, high school or middle school, by its sport;
  // every third middle school one named only by its activity, as a school's calendar writes them.
  const { rows: acts } = await db.query(
    `select a.id, a.name, coalesce(a.coop, a.fielded_by, a.team_id) as side,
            (select t.id from public.teams t where t.local and t.id <> coalesce(a.coop, a.fielded_by, a.team_id)
             order by t.id limit 1) as other
     from public.team_activities a order by (a.fielded_by is null and a.coop is null), a.team_id, a.name limit 90`);
  let n = 0;
  for (const a of acts) {
    const young = n % 2 === 1, byName = young && n % 3 === 0;
    await db.query(
      `insert into public.club_events (kind, title, event_date, start_time, status, interests_tagged_at, source_name,
                                       interests, importance, team_ids, sport, activity_team, activity_name)
       values ('event', $1, '2026-12-08', '7 PM', 'approved', now(), $2, $3, 3, $4, $5, $6, $7)`,
      [`${a.side} ${a.name} vs ${a.other}`, a.side, ['watch_sports', young ? 'middle_school' : 'high_school'],
       [a.side, a.other], byName ? null : a.name, byName ? a.side : null, byName ? a.name : null]);
    n++;
  }

  // FAN stars 25 activities, co-ops and fielded ones among them; SCHOOLS follows three whole schools whose activities
  // play under another team's name, those with the fewest: Tech, Apollo and Cathedral share nearly every game here.
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id)
                  select $1, 'activity', id from public.team_activities where id = any($2)`,
                 [FAN, acts.filter((_, i) => i % 3 === 0).slice(0, 25).map((a) => a.id)]);
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id)
                  select $1, 'team', uuid from public.teams where id in (
                    select team_id from public.team_activities where fielded_by is not null or coop is not null
                    group by team_id order by count(*), team_id limit 3)`, [SCHOOLS]);

  const none = await both(NEW);
  for (const [who, label] of [[FAN, 'a fan of 25 activities'], [SCHOOLS, 'a follower of three schools'],
                              [NEW, 'a new account'], [null, 'signed out']]) {
    const r = await both(who);
    assert.ok(r.gamesWas.length >= 20, `${label}: ${r.gamesWas.length} games left out`);
    assert.deepEqual(r.games, r.gamesWas, `${label}: the school games left out`);
    assert.deepEqual(r.shown, r.shownWas, `${label}: the Events seen`);
    // The story reaches the parts it guards: each follower keeps games and sees middle school Events a new account doesn't.
    if (who === FAN || who === SCHOOLS) {
      assert.ok(r.gamesWas.length < none.gamesWas.length, `${label} keeps games`);
      assert.ok(r.shownWas.length > none.shownWas.length, `${label} sees middle school Events`);
    }
  }
});
