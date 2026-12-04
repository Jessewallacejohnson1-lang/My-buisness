// Fixed stories for a game's action photo (supabase/migrations/*_game_action_photos.sql, BP app game-card 41): one
// photo per team and sport, on every game our team plays in it, home or away. PGlite, like the others:
// `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';

const db = await realDatabase();
await db.exec(`
  insert into public.teams (id, name, short_name, local) values
    ('saint-johns', 'Saint John''s', 'Saint John''s', true), ('saint-benedict', 'Saint Benedict', 'Saint Ben''s', true),
    ('sartell', 'Sartell', 'Sartell', true), ('sauk-rapids-rice', 'Sauk Rapids-Rice', 'Sauk Rapids-Rice', true),
    ('hamline', 'Hamline', 'Hamline', false), ('st-scholastica', 'St. Scholastica', 'St. Scholastica', false)
  on conflict (id) do update set local = excluded.local;
`);
const action = (team, subjects, url, status = 'live') => db.query(
  `insert into public.place_photos (entry_id, url, source_url, kind, status, subjects, credit)
   values ('team-' || $1, $2, 'https://gojohnnies.com/news/x', 'action', $3, $4, 'Saint John''s Athletics')`,
  [team, url, status, subjects]);
const photo = async (sport, teams) => // null when the game has no 'photo' key
  (await db.query(`select private.event_game($1, $2, null) -> 'photo' p`, [sport, teams])).rows[0].p;

test("our team's photo in that sport, home or away; none for another sport", async () => {
  await action('saint-johns', ['basketball', 'boys'], 'https://x/sju-bb.webp');
  await action('saint-benedict', ['hockey', 'girls'], 'https://x/csb-hockey.webp');
  assert.deepEqual(await photo('Basketball', ['saint-johns', 'hamline']),
    { url: 'https://x/sju-bb.webp', credit: "Saint John's Athletics", site: 'https://gojohnnies.com/news/x' });
  assert.equal((await photo('#15 Hockey', ['st-scholastica', 'saint-benedict'])).url, 'https://x/csb-hockey.webp',
    "away, with the ranking in the sport's words");
  assert.equal(await photo('Hockey', ['saint-johns', 'st-scholastica']), null, 'no SJU hockey photo yet');
  assert.equal(await photo('Basketball', ['hamline', 'st-scholastica']), null, 'neither team ours');
});

test('two teams around St. Joseph: the host', async () => {
  await action('sauk-rapids-rice', ['basketball', 'girls'], 'https://x/srr.webp');
  assert.equal(await photo('Girls Basketball', ['sartell', 'sauk-rapids-rice']), null, "the host's, and Sartell has none");
  await action('sartell', ['basketball', 'girls'], 'https://x/sartell.webp');
  assert.equal((await photo('Girls Basketball', ['sartell', 'sauk-rapids-rice'])).url, 'https://x/sartell.webp');
  assert.equal(await photo('Boys Basketball', ['sartell', 'sauk-rapids-rice']), null, 'the girls’ photo is not the boys’');
});

test('a photo taken down is gone; one live per team and sport; only a team can have one', async () => {
  await db.query(`update public.place_photos set status = 'retired' where url = 'https://x/sju-bb.webp'`);
  assert.equal(await photo('Basketball', ['saint-johns', 'hamline']), null);
  await action('saint-johns', ['basketball', 'boys'], 'https://x/sju-bb-2.webp');
  await assert.rejects(action('saint-johns', ['basketball', 'boys'], 'https://x/sju-bb-3.webp'), /place_photos_one_action/);
  await assert.rejects(db.query(`insert into public.place_photos (entry_id, url, source_url, kind, subjects)
    values ('sju', 'https://x/y.webp', 'https://x', 'action', '{basketball}')`), /place_photos_action_team/);
});

test("each team says its town, null for a school (school-search 13)", async () => {
  await db.exec(`insert into public.teams (id, name, short_name, local, town) values
    ('st-cloud-norsemen', 'St. Cloud Norsemen', 'Norsemen', true, 'St. Cloud') on conflict (id) do update set town = excluded.town`);
  const { rows } = await db.query(`select private.event_game('Hockey', array['st-cloud-norsemen', 'sartell'], null) -> 'teams' t`);
  assert.deepEqual(rows[0].t.map((team) => team.town), ['St. Cloud', null]);
});
