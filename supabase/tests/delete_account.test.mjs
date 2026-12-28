// Fixed stories for clear_account_rows, the rows half of Settings' Delete account (BP app docs/plans/launch-ready,
// ticket 01; the files and the account itself are the delete-account edge function's). Run in PGlite: `npm test`.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';

const db = await realDatabase();
const LEAVING = '00000000-0000-0000-0000-00000000000a';
const NEIGHBOR = '00000000-0000-0000-0000-00000000000b';
const id = (n) => `00000000-0000-0000-0000-0000000000${n}`;
const POST = id('e1');
const PENDING = id('e2');
const ALONE = id('e3');
const OTHERS = id('e4');
const PAST = id('e5');
const THEIRS = id('e6');
const FOUND = id('e7');
const PHOTO = 'https://example.test/event-images/a/photo.jpg';

async function reset() {
  await db.exec(`delete from private.chat_reports; delete from public.club_events; delete from auth.users;
    insert into auth.users (id) values ('${LEAVING}'), ('${NEIGHBOR}');
    insert into public.town_profiles (user_id, display_name) values ('${LEAVING}', 'Avery'), ('${NEIGHBOR}', 'Blake');
    insert into public.club_events (id, title, status, kind, submitted_by, event_date, image_url) values
      ('${POST}', 'my words', 'approved', 'post', '${LEAVING}', null, '${PHOTO}'),
      ('${PENDING}', 'Waiting', 'pending', 'event', '${LEAVING}', current_date + 7, '${PHOTO}'),
      ('${ALONE}', 'Only me', 'approved', 'event', '${LEAVING}', current_date + 7, '${PHOTO}'),
      ('${OTHERS}', 'Block party', 'approved', 'event', '${LEAVING}', current_date + 7, '${PHOTO}'),
      ('${PAST}', 'Last week', 'approved', 'event', '${LEAVING}', current_date - 7, '${PHOTO}'),
      ('${THEIRS}', 'Blake''s picnic', 'approved', 'event', '${NEIGHBOR}', current_date + 7, '${PHOTO}'),
      ('${FOUND}', 'Found at the library', 'approved', 'event', null, current_date + 7, '${PHOTO}');
    insert into public.event_rsvps (event_id, user_id) values
      ('${ALONE}', '${LEAVING}'),
      ('${OTHERS}', '${LEAVING}'), ('${OTHERS}', '${NEIGHBOR}'),
      ('${PAST}', '${NEIGHBOR}'),
      ('${THEIRS}', '${LEAVING}'), ('${THEIRS}', '${NEIGHBOR}');
    insert into public.event_likes (event_id, user_id) values ('${POST}', '${NEIGHBOR}');`);
}

async function as(role, sub, sql) {
  await db.exec(`set role ${role}; select set_config('request.jwt.claims', '${sub ? JSON.stringify({ sub }) : ''}', false);`);
  try { return await db.query(sql); } finally { await db.exec('reset role;'); }
}

const clear = () => as('service_role', null, `select public.clear_account_rows('${LEAVING}') keep`);
const events = async () => (await db.query(
  'select id, submitted_by, cancelled_at is not null as cancelled, image_url from public.club_events order by id')).rows;

test("their posts and Events go, except an upcoming Event others are Going to; nobody else's is touched", async () => {
  await reset();
  await clear();
  const left = await events();
  assert.deepEqual(left.map((e) => e.id), [OTHERS, THEIRS, FOUND]);
  const [kept, theirs, found] = left;
  assert.equal(kept.cancelled, true);
  assert.equal(kept.image_url, null, 'its photo file is about to go, so the card must not point at it');
  for (const e of [theirs, found]) {
    assert.equal(e.cancelled, false);
    assert.equal(e.image_url, PHOTO);
  }
});

test('once the account goes, the kept Event has no author and the people Going are told it was canceled', async () => {
  await reset();
  await clear();
  await db.exec(`delete from auth.users where id = '${LEAVING}'`);
  const left = await events();
  assert.equal(left.find((e) => e.id === OTHERS).submitted_by, null);
  const told = (await as('authenticated', NEIGHBOR, 'select card from public.get_my_changes()')).rows;
  assert.deepEqual(told.map((r) => r.card.id), [OTHERS]);
});

