// The Town feed's Event cards come from a copy built every 5 minutes (BP app town-feed 85): a read takes it, card for
// card what a build gives that reader, a reader's own Events and any the copy lacks built at once. Run: `npm test` in
// this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const as = signedIn(db);
const YOU = '00000000-0000-0000-0000-00000000085a';
const PAL = '00000000-0000-0000-0000-00000000085b';

async function add(title, days, { by = null } = {}) {
  await db.exec('reset role');
  const { rows } = await db.query(
    `insert into public.club_events (kind, title, event_date, start_time, source_name, submitted_by, status, description,
                                     location)
     values ('event', $1, (now() at time zone 'America/Chicago')::date + $2::int, '7 PM',
             case when $3::uuid is null then $1 end, $3, 'approved',
             'A neighbourly evening, open to everyone in town.', 'Town hall')
     returning id`, [title, days, by]);
  return rows[0].id;
}
const refresh = () => db.exec('reset role; refresh materialized view concurrently private.feed_card_copy');
const ids = async () => (await db.query(`select array_agg(id) as a from public.club_events where kind = 'event'`)).rows[0].a;
const byId = (rows) => Object.fromEntries(rows.map((r) => [r.id, r.card]));
const copied = async (who) => byId(await as(who, 'select id, card from private.feed_cards($1)', [await ids()]));
const built = async (who) => byId(await as(who, 'select id, card from private.event_cards($1)', [await ids()]));
const feed = (who) => as(who, 'select id, card from public.get_town_feed(now(), true)');

await people(db, YOU, PAL);
await db.query(`insert into public.town_profiles (user_id, display_name, plans_to_friends) values ($1, 'Pal Lee', true)`,
               [PAL]);
await db.query(`insert into private.friendships (a, b, requested_by) values ($1, $2, $1)`, [YOU, PAL].sort());
const concert = await add('Winter concert', 3);
const trivia = await add('Trivia night', 4);
const choir = await add('Choir show', 5);
await add('Art walk', 6);
await db.query('insert into public.event_rsvps (event_id, user_id) values ($1, $2), ($3, $4)', [concert, YOU, choir, PAL]);
await db.query('insert into public.event_likes (event_id, user_id) values ($1, $2), ($1, $3)', [trivia, YOU, PAL]);
await refresh();

test('the copy is read, and gives card for card what a build gives each reader: Going, hearts, friends', async () => {
  assert.equal((await as(null, 'select private.feed_card_fresh() as f'))[0].f, true);
  for (const who of [null, YOU, PAL]) assert.deepEqual(await copied(who), await built(who), String(who));
  const mine = await copied(YOU);
  assert.equal(mine[concert].going, true);
  assert.equal(mine[concert].going_count, 1);
  assert.equal(mine[trivia].hearted, true);
  assert.equal(mine[trivia].heart_count, 2);
  assert.deepEqual(mine[choir].friends_going.map((f) => f.name), ['Pal']);
  assert.equal((await copied(null))[choir].friends_going.length, 0, 'signed out: no friends');
});

test('Going after the refresh shows at once; an Event the copy lacks and the reader\'s own are built', async () => {
  await db.query('insert into public.event_rsvps (event_id, user_id) values ($1, $2)', [trivia, YOU]);
  const fish = await add('Fish fry', 2);
  const yard = await add('My yard sale', 2, { by: YOU });
  await db.query(`update public.club_events set title = 'My big yard sale' where id = $1`, [yard]);
  const mine = await copied(YOU);
  assert.equal(mine[trivia].going, true);
  assert.equal(mine[trivia].going_count, 1);
  assert.equal(mine[fish].title, 'Fish fry', 'not in the copy yet: built');
  assert.equal(mine[yard].title, 'My big yard sale', 'own: built now');
  assert.deepEqual(mine, await built(YOU));
  // Everyone else sees the new Going count at the next refresh, as on the Event calendar.
  assert.equal((await copied(null))[trivia].going_count, 0);
  await refresh();
  for (const who of [null, YOU, PAL]) assert.deepEqual(await copied(who), await built(who), String(who));
});

