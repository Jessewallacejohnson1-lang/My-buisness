// Fixed stories for the faces on the Groups tab's cards (supabase/migrations/*_group_card_faces.sql, BP app
// docs/plans/friends/issues/17-group-card-faces.md): get_groups' faces are up to 3 members, friends first, then the
// newest in, never you, nobody blocked, and none signed out or from outside a private Group.
// Run in PGlite: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const group = (n) => `00000000-0000-0000-0017-${String(n).padStart(12, '0')}`;
const [SAM, BEA, DEE, CAL, EVE, VIC, STAN] = [1, 2, 3, 4, 5, 6, 7].map(id);
const names = { [SAM]: 'Sam Rivera', [BEA]: 'Bea Klein', [DEE]: 'Dee Marsh', [CAL]: 'Cal Ortiz', [EVE]: 'Eve Long',
                [VIC]: 'Vic Hale', [STAN]: 'Stan Ger' };

for (const [who, name] of Object.entries(names)) {
  await db.query('insert into auth.users (id) values ($1)', [who]);
  await db.query('insert into public.town_profiles (user_id, display_name, birthday) values ($1, $2, $3)',
                 [who, name, '1980-01-01']);
}
for (const friend of [BEA, CAL]) {
  await db.query('insert into private.friendships (a, b, requested_by) values ($1, $2, $1)', [VIC, friend].sort());
}

const as = signedIn(db);
const faces = async (who, club, opts) =>
  (await as(who, 'select id, faces from public.get_groups()', [], opts)).find((g) => g.id === club).faces;
const who = (row) => row.map((f) => [names[f.user_id], f.friend]);

// Sam starts it; then Bea, Dee, Cal, Eve and Vic join, a day apart, oldest first.
async function make(club, priv = false) {
  await as(SAM, 'select public.start_group($1, $2, null, null, $3)', [club, 'Puzzle Night', priv]);
  await db.query(`update public.clubs set status = 'approved' where id = $1`, [club]);
  await db.query(`update public.club_members set created_at = now() - interval '20 days' where club_id = $1`, [club]);
  for (const [i, member] of [BEA, DEE, CAL, EVE, VIC].entries()) {
    await db.query(`insert into public.club_members (club_id, user_id, created_at)
                    values ($1, $2, now() - make_interval(days => $3))`, [club, member, 10 - i]);
  }
}
const reset = () => db.exec('delete from public.clubs where submitted_by is not null; delete from private.blocks');

test('up to 3 faces, friends first (newest first), then the newest in, never you', async () => {
  const club = group(1);
  await make(club);
  const row = await faces(VIC, club);
  assert.deepEqual(who(row), [['Cal Ortiz', true], ['Bea Klein', true], ['Eve Long', false]]);
  assert.deepEqual(Object.keys(row[0]).sort(), ['avatar_url', 'display_name', 'friend', 'user_id']);
  assert.deepEqual(who(await faces(STAN, club)), [['Vic Hale', false], ['Eve Long', false], ['Cal Ortiz', false]],
                   'with no friend in it, the newest three');
  await reset();
});

test('someone blocked either way is never a face', async () => {
  const club = group(2);
  await make(club);
  await db.query('insert into private.blocks (blocker_id, blocked_id) values ($1, $2)', [EVE, VIC]);
  assert.deepEqual(who(await faces(VIC, club)), [['Cal Ortiz', true], ['Bea Klein', true], ['Dee Marsh', false]]);
  await reset();
});

test('signed out, or an anonymous account: no faces, the count still there', async () => {
  const club = group(3);
  await make(club);
  assert.deepEqual(await faces(null, club), []);
  assert.deepEqual(await faces(STAN, club, { anonymous: true }), []);
  const [row] = (await as(null, 'select member_count from public.get_groups() where id = $1', [club]));
  assert.equal(row.member_count, 6);
  await reset();
});

