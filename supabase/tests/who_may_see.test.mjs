// Who may see an Event (BP app codebase-health-3 01): the Town feed, the Event calendar and a Town page ask one rule,
// private.events_shown_to, and the feed and calendar also private.events_hidden_by. The same Events run through each
// reader for the same neighbours, and each row says what each reader shows them. A Town page is its host's own page:
// what you muted and the rules of who an Event is for (college, middle school, a City meeting) don't reach it; the
// under-18 rules and closed sign-ups do (Jesse, 2026-11-28). PGlite, like the others: `npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';
import { signedIn } from './as.mjs';
import { townDay } from './town_day.mjs';

const db = await realDatabase();
const as = signedIn(db);
const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const [ADULT, TEEN, MIDDLE, COLLEGE] = [1, 2, 3, 4].map(id);
const CITY = 'City of St. Joseph';
const DAY = townDay(3);

async function reset() {
  await db.exec(`reset role; reset request.jwt.claims;
    delete from public.event_rsvps; delete from public.event_likes; delete from public.feed_actions;
    delete from public.feed_mutes; delete from public.town_follows; delete from public.club_events;
    delete from public.town_profiles; delete from auth.users;`);
  await people(db, ADULT, TEEN, MIDDLE, COLLEGE);
  const teen = `${Number(DAY.slice(0, 4)) - 15}-06-01`;
  for (const [who, interests, birthday] of [[ADULT, [], null], [TEEN, [], teen], [MIDDLE, ['middle_school'], null],
                                            [COLLEGE, ['college'], null]]) {
    await db.query('insert into public.town_profiles (user_id, interests, birthday) values ($1, $2, $3)',
                   [who, interests, birthday]);
  }
}

// An Event on the City's page, three days out, with an About and a place so the feed doesn't sink it.
async function add(title, more = {}) {
  const row = { what: null, activity_name: null, interests: null, ages: null, importance: null, signups: null, ...more };
  const { rows } = await db.query(
    `insert into public.club_events (title, event_date, start_time, source_name, status, kind, location, description,
                                     what, activity_name, interests, interests_tagged_at, ages, importance,
                                     signups_closed_by, created_at)
     values ($1, $2, '6 PM', $3, 'approved', 'event', 'Town hall', 'A neighbourly evening, open to everyone in town.',
             $4, $5, coalesce($6::text[], '{}'), case when $6::text[] is not null then now() end, $7, $8, $9, '2026-09-01 12:00-05')
     returning id`,
    [title, DAY, CITY, row.what, row.activity_name, row.interests, row.ages, row.importance, row.signups]);
  return rows[0].id;
}

const readers = {
  feed: async (who) => (await as(who, `select card->>'title' as title from public.get_town_feed(now())`)).map((r) => r.title),
  calendar: async (who) => (await as(who, 'select card->>\'title\' as title from public.get_town_calendar(now())'))
    .map((r) => r.title),
  page: async (who) => (await as(who, `select public.town_page('st-joseph-mn', 'city') as p`))[0].p.events
    .map((e) => e.title),
};

async function seen(who) {
  const out = {};
  for (const [name, read] of Object.entries(readers)) out[name] = new Set(await read(who));
  return out;
}

// One Event per rule, plus an ordinary one.
const EVENTS = [
  ['Bake sale', {}],
  ['Paint night', { signups: 'page' }],
  ['Campus mixer', { interests: ['social', 'college'] }],
  ['Girls Basketball · MS', { interests: ['watch_sports', 'middle_school'] }],
  // Kennedy's: no grade tag, "Quiz competition", only its activity says Knowledge Bowl (watch-every-place 50).
  ['Quiz day', { interests: ['games', 'families_kids'], what: 'Quiz competition', activity_name: 'Knowledge Bowl' }],
  ['Trivia night', { ages: '19+' }],
  ['Wine tasting 21+', {}],
  ['City Council', { importance: 1, interests: ['town_meetings'] }],
];

