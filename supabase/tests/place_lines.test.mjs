// Fixed stories for the places' saved order (supabase/migrations/*_places_take_turns.sql, BP app community-value 05):
// nobody in the app reads or writes it, places of one turn trade places, what put something out this week leads the wall,
// the rest keep their spot, and nobody is left out.
// Run: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';

const db = await realDatabase();
const uuid = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const names = Array.from({ length: 120 }, (_, n) => `p${n}`);
await db.exec(names.map((name, n) => `insert into public.places (id, name, lat, lon, family, entry_id, search_logo)
  values ('${uuid(n + 1)}', '${name}', 45.5, -94.3, 'business', '${name}', '{"url":"https://x/${name}.webp","hue":${n}}');`).join('\n'));
// p0 to p9 take turns on both, p10 to p14 a later turn, the rest keep their spot.
const line = (n) => ({ id: uuid(n + 1), spot: n + 1, wall: n < 10 ? 1 : n < 15 ? 2 : null, feed: n < 10 ? 1 : n < 15 ? 2 : null });
const lines = names.map((_, n) => line(n));
const as = async (role, sql, params = []) => {
  await db.exec(`discard plans; set role ${role}`);
  try { return (await db.query(sql, params)).rows; } finally { await db.exec('reset role'); }
};
const save = (role, list = lines) => as(role, 'select public.save_place_lines($1) as n', [JSON.stringify(list)]).then((r) => r[0].n);
const wall = async () => (await db.query(`select name from public.places where closed_at is null and search_logo->>'url' is not null
  order by (search_logo->>'rank')::int`)).rows.map((r) => r.name);
const deal = (at) => db.query('select private.deal_places($1) as n', [at]).then((r) => r.rows[0].n);

test('the cloud role saves the whole list, and the wall is dealt at once', async () => {
  assert.equal(await save('watch'), 120);
  assert.deepEqual(await wall(), names, 'nothing is fresh: every place at its spot');
  const { rows } = await db.query(`select search_logo from public.places where name = 'p7'`);
  assert.deepEqual(rows[0].search_logo, { url: 'https://x/p7.webp', hue: 7, rank: 7 }, 'the logo keeps the rest');
});

test('nobody in the app reads or writes it', async () => {
  for (const role of ['anon', 'authenticated']) {
    await assert.rejects(as(role, 'select * from private.place_lines'));
    await assert.rejects(save(role));
    await assert.rejects(as(role, 'select private.deal_places()'));
  }
  await assert.rejects(as('watch', 'select * from private.place_lines'), 'the cloud role only saves');
});

test('a short list is refused and changes nothing', async () => {
  await assert.rejects(save('watch', lines.slice(0, 50)), /not the whole Town/);
  assert.deepEqual(await wall(), names);
});

test('on the wall, what put out an Event or News this week leads its turn, in a new order each day', async () => {
  const at = '2026-11-24 15:00+00';
  for (const n of [3, 5, 8]) {
    await db.query(`insert into public.club_events (title, status, place_entry_id, event_date, created_at) values ($1, 'approved', $1, '2026-12-01', '2026-11-20')`, [`p${n}`]);
  }
  await db.query(`insert into public.board_items (title, blurb, category, source_name, status, tier, place_entry_id, published_at)
    values ('New soup', 'Soup.', 'business', 'p6', 'published', 1, 'p6', '2026-11-22'), ('Old', 'Old.', 'business', 'p1', 'published', 1, 'p1', '2026-11-10')`);
  await db.query(`insert into public.club_events (title, status, place_entry_id, event_date, created_at) values ('late', 'approved', 'p40', '2026-12-01', '2026-11-23')`);
  assert.ok(await deal(at) > 0);
  const one = await wall();
  assert.deepEqual(one.slice(0, 4).sort(), ['p3', 'p5', 'p6', 'p8'], 'this week, an Event or News');
  assert.deepEqual(one.slice(4, 10), ['p0', 'p1', 'p2', 'p4', 'p7', 'p9'], 'then the rest of the turn at their spot');
  assert.deepEqual(one.slice(10), names.slice(10), 'a place with no turn never moves, whatever it posts');
  assert.equal(await deal(at), 0, 'dealt again the same day, the same');
  const days = [];
  for (let d = 25; d <= 27; d += 1) { await deal(`2026-11-${d} 15:00+00`); days.push((await wall()).slice(0, 4).join()); }
  assert.ok(new Set([one.slice(0, 4).join(), ...days]).size > 1, 'another day, another order');
  await deal('2026-12-20 15:00+00');
  assert.deepEqual(await wall(), names, 'a month later nothing is fresh');
});

