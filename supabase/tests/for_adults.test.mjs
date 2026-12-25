// Fixed stories for which Places are for adults (supabase/migrations/*_for_adults.sql, BP app codebase-health-5 07):
// the row says it from its kind or the hand flag, and the hand flag alone still keeps a Place's Events from a teen.
// Run: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';
import requests from '../functions/town-files/requests.json' with { type: 'json' };

const db = await realDatabase();
const add = (name, kind, flag = false) => db.query(
  `insert into public.places (name, entry_id, lat, lon, family, primary_type, adults_only)
   values ($1, lower($1), 45.5, -94.3, 'food', $2, $3)`, [name, kind, flag]);
// The story's own rows, by the spot `add` gives them: a real Place whose id is its name in small letters (WJON) is not one.
const forAdults = async () => Object.fromEntries((await db.query(
  `select name, for_adults from public.places where entry_id = lower(name) and (lat, lon) = (45.5, -94.3) order by name`)).rows.map((r) => [r.name, r.for_adults]));

test('a Place is for adults by its kind or by the hand flag, and by nothing else', async () => {
  for (const [name, kind] of [['Bar', 'bar'], ['Winery', 'winery'], ['Distillery', 'distillery'], ['Liquor', 'liquor_store'],
                              ['Alcohol', 'alcohol'], ['Tobacco', 'tobacco'], ['Grill', 'bar_and_grill'],
                              ['Cafe', 'coffee_shop'], ['Unknown', null]]) await add(name, kind);
  await add('Middy', 'restaurant', true);
  assert.deepEqual(await forAdults(), { Alcohol: true, Bar: true, Cafe: false, Distillery: true, Grill: false, Liquor: true,
                                        Middy: true, Tobacco: true, Unknown: false, Winery: true });
});

test('it follows the kind and the flag when either changes, and nobody writes it by hand', async () => {
  await db.exec(`update public.places set primary_type = 'restaurant' where name = 'Bar';
                 update public.places set primary_type = 'wine_bar' where name = 'Cafe';
                 update public.places set adults_only = false where name = 'Middy'`);
  const now = await forAdults();
  assert.deepEqual([now.Bar, now.Cafe, now.Middy], [false, true, false]);
  await assert.rejects(db.exec(`update public.places set for_adults = false where name = 'Winery'`));
});

test('the kind keeps no Event from a teen: only the hand flag does', async () => {
  const kept = async (entry) => (await db.query(`select private.adults_only($1, null, '') as kept`, [entry])).rows[0].kept;
  assert.equal(await kept('winery'), false, 'a winery by its kind: its Events stay for a teen');
  await db.exec(`update public.places set adults_only = true where name = 'Winery'`);
  assert.equal(await kept('winery'), true);
});

test("the town's places file carries every column, so the app's rows say for_adults", () => {
  // The app hides a Place under 18 only when its row says so: a read that names its columns would drop the field.
  assert.equal(requests.find((r) => r.file === 'places.json').query, 'select=*');
});
