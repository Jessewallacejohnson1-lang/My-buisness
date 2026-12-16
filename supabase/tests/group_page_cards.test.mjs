// Fixed stories for the Group page's cards (supabase/migrations/*_group_look.sql and *_group_faces.sql, BP app
// docs/plans/start-a-group, ticket 10): only the Admin sets the card colour and Pinned; Pinned only for those inside;
// the faces on the Members, Group chat and Next cards, for members only.
// Run in PGlite: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const group = (n) => `00000000-0000-0000-0010-${String(n).padStart(12, '0')}`;
const [SAM, ANA, STAN, BO] = [1, 2, 3, 4].map(id);

for (const [who, name] of [[SAM, 'Sam Rivera'], [ANA, 'Ana Lee'], [STAN, 'Stan Ger'], [BO, 'Bo Dale']]) {
  await db.query('insert into auth.users (id) values ($1)', [who]);
  await db.query('insert into public.town_profiles (user_id, display_name, birthday) values ($1, $2, $3)',
                 [who, name, '1980-01-01']);
}

const as = signedIn(db);
async function live(club, members = [], { private: priv = false } = {}) {
  await as(SAM, 'select public.start_group($1, $2)', [club, 'Joetown Run Club']);
  await db.query(`update public.clubs set status = 'approved', private = $2, created_at = now() - interval '2 days' where id = $1`, [club, priv]);
  for (const [i, m] of members.entries()) {
    await db.query(`insert into public.club_members (club_id, user_id, created_at) values ($1, $2, now() + $3::interval)`,
                   [club, m, `${i + 1} second`]);
  }
}
const setLook = (who, club, colour, pinned) =>
  as(who, 'select public.set_group_look($1, $2, $3)', [club, colour, pinned]);
const look = (who, club) => as(who, 'select public.get_group_look($1) as l', [club]).then((r) => r[0].l);
const faces = (who, club, day = null, time = null) =>
  as(who, 'select public.get_group_faces($1, $2, $3) as f', [club, day, time]).then((r) => r[0].f);

test('only the Admin sets the card colour and Pinned', async () => {
  const club = group(1);
  await live(club, [ANA]);
  await assert.rejects(setLook(ANA, club, 'green', 'Hi'), /only the Admin/);
  await assert.rejects(setLook(STAN, club, 'green', null), /only the Admin/);
  await assert.rejects(setLook(SAM, club, 'orange', null), /card colour/);
  await assert.rejects(setLook(SAM, club, null, 'x'.repeat(281)), /280/);
  await setLook(SAM, club, 'green', '  Headlamps on from November.  ');
  assert.deepEqual(await look(SAM, club), { colour: 'green', pinned: 'Headlamps on from November.' });
  await setLook(SAM, club, 'blue', '   ');
  assert.deepEqual(await look(SAM, club), { colour: 'blue', pinned: null }, 'a blank Pinned clears it');
  await setLook(SAM, club, null, null);
  assert.equal((await db.query('select count(*)::int as n from private.group_looks where club_id = $1', [club])).rows[0].n, 0);
});

test('Pinned shows to members and the Admin only; the colour to whoever sees the Group', async () => {
  const club = group(2);
  await live(club, [ANA]);
  await setLook(SAM, club, 'lilac', 'We meet at the Millstream lot.');
  assert.equal((await look(ANA, club)).pinned, 'We meet at the Millstream lot.');
  assert.deepEqual(await look(STAN, club), { colour: 'lilac', pinned: null }, 'not a member: the colour alone');
  assert.deepEqual(await look(null, club), { colour: 'lilac', pinned: null });
  const shut = group(3);
  await live(shut, [ANA], { private: true });
  await setLook(SAM, shut, 'sand', 'Secret');
  assert.equal(await look(STAN, shut), null, 'a private Group you are not in: nothing');
  assert.equal((await look(ANA, shut)).pinned, 'Secret');
  await assert.rejects(as(ANA, 'select * from private.group_looks'), /permission denied/, 'read through functions only');
});

