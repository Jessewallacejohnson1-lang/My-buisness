// Stories for the morning writer's database half (supabase/migrations/*_apply_judged*.sql, *_writer_wins.sql), run
// in PGlite. It holds no rule of the plan's (BP app codebase-health-3 04): which writer wins on each fact of a listed
// Event is sources/scripts/writer_wins.py's, tested there. Here: it writes what it is sent as given and refuses a
// malformed row; a found event its schedule dropped is marked cancelled, never deleted, and comes back (BP app
// docs/plans/watch-every-place, ticket 11); its title stays as written, since the app shows the Canceled tag (ticket
// 12). Run: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';

test('a dropped game is marked cancelled once, and restored by a re-read or another mention', async () => {
  const db = await realDatabase();
  const game = (day) => [{ plan: 2, status: 'approved', title: 'Sartell Volleyball vs ROCORI', event_date: day,
    start_time: '7 PM', end_at: null, all_day: false, location: 'ROCORI High School, Cold Spring',
    description: null, source_name: 'ROCORI High School', source_url: 'u',
    source_uid: 'mshsl:153:rocori|sartell:1', category: 'watch_sports', shows_from: '2026-10-06' }];
  const apply = async (...lists) => (await db.query(
    `select public.apply_judged(${lists.map((_, i) => `$${i + 1}`).join(', ')}) as r`,
    lists.map((l) => JSON.stringify(l)))).rows[0].r;
  const row = async () => (await db.query(
    `select title, event_date::text as day, cancelled_at is not null as off from public.club_events`)).rows;

  // A call with the four lists it always took still works.
  assert.equal((await apply(game('2026-10-20'), [], [], [])).events, 1);
  const { rows: [{ id }] } = await db.query('select id from public.club_events');
  assert.equal((await apply([], [], [], [], [id], [])).cancelled, 1);
  assert.deepEqual(await row(), [{ title: 'Sartell Volleyball vs ROCORI', day: '2026-10-20', off: true }]);
  assert.equal((await apply([], [], [], [], [id], [])).cancelled, 0, 'marked once');
  // Its own source lists it again, a day later: the plan sends the new day and the restore.
  await apply(game('2026-10-21'), [], [], [], [], [id]);
  assert.deepEqual(await row(), [{ title: 'Sartell Volleyball vs ROCORI', day: '2026-10-21', off: false }]);
  // Back on through another school's mention.
  await apply([], [], [], [], [id], []);
  assert.equal((await apply([], [], [], [], [], [id])).restored, 1);
  assert.deepEqual(await row(), [{ title: 'Sartell Volleyball vs ROCORI', day: '2026-10-21', off: false }]);

  // Every found event knows the place it is at (Jesse, 2026-10-16), and a listed Event keeps each column the plan
  // didn't send.
  const placed = (day) => game(day).map((g) => ({ ...g, place_entry_id: 'rocori-high-school' }));
  await apply(placed('2026-10-21'), [], [], []);
  const place = async () => (await db.query('select place_entry_id as p from public.club_events')).rows[0].p;
  assert.equal(await place(), 'rocori-high-school');
  await apply(game('2026-10-21'), [], [], []);
  assert.equal(await place(), 'rocori-high-school', 'a column left out stays');

  // A new team takes the short name the writer gives it, and one that exists keeps its own (game-card 16).
  await db.exec('alter table public.club_events enable trigger game_waits_for_logos');
  await db.exec(`insert into public.teams (id, name, short_name) values ('kept-team', 'Kept Team', 'Kept')`);
  const named = placed('2030-01-07').map((g) => ({ ...g, source_uid: 'bound:short', sport: 'Boys Basketball · JV',
    team_ids: ['litchfield-dassel-cokato', 'kept-team'], team_names: ['Litchfield-Dassel-Cokato', 'Kept Team'],
    team_shorts: ['Litchfield', 'Kept Team'] }));
  await apply(named, [], [], []);
  assert.deepEqual((await db.query(`select id, name, short_name from public.teams
                                    where id in ('litchfield-dassel-cokato', 'kept-team') order by id`)).rows,
    [{ id: 'kept-team', name: 'Kept Team', short_name: 'Kept' },
     { id: 'litchfield-dassel-cokato', name: 'Litchfield-Dassel-Cokato', short_name: 'Litchfield' }]);
  // It waits until both teams have logos, whatever writes it, then shows; a taken-down logo sends it back (Jesse, 2026-11-05).
  const status = async () => (await db.query(`select status from public.club_events where source_uid = 'bound:short'`)).rows[0].status;
  assert.equal(await status(), 'waiting_logo', 'a new team has no logo');
  await apply(named, [], [], []);
  assert.equal(await status(), 'waiting_logo', 'a re-read keeps it waiting');
  await db.exec(`update public.teams set logo_url = 'l' where id = 'kept-team'`);
  assert.equal(await status(), 'waiting_logo', 'one logo is not both');
  await db.exec(`update public.teams set logo_url = 'l' where id = 'litchfield-dassel-cokato'`);
  assert.equal(await status(), 'approved', 'both logos show it');
  await apply(named, [], [], []);
  assert.equal(await status(), 'approved', 'a re-read leaves it showing');
  await db.exec(`update public.teams set logo_url = null where id = 'kept-team'`);
  assert.equal(await status(), 'waiting_logo', 'a logo taken down hides it again');
  await db.exec(`update public.club_events set status = 'rejected' where source_uid = 'bound:short'`);
  await db.exec(`update public.teams set logo_url = 'l' where id = 'kept-team'`);
  assert.equal(await status(), 'rejected', "a decline stands");
  // Middle school or younger shows with a letter; 9th grade and up waits (Jesse, 2026-11-05).
  await db.exec(`update public.club_events set status = 'approved' where source_uid = 'bound:short'`);
  await db.exec(`update public.teams set logo_url = null where id = 'kept-team'`);
  for (const [sport, want] of [['Girls Basketball · 7th Grade', 'approved'], ['Boys Swim · MS', 'approved'],
    ['Girls Basketball · Middle school', 'approved'], ['MS Coed Wrestling', 'approved'], ['Boys Basketball · 6th', 'approved'],
    ['Boys Basketball · 9th Grade', 'waiting_logo'], ['Boys Basketball · JV', 'waiting_logo'], ['Boys Basketball · C-squad', 'waiting_logo'],
    ['Boys Basketball', 'waiting_logo'], ['Adapted Floor Hockey', 'waiting_logo']]) {
    await db.query(`update public.club_events set sport = $1 where source_uid = 'bound:short'`, [sport]);
    assert.equal(await status(), want, sport);
  }
  await db.exec('alter table public.club_events disable trigger game_waits_for_logos');
  await db.exec(`delete from public.club_events where source_uid = 'bound:short'`);
  await db.exec(`delete from public.teams where id in ('litchfield-dassel-cokato', 'kept-team')`);

  // A game names its sport and two teams (game-card 01): a team it hasn't seen gets its row, no
  // logo or color yet, and one already there keeps its own; a re-read without the game clears it.
  const seeded = (await db.query('select id from public.teams')).rows.map((r) => r.id);
  await db.exec(`insert into public.teams (id, name, short_name, color) values ('sartell', 'Sartell', 'Sartell', '#1A4C9C')`);
  const teamed = (day) => placed(day).map((g) => ({ ...g, sport: 'Volleyball', team_ids: ['rocori', 'sartell'],
    team_names: ['ROCORI', 'Sartell'], occasion: 'Senior Night' }));
  await apply(teamed('2026-10-21'), [], [], []);
  assert.deepEqual((await db.query(`select sport, team_ids, occasion from public.club_events`)).rows,
                   [{ sport: 'Volleyball', team_ids: ['rocori', 'sartell'], occasion: 'Senior Night' }]);
  assert.deepEqual((await db.query(`select id, name, short_name, color from public.teams where id <> all($1) order by id`, [seeded])).rows,
                   [{ id: 'rocori', name: 'ROCORI', short_name: 'ROCORI', color: null },
                    { id: 'sartell', name: 'Sartell', short_name: 'Sartell', color: '#1A4C9C' }]);
  await apply(placed('2026-10-21').map((g) => ({ ...g, sport: null, team_ids: null, occasion: null })), [], [], []);
  assert.deepEqual((await db.query(`select sport, team_ids, occasion from public.club_events`)).rows,
                   [{ sport: null, team_ids: null, occasion: null }], 'a game read wrong once clears when the plan says so');
  await assert.rejects(db.exec(`update public.club_events set team_ids = array['a']`), /team_ids_pair/);

  // News carries its interests and the place that posted it (town-feed 35); a re-read keeps the
  // interests it had and takes the place again, and a writer from before them changes neither.
  const special = (more = {}) => [{ title: 'Flight Friday', blurb: 'Four scoops for $5 on Fridays.', category: 'business',
    source_name: 'The Wandering Cow', source_url: 'https://www.instagram.com/p/x/', tier: 1, status: 'published',
    starts_at: null, ...more }];
  const stored = async () => (await db.query(
    `select interests, place_entry_id as place, status from public.board_items where title = 'Flight Friday'`)).rows;
  assert.equal((await apply([], [], [], special({ interests: ['dining'], place_entry_id: 'cow-wandering' }))).news, 1);
  assert.deepEqual(await stored(), [{ interests: ['dining'], place: 'cow-wandering', status: 'published' }]);
  // Its last day comes with it (BP app town-feed 49), and a re-read that gives none keeps it.
  const lastDay = async () => (await db.query(
    `select ends_on::text as d from public.board_items where title = 'Flight Friday'`)).rows[0].d;
  await apply([], [], [], special({ ends_on: '2026-11-29' }));
  assert.equal(await lastDay(), '2026-11-29');
  await apply([], [], [], special());
  assert.equal(await lastDay(), '2026-11-29');
  // A closing goes up when it says (BP app town-feed 50): a re-read leaves that alone, one inside its week goes up
  // now, and a story with no such day goes up now too.
  const up = async (title) => (await db.query(
    `select published_at, published_at <= now() as is_up from public.board_items where title = $1`, [title])).rows[0];
  const later = new Date(Date.now() + 13 * 864e5).toISOString();
  const closing = (title, shows_from, more = {}) => special({ title, shows_from, starts_at: later, ...more });
  await apply([], [], [], closing('Offices Closed', later));
  const held = await up('Offices Closed');
  assert.equal(held.published_at.toISOString(), later);
  assert.equal(held.is_up, false);
  await apply([], [], [], closing('Offices Closed', later, { blurb: 'Thursday, Nov 26' }));
  assert.equal((await up('Offices Closed')).published_at.toISOString(), later, 'a re-read leaves it');
  await apply([], [], [], closing('Library Closed', new Date(Date.now() - 864e5).toISOString()));
  assert.equal((await up('Library Closed')).is_up, true, 'inside its week, it goes up now');
  assert.equal((await up('Flight Friday')).is_up, true);
  await apply([], [], [], special({ interests: ['coffee'], place_entry_id: 'cow-wandering' }));
  await apply([], [], [], special());
  assert.deepEqual(await stored(), [{ interests: ['dining'], place: 'cow-wandering', status: 'published' }]);

  // The save says which items it added, by their place in its lists (smooth-mornings 05): every other Event
  // was merged into one already listed. Its counts stay as they were.
  const hayride = placed('2026-10-22').map((g) => ({ ...g, title: 'Haunted Hayride', source_uid: 'hay:1' }));
  const post = { blurb: 'Boo baskets are back.', category: 'business', source_name: 'White Peony Boutique',
    source_url: 'https://www.instagram.com/p/DeBoo/', tier: 1, status: 'published', starts_at: null };
  const first = await apply([...hayride, ...placed('2026-10-21')], [], [], [{ ...post, title: 'Boo baskets for Halloween' }]);
  assert.deepEqual([first.events, first.news, first.added], [2, 1, { events: [0], news: [0] }]);

  // The plan decides which News is a repeat, by title and by link (write_judged.repeat_of, codebase-health-2
  // 04), and the save writes what it is sent: the same post under another title is added, and a writer still
  // sending own_link changes nothing. The safety net stays: a title its source already has (any case, the same
  // day) is written over that News, not added, so a slip in the plan can't flood the Town feed.
  const again = await apply(hayride, [], [], [{ ...post, title: 'Halloween boo baskets are back', own_link: true },
    { ...post, title: 'BOO BASKETS FOR HALLOWEEN', blurb: 'One more week.', source_url: 'https://www.instagram.com/p/DeBoo2/' }]);
  assert.deepEqual([again.events, again.news, again.added], [1, 2, { events: [], news: [0] }]);
  assert.deepEqual((await db.query(`select title, blurb from public.board_items
    where source_name = 'White Peony Boutique' order by title`)).rows,
                   [{ title: 'Boo baskets for Halloween', blurb: 'One more week.' },
                    { title: 'Halloween boo baskets are back', blurb: 'Boo baskets are back.' }]);
  assert.deepEqual((await apply([], [], [], [])), { events: 0, news: 0, mentions: 0, published_by_mention: 0,
                                                     cancelled: 0, restored: 0, added: { events: [], news: [] } });

  const { rows: [{ n }] } = await db.query(`select count(*)::int as n from pg_proc where proname = 'apply_judged'`);
  assert.equal(n, 1, 'one apply_judged, no second one with four lists');
  // The writer's list runs from the Town's yesterday on, and the game above has a fixed date: today it is.
  await db.exec(`update public.club_events set event_date = (now() at time zone 'America/Chicago')::date`);
  assert.ok('cancelled_at' in (await db.query('select public.listed_for_writer() as l')).rows[0].l[0]);
  // Its own link and price, which a host's Facebook re-read must not take from its web page (BP app data-audit 01).
  const [own] = (await db.query('select public.listed_for_writer() as l')).rows[0].l;
  assert.ok('source_url' in own && 'price' in own, Object.keys(own).join(', '));
  // A show still running is listed with its last day, though it opened weeks ago (loopholes 21).
  await db.exec(`update public.club_events set event_date = (now() at time zone 'America/Chicago')::date - 20,
    end_at = now() + interval '30 days'`);
  const [show] = (await db.query('select public.listed_for_writer() as l')).rows[0].l;
  assert.ok(show && show.end_at, 'a running show reaches the writer');
});

