// A profile's photo, shown name and bio wait for moderate-post's check (BP app break-it 33): the app's own write is
// held back, the row keeps what it showed, and only the edit both readings said yes to is written. Run: `npm test`
// in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people, adminClaims } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const as = signedIn(db);
const id = (n) => `00000000-0000-0000-0000-0000000033${String(n).padStart(2, '0')}`;
const [ANA, BEN, NEW, ANON, BUSY] = [id(1), id(2), id(3), id(4), id(5)];
const mine = (who, file) => `https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/avatars/${who}/${file}`;

// The app's write, as PostgREST sends `Prefer: resolution=merge-duplicates`: only the columns given travel.
function upsert(who, fields, options) {
  const cols = Object.keys(fields);
  return as(who, `insert into public.town_profiles (user_id, ${cols.join(', ')})
                  values ($1, ${cols.map((_, i) => `$${i + 2}`).join(', ')})
                  on conflict (user_id) do update set ${cols.map((c) => `${c} = excluded.${c}`).join(', ')}`,
            [who, ...Object.values(fields)], options);
}
const shown = async (who) => (await db.query(
  'select display_name, avatar_url, bio, interests from public.town_profiles where user_id = $1', [who])).rows[0];
const waiting = async (who) => (await db.query('select edit from private.profile_edits where user_id = $1', [who])).rows[0]?.edit;
const claim = async (who) => (await as('service', 'select public.claim_profile_edit($1) as e', [who]))[0].e;
const apply = async (who, edit) => (await as('service', 'select public.apply_profile_edit($1, $2) as ok', [who, edit]))[0].ok;
const drop = async (who, edit) => (await as('service', 'select public.drop_profile_edit($1, $2) as ok', [who, edit]))[0].ok;

await people(db, ANA, BEN, NEW, ANON, BUSY);
// Ana's profile as a check left it (a trusted write).
await db.query(`insert into public.town_profiles (user_id, display_name, avatar_url, bio)
                values ($1, 'Ana Ruiz', $2, 'Gardener on Ash Street.')`, [ANA, mine(ANA, 'old.jpg')]);

test("a new person's name and photo wait: the row shows neither until both readings say yes", async () => {
  await upsert(NEW, { display_name: 'Nell Park', avatar_url: mine(NEW, 'a.jpg'), interests: ['music'] });
  assert.deepEqual(await shown(NEW), { display_name: null, avatar_url: null, bio: null, interests: ['music'] });
  assert.deepEqual(await waiting(NEW), { display_name: 'Nell Park', avatar_url: mine(NEW, 'a.jpg') });
  const edit = await claim(NEW);
  assert.equal(edit.display_name, 'Nell Park');
  assert.ok(await waiting(NEW), 'still waiting while it is read: no answer can be asked again');
  assert.equal(await apply(NEW, edit), true);
  assert.deepEqual(await shown(NEW), { display_name: 'Nell Park', avatar_url: mine(NEW, 'a.jpg'), bio: null, interests: ['music'] });
  assert.equal(await waiting(NEW), undefined);
  assert.equal(await claim(NEW), null, 'nothing waiting');
});

test("an edit of a shown profile waits and the old name, photo and bio stay, through the app's upsert and a plain update", async () => {
  await upsert(ANA, { display_name: 'Ana R.', bio: 'New here.' });
  assert.equal((await shown(ANA)).display_name, 'Ana Ruiz', 'not wiped, not changed');
  assert.equal((await shown(ANA)).bio, 'Gardener on Ash Street.');
  assert.deepEqual(await waiting(ANA), { display_name: 'Ana R.', bio: 'New here.' });
  await as(ANA, 'update public.town_profiles set avatar_url = $2 where user_id = $1', [ANA, mine(ANA, 'new.jpg')]);
  assert.equal((await shown(ANA)).avatar_url, mine(ANA, 'old.jpg'));
  assert.deepEqual(await waiting(ANA), { display_name: 'Ana R.', bio: 'New here.', avatar_url: mine(ANA, 'new.jpg') });
  // Other columns alone, and the name it already shows: nothing waits anew, nothing shown is touched.
  await upsert(ANA, { interests: ['running'] });
  await upsert(BEN, { interests: ['art'] });
  assert.equal(await waiting(BEN), undefined);
  assert.equal((await shown(ANA)).display_name, 'Ana Ruiz');
  assert.deepEqual((await shown(ANA)).interests, ['running']);
});

