// The Review queue names who started every waiting Group (supabase/migrations/*_list_held_groups.sql, BP app
// break-it 56): list_held_groups() sends each waiting Group with its starter's first name and photo, to the admin
// alone, also when the admin can't find that neighbour. Run: `npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';

const db = await realDatabase();
const [ADMIN, MAYA, BO, YOU] = ['a1', 'a2', 'a3', 'a4'].map((n) => `00000000-0000-0000-0000-0000000000${n}`);
const photo = (id) => `https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/avatars/${id}/me.jpg`;

async function reset() {
  await db.exec(`reset role; reset request.jwt.claims; delete from private.blocks; delete from public.clubs;
                 delete from public.town_profiles; update auth.users set banned_until = null;`);
  await people(db, ADMIN, MAYA, BO, YOU);
  await db.query(`insert into public.town_profiles (user_id, display_name, avatar_url) values
                  ($1, ' Maya Lind ', $2), ($3, 'Bo Berg', 'https://elsewhere.example/bo.jpg'), ($4, 'Jesse J', null)`,
    [MAYA, photo(MAYA), BO, ADMIN]);
}

const group = (name, by, more = {}) => db.query(
  `insert into public.clubs (name, submitted_by, status, host, description, image_url, kind, kind2, private, created_at)
   values ($1, $2, $3, $4, 'One book a month.', 'https://example.com/books.jpg', 'Book club', 'Making friends', true, $5)`,
  [name, by, more.status ?? 'pending', more.host ?? null, more.at ?? '2026-12-20 12:00-06']);

const as = (claims) => db.exec(`reset role; set request.jwt.claims = '${JSON.stringify(claims)}'; set role authenticated`);
const asAdmin = () => as({ sub: ADMIN, role: 'authenticated', app_metadata: { admin: true } });
const held = async () => (await db.query('select * from public.list_held_groups()')).rows;

test('a waiting Group comes with what its row reads and its starter, first name and photo, newest first', async () => {
  await reset();
  await group('Book Club', MAYA);
  await group('Knitters', BO, { at: '2026-12-21 12:00-06' });
  await group('Old Timers', null, { host: 'City of St. Joseph', at: '2026-12-19 12:00-06' });
  await group('Mine', ADMIN, { at: '2026-12-18 12:00-06' });
  await group('Runners', MAYA, { status: 'approved' });
  await asAdmin();
  const rows = await held();
  assert.deepEqual(rows.map((r) => [r.name, r.starter]), [
    ['Knitters', { name: 'Bo', photo: null }], // a photo outside their own avatars folder is never sent
    ['Book Club', { name: 'Maya', photo: photo(MAYA) }],
    ['Old Timers', null],
    ['Mine', { name: 'Jesse', photo: null }],
  ]);
  const book = rows[1];
  assert.deepEqual(
    [book.submitted_by, book.status, book.host, book.description, book.image_url, book.kind, book.kind2, book.private],
    [MAYA, 'pending', null, 'One book a month.', 'https://example.com/books.jpg', 'Book club', 'Making friends', true]);
  assert.equal(book.created_at.toISOString(), '2026-12-20T18:00:00.000Z');
  assert.equal(rows[2].host, 'City of St. Joseph');
});

test('the admin sees a starter they blocked, one who blocked them and a banned one', async () => {
  await reset();
  await group('Book Club', MAYA);
  await group('Knitters', BO, { at: '2026-12-21 12:00-06' });
  const names = async () => (await held()).map((r) => r.starter.name);

  await db.query('insert into private.blocks (blocker_id, blocked_id) values ($1, $2), ($3, $1)', [ADMIN, MAYA, BO]);
  await asAdmin();
  assert.deepEqual((await db.query('select * from public.get_neighbor($1)', [MAYA])).rows, [], 'the old read found nobody');
  assert.deepEqual(await names(), ['Bo', 'Maya']);

  await db.exec('reset role; delete from private.blocks');
  await db.query(`update auth.users set banned_until = now() + interval '1 year' where id = $1`, [MAYA]);
  await asAdmin();
  assert.deepEqual(await names(), ['Bo', 'Maya']);
});

test('a starter whose account is gone, or whose name is blank, has no name', async () => {
  await reset();
  await group('Book Club', MAYA);
  await group('Knitters', BO, { at: '2026-12-21 12:00-06' });
  await db.query('delete from public.town_profiles where user_id = $1', [MAYA]);
  await db.query(`update public.town_profiles set display_name = '  ' where user_id = $1`, [BO]);
  await asAdmin();
  assert.deepEqual((await held()).map((r) => r.starter), [{ name: null, photo: null }, null]);
});

test('only the admin gets anything: a neighbour gets none, and signed out may not ask', async () => {
  await reset();
  await group('Book Club', MAYA);
  await as({ sub: YOU, role: 'authenticated' });
  assert.deepEqual(await held(), []);
  await as({ sub: MAYA, role: 'authenticated' });
  assert.deepEqual(await held(), [], 'not even its starter');
  await db.exec('reset role; reset request.jwt.claims; set role anon');
  await assert.rejects(held(), /permission denied/);
  await db.exec('reset role');
});
