// Fixed stories for the 1.0.1 alerts (supabase/migrations/*_next_alerts.sql, BP app docs/plans/notifications, ticket
// 04), run in PGlite: who each new kind tells and never tells, its words, that each tells once, the switch that starts
// off, and that the app icon's number is counted only for message and friend kinds.
// Run: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const as = signedIn(db);
const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const [HAL, ANA, BEN, CAL, QUIET] = [1, 2, 3, 4, 5].map(id);
const [EVENT, GAME, GROUP, EARLY, LATER] = [901, 902, 903, 904, 905].map(id);
const today = () => db.query(`select (now() at time zone 'America/Chicago')::date::text as d`).then((r) => r.rows[0].d);

async function reset() {
  await db.exec(`reset role; reset request.jwt.claims; reset fake.net_down;
    delete from private.push_sent; delete from private.club_invites; delete from private.club_requests;
    delete from private.blocks; delete from private.friend_requests; delete from private.friendships;
    delete from public.event_likes; delete from public.event_rsvps; delete from public.club_members;
    delete from public.club_events; delete from public.clubs; delete from public.push_tokens;
    delete from public.town_profiles; delete from auth.users; delete from vault.decrypted_secrets; delete from fake.calls;
    insert into vault.decrypted_secrets values ('push_send_key', 'send-only-key');`);
  for (const [who, name, anonymous = false] of [[HAL, 'Hal Meyer'], [ANA, 'Ana Ruiz'], [BEN, 'Ben Ortiz'],
    [CAL, 'Cal Lund'], [QUIET, 'Anon Ymous', true]]) {
    await db.query('insert into auth.users (id, is_anonymous) values ($1, $2)', [who, anonymous]);
    await db.query('insert into public.town_profiles (user_id, display_name, birthday) values ($1, $2, $3)',
      [who, name, '1980-01-01']);
  }
  const d = await today();
  await db.query(`insert into public.club_events (id, title, status, kind, event_date, start_time, submitted_by) values
    ($1, 'Rocktoberfest', 'approved', 'event', $3, '4 PM', $2), ($4, 'Pancake Breakfast', 'approved', 'event', $3, '7:30 AM', $2),
    ($5, 'Music in Millstream Park', 'approved', 'event', '2037-12-11', '6 PM', $2)`, [EVENT, HAL, d, EARLY, LATER]);
  await db.query(`insert into public.teams (id, name, short_name, nickname) values
    ('t-sju', 'Saint John''s', 'Saint John''s', 'Johnnies'), ('t-gac', 'Gustavus', 'Gustavus', 'Gusties')
    on conflict (id) do nothing`);
  await db.query(`insert into public.club_events (id, title, status, kind, event_date, start_time, sport, team_ids, submitted_by)
    values ($1, 'Johnnies vs Gusties', 'approved', 'event', $2, '1 PM', 'Football', array['t-sju', 't-gac'], $3)`,
  [GAME, d, HAL]);
  await db.query(`insert into public.clubs (id, name, status, submitted_by) values ($1, 'St. Cloud River Runners', 'approved', $2)`,
    [GROUP, HAL]);
}

async function sent() {
  const rows = (await db.query('select content from fake.calls')).rows;
  await db.exec('delete from fake.calls');
  return rows.map((r) => {
    const b = JSON.parse(r.content);
    return [b.kind, b.user_ids.sort(), b.body, b.link];
  }).sort((a, b) => a[2].localeCompare(b[2]));
}
const going = (event, who) => db.query('insert into public.event_rsvps (event_id, user_id) values ($1, $2)', [event, who]);
const friends = async (a, b) => {
  await as(a, 'select public.send_friend_request($1)', [b]);
  await as(b, 'select public.confirm_friend_request($1)', [a]);
};
const at = (hour) => db.query(`select private.morning_alerts(((now() at time zone 'America/Chicago')::date + make_interval(hours => $1))
  at time zone 'America/Chicago') as n`, [hour]).then((r) => r.rows[0].n);
const e = (x) => `https://blockpartymn.com/e/${x}`;
const g = (x) => `https://blockpartymn.com/g/${x}`;

