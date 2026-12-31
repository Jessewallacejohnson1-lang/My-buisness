// The cloud routines' saves, as the account they really run as: the Watch key's role, `watch` (BP app
// loopholes 12). Its grants are only the scripts' own calls, so each save here runs as `watch` with
// nothing but what Supabase and the migrations give it, and the break-ins it must never manage are
// tried at the end. The other stories mostly write as the database owner: on 2026-10-25 interests_21's
// trigger, in schema private, refused every save for a day while they passed (BP app smooth-mornings
// 02). This one writes as the job does, so a grant, trigger or function the job can't use fails the
// push and names itself.
// Run: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';
import { townDay } from './town_day.mjs';

const db = await realDatabase();
// One call as PostgREST makes it with the Watch key, on plans made fresh: a plan the owner made
// keeps working for any role without its schema rights checked again. A refusal names the triggers
// in its context on the table the statement writes, or else the function it stopped in.
async function asJob(what, sql, params = []) {
  await db.exec(`discard plans; set role watch; set request.jwt.claims = '{"role": "watch"}'`);
  try {
    return (await db.query(sql, params)).rows;
  } catch (e) {
    await db.exec('reset role');
    const context = `${e.where ?? ''}\n${sql}`;
    const triggers = (await db.query(
      `select format('trigger %s on %s.%s (%s)', t.tgname, n.nspname, c.relname, t.tgfoid::regproc) as t
       from pg_trigger t join pg_class c on c.oid = t.tgrelid join pg_namespace n on n.oid = c.relnamespace
       where not t.tgisinternal and $1 like '%' || t.tgfoid::regproc || '(%'
         and $1 like '%' || n.nspname || '.' || c.relname || ' %'`,
      [context])).rows.map((r) => r.t);
    const stopped = (e.where ?? '').split('\n')[0];
    assert.fail(`${what}, as watch: ${e.message}${triggers.length ? `\n  in ${triggers.join('\n  in ')}`
                                                                          : stopped ? `\n  at ${stopped}` : ''}`);
  } finally {
    await db.exec('reset role; reset request.jwt.claims');
  }
}

const day = townDay;
const uid = 'mshsl:153:rocori|sartell:1';
const game = (date, more = {}) => ({ plan: 2, status: 'approved', title: 'Sartell Volleyball vs ROCORI', event_date: date,
  start_time: '7 PM', end_at: null, all_day: false, location: 'ROCORI High School, Cold Spring', description: null,
  source_name: 'ROCORI High School', source_url: 'https://rocori.sharpschool.net/athletics', source_uid: uid,
  category: 'sports_leagues', shows_from: day(-14), place_entry_id: 'rocori-high-school', sport: 'Volleyball',
  team_ids: ['rocori', 'sartell'], team_names: ['ROCORI', 'Sartell'], occasion: 'Senior Night', ...more });
const news = { title: 'Flight Friday', blurb: 'Four scoops for $5 on Fridays.', category: 'business',
  source_name: 'The Wandering Cow', source_url: 'https://www.instagram.com/p/x/', tier: 1, status: 'published',
  starts_at: null, interests: ['breweries'], place_entry_id: 'cow-wandering' };
// write_judged.payloads' six lists.
const apply = (events, mentions, news, cancelled = [], restored = []) => asJob('apply_judged',
  'select public.apply_judged($1, $2, $3, $4, $5, $6) as r',
  [events, mentions, [], news, cancelled, restored].map((l) => JSON.stringify(l))).then((rows) => rows[0].r);

test('prepare and write: the registry sync, the listed events, apply_judged and the fingerprints', async () => {
  const page = { entry_id: 'rocori-high-school', url: 'https://rocori.sharpschool.net/athletics', town: 'st-joseph-mn',
    name: 'ROCORI High School', status: 'active', kind: null, method: 'fetch', trust: 'official', place_id: null, extra: {} };
  const sync = `insert into public.sources (entry_id, url, town, name, status, kind, method, trust, place_id, extra)
    select entry_id, url, town, name, status, kind, method, trust, place_id, extra
    from jsonb_populate_recordset(null::public.sources, $1)
    on conflict (entry_id, url) do update set town = excluded.town, name = excluded.name, status = excluded.status,
      kind = excluded.kind, method = excluded.method, trust = excluded.trust, place_id = excluded.place_id,
      extra = excluded.extra`;
  await asJob('prepare: sources sync', sync, [JSON.stringify([page])]);
  await asJob('prepare: sources state', `select entry_id, url, last_hash, last_checked_at, last_error, failing_since,
    failing_reads, set_aside_at from public.sources`);
  // A failing page: since when, then set aside (smooth-mornings 04); a good read clears both; the sync
  // clears a page no longer watched.
  const check = (fields, params) => asJob('prepare: sources check', `update public.sources set last_checked_at = now(),
    ${fields} where entry_id = $1 and url = $2`, [page.entry_id, page.url, ...params]);
  await check('last_error = $3, failing_since = now(), failing_reads = 1', ['HTTP Error 500']);
  await check('last_error = $3, failing_reads = 3, set_aside_at = now()', ['HTTP Error 500']);
  await check('last_error = null, failing_since = null, failing_reads = 0, set_aside_at = null', []);
  await asJob('prepare: clear a page no longer watched', `update public.sources set last_error = null,
    failing_since = null, failing_reads = 0, set_aside_at = null where entry_id = $1 and url = $2`,
    ['old-page', 'https://old.example/']);
  // A failing reader's own memory (smooth-mornings 21): the ones failing, then set and cleared.
  await asJob('prepare: failing readers', 'select entry_id, url from public.sources where reader_failing_since is not null');
  await asJob('prepare: a reader failing', `update public.sources set reader_failing_since = now()
    where entry_id = $1 and url = $2`, [page.entry_id, page.url]);
  await asJob('prepare: a reader back', `update public.sources set reader_failing_since = null
    where entry_id = $1 and url = $2`, [page.entry_id, page.url]);
  await asJob('listed_for_writer', 'select public.listed_for_writer()');

  const first = await apply([game(day(7))], [{ event_source_name: 'ROCORI High School', event_source_uid: uid,
    source_name: 'Sartell High School', source_url: 'https://sartell.k12.mn.us/athletics', source_uid: 's1',
    trust: 'official', sure: true }], [news]);
  // The counts it always gave, and which items it added (smooth-mornings 05): the game and the News.
  assert.deepEqual([first.events, first.mentions, first.news, first.added], [1, 1, 1, { events: [0], news: [0] }]);
  const [{ id }] = await asJob('read back', 'select id from public.club_events');
  // A social mention keeps the host's own words, newest read wins (morning.py save_host_words), and the time-slot step
  // reads them in place of the page it never fetches (event_parts.py, BP app event-schedule 01).
  const words = (text) => asJob('save: the host\'s words on its mention',
    'update public.event_mentions set host_words = $2 where source_url = $1 returning event_id',
    ['https://sartell.k12.mn.us/athletics', text]);
  assert.deepEqual(await words('Santa arrives 4:30 PM'), [{ event_id: id }]);
  await words('Santa arrives 4:30 PM, tree lighting 7 PM');
  assert.deepEqual(await asJob('parts: the mentions and their words',
    'select source_url, host_words from public.event_mentions where event_id in ($1)', [id]),
    [{ source_url: 'https://sartell.k12.mn.us/athletics', host_words: 'Santa arrives 4:30 PM, tree lighting 7 PM' }]);
  // The next morning it moved a day and its schedule dropped it, then another school listed it again. The
  // same News came back: written over the one there, not added (a reworded repeat the plan leaves out).
  const next = await apply([game(day(8), { description: 'Senior night: the Storm honors its seniors before the game.' })],
    [], [{ ...news, blurb: 'Four scoops for $5 every Friday.' }]);
  assert.deepEqual([next.events, next.news, next.added], [1, 1, { events: [], news: [] }]);
  assert.equal((await apply([], [], [], [id])).cancelled, 1);
  assert.equal((await apply([], [], [], [], [id])).restored, 1);
  await asJob('write: fingerprints', `update public.sources set last_hash = $3, last_changed_at = now()
    where entry_id = $1 and url = $2`, [page.entry_id, page.url, 'f00d']);

  assert.deepEqual(await asJob('read back', `select event_date::text as day, category, moved_at is not null as moved,
    cancelled_at is null as listed from public.club_events`), [{ day: day(8), category: 'watch_sports', moved: true, listed: true }]);
});

