// A signed-in reader's Event calendar in parts (BP app launch-ready 32): the file's cards (the signed-out read) with
// get_town_calendar_mine's ids, whole cards and own bits laid over them give card for card, in order, what
// get_town_calendar gives that reader. The app puts them together the way `merge` does here
// (CommunityAPI.mergedCalendar). Run: `npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const as = signedIn(db);
const YOU = '00000000-0000-0000-0000-0000000032a1';
const PAL = '00000000-0000-0000-0000-0000000032a2';
const TEEN = '00000000-0000-0000-0000-0000000032a3';
const NEW = '00000000-0000-0000-0000-0000000032a4';

async function add(title, days, { by = null, interests = null, ages = null } = {}) {
  await db.exec('reset role');
  const { rows } = await db.query(
    `insert into public.club_events (kind, title, event_date, start_time, source_name, submitted_by, status, description,
                                     location, interests, interests_tagged_at, ages)
     values ('event', $1, (now() at time zone 'America/Chicago')::date + $2::int, '7 PM',
             case when $3::uuid is null then $1 end, $3, 'approved',
             'A neighbourly evening, open to everyone in town.', 'Town hall',
             coalesce($4::text[], '{}'), case when $4::text[] is not null then now() end, $5)
     returning id`, [title, days, by, interests, ages]);
  return rows[0].id;
}
const refresh = () => db.exec('reset role; refresh materialized view concurrently private.town_calendar_copy');
const file = () => as(null, 'select card from public.get_town_calendar()');
const mine = async (who) => (await as(who, 'select public.get_town_calendar_mine() as m'))[0].m;
const full = async (who) => (await as(who, 'select card from public.get_town_calendar()')).map((r) => r.card);

// The app's merge: each id's whole card, else the file's card with the reader's own bits over it; null when the file
// lacks it (the app then reads get_town_calendar).
function merge(rows, parts) {
  const filed = new Map(rows.map((r) => [r.card.id, r.card]));
  const cards = parts.ids.map((id) => parts.cards[id] ?? (filed.has(id) ? { ...filed.get(id), ...(parts.on[id] ?? {}) } : null));
  return cards.includes(null) ? null : cards;
}

await people(db, YOU, PAL, TEEN, NEW);
await db.query(`insert into public.town_profiles (user_id, interests) values ($1, '{college}')`, [YOU]);
await db.query(`insert into public.town_profiles (user_id, display_name, plans_to_friends) values ($1, 'Pal Lee', true)`, [PAL]);
await db.query(`insert into public.town_profiles (user_id, birthday) values ($1, $2)`,
               [TEEN, `${new Date().getFullYear() - 15}-06-01`]);
await db.query(`insert into private.friendships (a, b, requested_by) values ($1, $2, $1)`, [YOU, PAL].sort());
const concert = await add('Winter concert', 6);
const trivia = await add('Trivia night', 7);
const choir = await add('Choir show', 8);
await add('Muted market', 9);
const quiz = await add('Quiz bowl', 10);
await add('Campus lecture', 11, { interests: ['college'] });
await add('Wine tasting', 12, { ages: '21+' });
await add('Bingo night', 3);
await add('My yard sale', 2, { by: YOU });
await db.query('insert into public.event_rsvps (event_id, user_id) values ($1, $2), ($3, $4)', [concert, YOU, choir, PAL]);
await db.query('insert into public.event_likes (event_id, user_id) values ($1, $2), ($1, $3)', [trivia, YOU, PAL]);
await db.query(`insert into public.feed_mutes (user_id, host, name) values ($1, 'Muted market', 'Muted market')`, [YOU]);
await db.query(`insert into public.feed_actions (user_id, item_id, action) values ($1, $2, 'not_interested')`, [YOU, quiz]);
await refresh();

test('for every kind of reader, the file and their parts give card for card, in order, their calendar', async () => {
  const rows = await file();
  for (const who of [YOU, PAL, TEEN, NEW]) {
    const parts = await mine(who);
    assert.deepEqual(merge(rows, parts), await full(who), who);
  }
});

