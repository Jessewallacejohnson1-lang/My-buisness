// The Watch key keeps off a neighbour's own words (supabase/migrations/*_watch_keeps_off_neighbours.sql, BP app
// loopholes 23): as `watch`, a neighbour's Event (a Group's too) takes only the job's own fields, and the key adds no
// Event under a neighbour's name. A found Event is the job's as before. Run in PGlite: `npm install && npm test` here.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';

const db = await realDatabase();
const ME = '00000000-0000-0000-0000-0000000000b2';
await people(db, ME);
await db.query(`insert into public.clubs (id, name, status, private, submitted_by)
  values ('00000000-0000-0000-0000-00000000c001', 'Porch Pickers', 'approved', true, $1)`, [ME]);
let n = 0;

/** An approved Event, written as the database owner: ME's unless `extra` says. */
async function row(extra = {}) {
  const r = { id: `00000000-0000-0000-0000-${String(++n).padStart(12, '0')}`, kind: 'event', status: 'approved',
    title: 'Porch concert', description: 'Bring a chair.', event_date: '2026-12-12', start_time: '19:00',
    location: 'Millstream Park', category: 'other', submitted_by: ME, ...extra };
  const cols = Object.keys(r);
  await db.query(`insert into public.club_events (${cols.join(', ')}) values (${cols.map((_, i) => `$${i + 1}`).join(', ')})`,
                 Object.values(r));
  return r.id;
}

/** One statement as the routines' key; the error's message, or null when it saved. */
async function asWatch(sql, params = []) {
  await db.exec(`discard plans; set role watch; set request.jwt.claims = '{"role": "watch"}'`);
  try {
    await db.query(sql, params);
    return null;
  } catch (e) {
    return e.message;
  } finally {
    await db.exec('reset role; reset request.jwt.claims');
  }
}
const set = (id, fields) => asWatch(`update public.club_events set ${Object.keys(fields).map((k, i) => `${k} = $${i + 2}`)
  .join(', ')} where id = $1`, [id, ...Object.values(fields)]);
const read = async (id) => (await db.query('select * from public.club_events where id = $1', [id])).rows[0];

test('the key can\'t change a neighbour\'s words, day, status or owner', async () => {
  const id = await row();
  for (const fields of [{ title: 'Free beer' }, { description: 'Visit my site' }, { event_date: '2026-12-25' },
                        { location: 'Somewhere else' }, { image_url: 'https://x.example/a.jpg' }, { submitted_by: null }]) {
    assert.match(await set(id, fields) ?? 'saved', /only the job's own fields/, JSON.stringify(fields));
  }
  const pending = await row({ status: 'pending' });
  assert.match(await set(pending, { status: 'approved' }) ?? 'saved', /only the job's own fields/);
  const r = await read(id);
  assert.deepEqual([r.title, r.description, r.submitted_by, (await read(pending)).status],
                   ['Porch concert', 'Bring a chair.', ME, 'pending']);
});

test('the key adds no Event under a neighbour\'s name, nor hands a found one to them', async () => {
  assert.match(await asWatch(`insert into public.club_events (title, kind, status, submitted_by, event_date)
    values ('Free beer', 'event', 'approved', $1, '2026-12-12')`, [ME]) ?? 'saved', /under a neighbour's name/);
  const found = await row({ submitted_by: null, source_name: 'City of St. Joseph' });
  assert.match(await set(found, { submitted_by: ME }) ?? 'saved', /only the job's own fields/);
});

test('the job\'s own fields still save on a neighbour\'s Event and a Group\'s Event', async () => {
  const job = { interests: ['music'], interests_tagged_at: '2026-12-06T06:00:00Z', category: 'music', what: 'Concert',
    importance: 2, occasion: 'Porch Night', ages: '21+', audience_at: '2026-12-06T06:00:00Z', lat: 45.56, lng: -94.32,
    no_place: false, spot_looked_at: '2026-12-06T06:00:00Z', photo_checked_at: '2026-12-06T06:00:00Z',
    photo_dug_at: '2026-12-06T06:00:00Z', described_at: '2026-12-06T06:00:00Z' };
  for (const id of [await row(), await row({ club_id: '00000000-0000-0000-0000-00000000c001' })]) {
    assert.equal(await set(id, job), null);
    const r = await read(id);
    assert.deepEqual([r.what, r.importance, r.lat, r.title], ['Concert', 2, 45.56, 'Porch concert']);
  }
});

test('a found Event is the job\'s to rewrite, as before', async () => {
  const found = await row({ submitted_by: null, source_name: 'City of St. Joseph' });
  assert.equal(await set(found, { title: 'Council meeting', description: 'The regular meeting.' }), null);
  assert.equal((await read(found)).title, 'Council meeting');
});
