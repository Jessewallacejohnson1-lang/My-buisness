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

test('the watch puts an Event under who puts it on, only when its card would show them, and keeps the name it had', async () => {
  const put = async (role, event, was, now) => {
    await db.exec(`discard plans; set role ${role}`);
    try {
      return (await db.query('select public.right_host($1, $2, $3) as got', [event, was, now])).rows[0].got;
    } catch (e) {
      return e.message;
    } finally {
      await db.exec('reset role');
    }
  };
  const host = async (e) => (await db.query('select source_name from public.club_events where id = $1', [e])).rows[0].source_name;
  const show = await waits('Test Cafe', { event_date: '2099-01-09' });  // listed_for_writer gives coming ones only
  assert.equal(await put('watch', show, 'Test Cafe', 'A Page Nobody Has'), 'no page');
  assert.equal(await host(show), 'Test Cafe');
  assert.equal(await put('watch', show, 'Test Cafe', 'Test Choir Mn'), 'changed', "an Organizer's own page is a page");
  assert.equal(await host(show), 'Test Choir Mn');
  assert.equal(await put('watch', show, 'Test Cafe', 'Test Choir Mn'), 'gone', 'under another name by now');
  const { rows: [{ rows }] } = await db.query('select public.listed_for_writer() as rows');
  assert.deepEqual(rows.find((r) => r.id === show).judge_was, { source_name: 'Test Cafe' }, 'a later read knows it was settled');

  const live = await waits('Test Cafe', { status: 'approved' }), off = await waits('Test Cafe', { status: 'rejected' });
  assert.equal(await put('watch', live, 'Test Cafe', 'Test Choir Mn'), 'changed');
  assert.equal(await put('watch', off, 'Test Cafe', 'Test Choir Mn'), 'gone', 'one taken out stays as it was');
  const mine = await waits('Test Cafe', { submitted_by: id(901) });
  assert.equal(await put('watch', mine, 'Test Cafe', 'Test Choir Mn'), 'gone', "never a neighbor's own");
  for (const role of ['anon', 'authenticated']) assert.match(await put(role, live, 'Test Choir Mn', 'Test Cafe'), /permission denied/);
});
