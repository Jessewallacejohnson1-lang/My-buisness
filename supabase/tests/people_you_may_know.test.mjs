// Fixed stories for People you may know (supabase/migrations/*_people_you_may_know.sql): who is
// on your list and in what order (mutual friends, shared Group, follower, shared habit, New
// neighbour), everyone who never is, and a reason that names no Event, Going, day or place
// (BP app docs/plans/daily-tab, ticket 22; town-feed tickets 15 and 28). Since town-feed 91 a
// shared habit (3 or more Goings to one Interest's Events in about half a year, adults with all
// three switches on, both ways) is a source, sent as one true-or-false, `similar_events`. Run in PGlite
// like the others: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const [ANA, BEN, CAL, DEE, EVE, FAY, ANON] = [1, 2, 3, 4, 5, 7, 6].map(id);
const [RUNNERS, PENDING] = [id(900), id(901)];
const people = [[ANA, 'Ana Lee'], [BEN, 'Ben Ortiz'], [CAL, 'Cal Ruiz'], [DEE, 'Dee Moss'],
                [EVE, 'Eve Park'], [FAY, 'Fay Lund']];

async function reset() {
  await db.exec(`reset role; reset request.jwt.claims;
    delete from private.suggestion_hides; delete from private.blocks; delete from private.friend_requests;
    delete from private.friendships; delete from public.town_follows; delete from public.club_members;
    delete from public.clubs; delete from public.town_profiles; delete from auth.users;`);
  for (const [who, name] of people) {
    await db.query('insert into auth.users (id) values ($1)', [who]);
    await db.query('insert into public.town_profiles (user_id, display_name) values ($1, $2)', [who, name]);
  }
  await db.query('insert into auth.users (id, is_anonymous) values ($1, true)', [ANON]);
  await db.query(`insert into public.clubs (id, name, status) values ($1, 'Running Club', 'approved'), ($2, 'Secret Club', 'pending')`,
                 [RUNNERS, PENDING]);
}

const as = signedIn(db);
const one = async (who, fn, other) => (await as(who, `select public.${fn}($1) as r`, [other]))[0].r;
const makeFriends = async (a, b) => { await one(a, 'send_friend_request', b); await one(b, 'confirm_friend_request', a); };
const hide = (who, other) => as(who, 'select public.hide_suggestion($1)', [other]);
const join_ = (who, club) => db.query('insert into public.club_members (club_id, user_id) values ($1, $2)', [club, who]);
/** "Name: reason" for each suggestion, in order. */
const list = async (who) => (await as(who, 'select * from public.get_people_you_may_know()')).map((r) =>
  `${r.display_name}: ${r.mutual_friends ? `${r.mutual_friends} mutual` : r.shared_group ?? 'follows'}`);

test('an anonymous account gets no list and hides nobody', async () => {
  await reset();
  await assert.rejects(as(ANON, 'select * from public.get_people_you_may_know()', [], { anonymous: true }));
  await assert.rejects(as(ANON, 'select public.hide_suggestion($1)', [BEN], { anonymous: true }));
});

test('a neighbour with no friends, groups, followers or newcomers near sees nobody', async () => {
  await reset();
  assert.deepEqual(await list(ANA), []);
});

test('friends of friends, most friends shared first, then groups, then followers', async () => {
  await reset();
  await makeFriends(ANA, BEN);
  await makeFriends(ANA, CAL);
  await makeFriends(BEN, DEE);
  await makeFriends(CAL, DEE);   // Dee shares Ben and Cal with Ana
  await makeFriends(BEN, EVE);   // Eve shares Ben
  await join_(ANA, RUNNERS);
  await join_(FAY, RUNNERS);
  assert.deepEqual(await list(ANA), ['Dee Moss: 2 mutual', 'Eve Park: 1 mutual', 'Fay Lund: Running Club']);
});

test('someone who follows you is suggested, with no reason given', async () => {
  await reset();
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id) values ($1, 'profile', $2)`, [FAY, ANA]);
  assert.deepEqual(await list(ANA), ['Fay Lund: follows']);
  // Following a group isn't following you.
  await reset();
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id) values ($1, 'club', $2)`, [FAY, ANA]);
  assert.deepEqual(await list(ANA), []);
});