test('the morning of: 7 AM tells the Events that start before 9, 9 AM the rest, once each, never another hour', async () => {
  await reset();
  await going(EVENT, ANA); await going(EARLY, ANA); await going(EARLY, BEN); await going(LATER, CAL);
  await sent();
  assert.equal(await at(8), 0);
  assert.equal(await at(7), 2);
  assert.deepEqual(await sent(), [['event_today', [ANA, BEN].sort(), 'Pancake Breakfast is today at 7:30 AM.', e(EARLY)]]);
  assert.equal(await at(9), 1);
  assert.deepEqual(await sent(), [['event_today', [ANA], 'Rocktoberfest is today at 4 PM.', e(EVENT)]],
    'the breakfast was told at 7, and next year\'s Event waits');
  assert.equal(await at(9), 0, 'a second run tells no one twice');
});

test('the morning of skips a canceled Event and says "is today." when the start doesn\'t read', async () => {
  await reset();
  await db.query(`update public.club_events set start_time = 'TBA' where id = $1`, [EVENT]);
  await db.query(`update public.club_events set cancelled_at = now() where id = $1`, [EARLY]);
  await going(EVENT, ANA); await going(EARLY, ANA);
  await sent();
  await at(9);
  assert.deepEqual(await sent(), [['event_today', [ANA], 'Rocktoberfest is today.', e(EVENT)]]);
});

test('a final reaches only the people Going, once, winner first by nickname; a tie on penalties says so', async () => {
  await reset();
  await going(GAME, ANA); await going(GAME, BEN);
  await db.query('delete from public.event_rsvps where user_id = $1', [BEN]);
  await sent();
  await db.query(`update public.club_events set final_score = array[23, 33] where id = $1`, [GAME]);
  assert.deepEqual(await sent(), [['game_final', [ANA], 'Gusties beat Johnnies 33–23.', e(GAME)]],
    'Ben left with "Can\'t go?"');
  await db.query(`update public.club_events set final_score = null where id = $1`, [GAME]);
  await db.query(`update public.club_events set final_score = array[1, 1],
    live_score = '{"shootout": {"score": [5, 4], "who": "SJU"}}' where id = $1`, [GAME]);
  assert.deepEqual(await sent(), [], 'a score cleared and read again tells no one twice');
  await db.query('delete from private.push_sent');
  await db.query(`update public.club_events set final_score = null where id = $1`, [GAME]);
  await db.query(`update public.club_events set final_score = array[1, 1] where id = $1`, [GAME]);
  assert.deepEqual((await sent()).map((a) => a[2]), ['Johnnies beat Gusties 5–4 on penalties.']);
  await db.query('delete from private.push_sent');
  await db.query(`update public.club_events set final_score = null, live_score = null where id = $1`, [GAME]);
  await db.query(`update public.club_events set final_score = array[7, 7] where id = $1`, [GAME]);
  assert.deepEqual((await sent()).map((a) => a[2]), ['Johnnies tied Gusties 7–7.']);
});

test('a score set by hand on an old game tells no one', async () => {
  await reset();
  await db.query(`update public.club_events set event_date = event_date - 5 where id = $1`, [GAME]);
  await going(GAME, ANA);
  await db.query(`update public.club_events set final_score = array[33, 23] where id = $1`, [GAME]);
  assert.deepEqual(await sent(), []);
});

test('a Group invite and a private Group\'s yes reach the person, with the Group\'s link', async () => {
  await reset();
  await db.query('insert into public.club_members (club_id, user_id) values ($1, $2)', [GROUP, HAL]);
  await friends(HAL, ANA);
  await sent();
  await as(HAL, 'select public.invite_to_group($1, $2::uuid[])', [GROUP, [ANA]]);
  await as(HAL, 'select public.invite_to_group($1, $2::uuid[])', [GROUP, [ANA]]);
  assert.deepEqual(await sent(), [['group_invite', [ANA], 'Hal Meyer invited you to St. Cloud River Runners.', g(GROUP)]],
    'an invite sent twice alerts once');
  await db.query('update public.clubs set private = true where id = $1', [GROUP]);
  await as(BEN, 'select public.ask_to_join($1)', [GROUP]);
  await as(HAL, 'select public.answer_join($1, $2, true)', [GROUP, BEN]);
  assert.deepEqual(await sent(), [['group_yes', [BEN], 'St. Cloud River Runners accepted your request.', g(GROUP)]]);
  await db.query('insert into public.club_members (club_id, user_id) values ($1, $2)', [GROUP, CAL]);
  assert.deepEqual(await sent(), [], 'a member added by SQL, with no one signed in, is nobody\'s yes');
});