test('their Going leaves the counts of Events they were Going to', async () => {
  await reset();
  await clear();
  await db.exec(`delete from auth.users where id = '${LEAVING}'`);
  const going = (await db.query(`select user_id from public.event_rsvps where event_id = '${THEIRS}'`)).rows;
  assert.deepEqual(going.map((r) => r.user_id), [NEIGHBOR]);
});

test('it names only their own photos in a chat report still open, so those files stay', async () => {
  await reset();
  await db.exec(`insert into private.chat_reports (sender_name, kind, photo_path, reason, resolved_at) values
    ('Avery', 'photo', '${LEAVING}/open.jpg', 'bullying', null),
    ('Avery', 'photo', '${LEAVING}/settled.jpg', 'scam', now()),
    ('Avery', 'text', null, 'scam', null),
    ('Blake', 'photo', '${NEIGHBOR}/other.jpg', 'violence', null)`);
  const { rows } = await clear();
  assert.deepEqual(rows[0].keep, [`${LEAVING}/open.jpg`]);
});

test('running it twice is safe, so a retry can finish a delete that stopped partway', async () => {
  await reset();
  await clear();
  const once = await events();
  await clear();
  assert.deepEqual((await events()).map((e) => [e.id, e.cancelled]), once.map((e) => [e.id, e.cancelled]));
});

test('only the edge function can call it', async () => {
  await reset();
  await assert.rejects(as('authenticated', LEAVING, `select public.clear_account_rows('${LEAVING}')`), /permission denied/);
  await assert.rejects(as('authenticated', NEIGHBOR, `select public.clear_account_rows('${LEAVING}')`), /permission denied/);
  await assert.rejects(as('anon', null, `select public.clear_account_rows('${LEAVING}')`), /permission denied/);
  assert.equal((await events()).length, 7);
});

// An Owner's posts as their Place (BP app break-it 31): the business cancelled nothing, one person left the app. The
// Place's Events still to come stay live, on every list a neighbour reads; the rest goes as the person's own does.
const CAFE = 'own-cafe';
const PAGE = id('c1');
const [BINGO, QUIET_NIGHT, OLD_BINGO, PATIO, FAIR, OWN_PARTY] = ['f1', 'f2', 'f3', 'f4', 'f5', 'f6'].map(id);
const CAFE_PHOTO = 'https://example.test/place-photos/own-cafe.webp';

async function resetPlace() {
  await db.exec(`delete from private.chat_reports; delete from public.club_events; delete from auth.users;
    delete from public.place_photos; delete from public.places; delete from public.town_pages;
    delete from vault.decrypted_secrets; delete from fake.calls;
    insert into vault.decrypted_secrets values ('push_send_key', 'send-only-key');
    insert into auth.users (id) values ('${LEAVING}'), ('${NEIGHBOR}');
    insert into public.town_profiles (user_id, display_name) values ('${LEAVING}', 'Avery'), ('${NEIGHBOR}', 'Blake');
    insert into public.places (id, name, lat, lon, family, primary_type, entry_id)
      values ('${id('c2')}', 'Own Cafe', 45.56, -94.32, 'business', 'cafe', '${CAFE}');
    insert into public.place_photos (entry_id, url, source_url, position, kind, status)
      values ('${CAFE}', '${CAFE_PHOTO}', 'https://example.test/', 0, 'photo', 'live');
    insert into public.town_pages (id, town, slug, name, kind, source_name)
      values ('${PAGE}', 'st-joseph-mn', 'fair', 'Joetown Fair', 'Organizer', 'Joetown Fair');
    insert into public.place_claims (user_id, kind, target, state, proof) values ('${LEAVING}', 'place', '${CAFE}', 'linked', 'jesse');
    insert into public.club_events (id, title, status, kind, category, submitted_by, event_date, image_url, as_place, as_page) values
      ('${BINGO}', 'Music Bingo', 'approved', 'event', 'other', '${LEAVING}', current_date + 7, '${PHOTO}', '${CAFE}', null),
      ('${QUIET_NIGHT}', 'Quiet night', 'approved', 'event', 'other', '${LEAVING}', current_date + 8, '${PHOTO}', '${CAFE}', null),
      ('${OLD_BINGO}', 'Last week''s Bingo', 'approved', 'event', 'other', '${LEAVING}', current_date - 7, '${PHOTO}', '${CAFE}', null),
      ('${PATIO}', 'Dogs welcome on the patio', 'approved', 'post', 'other', '${LEAVING}', null, '${PHOTO}', '${CAFE}', null),
      ('${FAIR}', 'Fair kickoff', 'approved', 'event', 'other', '${LEAVING}', current_date + 9, null, null, '${PAGE}'),
      ('${OWN_PARTY}', 'Avery''s block party', 'approved', 'event', 'other', '${LEAVING}', current_date + 7, '${PHOTO}', null, null);
    insert into public.event_rsvps (event_id, user_id) values
      ('${BINGO}', '${LEAVING}'), ('${BINGO}', '${NEIGHBOR}'),
      ('${OLD_BINGO}', '${NEIGHBOR}'), ('${OWN_PARTY}', '${NEIGHBOR}'), ('${FAIR}', '${NEIGHBOR}');
    insert into public.event_likes (event_id, user_id) values ('${QUIET_NIGHT}', '${NEIGHBOR}'), ('${FAIR}', '${NEIGHBOR}');`);
}

