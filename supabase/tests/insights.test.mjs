// Fixed stories for a Place's Insights (supabase/migrations/*_insights.sql; BP app docs/plans/business-accounts,
// ticket 11): only the account that runs the Place reads them; they count views, people, hearts, comments, Going,
// shares, opens, page visits and taps for its own Events and News, never who; the audience waits for 100 followers.
// Run: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const as = signedIn(db);
const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const [OWNER, STRANGER, WAITER, ANNA, BEN] = [1, 2, 3, 4, 5].map(id);
const [CAFE, OTHER, FEST, FAIR, STORY, ELSEWHERE, HIDDEN] = [10, 11, 12, 20, 21, 22, 23].map(id);
const ENTRY = 'own-cafe';
await people(db, OWNER, STRANGER, WAITER, ANNA, BEN);
await db.query(`insert into public.town_profiles (user_id, display_name, birthday, gender)
                select unnest($1::uuid[]), unnest(array['Pat', 'Sam', 'Wes', 'Anna', 'Ben']),
                       unnest(array[null, null, null, '1990-03-01', '2001-06-01']::date[]),
                       unnest(array[null, null, null, 'female', 'male'])`, [[OWNER, STRANGER, WAITER, ANNA, BEN]]);
await db.query(`insert into public.places (id, name, lat, lon, family, primary_type, entry_id) values
                ($1, 'Own Cafe', 45.56, -94.32, 'business', 'cafe', $3), ($2, 'Other', 45.56, -94.32, 'business', 'cafe', 'other')`,
  [CAFE, OTHER, ENTRY]);
await db.query(`insert into public.town_pages (id, town, slug, name, kind, source_name, organizer)
                values ($1, 'st-joseph-mn', 'fest', 'Fest', 'Arts festival', 'Fest', true)`, [FEST]);
await db.query(`insert into public.place_claims (user_id, kind, target, state, proof) values ($1, 'place', $2, 'linked', 'jesse')`,
  [OWNER, ENTRY]);
await db.query(`insert into public.place_claims (user_id, kind, target, state) values ($1, 'place', $2, 'waiting')`,
  [WAITER, 'other']);
await db.query(`insert into public.club_events (id, title, kind, status, place_entry_id, event_date) values
                ($1, 'Music Bingo', 'event', 'approved', $4, current_date),
                ($2, 'Not ours', 'event', 'approved', 'other', current_date),
                ($3, 'Still pending', 'event', 'pending', $4, current_date)`, [FAIR, ELSEWHERE, HIDDEN, ENTRY]);
await db.query(`insert into public.board_items (id, title, category, status, place_entry_id, source_name)
                values ($1, 'New menu', 'business', 'published', $2, 'Own Cafe')`, [STORY, ENTRY]);

// Yesterday at noon, Town time: inside every period, and its by-day line is the last one.
const Y = `(date_trunc('day', now() at time zone 'America/Chicago') - interval '12 hours') at time zone 'America/Chicago'`;
await db.exec(`
  insert into public.feed_actions (user_id, item_id, action, at) values
    ('${ANNA}', '${FAIR}', 'view', ${Y}), ('${BEN}', '${FAIR}', 'view', ${Y}), ('${ANNA}', '${FAIR}', 'share', ${Y}),
    ('${ANNA}', '${FAIR}', 'open', ${Y}), ('${ANNA}', '${ELSEWHERE}', 'view', ${Y}), ('${ANNA}', '${HIDDEN}', 'view', ${Y});
  insert into public.news_views (user_id, item_id, at) values ('${BEN}', '${STORY}', ${Y});
  insert into public.event_likes (user_id, event_id, created_at) values ('${ANNA}', '${FAIR}', ${Y});
  insert into public.event_rsvps (user_id, event_id, created_at) values ('${BEN}', '${FAIR}', ${Y});
  insert into public.insight_actions (user_id, target_type, target_id, action, at) values
    ('${ANNA}', 'place', '${CAFE}', 'open', ${Y}), ('${BEN}', 'place', '${CAFE}', 'open', ${Y}),
    ('${ANNA}', 'place', '${CAFE}', 'directions', ${Y}), ('${ANNA}', 'place', '${CAFE}', 'website', ${Y}),
    ('${BEN}', 'event', '${FAIR}', 'seen', ${Y});
  insert into public.town_follows (follower_id, target_type, target_id) values ('${ANNA}', 'place', '${CAFE}');`);
await db.exec(`update public.follow_log set at = ${Y}`);

const read = async (who, args = { p_place: ENTRY }, days = 30) => (await as(who,
  'select public.insights($1, $2, $3) as j', [args.p_place ?? null, args.p_page ?? null, days]))[0].j;

