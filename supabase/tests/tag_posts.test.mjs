// Fixed stories for a #tag's own page (supabase/migrations/*_tag_posts*.sql, BP app town-feed 63): every post that
// carries the tag, in its own words or in a shown comment on it (break-it 53), newest first, at any age, with the
// Town feed's rules on who sees what. Run in PGlite:
// `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';

const db = await realDatabase();
const ME = '00000000-0000-0000-0000-0000000000b2';
const PAL = '00000000-0000-0000-0000-0000000000d4';
const YOU = '00000000-0000-0000-0000-0000000000c3';
await people(db, ME, PAL, YOU);
await db.query(`insert into public.town_profiles (user_id, display_name) values
  ($1, 'Marlene Ostendorf'), ($2, 'Sam Rivera'), ($3, 'Ana Nguyen')`, [ME, PAL, YOU]);
await db.exec(`insert into private.friendships (a, b, requested_by) values ('${[ME, PAL].sort().join("', '")}', '${ME}')`);
let n = 0;

async function as(role, sub) {
  await db.exec(`reset role; set role ${role};`);
  await db.query(`select set_config('request.jwt.claims', $1, false)`, [sub ? JSON.stringify({ sub, role, is_anonymous: false }) : '']);
}

/** An approved post of `who`'s, `hours` old, unless `extra` says otherwise. */
async function posted(who, words, hours, extra = {}) {
  await db.exec('reset role');
  const id = `00000000-0000-0000-0000-${String(++n).padStart(12, '0')}`;
  const row = { id, submitted_by: who, category: 'other', kind: 'post', title: words, status: 'approved',
                created_at: new Date(Date.now() - hours * 3600e3).toISOString(), ...extra };
  const cols = Object.keys(row);
  await db.query(`insert into public.club_events (${cols.join(', ')}) values (${cols.map((_, i) => `$${i + 1}`).join(', ')})`,
                 Object.values(row));
  return id;
}
const page = async (tag, who = YOU, role = 'authenticated') => {
  await as(role, who);
  const rows = (await db.query(`select id, kind, poster->>'name' as name, leaves_at > created_at as leaves from public.get_tag_posts($1)`, [tag])).rows;
  await db.exec('reset role');
  return rows;
};
const ids = async (tag, who, role) => (await page(tag, who, role)).map((r) => r.id);

test('every post carrying the tag, newest first, any age, whatever its capitals', async () => {
  await db.exec('reset role; delete from public.club_events');
  const old = await posted(ME, 'Art walk last month #JoeTownNights', 24 * 30);
  const now = await posted(PAL, 'Rocktoberfest crowd was unreal! #joetownnights', 2);
  const mid = await posted(ME, '#JOETOWNNIGHTS, porch tunes', 30);
  assert.deepEqual(await ids('JoeTownNights'), [now, mid, old]);
  assert.deepEqual(await ids('joetownnights'), [now, mid, old], 'the tapped capitals don\'t matter');
  const [row] = await page('JoeTownNights');
  assert.deepEqual([row.kind, row.name, row.leaves], ['post', 'Sam Rivera', true], 'a post as the Town feed sends it');
});

test('only the whole tag, where the app finds one', async () => {
  await db.exec('reset role; delete from public.club_events');
  const hit = await posted(ME, 'Lights tonight #JoeTownNights🎉', 1);
  await posted(ME, 'Not this one #JoeTownNightsOut', 1);
  await posted(ME, 'Nor this one#JoeTownNights', 1);
  await posted(ME, 'Nor #JoeTown_Nights', 1);
  assert.deepEqual(await ids('JoeTownNights'), [hit]);
  assert.deepEqual(await ids('JoeTown'), [], '#JoeTown is a tag of its own');
});

test('a tag with letters beyond a to z, café and Café as one', async () => {
  await db.exec('reset role; delete from public.club_events');
  const a = await posted(ME, 'Open mic #CaféNight', 1);
  const b = await posted(PAL, 'Again #cafénight', 3);
  assert.deepEqual(await ids('CaféNight'), [a, b]);
  assert.deepEqual(await ids('über_cool'), []);
});

test('a tag that isn\'t only letters, digits and _ gets nothing, so no pattern gets through', async () => {
  await db.exec('reset role; delete from public.club_events');
  await posted(ME, 'Lights #JoeTownNights', 1);
  for (const tag of ['.*', 'JoeTown.*', 'a|JoeTownNights', '', ' JoeTownNights', 'x'.repeat(101)]) {
    assert.deepEqual(await ids(tag), [], JSON.stringify(tag));
  }
});

test('the Town feed\'s rules: never a hidden, held, refused, muted or blocked post, nor a stranger\'s Friends-only one', async () => {
  await db.exec('reset role; delete from public.club_events');
  const shown = await posted(ME, 'Sledding #Hill', 1);
  const friends = await posted(ME, 'Just friends #Hill', 2, { friends_only: true });
  const hidden = await posted(PAL, 'Hide me #Hill', 3);
  await posted(ME, 'Waiting for the check #Hill', 4, { status: 'pending' });
  await posted(ME, 'Refused #Hill', 4, { status: 'rejected' });
  await posted(ME, 'An Event, not a post #Hill', 4, { kind: 'event', event_date: '2026-12-05', start_time: '19:00', location: 'Millstream Park' });

  assert.deepEqual(await ids('Hill', PAL), [shown, friends, hidden], 'a friend sees the Friends-only post');
  assert.deepEqual(await ids('Hill', YOU), [shown, hidden], 'a stranger doesn\'t');
  assert.deepEqual(await ids('Hill', null, 'anon'), [shown, hidden], 'signed out, as the Town feed');

  await db.query(`insert into public.feed_actions (user_id, item_id, action) values ($1, $2, 'not_interested')`, [YOU, hidden]);
  assert.deepEqual(await ids('Hill', YOU), [shown], 'Not interested');
  await db.exec('delete from public.feed_actions');

  await db.query(`insert into public.feed_mutes (user_id, host, name) values ($1, $2, 'Marlene Ostendorf')`, [YOU, ME]);
  assert.deepEqual(await ids('Hill', YOU), [hidden], 'muted');
  await db.exec('delete from public.feed_mutes');

  await db.exec(`insert into private.blocks (blocker_id, blocked_id) values ('${ME}', '${YOU}')`);
  assert.deepEqual(await ids('Hill', YOU), [hidden], 'blocked by the poster');
  await db.exec('delete from private.blocks');
  assert.deepEqual(await ids('Hill', YOU), [shown, hidden]);
});

