// A game's card says whether it is a Big game (supabase/event_cards.sql, BP app game-card 48): importance 4 or 5 keeps
// the split card in the Town feed, every other game is a small row. PGlite: `npm install && npm test` here.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';
import { townDay } from './town_day.mjs';

const db = await realDatabase();
await db.exec(`
  insert into public.teams (id, name, short_name, local) values
    ('apollo', 'Apollo', 'Apollo', true), ('tech', 'Tech', 'Tech', true)
  on conflict (id) do nothing;
`);

test('a game says Big at importance 4 or 5, and not below or with none', async () => {
  const ids = (await db.query(`insert into public.club_events (status, title, sport, team_ids, event_date, start_time, importance)
    select 'approved', 'G' || coalesce(i::text, 'none'), 'Boys Hockey', array['apollo', 'tech'], $1, '7 PM', i
    from unnest(array[5, 4, 3, 1, null]::int[]) i returning id, title`, [townDay(2)])).rows;
  const cards = (await db.query('select id, card from private.event_cards($1)', [ids.map((r) => r.id)])).rows;
  const big = Object.fromEntries(cards.map((c) => [c.card.title, c.card.game.big]));
  assert.deepEqual(big, { G5: true, G4: true, G3: false, G1: false, Gnone: false });
});

test('an Event that is no game has no game, so nothing to say', async () => {
  const id = (await db.query(`insert into public.club_events (status, title, event_date, start_time, importance)
    values ('approved', 'Concert', $1, '7 PM', 5) returning id`, [townDay(2)])).rows[0].id;
  const card = (await db.query('select card from private.event_cards($1)', [[id]])).rows[0].card;
  assert.equal(card.game, null);
});

test("a game's venue is never its host; any other Event's still is (watch-every-place 83)", async () => {
  await db.exec(`insert into public.places (id, name, lat, lon, family, primary_type, entry_id) values
    ('00000000-0000-0000-0000-000000000083', 'Lent Gym', 45.56, -94.32, 'business', 'gym', 'lent-gym')`);
  // Both by a source with no page here, at one venue, their Location blank: it still names the venue's place.
  const ids = (await db.query(`insert into public.club_events (status, title, source_name, place_entry_id, sport, team_ids, event_date, start_time, lat, lng)
    select 'approved', t, 'Nowhere High School', 'lent-gym', s, case when s is not null then array['apollo', 'tech'] end, $1, '7 PM', 45.56, -94.32
    from (values ('Game', 'Boys Hockey'), ('Concert', null)) v(t, s) returning id`, [townDay(2)])).rows;
  const cards = (await db.query('select card from private.event_cards($1)', [ids.map((r) => r.id)])).rows.map((r) => r.card);
  const by = Object.fromEntries(cards.map((c) => [c.title, [c.host?.name ?? null, c.location]]));
  assert.deepEqual(by, { Game: [null, 'Lent Gym'], Concert: ['Lent Gym', 'Lent Gym'] });
});