test('tag, describe and standouts write onto the Event', async () => {
  const { rows: [{ id }] } = await db.query(`insert into public.club_events (status, title, event_date, location,
    source_name, source_uid) values ('approved', 'Haunted Hayride', $1, 'Hayloft Farm', 'Hayloft Farm', 'h1')
    returning id`, [day(8)]);
  await asJob('tag', `update public.club_events set interests = $2, what = $3, interests_tagged_at = now()
    where id = $1`, [id, ['outdoors', 'trails_hiking'], 'Hayride']);
  assert.deepEqual(await asJob('importance', `update public.club_events set importance = 4 where id = any($1) and importance is null
    returning importance`, [[id]]), [{ importance: 4 }]);
  assert.deepEqual(await asJob('importance again', `update public.club_events set importance = 1 where id = any($1) and importance is null
    returning importance`, [[id]]), [], 'a level it has is left alone');
  await asJob('card tags: the work', 'select public.tag_work()');
  await asJob('card tags', 'select public.save_card_tags($1, $2)', [
    JSON.stringify([{ word: 'hayride', first_by: 'card-tag.md', second_by: 'new-tag.md' }]),
    JSON.stringify([{ kind: 'event', id, words: ['hayride'] }])]);
  await asJob('describe', `update public.club_events set description = $2, price = $3, described_at = now(),
    about_written_at = now() where id = $1`,
              [id, 'A tractor-pulled ride through the haunted woods, with cider and a bonfire after. Dress warm.', '$15, kids $8']);
  await asJob('standouts: clear today', 'delete from public.daily_standouts where town = $1 and day = $2',
              ['st-joseph-mn', day(8)]);
  await asJob('standouts', `insert into public.daily_standouts (town, day, event_id, rank, why)
    select town, day, event_id, rank, why from jsonb_populate_recordset(null::public.daily_standouts, $1)`,
              [JSON.stringify([{ town: 'st-joseph-mn', day: day(8), event_id: id, rank: 1, why: 'The last hayride of the season.' }])]);
  assert.deepEqual(await asJob('read back', `select e.interests, e.importance, e.price, s.rank from public.club_events e
    join public.daily_standouts s on s.event_id = e.id`), [{ interests: ['outdoors'], importance: 4, price: '$15, kids $8', rank: 1 }]);
});

test('finish: the morning report is one row a morning, the last finish kept, and no one in the app reads it', async () => {
  // As PostgREST writes POST morning_reports?on_conflict=day with resolution=merge-duplicates.
  const save = (report) => asJob('finish: morning report', `insert into public.morning_reports (day, report, saved_at)
    values ($1, $2, now()) on conflict (day) do update set day = excluded.day, report = excluded.report,
    saved_at = excluded.saved_at`, [day(0), report]);
  await save('Morning watch, first finish');
  await save('Morning watch, finish run again');
  assert.deepEqual(await asJob('read back', 'select report from public.morning_reports'),
                   [{ report: 'Morning watch, finish run again' }]);
  // The report's game lines (game-card 22): refused on 2026-11-08 until watch could call it.
  assert.deepEqual(await asJob('finish: live_marks', 'select * from public.live_marks($1)',
                               ['{00000000-0000-0000-0000-000000000001}']),
                   [{ event_id: '00000000-0000-0000-0000-000000000001', sources: [], alerted_at: null, alert_why: null }]);
  for (const role of ['anon', 'authenticated']) {
    await db.exec(`set role ${role}`);
    await assert.rejects(db.query('select report from public.morning_reports'), /permission denied/, role);
    await db.exec('reset role');
  }
});

// BP app learning-loops 03: the Learned block's read also names every loop that ever ran (one with no run since says
// "did not run"), the runs of the last 7 days (the loops' share of the week), and every row still waiting for Jesse.
test("finish: the Learned block's read has every loop that ran, the week's runs and what still waits", async () => {
  await db.exec(`
    insert into private.learned (loop, kind, key, seen_at, quote, status, repeats, repeated_at, updated_at) values
      ('town_data', 'takeout', 'sjbp.org|not_event', now() - interval '9 days', 'Bingo is not an event', 'fixed', 1,
       now() - interval '1 hour', now() - interval '1 hour'),
      ('town_data', 'takeout', 'old|key', now() - interval '7 days', 'Fixed a week ago', 'fixed', 0, null, now() - interval '7 days'),
      ('town_data', 'reader_failed', 'firecrawl|410', now() - interval '10 days', 'Gone', 'stopped', 2, null, now() - interval '10 days'),
      ('agents', 'hook', 'stop|hook', now() - interval '4 days', 'Waits', 'waiting', 0, null, now() - interval '4 days');
    insert into private.learned_runs (loop, started_at, use_before, use_after) values
      ('town_data', now() - interval '2 hours', 40, 42), ('town_data', now() - interval '3 days', 30, 31),
      ('agents', now() - interval '20 days', 10, 11);`);
  const [{ l }] = await asJob('finish: learned_since', 'select public.learned_since($1) as l',
                              [new Date(Date.now() - 6 * 3600e3).toISOString()]);
  assert.deepEqual(l.learned.map((m) => [m.key, m.status, m.repeats, m.quote]), [['sjbp.org|not_event', 'fixed', 1, 'Bingo is not an event'],
                   ['firecrawl|410', 'stopped', 2, 'Gone'], ['stop|hook', 'waiting', 0, 'Waits']]);
  assert.deepEqual(l.runs.map((r) => [r.loop, r.use_before, r.use_after]), [['town_data', 40, 42], ['town_data', 30, 31]]);
  assert.deepEqual(l.loops, ['agents', 'town_data']);
  await db.exec('delete from private.learned; delete from private.learned_runs');
});

