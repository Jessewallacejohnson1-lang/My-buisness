// An Event never shows a photo two judges sent down for it (supabase/migrations/*_event_photo_fit.sql; BP app event-photos
// 38): it shows the place's next scene that fits, else its place's logo, and every other Event keeps the photo.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';
import { townDay } from './town_day.mjs';

const db = await realDatabase();
const rows = async (sql, params) => (await db.query(sql, params)).rows;
const event = async (title, entry, more = {}) => (await rows(`insert into public.club_events (status, title, source_name,
  place_entry_id, event_date, category, team_ids) values ('approved', $1, 'Test', $2, $3, 'watch_sports', $4) returning id`,
  [title, entry, townDay(2), more.teams ?? null]))[0].id;
const photo = async (entry, kind, url, subjects = []) => (await rows(`insert into public.place_photos (entry_id, url, source_url, kind,
  status, position, subjects) values ($1, $2, 'https://x/', $3, 'live', (select count(*) from public.place_photos), $4) returning id`,
  [entry, url, kind, subjects]))[0].id;
const as = async (role, sql, params) => {
  await db.exec(`set role ${role}`);
  try { return await rows(sql, params); } finally { await db.exec('reset role'); }
};
const picture = async (id) => (await as('anon', 'select public.event_picture($1) p', [id]))[0].p;
const save = (list) => as('watch', 'select public.save_photo_fit($1) n', [JSON.stringify(list)]);
const waiting = async () => (await as('watch', 'select event_id, photo_id, kind from public.photos_to_match(50)'));

test('a photo sent down for one Event is skipped there and nowhere else', async () => {
  const [one, two] = [await photo('gym', 'scene', 'https://pic/one', ['basketball']), await photo('gym', 'scene', 'https://pic/two', ['basketball'])];
  await photo('gym', 'logo', 'https://pic/logo');
  const [classic, camp] = [await event('Classic: Boys Basketball', 'gym'), await event('Basketball Camp', 'gym')];
  const lead = (await picture(classic)).url;
  const [bad, other] = lead === 'https://pic/one' ? [one, two] : [two, one];
  assert.ok((await waiting()).some((r) => r.event_id === classic && Number(r.photo_id) === Number(bad) && r.kind === 'scene'), 'it waits for a judge');
  const before = (await picture(camp)).url;

  await save([{ event_id: classic, photo_id: bad, title: 'Classic: Boys Basketball', verdict: 'down', why: 'A college game' }]);
  assert.notEqual((await picture(classic)).url, lead, 'the next scene that fits');
  assert.equal((await picture(camp)).url, before, 'another Event keeps it');
  assert.ok((await waiting()).some((r) => r.event_id === classic && Number(r.photo_id) === Number(other)), 'the next scene waits for a judge');

  await save([{ event_id: classic, photo_id: other, title: 'Classic: Boys Basketball', verdict: 'split', why: 'Not sure' }]);
  assert.equal((await picture(classic)).scene, true, 'a split stays');
  assert.ok(!(await waiting()).some((r) => r.event_id === classic), 'judged once');
  await db.query('update public.club_events set title = $1 where id = $2', ['Boys Basketball Classic', classic]);
  assert.ok((await waiting()).some((r) => r.event_id === classic), 'a new title is judged again');
});

test("a cover sent down leaves the place's logo, or nothing", async () => {
  const cover = await photo('hall', 'photo', 'https://pic/fans');
  const night = await event('Quilt Show', 'hall');
  assert.equal((await picture(night)).cover, true);
  assert.ok((await waiting()).some((r) => r.event_id === night && r.kind === 'photo'));
  await save([{ event_id: night, photo_id: cover, title: 'Quilt Show', verdict: 'down', why: 'Football fans' }]);
  assert.equal(await picture(night), null, 'no logo: the app draws its first letter');
  await photo('hall', 'logo', 'https://pic/hall-logo');
  assert.deepEqual([(await picture(night)).url, (await picture(night)).kind], ['https://pic/hall-logo', 'logo']);
});

test('games between two teams never wait, and nobody else may write or read why', async () => {
  const teams = ['a', 'b'].map((x) => `00000000-0000-0000-0000-00000000000${x}`);
  const game = await event('A Basketball vs B', 'gym', { teams });
  const camp = await event('Another Basketball Camp', 'gym');
  const ids = (await waiting()).map((r) => r.event_id);
  assert.deepEqual([ids.includes(camp), ids.includes(game)], [true, false]);
  for (const role of ['anon', 'authenticated']) {
    await assert.rejects(as(role, `select public.save_photo_fit('[]')`), /permission denied/);
    await assert.rejects(as(role, 'select * from public.photos_to_match(1)'), /permission denied/);
    await assert.rejects(as(role, 'select why from public.event_photo_fit'), /permission denied/);
  }
});
