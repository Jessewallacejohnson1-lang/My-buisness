// The graph page's one read (supabase/migrations/*_feed_graph.sql, BP app feed-learns 07; *_graph_town_kept.sql, 20): the admin's own keys and
// cards with the Feed's guess and whether he touched each, and everyone only in Town totals. Run: `npm test` here.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';

const db = await realDatabase();
const [ME, ANNA, BEN] = ['7a', '7b', '7c'].map((x) => `00000000-0000-0000-0000-0000000000${x}`);
await people(db, ME, ANNA, BEN);
// Last week's Monday, Town time: the Town's rates are read at now(), so the story sits in the last 60 days.
const { rows: [{ week }] } = await db.query(
  `select to_char(date_trunc('week', (now() at time zone 'America/Chicago')::date - 7), 'YYYY-MM-DD') as week`);
// A Town time `days` (may be negative or a fraction) from that Monday's midnight.
const at = (days) => `((('${week}'::timestamp + interval '${days * 24} hours')) at time zone 'America/Chicago')`;

async function card(title, tags) {
  const { rows: [{ id }] } = await db.query(
    `insert into public.club_events (title, status, source_name, importance) values ($1, 'approved', $1, 3) returning id`,
    [title]);
  await db.query(`insert into private.card_tags (event_id, words) values ($1, $2)`, [id, tags]);
  return id;
}
async function did(who, action, id, days) {
  await db.query(`insert into public.feed_actions (user_id, item_id, action, at) values ($1, $2, $3, ${at(days)})`,
    [who, id, action]);
}

// Before the week, I opened four poetry readings. In the week I see a new poetry night and open it the next day, a
// jazz night I leave, and a reading I opened before the week (not new: left out). Anna sees the jazz night and goes.
const readings = [];
for (let i = 0; i < 4; i++) readings.push(await card(`Reading ${i}`, ['poetry']));
for (const id of readings) await did(ME, 'open', id, -3);
const POETRY = await card('Poetry night', ['poetry']);
const JAZZ = await card('Jazz night', ['jazz']);
await did(ME, 'view', POETRY, 1);
await did(ME, 'open', POETRY, 2);
await did(ME, 'view', JAZZ, 1);
await did(ME, 'view', readings[0], 1);
await did(ANNA, 'view', JAZZ, 3);
await db.query(`insert into public.event_rsvps (event_id, user_id, created_at) values ($1, $2, ${at(3.1)})`, [JAZZ, ANNA]);
// The Town passes most cards: Anna saw 40 before the week and touched none.
for (let i = 0; i < 40; i++) await did(ANNA, 'view', await card(`Notice ${i}`, ['notice']), -2);
// A view the week after counts for nothing.
await did(ANNA, 'view', POETRY, 8);
// Ben's account is made in the week (feed-learns 31): he opens three readings on its Tuesday and sees another on its Thursday.
for (const id of readings.slice(1)) { await did(BEN, 'view', id, 1.4); await did(BEN, 'open', id, 1.5); }
await did(BEN, 'view', await card('Poetry slam', ['poetry']), 3.5);
await db.exec('refresh materialized view private.town_key_rates');
// The night's job keeps the week's Town totals (feed-learns 20); twice, as a week is kept again each night until it ends.
await db.query(`select private.keep_graph_week($1::date)`, [week]);
await db.query(`select private.keep_graph_week($1::date)`, [week]);

async function graph(who, admin) {
  const claims = JSON.stringify({ sub: who, ...(admin ? { app_metadata: { admin: true } } : {}) });
  await db.exec(`reset role; set request.jwt.claims = '${claims}'; set role authenticated`);
  const { rows: [{ g }] } = await db.query(`select public.feed_graph($1::date) as g`, [week]);
  await db.exec('reset role; reset request.jwt.claims');
  return g;
}

test("the admin's own cards: the guess on the day he first saw it and whether he touched it", async () => {
  const g = await graph(ME, true);
  assert.equal(g.week_start, week);
  const cards = Object.fromEntries(g.me.cards.map((c) => [c.title, c]));
  assert.deepEqual(Object.keys(cards).sort(), ['Jazz night', 'Poetry night'], 'a card touched before the week is not new');
  assert.deepEqual([cards['Poetry night'].touched, cards['Poetry night'].lifted, cards['Poetry night'].key],
    [true, true, 'poetry']);
  assert.deepEqual([cards['Jazz night'].touched, cards['Jazz night'].lifted], [false, false]);
  assert.ok(cards['Poetry night'].guess > cards['Jazz night'].guess, JSON.stringify(cards));
});

test('his keys: poetry is his best, from five cards touched (four before the week, one in it)', async () => {
  const { me: { keys } } = await graph(ME, true);
  const poetry = keys.find((k) => k.kind === 'tag' && k.name === 'poetry');
  assert.deepEqual([poetry.cards, poetry.touched], [5, 5]);
  assert.equal(keys[0].name, 'poetry');
  assert.ok(poetry.chance > poetry.town);
  // feed-learns 16: two people are too few for poetry's own Town line; it shows the Town's overall rate.
  assert.equal(poetry.few, true);
});

test('the Town: everyone in bands and weeks, nobody one by one', async () => {
  const g = await graph(ME, true);
  const total = g.town.bands.reduce((n, b) => n + b.cards, 0);
  const touched = g.town.bands.reduce((n, b) => n + b.touched, 0);
  assert.deepEqual([total, touched], [7, 5], "my two, Anna's jazz night and Ben's four");
  const last = g.town.weeks.at(-1);
  assert.equal(g.town.weeks.length, 8);
  assert.deepEqual([last.day, last.lifted, last.lifted_touched, last.other, last.other_touched], [week, 2, 1, 5, 4],
                   "my poetry night, and Ben's slam: lifted by what he opened earlier that week");
  assert.ok(!JSON.stringify(g).includes(ANNA), 'no one else is named');
});

test('the kept Town totals hold no person', async () => {
  const { rows } = await db.query(`select column_name from information_schema.columns
    where table_schema = 'private' and table_name = 'graph_town' order by ordinal_position`);
  assert.deepEqual(rows.map((r) => r.column_name), ['week', 'band', 'lifted', 'cards', 'touched', 'kept_at']);
  await db.exec('set role authenticated');
  await assert.rejects(db.query(`select * from private.graph_town`), /permission denied/);
  await db.exec('reset role');
});

test('nobody but the admin gets anything, and the public role cannot call it', async () => {
  assert.equal(await graph(ANNA, false), null);
  await db.exec('set role anon');
  await assert.rejects(db.query(`select public.feed_graph()`), /permission denied/);
  await db.exec('reset role');
});
