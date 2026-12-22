// The Feed learns from taps (BP app feed-learns 06): a card carrying a key you act on (a tag, an Interest, a host or a
// place) rises, up to +2, under a picked Interest's 3; one you always pass sinks, to × 0.8 at the least, never hidden.
// Worked out at each read from your own last 60 days of taps. Run: `npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people, adminClaims } from './fixture.mjs';
import { townDay } from './town_day.mjs';

const db = await realDatabase();
const ADMIN = await adminClaims(db);
const YOU = '00000000-0000-0000-0000-00000000006a';
const OTHER = '00000000-0000-0000-0000-00000000006b';
const NOW = '2026-10-08 12:00';

async function reset() {
  await db.exec(`reset role; delete from public.feed_actions; delete from public.event_rsvps; delete from public.event_likes;
                 delete from public.club_events; delete from public.board_items; delete from public.town_profiles;
                 delete from public.news_actions; delete from public.news_views;
                 refresh materialized view private.town_key_rates;
                 reset request.jwt.claim.sub; reset request.jwt.claims;`);
  await people(db, YOU, OTHER);
}

// An Event at 7 PM on its day, from its own host unless it says, with its tags (private.card_tags) and Interests.
async function add(title, date, { host = title, tags = null, interests = null, kind = 'event', by = null } = {}) {
  await db.exec('reset role');
  const { rows: [{ id }] } = await db.query(
    `insert into public.club_events (kind, title, event_date, source_name, submitted_by, start_time, status, interests,
                                     interests_tagged_at, location, description, created_at)
     values ($1, $2, $3, $4, $5, case when $1 = 'event' then '7 PM' end, 'approved', coalesce($6, '{}'::text[]),
             case when $6::text[] is not null then now() end, 'Town hall',
             'A neighbourly evening, open to everyone in town.', '2026-09-01 12:00-05') returning id`,
    [kind, title, kind === 'event' ? date : null, kind === 'event' ? host : null, by, interests]);
  if (tags) await db.query(`insert into private.card_tags (event_id, words) values ($1, $2)`, [id, tags]);
  return id;
}
// Past cards that carry `tags`, each from its own host, `days` before NOW.
async function past(n, tags, { days = 5, interests = null, host = null } = {}) {
  const ids = [];
  for (let i = 0; i < n; i++)
    ids.push(await add(`${tags.join(' ')} ${i}`, '2026-10-01', { tags, interests, host: host ?? `Host ${tags[0]} ${i}` }));
  return ids;
}
// `who` did `action` on each card `days` before NOW: an open, a view or a share (feed_actions), Going or a Heart.
async function did(action, ids, { who = YOU, days = 5, at = null } = {}) {
  await db.exec('reset role');
  const when = at ?? `(('${NOW}'::timestamp at time zone 'America/Chicago') - interval '${days} days')`;
  for (const id of ids) {
    if (action === 'going' || action === 'heart')
      await db.query(`insert into public.${action === 'going' ? 'event_rsvps' : 'event_likes'} (event_id, user_id, created_at)
                      values ($1, $2, ${when})`, [id, who]);
    else
      await db.query(`insert into public.feed_actions (user_id, item_id, action, at) values ($1, $2, $3, ${when})`,
                     [who, id, action]);
  }
}

// n neighbours of the Town's rates (feed-learns 16), after YOU and OTHER: real accounts, each counted once.
async function neighbours(n) {
  const ids = Array.from({ length: n }, (_, i) => `00000000-0000-0000-0016-${String(i + 1).padStart(12, '0')}`);
  await people(db, ...ids);
  return ids;
}
// The Town's rate for a key, as the Feed reads it: null until enough people stand behind it.
async function townRate(key = 'poetry') {
  await db.exec('reset role; refresh materialized view private.town_key_rates');
  return (await db.query(`select cards, people, round(rate::numeric, 3)::float8 as rate from private.town_key_rates
                          where key = $1`, [key])).rows[0];
}

async function signIn(interests = []) {
  await db.exec('reset role');
  await db.query(`insert into public.town_profiles (user_id, interests) values ($1, $2)
                  on conflict (user_id) do update set interests = excluded.interests`, [YOU, interests]);
  await db.exec(`set role authenticated; set request.jwt.claim.sub = '${YOU}'; set request.jwt.claims = '${ADMIN}'`);
}