// The plan decides; the save writes what it is sent (BP app codebase-health-3 04): a listed Event takes each column
// sent, as given, even one that empties a fact, and keeps each column left out; a new one is added whole; a malformed
// row is refused, and nothing of that call is written.
test('the save writes a listed Event as given, and refuses a malformed one', async () => {
  const db = await realDatabase();
  const apply = (events) => db.query('select public.apply_judged($1, $2, $3, $4) as r',
    [JSON.stringify(events), '[]', '[]', '[]']).then((r) => r.rows[0].r);
  const key = { plan: 2, source_name: 'Milk & Honey Ciders', source_uid: 'bingo' };
  const bingo = { status: 'approved', title: 'Plant Bingo', event_date: '2026-12-04', start_time: '4 PM', end_at: null,
    all_day: false, location: 'Milk & Honey Ciders', description: 'Plant bingo for Angel Reins Stable.', price: '$30',
    source_url: 'u', category: 'bars', shows_from: '2026-11-20', ...key };
  const row = async () => (await db.query(`select title, event_date::text as day, description, price, ages, category,
    about_written_at is not null as ours, photo_checked_at is not null as looked from public.club_events`)).rows;
  assert.deepEqual((await apply([bingo])).added, { events: [0], news: [] });
  await db.exec(`update public.club_events set about_written_at = now(), photo_checked_at = now(), ages = '21+'`);
  // The plan's change: a shorter About over ours (the host's words changed), no price, a new cover's look asked.
  const r = await apply([{ ...key, description: 'Bingo.', about_written_at: null, price: null, photo_checked_at: null }]);
  assert.deepEqual([r.events, r.added], [1, { events: [], news: [] }]);
  assert.deepEqual(await row(), [{ title: 'Plant Bingo', day: '2026-12-04', description: 'Bingo.', price: null, ages: '21+',
    category: 'bars', ours: false, looked: false }], 'each column sent as given, each left out kept');
  // A whole row under a listed key is that row's change, every column as given: no rule here decides between writers.
  await apply([{ ...bingo, title: 'Bingo Again', category: 'live_music' }]);
  assert.equal((await row())[0].title, 'Bingo Again', 'a whole row under a listed key is that row\'s change');
  // The last day to sign up (watch-every-place 51): written as sent, kept when a change leaves it out.
  await apply([{ ...key, signup_by: '2026-12-01' }]);
  await apply([{ ...key, title: 'Bingo Again' }]);
  assert.equal((await db.query(`select signup_by::text as d from public.club_events`)).rows[0].d, '2026-12-01');
  await apply([{ ...bingo, source_uid: 'later', title: 'Later Bingo', signup_by: '2026-12-02' }]);
  assert.equal((await db.query(`select signup_by::text as d from public.club_events where source_uid = 'later'`)).rows[0].d,
    '2026-12-02', 'a new Event is added with it');
  await db.exec(`delete from public.club_events where source_uid = 'later'`);
  // A meet's schools (town-feed 95): written as sent, kept when a change leaves them out.
  await apply([{ ...key, meet_teams: ['apollo', 'tech'] }]);
  await apply([{ ...key, title: 'Bingo Again' }]);
  assert.deepEqual((await db.query(`select meet_teams from public.club_events`)).rows[0].meet_teams, ['apollo', 'tech']);
  await assert.rejects(apply([{ ...key, ages: 'all ages' }, { ...bingo, source_uid: 'other', title: 'Other' }]),
    /club_events_ages_shape/, 'a malformed row is refused');
  assert.equal((await db.query('select count(*)::int as n from public.club_events')).rows[0].n, 1, 'and nothing of it is written');
  // listed_for_writer hands over the judge's fixes: each field with the value it replaced, the earliest per field.
  const { rows: [{ id }] } = await db.query(`update public.club_events set event_date = (now() at time zone 'America/Chicago')::date
    returning id`);
  await db.query(`insert into public.feed_judgments (event_id, title, read_as, outcome, was, judged_at) values
    ($1, 't', 'r', 'fixed', '{"location": "The La", "title": "Bingo"}', now() - interval '2 days'),
    ($1, 't', 'r', 'fixed', '{"location": "The La Playette"}', now() - interval '1 day'),
    ($1, 't', 'r', 'fine', '{"price": "$5"}', now())`, [id]);
  const [listed] = (await db.query('select public.listed_for_writer() as l')).rows[0].l;
  assert.deepEqual(listed.judge_was, { location: 'The La', title: 'Bingo' });
  for (const k of ['description', 'about_written_at', 'source_words', 'photo_checked_at', 'ages', 'signup_by', 'for_gender',
    'collab_entry_ids', 'followers_only', 'activity_team', 'activity_name', 'sport', 'team_ids', 'meet_teams', 'occasion',
    'place_entry_id']) {
    assert.ok(k in listed, `the plan decides from ${k}`);
  }
});