test("only the account that runs the Place reads its Insights", async () => {
  assert.ok(await read(OWNER));
  await assert.rejects(read(STRANGER), /insights_not_yours/, 'someone else');
  await assert.rejects(read(WAITER, { p_place: 'other' }), /insights_not_yours/, 'a Claim still waiting');
  await assert.rejects(read(null), /permission denied/, 'signed out');
  await assert.rejects(read(OWNER, { p_place: 'nowhere' }), /insights_no_page/, 'a Place that is not there');
  await assert.rejects(read(OWNER, { p_page: FEST }), /insights_not_yours/, "an Organizer's page it doesn't run");
  await assert.rejects(read(OWNER, {}), /insights_bad_ask/, 'neither a Place nor a page');
  await assert.rejects(read(OWNER, { p_place: ENTRY }, 14), /insights_bad_ask/, 'only 7, 30 or 90 days');
});

test("it counts the Place's own shown Events and News, and nothing else", async () => {
  const j = await read(OWNER);
  assert.deepEqual(
    Object.fromEntries(['views', 'people', 'event_views', 'news_views', 'interactions', 'engaged', 'hearts', 'shares',
                        'going', 'comments', 'net_followers', 'page_visits', 'link_taps', 'directions'].map((k) => [k, j.now[k]])),
    { views: 4, people: 2, event_views: 3, news_views: 1, interactions: 3, engaged: 2, hearts: 1, shares: 1, going: 1,
      comments: 0, net_followers: 1, page_visits: 2, link_taps: 1, directions: 1 },
    'two feed views and one seen card of the Event, one News view; a pending or another Place\'s item never counts');
  assert.equal(j.followers, 1);
  assert.deepEqual(j.items.map((i) => [i.title, i.views, i.hearts, i.going, i.shares, i.opens]),
    [['Music Bingo', 3, 1, 1, 1, 1], ['New menu', 1, 0, 0, 0, 0]]);
  assert.equal(j.by_day.length, 30);
  assert.equal(j.by_day.at(-1).views, 4, "yesterday's line holds them");
  assert.equal(j.by_day.slice(0, -1).reduce((s, d) => s + d.views, 0), 0);
  for (const days of [7, 30, 90]) assert.equal((await read(OWNER, undefined, days)).by_day.length, days, `${days} whole days, a clock change between`);
});

test('nothing in it names a person', async () => {
  const text = JSON.stringify(await read(OWNER));
  for (const who of [ANNA, BEN]) assert.ok(!text.includes(who));
  assert.ok(!/Anna|Ben/.test(text));
});

test('the period before waits until it was all counted (from Dec 6, 2026)', async () => {
  for (const days of [7, 30, 90]) {
    const j = await read(OWNER, undefined, days);
    const before = new Date(j.start); before.setDate(before.getDate() - days);
    const counted = before >= new Date('2026-12-06');
    assert.equal(j.before !== null, counted, `${days} days`);
    assert.equal(j.before_by_day !== null, counted);
  }
});

test('the audience waits for 100 followers', async () => {
  assert.equal((await read(OWNER)).audience, null, 'one follower could be pointed at');
  const many = Array.from({ length: 100 }, (_, i) => id(1000 + i));
  await people(db, ...many);
  await db.query(`insert into public.town_profiles (user_id, display_name, birthday)
                  select u, 'N', date '2000-01-01' from unnest($1::uuid[]) u`, [many]);
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id)
                  select u, 'place', $2 from unnest($1::uuid[]) u`, [many, CAFE]);
  const j = await read(OWNER);
  assert.equal(j.followers, 101);
  assert.equal(j.audience.ages.length, 7);
  assert.equal(j.audience.ages.reduce((a, b) => a + Number(b), 0) >= 99, true);
  assert.equal(j.audience.women, null, 'gender waits for 100 who gave one');
  assert.equal(j.audience.active_times.length, 8);
  // Anna follows and saw the Event yesterday: her views land on yesterday's weekday, Sunday first (ticket 20).
  const [{ dow }] = await db.query(`select extract(dow from ${Y} at time zone 'America/Chicago')::int as dow`).then((r) => r.rows);
  assert.equal(j.audience.active_days.length, 7);
  assert.equal(j.audience.active_days.reduce((a, b) => a + b, 0), j.audience.active_times.reduce((a, b) => a + b, 0));
  assert.ok(j.audience.active_days[dow] > 0, "yesterday's weekday holds them");
  assert.equal(j.audience.follows_by_day.length, 30);
});

test("the strip's one number is the 30-day read's people reached, for the same account only", async () => {
  const reach = async (who, args = { p_place: ENTRY }) => (await as(who,
    'select public.insights_reach($1, $2) as n', [args.p_place ?? null, args.p_page ?? null]))[0].n;
  assert.equal(await reach(OWNER), (await read(OWNER)).now.people);
  assert.equal(await reach(OWNER), 2);
  await assert.rejects(reach(STRANGER), /insights_not_yours/);
  await assert.rejects(reach(null), /permission denied/);
  await assert.rejects(reach(OWNER, {}), /insights_bad_ask/);
});