// The Town feed's end read the feed turn until the mix (BP app town-feed 92); Search and Follow's circles still do.
test('a place not listed yet goes last on the wall', async () => {
  await db.query(`insert into public.places (id, name, lat, lon, family, entry_id, search_logo) values ($1, 'new', 45.5, -94.3, 'food', 'new', '{"url":"https://x/new.webp"}')`, [uuid(500)]);
  await deal('2026-11-24 15:00+00');
  assert.equal((await wall()).at(-1), 'new', 'not listed yet: last');
});

test('a Thin place taken out still reads, for typing and its page', async () => {
  await db.query(`update public.places set thin_at = now() where name = 'p20'`);
  const rows = await as('anon', `select name from public.places where name = 'p20'`);
  assert.deepEqual(rows, [{ name: 'p20' }]);
  await db.query(`update public.places set thin_at = null where name = 'p20'`);
});

// The way back (BP app thin-places 04): each morning a taken-out Thin place that gained something shows again.
test('a Thin place taken out comes back the morning it gains an Event, a follower, an Owner or a third part', async () => {
  const thin = ['event', 'follower', 'owner', 'third', 'nothing', 'old event', 'unmarked'];
  const id = (name) => uuid(600 + thin.indexOf(name));
  await db.query(`insert into public.places (id, name, lat, lon, family, entry_id, about, hours, thin_at)
    select id, name, 45.5, -94.3, 'business', name, 'Open.', '{"mon":[["09:00","17:00"]]}', case when name = 'unmarked' then null else now() end
    from unnest($1::uuid[], $2::text[]) as t(id, name)`, [thin.map(id), thin]);
  const owner = uuid(700);
  await db.query('insert into auth.users (id) values ($1)', [owner]);
  await db.query(`insert into public.club_events (title, status, place_entry_id, event_date) values
    ('soon', 'approved', 'event', current_date + 3), ('gone', 'approved', 'old event', current_date - 3),
    ('waiting', 'pending', 'nothing', current_date + 3)`);
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id) values ($1, 'place', $2)`, [owner, id('follower')]);
  await db.query(`insert into public.place_claims (user_id, kind, target, state, proof) values ($1, 'place', 'owner', 'linked', 'jesse')`, [owner]);
  await db.query(`insert into public.place_photos (entry_id, url, source_url, kind) values ('third', 'https://x/t.jpg', 'https://x', 'photo')`);
  await db.query(`insert into public.place_photos (entry_id, url, source_url, kind, status) values ('nothing', 'https://x/n.jpg', 'https://x', 'photo', 'proposed')`);
  await assert.rejects(as('anon', 'select private.thin_way_back()'), 'nobody in the app runs it');
  const { rows } = await db.query('select private.thin_way_back() as n');
  assert.equal(rows[0].n, 4);
  const marked = (await db.query(`select name from public.places where thin_at is not null and name = any($1) order by name`, [thin])).rows.map((r) => r.name);
  assert.deepEqual(marked, ['nothing', 'old event'], 'a past Event, a pending one or a proposed photo brings none back');
  assert.equal((await db.query(`select thin_at from public.places where name = 'unmarked'`)).rows[0].thin_at, null, 'it never sets a mark');
  assert.equal((await db.query('select private.thin_way_back() as n')).rows[0].n, 0, 'run again, nothing more');
  const job = (await db.query(`select sched, cmd from fake.schedules where name = 'thin-way-back'`)).rows;
  assert.deepEqual(job, [{ sched: '12 10 * * *', cmd: 'select private.thin_way_back()' }], 'once a day, before the morning report');
});