test('photos, map spots and hours: the photo, social and accounts routines and the finish', async () => {
  await db.query(`insert into public.places (entry_id, name, lat, lon, family) values ('hayloft', 'Hayloft Farm', 45.56, -94.32, 'food')`);
  const { rows: [{ id }] } = await db.query(`insert into public.club_events (status, title, event_date, location,
    source_name, source_uid, place_entry_id) values ('approved', 'Corn Maze Night', $1, 'Hayloft Farm', 'Hayloft Farm',
    'm1', 'hayloft') returning id`, [day(9)]);
  await asJob('reads: Events with their club, and Going and likes counts', `select e.id, c.name,
    (select count(*) from public.event_rsvps r where r.event_id = e.id) as going,
    (select count(*) from public.event_likes l where l.event_id = e.id) as likes
    from public.club_events e left join public.clubs c on c.id = e.club_id`);
  await asJob('reads: News', `select title, source_name, place_entry_id, source_url, status, created_at, published_at, starts_at, ends_on
    from public.board_items`);
  await asJob('reads: teams', 'select id, name, short_name, aliases from public.teams');
  await asJob('event_picture', 'select public.event_picture($1)', [id]);
  await asJob('photos: what each place has', 'select id, entry_id, position, url, source_url, credit, added_at, kind, status from public.place_photos');
  // Storage writes the file as the caller first (then as itself), so the row rule decides.
  await asJob('photos: the file', `insert into storage.objects (bucket_id, name) values ('places', 'st-joseph-mn/events/abc.webp')`);
  await asJob('photos: the row', `insert into public.place_photos (entry_id, town, url, source_url, kind, event_id, status,
    width, height, description, credit, proposed_by) values ('hayloft', 'st-joseph-mn', 'https://x/abc.webp',
    'https://hayloft.example/', 'event', $1, 'live', 1080, 1350, 'A corn maze at dusk', null, 'event photos')`, [id]);
  await asJob('photos: looked at', 'update public.club_events set photo_checked_at = now() where id = $1', [id]);
  // A second look (BP app watch-every-place 24): what each Event shows now, and its own pick retired for a better one.
  await asJob('photos: what an Event shows now', `select id, event_id, kind, url, proposed_by from public.place_photos
    where status = 'live' and event_id in ($1)`, [id]);
  const flyer = async (by) => (await asJob('photos: a flyer', `insert into public.place_photos (entry_id, town, url,
    source_url, kind, event_id, status, width, height, proposed_by) values ('hayloft', 'st-joseph-mn', 'https://x/flyer.webp',
    'https://hayloft.example/', 'flyer', $1, 'live', 1080, 1350, $2) returning id`, [id, by]))[0].id;
  const retire = async (row) => (await asJob('photos: its own pick retired for a better one',
    'select public.retire_pictures($1, $2, $3) as n', [[row], 'event photos', 'a better pick for the Event']))[0].n;
  const ours = await flyer('event photos');
  assert.equal(await retire(ours), 1, "the step's own pick");
  const kept = await flyer('Jesse');
  assert.equal(await retire(kept), 0, "a person's photo stays");
  await db.query('delete from public.place_photos where id = any($1)', [[ours, kept]]);
  // The photo judge (BP app event-photos 30): the picks no judge has seen, and a verdict saved. Down retires the step's
  // or the dig's own pick, never a person's.
  await asJob('photos: picks to judge', `select p.id, p.url, p.kind, p.source_url, e.title, e.event_date, e.location, e.description, e.status
    from public.place_photos p join public.club_events e on e.id = p.event_id
    where p.status = 'live' and p.judged is null and p.proposed_by in ('event photos', 'the dig') and p.position = 0`);
  const judge = async (row, verdict) => (await asJob('photos: a verdict saved',
    'select public.judge_photos($1, $2, $3) as n', [[row], verdict, 'Another event']))[0].n;
  const dug = await flyer('the dig');
  assert.equal(await judge(dug, 'down'), 1, "the dig's own pick");
  const mine = await flyer('Jesse');
  assert.equal(await judge(mine, 'down'), 0, "a person's photo stays");
  assert.deepEqual((await db.query(`select id, status, judged, retired_by, retired_why from public.place_photos
    where id = any($1) order by id`, [[dug, mine]])).rows,
    [{ id: dug, status: 'retired', judged: 'down', retired_by: 'the photo judge', retired_why: 'Another event' },
     { id: mine, status: 'live', judged: null, retired_by: null, retired_why: null }]);
  await db.query('delete from public.place_photos where id = any($1)', [[dug, mine]]);
  await asJob('photos: Events a post named since', `select m.source_name, m.source_url, m.first_seen, e.id, e.photo_checked_at
    from public.event_mentions m join public.club_events e on e.id = m.event_id
    where m.source_url ~ '(facebook|instagram)[.]com/' and e.status = 'approved'`);
  // A News's own photo (town-feed 53): the News read, its row, and the News marked looked at.
  const { rows: [{ id: story }] } = await db.query(`insert into public.board_items (title, category, source_name, source_url,
    status, place_entry_id) values ('New maze', 'business', 'Hayloft Farm', 'https://www.instagram.com/p/x/', 'published', 'hayloft')
    returning id`);
  await asJob('photos: News from posts', `select id, title, blurb, source_name, source_url, place_entry_id from public.board_items
    where status = 'published' and photo_checked_at is null and source_url ~ '(facebook|instagram)[.]com/'`);
  await asJob('photos: a News photo', `insert into public.place_photos (entry_id, town, url, source_url, kind, news_id, status,
    width, height, description, credit, proposed_by) values ('hayloft', 'st-joseph-mn', 'https://x/news.webp',
    'https://www.instagram.com/p/x/', 'news', $1, 'live', 720, 960, 'Kids in the maze', 'Hayloft Farm', 'event photos')`, [story]);
  await asJob('photos: News looked at', 'update public.board_items set photo_checked_at = now() where id = $1', [story]);
  // A game's action photo (game_photos.py, BP app game-card 41): what the team has, the new one, the old one retired.
  await asJob('game photos: the games', `select title, sport, team_ids, importance, event_date from public.club_events
    where status = 'approved' and cancelled_at is null and sport is not null`);
  await asJob('game photos: the teams', 'select id, name, short_name, local from public.teams');
  await asJob('game photos: what each team has', `select id, entry_id, subjects, source_url, url, status, added_at
    from public.place_photos where kind = 'action'`);
  const [{ id: before }] = await asJob('game photos: a photo', `insert into public.place_photos (entry_id, town, url,
    source_url, kind, status, width, height, subjects, credit, description, proposed_by, position) values ('team-sartell',
    'st-joseph-mn', 'https://x/a1.webp', 'https://x/s1', 'action', 'live', 1600, 1067, '{volleyball,girls}', 'Sartell',
    'A dig', 'game photos', 0) returning id`);
  await asJob('game photos: the old one steps down', 'select public.retire_pictures($1, $2, $3)',
    [[before], 'game photos', 'a newer one']);
  await asJob('game photos: put back when the newer one fails', 'select public.set_action_photo($1, $2)', [before, 'live']);
  assert.deepEqual((await db.query('select status, retired_by from public.place_photos where id = $1', [before])).rows,
    [{ status: 'live', retired_by: 'game photos' }], 'back up, its last take-down kept as history');
  await asJob('game photos: put back only', 'select public.set_action_photo($1, $2)', [before, 'retired']);
  assert.equal((await db.query('select status from public.place_photos where id = $1', [before])).rows[0].status,
    'live', 'set_action_photo no longer takes one down: retire_pictures does');
  await asJob('game photos: the old one steps down', 'select public.retire_pictures($1, $2, $3)',
    [[before], 'game photos', 'a newer one']);
  await asJob('game photos: the newer one', `insert into public.place_photos (entry_id, town, url, source_url, kind, status,
    subjects, proposed_by, position) values ('team-sartell', 'st-joseph-mn', 'https://x/a2.webp', 'https://x/s2', 'action',
    'live', '{volleyball,girls}', 'game photos', 1)`);
  assert.deepEqual((await db.query(`select url, status from public.place_photos where entry_id = 'team-sartell' order by id`)).rows,
    [{ url: 'https://x/a1.webp', status: 'retired' }, { url: 'https://x/a2.webp', status: 'live' }]);
  // The refresh's take-down pick (BP app agent-guardrails 09): `takedown` reads the live row, then adds
  // the pick the way PostgREST's ignore-duplicates does, so a photo asked about before stays as Jesse left it.
  const { rows: [{ id: photo }] } = await db.query(`insert into public.place_photos (entry_id, url, source_url)
    values ('hayloft', 'https://x/stock.webp', 'https://hayloft.example/') returning id`);
  await asJob('photos: the live row', 'select entry_id from public.place_photos where status = $1 and id = $2', ['live', photo]);
  const pick = `insert into public.photo_takedowns (photo_id, reason, proposed_by) values ($1, 'A stock photo', 'the monthly refresh')
    on conflict (photo_id) do nothing returning photo_id`;
  assert.equal((await asJob('photos: a take-down pick', pick, [photo])).length, 1);
  assert.equal((await asJob('photos: the same pick again', pick, [photo])).length, 0);
  await asJob('map spots', 'update public.club_events set lat = $2, lng = $3, no_place = $4 where id = $1',
    [id, 45.561, -94.321, false]);
  await asJob('accounts: places', 'select entry_id, name, address, links, hours from public.places where entry_id is not null');
  await asJob('accounts: Google hours', `update public.places set hours = $2 where entry_id = $1`, ['hayloft', { mon: '9-5' }]);
  assert.deepEqual(await asJob('read back', `select e.lat, p.status, (select hours from public.places where entry_id = 'hayloft') as hours
    from public.club_events e join public.place_photos p on p.event_id = e.id`),
    [{ lat: 45.561, status: 'live', hours: { mon: '9-5' } }]);
  // The finish's Apple Maps step (apple_maps.check): a place Apple calls closed for good is hidden and
  // its upcoming Events cancelled, and the app's public read no longer shows it.
  const open = await asJob('Apple Maps: open places', 'select id, entry_id, name, apple_place_id from public.places where closed_at is null');
  await asJob('Apple Maps: hide a closed place', 'update public.places set closed_at = now() where id = $1', [open.find((p) => p.entry_id === 'hayloft').id]);
  const cancelled = await asJob('Apple Maps: its upcoming Events cancelled', `update public.club_events set cancelled_at = now()
    where place_entry_id = $1 and event_date >= $2 and cancelled_at is null returning id`, ['hayloft', day(0)]);
  assert.deepEqual(cancelled, [{ id }]);
  await db.exec(`set role anon; set request.jwt.claims = '{"role": "anon"}'`);
  try {
    assert.deepEqual((await db.query("select name from public.places where entry_id = 'hayloft'")).rows, [],
      'the app no longer reads a closed place');
  } finally {
    await db.exec('reset role; reset request.jwt.claims');
  }
});

