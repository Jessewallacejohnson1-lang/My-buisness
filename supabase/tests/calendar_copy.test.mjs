// The Event calendar is a copy built every 5 minutes (BP app town-feed 83 signed out, launch-ready 15 signed in): a
// read takes it, card for card what a build gives that reader, a signed-in reader's own Events built at once. Run:
// `npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const as = signedIn(db);
const YOU = '00000000-0000-0000-0000-00000000083a';
const PAL = '00000000-0000-0000-0000-00000000083b';
const TEEN = '00000000-0000-0000-0000-00000000083c';

// A public Event `days` from the Town's today, its host its own title unless a neighbour posted it.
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
const titles = (rows) => rows.map((r) => r.card.title);

await people(db, YOU);
await add('Bingo night', 3);
await add('Art walk', 5);
await refresh();

test('a signed-out read is the copy, card for card what a signed-out build gives', async () => {
  const read = await as(null, 'select card from public.get_town_calendar()');
  const built = await as(null, 'select card from private.town_calendar_build(now())');
  assert.deepEqual(titles(read), ['Bingo night', 'Art walk']);
  assert.deepEqual(read, built);
});

test("a new Event reaches every reader at the next refresh; a signed-in reader's own shows at once", async () => {
  await add('Fish fry', 4);
  const mine = await add('My yard sale', 2, { by: YOU });
  for (const who of [null, YOU]) {
    assert.deepEqual(titles(await as(who, 'select card from public.get_town_calendar()')),
                     who ? ['My yard sale', 'Bingo night', 'Art walk'] : ['Bingo night', 'Art walk'], String(who));
  }
  await db.query('update public.club_events set cancelled_at = now() where id = $1', [mine]);
  assert.deepEqual(titles(await as(YOU, 'select card from public.get_town_calendar()')), ['Bingo night', 'Art walk'],
                   'called off: gone at once');
  await refresh();
  for (const who of [null, YOU]) {
    assert.deepEqual(titles(await as(who, 'select card from public.get_town_calendar()')),
                     ['Bingo night', 'Fish fry', 'Art walk'], String(who));
  }
});

test("signed in, the copy gives card for card what a build gives that reader: Going, hearts, friends, hides", async () => {
  await people(db, PAL, TEEN);
  await db.query(`insert into public.town_profiles (user_id, interests) values ($1, '{college}')`, [YOU]);
  await db.query(`insert into public.town_profiles (user_id, display_name, plans_to_friends) values ($1, 'Pal Lee', true)`,
                 [PAL]);
  const teen = `${new Date().getFullYear() - 15}-06-01`;
  await db.query(`insert into public.town_profiles (user_id, birthday) values ($1, $2)`, [TEEN, teen]);
  await db.query(`insert into private.friendships (a, b, requested_by) values ($1, $2, $1)`, [YOU, PAL].sort());
  const concert = await add('Winter concert', 6);
  const trivia = await add('Trivia night', 7);
  const choir = await add('Choir show', 8);
  await add('Muted market', 9);
  const quiz = await add('Quiz bowl', 10);
  await add('Campus lecture', 11, { interests: ['college'] });
  await add('Wine tasting', 12, { ages: '21+' });
  await db.query('insert into public.event_rsvps (event_id, user_id) values ($1, $2), ($3, $4)',
                 [concert, YOU, choir, PAL]);
  await db.query('insert into public.event_likes (event_id, user_id) values ($1, $2), ($1, $3)', [trivia, YOU, PAL]);
  await db.query(`insert into public.feed_mutes (user_id, host, name) values ($1, 'Muted market', 'Muted market')`, [YOU]);
  await db.query(`insert into public.feed_actions (user_id, item_id, action) values ($1, $2, 'not_interested')`, [YOU, quiz]);
  await refresh();

  const read = (who) => as(who, 'select card from public.get_town_calendar()');
  const built = (who) => as(who, 'select card from private.town_calendar_build(now())');
  assert.deepEqual((await as(YOU, 'select private.town_calendar_fresh(now()) as f'))[0].f, true, 'the copy is read');
  for (const who of [YOU, PAL, TEEN, null]) assert.deepEqual(await read(who), await built(who), String(who));

  const byTitle = Object.fromEntries((await read(YOU)).map((r) => [r.card.title, r.card]));
  assert.equal(byTitle['Winter concert'].going, true);
  assert.equal(byTitle['Winter concert'].going_count, 1, 'a story neighbour counts as one');
  assert.equal(byTitle['Trivia night'].hearted, true);
  assert.equal(byTitle['Trivia night'].heart_count, 2);
  assert.deepEqual(byTitle['Choir show'].friends_going.map((f) => f.name), ['Pal']);
  assert.equal(byTitle['Muted market'], undefined, 'muted');
  assert.equal(byTitle['Quiz bowl'], undefined, 'Not interested');
  assert.ok(byTitle['Campus lecture'], 'picked College');
  assert.ok(!titles(await read(null)).includes('Campus lecture'), 'signed out: no College pick');
  assert.ok(!titles(await read(TEEN)).includes('Wine tasting'), 'under 18');

  // Going after the refresh: the reader's own bits are read now.
  await db.query('insert into public.event_rsvps (event_id, user_id) values ($1, $2)', [trivia, YOU]);
  const trivia2 = (await read(YOU)).find((r) => r.card.title === 'Trivia night').card;
  assert.equal(trivia2.going, true);
  assert.equal(trivia2.going_count, 1);
});

