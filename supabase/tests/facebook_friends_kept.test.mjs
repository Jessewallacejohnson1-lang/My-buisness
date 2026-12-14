// Fixed stories for the Facebook friends kept (supabase/migrations/*_facebook_friends_kept.sql, BP app
// docs/plans/friends, ticket 14): the edge function's write makes the caller's pairs exactly Facebook's answer, both
// people see each other, blocked and unnamed people never show, nor anyone who took Facebook off, Disconnect
// forgets, a deleted account leaves no pair, and nobody but the service key writes. Run in PGlite like the others:
// `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const [ANA, BEN, CAL, DEE, NONAME] = [1, 2, 3, 4, 5].map(id);

async function reset() {
  await db.exec(`reset role; reset request.jwt.claims;
    delete from private.facebook_friends; delete from private.blocks; delete from private.friend_requests;
    delete from private.friendships; delete from public.town_profiles; delete from auth.users;`);
  for (const [who, name] of [[ANA, 'Ana Lee'], [BEN, 'Ben Ortiz'], [CAL, 'Cal Ruiz'], [DEE, 'Dee Moss'], [NONAME, '  ']]) {
    await db.query('insert into auth.users (id, email, email_confirmed_at) values ($1, $2, now())', [who, `${who}@example.com`]);
    await db.query('insert into public.town_profiles (user_id, display_name) values ($1, $2)', [who, name]);
    await db.query("insert into auth.identities (user_id, provider, provider_id) values ($1, 'facebook', $2)", [who, who]);
  }
}

const as = signedIn(db);
const save = (who, friends) => as('service', 'select public.save_facebook_friends($1, $2)', [who, friends]);
const names = async (who) =>
  (await as(who, 'select * from public.get_facebook_friends()')).map((r) => r.display_name);

test('both people see each other, A to Z, with the search row\'s columns', async () => {
  await reset();
  await save(ANA, [CAL, BEN]);
  assert.deepEqual(await names(ANA), ['Ben Ortiz', 'Cal Ruiz']);
  assert.deepEqual(await names(BEN), ['Ana Lee'], 'Facebook friendship goes both ways');
  const [row] = await as(BEN, 'select * from public.get_facebook_friends()');
  assert.equal(row.relation, 'none');
});

test('a connect makes the caller\'s pairs exactly Facebook\'s answer', async () => {
  await reset();
  await save(ANA, [BEN, CAL]);
  await save(DEE, [ANA]);
  await save(ANA, [CAL]);
  assert.deepEqual(await names(ANA), ['Cal Ruiz'], 'Ben left Facebook\'s answer, and Dee was not in it either');
  assert.deepEqual(await names(DEE), [], 'Dee\'s pair with Ana goes too: Ana\'s answer no longer has her');
  await save(ANA, []);
  assert.deepEqual(await names(ANA), [], 'no friends at all clears every pair');
  await save(ANA, [ANA, BEN, BEN]);
  assert.deepEqual(await names(ANA), ['Ben Ortiz'], 'never yourself, never twice');
});

test('blocked and unnamed people never show', async () => {
  await reset();
  await save(ANA, [BEN, CAL, NONAME]);
  await db.query('insert into private.blocks (blocker_id, blocked_id) values ($1, $2)', [CAL, ANA]);
  assert.deepEqual(await names(ANA), ['Ben Ortiz']);
  assert.deepEqual(await names(CAL), []);
});

test('Disconnect forgets the caller\'s pairs, both ways', async () => {
  await reset();
  await save(ANA, [BEN, CAL]);
  await as(ANA, 'select public.forget_facebook_friends()');
  assert.deepEqual(await names(ANA), []);
  assert.deepEqual(await names(BEN), []);
});

test('someone who took Facebook off never shows, even when their pairs stayed', async () => {
  await reset();
  await save(ANA, [BEN, CAL]);
  await db.query("delete from auth.identities where user_id = $1 and provider = 'facebook'", [BEN]);
  assert.deepEqual(await names(ANA), ['Cal Ruiz'], 'Ben unlinked Facebook and his forget never landed');
});

test('a deleted account leaves no pair', async () => {
  await reset();
  await save(ANA, [BEN]);
  await db.query('delete from public.town_profiles where user_id = $1', [BEN]);
  await db.query('delete from auth.users where id = $1', [BEN]);
  const [{ n }] = await db.query('select count(*)::int as n from private.facebook_friends').then((r) => r.rows);
  assert.equal(n, 0);
});

test('only the service key writes, and nobody reads the table itself', async () => {
  await reset();
  await assert.rejects(as(ANA, 'select public.save_facebook_friends($1, $2)', [ANA, [BEN]]));
  await assert.rejects(as(ANA, 'select * from private.facebook_friends'));
  await assert.rejects(as(null, 'select * from public.get_facebook_friends()'));
  await assert.rejects(as(ANA, 'select * from public.get_facebook_friends()', [], { anonymous: true }));
});
