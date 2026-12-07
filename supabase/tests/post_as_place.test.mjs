// Fixed stories for an Owner posting as their Place (supabase/migrations/*_post_as_place.sql; BP app
// docs/plans/business-accounts, ticket 09): only someone who runs the Place posts, changes or deletes as it, the 10 a day
// are the Place's, and its card and its followers' feed show the Place. Run: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const as = signedIn(db);
const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const [OWNER, STRANGER, WAITER, FAN, CAFE, GROUP] = [1, 2, 3, 4, 5, 6].map(id);
const ENTRY = 'own-cafe';
await people(db, OWNER, STRANGER, WAITER, FAN);
await db.query(`insert into public.town_profiles (user_id, display_name)
                select unnest($1::uuid[]), unnest(array['Pat Owner', 'Sam Stranger', 'Wes Waiting', 'Fran Fan'])`,
  [[OWNER, STRANGER, WAITER, FAN]]);
await db.query(`insert into public.places (id, name, lat, lon, family, primary_type, entry_id)
                values ($1, 'Own Cafe', 45.56, -94.32, 'business', 'cafe', $2)`, [CAFE, ENTRY]);
await db.query(`insert into public.place_claims (user_id, kind, target, state, proof) values ($1, 'place', $2, 'linked', 'jesse')`,
  [OWNER, ENTRY]);
await db.query(`insert into public.place_claims (user_id, kind, target, state) values ($1, 'place', $2, 'waiting')`,
  [WAITER, ENTRY]);
await db.query(`insert into public.clubs (id, name) values ($1, 'Book Club')`, [GROUP]);
await db.query(`insert into public.town_follows (follower_id, target_type, target_id) values ($1, 'place', $2)`, [FAN, CAFE]);

let n = 100;
/** `who` inserts a pending post (or, with kind 'event', an Event) through the app's own rules; its id, or the error. */
async function post(who, extra = {}) {
  const row = { id: id(++n), submitted_by: who, category: 'other', kind: 'post', title: 'Dogs welcome on the patio',
                ...(extra.kind === 'event' ? { title: 'Music Bingo', event_date: '2026-12-12', start_time: '7:00 PM',
                                               location: 'Own Cafe' } : {}), ...extra };
  const cols = Object.keys(row);
  try {
    await as(who, `insert into public.club_events (${cols.join(', ')}) values (${cols.map((_, i) => `$${i + 1}`).join(', ')})`,
      Object.values(row));
    return row.id;
  } catch (e) { return e.message; }
}
const claim = async (event, who) =>
  (await db.query('select public.claim_submit($1, $2) as ok', [event, who])).rows[0].ok;

test('only someone who runs the Place posts as it', async () => {
  assert.match(await post(OWNER, { as_place: ENTRY }), /^0{8}-/);
  assert.match(await post(STRANGER, { as_place: ENTRY }), /row-level security/, 'a stranger');
  assert.match(await post(WAITER, { as_place: ENTRY }), /row-level security/, 'a Claim still waiting (the Place is locked)');
  assert.match(await post(OWNER, { as_place: ENTRY, kind: 'event', club_id: GROUP }), /row-level security/,
    'never as the Place and a Group at once');
  // A row slipped in another way still isn't taken by the check.
  await db.exec('reset role');
  await db.query(`insert into public.club_events (id, submitted_by, kind, title, category, as_place) values ($1, $2, 'post', 'x', 'other', $3)`,
    [id(90), STRANGER, ENTRY]);
  assert.equal(await claim(id(90), STRANGER), false);
});

test('the check takes the Owner\'s post and Event as the Place, Public only', async () => {
  assert.equal(await claim(await post(OWNER, { as_place: ENTRY }), OWNER), true);
  assert.equal(await claim(await post(OWNER, { as_place: ENTRY, kind: 'event' }), OWNER), true);
  assert.equal(await claim(await post(OWNER, { as_place: ENTRY, friends_only: true }), OWNER), false, 'Friends only');
});