test('the Town feed reads the same cards from the copy as from a build', async () => {
  await refresh();
  const fromCopy = await feed(YOU);
  await db.exec(`reset role; create table private.feed_card_keep as select * from private.feed_card_copy`);
  // Stale: an old copy is never read, so the feed builds every card.
  await db.exec(`reset role; alter materialized view private.feed_card_copy rename to feed_card_copy_live;
                 create materialized view private.feed_card_copy as
                   select id, submitted_by, card, built_at - interval '1 hour' as built_at from private.feed_card_keep`);
  try {
    assert.equal((await as(null, 'select private.feed_card_fresh() as f'))[0].f, false);
    assert.deepEqual(await feed(YOU), fromCopy);
    assert.ok(fromCopy.length >= 5);
  } finally {
    await db.exec(`reset role; drop materialized view private.feed_card_copy; drop table private.feed_card_keep;
                   alter materialized view private.feed_card_copy_live rename to feed_card_copy`);
  }
});

test('no one may read the copy itself, and the job refreshes it every 5 minutes', async () => {
  await assert.rejects(as(null, 'select * from private.feed_card_copy'));
  await assert.rejects(as(YOU, 'select * from private.feed_card_copy'));
  const [{ cmd }] = (await db.query(`select cmd from fake.schedules where name = 'feed-cards'`)).rows;
  assert.match(cmd, /refresh materialized view concurrently private\.feed_card_copy/);
});

test('every reader, signed out too, takes a found Event\'s card from the copy until the next refresh', async () => {
  await refresh();
  await db.query(`update public.club_events set title = 'Art walk downtown' where title = 'Art walk'`);
  const art = (await db.query(`select id from public.club_events where title = 'Art walk downtown'`)).rows[0].id;
  for (const who of [null, YOU]) assert.equal((await copied(who))[art].title, 'Art walk', String(who));
  await refresh();
  for (const who of [null, YOU]) assert.equal((await copied(who))[art].title, 'Art walk downtown', String(who));
});

// The copy is built with no one signed in, so it names the neighbour who posted an Event even to a reader they are
// blocked with (BP app break-it 32). That reader's card is built for them, as it was before the copy.
test("a blocked neighbour's Event names them to no reader they are blocked with", async () => {
  const sale = await add('Bake sale', 3, { by: PAL });
  await refresh();
  assert.equal((await copied(YOU))[sale].host.name, 'Pal Lee', 'from the copy, as a build names them');
  await as(PAL, 'select public.block_neighbor($1)', [YOU]);
  for (const who of [YOU, PAL, null]) assert.deepEqual(await copied(who), await built(who), String(who));
  assert.equal((await copied(YOU))[sale].host ?? null, null, 'blocked: no name, no photo');
  const inFeed = (await feed(YOU)).find((r) => r.id === sale);
  assert.ok(inFeed, 'the Event still shows');
  assert.equal(inFeed.card.host ?? null, null, 'in the Town feed too');
  assert.equal((await copied(null))[sale].host.name, 'Pal Lee', 'signed out: as before');
});

// A ban reads as everyone's block (private.blocked_between, 20261118032209_banned_words_hidden.sql): a signed-in
// reader's card is built at once, where the copy names the banned neighbour until its next refresh.
test("a banned neighbour's Event names them to no signed-in reader, before the copy's next refresh", async () => {
  await as(PAL, 'select public.unblock_neighbor($1)', [YOU]);
  const [{ id: sale }] = (await db.query(`select id from public.club_events where title = 'Bake sale'`)).rows;
  assert.equal((await copied(YOU))[sale].host.name, 'Pal Lee', 'unblocked: named again');
  await db.query(`update auth.users set banned_until = now() + interval '1 day' where id = $1`, [PAL]);
  try {
    // Their card alone: the other cards keep the banned neighbour's Going until the copy's next refresh.
    assert.deepEqual((await copied(YOU))[sale], (await built(YOU))[sale]);
    assert.equal((await copied(YOU))[sale].host ?? null, null);
  } finally {
    await db.query(`update auth.users set banned_until = null where id = $1`, [PAL]);
  }
});