test('faces: members friends first, the chat\'s last writers, who added the next get-together', async () => {
  const club = group(4);
  await live(club, [ANA, STAN, BO]);
  // Ana and Bo are friends.
  await db.query('insert into private.friendships (a, b, requested_by) values ($1, $2, $1)',
                 [ANA < BO ? ANA : BO, ANA < BO ? BO : ANA]);
  const f = await faces(ANA, club, '2026-12-17', '18:00');
  assert.deepEqual(f.members.map((m) => m.display_name), ['Bo Dale', 'Sam Rivera', 'Stan Ger'],
                   'never yourself; a friend first, then longest in');
  assert.deepEqual([f.next, f.next_count, f.chat], [[], 0, []], 'nobody added it, nobody wrote');
  assert.deepEqual(f.friends_in, [BO], 'only a friend in the Group, for Invite friends to leave out');

  await as(STAN, 'select public.set_group_add($1, $2, $3, true)', [club, '2026-12-17', '18:00']);
  await as(BO, 'select public.set_group_add($1, $2, $3, true)', [club, '2026-12-17', '18:00']);
  await as(SAM, 'select public.set_group_add($1, $2, $3, true)', [club, '2026-12-19', '18:00']);
  const next = await faces(ANA, club, '2026-12-17', '18:00');
  assert.deepEqual(next.next.map((m) => m.display_name), ['Bo Dale', 'Stan Ger'], 'a friend first');
  assert.equal(next.next_count, 2, 'another day\'s add is not counted');
  await as(BO, 'select public.set_group_add($1, $2, $3, false)', [club, '2026-12-17', '18:00']);
  assert.equal((await faces(ANA, club, '2026-12-17', '18:00')).next_count, 1, 'taken back');

  // The chat: Sam, then Stan, then Sam again; a hidden message never counts.
  const [{ id: chat }] = (await db.query(`insert into private.chats (kind, club_id) values ('club', $1) returning id`, [club])).rows;
  for (const [i, [who, hidden]] of [[SAM, false], [STAN, false], [BO, true], [SAM, false]].entries()) {
    await db.query(`insert into public.chat_messages (chat_id, sender_id, client_id, kind, body, hidden_at, created_at)
                    values ($1, $2, gen_random_uuid(), 'text', 'hi', $3, now() + $4::interval)`,
                   [chat, who, hidden ? new Date() : null, `${i} second`]);
  }
  assert.deepEqual((await faces(ANA, club)).chat.map((m) => m.display_name), ['Sam Rivera', 'Stan Ger'],
                   'newest writer first, once each');
  assert.deepEqual((await faces(SAM, club)).chat.map((m) => m.display_name), ['Stan Ger'], 'never yourself');
  const outsider = id(5);
  await db.query('insert into auth.users (id) values ($1)', [outsider]);
  await db.query('insert into public.town_profiles (user_id, display_name, birthday) values ($1, $2, $3)',
                 [outsider, 'Out Sider', '1980-01-01']);
  assert.equal(await faces(outsider, club), null, 'not in the Group: no faces');
  await assert.rejects(as(outsider, 'select public.set_group_add($1, $2, $3, true)', [club, '2026-12-17', '18:00']),
                       /only a member/);

  // Leaving takes the adds.
  await db.query('delete from public.club_members where club_id = $1 and user_id = $2', [club, STAN]);
  assert.equal((await faces(ANA, club, '2026-12-17', '18:00')).next_count, 0);
});

test("faces: who was invited, for the Admin alone, and who the Admin is, for everyone inside (start-a-group 11)", async () => {
  const club = group(5);
  await live(club, [ANA]);
  // Bo first, then Stan, then Ana, who joined.
  for (const [i, who] of [BO, STAN, ANA].entries()) {
    await db.query(`insert into private.club_invites (club_id, user_id, invited_by, created_at)
                    values ($1, $2, $3, now() + $4::interval)`, [club, who, SAM, `${i} second`]);
  }
  const f = await faces(SAM, club);
  assert.deepEqual(f.invited.map((m) => m.display_name), ['Bo Dale', 'Stan Ger'], 'oldest invite first; never one who joined');
  assert.deepEqual(Object.keys(f.invited[0]).sort(), ['avatar_url', 'display_name', 'user_id'], "the members' shape");
  assert.equal(f.admin, SAM);
  const ana = await faces(ANA, club);
  assert.deepEqual([ana.invited, ana.admin], [[], SAM], 'a member sees who runs it, not who was invited');
  await db.query('insert into private.blocks (blocker_id, blocked_id) values ($1, $2)', [STAN, SAM]);
  assert.deepEqual((await faces(SAM, club)).invited.map((m) => m.display_name), ['Bo Dale'], 'nobody blocked either way');
  await db.query('delete from private.blocks');

  const seeded = group(6);
  await db.query(`insert into public.clubs (id, name, status) values ($1, 'Seeded Club', 'approved')`, [seeded]);
  await db.query('insert into public.club_members (club_id, user_id) values ($1, $2)', [seeded, ANA]);
  const s = await faces(ANA, seeded);
  assert.deepEqual([s.invited, s.admin], [[], null], 'a seeded Group has no Admin');
});