// One post by its id (`get_post`, BP app backlog 20): the bell's "You posted." row opens it past the feed's loaded
// cards, by the same rules.
test('one post by its id, as the Town feed sends it and by its rules', async () => {
  await db.exec('reset role; delete from public.club_events');
  const mine = await posted(ME, 'Flowers on my walk', 24 * 3);
  const friends = await posted(ME, 'Just friends', 2, { friends_only: true });
  const held = await posted(ME, 'Waiting for the check', 1, { status: 'pending' });
  const one = async (id, who, role = 'authenticated') => {
    await as(role, who);
    const rows = (await db.query(`select id, kind, poster->>'name' as name from public.get_post($1)`, [id])).rows;
    await db.exec('reset role');
    return rows;
  };
  assert.deepEqual(await one(mine, ME), [{ id: mine, kind: 'post', name: 'Marlene Ostendorf' }]);
  assert.equal((await one(friends, PAL)).length, 1, 'a friend sees the Friends-only post');
  assert.equal((await one(friends, YOU)).length, 0, 'a stranger doesn\'t');
  assert.equal((await one(held, ME)).length, 0, 'never one still waiting');
  await db.exec(`insert into private.blocks (blocker_id, blocked_id) values ('${ME}', '${YOU}')`);
  assert.equal((await one(mine, YOU)).length, 0, 'blocked by the poster');
  await db.exec('delete from private.blocks');
});

// BP app break-it 24 and 52: the comment bubble's number on a #tag's page and on a post opened by its link.
test('a post carries its comment count on its #tag\'s page and by its link, as the Town feed\'s', async () => {
  await db.exec('reset role; delete from public.event_comments; delete from public.club_events');
  const p = await posted(ME, 'Who has a sled? #SledDay', 1);
  const quiet = await posted(ME, 'Nobody answered #SledDay', 2);
  await db.query(`insert into public.event_comments (event_id, user_id, body, status) values ($1, $2, 'Me!', 'shown'),
                  ($1, $2, 'Held back', 'pending')`, [p, PAL]);
  await as('authenticated', YOU);
  const tag = (await db.query(`select id, poster->>'comments' as comments from public.get_tag_posts('SledDay')`)).rows;
  const [link] = (await db.query(`select poster->>'comments' as comments from public.get_post($1)`, [p])).rows;
  await db.exec('reset role');
  assert.deepEqual(tag, [{ id: p, comments: '1' }, { id: quiet, comments: '0' }], 'only shown comments count');
  assert.equal(link.comments, '1');
});

// BP app break-it 53: a #tag typed only in a comment opened a white page. The post with that comment is on the page.
test('a post whose comment carries the tag is on its page, once, and only by a comment you may read', async () => {
  await db.exec('reset role; delete from public.event_comments; delete from public.club_events');
  const both = await posted(PAL, 'Porch tunes #JoeTownNights', 1);
  const quiet = await posted(ME, 'Quiet night', 2);
  const said = await posted(ME, 'Downtown was packed tonight', 3);
  const friends = await posted(ME, 'Just friends', 4, { friends_only: true });
  await db.query(`insert into public.event_comments (event_id, user_id, body, status) values
    ($1, $5, 'See you there #joetownnights!', 'shown'),
    ($2, $4, 'Yes #JoeTownNights', 'shown'), ($2, $6, '#JoeTownNights again', 'shown'),
    ($3, $5, 'Waiting for the check #JoeTownNights', 'pending'), ($3, $5, 'Declined #JoeTownNights', 'declined'),
    ($3, $6, 'Another tag #JoeTownNightsOut', 'shown'), ($3, $6, 'Mid-word#JoeTownNights', 'shown'),
    ($7, $5, 'Friends only #JoeTownNights', 'shown')`, [said, both, quiet, ME, PAL, YOU, friends]);

  assert.deepEqual(await ids('JoeTownNights', YOU), [both, said], 'the comment-only post; the one matching both ways once');
  assert.deepEqual(await ids('JoeTownNights', null, 'anon'), [both, said], 'signed out, as the Town feed');
  assert.deepEqual(await ids('JoeTownNights', PAL), [both, said, friends],
                   'a friend sees the Friends post; your own comment still waiting or declined brings no post');

  for (const [blocker, blocked] of [[PAL, YOU], [YOU, PAL]]) {
    await db.exec(`insert into private.blocks (blocker_id, blocked_id) values ('${blocker}', '${blocked}')`);
    assert.deepEqual(await ids('JoeTownNights', YOU), [], 'the commenter and the other post\'s poster, blocked either way');
    await db.exec('delete from private.blocks');
  }
  await db.exec(`delete from public.event_comments where body = 'See you there #joetownnights!'`);
  assert.deepEqual(await ids('JoeTownNights', YOU), [both], 'the comment deleted, its post leaves the page');
});
