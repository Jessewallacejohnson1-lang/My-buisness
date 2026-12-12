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

// business-accounts 16: an Organizer's page posts as itself the way a Place does, and the bell names the Place or page.
const [PAGER, CHOIR_FAN, CHOIR, SINGER] = [7, 8, 9, 10].map(id);
const CHOIR_NAME = 'River Chorale';
test('an Organizer page posts as itself: only its runner, its own 10 a day, its card and its followers', async () => {
  await db.exec(`reset role; delete from public.club_events`);
  await people(db, PAGER, CHOIR_FAN, SINGER);
  await db.query(`insert into public.town_profiles (user_id, display_name)
                  select unnest($1::uuid[]), unnest(array['Paige Runner', 'Cory Fan', 'Sid Singer'])`, [[PAGER, CHOIR_FAN, SINGER]]);
  await db.query(`insert into public.town_pages (id, town, slug, name, kind, source_name)
                  values ($1, 'st-joseph-mn', 'river-chorale', $2, 'Choir', $2)`, [CHOIR, CHOIR_NAME]);
  await db.query(`insert into public.place_claims (user_id, kind, target, state, proof) values ($1, 'page', $2, 'linked', 'jesse')`,
    [PAGER, CHOIR]);
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id) values ($1, 'page', $2)`, [CHOIR_FAN, CHOIR]);
  assert.match(await post(STRANGER, { as_page: CHOIR }), /row-level security/, 'a stranger');
  assert.match(await post(OWNER, { as_page: CHOIR }), /row-level security/, 'a Place\'s Owner is not the page\'s');
  assert.match(await post(PAGER, { as_place: ENTRY, as_page: CHOIR }), /row-level security|club_events_one_author/,
    'never as a Place and a page at once');
  const ev = await post(PAGER, { as_page: CHOIR, kind: 'event', event_date: new Date(Date.now() + 86400e3).toISOString().slice(0, 10) });
  const words = await post(PAGER, { as_page: CHOIR });
  assert.equal(await claim(ev, PAGER), true, 'the Event as the page');
  assert.equal(await claim(words, PAGER), true, 'the post as the page');
  for (let i = 0; i < 8; i++) assert.equal(await claim(await post(PAGER, { as_page: CHOIR }), PAGER), true, `post ${i + 3}`);
  assert.equal(await claim(await post(PAGER, { as_page: CHOIR }), PAGER), false, 'the 11th as the page');
  assert.equal(await claim(await post(PAGER), PAGER), true, 'the runner\'s own post still goes');

  await db.query(`update public.club_events set status = 'approved' where id = any($1)`, [[ev, words]]);
  const host = (await db.query('select card -> \'host\' as h from private.event_cards(array[$1]::uuid[])', [ev])).rows[0].h;
  assert.equal(host.target_type, 'page');
  assert.equal(host.name, CHOIR_NAME);
  const rows = await as(CHOIR_FAN, `select id, reason, reason_name, poster from public.get_town_feed(now(), true)`);
  const p = rows.find((r) => r.id === words);
  assert.ok(p, 'the follower sees the post');
  assert.equal(p.poster.name, CHOIR_NAME);
  assert.equal(p.poster.as, 'page');
  assert.equal(p.reason, 'follow');
  assert.equal(rows.find((r) => r.id === ev)?.reason, 'follow', 'the Event is a follow by the page');

  // An ex-runner: no edit, no delete.
  await db.query(`update public.place_claims set state = 'removed' where user_id = $1`, [PAGER]);
  assert.equal((await db.query(`select public.claim_edit($1, $2, 'New words', null) as r`, [words, PAGER])).rows[0].r, 'refused');
  await as(PAGER, 'delete from public.club_events where id = $1', [words]);
  assert.equal((await db.query('select count(*)::int as n from public.club_events where id = $1', [words])).rows[0].n, 1);
  await db.query(`update public.place_claims set state = 'linked' where user_id = $1 and state = 'removed'`, [PAGER]);
});

test('the bell names the Place or page, follows its mute, and its comments reach whoever runs it', async () => {
  await db.exec(`reset role; delete from public.club_events; delete from public.feed_mutes`);
  const named = [{ kind: 'user', id: SINGER, name: 'Sid Singer' }];
  const fromCafe = await post(OWNER, { as_place: ENTRY, title: 'Thanks @Sid Singer', at_names: JSON.stringify(named) });
  const fromChoir = await post(PAGER, { as_page: CHOIR, title: 'Solo by @Sid Singer', at_names: JSON.stringify(named) });
  const fromPerson = await post(OWNER, { title: 'Hi @Sid Singer', at_names: JSON.stringify(named) });
  await db.query(`update public.club_events set status = 'approved', checked_at = now() where id = any($1)`,
    [[fromCafe, fromChoir, fromPerson]]);

  const bell = async () => Object.fromEntries((await as(SINGER, 'select id, poster from public.get_my_mentions()'))
    .map((r) => [r.id, r.poster.name]));
  let got = await bell();
  assert.equal(got[fromCafe], 'Own Cafe', 'a Place\'s post names the Place');
  assert.equal(got[fromChoir], CHOIR_NAME, 'a page\'s post names the page');
  assert.equal(got[fromPerson], 'Pat Owner', 'the Owner\'s own post still names them');

  await db.exec('reset role');
  await db.query(`insert into public.feed_mutes (user_id, host, name) values ($1, $2, 'Own Cafe')`, [SINGER, ENTRY]);
  got = await bell();
  assert.equal(got[fromCafe], undefined, 'a muted Place leaves the bell');
  assert.equal(got[fromPerson], 'Pat Owner', 'muting the Place doesn\'t mute its Owner');

  // A comment on the page's post: "commented" for whoever runs the page now, under the page's name.
  await db.query(`insert into public.event_comments (event_id, user_id, body, status) values ($1, $2, 'Lovely', 'shown')`, [fromChoir, CHOIR_FAN]);
  const notices = async (who) => await as(who, 'select id, how, poster from public.get_my_comment_notices()');
  const mine = (await notices(PAGER)).find((r) => r.id === fromChoir);
  assert.equal(mine?.how, 'commented');
  assert.equal(mine.poster.name, CHOIR_NAME);
  await db.query(`update public.place_claims set state = 'removed' where user_id = $1`, [PAGER]);
  assert.equal((await notices(PAGER)).find((r) => r.id === fromChoir), undefined, 'an ex-runner no longer hears');
  await db.query(`update public.place_claims set state = 'linked' where user_id = $1 and state = 'removed'`, [PAGER]);
});
