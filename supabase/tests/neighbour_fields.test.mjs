// Fixed stories for two backend safety gaps (supabase/migrations/*_neighbour_fields_and_friends_host.sql, BP app
// data-audit 06): the instant check never claims a neighbour's Event that names partners or carries a field only the
// readers set, and no Event card names a friends-only post's poster to someone who may not see it (`event_host` until
// codebase-health-3 22, the card's `host` since). Run in
// PGlite: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const as = signedIn(db);
const ME = '00000000-0000-0000-0000-0000000000b2';
const PAL = '00000000-0000-0000-0000-0000000000d4';
const YOU = '00000000-0000-0000-0000-0000000000c3';
await people(db, ME, PAL, YOU);
await db.query(`insert into public.town_profiles (user_id, display_name) values
  ($1, 'Marlene Ostendorf'), ($2, 'Sam Rivera'), ($3, 'Ana Nguyen')`, [ME, PAL, YOU]);
await db.exec(`insert into private.friendships (a, b, requested_by) values ('${[ME, PAL].sort().join("', '")}', '${ME}')`);
await db.query(`insert into public.places (id, name, lat, lon, family, entry_id) values
  ('00000000-0000-0000-0000-00000000aa01', 'Bad Habit Brewing Company', 45.56, -94.32, 'food', 'bad-habit')`);
let n = 0;

/** A row of ME's, pending unless `extra` says. */
async function posted(extra) {
  const id = `00000000-0000-0000-0000-${String(++n).padStart(12, '0')}`;
  const row = { id, submitted_by: ME, category: 'other', ...extra };
  const cols = Object.keys(row);
  await db.query(`insert into public.club_events (${cols.join(', ')}) values (${cols.map((_, i) => `$${i + 1}`).join(', ')})`,
                 Object.values(row));
  return id;
}
const event = (extra = {}) => posted({ kind: 'event', title: 'Porch concert', event_date: '2026-12-05', start_time: '19:00',
                                       location: 'Millstream Park', ...extra });
const claim = async (id) => (await db.query('select public.claim_submit($1, $2) as ok', [id, ME])).rows[0].ok;

test('a neighbour\'s Event is claimed as before; one that names partners is not', async () => {
  assert.equal(await claim(await event()), true);
  assert.equal(await claim(await event({ collab_entry_ids: ['bad-habit'] })), false);
});

test('a field only the readers set keeps a neighbour\'s Event from being claimed', async () => {
  for (const [col, value] of [['called_off_by', 'weather'], ['signups_closed_by', 'page'],
                              ['player_stats', '[]'], ['source_words', 'From the page'], ['importance_signals', '{}'],
                              // The January audit's (BP app data-audit-2027-01 SEC-01): newer columns the old list missed.
                              ['price', 'Free beer'], ['share_card_url', 'https://x.test/a.jpg'], ['meet_teams', ['kennedy']],
                              ['school_visit', true], ['signup_by', '2026-12-01'], ['length', '5 miles'], ['difficulty', 'easy'],
                              ['photo_checked_at', '2026-12-01T00:00:00Z'], ['about_written_at', '2026-12-01T00:00:00Z']]) {
    assert.equal(await claim(await event({ [col]: value })), false, col);
  }
});

test('a column added later is refused by itself, and everything the app sends still goes through', async () => {
  await db.exec('alter table public.club_events add column brand_new text');
  assert.equal(await claim(await event({ brand_new: 'x' })), false);
  assert.equal(await claim(await event({ description: 'Bring a chair', ages: '21+', for_gender: 'female', all_day: false,
    more_places: ['Klinefelter Park'], end_at: '2026-12-06T03:00:00Z', friends_only: true })), true, 'an Event');
  const photo = `https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/event-images/${ME}/`;
  const post = `00000000-0000-0000-0000-${String(n + 1).padStart(12, '0')}`;
  await posted({ kind: 'post', title: 'Snow on the lilacs', location: 'Millstream Park', image_url: `${photo}${post}.jpg`,
                 image_aspect: 1.25, more_photos: [`${photo}${post}-2.jpg`], tagged: [PAL] });
  assert.equal(await claim(post), true, 'a post');
  await db.exec('alter table public.club_events drop column brand_new');
});

test('a friends-only post\'s poster reaches their friend, never a stranger or someone signed out', async () => {
  const id = await posted({ kind: 'post', title: 'Snow on the lilacs', friends_only: true, status: 'approved' });
  const host = async (who, post = id) =>
    (await as(who, 'select card from private.event_cards($1)', [[post]])).map((r) => r.card.host?.target_id);
  assert.deepEqual(await host(PAL), [ME]);
  assert.deepEqual(await host(YOU), [], 'no card at all');
  assert.deepEqual(await host(null), []);
  const open = await posted({ kind: 'post', title: 'Snow on the lilacs', status: 'approved' });
  assert.deepEqual(await host(YOU, open), [ME], 'a post for everyone still names its poster');
});
