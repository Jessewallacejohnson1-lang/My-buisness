// An "Online" Event is at no one place the moment it is written (BP app first-look 13). Before this, only the
// morning spots step set no_place, for Events from that day on, so one found on its own evening kept false and its
// page's Map searched Apple Maps for "Online".
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';

test('an Online Event is at no one place from its first write', async () => {
  const db = await realDatabase();
  const add = async (title, location, lat = null) => (await db.query(
    `insert into public.club_events (status, kind, title, event_date, location, lat, lng)
     values ('approved', 'event', $1, '2026-12-14', $2, $3, $3) returning no_place`, [title, location, lat])).rows[0].no_place;
  assert.equal(await add('Reveal', 'Online'), true);
  assert.equal(await add('Live sale', '  online '), true, 'any case, any spaces');
  assert.equal(await add('Market', 'White Peony Boutique'), false, 'a real place is untouched');
  assert.equal(await add('Talk', 'Online', 45.5), false, 'a row that has a spot keeps it');
  // A moved Event: its place line changed to Online.
  await db.query(`update public.club_events set location = 'Online' where title = 'Market'`);
  assert.equal((await db.query(`select no_place from public.club_events where title = 'Market'`)).rows[0].no_place, true);
});