test('a private Group: faces only for those inside it', async () => {
  const club = group(4);
  await make(club, true);
  assert.deepEqual(await faces(STAN, club), [], 'a stranger sees none');
  assert.deepEqual(who(await faces(VIC, club)), [['Cal Ortiz', true], ['Bea Klein', true], ['Eve Long', false]]);
  await reset();
});

// BP app data-audit-2027-01 SEC-03 (supabase/migrations/*_post_report_group_safety.sql).
test('an open Group names a member under 18 to a friend or another teen, never to an adult who is not their friend', async () => {
  const [TEEN, NOBDAY, PEER] = [21, 22, 23].map(id);
  Object.assign(names, { [TEEN]: 'Tia Young', [NOBDAY]: 'Nia Blank', [PEER]: 'Pia Young' });
  for (const [person, birthday] of [[TEEN, 15], [NOBDAY, null], [PEER, 16]]) {
    await db.query('insert into auth.users (id) values ($1)', [person]);
    await db.query(`insert into public.town_profiles (user_id, display_name, birthday)
                    values ($1, $2, current_date - make_interval(years => $3))`, [person, names[person], birthday]);
  }
  await db.query('insert into private.friendships (a, b, requested_by) values ($1, $2, $1)', [BEA, TEEN].sort());
  const club = group(5);
  await as(SAM, 'select public.start_group($1, $2, null, null, false)', [club, 'Chess Club']);
  await db.query(`update public.clubs set status = 'approved' where id = $1`, [club]);
  for (const [i, member] of [DEE, NOBDAY, TEEN].entries()) {
    await db.query('insert into public.club_members (club_id, user_id, created_at) values ($1, $2, now() + make_interval(secs => $3))', [club, member, i + 1]);
  }
  const seen = async (viewer) => who(await faces(viewer, club)).map(([name]) => name);
  assert.deepEqual(await seen(STAN), ['Dee Marsh', 'Sam Rivera'], 'an adult stranger: neither the teen nor the one with no birthday');
  assert.deepEqual(await seen(SAM), ['Dee Marsh'], 'nor the Admin, on the card');
  assert.deepEqual(await seen(BEA), ['Tia Young', 'Dee Marsh', 'Sam Rivera'], 'a friend sees them');
  assert.deepEqual(await seen(PEER), ['Tia Young', 'Nia Blank', 'Dee Marsh'], 'another teen sees all, as before');
  assert.deepEqual(await seen(NOBDAY), ['Dee Marsh', 'Sam Rivera'], 'a viewer with no birthday counts as an adult');
  assert.equal((await as(STAN, 'select member_count from public.get_groups() where id = $1', [club]))[0].member_count, 4, 'the count stays whole');

  // The Group page's faces, the same rule: members, who added the next get-together, the chat's last writers.
  await as(TEEN, 'select public.set_group_add($1, $2, $3, true)', [club, '2027-01-17', '18:00']);
  const [{ id: chat }] = (await db.query(`insert into private.chats (kind, club_id) values ('club', $1) returning id`, [club])).rows;
  await db.query(`insert into public.chat_messages (chat_id, sender_id, client_id, kind, body) values ($1, $2, gen_random_uuid(), 'text', 'hi')`, [chat, TEEN]);
  const page = async (viewer) => (await as(viewer, 'select public.get_group_faces($1, $2, $3) as f', [club, '2027-01-17', '18:00']))[0].f;
  const list = (row) => row.map((f) => f.display_name);
  const dee = await page(DEE);
  assert.deepEqual([list(dee.members), list(dee.next), dee.next_count, list(dee.chat)], [['Sam Rivera'], [], 1, []],
                   'an adult member: counted, not named');
  await db.query('insert into public.club_members (club_id, user_id) values ($1, $2)', [club, BEA]);
  const bea = await page(BEA);
  assert.deepEqual([list(bea.members)[0], list(bea.next), list(bea.chat)], ['Tia Young', ['Tia Young'], ['Tia Young']], 'a friend');
  await db.query('update public.clubs set private = true where id = $1', [club]);
  assert.deepEqual(list((await page(DEE)).next), ['Tia Young'], 'a private Group, where the Admin lets each one in, is as before');
  await reset();
});
