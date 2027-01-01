// Fixed stories for Follow places' "has something in the app" read and a page's whole
// (supabase/migrations/*_follow_places_with_something.sql, BP app onboarding 79): a Place or source counts with an
// approved Event or a published News, coming or past, as the app's public key reads them; a page can be a part of another.
// Run: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const as = signedIn(db);
const items = async (who = null) => (await as(who, 'select public.follow_items() f'))[0].f;

test('with nothing in the app it answers two empty lists, never null', async () => {
  assert.deepEqual(await items(), { entries: [], sources: [] });
});

test('an approved Event or a published News counts, coming or past; nothing else does', async () => {
  await db.exec(`
    insert into public.club_events (title, status, source_name, place_entry_id, event_date, cancelled_at, followers_only) values
      ('Bread day', 'approved', 'Bakery', 'bakery', current_date + 3, null, false),
      ('Bread day again', 'approved', 'Bakery', 'bakery', current_date + 9, null, false),
      ('Last year', 'approved', 'Old Hall', 'old-hall', current_date - 300, null, false),
      ('Not looked at', 'pending', 'Waiting Room', 'waiting-room', current_date + 3, null, false),
      ('Called off', 'approved', 'Rain Park', 'rain-park', current_date + 3, now(), false),
      ('Followers only', 'approved', 'Quiet Club', 'quiet-club', current_date + 3, null, true),
      ('A sample row', 'approved', null, 'sample', current_date + 3, null, false);
    insert into public.board_items (title, category, source_name, place_entry_id, status) values
      ('New roof', 'business', 'Hardware', 'hardware', 'published'),
      ('No place named', 'business', 'The Paper', null, 'published'),
      ('Not out yet', 'business', 'Draft Desk', 'draft-desk', 'staging')`);
  for (const who of [null, '00000000-0000-0000-0000-000000000001']) {
    const { entries, sources } = await items(who);
    assert.deepEqual([...entries].sort(), ['bakery', 'hardware', 'old-hall']);
    assert.deepEqual([...sources].sort(), ['Bakery', 'Hardware', 'Old Hall', 'The Paper']);
  }
});

test('a page can be a part of another, anyone reads it, and the whole leaving frees its parts', async () => {
  await db.exec(`
    insert into public.town_pages (id, town, slug, name, kind, source_name) values
      ('00000000-0000-0000-0000-0000000000c1', 'story-town', 'whole', 'The College', 'organizer', 'The College');
    insert into public.town_pages (id, town, slug, name, kind, source_name, part_of) values
      ('00000000-0000-0000-0000-0000000000c2', 'story-town', 'part', 'College Music', 'organizer', 'College Music',
       '00000000-0000-0000-0000-0000000000c1')`);
  const read = () => as(null, `select part_of from public.town_pages where slug = 'part' and town = 'story-town'`);
  assert.equal((await read())[0].part_of, '00000000-0000-0000-0000-0000000000c1');
  await db.exec(`delete from public.town_pages where id = '00000000-0000-0000-0000-0000000000c1'`);
  assert.equal((await read())[0].part_of, null);
});