test('the 10 a day are the Place\'s, apart from the Owner\'s own', async () => {
  await db.exec(`reset role; delete from public.club_events`);
  for (let i = 0; i < 10; i++) assert.equal(await claim(await post(OWNER, { as_place: ENTRY }), OWNER), true, `post ${i + 1}`);
  assert.equal(await claim(await post(OWNER, { as_place: ENTRY }), OWNER), false, 'the 11th as the Place');
  assert.equal(await claim(await post(OWNER), OWNER), true, 'the Owner\'s own post still goes');
});

test('the Owner deletes and edits as the Place only while they run it', async () => {
  await db.exec(`reset role; delete from public.club_events`);
  const ev = await post(OWNER, { as_place: ENTRY, kind: 'event' });
  const words = await post(OWNER, { as_place: ENTRY });
  await db.query(`update public.club_events set status = 'approved' where id = any($1)`, [[ev, words]]);
  await as(STRANGER, 'delete from public.club_events where id = $1', [ev]);
  assert.equal((await db.query('select count(*)::int as n from public.club_events where id = $1', [ev])).rows[0].n, 1);
  await as(OWNER, 'delete from public.club_events where id = $1', [ev]);
  assert.equal((await db.query('select count(*)::int as n from public.club_events where id = $1', [ev])).rows[0].n, 0,
    'a live Event as the Place');
  await db.query(`update public.place_claims set state = 'removed' where user_id = $1`, [OWNER]);
  assert.equal((await db.query(`select public.claim_edit($1, $2, 'New words', null) as r`, [words, OWNER])).rows[0].r, 'refused');
  await as(OWNER, 'delete from public.club_events where id = $1', [words]);
  assert.equal((await db.query('select count(*)::int as n from public.club_events where id = $1', [words])).rows[0].n, 1,
    'no longer runs it');
  await db.query(`update public.place_claims set state = 'linked' where user_id = $1 and state = 'removed'`, [OWNER]);
  assert.equal((await db.query(`select public.claim_edit($1, $2, 'New words', null) as r`, [words, OWNER])).rows[0].r, 'claimed');
});

test('the card shows the Place, and its followers get it as a follow', async () => {
  await db.exec(`reset role; delete from public.club_events`);
  const ev = await post(OWNER, { as_place: ENTRY, kind: 'event', event_date: new Date(Date.now() + 86400e3).toISOString().slice(0, 10) });
  const words = await post(OWNER, { as_place: ENTRY });
  await db.query(`update public.club_events set status = 'approved', checked_at = now() where id = any($1)`, [[ev, words]]);
  const host = (await db.query('select card -> \'host\' as h from private.event_cards(array[$1]::uuid[])', [ev])).rows[0].h;
  assert.equal(host.target_type, 'place');
  assert.equal(host.name, 'Own Cafe');
  for (const [who, reason] of [[FAN, 'follow'], [STRANGER, null]]) {
    const rows = await as(who, `select id, kind, reason, reason_name, poster from public.get_town_feed(now(), true)`);
    const p = rows.find((r) => r.id === words);
    assert.ok(p, `${who} sees the post`);
    assert.equal(p.poster.name, 'Own Cafe');
    assert.equal(p.poster.as, 'place');
    assert.equal(p.poster.host.target_id, CAFE);
    assert.equal(p.reason, reason);
    const e = rows.find((r) => r.id === ev);
    assert.ok(e, `${who} sees the Event`);
    assert.equal(e.reason === 'follow', reason === 'follow', 'the Event is a follow by the Place');
    if (reason) assert.equal(p.reason_name, 'Own Cafe');
  }
  const mine = (await as(OWNER, `select poster from public.get_town_feed(now(), true) where id = $1`, [words]))[0];
  assert.equal(mine.poster.runs, true, 'the Owner gets Edit and Delete');
});
