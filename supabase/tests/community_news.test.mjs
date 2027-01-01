// Community shows every local news story (supabase/migrations/*_community_shows_local_news.sql, BP app friends 34): what
// goes on the tab, for how long, and that a Community-only story never reaches the Town feed or any other read of News.
// Run in PGlite: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const as = signedIn(db);
const SAM = '00000000-0000-0000-0000-0000000000d1';
const ANN = '00000000-0000-0000-0000-0000000000d2';
await people(db, SAM, ANN);
await db.query(`insert into public.town_profiles (user_id, display_name) values ($1, 'Sam'), ($2, 'Ann')
                on conflict (user_id) do update set display_name = excluded.display_name`, [SAM, ANN]);
await db.query(`insert into public.teams (id, name, short_name, local) values ('sartell', 'Sartell', 'Sartell', true)`);

const NOW = '2027-01-10T18:00:00Z';
const ago = (days) => new Date(Date.parse(NOW) - days * 86_400_000).toISOString();
let n = 0;
/** A News up `days` ago; `status` and the rest as given. */
async function story(title, { days = 1, ...more } = {}) {
  const row = { id: `00000000-0000-0000-0001-${String(++n).padStart(12, '0')}`, title, blurb: 'In short.', category: 'announcement',
    source_name: 'WJON', source_url: `https://wjon.com/${n}/`, status: 'published', newsroom: true, importance: 3,
    created_at: ago(days), published_at: ago(days), ...more };
  const keys = Object.keys(row);
  await db.query(`insert into public.board_items (${keys}) values (${keys.map((_, i) => `$${i + 1}`)})`, Object.values(row));
  return row.id;
}
const community = async (who = null, at = NOW) =>
  (await as(who, 'select news from public.get_community_stories($1)', [at])).map((r) => r.news);
const has = async (id, who, at) => (await community(who, at)).some((s) => s.id === id);