// Either go-live order is safe (code review of codebase-health-3 04): a morning script from before the plan decided
// sends a listed Event whole, for the database to judge, and this step would write it as given. Every Event the plan
// sends says "plan": 2; a call with one that doesn't is refused whole, so rolling the scripts back alone can't write
// over a row. And a status is checked against the row as it is now: an admin's decline made after the plan read the
// row stands, as p_upgrades' does.
test('an old script\'s whole row is refused, and an admin\'s call made since the plan read stands', async () => {
  const db = await realDatabase();
  const apply = (events) => db.query('select public.apply_judged($1, $2, $3, $4) as r',
    [JSON.stringify(events), '[]', '[]', '[]']).then((r) => r.rows[0].r);
  const key = { source_name: 'Milk & Honey Ciders', source_uid: 'bingo' };
  const bingo = { status: 'pending', title: 'Plant Bingo', event_date: '2026-12-04', start_time: '4 PM', end_at: null,
    all_day: false, location: 'Milk & Honey Ciders', description: 'Plant bingo for Angel Reins Stable.', source_url: 'u',
    category: 'bars', shows_from: '2026-11-20', ...key };
  await apply([{ plan: 2, ...bingo }]);
  const row = async () => (await db.query('select status, description from public.club_events')).rows[0];

  // The old script re-reads it with a shorter About, whole and unmarked: refused, nothing written, new Events with it.
  await assert.rejects(apply([{ ...bingo, description: 'Bingo.' }, { plan: 2, ...bingo, source_uid: 'quiz', title: 'Trivia' }]),
    /before codebase-health-3 04/);
  assert.deepEqual(await row(), { status: 'pending', description: 'Plant bingo for Angel Reins Stable.' });
  assert.equal((await db.query('select count(*)::int as n from public.club_events')).rows[0].n, 1, 'nothing of that call');

  // The plan read it pending and sends approved; an admin declined it meanwhile: the decline stands.
  await db.exec(`update public.club_events set status = 'rejected', review_reason = 'other'`);
  await apply([{ plan: 2, ...key, status: 'approved' }]);
  assert.equal((await row()).status, 'rejected', 'an admin\'s decline made since the read stands');
  // A misread's decline goes back to pending when the plan says its source changed it, and not over a not_event.
  await apply([{ plan: 2, ...key, status: 'pending' }]);
  assert.equal((await row()).status, 'pending');
  await db.exec(`update public.club_events set status = 'rejected', review_reason = 'not_event'`);
  await apply([{ plan: 2, ...key, status: 'pending' }]);
  assert.equal((await row()).status, 'rejected', 'not an Event stays out');
  // An admin approved it meanwhile: the plan's pending (read when it was a declined misread) doesn't take it down.
  await db.exec(`update public.club_events set status = 'approved', review_reason = null`);
  await apply([{ plan: 2, ...key, status: 'pending' }]);
  assert.equal((await row()).status, 'approved', 'an admin\'s approve made since the read stands');
  // Pending, nobody's call: the plan's approved puts it up.
  await db.exec(`update public.club_events set status = 'pending'`);
  await apply([{ plan: 2, ...key, status: 'approved' }]);
  assert.equal((await row()).status, 'approved');
});