test('a group not yet approved suggests nobody and names nothing', async () => {
  await reset();
  await join_(ANA, PENDING);
  await join_(FAY, PENDING);
  assert.deepEqual(await list(ANA), []);
});

test('never your friends, anyone you asked or who asked you, or yourself', async () => {
  await reset();
  await makeFriends(ANA, BEN);
  await makeFriends(BEN, CAL);
  await makeFriends(BEN, DEE);
  await one(ANA, 'send_friend_request', CAL);
  await one(DEE, 'send_friend_request', ANA);
  await join_(ANA, RUNNERS);
  await join_(BEN, RUNNERS);
  assert.deepEqual(await list(ANA), []);
});

test('never someone whose request you deleted: to them it is still waiting (town-feed 28)', async () => {
  await reset();
  await makeFriends(ANA, BEN);
  await makeFriends(BEN, CAL);
  await makeFriends(BEN, DEE);
  await one(CAL, 'send_friend_request', ANA);
  await one(ANA, 'delete_friend_request', CAL);
  assert.deepEqual(await list(ANA), ['Dee Moss: 1 mutual']);
  // A request they took back is gone: they can be suggested again.
  await one(DEE, 'send_friend_request', ANA);
  await one(DEE, 'cancel_friend_request', ANA);
  assert.deepEqual(await list(ANA), ['Dee Moss: 1 mutual']);
});

test('never anyone blocked, either way, and a friend who blocked you counts for nothing', async () => {
  await reset();
  await makeFriends(ANA, BEN);
  await makeFriends(ANA, CAL);
  await makeFriends(BEN, DEE);
  await makeFriends(CAL, DEE);
  await makeFriends(BEN, EVE);
  await one(ANA, 'block_neighbor', EVE);
  assert.deepEqual(await list(ANA), ['Dee Moss: 2 mutual']);
  await one(DEE, 'block_neighbor', ANA);
  assert.deepEqual(await list(ANA), []);
  // Cal blocks Ana: Dee now shares only Ben with her.
  await one(ANA, 'unblock_neighbor', EVE);
  await one(DEE, 'unblock_neighbor', ANA);
  await makeFriends(CAL, EVE);
  await one(CAL, 'block_neighbor', ANA);
  assert.deepEqual(await list(ANA), ['Dee Moss: 1 mutual', 'Eve Park: 1 mutual']);
});

test('the X hides someone for good, for you only, and twice is fine', async () => {
  await reset();
  await makeFriends(ANA, BEN);
  await makeFriends(BEN, CAL);
  await makeFriends(DEE, BEN);
  await hide(ANA, CAL);
  await hide(ANA, CAL);
  assert.deepEqual(await list(ANA), ['Dee Moss: 1 mutual']);
  assert.deepEqual(await list(DEE), ['Ana Lee: 1 mutual', 'Cal Ruiz: 1 mutual']);
  await assert.rejects(hide(ANA, ANA));
  // Nobody can read who hid whom.
  await assert.rejects(as(ANA, 'select * from private.suggestion_hides'));
});

test('"Suggest me to people I may know" off keeps you off every list', async () => {
  await reset();
  await makeFriends(ANA, BEN);
  await makeFriends(BEN, CAL);
  await as(CAL, 'update public.town_profiles set suggest_me = false where user_id = $1', [CAL]);
  assert.deepEqual(await list(ANA), []);
  // It's yours: you still see others.
  assert.deepEqual(await list(CAL), ['Ana Lee: 1 mutual']);
});

// New neighbours (BP app first-look 03): onboarded in the last 30 days, adult to adult, newest first after the
// other sources, marked new_neighbor only when that is the whole reason.
const joined = (who, daysAgo, birthday = '1990-01-01') => db.query(
  `update public.town_profiles set onboarded_at = now() - make_interval(days => $2), birthday = $3::date
   where user_id = $1`, [who, daysAgo, birthday]);
const newList = async (who) => (await as(who, 'select * from public.get_people_you_may_know()')).map((r) =>
  `${r.display_name}: ${r.new_neighbor ? 'new' : r.mutual_friends ? `${r.mutual_friends} mutual` : 'other'}`);

test('a brand-new neighbour sees the newest neighbours, newest first, each marked new', async () => {
  await reset();
  for (const [who, days] of [[ANA, 0], [BEN, 3], [CAL, 10], [DEE, 29]]) await joined(who, days);
  assert.deepEqual(await newList(ANA), ['Ben Ortiz: new', 'Cal Ruiz: new', 'Dee Moss: new']);
});