test('a Community-only story is on Community and in no other read of News', async () => {
  const { rows: [{ id: place }] } = await db.query(`insert into public.places (lat, lon, family, name, entry_id)
    values (45.5, -94.3, 'business', 'WJON', 'wjon') returning id`);
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id) values ($1, 'place', $2)`, [SAM, place]);
  const more = { place_entry_id: 'wjon', interests: ['news'], importance: 5, must_know: true };
  const only = await story('Two run for Sartell mayor', { ...more, status: 'community', town: 'Sartell' });
  const everywhere = await story('Tax levy up 9.9 percent', more);
  for (const who of [null, SAM]) {
    assert.ok(await has(only, who) && await has(everywhere, who), 'both are on Community');
    const reads = {
      feed: await as(who, 'select id from public.get_town_feed($1, true)', [NOW]),
      later: await as(who, 'select id from public.get_town_feed($1, true, true)', [NOW]),
      following: await as(who, 'select id from public.get_following_news($1)', [NOW]),
      more: await as(who, 'select id from public.get_town_more(p_now => $1)', [NOW]),
    };
    for (const [read, rows] of Object.entries(reads)) assert.ok(!rows.some((r) => r.id === only), `${read} leaves it out`);
    assert.ok(reads.feed.some((r) => r.id === everywhere), 'the Town feed has the other');
  }
  const card = (await community()).find((s) => s.id === only);
  assert.equal(card.poster.town, 'Sartell', "its card names its town, as Area news's does");
});

test('the tab takes the Newsrooms\' News and a school closing, not a shop\'s, a game story or one still waiting', async () => {
  const city = await story('Online payments down', { source_name: 'City of St. Joseph' });
  const shop = await story('Fall arrivals', { source_name: 'White Peony', newsroom: false, category: 'business' });
  const game = await story('Sartell tops Tech in OT', { category: 'school', team_ids: ['sartell'], town: 'Sartell' });
  const waiting = await story('Data center pause', { status: 'staging', town: 'St. Cloud', published_at: null });
  const out = await story('Taken out', { status: 'archived' });
  const dayOff = await story('No School: Staff Development', { source_name: 'Kennedy', newsroom: false, category: 'school' });
  const closing = await story('No school today', { source_name: 'District 742', newsroom: false, category: 'school' });
  await db.query(`insert into private.school_closings (day, district, kind, title, words, url, news_id, read_at)
                  values ('2027-01-09', '742', 'closed', 'No school today', 'Closed', 'https://x', $1, $2)`, [closing, NOW]);
  const ids = new Set((await community()).map((s) => s.id));
  assert.deepEqual([city, shop, game, waiting, out, dayOff, closing].map((id) => ids.has(id)), [true, false, false, false, false, false, true]);
});

test('local news leaves after 7 days, a Community story after 90, and a story on both lists shows once', async () => {
  const news = await story('Highway study', { status: 'community', days: 6 });
  const kept = await story('Feeney wins the Gagliardi', { days: 6 });
  await db.query('insert into public.community_stories (news_id) values ($1)', [kept]);
  assert.equal((await community()).filter((s) => s.id === kept).length, 1);
  assert.ok(await has(news));
  const later = new Date(Date.parse(NOW) + 2 * 86_400_000).toISOString();
  assert.deepEqual([await has(news, null, later), await has(kept, null, later)], [false, true]);
  const card = (id, list) => list.find((s) => s.id === id);
  const list = await community();
  assert.equal(Date.parse(card(news, list).leaves_at), Date.parse(ago(-1)), 'its card says its own last day');
  assert.equal(Date.parse(card(kept, list).leaves_at), Date.parse(ago(-84)));
  const times = list.map((s) => Date.parse(s.created_at));
  assert.deepEqual(times, [...times].sort((a, b) => b - a), 'newest first by the time the card says');
});

test('a mute, a Not interested, a heart and a comment work on a Community-only story', async () => {
  const id = await story('New trail opens', { status: 'community', source_name: 'KNSI' });
  await as(SAM, 'insert into public.news_likes (user_id, item_id) values ($1, $2)', [SAM, id]);
  assert.equal((await community(SAM)).find((s) => s.id === id).hearted, true);
  const [liked] = (await as(SAM, 'select news from public.get_my_likes($1, $2)', [NOW.slice(0, 10), NOW])).filter((r) => r.news?.id === id);
  assert.ok(liked, 'it is in Liked');

  const comment = '00000000-0000-0000-0002-000000000001';
  await as(SAM, `insert into public.event_comments (id, news_id, user_id, body) values ($1, $2, $3, 'Lovely')`, [comment, id, SAM]);
  const claimed = await as('service', 'select public.claim_comment($1, $2) as r', [comment, SAM]);
  assert.equal(claimed[0].r, 'claimed');
  await db.query(`update public.event_comments set status = 'shown' where id = $1`, [comment]);
  assert.equal((await as(ANN, 'select id from public.event_comments where id = $1', [comment])).length, 1, 'a neighbour reads it');
  assert.equal((await community(ANN)).find((s) => s.id === id).poster.comments, 1);
  await as(ANN, `select public.report_comment($1, 'scam')`, [comment]);

  await as(ANN, 'select public.set_not_interested($1, true)', [id]);
  assert.equal(await has(id, ANN), false);
  await as(SAM, 'select public.mute_host($1)', [id]);
  assert.equal(await has(id, SAM), false);
});

test('the writer\'s story goes up as sent; one read again for everyone moves to the Town feed', async () => {
  const item = { title: 'Three file for county board', blurb: null, category: 'announcement', source_name: 'KNSI', source_url: 'https://knsiradio.com/a/',
    tier: 2, status: 'community', newsroom: true, town: 'Stearns County' };
  const apply = (...news) => db.query('select public.apply_judged($1, $2, $3, $4)', ['[]', '[]', '[]', JSON.stringify(news)]);
  const row = async () => (await db.query('select status, published_at from public.board_items where title = $1', [item.title])).rows[0];
  await apply(item);
  assert.equal((await row()).status, 'community');
  assert.ok((await row()).published_at, 'it has the time it went up');
  await apply({ ...item, status: 'staging' });
  assert.equal((await row()).status, 'community', 'an unseen copy never takes it down');
  await apply({ ...item, status: 'published' });
  assert.equal((await row()).status, 'published');
  await apply(item);
  assert.equal((await row()).status, 'published', 'nor a Community-only copy one in the Town feed');
});

test('a judge takes a Community-only story out as any News', async () => {
  const id = await story('Snow totals are in', { status: 'community' });
  const [{ r }] = await as('service', 'select public.feed_judge($1) as r', [JSON.stringify({ news_id: id, title: 'Snow', read_as: 'live news', outcome: 'taken out', why: 'over' })]);
  assert.equal(r, 'taken out');
  assert.equal(await has(id), false);
});

// A live warning (BP app friends 35): the weather function sends the alerts on now to save_warnings every 15 minutes.
const FOG = { event: 'Dense Fog Advisory', title: 'Dense fog advisory', area: 'Stearns County',
  words: 'Visibility one quarter mile or less in dense fog. If driving, slow down.', ends: '2027-01-10T19:00:00Z',
  url: 'https://forecast.weather.gov/showsigwx.php?warnzone=MNZ049&warncounty=MNC145' };
const warn = (alerts, at = NOW) =>
  as('service', 'select public.save_warnings($1, $2, $3) as r', ['st-joseph-mn', JSON.stringify(alerts), at]).then((r) => r[0].r);
const mins = (m) => new Date(Date.parse(NOW) + m * 60_000).toISOString();

test('a warning sits on top of Community until it ends, changed in place while it stays on, in no other read', async () => {
  await story('Older news', { days: 0.5 });
  assert.deepEqual(await warn([FOG]), { new: 1, on: 0, ended: 0 });
  const [first] = await community(SAM);
  assert.equal(first.title, 'Dense fog advisory');
  assert.equal(first.kind, 'news', 'an app from before it draws it as a News card');
  assert.deepEqual(first.warning, { area: 'Stearns County', ends_at: '2027-01-10T19:00:00+00:00' });
  assert.equal(first.source_url, FOG.url);
  const id = first.id;

  await as(SAM, 'insert into public.news_likes (user_id, item_id) values ($1, $2)', [SAM, id]);
  await as(SAM, `insert into public.event_comments (id, news_id, user_id, body) values ('00000000-0000-0000-0002-0000000000f1', $1, $2, 'Slow going')`, [id, SAM]);
  assert.deepEqual(await warn([{ ...FOG, ends: '2027-01-10T20:00:00Z', words: 'Now a half mile.' }], mins(15)), { new: 0, on: 1, ended: 0 });
  const kept = (await community(SAM, mins(15)))[0];
  assert.deepEqual([kept.id, kept.description, kept.hearted, kept.warning.ends_at], [id, 'Now a half mile.', true, '2027-01-10T20:00:00+00:00'],
                   'the same row, its heart kept');

  for (const who of [null, SAM]) {
    const reads = {
      feed: await as(who, 'select id from public.get_town_feed($1, true)', [NOW]),
      later: await as(who, 'select id from public.get_town_feed($1, true, true)', [NOW]),
      following: await as(who, 'select id from public.get_following_news($1)', [NOW]),
      more: await as(who, 'select id from public.get_town_more(p_now => $1)', [NOW]),
    };
    for (const [read, rows] of Object.entries(reads)) assert.ok(!rows.some((r) => r.id === id), `${read} leaves it out`);
  }
  assert.equal((await as(SAM, 'select * from public.get_my_mentions()')).length, 0, 'the bell has nothing of it');
  assert.equal((await as(SAM, 'select * from public.get_my_changes($1)', [NOW])).length, 0);

  assert.equal(await has(id, SAM, '2027-01-10T20:01:00Z'), false, 'it leaves at its end with no read');
  assert.deepEqual(await warn([], mins(30)), { new: 0, on: 0, ended: 1 });
  assert.equal(await has(id, SAM, mins(31)), false, 'gone from the list: over now');
  const again = await warn([FOG], mins(60));
  assert.equal(again.new, 1, 'the same event on again later is a new card');
  assert.notEqual((await community(null, mins(61)))[0].id, id);
  await warn([], mins(90));
});

test('warnings come soonest to end first; one with no end stays while the reads see it; a mute never hides one', async () => {
  const T = '2027-01-10T16:00:00Z';
  await warn([{ ...FOG, ends: '2027-01-11T02:00:00Z' }, { ...FOG, event: 'Wind Chill Warning', title: 'Wind chill warning', ends: '2027-01-10T22:00:00Z' },
              { ...FOG, event: 'Shelter In Place Warning', title: 'Shelter in place warning', ends: null }], T);
  assert.deepEqual((await community(null, T)).slice(0, 3).map((s) => s.title), ['Shelter in place warning', 'Wind chill warning', 'Dense fog advisory']);
  assert.equal((await community(null, T)).find((s) => s.title === 'Shelter in place warning').warning.ends_at, null, 'its card says no end');
  const later = (m) => new Date(Date.parse(T) + m * 60_000).toISOString();
  assert.equal((await community(null, later(29))).some((s) => s.title === 'Shelter in place warning'), true);
  assert.equal((await community(null, later(31))).some((s) => s.title === 'Shelter in place warning'), false,
               'no read for 30 minutes: it goes');
  const fog = (await community(ANN, T)).find((s) => s.title === 'Dense fog advisory').id;
  await as(ANN, 'select public.mute_host($1)', [fog]);
  assert.equal(await has(fog, ANN, T), true, 'muting the Weather Service never hides a warning');
  await assert.rejects(as(SAM, 'select public.save_warnings($1, $2)', ['st-joseph-mn', '[]']), /permission denied/);
  await warn([], later(5));
});