// Seen (S) or hidden (-) for the adult, the under-18, the one who picked Middle school and the one at college, in the
// Town feed and the Event calendar, then on the City's page.
const TABLE = {
  //                         feed and calendar   Town page
  'Bake sale':             ['S S S S',          'S S S S'],
  'Paint night':           ['- - - -',          '- - - -'],
  'Campus mixer':          ['- - - S',          'S S S S'],
  'Girls Basketball · MS': ['- - S -',          'S S S S'],
  'Quiz day':              ['- - S -',          'S S S S'],
  'Trivia night':          ['S - S S',          'S - S S'],
  'Wine tasting 21+':      ['S - S S',          'S - S S'],
  'City Council':          ['- - - -',          'S S S S'],
};

test('every reader shows each neighbour what the one rule lets them see', async () => {
  await reset();
  for (const [title, more] of EVENTS) await add(title, more);
  const who = [ADULT, TEEN, MIDDLE, COLLEGE];
  const got = [];
  for (const w of who) got.push(await seen(w));
  const wrong = [];
  for (const [title, [feedAndCalendar, page]] of Object.entries(TABLE)) {
    const want = { feed: feedAndCalendar, calendar: feedAndCalendar, page };
    for (const reader of Object.keys(readers)) {
      const row = got.map((g) => (g[reader].has(title) ? 'S' : '-')).join(' ');
      if (row !== want[reader]) wrong.push(`${title} in the ${reader}: ${row}, want ${want[reader]}`);
    }
  }
  assert.deepEqual(wrong, []);
});

test('Going or Hearted keeps a closed, college or middle school Event in the feed and the calendar', async () => {
  await reset();
  const ids = [];
  for (const [title, more] of EVENTS.slice(1, 5)) ids.push(await add(title, more));
  await db.query('insert into public.event_rsvps (event_id, user_id) values ($1, $3), ($2, $3)', [ids[0], ids[1], ADULT]);
  await db.query('insert into public.event_likes (event_id, user_id) values ($1, $3), ($2, $3)', [ids[2], ids[3], ADULT]);
  const got = await seen(ADULT);
  for (const reader of ['feed', 'calendar']) {
    assert.deepEqual([...got[reader]].sort(), ['Campus mixer', 'Girls Basketball · MS', 'Paint night', 'Quiz day'], reader);
  }
  // Sign-ups open again: back for everyone.
  await db.query('update public.club_events set signups_closed_by = null');
  for (const reader of ['feed', 'calendar']) assert.ok((await readers[reader](COLLEGE)).includes('Paint night'), reader);
});