test('a no forgets the edit and leaves the profile; a save while it is read makes the older answer write nothing', async () => {
  const first = await claim(ANA);
  await upsert(ANA, { display_name: 'Ana Ruiz-Lee' });
  assert.equal(await apply(ANA, first), false, 'a newer save came: the older yes writes nothing');
  assert.equal((await shown(ANA)).display_name, 'Ana Ruiz');
  assert.equal((await waiting(ANA)).display_name, 'Ana Ruiz-Lee', 'the newer one still waits');
  const second = await claim(ANA);
  assert.equal(await drop(ANA, second), true);
  assert.equal(await waiting(ANA), undefined);
  assert.deepEqual(await shown(ANA), { display_name: 'Ana Ruiz', avatar_url: mine(ANA, 'old.jpg'),
                                       bio: 'Gardener on Ash Street.', interests: ['running'] });
  assert.equal(await drop(ANA, second), false, 'once');
});

test('a clear goes through at once and is asked for no more; a link outside your own folder is never kept', async () => {
  await upsert(ANA, { bio: 'Loud bio.', avatar_url: mine(ANA, 'next.jpg') });
  await upsert(ANA, { bio: null });
  assert.equal((await shown(ANA)).bio, null, 'cleared now');
  assert.deepEqual(await waiting(ANA), { avatar_url: mine(ANA, 'next.jpg') }, 'the waiting bio went with it');
  await as(ANA, 'update public.town_profiles set avatar_url = null where user_id = $1', [ANA]);
  assert.equal((await shown(ANA)).avatar_url, null);
  assert.equal(await waiting(ANA), undefined);
  await upsert(ANA, { avatar_url: mine(BEN, 'theirs.jpg') });
  await upsert(ANA, { avatar_url: 'https://example.com/elsewhere.jpg' });
  assert.equal((await shown(ANA)).avatar_url, null);
  assert.equal(await waiting(ANA), undefined);
});

test("the admin's Remove shows at once and drops what waits; an anonymous account's name waits too", async () => {
  await upsert(ANA, { display_name: 'Something else' });
  assert.equal((await as(ANA, 'select public.my_profile_edit_waits() as w'))[0].w, true);
  assert.equal((await as(BEN, 'select public.my_profile_edit_waits() as w'))[0].w, false, "only your own");
  // Remove in the Review queue (settle_person_report, security definer): not the app's role, so nothing is held.
  await db.exec(`set role authenticated; set request.jwt.claims = '${JSON.stringify({ sub: BEN, ...JSON.parse(await adminClaims(db)) })}';`);
  try { await db.query('select public.settle_person_report($1, true)', [ANA]); } finally { await db.exec('reset role; reset request.jwt.claims;'); }
  assert.equal((await shown(ANA)).display_name, 'Neighbor');
  assert.equal(await waiting(ANA), undefined);
  assert.equal((await as(ANA, 'select public.my_profile_edit_waits() as w'))[0].w, false);
  await upsert(ANON, { display_name: 'Quiet One' }, { anonymous: true });
  assert.equal((await shown(ANON)).display_name, null);
  assert.deepEqual(await waiting(ANON), { display_name: 'Quiet One' });
});

test("ten readings in a day, then the limit; the app's roles run none of it and read neither table", async () => {
  await upsert(BUSY, { display_name: 'Busy Bee' });
  for (let i = 0; i < 10; i++) assert.equal((await claim(BUSY)).display_name, 'Busy Bee', `reading ${i + 1}`);
  assert.deepEqual(await claim(BUSY), { limit: true });
  assert.equal((await waiting(BUSY)).display_name, 'Busy Bee', 'still waiting for tomorrow');
  for (const who of [BEN, null]) {
    await assert.rejects(as(who, 'select public.claim_profile_edit($1)', [BUSY]), /permission denied/);
    await assert.rejects(as(who, 'select public.apply_profile_edit($1, $2)', [BUSY, { check: 1 }]), /permission denied/);
    await assert.rejects(as(who, 'select public.drop_profile_edit($1, $2)', [BUSY, { check: 1 }]), /permission denied/);
    await assert.rejects(as(who, 'select * from private.profile_edits'), /permission denied/);
    await assert.rejects(as(who, 'select * from private.profile_checks'), /permission denied/);
  }
});

test('a file in avatars can be added and never written over', async () => {
  const file = `${BEN}/avatar-1.jpg`;
  await as(BEN, `insert into storage.objects (bucket_id, name) values ('avatars', $1)`, [file]);
  await as(BEN, `update storage.objects set name = $2 where bucket_id = 'avatars' and name = $1`, [file, `${BEN}/other.jpg`]);
  const names = (await db.query(`select name from storage.objects where bucket_id = 'avatars' and name like $1`, [`${BEN}/%`])).rows;
  assert.deepEqual(names, [{ name: file }], "the update reached no row: the app's roles have no right to it");
});