/** What `fn` gives the neighbour, as the ids of its Event cards. */
const reads = async (sql) => (await as('authenticated', NEIGHBOR, sql)).rows.map((r) => r.id);
/** The neighbour's Going as whole cards, Music Bingo first. */
const cards = async () => (await as('authenticated', NEIGHBOR,
  'select card from public.get_my_going(current_date, current_date + 30)')).rows.map((r) => r.card);
const alerts = async () => (await db.query('select content from fake.calls')).rows.map((r) => JSON.parse(r.content).body);

test("an Owner leaves: the Place's Events to come stay live with no author, a Going or none; the rest goes as their own does", async () => {
  await resetPlace();
  await clear();
  await db.exec(`delete from auth.users where id = '${LEAVING}'`);
  const left = await events();
  assert.deepEqual(left.map((e) => e.id), [BINGO, QUIET_NIGHT, FAIR, OWN_PARTY].sort(),
    'the Place\'s past Event and its post go, as the person\'s own do');
  for (const e of left) {
    assert.equal(e.submitted_by, null);
    assert.equal(e.image_url, null, 'the photo file goes with the account');
    assert.equal(e.cancelled, e.id === OWN_PARTY, 'only the person\'s own Event is Canceled');
  }
});

test("the logo and photos an Owner gave their Place's page stay; one they took off, never saved, or used as their own goes", async () => {
  await resetPlace();
  const file = (who, name) => `https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/avatars/${who}/${name}`;
  const save = (changes) => as('authenticated', LEAVING, `select public.edit_place('${CAFE}', '${JSON.stringify(changes)}')`);
  await save({ logo: file(LEAVING, 'place-own-cafe-1.png'), photos: [file(LEAVING, 'place-own-cafe-2.jpg'), file(LEAVING, 'place-own-cafe-3.jpg')] });
  await save({ photos: [file(LEAVING, 'place-own-cafe-3.jpg'), CAFE_PHOTO] });
  await db.exec(`update public.town_profiles set avatar_url = '${file(LEAVING, 'me.jpg')}' where user_id = '${LEAVING}';
    insert into public.place_photos (entry_id, url, source_url, position, kind, status)
      values ('other-cafe', '${file(NEIGHBOR, 'place-other-cafe-1.jpg')}', '', 0, 'photo', 'live')`);
  const stay = [`${LEAVING}/place-own-cafe-1.png`, `${LEAVING}/place-own-cafe-3.jpg`];
  assert.deepEqual((await clear()).rows[0].keep.sort(), stay);
  // The app can ask again after a delete that stopped partway; and an Owner turned down later still leaves the page whole.
  await db.exec(`delete from public.place_claims where user_id = '${LEAVING}'`);
  assert.deepEqual((await clear()).rows[0].keep.sort(), stay);
  await db.exec(`delete from auth.users where id = '${LEAVING}'`);
  const { rows } = await db.query(`select url from public.place_photos where entry_id = '${CAFE}' and status = 'live' order by position`);
  assert.deepEqual(rows.map((r) => r.url), [file(LEAVING, 'place-own-cafe-3.jpg'), CAFE_PHOTO], 'the page shows them as before');
});

