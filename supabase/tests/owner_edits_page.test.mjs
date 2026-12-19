// Fixed stories for an Owner editing their Place's page (supabase/migrations/*_owner_edits_page.sql; BP app
// docs/plans/business-accounts, ticket 17): only the linked Owner saves, the page reads the change at once, and what the
// Owner set stays when an agent writes the Place again. Run: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const as = signedIn(db);
const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const [OWNER, STRANGER, WAITER, CAFE] = [1, 2, 3, 5].map(id);
const ENTRY = 'own-cafe';
const mine = (who, name) => `https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/avatars/${who}/${name}`;
await people(db, OWNER, STRANGER, WAITER);
await db.query(`insert into public.places (id, name, lat, lon, family, primary_type, entry_id, about, hours)
                values ($1, 'Own Cafe', 45.56, -94.32, 'business', 'cafe', $2, 'Coffee.', '{"thu": [["16:00", "22:00"]]}')`,
  [CAFE, ENTRY]);
await db.query(`insert into public.place_claims (user_id, kind, target, state, proof) values ($1, 'place', $2, 'linked', 'jesse')`,
  [OWNER, ENTRY]);
await db.query(`insert into public.place_claims (user_id, kind, target, state) values ($1, 'place', $2, 'waiting')`,
  [WAITER, ENTRY]);
await db.query(`insert into public.place_photos (entry_id, url, source_url, position) values
                ($1, 'https://x.test/a.webp', 'https://owncafe.test', 0), ($1, 'https://x.test/b.webp', 'https://owncafe.test', 1)`,
  [ENTRY]);

const edit = async (who, changes) => {
  try { await as(who, 'select public.edit_place($1, $2)', [ENTRY, JSON.stringify(changes)]); return 'saved'; }
  catch (e) { return e.message; }
};
const place = async () => (await db.query('select * from public.places where entry_id = $1', [ENTRY])).rows[0];
const livePhotos = async () => (await as(null,
  `select url from public.place_photos where entry_id = $1 and status = 'live' and kind = 'photo' order by position`,
  [ENTRY])).map((r) => r.url);

test('only the linked Owner saves', async () => {
  assert.match(await edit(STRANGER, { about: 'Mine now' }), /not your place/);
  assert.match(await edit(WAITER, { about: 'Mine now' }), /not your place/, 'a Claim still waiting');
  assert.match(await edit(null, { about: 'Mine now' }), /permission denied/, 'signed out');
  assert.equal((await place()).about, 'Coffee.');
  assert.equal((await as(STRANGER, 'select public.place_phone($1) as p', [ENTRY]))[0].p, null, 'nor reads the phone');
});

test('the Owner\'s hours, About and links show at once, marked as theirs', async () => {
  const hours = { thu: [['16:00', '23:00']], mon: [] };
  assert.equal(await edit(OWNER, { hours, about: '  Coffee and cake.  ', phone: '(320) 555-0100',
    links: [{ kind: 'website', url: 'https://owncafe.test' }, { kind: 'tiktok', url: 'https://t.test' },
            { kind: 'instagram', url: ' ' }] }), 'saved');
  const p = await place();
  assert.deepEqual(p.hours, hours);
  assert.equal(p.about, 'Coffee and cake.');
  assert.deepEqual(p.links, [{ kind: 'website', url: 'https://owncafe.test' }], 'only kinds the page draws, none blank');
  assert.deepEqual(p.owner_set, ['about', 'hours', 'links', 'phone']);
  assert.equal((await as(OWNER, 'select public.place_phone($1) as p', [ENTRY]))[0].p, '(320) 555-0100');
  // The app reads places with the public key.
  assert.deepEqual((await as(null, 'select hours from public.places where entry_id = $1', [ENTRY]))[0].hours, hours);
});

test('an agent\'s write leaves what the Owner set, and changes the rest', async () => {
  await as('watch', `update public.places set hours = '{"thu": [["09:00", "17:00"]]}' where entry_id = $1`, [ENTRY]);
  await db.query(`update public.places set about = 'Agent words', category = 'Coffee shop', owner_set = '{}'
                  where entry_id = $1`, [ENTRY]);
  const p = await place();
  assert.deepEqual(p.hours.thu, [['16:00', '23:00']], 'the watch key');
  assert.equal(p.about, 'Coffee and cake.', 'the service key');
  assert.equal(p.category, 'Coffee shop', 'a part the Owner never set');
  assert.deepEqual(p.owner_set, ['about', 'hours', 'links', 'phone'], 'the mark stays');
});

test('the Owner reorders, adds and takes off photos; agents add none after', async () => {
  assert.match(await edit(OWNER, { photos: ['https://elsewhere.test/c.jpg'] }), /your own file/);
  assert.match(await edit(OWNER, { photos: [mine(STRANGER, 'c.jpg')] }), /your own file/, 'another account\'s folder');
  const added = mine(OWNER, 'place-1.jpg');
  assert.equal(await edit(OWNER, { photos: [added, 'https://x.test/b.webp'] }), 'saved');
  assert.deepEqual(await livePhotos(), [added, 'https://x.test/b.webp'], 'the new cover first; a.webp off');
  assert.equal(await edit(OWNER, { photos: ['https://x.test/b.webp', 'https://x.test/a.webp', added] }), 'saved');
  assert.deepEqual(await livePhotos(), ['https://x.test/b.webp', 'https://x.test/a.webp', added], 'one taken off comes back');
  await db.query(`insert into public.place_photos (entry_id, url, source_url, position, status)
                  values ($1, 'https://x.test/agent.webp', 'https://owncafe.test', 5, 'live')`, [ENTRY]);
  await db.query(`update public.place_photos set status = 'retired' where entry_id = $1`, [ENTRY]);
  assert.deepEqual(await livePhotos(), ['https://x.test/b.webp', 'https://x.test/a.webp', added]);
});

test('the Owner\'s logo is their own file', async () => {
  assert.match(await edit(OWNER, { logo: 'https://elsewhere.test/logo.png' }), /your own file/);
  const logo = mine(OWNER, 'logo-1.png');
  assert.equal(await edit(OWNER, { logo, category: 'Cafe' }), 'saved');
  const p = await place();
  assert.equal(p.search_logo.url, logo);
  assert.equal(p.category, 'Cafe');
  assert.ok(p.owner_set.includes('logo') && p.owner_set.includes('category'));
});