test('new neighbours come after friends of friends, and a friend of a friend is never "new"', async () => {
  await reset();
  for (const who of [ANA, BEN, CAL, DEE]) await joined(who, 2);
  await joined(EVE, 1);
  await makeFriends(ANA, BEN);
  await makeFriends(BEN, CAL);
  assert.deepEqual(await newList(ANA), ['Cal Ruiz: 1 mutual', 'Eve Park: new', 'Dee Moss: new']);
});

test('never someone who joined over 30 days ago, never onboarded, or has Suggest me off', async () => {
  await reset();
  await joined(ANA, 1);
  await joined(BEN, 31);
  await joined(CAL, 5);
  await as(CAL, 'update public.town_profiles set suggest_me = false where user_id = $1', [CAL]);
  // Dee never finished onboarding (no onboarded_at).
  assert.deepEqual(await newList(ANA), []);
});

test('adult to adult only: never to or from someone under 18 or with no birthday', async () => {
  await reset();
  const teen = `${new Date().getFullYear() - 15}-06-01`;
  await joined(ANA, 1);
  await joined(BEN, 2, teen);
  await joined(CAL, 3, null);
  await joined(DEE, 4);
  assert.deepEqual(await newList(ANA), ['Dee Moss: new']);
  // The teen sees no new neighbours at all.
  assert.deepEqual(await newList(BEN), []);
});

test('the X and a request take a new neighbour off the list', async () => {
  await reset();
  for (const [who, days] of [[ANA, 0], [BEN, 1], [CAL, 2]]) await joined(who, days);
  await hide(ANA, BEN);
  await one(ANA, 'send_friend_request', CAL);
  assert.deepEqual(await newList(ANA), []);
});

// Similar interests (BP app town-feed 91): a habit is one Interest whose Events someone went to 3 or more times in
// about the last half year; two adults who share a habit are offered to each other, and the row only says
// similar_events. "Went to" is a Going made before the Event ended, at 18 or over, on an approved Event that is over,
// not called off, not a Group's. Every "nobody" story also holds the case that is offered, so none passes by itself.
const [GUS, HAL] = [8, 9].map(id);   // the order story needs eight people
const eventId = (n) => `00000000-0000-0000-0091-${String(n).padStart(12, '0')}`;
let events = 0;

/** reset(), with no Events left from the story before and everyone an adult. */
async function fresh() {
  await db.exec('reset role; reset request.jwt.claims; delete from public.club_events;');
  await reset();
  await db.query(`update public.town_profiles set birthday = '1990-01-01'`);
}

/** An Event that ended `daysAgo` days ago (to come when negative), with its Interests. Returns its id. */
async function overEvent(interests, { daysAgo = 10, tagged = true, category = null, endAt = true, ...cols } = {}) {
  const row = { id: eventId(++events), title: `Story Event ${events}`, status: 'approved', ...cols };
  const names = Object.keys(row);
  await db.query(
    `insert into public.club_events (${names.join(', ')}, event_date, end_at, interests, interests_tagged_at, category)
     values (${names.map((_, i) => `$${i + 6}`).join(', ')},
             ((now() - make_interval(days => $1::int)) at time zone 'America/Chicago')::date,
             case when $2::boolean then now() - make_interval(days => $1::int) end,
             $3::text[], case when $4::boolean then now() - interval '200 days' end, $5)`,
    [daysAgo, endAt, interests, tagged, category, ...Object.values(row)]);
  return row.id;
}

/** A Going made 3 hours before the Event ended `daysAgo` days ago; `hoursAfterEnd` makes it that late instead. */
const going = (who, event, daysAgo = 10, hoursAfterEnd = -3) => db.query(
  `insert into public.event_rsvps (event_id, user_id, created_at)
   values ($1, $2, now() - make_interval(days => $3::int) + make_interval(hours => $4::int))`,
  [event, who, daysAgo, hoursAfterEnd]);

/** `who` went to `times` Events of their own with these Interests. */
async function went(who, interests, times = 3, options = {}) {
  for (let i = 0; i < times; i++) await going(who, await overEvent(interests, options), options.daysAgo ?? 10);
}

