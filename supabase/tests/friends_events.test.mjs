// Fixed stories for Friends Events (supabase/migrations/*_friends_events.sql; BP app backlog 101): a neighbour's Event
// for Friends goes through the instant check, and only they and their friends see it, are Going, heart it or hear of
// it; the signed-out calendar never has it. Run: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';
import { signedIn } from './as.mjs';
import { townDay } from './town_day.mjs';

const db = await realDatabase();
const as = signedIn(db);
const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const [HOST, PAL, STRANGER, GROUP] = [1, 2, 3, 4].map(id);
await people(db, HOST, PAL, STRANGER);
await db.query(`insert into public.town_profiles (user_id, display_name)
                select unnest($1::uuid[]), unnest(array['Hana Host', 'Pat Pal', 'Sam Stranger'])`, [[HOST, PAL, STRANGER]]);
const befriend = () => db.query(`insert into private.friendships (a, b, requested_by) values ($1, $2, $1)
                                 on conflict do nothing`, [[HOST, PAL].sort()[0], [HOST, PAL].sort()[1]]);
await befriend();
await db.query(`insert into public.clubs (id, name) values ($1, 'Book Club')`, [GROUP]);

let n = 100;
/** HOST inserts a pending Event through the app's own rules, as New event does; its id. */
async function newEvent(extra = {}) {
  const row = { id: id(++n), submitted_by: HOST, kind: 'event', category: 'other', title: 'Hana\'s birthday',
                event_date: townDay(3), start_time: '19:00', location: 'Our place', friends_only: true, ...extra };
  const cols = Object.keys(row);
  // A Group's Event goes straight in: the check is what's under test here, not the insert rule.
  const run = row.club_id ? async (sql, v) => { await db.exec('reset role'); await db.query(sql, v); } : (sql, v) => as(HOST, sql, v);
  await run(`insert into public.club_events (${cols.join(', ')}) values (${cols.map((_, i) => `$${i + 1}`).join(', ')})`,
    Object.values(row));
  return row.id;
}
const claim = async (event) => (await db.query('select public.claim_submit($1, $2) as ok', [event, HOST])).rows[0].ok;
/** Through the check and approved, as moderate-post leaves it. */
async function live(extra) {
  const ev = await newEvent(extra);
  assert.equal(await claim(ev), true);
  await db.query(`update public.club_events set status = 'approved' where id = $1`, [ev]);
  return ev;
}
const fails = async (fn) => { try { await fn(); return false; } catch { return true; } };

test('the instant check takes a Friends Event, never one in a Group', async () => {
  assert.equal(await claim(await newEvent()), true);
  assert.equal(await claim(await newEvent({ friends_only: false })), true, 'Public, as before');
  assert.equal(await claim(await newEvent({ club_id: GROUP })), false, 'Friends in a Group');
});

test('the Town feed and the Event page: its poster and their friends, nobody else', async () => {
  const ev = await live();
  for (const [who, sees] of [[HOST, true], [PAL, true], [STRANGER, false], [null, false]]) {
    const feed = await as(who, 'select id from public.get_town_feed(now(), true)');
    assert.equal(feed.some((r) => r.id === ev), sees, `feed, ${who}`);
    // The Event page's own read of the row (its map spot, a link from a push), under the "read events" rule.
    assert.equal((await as(who, 'select id from public.club_events where id = $1', [ev])).length, sees ? 1 : 0, `row, ${who}`);
  }
  const card = (await db.query('select card from private.event_cards(array[$1]::uuid[])', [ev])).rows[0].card;
  assert.equal(card.friends_only, true, 'the card says so, for Share');
  assert.equal(card.host.target_id, HOST, 'and whose it is');
});

test('the Event calendar: friends see it built or copied; signed out never, copy or not', async () => {
  const ev = await live({ title: 'Friends potluck' });
  const pub = await live({ title: 'Open yard sale', friends_only: false });
  const read = async (who) => (await as(who, 'select card from public.get_town_calendar()')).map((r) => r.card.id);
  const check = async (how) => {
    for (const [who, sees] of [[HOST, true], [PAL, true], [STRANGER, false], [null, false]]) {
      const ids = await read(who);
      assert.equal(ids.includes(ev), sees, `${how}, ${who}`);
      assert.ok(ids.includes(pub), `${how}, ${who} sees the Public one`);
    }
    const mine = (await as(PAL, 'select public.get_town_calendar_mine() as m'))[0].m;
    if (mine) assert.ok(mine.ids.includes(ev) && mine.cards[ev], `${how}: a friend holding the file gets its card apart`);
  };
  await check('built');
  await db.exec('reset role; refresh materialized view concurrently private.town_calendar_copy');
  assert.equal((await db.query('select for_all from private.town_calendar_copy where id = $1', [ev])).rows[0].for_all, false);
  await check('copied');
  const order = (await as(PAL, 'select id from public.get_calendar_order()')).map((r) => r.id);
  assert.ok(order.includes(ev), 'For you orders it for a friend');
  assert.ok(!(await as(STRANGER, 'select id from public.get_calendar_order()')).some((r) => r.id === ev));
});

test('only who may see it is Going, hearts it, opens who is Going or gets its card in a chat', async () => {
  const ev = await live({ title: 'Game night' });
  assert.equal(await fails(() => as(STRANGER, 'insert into public.event_rsvps (event_id, user_id) values ($1, $2)', [ev, STRANGER])), true);
  assert.equal(await fails(() => as(STRANGER, 'insert into public.event_likes (event_id, user_id) values ($1, $2)', [ev, STRANGER])), true);
  await as(PAL, 'insert into public.event_rsvps (event_id, user_id) values ($1, $2)', [ev, PAL]);
  await as(PAL, 'insert into public.event_likes (event_id, user_id) values ($1, $2)', [ev, PAL]);
  assert.equal(await fails(() => as(STRANGER, 'select * from public.get_event_going($1)', [ev])) ||
               (await as(STRANGER, 'select * from public.get_event_going($1)', [ev])).length === 0, true, 'who is Going');
  assert.equal((await as(STRANGER, 'select private.sees_group_event($1) as ok', [ev]))[0].ok, false);
  assert.equal((await as(PAL, 'select private.sees_group_event($1) as ok', [ev]))[0].ok, true);
  assert.equal(await fails(() => as(STRANGER, `select * from public.send_chat_message(p_chat => null, p_to => $1, p_client => gen_random_uuid(), p_event => $2)`,
                                    [PAL, ev])), true, 'a stranger can\'t send it');
});

test('an unfriend takes their Going and Heart off each other\'s Friends Events, and only those', async () => {
  const ev = await live({ title: 'Movie night' });
  const pub = await live({ title: 'Block party', friends_only: false });
  for (const e of [ev, pub]) {
    await as(PAL, 'insert into public.event_rsvps (event_id, user_id) values ($1, $2)', [e, PAL]);
    await as(PAL, 'insert into public.event_likes (event_id, user_id) values ($1, $2)', [e, PAL]);
  }
  await as(PAL, 'select public.unfriend($1)', [HOST]);
  const left = async (t) => (await db.query(`select event_id from public.${t} where user_id = $1`, [PAL])).rows.map((r) => r.event_id);
  for (const t of ['event_rsvps', 'event_likes']) {
    assert.ok(!(await left(t)).includes(ev), `${t}: the Friends one goes`);
    assert.ok((await left(t)).includes(pub), `${t}: the Public one stays`);
  }
  assert.ok(!(await as(PAL, 'select id from public.get_town_feed(now(), true)')).some((r) => r.id === ev), 'and its card');
  await befriend();
});