// Your feed at `at` (a Town time, else a timestamptz), each row with its card's title.
async function feed({ interests = [], at = NOW, news = false } = {}) {
  await signIn(interests);
  const now = at instanceof Date ? at.toISOString() : at;
  const { rows } = await db.query(
    `select coalesce(f.card->>'title', f.title) as title, f.kind, f.reason, f.reason_name, f.score
     from public.get_town_feed(case when $3 then $1::timestamptz else ($1::timestamp at time zone 'America/Chicago') end, $2) f`,
    [now, news, at instanceof Date]);
  await db.exec('reset role');
  return rows;
}
const byTitle = async (o) => Object.fromEntries((await feed(o)).map((r) => [r.title, r]));

test('four poetry opens lift a poetry card above an equal card, and one open only a little', async () => {
  await reset();
  const poems = await past(4, ['poetry']);
  await add('Poetry night', '2026-10-10', { tags: ['poetry'] });
  await add('Jazz night', '2026-10-10', { tags: ['jazz'] });
  assert.deepEqual((await feed()).map((r) => r.title), ['Jazz night', 'Poetry night'], 'equal: the title breaks the tie');
  await did('open', poems.slice(0, 1));
  const one = (await byTitle())['Poetry night'];
  await did('open', poems.slice(1));
  const rows = await feed();
  const four = rows.find((r) => r.title === 'Poetry night');
  assert.deepEqual(rows.map((r) => r.title), ['Poetry night', 'Jazz night']);
  assert.deepEqual([four.reason, four.reason_name, four.score.learnedKey], ['learned', 'poetry', 'tag: poetry']);
  assert.ok(one.score.learned > 0 && one.score.learned < four.score.learned / 3,
            `one open ${one.score.learned}, four ${four.score.learned}`);
  assert.ok(four.score.learned <= 2);
});

test('a card with 12 tags gets no more than its best match', async () => {
  await reset();
  const words = ['poetry', 'jazz', 'polka', 'author talk', 'books', 'choir', 'film', 'quilting', 'trivia', 'yoga', 'chess',
                 'pottery'];
  await did('open', await past(4, ['poetry']));
  for (const w of words.slice(1)) await did('open', await past(1, [w]));
  await add('Poetry night', '2026-10-10', { tags: ['poetry'] });
  await add('Everything night', '2026-10-10', { tags: words });
  const rows = await byTitle();
  assert.equal(rows['Everything night'].score.learned, rows['Poetry night'].score.learned);
  assert.equal(rows['Everything night'].score.learnedKey, 'tag: poetry');
});

test('a learned lift never beats a picked Interest', async () => {
  await reset();
  // As much as taps can teach: Going to ten poetry readings.
  await did('going', await past(10, ['poetry']));
  await add('Poetry night', '2026-10-10', { tags: ['poetry'] });
  await add('Band night', '2026-10-10', { interests: ['live_music'] });
  const rows = await feed({ interests: ['live_music'] });
  assert.deepEqual(rows.map((r) => [r.title, r.reason]), [['Band night', 'interest'], ['Poetry night', 'learned']]);
  assert.equal(rows[1].score.learned, 2, 'the full lift is 2');
});

test('a card you always pass sinks to × 0.8 at the least, and is never hidden', async () => {
  await reset();
  // Sixty jazz nights of one club seen and never touched.
  const seen = await past(60, ['jazz'], { host: 'Jazz club' });
  await did('view', seen);
  await add('Jazz night', '2026-10-10', { tags: ['jazz'], host: 'Jazz club' });
  await add('Movie night', '2026-10-10');
  // A card with a key you never met (a new host) doesn't sink: its best key is the Town's rate.
  await add('Jazz brunch', '2026-10-10', { tags: ['jazz'], host: 'Cafe' });
  const rows = await byTitle();
  assert.equal(rows['Jazz night'].score.learnedX, 0.8);
  assert.equal(rows['Jazz night'].score.learned, 0);
  assert.equal(rows['Jazz night'].reason, 'soon', 'a sink is never a reason');
  assert.equal(rows['Movie night'].score.learnedX, 1);
  assert.equal(rows['Jazz brunch'].score.learnedX, 1);
  assert.deepEqual(Object.keys(rows).sort(), ['Jazz brunch', 'Jazz night', 'Movie night']);
});