const rowsFor = (who) => as(who, 'select * from public.get_people_you_may_know()');
/** "Name: similar" or "Name: no", in order. */
const similar = async (who) => (await rowsFor(who)).map((r) => `${r.display_name}: ${r.similar_events ? 'similar' : 'no'}`);

test('two adults who each went to three live music Events, never the same one, are offered to each other', async () => {
  await fresh();
  await went(ANA, ['live_music']);
  await went(BEN, ['live_music']);
  assert.deepEqual(await similar(ANA), ['Ben Ortiz: similar']);
  assert.deepEqual(await similar(BEN), ['Ana Lee: similar']);
});

test('two Events of a kind each is no habit; the third makes it one', async () => {
  await fresh();
  await went(ANA, ['live_music'], 2);
  await went(BEN, ['live_music'], 2);
  assert.deepEqual(await similar(ANA), []);
  await went(ANA, ['live_music'], 1);
  assert.deepEqual(await similar(ANA), []);   // Ben still has two
  await went(BEN, ['live_music'], 1);
  assert.deepEqual(await similar(ANA), ['Ben Ortiz: similar']);
});

test('a faith or health Event counts for nothing whatever else it is; who an Event is for makes no habit', async () => {
  await fresh();
  for (const interests of [['faith'], ['health'], ['faith', 'talks'], ['markets', 'health'],
                           ['campus'], ['college'], ['high_school'], ['middle_school'], ['families_kids']]) {
    await went(ANA, interests);
    await went(BEN, interests);
  }
  assert.deepEqual(await similar(ANA), []);
  await went(ANA, ['high_school', 'watch_sports']);   // a school game still counts as watch_sports
  await went(BEN, ['watch_sports', 'families_kids']);
  assert.deepEqual(await similar(ANA), ['Ben Ortiz: similar']);
});

test('an Event with games and bars counts for both, and an Event whose Interests were never set counts by its category', async () => {
  await fresh();
  await went(ANA, ['games', 'bars']);
  await went(BEN, ['games']);
  await went(CAL, ['bars']);
  await went(DEE, ['bars', 'games', 'bars']);   // shares two habits: no higher for it. An Interest written twice counts once.
  // Untagged, and with no end time: over at midnight after its day, counted by its category alone.
  const untagged = { tagged: false, endAt: false, daysAgo: 12 };
  await went(ANA, [], 3, { ...untagged, category: 'markets' });
  await went(EVE, [], 3, { ...untagged, category: 'markets' });
  await went(ANA, ['crafts'], 3, { ...untagged, category: null });
  await went(FAY, ['crafts'], 3, { ...untagged, category: null });   // tags nobody stamped, no category: nothing
  assert.deepEqual(await similar(ANA), ['Ben Ortiz: similar', 'Cal Ruiz: similar', 'Dee Moss: similar', 'Eve Park: similar']);
});

test('adult to adult: nobody to or from someone under 18 or with no birthday, whatever they went to', async () => {
  await fresh();
  await went(ANA, ['live_music']);
  await went(BEN, ['live_music']);
  const born = (who, day) => db.query('update public.town_profiles set birthday = $2::date where user_id = $1', [who, day]);
  for (const day of [null, `${new Date().getFullYear() - 15}-06-01`]) {
    await born(ANA, day);
    assert.deepEqual(await similar(ANA), []);   // the one asking
    assert.deepEqual(await similar(BEN), []);   // the other
    await born(ANA, '1990-01-01');
  }
  assert.deepEqual(await similar(BEN), ['Ana Lee: similar']);
  // Turned 18 five days ago: the three Goings made at 17 count for nothing, either way. Three made since do.
  await db.query(`update public.town_profiles set birthday = (now() - interval '18 years 5 days')::date where user_id = $1`, [ANA]);
  assert.deepEqual(await similar(BEN), []);
  assert.deepEqual(await similar(ANA), []);
  await went(ANA, ['live_music'], 3, { daysAgo: 2 });
  assert.deepEqual(await similar(BEN), ['Ana Lee: similar']);
  assert.deepEqual(await similar(ANA), ['Ben Ortiz: similar']);
});

