// An Event's Location names its place when the Event's own text is blank (supabase/event_cards.sql, BP app inside-cards
// 40): the card's `location` is the place's name and address when the place sits on the Event's spot, and stays blank
// for a host whose Event is elsewhere or an Event at no one place. Run: `npm install && npm test` here.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';

const db = await realDatabase();
await db.exec(`insert into public.places (entry_id, name, address, lat, lon, family) values
  ('sjcs', 'St. Joseph Catholic School', '32 W Minnesota St, St. Joseph, MN 56374', 45.5645, -94.3185, 'business'),
  ('sals', 'Sal''s Bar & Grill', '109 W Minnesota St, St Joseph, MN 56374, USA', 45.5646, -94.3195, 'business')`);

async function where(title, { location = null, place = 'sjcs', lat = 45.5645, lng = -94.3185, noPlace = false } = {}) {
  const { rows: [{ id }] } = await db.query(
    `insert into public.club_events (title, status, event_date, location, place_entry_id, lat, lng, no_place)
     values ($1, 'approved', current_date + 3, $2, $3, $4, $5, $6) returning id`, [title, location, place, lat, lng, noPlace]);
  const { rows: [{ card }] } = await db.query('select card from private.event_cards(array[$1::uuid])', [id]);
  return card.location;
}

test("a blank Location is its place's name over its street and town", async () => {
  assert.equal(await where('SJCS Christmas Program'), 'St. Joseph Catholic School, 32 W Minnesota St, St. Joseph');
  assert.equal(await where('Bingo Night', { location: '  ', place: 'sals', lat: 45.5646, lng: -94.3195 }),
               "Sal's Bar & Grill, 109 W Minnesota St, St Joseph");
});

test("the Event's own words win", async () => {
  assert.equal(await where('Concert', { location: 'Church of St. Joseph' }), 'Church of St. Joseph');
});

test('never a name the place isn\'t: a spot elsewhere, no spot, no one place, no place known', async () => {
  assert.equal(await where('Away meet', { lat: 45.5, lng: -94.2 }), null);
  assert.equal(await where('No spot', { lat: null, lng: null }), null);
  assert.equal(await where('Online', { noPlace: true }), null);
  assert.equal(await where('Unknown place', { place: 'nowhere' }), null);
});