test('a read for another time than now builds, and no one may read the copy itself', async () => {
  await add('Pancake breakfast', 6);
  const later = await as(null, `select card from public.get_town_calendar(now() + interval '1 hour')`);
  assert.ok(titles(later).includes('Pancake breakfast'));
  await assert.rejects(as(null, 'select * from private.town_calendar_copy'));
  await assert.rejects(as(YOU, 'select * from private.town_calendar_copy'));
});

test('the job refreshes the copy every 5 minutes', async () => {
  const [{ cmd }] = (await db.query(`select cmd from fake.schedules where name = 'town-calendar'`)).rows;
  assert.match(cmd, /refresh materialized view concurrently private\.town_calendar_copy/);
});

// School games leave the Event calendar (Jesse, 2026-12-08): a high school or middle school game shows only when it is
// a Big game (Importance 4 or 5) or the reader follows its team or activity. College games stay.
test("a school game is on the calendar only when it is Big or its team is followed; a college game stays", async () => {
  await db.exec(`reset role; insert into public.teams (id, name, short_name, local) values
    ('sartell', 'Sartell', 'Sartell', true), ('apollo', 'Apollo', 'Apollo', true),
    ('saint-johns', 'Saint John''s', 'Saint John''s', true), ('bethel', 'Bethel', 'Bethel', false)
    on conflict do nothing`);
  const game = async (title, teams, level, importance) => {
    const id = await add(title, 7, { interests: ['watch_sports', level] });
    await db.query('update public.club_events set sport = $2, team_ids = $3, importance = $4 where id = $1',
                   [id, 'Basketball', teams, importance]);
  };
  await game('Sartell Basketball vs Apollo', ['sartell', 'apollo'], 'high_school', 3);
  await game('Apollo Basketball vs Sartell: Rivalry Night', ['apollo', 'sartell'], 'high_school', 4);
  await game('Sartell 7th Grade Basketball vs Apollo', ['sartell', 'apollo'], 'middle_school', 2);
  await game("Saint John's Basketball vs Bethel", ['saint-johns', 'bethel'], 'college', 3);
  const FAN = '00000000-0000-0000-0000-00000000083d';
  await people(db, FAN);
  await db.query(`insert into public.town_profiles (user_id, interests) values ($1, '{college}')
                  on conflict (user_id) do update set interests = excluded.interests`, [FAN]);
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id)
                  select $1, 'team', uuid from public.teams where id = 'sartell'`, [FAN]);
  await refresh();
  const games = async (who) => titles(await as(who, 'select card from public.get_town_calendar()'))
    .filter((t) => / vs /.test(t)).sort();
  assert.deepEqual(await games(null), ['Apollo Basketball vs Sartell: Rivalry Night'], 'signed out: the Big game only');
  assert.deepEqual(await games(FAN), ['Apollo Basketball vs Sartell: Rivalry Night', "Saint John's Basketball vs Bethel",
                                      'Sartell 7th Grade Basketball vs Apollo', 'Sartell Basketball vs Apollo'],
                   "Sartell's follower: its games too, and the college game");
  for (const who of [null, FAN]) {
    assert.deepEqual(await as(who, 'select card from public.get_town_calendar()'),
                     await as(who, 'select card from private.town_calendar_build(now())'), String(who));
  }
});