test('a Test account reads nobody through a habit', async () => {
  await fresh();
  await went(ANA, ['live_music']);
  await went(BEN, ['live_music']);
  assert.deepEqual(await similar(ANA), ['Ben Ortiz: similar']);
  await db.query(`update auth.users set raw_user_meta_data = '{"test": true}' where id = $1`, [ANA]);
  assert.deepEqual(await similar(ANA), []);
  assert.deepEqual(await similar(BEN), []);
});

test('each switch off takes you out both ways: Suggest me, Show my plans to friends, Show me to neighbors going', async () => {
  await fresh();
  await went(ANA, ['live_music']);
  await went(BEN, ['live_music']);
  for (const column of ['suggest_me', 'plans_to_friends', 'plans_to_neighbors']) {
    await as(BEN, `update public.town_profiles set ${column} = false where user_id = $1`, [BEN]);
    assert.deepEqual(await similar(ANA), [], column);   // not offered
    assert.deepEqual(await similar(BEN), [], column);   // and offered nobody
    await as(BEN, `update public.town_profiles set ${column} = true where user_id = $1`, [BEN]);
    assert.deepEqual(await similar(ANA), ['Ben Ortiz: similar'], column);
  }
  // On the list for another reason, with their Going kept from neighbours: the row says nothing about a habit.
  await as(BEN, 'update public.town_profiles set plans_to_neighbors = false where user_id = $1', [BEN]);
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id) values ($1, 'profile', $2)`, [BEN, ANA]);
  assert.deepEqual(await similar(ANA), ['Ben Ortiz: no']);
});

test('a shared habit never offers anyone blocked either way, hidden with the X, a friend, or with a request waiting', async () => {
  await fresh();
  for (const who of [ANA, BEN, CAL, DEE, EVE, FAY]) await went(who, ['live_music']);
  await one(ANA, 'block_neighbor', BEN);
  await one(CAL, 'block_neighbor', ANA);
  await hide(ANA, DEE);
  await makeFriends(ANA, EVE);
  await one(ANA, 'send_friend_request', FAY);
  assert.deepEqual(await similar(ANA), []);
  assert.deepEqual(await similar(FAY), ['Ben Ortiz: similar', 'Cal Ruiz: similar', 'Dee Moss: similar', 'Eve Park: similar']);
  await one(ANA, 'cancel_friend_request', FAY);
  await one(FAY, 'send_friend_request', ANA);   // a request the other way
  assert.deepEqual(await similar(ANA), []);
  await one(ANA, 'unblock_neighbor', BEN);
  assert.deepEqual(await similar(ANA), ['Ben Ortiz: similar']);
});

test('what never counts: a late Going, an old Event, one to come, called off, taken out, a Group\'s, friends only, a post', async () => {
  await fresh();
  await went(BEN, ['live_music']);
  await went(ANA, ['live_music'], 2);
  const music = (options) => overEvent(['live_music'], options);
  await going(ANA, await music({ daysAgo: 5 }), 5, 1);                         // Going made an hour after it ended
  await going(ANA, await music({ daysAgo: 190 }), 190);                        // over more than 180 days and a week ago
  await db.query('insert into public.event_rsvps (event_id, user_id) values ($1, $2)', [await music({ daysAgo: -2 }), ANA]);   // still to come
  await going(ANA, await music({ cancelled_at: new Date(Date.now() - 12 * 864e5).toISOString() }));   // called off
  await going(ANA, await music({ status: 'rejected' }));                       // taken out
  await going(ANA, await music({ club_id: RUNNERS }));                         // a Group's
  await going(ANA, await music({ friends_only: true }));                       // for friends only
  await going(ANA, await music({ kind: 'post' }));                             // a post
  assert.deepEqual(await similar(ANA), []);
  assert.deepEqual(await similar(BEN), []);
  await going(ANA, await music({ daysAgo: 170 }), 170);                        // inside the 180 days: the third
  assert.deepEqual(await similar(ANA), ['Ben Ortiz: similar']);
});

test('the order: a friend of a friend, your Group, a follower, a shared habit (two no higher than one), a New neighbour', async () => {
  await fresh();
  for (const [who, name] of [[GUS, 'Gus Vang'], [HAL, 'Hal Berg']]) {
    await db.query('insert into auth.users (id) values ($1)', [who]);
    await db.query(`insert into public.town_profiles (user_id, display_name, birthday) values ($1, $2, '1990-01-01')`, [who, name]);
  }
  // Roles run against the alphabet, so the names' own order can't pass for the rule's.
  await makeFriends(ANA, BEN);
  await makeFriends(BEN, HAL);                         // Hal: a friend of a friend
  await join_(ANA, RUNNERS);
  await join_(GUS, RUNNERS);                           // Gus: in your Group
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id) values ($1, 'profile', $2)`, [FAY, ANA]);
  await went(ANA, ['live_music']);
  await went(ANA, ['games']);
  await went(EVE, ['live_music']);
  await went(EVE, ['games']);                          // Eve: two shared habits
  await went(DEE, ['games']);                          // Dee: one, and first by name
  await went(HAL, ['games']);                          // Hal has the habit too: the friend you share explains his card
  await joined(CAL, 2);                                // Cal: a New neighbour
  assert.deepEqual((await rowsFor(ANA)).map((r) => `${r.display_name}: ${r.mutual_friends} ${r.shared_group ?? '-'} ` +
                                                   `${r.similar_events ? 'similar' : '-'} ${r.new_neighbor ? 'new' : '-'}`),
    ['Hal Berg: 1 - - -', 'Gus Vang: 0 Running Club - -', 'Fay Lund: 0 - - -', 'Dee Moss: 0 - similar -',
     'Eve Park: 0 - similar -', 'Cal Ruiz: 0 - - new']);
});