// One retire for every picture (BP app agent-architecture 25): it says when, by whom and why. The Watch key takes down
// only the morning's own picks (its Event photos, the dig's, a team's action photo), never a person's; the master key
// takes down any live picture or declines a proposal.
test('a picture taken down says when, by whom and why, and the Watch key takes down only its own picks', async () => {
  let slot = 90;
  const add = async (kind, by, status = 'live') => (await db.query(`insert into public.place_photos (entry_id, url,
    source_url, kind, status, proposed_by, subjects, position) values ($1, $2, 'https://x/', $3, $4, $5, $6, $7) returning id`,
    [kind === 'action' ? 'team-sartell' : 'hayloft', `https://x/${kind}-${by}-${status}.webp`, kind, status, by,
     kind === 'action' ? '{hockey,boys}' : '{}', slot++])).rows[0].id;
  const ours = await add('scene', 'event photos');
  const dug = await add('scene', 'the dig');
  const action = await add('action', null);
  const persons = await add('photo', 'Jesse');
  assert.equal((await asJob('photos: taken down', 'select public.retire_pictures($1, $2, $3) as n',
    [[ours, dug, action, persons], 'event photos', 'A better pick']))[0].n, 3, "the job's own three, not a person's");
  const { rows } = await db.query(`select id, status, retired_by, retired_why, retired_at is not null as dated
    from public.place_photos where id = any($1) order by id`, [[ours, dug, action, persons]]);
  assert.deepEqual(rows, [
    { id: ours, status: 'retired', retired_by: 'event photos', retired_why: 'A better pick', dated: true },
    { id: dug, status: 'retired', retired_by: 'event photos', retired_why: 'A better pick', dated: true },
    { id: action, status: 'retired', retired_by: 'event photos', retired_why: 'A better pick', dated: true },
    { id: persons, status: 'live', retired_by: null, retired_why: null, dated: false }]);
  // The Watch key's role with no token (a direct connection) is still the Watch key; its own pick only while live.
  const pick = await add('scene', 'the dig', 'proposed');
  await db.exec(`discard plans; set role watch`);
  try {
    assert.equal((await db.query('select public.retire_pictures($1, $2, $3) as n', [[persons, pick], 'x', 'y'])).rows[0].n, 0,
      "no token: still not a person's photo, and not a pick that isn't live");
  } finally {
    await db.exec('reset role');
  }
  // The master key (a skill on Jesse's yes): a person's photo, and a proposal declined. Once down stays as it was.
  const proposal = await add('photo', 'the monthly refresh', 'proposed');
  await db.exec(`set role service_role; set request.jwt.claims = '{"role": "service_role"}'`);
  try {
    const n = async (ids, why) => (await db.query('select public.retire_pictures($1, $2, $3) as n',
      [ids, 'place-photos', why])).rows[0].n;
    assert.equal(await n([persons, proposal], 'Jesse: not the place'), 2, "a person's photo and a proposal");
    assert.equal(await n([ours], 'again'), 0, 'a picture already down is left as it was');
    await assert.rejects(n([persons], ' '), /why/, 'no take-down without a why');
  } finally {
    await db.exec('reset role; reset request.jwt.claims');
  }
  assert.deepEqual((await db.query(`select id, status, retired_by, retired_why from public.place_photos
    where id = any($1) order by id`, [[ours, persons, proposal]])).rows, [
    { id: ours, status: 'retired', retired_by: 'event photos', retired_why: 'A better pick' },
    { id: persons, status: 'retired', retired_by: 'place-photos', retired_why: 'Jesse: not the place' },
    { id: proposal, status: 'retired', retired_by: 'place-photos', retired_why: 'Jesse: not the place' }]);
  await db.query('delete from public.place_photos where id = any($1)', [[ours, dug, action, persons, proposal, pick]]);
});

// Two-checks' splits from the morning (BP app agent-architecture 28): each step that settles two helpers through
// sources/scripts/two_checks.py sends its rows through one function; the table itself stays shut to the Watch key.
test('two-check splits: the morning sends its rows, and reads none', async () => {
  const rows = [{ agent: 'audience', item: 'e1', settle: 'same', answers: ['Kids', 'Teens'], down: 0, verdict: false, split: true },
    { agent: 'importance', item: 'e2', settle: 'lower', answers: [3, 4], down: 0, verdict: 3, split: true },
    { agent: 'game photos', item: 'p1', settle: 'both', answers: [true], down: 1, verdict: null, split: false }];
  assert.equal((await asJob('two checks: the splits kept', 'select public.record_two_check_splits($1) as n',
    [JSON.stringify(rows)]))[0].n, 3);
  assert.deepEqual((await db.query(`select agent, item, settle, answers, down, verdict, split from private.two_check_splits
    where agent in ('audience', 'importance', 'game photos') order by id`)).rows, [
    { agent: 'audience', item: 'e1', settle: 'same', answers: ['Kids', 'Teens'], down: 0, verdict: 'false', split: true },
    { agent: 'importance', item: 'e2', settle: 'lower', answers: [3, 4], down: 0, verdict: '3', split: true },
    { agent: 'game photos', item: 'p1', settle: 'both', answers: [true], down: 1, verdict: null, split: false }]);
  await db.exec(`discard plans; set role watch; set request.jwt.claims = '{"role": "watch"}'`);
  try {
    await assert.rejects(db.query('select * from private.two_check_splits'), /permission denied/, 'read the splits');
  } finally {
    await db.exec('reset role; reset request.jwt.claims');
  }
  await db.query(`delete from private.two_check_splits where agent in ('audience', 'importance', 'game photos')`);
});

// The finish's parts step (event_parts.keep, BP app happening-now 03): a long Event's parts, its new ones written before
// its old ones go (a failed write never empties it), and the app reads them only through get_event_parts.
test("parts of a long Event: written, then the old ones taken away, by the job; read by the app", async () => {
  const { rows: [{ id }] } = await db.query(`insert into public.club_events (status, title, event_date, all_day, end_at,
    location, source_name, source_uid) values ('approved', 'Drawings Exhibition', $1, true, now() + interval '30 days',
    'Gorecki Gallery', 'CSB', 'x1') returning id`, [day(0)]);
  const part = { event_id: id, title: 'Artist talk', starts_at: new Date(Date.now() + 86400e3).toISOString(), ends_at: null,
    source_url: 'https://csbsju.edu/show', source_line: 'Artist talk Thursday at 3 PM', same_as: null };
  await asJob('parts: the step is on', 'select event_id from public.event_parts limit 1');
  // Two mornings: the same talk again, then a reception beside it; each morning's stamp is its own.
  const mornings = [[part], [part, { ...part, title: 'Reception' }]];
  for (const [n, rows] of mornings.entries()) {
    const stamp = new Date(Date.now() + n * 1000).toISOString();
    await asJob('parts: write', `insert into public.event_parts (event_id, title, starts_at, ends_at, source_url, source_line, same_as, found_at)
      select event_id, title, starts_at, ends_at, source_url, source_line, same_as, found_at
      from jsonb_populate_recordset(null::public.event_parts, $1)
      on conflict (event_id, starts_at, title) do update set ends_at = excluded.ends_at, source_url = excluded.source_url,
        source_line = excluded.source_line, same_as = excluded.same_as, found_at = excluded.found_at`,
      [JSON.stringify(rows.map((r) => ({ ...r, found_at: stamp })))]);
    await asJob('parts: take away the old', 'delete from public.event_parts where event_id = $1 and found_at < $2', [id, stamp]);
  }
  await db.exec(`set role anon; set request.jwt.claims = '{"role": "anon"}'`);
  try {
    assert.deepEqual((await db.query('select title from public.get_event_parts($1)', [id])).rows,
      [{ title: 'Artist talk' }, { title: 'Reception' }], 'the app reads both parts, once each');
    await assert.rejects(db.query(`insert into public.event_parts (event_id, title, starts_at, source_url, source_line)
      values ($1, 'Mine', now(), 'x', 'x')`, [id]), /permission denied|row-level security/, 'the app writes none');
  } finally {
    await db.exec('reset role; reset request.jwt.claims');
  }
});

// Sign-ups (signups.keep and write_judged.mark_signups, BP app watch-every-place 49): the job reads which Events are
// closed, and marks one closed and open again.
test('sign-ups: the job marks an Event closed, sees it in the writer\'s list, and opens it', async () => {
  const { rows: [{ id }] } = await db.query(`insert into public.club_events (status, title, event_date, all_day,
    location, source_name, source_uid, source_url) values ('approved', 'Advent Retreat', $1, true, 'Abbey', 'Abbey', 's1', 'https://a.test/e') returning id`, [day(3)]);
  await asJob('sign-ups: the Events', `select id, title, event_date, source_url, source_name, signups_closed_by from public.club_events
    where status = 'approved' and kind = 'event' and (shows_from <= $1 or signups_closed_by = 'page')`, [day(0)]);
  await asJob('sign-ups: the watched pages', `select url from public.sources where status = 'active'`);
  await asJob('sign-ups: closed', `update public.club_events set signups_closed_by = 'page' where id = any($1) and signups_closed_by is null`, [[id]]);
  const [{ l }] = await asJob('the writer\'s list', 'select public.listed_for_writer() as l');
  assert.equal(l.find((e) => e.id === id).signups_closed_by, 'page');
  await asJob('sign-ups: open', `update public.club_events set signups_closed_by = null where id = any($1) and signups_closed_by = 'page'`, [[id]]);
  assert.deepEqual(await asJob('read back', 'select signups_closed_by from public.club_events where id = $1', [id]), [{ signups_closed_by: null }]);
});