test('taps older than 60 days count for nothing', async () => {
  await reset();
  const poems = await past(4, ['poetry']);
  await add('Poetry night', '2026-10-10', { tags: ['poetry'] });
  await did('open', poems, { days: 61 });
  assert.equal((await byTitle())['Poetry night'].score.learned, 0);
  await db.exec(`delete from public.feed_actions`);
  await did('open', poems, { days: 59 });
  assert.ok((await byTitle())['Poetry night'].score.learned > 0);
});

test("a card's own taps never teach it, even when it names a team twice or a word twice", async () => {
  await reset();
  await db.exec('reset role');
  const { rows: [{ id: game }] } = await db.query(
    `insert into public.club_events (title, event_date, source_name, start_time, status, sport, team_ids, location,
                                     description, created_at, importance)
     values ('SJU Soccer intrasquad', '2026-10-10', 'SJU Athletics', '7 PM', 'approved', 'Soccer',
             array['saint-johns', 'saint-johns'], 'Field', 'Blue against white.', '2026-09-01 12:00-05',
             -- Big, so it reaches a Feed that follows no team (game-card 38).
             4) returning id`);
  const poem = await add('Poetry night', '2026-10-10', { tags: ['poetry', 'poetry'], interests: ['books', 'books'] });
  await did('heart', [game, poem]);
  const rows = await byTitle();
  assert.deepEqual([rows['SJU Soccer intrasquad'].score.learned, rows['Poetry night'].score.learned], [0, 0]);
});

test('a tap counts at the very next read', async () => {
  await reset();
  const [poem] = await past(1, ['poetry']);
  await add('Poetry night', '2026-10-10', { tags: ['poetry'] });
  assert.equal((await byTitle())['Poetry night'].score.learned, 0);
  await did('open', [poem], { days: 0 });
  assert.equal((await byTitle())['Poetry night'].reason, 'learned');
});

test("another person's taps move my Feed only through the Town's rates", async () => {
  await reset();
  // The Town's rates are worked out every 10 minutes from the last 60 days of now, so this story is dated from today.
  const now = new Date();
  const ago = (d) => `(now() - interval '${d} days')`;
  const poems = await past(8, ['poetry']);
  await add('Poetry night', townDay(3), { tags: ['poetry'] });
  // Ten neighbours open two readings each: enough people for poetry's own Town rate (feed-learns 16).
  const town = await neighbours(10);
  for (const [i, who] of town.entries()) await did('open', [poems[i % 8], poems[(i + 1) % 8]], { who, at: ago(2) });
  assert.equal((await byTitle({ at: now }))['Poetry night'].score.learned, 0, 'their opens are not mine');
  await did('open', poems.slice(0, 1), { at: ago(2) });
  const before = (await byTitle({ at: now }))['Poetry night'].score.learned;
  assert.ok(before > 0, 'my one open lifts it');
  // Once the Town's rates are refreshed, poetry is opened a lot by everyone, so my one open says less about me.
  await db.exec('refresh materialized view private.town_key_rates');
  const after = (await byTitle({ at: now }))['Poetry night'].score.learned;
  assert.ok(after < before, `${after} after the Town's rates, ${before} before`);
});

// feed-learns 12: a proof account or a simulator sign-up carries the Test mark, in app_metadata since loopholes 24.
test("a test install's taps never reach the Town's rates", async () => {
  await reset();
  const SIM = '00000000-0000-0000-0000-00000000006e';
  await people(db, SIM);
  await db.query(`update auth.users set raw_app_meta_data = '{"test": true}' where id = $1`, [SIM]);
  await did('open', await past(8, ['poetry']), { who: SIM, at: `(now() - interval '2 days')` });
  const town = async () => {
    await db.exec('reset role; refresh materialized view private.town_key_rates');
    return (await db.query(`select kind, key, cards from private.town_key_rates order by kind, key`)).rows;
  };
  assert.deepEqual(await town(), [{ kind: '', key: '', cards: 0 }], 'eight opens, none of them the Town\'s');
  // The same opens from an account with no mark are the Town's.
  await db.query(`update auth.users set raw_app_meta_data = '{}' where id = $1`, [SIM]);
  assert.deepEqual((await town()).find((r) => r.key === 'poetry'), { kind: 'tag', key: 'poetry', cards: 8 });
});