// A school's info night, visit day or registration night (town-feed 109; Jesse, 2026-12-31, who got District 742's
// Middle Level Parent Info Night with no tie to its schools).
test('a school visit is for families, its level, and its school\'s followers, not the whole town', async () => {
  await reset();
  const [PARENT, HIGH, FOLLOWER] = [5, 6, 7].map(id);
  await people(db, PARENT, HIGH, FOLLOWER);
  for (const [who, interests] of [[PARENT, ['families_kids']], [HIGH, ['high_school']], [FOLLOWER, []]]) {
    await db.query('insert into public.town_profiles (user_id, interests) values ($1, $2)', [who, interests]);
  }
  await db.query(`insert into public.teams (id, name, short_name, school_name, local)
                  values ('north-junior-high', 'North Junior High', 'North Jr. High', 'North Junior High School', true)
                  on conflict (id) do nothing`);
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id)
                  select $1, 'team', uuid from public.teams where id = 'north-junior-high'`, [FOLLOWER]);
  const night = await add('Middle Level Parent Info Night', { interests: ['talks', 'middle_school'] });
  // Held at North, put on by the District: the school is its place's name, as the live one's.
  await db.query(`update public.club_events set school_visit = true, source_name = 'District 742',
                                                 location = 'North Junior High School, St. Cloud' where id = $1`, [night]);
  // Its own twin with no mark stays everyone's: the rule reads the mark, never the words.
  const open = await add('Open House Week', { interests: ['families_kids'] });
  await db.query(`update public.club_events set source_name = 'North Junior High School' where id = $1`, [open]);
  const sees = async (who) => {
    const got = { feed: await readers.feed(who), calendar: await readers.calendar(who) };
    for (const [reader, titles] of Object.entries(got)) assert.ok(titles.includes('Open House Week'), `${reader}: the open house is everyone's`);
    assert.equal(got.feed.includes('Middle Level Parent Info Night'), got.calendar.includes('Middle Level Parent Info Night'),
                 'the feed and the calendar agree');
    return got.feed.includes('Middle Level Parent Info Night');
  };
  assert.deepEqual([await sees(ADULT), await sees(COLLEGE), await sees(HIGH)], [false, false, false],
                   'no kids, no school followed; High school is not its level');
  assert.deepEqual([await sees(PARENT), await sees(MIDDLE), await sees(FOLLOWER)], [true, true, true],
                   'Families & kids, its level, and its school followed');
  // Talks picked is no way in: the live one carried it.
  await db.query(`update public.town_profiles set interests = '{talks}' where user_id = $1`, [ADULT]);
  assert.equal(await sees(ADULT), false, 'Talks does not bring it in');
  // Hearted, it stays.
  await db.query('insert into public.event_likes (event_id, user_id) values ($1, $2)', [night, ADULT]);
  assert.equal(await sees(ADULT), true, 'a Heart keeps it');
  // Signed out: nobody's.
  await db.exec('reset role; reset request.jwt.claims; set role anon');
  const { rows } = await db.query(`select card->>'title' as title from public.get_town_feed(now())`);
  await db.exec('reset role');
  assert.deepEqual(rows.map((r) => r.title), ['Open House Week'], 'signed out, only the open house');
});

test('a muted host and every date of a series said Not interested to leave the feed and the calendar, only for the one who asked, and stay on the host\'s own page', async () => {
  await reset();
  await add('Bake sale');
  const tree = await add('Tree lighting');
  await db.query(`update public.club_events set source_name = 'JoeTown' where id = $1`, [tree]);
  const fair = await add('Craft fair');
  const later = await add('Craft fair');
  await db.query(`update public.club_events set event_date = event_date + 7 where id = $1`, [later]);
  await db.query(`insert into public.feed_mutes (user_id, host, name) values ($1, 'JoeTown', 'JoeTown')`, [ADULT]);
  await db.query(`insert into public.feed_actions (user_id, item_id, action) values ($1, $2, 'not_interested')`, [ADULT, fair]);
  const got = await seen(ADULT);
  for (const reader of ['feed', 'calendar']) assert.deepEqual([...got[reader]], ['Bake sale'], reader);
  assert.deepEqual((await readers.page(ADULT)).sort(), ['Bake sale', 'Craft fair', 'Craft fair']);
  const calendar = async (who) => (await as(who, 'select card->>\'title\' as title from public.get_town_calendar(now())'))
    .map((r) => r.title).sort();
  assert.deepEqual(await calendar(ADULT), ['Bake sale']);
  assert.deepEqual(await calendar(TEEN), ['Bake sale', 'Craft fair', 'Craft fair', 'Tree lighting']);
  const joetown = (await as(ADULT, `select public.town_page('st-joseph-mn', 'town') as p`))[0].p.events.map((e) => e.title);
  assert.deepEqual(joetown, ['Tree lighting']);
});

test("in the feed a series' first date stands for the series: one an under-18 may not see keeps its later dates out too", async () => {
  await reset();
  await add('Trivia night', { ages: '19+' });
  const later = await add('Trivia night');
  await db.query(`update public.club_events set event_date = event_date + 7 where id = $1`, [later]);
  const feed = async (who) => (await readers.feed(who)).filter((t) => t === 'Trivia night').length;
  assert.equal(await feed(ADULT), 1, 'the series shows once, at its first date');
  assert.equal(await feed(TEEN), 0, 'its first date is 19+, so the series stays out for an under-18');
});