// Its own host takes an Event over (write_judged.take_over): the job gives it that host's name, link and id, and the
// paper's listing stays its mention, so the paper's next read still finds it.
test('hosts: the job gives an Event the host whose calendar lists it', async () => {
  const { rows: [{ id }] } = await db.query(`insert into public.club_events (status, title, event_date, all_day,
    location, source_name, source_uid, source_url) values ('approved', 'Theology Day', $1, true, 'Emmaus Hall', 'The paper', 'p1', 'https://paper.test/e') returning id`, [day(3)]);
  await db.query(`insert into public.event_mentions (event_id, source_name, source_url, source_uid, trust, sure)
    values ($1, 'The paper', 'https://paper.test/e', 'p1', 'squishy', true)`, [id]);
  await asJob('hosts: taken over', `update public.club_events set source_name = 'School of Theology', source_uid = '5007485',
    source_url = 'https://school.test/5007485' where id = $1 and source_name = 'The paper'`, [id]);
  const [{ l }] = await asJob('the writer\'s list', 'select public.listed_for_writer() as l');
  const e = l.find((x) => x.id === id);
  assert.deepEqual([e.source_name, e.source_uid, e.mentions.map((m) => m.source_uid)], ['School of Theology', '5007485', ['p1']]);
  const { rows: [{ moved_at }] } = await db.query('select moved_at from public.club_events where id = $1', [id]);
  assert.equal(moved_at, null, 'a new host is no move: nobody is told');
});

// The finish's team logos step (team_logos.keep, BP app game-card 17): a team's logo, saved once, and the team
// takes it, which shows its waiting games (private.team_logo_changed, run as the job).
test("team logos: a new team's logo and colors", async () => {
  await asJob('team logos: the team', `insert into public.teams (id, name, short_name) values ('mankato-east', 'Mankato East', 'Mankato East')`);
  await asJob('team logos: the file', `insert into storage.objects (bucket_id, name) values ('places', 'teams/mankato-east/logo-0a1b2c3d4e.png')`);
  await asJob('team logos: the team takes it', `update public.teams set logo_url = $2, color = $3, colors = $4
    where id = $1 and logo_url is null`, ['mankato-east', 'https://x/logo.png', '#F2B417', ['#F2B417', '#000000']]);
  assert.deepEqual(await asJob('read back', `select logo_url, colors from public.teams where id = 'mankato-east'`),
    [{ logo_url: 'https://x/logo.png', colors: ['#F2B417', '#000000'] }]);
  await asJob('team logos: the ones taken down before', 'select id, name, logo_refused from public.teams where logo_url is null');
});

// The morning's place logos step (place_logos.py, BP app logo-cutouts 06): the places with no logo are read, a logo
// both helpers picked goes live with its file kept in place-sources, every place looked at is marked, and on Sundays a
// Search logo an older logo module made is read back from place-sources and replaced.
test("place logos: a place's first logo, its file kept, and the Sunday remake", async () => {
  await db.query(`insert into public.places (entry_id, name, lat, lon, family, links)
    values ('angels-touch', 'Angel''s Touch Massage', 45.56, -94.32, 'business', '[{"kind": "website", "url": "https://a.test/"}]')`);
  assert.equal((await asJob('place logos: the places with no logo', `select place_id, entry_id, name, primary_type, links,
    logo_looked, logo_refused from public.places where search_logo is null and logo_url is null and closed_at is null`))
    .filter((r) => r.entry_id === 'angels-touch').length, 1);
  await asJob('place logos: the logo', `insert into storage.objects (bucket_id, name) values ('places', 'st-joseph/angels-touch/logo-0a1b2c3d.webp')`);
  await asJob('place logos: its file', `insert into storage.objects (bucket_id, name) values ('place-sources', 'st-joseph/angels-touch/flat/theirs.png')`);
  await asJob('place logos: the place takes it', `update public.places set search_logo = $2, logo_url = $3, logo_looked = $4
    where entry_id = $1 and search_logo is null`, ['angels-touch', { url: 'https://x/logo.webp', hue: 40, made: 'abc', by: 'morning' },
    'https://x/pin.png', '2026-11-22']);
  assert.deepEqual(await asJob('read back', `select search_logo->>'by' as by, logo_looked::text from public.places where entry_id = 'angels-touch'`),
    [{ by: 'morning', logo_looked: '2026-11-22' }]);
  assert.equal((await asJob('Sunday: its file read back', `select name from storage.objects where bucket_id = 'place-sources'
    and name = 'st-joseph/angels-touch/flat/theirs.png'`)).length, 1);
});

// The morning's look at every live logo (logo_check.py, BP app logo-cutouts 11): what the app shows is read, each look
// is remembered, a place's wrong logo comes off with its source refused, and a finder's try is marked.
test('logo check: the live logos read, a wrong one off, each look remembered', async () => {
  await db.query(`insert into public.places (entry_id, name, lat, lon, family, search_logo, logo_url)
    values ('tint', 'Tint', 45.56, -94.32, 'business', '{"url": "https://x/arrow.webp"}', 'https://x/arrow.png')`);
  await asJob('logo check: places', `select place_id, entry_id, name, category, links, search_logo, logo_url, owner_set
    from public.places where closed_at is null order by entry_id`);
  await asJob('logo check: teams', 'select id, name, logo_url, color, colors, nickname, aliases from public.teams where logo_url is not null order by id');
  await asJob('logo check: cards', `select id, entry_id, url from public.place_photos where kind = 'logo' and status = 'live' order by id`);
  const off = async (logo) => (await asJob('logo check: a wrong one off', 'select public.take_logo_off($1, $2, $3) as off',
    ['tint', logo, 'https://t.test/icon.png']))[0].off;
  assert.equal(await off('https://x/another.png'), false);  // another logo since the look: left alone
  assert.equal(await off('https://x/arrow.png'), true);
  assert.deepEqual((await db.query(`select search_logo, logo_url, logo_refused from public.places where entry_id = 'tint'`)).rows,
    [{ search_logo: null, logo_url: null, logo_refused: ['https://t.test/icon.png'] }]);
  const look = (on) => asJob('logo check: the look', `insert into public.logo_looks (shows, url, looked_on, verdict, why)
    select shows, url, looked_on, verdict, why from jsonb_populate_recordset(null::public.logo_looks, $1)
    on conflict (shows, url) do update set shows = excluded.shows, url = excluded.url, looked_on = excluded.looked_on,
      verdict = excluded.verdict, why = excluded.why`, [JSON.stringify([
    { shows: 'place:tint', url: 'https://x/arrow.webp', looked_on: on, verdict: 'wrong', why: 'a stock arrow' }])]);
  await look('2026-12-28');
  await look('2026-12-29');
  await asJob('logo check: a finder tried', `update public.logo_looks set tried_on = '2026-12-30' where shows = 'place:tint'`);
  assert.deepEqual(await asJob('logo check: read back', `select shows, looked_on::text, tried_on::text, settled from public.logo_looks`),
    [{ shows: 'place:tint', looked_on: '2026-12-29', tried_on: '2026-12-30', settled: false }]);
});