test("nobody Going to the Place's Event is told it was canceled", async () => {
  await resetPlace();
  await clear();
  await db.exec(`delete from auth.users where id = '${LEAVING}'`);
  assert.deepEqual(await alerts(), ["Avery's block party is canceled."]);
  const told = (await as('authenticated', NEIGHBOR, 'select card from public.get_my_changes()')).rows;
  assert.deepEqual(told.map((r) => r.card.id), [OWN_PARTY]);
});

test("a neighbour still finds the Place's Events: Town feed, Going, Liked, the Calendar", async () => {
  await resetPlace();
  await clear();
  await db.exec(`delete from auth.users where id = '${LEAVING}'`);
  const kept = [BINGO, QUIET_NIGHT, FAIR].sort();
  const feed = await reads(`select id from public.get_town_feed(now(), true) where kind = 'event'`);
  assert.deepEqual(feed.filter((x) => kept.includes(x)).sort(), kept, 'the Town feed');
  assert.deepEqual(await reads(`select card->>'id' as id from public.get_my_going(current_date, current_date + 30)`), [BINGO, FAIR], 'Going');
  assert.deepEqual(await reads(`select card->>'id' as id from public.get_my_likes(current_date) where card is not null`),
    [QUIET_NIGHT, FAIR], 'Liked');
  const calendar = await reads(`select card->>'id' as id from public.get_town_calendar(now())`);
  assert.deepEqual(calendar.filter((x) => kept.includes(x)).sort(), kept, 'the Calendar');
  const order = await reads('select id from public.get_calendar_order(now())');
  assert.deepEqual(order.filter((x) => kept.includes(x)).sort(), kept, 'the Calendar\'s order');
  const [bingo] = await cards();
  assert.equal(bingo.cancelled, false);
  assert.equal(bingo.going_count, 1, 'the Owner\'s own Going left with them');
});

test("the kept Event's card shows the Place: its name on the host line and the Place's picture where the photo was", async () => {
  await resetPlace();
  await clear();
  await db.exec(`delete from auth.users where id = '${LEAVING}'`);
  const [card] = await cards();
  assert.equal(card.host?.name, 'Own Cafe');
  assert.equal(card.place_picture?.url, CAFE_PHOTO);
});

test("the morning judge leaves the kept Event as it is: no author, and still not a found one", async () => {
  await resetPlace();
  await clear();
  await db.exec(`delete from auth.users where id = '${LEAVING}'`);
  const judge = async (verdict) => {
    await db.exec(`discard plans; set role watch; set request.jwt.claims = '{"role": "watch"}'`);
    try {
      return (await db.query('select public.feed_judge($1) as said',
        [JSON.stringify({ title: 'x', read_as: 'abc', why: 'the post', ...verdict })])).rows[0].said;
    } finally { await db.exec('reset role; reset request.jwt.claims'); }
  };
  // A fix is refused for a found Event only when it isn't one: the Place's, then the page's.
  assert.equal(await judge({ event_id: BINGO, outcome: 'fixed', fix: { title: 'Bingo' } }), 'left');
  assert.equal(await judge({ event_id: FAIR, outcome: 'fixed', fix: { title: 'Kickoff' } }), 'left');
  // Nobody is Going to the quiet night, so only its being the Place's own keeps it from being taken out.
  await db.exec('delete from public.event_likes');
  assert.equal(await judge({ event_id: QUIET_NIGHT, outcome: 'taken out', reason: 'other' }), 'left');
  const { rows } = await db.query(`select title, status from public.club_events where id = any($1) order by id`,
    [[BINGO, QUIET_NIGHT, FAIR]]);
  assert.deepEqual(rows, [{ title: 'Music Bingo', status: 'approved' }, { title: 'Quiet night', status: 'approved' },
    { title: 'Fair kickoff', status: 'approved' }]);
});