// feed-learns 16: the one who taps the most counted every card, and one account set a host's Town rate alone.
test('a busy neighbour counts once: as much as one who met five cards, never more', async () => {
  await reset();
  const ago = (d) => `(now() - interval '${d} days')`;
  const poems = await past(30, ['poetry']);
  // Ten neighbours each open one reading and pass another: 0.3 and -0.1, a rate of 0.1.
  for (const [i, who] of (await neighbours(10)).entries()) {
    await did('open', [poems[2 * i]], { who, at: ago(2) });
    await did('view', [poems[2 * i + 1]], { who, at: ago(2) });
  }
  assert.deepEqual(await townRate(), { cards: 20, people: 10, rate: 0.1 });
  // One account goes to five readings, then to all thirty: worth 1 each.
  await did('going', poems.slice(0, 5), { who: OTHER, at: ago(1) });
  const five = await townRate();
  await did('going', poems.slice(5), { who: OTHER, at: ago(1) });
  const thirty = await townRate();
  assert.equal(five.rate, 0.28, 'ten people at 0.1 with weight 2, one at 1 with weight 5: (2 + 5) / 25');
  assert.deepEqual([thirty.cards, thirty.people, thirty.rate], [50, 11, 0.28], 'thirty cards weigh what five did');
});

test("a key takes its own Town rate only with 10 neighbours behind it, and the Town's only with 10", async () => {
  await reset();
  const ago = (d) => `(now() - interval '${d} days')`;
  const poems = await past(30, ['poetry']);
  // Nine neighbours open three readings each: 27 cards, but nine people.
  const town = await neighbours(10);
  for (const [i, who] of town.slice(0, 9).entries()) await did('open', poems.slice(3 * i, 3 * i + 3), { who, at: ago(2) });
  assert.deepEqual(await townRate(), { cards: 27, people: 9, rate: null }, "nine people's taps are too few to be the Town's");
  assert.equal((await townRate('')).rate, null, 'and the Town as a whole has nine too');
  await did('open', [poems[27]], { who: town[9], at: ago(2) });
  assert.deepEqual(await townRate(), { cards: 28, people: 10, rate: 0.3 });
  assert.equal((await townRate('')).rate, 0.3);
});

test('the reason names the best key: a tag, a host, a place', async () => {
  await reset();
  await did('open', await past(4, ['poetry']));
  await did('open', await past(1, ['books'], { host: 'Library' }));
  await add('Poetry at the library', '2026-10-10', { tags: ['poetry', 'books'], host: 'Library' });
  await add('Library sale', '2026-10-10', { tags: ['sale'], host: 'Library' });
  await db.query(`insert into public.places (lat, lon, family, name, entry_id) values (45.56, -94.32, 'business', 'Pantown Brewing', 'pantown')`);
  const brewery = await add('Brewery night', '2026-10-09', { tags: ['beer'], host: 'Brew club' });
  await db.query(`update public.club_events set place_entry_id = 'pantown' where id = $1`, [brewery]);
  const [pint] = await past(1, ['ale'], { host: 'Ale club' });
  await db.query(`update public.club_events set place_entry_id = 'pantown' where id = $1`, [pint]);
  await did('going', [pint]);
  // A place id with no Place page has no name to give, so it teaches nothing.
  const pop = await add('Pop-up night', '2026-10-09', { tags: ['pop-up'], host: 'Pop club' });
  const [last] = await past(1, ['market'], { host: 'Market club' });
  await db.query(`update public.club_events set place_entry_id = 'nowhere' where id = any($1)`, [[pop, last]]);
  await did('going', [last]);
  const rows = await byTitle();
  assert.equal(rows['Pop-up night'].score.learned, 0);
  assert.deepEqual(['Poetry at the library', 'Library sale', 'Brewery night'].map((t) => [rows[t].reason, rows[t].reason_name]),
                   [['learned', 'poetry'], ['learned', 'Library'], ['learned', 'Pantown Brewing']]);
  await db.exec(`reset role; delete from public.places where entry_id = 'pantown'`);
});