// The weekly step for what has nothing scheduled (BP app nothing-scheduled 04): the Sunday finish counts the things due
// (nothing_scheduled.read_rows and last_walks), and a walk remembers each thing it walked.
test('nothing scheduled: the Sunday count reads, and each thing walked is remembered', async () => {
  await asJob('count: school activities', `select id, team_id, name, kind, note from public.team_activities
    where team_id in ('apollo', 'tech') order by id limit 1000 offset 0`);
  await asJob('count: activities_next', 'select public.activities_next($1) as n', [['apollo', 'tech']]);
  await asJob('count: Groups', `select id, name, kind, own_entry_id, place_entry_id, page_url from public.clubs
    where status = 'approved'`);
  await asJob('count: busy Places and Groups', `select place_entry_id, club_id from public.club_events
    where status = 'approved' and cancelled_at is null and event_date >= $1 order by id limit 1000 offset 0`, [day(0)]);
  // As PostgREST writes POST date_walks?on_conflict=thing with resolution=merge-duplicates.
  const walked = (things, at) => asJob('keep: things walked', `insert into public.date_walks (thing, walked_at)
    select thing, walked_at from jsonb_populate_recordset(null::public.date_walks, $1)
    on conflict (thing) do update set thing = excluded.thing, walked_at = excluded.walked_at`,
    [JSON.stringify(things.map((thing) => ({ thing, walked_at: at })))]);
  await walked(['group:g1', 'place:cafe'], '2026-11-15T12:00:00Z');
  await walked(['place:cafe'], '2026-12-13T12:00:00Z');
  assert.deepEqual((await asJob('count: last walks', 'select thing, walked_at from public.date_walks order by thing'))
    .map((r) => [r.thing, r.walked_at.toISOString()]),
    [['group:g1', '2026-11-15T12:00:00.000Z'], ['place:cafe', '2026-12-13T12:00:00.000Z']]);
  // The paid rung (06): each page it read, with its verdict, so a turned-down page isn't paid for again.
  await asJob('posts: pages read', `insert into public.date_walks (thing, walked_at, verdict)
    select thing, walked_at, verdict from jsonb_populate_recordset(null::public.date_walks, $1)
    on conflict (thing) do update set thing = excluded.thing, walked_at = excluded.walked_at, verdict = excluded.verdict`,
    [JSON.stringify([{ thing: 'page:https://www.facebook.com/vtwintavern', walked_at: '2026-11-22T18:00:00Z', verdict: 'kept' },
      { thing: 'page:https://www.facebook.com/st.joefoodshelf', walked_at: '2026-11-22T18:00:00Z', verdict: 'turned_down' }])]);
  assert.deepEqual((await asJob('posts: pages turned down', `select thing, walked_at, verdict from public.date_walks
    where thing like 'page:%' order by thing`)).map((r) => [r.thing, r.verdict]),
    [['page:https://www.facebook.com/st.joefoodshelf', 'turned_down'], ['page:https://www.facebook.com/vtwintavern', 'kept']]);
  await assert.rejects(db.query(`insert into public.date_walks (thing, verdict) values ('place:cafe2', 'kept')`),
    /date_walks_verdict_check/, 'a verdict is only a page\'s');
  for (const role of ['anon', 'authenticated']) {
    await db.exec(`set role ${role}`);
    await assert.rejects(db.query('select thing from public.date_walks'), /permission denied/, role);
    await db.exec('reset role');
  }
});

// BP app town-feed 65: the social watch keeps a News post's own words, once, and the app reads them on a published
// News only.
test("a News post's own words: written once by the job, read by the app", async () => {
  const url = 'https://www.facebook.com/flourandflowerbakery/posts/pfbid0';
  const { rows: [{ id }] } = await db.query(`insert into public.board_items (title, blurb, category, source_name,
    source_url, tier, status, published_at) values ('New Fall Pastries and Pies', 'Maple danish, pear scone.', 'business',
    'Flour & Flower Bakery', $1, 1, 'published', now()) returning id`, [url]);
  const write = (words) => asJob('save_words', `update public.board_items set post_words = $2
    where source_url = $1 and post_words is null returning id`, [url, words]);
  assert.equal((await write('PASTRIES\n-Cinnamon Morning Bun\n-Hope Butter Croissant')).length, 1);
  assert.equal((await write('a second read')).length, 0, 'a News keeps the words it first had');
  await assert.rejects(db.query(`update public.board_items set post_words = $2 where id = $1`, [id, 'x'.repeat(10001)]),
                       /board_items_post_words_length/);
  await db.exec('set role anon');
  try {
    assert.deepEqual((await db.query('select post_words from public.board_items where id = $1', [id])).rows,
                     [{ post_words: 'PASTRIES\n-Cinnamon Morning Bun\n-Hope Butter Croissant' }]);
    await db.exec('reset role');
    await db.query(`update public.board_items set status = 'archived' where id = $1`, [id]);
    await db.exec('set role anon');
    assert.deepEqual((await db.query('select post_words from public.board_items where id = $1', [id])).rows, [],
                     'a News taken out keeps its words from the app');
  } finally {
    await db.exec('reset role');
  }
});

// BP app area-news 02: an outlet's story from another town is written unseen with its town, rated, and put in the
// Town feed by the job only at level 4 or 5 (write_judged.plan, importance.publish_area).
test('Area news: written unseen with its town, read for its level, published by the job', async () => {
  const story = { title: 'Costco opens Friday', blurb: 'Its first St. Cloud store.', category: 'business', source_name: 'WJON',
    source_url: 'https://wjon.com/costco/', tier: 1.5, status: 'staging', starts_at: null, interests: null,
    place_entry_id: 'wjon', newsroom: true, town: 'St. Cloud' };
  assert.deepEqual((await apply([], [], [story])).added.news, [0]);
  const waiting = await asJob('importance: Area news waiting', `select id, title, town, status, published_at from public.board_items
    where status = 'staging' and town is not null and importance is null`);
  assert.deepEqual(waiting.map((r) => [r.title, r.town, r.published_at]), [['Costco opens Friday', 'St. Cloud', null]]);
  await db.exec('set role anon');
  try {
    assert.deepEqual((await db.query('select id from public.board_items where id = $1', [waiting[0].id])).rows, [],
                     'no one in the app reads it while it waits');
  } finally {
    await db.exec('reset role');
  }
  await asJob('importance: its level', 'update public.board_items set importance = 4, must_know = false where id = $1 and importance is null',
    [waiting[0].id]);
  assert.deepEqual(await asJob('importance: Area news in', `update public.board_items set status = 'published', published_at = now()
    where id = $1 and status = 'staging' returning status, town, newsroom`, [waiting[0].id]),
    [{ status: 'published', town: 'St. Cloud', newsroom: true }]);
});

// The Sunday step keeps clubs' meeting times current (meeting_times.sunday, BP app nothing-scheduled 05): it reads each
// school's clubs with their stored times, writes a time that moved, and empties one the page dropped.
test("meeting times: a club's time read, moved and dropped by the Sunday step, and nothing else of its row", async () => {
  const clubs = await asJob('meets: the clubs', `select id, team_id, name, meets from public.team_activities
    where kind = 'club' and team_id in ('sartell', 'apollo') order by name`);
  const bible = clubs.find((c) => c.team_id === 'sartell' && c.name === 'Bible Study');
  assert.deepEqual(bible.meets, [{ days: ['fri'], time: '08:00' }], "03's migration stored Sartell's time");
  // As PostgREST writes PATCH team_activities?id=eq.<id> with return=minimal.
  const patch = (meets) => asJob('meets: a change', 'update public.team_activities set meets = $2 where id = $1',
    [bible.id, meets === null ? null : JSON.stringify(meets)]);
  await patch([{ days: ['thu'], time: '07:30' }]);
  assert.deepEqual((await db.query('select meets from public.team_activities where id = $1', [bible.id])).rows[0].meets,
    [{ days: ['thu'], time: '07:30' }]);
  await patch(null);
  assert.equal((await db.query('select meets from public.team_activities where id = $1', [bible.id])).rows[0].meets, null);
  await db.exec(`discard plans; set role watch; set request.jwt.claims = '{"role": "watch"}'`);
  try {
    await assert.rejects(db.query(`update public.team_activities set name = 'x' where id = $1`, [bible.id]),
      /permission denied/, "rename a club");
  } finally {
    await db.exec('reset role; reset request.jwt.claims');
  }
});

