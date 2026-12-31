// Fixed stories for the host a waiting Event will show (supabase/migrations/*_waiting_hosts.sql; BP app
// watch-every-place 92): the check before an Event is live reads the same host its card names once it is, knows when that
// is only the building, and nobody but the morning watch may ask. PGlite: `npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';

const db = await realDatabase();
const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
await db.exec(`delete from public.club_events; delete from public.places;
  insert into public.places (entry_id, name, lat, lon, family) values
    ('test-tavern', 'Test Tavern', 45.56, -94.32, 'business'), ('test-cafe', 'Test Cafe', 45.57, -94.31, 'business');
  insert into public.host_entries (name, entry_id) values ('Test Cafe', 'test-cafe');
  insert into public.town_pages (town, slug, name, kind, source_name, organizer, about)
    values ('st-joseph-mn', 'test-choir', 'Test Choir', 'Choir', 'Test Choir Mn', true, 'A choir.');
  insert into public.clubs (id, name, status, place_entry_id) values ('${id(900)}', 'Test Lions', 'approved', 'test-tavern')`);
const teams = (await db.query(`select id from public.teams where not local order by id limit 2`)).rows.map((r) => r.id);

let n = 0;
/** A found Event waiting for its check, at the tavern. */
async function waits(source, extra = {}) {
  const r = { id: id(++n), kind: 'event', status: 'pending', title: 'Winter supper', event_date: '2027-01-09',
              category: 'community', source_name: source, place_entry_id: 'test-tavern', ...extra };
  const cols = Object.keys(r);
  await db.query(`insert into public.club_events (${cols.join(', ')}) values (${cols.map((_, i) => `$${i + 1}`).join(', ')})`,
                 Object.values(r));
  return r.id;
}

async function as(role, ids) {
  await db.exec(`discard plans; set role ${role}`);
  try {
    return (await db.query('select * from public.waiting_hosts($1)', [ids])).rows;
  } catch (e) {
    return e.message;
  } finally {
    await db.exec('reset role');
  }
}

test('a waiting Event has the host its card will name, and says when that is only the building', async () => {
  const stories = [
    [await waits('Test Choir Mn'), 'Test Choir', false],                               // an Organizer's own page
    [await waits('Test Cafe'), 'Test Cafe', false],                                    // a Place's Event somewhere else
    [await waits('A Page Nobody Has'), 'Test Tavern', true],                           // only its building to name
    [await waits('A Page Nobody Has', { place_entry_id: null }), null, false],         // no host at all
    [await waits('A Page Nobody Has', { title: 'Test Lions' }), 'Test Lions', false],  // a Group found by its name and place
    [await waits('A Page Nobody Has', { sport: 'basketball', team_ids: teams }), null, false],  // a game's gym is no host
  ];
  const got = new Map((await as('watch', stories.map(([e]) => e))).map((r) => [r.id, [r.host, r.at_venue]]));
  for (const [event, host, building] of stories) assert.deepEqual(got.get(event), [host, building]);

  // Live, each card names that same host: the Group in its own field, everything else in `host`.
  await db.exec(`update public.club_events set status = 'approved'`);
  for (const [event, host] of stories) {
    const { card } = (await db.query('select card from private.event_cards($1)', [[event]])).rows[0];
    assert.equal(card.club_name ?? card.host?.name ?? null, host);
  }
});

test('only the morning watch may ask, and a neighbor\'s own post is never in the answer', async () => {
  const mine = await waits('Test Cafe');
  for (const role of ['anon', 'authenticated']) assert.match(await as(role, [mine]), /permission denied/);
  await db.query(`insert into auth.users (id) values ($1)`, [id(901)]);
  await db.query(`update public.club_events set submitted_by = $1 where id = $2`, [id(901), mine]);
  assert.deepEqual(await as('watch', [mine]), []);
});