test("a post's learned lift works like an Event's", async () => {
  await reset();
  const [SAM, LIZ] = ['00000000-0000-0000-0000-00000000006c', '00000000-0000-0000-0000-00000000006d'];
  await people(db, SAM, LIZ);
  await db.query(`insert into public.town_profiles (user_id, display_name) values ($1, 'Sam Lee'), ($2, 'Liz Ray')`, [SAM, LIZ]);
  const old = [];
  for (const w of ['Snow!', 'Sledding?', 'Lost cat', 'Found cat'])
    old.push(await add(w, null, { kind: 'post', by: SAM }));
  await db.query(`update public.club_events set created_at = $1::timestamptz - interval '20 days' where id = any($2)`,
                 ['2026-10-08 12:00-05', old]);
  await did('open', old);
  for (const [by, words] of [[SAM, 'Bake sale at mine'], [LIZ, 'Anyone have a ladder']]) {
    const id = await add(words, null, { kind: 'post', by });
    await db.query(`update public.club_events set created_at = '2026-10-08 09:00-05' where id = $1`, [id]);
  }
  const rows = (await feed({ news: true })).filter((r) => r.kind === 'post');
  assert.deepEqual(rows.map((r) => [r.title, r.reason, r.reason_name]),
                   [['Bake sale at mine', 'learned', 'Sam Lee'], ['Anyone have a ladder', null, null]]);
});

test('News from a place you often open takes your interests\' rank and says so', async () => {
  await reset();
  const story = async (title, source, hours) => {
    const { rows: [{ id }] } = await db.query(
      `insert into public.board_items (title, blurb, category, source_name, source_url, status, published_at)
       values ($1, 'In a line.', 'business', $2, 'https://www.instagram.com/p/x/', 'published',
               ('${NOW}'::timestamp at time zone 'America/Chicago') - make_interval(hours => $3)) returning id`,
      [title, source, hours]);
    return id;
  };
  const opened = [await story('Old special', 'Milk & Honey', 90), await story('Older special', 'Milk & Honey', 100)];
  for (const id of opened)
    await db.query(`insert into public.news_actions (user_id, item_id, action, at)
                    values ($1, $2, 'open', ('${NOW}'::timestamp at time zone 'America/Chicago') - interval '3 days')`,
                   [YOU, id]);
  await db.query(`insert into public.news_views (user_id, item_id, at)
                  select $1, unnest($2::uuid[]), ('${NOW}'::timestamp at time zone 'America/Chicago') - interval '3 days'`,
                 [YOU, opened]);
  await story('New scoop', 'Milk & Honey', 5);
  await story('New menu', 'Other cafe', 1);
  for (let i = 0; i < 5; i++) await add(`Event ${i}`, '2026-10-10');
  const rows = (await feed({ news: true })).filter((r) => r.kind === 'news');
  assert.deepEqual(rows.map((r) => [r.title, r.reason, r.reason_name]).slice(0, 1),
                   [['New scoop', 'learned', 'Milk & Honey']], 'newer, but a place you never opened waits');
});

// feed-learns 19: the rebuild reads everyone's 60 days of taps, so it runs hourly, not every 10 minutes.
test("the Town's rates rebuild hourly, and the hourly job still refreshes them", async () => {
  await reset();
  const { rows: [job] } = await db.query(`select sched, cmd from fake.schedules where name = 'town-key-rates'`);
  assert.equal(job.sched, '5 * * * *', 'five past every hour');
  await did('open', await past(3, ['poetry']), { who: OTHER, at: `(now() - interval '2 days')` });
  const poetry = async () => (await db.query(`select cards from private.town_key_rates where key = 'poetry'`)).rows[0]?.cards;
  assert.equal(await poetry(), undefined, 'not in the rates before the job runs');
  await db.exec(`reset role; ${job.cmd}`);
  assert.equal(await poetry(), 3, "the job's own command puts the new opens in");
});