// BP app loopholes 22: a post is a club_events row, the table the job saves Events to, and a rule of its own keeps the
// Watch key off it. A read or a change finds no row; writing one is refused. Each try reached the post before the rule.
test('the Watch key never reaches a post: read, change, approve, write, or an Event turned into one', async () => {
  const poster = '22222222-2222-2222-2222-222222222222';
  await db.query('insert into auth.users (id) values ($1) on conflict do nothing', [poster]);
  const row = async (kind, status, title) => (await db.query(`insert into public.club_events
    (kind, status, title, submitted_by, event_date) values ($1, $2, $3, $4, $5) returning id`,
    [kind, status, title, poster, kind === 'post' ? null : day(6)])).rows[0].id;
  const post = await row('post', 'approved', 'Anyone seen a gray cat?');
  const waiting = await row('post', 'pending', 'Waits for the check');
  const event = await row('event', 'approved', 'Garage Sale');
  const posts = async () => (await db.query(`select id, status, title, importance from public.club_events
    where kind = 'post' order by id`)).rows;
  const before = await posts();

  assert.deepEqual(await asJob('read a post', 'select id from public.club_events where id = $1', [post]), []);
  assert.deepEqual(await asJob('read the whole table', `select id from public.club_events where kind = 'post'`), []);
  assert.deepEqual(await asJob('change a post', `update public.club_events set title = 'x' where id = $1 returning id`, [post]), []);
  await asJob('change every row it can', 'update public.club_events set importance = 4');
  assert.deepEqual(await asJob('approve a post', `update public.club_events set status = 'approved' where id = $1 returning id`,
    [waiting]), []);
  const refused = async (what, sql, params, why = /row-level security policy "watch never posts"/) => {
    await db.exec(`discard plans; set role watch; set request.jwt.claims = '{"role": "watch"}'`);
    try {
      await assert.rejects(db.query(sql, params), why, what);
    } finally {
      await db.exec('reset role; reset request.jwt.claims');
    }
  };
  await refused('write a post', `insert into public.club_events (kind, status, title) values ('post', 'approved', 'x')`, []);
  // A neighbour's Event: the lock on their own fields (loopholes 23) refuses it first.
  await refused('turn an Event into a post', `update public.club_events set kind = 'post' where id = $1`, [event],
                /watch never posts|only the job's own fields/);
  await refused("save an Event onto a post's id", `insert into public.club_events (id, status, title) values ($1, 'approved', 'x')
    on conflict (id) do update set title = excluded.title`, [post]);
  assert.deepEqual(await posts(), before, 'every post is as the neighbour left it');

  // What the job does write on a neighbour's own Event still saves: its Interests, importance and map spot.
  assert.deepEqual(await asJob("tag a neighbour's own Event", `update public.club_events set interests = '{outdoors}', importance = 3,
    lat = 45.56, lng = -94.32, interests_tagged_at = now() where id = $1 returning importance`, [event]), [{ importance: 3 }]);
});

// BP app watch-every-place 52: after an Apify check, what both judges said of an item (sources/scripts/feed_judge.py keep).
test('the feed judge: a fix is no move, what a neighbour is Going to is never taken out, and each verdict is kept', async () => {
  const row = async (title, more = {}) => (await db.query(`insert into public.club_events (status, kind, title, event_date, start_time,
    end_at, all_day, location, source_name, source_uid, sport, submitted_by) values ('approved', 'event', $1, $2, $3, null, $4,
    'Rock Ridge Intermediate', 'RIS', $1, $5, $6) returning id`, [title, day(9), more.allDay ? null : '6 PM', !!more.allDay, more.sport ?? null,
    more.by ?? null])).rows[0].id;
  const judge = async (r) => (await asJob('feed judge: a verdict saved', 'select public.feed_judge($1) as said',
    [JSON.stringify({ title: 'x', read_as: 'abc', why: 'the post', ...r })]))[0].said;
  const read = async (id) => (await db.query(`select title, status, review_reason, start_time, all_day, event_date::text as day, location,
    lat, moved_at is not null as moved, place_entry_id from public.club_events where id = $1`, [id])).rows[0];
  const band = await row('Band');
  await db.query('update public.club_events set lat = 45.5, lng = -94.2 where id = $1', [band]);
  assert.equal(await judge({ event_id: band, outcome: 'fixed', fix: { location: 'Riverview Intermediate School, Sartell',
    place_entry_id: null, start_time: '5 PM', end_at: `${day(9)}T19:00:00-06:00` } }), 'fixed');
  assert.deepEqual(await read(band), { title: 'Band', status: 'approved', review_reason: null, start_time: '5 PM', all_day: false,
    day: day(9), location: 'Riverview Intermediate School, Sartell', lat: null, moved: false, place_entry_id: null });
  // Someone is Going: they hear the right day, as with any move.
  const going = await row('Concert');
  const fan = '33333333-3333-3333-3333-333333333333';
  await db.query('insert into auth.users (id) values ($1) on conflict do nothing', [fan]);
  await db.query('insert into public.event_rsvps (event_id, user_id) values ($1, $2)', [going, fan]);
  assert.equal(await judge({ event_id: going, outcome: 'fixed', fix: { event_date: day(10) } }), 'fixed');
  assert.equal((await read(going)).moved, true, 'a right day for someone Going');
  assert.equal(await judge({ event_id: going, outcome: 'taken out', reason: 'other' }), 'left', 'someone is Going');
  assert.equal(await judge({ event_id: going, outcome: 'fixed', fix: { moved_at: null } }), 'fixed');
  assert.equal((await read(going)).moved, false, 'a moved mark comes off');
  const dress = await row('Dress Up', { allDay: true });
  assert.equal(await judge({ event_id: dress, outcome: 'taken out', reason: 'not_event' }), 'taken out');
  assert.deepEqual([(await read(dress)).status, (await read(dress)).review_reason], ['rejected', 'not_event']);
  assert.equal(await judge({ event_id: dress, outcome: 'fixed', fix: { title: 'Back' } }), 'left', 'one taken out stays as it is');
  const game = await row('Volleyball', { sport: 'Volleyball' });
  const theirs = await row('Garage Sale Day', { by: fan });
  for (const id of [game, theirs]) {
    assert.equal(await judge({ event_id: id, outcome: 'fixed', fix: { title: 'Mine' } }), 'left', 'a game, a neighbour\'s own');
    assert.equal(await judge({ event_id: id, outcome: 'taken out', reason: 'other' }), 'left');
    assert.equal((await read(id)).status, 'approved');
  }
  // Its tournament's own page gives a game's start and place (BP app watch-every-place 68), and nothing else.
  const page = { event_id: game, read_as: 'tournament page' };
  assert.equal(await judge({ ...page, outcome: 'fixed', fix: { start_time: '5:30 PM', title: 'Mine' } }), 'left', 'never its title');
  assert.equal(await judge({ ...page, outcome: 'taken out', reason: 'other' }), 'left', 'never a take-out');
  assert.equal(await judge({ ...page, event_id: theirs, outcome: 'fixed', fix: { start_time: '5:30 PM' } }), 'left', "a neighbour's own");
  assert.equal(await judge({ ...page, outcome: 'fixed', fix: { start_time: '5:30 PM', end_at: null, location: 'Apollo High School',
    place_entry_id: 'apollo-high-school' } }), 'fixed');
  const moved = await read(game);
  assert.deepEqual([moved.title, moved.start_time, moved.location, moved.place_entry_id, moved.moved],
    ['Volleyball', '5:30 PM', 'Apollo High School', 'apollo-high-school', false]);
  assert.deepEqual((await db.query(`select was->>'start_time' as start, was->>'location' as place from public.feed_judgments
    where event_id = $1 and outcome = 'fixed'`, [game])).rows, [{ start: '6 PM', place: 'Rock Ridge Intermediate' }], 'stamped with what it was');
  const { rows: [{ id: story }] } = await db.query(`insert into public.board_items (title, blurb, category, source_name, source_url,
    tier, status, published_at) values ('Weckstrom Goalie of Week', 'A save.', 'campus', 'SJU', 'https://www.instagram.com/p/w/', 1, 'published',
    now()) returning id`);
  assert.equal(await judge({ news_id: story, outcome: 'fixed', fix: { title: 'Weckstrom: Defensive Player', ends_on: day(3) } }), 'fixed');
  assert.deepEqual((await db.query('select title, blurb, ends_on::text as ends from public.board_items where id = $1', [story])).rows[0],
    { title: 'Weckstrom: Defensive Player', blurb: 'A save.', ends: day(3) });
  assert.equal(await judge({ news_id: story, outcome: 'fine' }), 'fine');
  assert.equal(await judge({ news_id: story, outcome: 'taken out' }), 'taken out');
  assert.equal((await db.query('select status from public.board_items where id = $1', [story])).rows[0].status, 'archived');
  assert.equal(await judge({ news_id: '44444444-4444-4444-4444-444444444444', outcome: 'fine' }), 'gone');
  // Kept with what it was, to put it back by hand, and read by the next check and the morning report.
  assert.deepEqual((await asJob('feed judge: what was said', `select title, outcome, why, read_as from public.feed_judgments
    where news_id = $1 and judged_at > now() - interval '1 day' order by id`, [story])).map((r) => r.outcome), ['fixed', 'fine', 'taken out']);
  assert.deepEqual((await db.query('select was from public.feed_judgments where event_id = $1', [dress])).rows[0].was, { status: 'approved' });
  assert.equal((await db.query('select was from public.feed_judgments where event_id = $1', [band])).rows[0].was.location, 'Rock Ridge Intermediate');
  for (const role of ['anon', 'authenticated']) {
    await db.exec(`set role ${role}`);
    await assert.rejects(db.query('select * from public.feed_judgments'), /permission denied/, role);
    await assert.rejects(db.query(`select public.feed_judge('{}')`), /permission denied/, role);
    await db.exec('reset role');
  }
  await db.exec('set role watch');
  await assert.rejects(db.query(`insert into public.feed_judgments (event_id, title, read_as, outcome) values ($1, 'x', 'x', 'fine')`, [band]), /permission denied/);
  await db.exec('reset role');
});

// BP app learning-loops 02: the nightly job writes the ledger on the Mac as the owner; the morning run's Learned block
// reads it as watch, through the one function the API can reach (it serves only schema public).
test("the Learning loops' ledger: the morning run reads it and never writes it; no one in the app sees it", async () => {
  await db.query(`insert into private.learned (loop, kind, key, seen_at, quote) values
    ('town_data', 'reader_failed', 'firecrawl: HTTP Error 410', now() - interval '3 hours', 'Firecrawl: HTTP Error 410: Gone')`);
  await db.query(`insert into private.learned (loop, kind, key, seen_at, updated_at) values
    ('town_data', 'photo', 'before the last report', now() - interval '3 days', now() - interval '3 days')`);
  await db.query(`insert into private.learned_runs (loop, use_before, use_after, misses, fixed) values ('town_data', 41, 44, 1, 0)`);
  // ledger.py's add finds a key's one row by this: a second row for it is refused.
  await assert.rejects(db.query(`insert into private.learned (loop, kind, key, seen_at) values
    ('town_data', 'reader_failed', 'firecrawl: HTTP Error 410', now())`), /duplicate key/);
  // A run row names one of the five loops, as a Miss row does.
  await assert.rejects(db.query(`insert into private.learned_runs (loop) values ('town-data-loop')`), /check constraint/);
  // As PostgREST calls POST /rpc/learned_since with the Watch key.
  const [{ r }] = await asJob('finish: learned_since', 'select public.learned_since($1) as r',
                              [new Date(Date.now() - 86400e3).toISOString()]);
  assert.deepEqual(r.learned.map((l) => [l.loop, l.key, l.status, l.repeats, l.quote]),
                   [['town_data', 'firecrawl: HTTP Error 410', 'new', 0, 'Firecrawl: HTTP Error 410: Gone']]);
  assert.deepEqual(r.runs.map((x) => [x.loop, x.use_before, x.use_after, x.misses, x.fixed]), [['town_data', 41, 44, 1, 0]]);
  await db.exec('set role watch');
  for (const sql of [`insert into private.learned (loop, kind, key, seen_at) values ('agents', 'x', 'y', now())`,
                     `update private.learned set status = 'fixed'`, 'delete from private.learned',
                     `insert into private.learned_runs (loop) values ('agents')`, 'update private.learned_runs set note = null']) {
    await assert.rejects(db.query(sql), /permission denied/, sql);
  }
  await db.exec('reset role');
  for (const role of ['anon', 'authenticated']) {
    await db.exec(`set role ${role}`);
    await assert.rejects(db.query('select * from private.learned'), /permission denied/, role);
    await assert.rejects(db.query('select * from private.learned_runs'), /permission denied/, role);
    await assert.rejects(db.query('select public.learned_since(now())'), /permission denied/, role);
    await db.exec('reset role');
  }
});

// BP app learning-loops 27: the Game watch's day job on the Mac writes a record per game and slot as the owner (BP app
// game_day.py, its SQL as here); the database's own warning (ticket 28) reads it; the morning run may read it as watch.
test("the Game watch's day records: one per game and slot, run again it updates; watch reads, the app doesn't", async () => {
  const id = '27a00000-0000-4000-8000-000000000027';
  await db.query(`insert into public.club_events (id, status, title, event_date, start_time)
                  values ($1, 'approved', 'SJU Football vs Trine', current_date + 1, '12 PM')`, [id]);
  // game_day.py's Live.started and Live.record, word for word.
  const start = () => db.query(`insert into private.game_day_runs as r (event_id, slot, state)
    select v.e::uuid, v.s, 'started' from (values ('${id}', 'two_hours')) as v(e, s)
    on conflict (event_id, slot) do update set ran_at = now() where r.state = 'started'`);
  const save = (fixed, tried, left, capped) => db.query(`insert into private.game_day_runs
    (event_id, slot, state, fixed, tried, left_why, capped)
    select v.e::uuid, v.s, 'done', v.f, v.t, v.l::jsonb, v.c from (values ('${id}', 'two_hours', ${fixed}, ${tried}, ${left},
    ${capped})) as v(e, s, f, t, l, c)
    on conflict (event_id, slot) do update set ran_at = now(), state = 'done', fixed = excluded.fixed,
    tried = excluded.tried, left_why = excluded.left_why, capped = excluded.capped`);
  const now = async () => (await db.query('select state, fixed, tried, left_why, capped from private.game_day_runs')).rows;
  await start();
  assert.deepEqual(await now(), [{ state: 'started', fixed: 0, tried: 0, left_why: null, capped: false }]);
  await save(0, 2, `'[{"check": "logo", "why": "the fix failed", "miss": "Homecoming: Trine has no logo"}]'`, false);
  assert.deepEqual((await now())[0].left_why, [{ check: 'logo', why: 'the fix failed', miss: 'Homecoming: Trine has no logo' }]);
  await start();
  assert.equal((await now())[0].state, 'done', 'a finished slot is not started again');
  await save(1, 1, 'null', false);
  const { rows } = await db.query('select event_id, slot, state, fixed, tried, left_why, capped from private.game_day_runs');
  assert.deepEqual(rows, [{ event_id: id, slot: 'two_hours', state: 'done', fixed: 1, tried: 1, left_why: null, capped: false }]);
  await assert.rejects(db.query(`insert into private.game_day_runs (event_id, slot) values ($1, 'noon')`, [id]),
                       /check constraint/);
  await db.exec('set role watch');
  assert.equal((await db.query('select count(*)::int as n from private.game_day_runs')).rows[0].n, 1);
  await assert.rejects(db.query('delete from private.game_day_runs'), /permission denied/);
  await db.exec('reset role');
  for (const role of ['anon', 'authenticated']) {
    await db.exec(`set role ${role}`);
    await assert.rejects(db.query('select * from private.game_day_runs'), /permission denied/, role);
    await db.exec('reset role');
  }
  await db.query('delete from public.club_events where id = $1', [id]);
  assert.equal((await db.query('select count(*)::int as n from private.game_day_runs')).rows[0].n, 0);
});

// Ticket 12's proof: a page that talks the job into trying any of these gets a refusal.
test('the Watch key is refused: deleting an Event, the waitlist, sign-in accounts, stored files, comments', async () => {
  const refused = async (what, sql) => {
    await db.exec(`discard plans; set role watch; set request.jwt.claims = '{"role": "watch"}'`);
    try {
      await assert.rejects(db.query(sql), /permission denied|row-level security/, what);
    } finally {
      await db.exec('reset role; reset request.jwt.claims');
    }
  };
  await refused('delete an Event', 'delete from public.club_events');
  await refused('read waitlist emails', 'select email from public.waitlist');
  await refused('list sign-in accounts', 'select email from auth.users');
  await refused('delete a stored photo', 'delete from storage.objects');
  await refused("change a neighbour's comment", `update public.event_comments set body = 'x'`);
  await refused('see who is Going', 'select user_id from public.event_rsvps');
  await refused('rename a Place', `update public.places set name = 'x'`);
  await refused('rename a team', `update public.teams set name = 'x'`);
  await refused('put back a logo taken down', `update public.teams set logo_refused = '{}'`);
  await refused("put back a place's logo taken down", `update public.places set logo_refused = '{}'`);
  await refused('delete a logo source', `delete from storage.objects where bucket_id = 'place-sources'`);
  await refused("change a Place's Apple Maps id", `update public.places set apple_place_id = 'x'`);
  await refused('take a place photo down', `update public.place_photos set status = 'retired'`);
  await refused("decide a take-down (Jesse's Keep)", 'update public.photo_takedowns set kept_at = now()');
  await refused("put a file in another bucket (someone's photo)", `insert into storage.objects (bucket_id, name) values ('avatars', 'u1/a.jpg')`);
  await refused("read a neighbour's profile", 'select * from public.town_profiles');
});