test('a follower who shares a habit says so, and a New neighbour who shares one is no longer only new', async () => {
  await fresh();
  await went(ANA, ['live_music']);
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id)
                  values ($1, 'profile', $3), ($2, 'profile', $3)`, [BEN, EVE, ANA]);
  await went(BEN, ['live_music']);                     // a follower with the habit; Eve follows without it
  await joined(CAL, 2);
  await went(CAL, ['live_music']);                     // a New neighbour with the habit
  await joined(DEE, 3);                                // a New neighbour without it
  assert.deepEqual((await rowsFor(ANA)).map((r) => `${r.display_name}: ${r.similar_events ? 'similar' : '-'} ${r.new_neighbor ? 'new' : '-'}`),
    ['Ben Ortiz: similar -', 'Eve Park: - -', 'Cal Ruiz: similar -', 'Dee Moss: - new']);
});

test('the row has exactly ten columns, and none holds an Event\'s id, title or Interest', async () => {
  await fresh();
  await went(ANA, ['live_music']);
  await went(BEN, ['live_music']);
  const [row] = await rowsFor(ANA);
  assert.deepEqual(Object.keys(row), ['user_id', 'display_name', 'avatar_url', 'since', 'relation', 'mutual_friends',
                                      'friends_since', 'shared_group', 'new_neighbor', 'similar_events']);
  assert.equal(row.similar_events, true);
  assert.doesNotMatch(JSON.stringify(row), /live_music|Story Event|-0091-/);
});

test('a Going the app writes with an old made-at time is stamped now, so old Events can\'t be marked to read who turns up', async () => {
  await fresh();
  await went(BEN, ['live_music']);
  for (let i = 0; i < 3; i++) {
    // What anyone signed in can send: POST /rest/v1/event_rsvps {event_id, user_id, created_at}.
    await as(ANA, `insert into public.event_rsvps (event_id, user_id, created_at) values ($1, $2, now() - interval '30 days')`,
             [await overEvent(['live_music']), ANA]);
  }
  assert.deepEqual(await similar(ANA), []);
  const [{ old }] = (await db.query(`select count(*)::int as old from public.event_rsvps
                                     where user_id = $1 and created_at < now() - interval '1 minute'`, [ANA])).rows;
  assert.equal(old, 0);   // each was stamped when it was made
  // And a Going can't be re-dated after.
  await as(ANA, `update public.event_rsvps set created_at = now() - interval '30 days' where user_id = $1`, [ANA]);
  assert.deepEqual(await similar(ANA), []);
});

test('a category that is no Interest makes no habit', async () => {
  await fresh();
  const plain = { tagged: false, category: 'other' };
  await went(ANA, [], 3, plain);
  await went(BEN, [], 3, plain);
  assert.deepEqual(await similar(ANA), []);
  await went(ANA, [], 3, { ...plain, category: 'games' });
  await went(BEN, [], 3, { ...plain, category: 'games' });
  assert.deepEqual(await similar(ANA), ['Ben Ortiz: similar']);
});
