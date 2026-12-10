// Fixed stories for People you may know (supabase/migrations/*_people_you_may_know.sql): who is
// on your list and in what order, everyone who never is, and a reason that only says what both
// could already see (BP app docs/plans/daily-tab, ticket 22; town-feed tickets 15 and 28). Run in PGlite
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
