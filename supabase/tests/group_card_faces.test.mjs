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