test('a Group\'s new Event tells its members but the poster once it is live; a change of status after does not', async () => {
  await reset();
  for (const who of [HAL, ANA, BEN]) await db.query('insert into public.club_members (club_id, user_id) values ($1, $2)', [GROUP, who]);
  await db.query('insert into private.blocks (blocker_id, blocked_id) values ($1, $2)', [BEN, HAL]);
  await db.query(`insert into public.club_events (id, title, status, kind, event_date, start_time, club_id, submitted_by)
    values ($1, 'Long Run', 'pending', 'event', '2037-12-12', '7 AM', $2, $3)`, [id(950), GROUP, HAL]);
  assert.deepEqual(await sent(), [], 'pending: nobody yet');
  await db.query(`update public.club_events set status = 'approved' where id = $1`, [id(950)]);
  assert.deepEqual(await sent(), [['group_event', [ANA],
    'St. Cloud River Runners added an event: Long Run, Sat, Dec 12 · 7 AM.', e(id(950))]], 'Ben blocked Hal');
  await db.query(`update public.club_events set status = 'approved' where id = $1`, [id(950)]);
  assert.deepEqual(await sent(), []);
  await db.query(`update public.club_events set status = 'rejected' where id = $1`, [id(950)]);
  await db.query(`update public.club_events set status = 'approved' where id = $1`, [id(950)]);
  assert.deepEqual(await sent(), [], 'taken out and put back: no second alert');
});

test('a Friend Going to an Event you hearted: nothing until you turn it on, then once, never a hidden Going', async () => {
  await reset();
  await friends(ANA, BEN); await friends(ANA, CAL);
  await db.query('insert into public.event_likes (event_id, user_id) values ($1, $2)', [LATER, ANA]);
  await sent();
  assert.deepEqual((await as(ANA, 'select public.get_push_off() as k'))[0].k, ['friend_going'], 'it starts off');
  await going(LATER, BEN);
  assert.deepEqual(await sent(), [], 'off: nothing');
  assert.deepEqual((await as(ANA, `select public.set_push_off('friend_going', false) as k`))[0].k, []);
  await going(LATER, CAL);
  assert.deepEqual(await sent(), [['friend_going', [ANA], 'Cal Lund is going to Music in Millstream Park.', e(LATER)]]);
  await db.query('delete from public.event_rsvps where user_id = $1', [CAL]);
  await going(LATER, CAL);
  assert.deepEqual(await sent(), [], 'Going again tells no one twice');
  await db.query('update public.town_profiles set plans_to_friends = false where user_id = $1', [BEN]);
  await db.query('delete from public.event_rsvps where user_id = $1', [BEN]);
  await db.query('delete from private.push_sent');
  await going(LATER, BEN);
  assert.deepEqual(await sent(), [], 'Ben keeps his plans from friends');
});

test('the new switches turn off and on; the app icon\'s number is counted only for message and friend kinds', async () => {
  await reset();
  assert.deepEqual((await as(ANA, `select public.set_push_off('game_final', true) as k`))[0].k, ['game_final', 'friend_going']);
  await db.query(`insert into public.push_tokens (user_id, token, sandbox) values ($1, repeat('ab', 32), false)`, [ANA]);
  const people = async (kind) => (await db.query('select * from public.push_people($1::uuid[], $2)', [[ANA, BEN], kind])).rows;
  assert.deepEqual((await people('game_final')).map((p) => p.user_id), [BEN]);
  assert.deepEqual((await people('event_today')).map((p) => p.badge), [null, null]);
  assert.deepEqual((await people('message')).find((p) => p.user_id === ANA).badge, 0);
  await assert.rejects(as(ANA, `select public.set_push_off('hearts', true)`));
});