test("the parts carry only what the file can't: the reader's own Events, those not everyone sees, and own bits", async () => {
  const parts = await mine(YOU);
  const title = (id) => parts.cards[id].title;
  assert.deepEqual(Object.keys(parts.cards).map(title).sort(), ['Campus lecture', 'My yard sale'],
                   'picked College; their own yard sale, built now');
  assert.deepEqual(Object.keys(parts.on).length, 3, 'Going, hearted, a friend Going');
  assert.deepEqual(parts.on[concert], { going: true, hearted: false, going_count: 1, heart_count: 0 });
  assert.ok(!parts.ids.includes(quiz), 'Not interested');
  const teen = await mine(TEEN);
  const rows = await file();
  const wine = rows.find((r) => r.card.title === 'Wine tasting').card.id;
  assert.ok(!teen.ids.includes(wine), 'under 18: the file has it, their ids leave it out');
  const fresh = await mine(NEW);
  assert.deepEqual([Object.keys(fresh.cards).length, Object.keys(fresh.on).length], [0, 0], 'a new account: ids alone');
  assert.equal(fresh.ids.length, rows.length);
});

test('a file a build behind lacks a new card: the merge says so, and the app reads the whole calendar', async () => {
  const before = await file();
  await add('Fish fry', 4);
  await refresh();
  assert.equal(merge(before, await mine(NEW)), null);
  assert.deepEqual(merge(await file(), await mine(NEW)), await full(NEW));
});

test('signed out may not ask; a copy too old to read answers null', async () => {
  await assert.rejects(as(null, 'select public.get_town_calendar_mine() as m'), /permission denied/);
  assert.equal((await as(YOU, `select public.get_town_calendar_mine(now() + interval '1 hour') as m`))[0].m, null);
});

test("asked with p_order, the parts carry the reader's order too, row for row get_calendar_order's", async () => {
  const byId = (rows) => [...rows].sort((a, b) => a.id.localeCompare(b.id));
  for (const who of [YOU, PAL, TEEN, NEW]) {
    const [{ m }] = await as(who, 'select public.get_town_calendar_mine(now(), true) as m');
    const order = await as(who, 'select id, points, fits from public.get_calendar_order()');
    assert.deepEqual(byId(m.order), byId(order), who);
    assert.deepEqual(merge(await file(), m), await full(who), `${who}: the cards the same with the order beside them`);
  }
  assert.ok(!('order' in await mine(YOU)), 'not asked: no order, as before');
});

// The file's card names the neighbour who posted (it is the signed-out read). A reader they are blocked with gets the
// whole card in their parts, built for them, so the file's is never shown (BP app break-it 32).
test("a blocked neighbour's Event: the reader's parts carry its whole card, with no name", async () => {
  const sale = await add('Bake sale', 5, { by: PAL });
  await refresh();
  assert.equal((await full(YOU)).find((c) => c.id === sale).host.name, 'Pal Lee');
  await as(PAL, 'select public.block_neighbor($1)', [YOU]);
  const parts = await mine(YOU);
  assert.ok(sale in parts.cards, 'the whole card');
  assert.equal(parts.cards[sale].host ?? null, null, 'no name, no photo');
  for (const who of [YOU, PAL, NEW]) assert.deepEqual(merge(await file(), await mine(who)), await full(who), who);
  assert.deepEqual(await as(YOU, 'select card from public.get_town_calendar()'),
                   await as(YOU, 'select card from private.town_calendar_build(now())'), 'as a build gives them');
  assert.equal((await full(NEW)).find((c) => c.id === sale).host.name, 'Pal Lee', 'everyone else: as before');
});

// A ban reads as everyone's block: the banned neighbour's card comes whole in a signed-in reader's parts.
test("a banned neighbour's Event: every signed-in reader's parts carry its whole card, with no name", async () => {
  const [{ id: sale }] = (await db.query(`select id from public.club_events where title = 'Bake sale'`)).rows;
  await db.query(`update auth.users set banned_until = now() + interval '1 day' where id = $1`, [PAL]);
  try {
    const parts = await mine(NEW);
    assert.equal(parts.cards[sale].host ?? null, null);
    assert.deepEqual(merge(await file(), parts), await full(NEW));
  } finally {
    await db.query(`update auth.users set banned_until = null where id = $1`, [PAL]);
  }
});
