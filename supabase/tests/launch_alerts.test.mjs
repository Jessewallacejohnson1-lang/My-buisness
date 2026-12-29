// Fixed stories for the Launch build's alerts (supabase/migrations/*_launch_alerts.sql, BP app docs/plans/notifications,
// ticket 03), run in PGlite: who each of the six triggers tells and never tells, the words, the switches, the app
// icon's number, and that a failed send never undoes the write. Each alert is one pg_net call to send-push, kept by
// the fixture in fake.calls; send-push itself is send_push_function.test.mjs's.
// Run: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const as = signedIn(db);
const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const [HAL, ANA, BEN, CAL, KID, QUIET, SARAH, MARLENE, JESSE] = [1, 2, 3, 4, 5, 6, 7, 8, 9].map(id);
const [EVENT, GROUP, POST] = [901, 902, 903].map(id);
const SEND_PUSH = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/functions/v1/send-push';
let clients = 0;
const client = () => id(1000 + ++clients);

async function reset() {
  await db.exec(`reset role; reset request.jwt.claims; reset fake.net_down;
    delete from public.event_comments; delete from public.feed_mutes; delete from public.feed_actions;
    delete from public.chat_reads; delete from public.chat_messages; delete from private.chat_members;
    delete from private.chats; delete from private.blocks; delete from private.friend_requests;
    delete from private.friendships; delete from private.friends_seen; delete from public.event_rsvps;
    delete from public.club_members; delete from public.clubs; delete from public.push_tokens;
    delete from public.town_profiles; delete from public.club_events; delete from auth.users;
    delete from vault.decrypted_secrets; delete from fake.calls;
    insert into vault.decrypted_secrets values ('push_send_key', 'send-only-key');`);
  for (const [who, name, birthday, anonymous = false] of [
    [HAL, 'Hal Meyer', '1970-01-01'], [ANA, 'Ana Ruiz', '1980-01-01'], [BEN, 'Ben Ortiz', '1990-02-02'],
    [CAL, 'Cal Lund', '1985-03-03'], [KID, 'Kit Young', '2012-05-01'], [QUIET, 'Anon Ymous', '1980-01-01', true],
    [SARAH, 'Sarah Lindgren', '1988-04-04'], [MARLENE, 'Marlene Ostendorf', '1960-06-06'], [JESSE, 'Jesse J', '1990-01-01']]) {
    await db.query('insert into auth.users (id, is_anonymous) values ($1, $2)', [who, anonymous]);
    await db.query('insert into public.town_profiles (user_id, display_name, birthday) values ($1, $2, $3)', [who, name, birthday]);
  }
  // A Friday in December in a year still to come, so its words stay the same: Fri, Dec 11.
  await db.query(`insert into public.club_events (id, title, status, kind, event_date, start_time, location, submitted_by)
    values ($1, 'Music in Millstream Park', 'approved', 'event', '2037-12-11', '6 PM', 'Millstream Park', $2)`, [EVENT, HAL]);
  await db.query(`insert into public.clubs (id, name, status) values ($1, 'St. Cloud River Runners', 'approved')`, [GROUP]);
}

// The alerts sent since the last look, each as send-push reads its body, the people sorted.
async function sent() {
  const rows = (await db.query('select uri, headers, content from fake.calls')).rows;
  await db.exec('delete from fake.calls');
  return rows.map((r) => {
    assert.equal(r.uri, SEND_PUSH);
    assert.equal(JSON.parse(r.headers).Authorization, 'Bearer send-only-key');
    const body = JSON.parse(r.content);
    return { ...body, user_ids: body.user_ids.sort() };
  }).sort((a, b) => a.body.localeCompare(b.body));
}
const tick = () => new Promise((r) => setTimeout(r, 2));
const friends = async (a, b) => {
  await as(a, 'select public.send_friend_request($1)', [b]);
  await as(b, 'select public.confirm_friend_request($1)', [a]);
};
const sendTo = async (who, to, body, photo = null) => (await tick(), await as(who,
  'select * from public.send_chat_message(null, $1, $2, $3, $4, $5, $6)',
  [to, client(), body, photo, photo && 1200, photo && 900]))[0];
const sendIn = async (who, chat, body) => (await tick(), await as(who,
  'select * from public.send_chat_message($1, null, $2, $3)', [chat, client(), body]))[0];
const going = (who) => db.query('insert into public.event_rsvps (event_id, user_id) values ($1, $2)', [EVENT, who]);
const member = (who) => db.query('insert into public.club_members (club_id, user_id) values ($1, $2)', [GROUP, who]);
const badge = async (who) => (await as(who, 'select public.my_badge() as n'))[0].n;
const asAdmin = async (sql, params = []) => {
  await db.exec(`set role authenticated; set request.jwt.claims = '${JSON.stringify({ sub: JESSE, app_metadata: { admin: true } })}'`);
  try { return (await db.query(sql, params)).rows; } finally { await db.exec('reset role; reset request.jwt.claims'); }
};

test('a friend\'s message reaches the friend, under the sender\'s name, and stacks by chat; a photo says so', async () => {
  await reset();
  await friends(ANA, BEN);
  await sent();
  const { chat_id: chat } = await sendTo(ANA, BEN, 'Saturday it is');
  assert.deepEqual(await sent(), [{ user_ids: [BEN], kind: 'message', title: 'Ana Ruiz', body: 'Saturday it is',
    chat, thread: chat }]);
  await sendTo(BEN, ANA, null, `${BEN}/${id(77)}.jpg`);
  assert.deepEqual((await sent()).map((a) => [a.user_ids, a.title, a.body]), [[[ANA], 'Ben Ortiz', 'Sent a photo']]);
});

test('a stranger\'s first message waits in Requests and a message kept from someone under 18 is held: neither alerts', async () => {
  await reset();
  await sendTo(CAL, BEN, 'Hi, I found your dog');
  await sendTo(CAL, KID, 'hello');
  assert.deepEqual(await sent(), []);
});

test('a group of friends: no name puts the sender\'s on top; a name puts its own, with the sender\'s first name', async () => {
  await reset();
  await friends(ANA, BEN); await friends(ANA, CAL); await friends(BEN, CAL);
  const [{ c: plain }] = await as(ANA, 'select public.start_group_chat($1::uuid[]) as c', [[BEN, CAL]]);
  const [{ c: named }] = await as(ANA, 'select public.start_group_chat($1::uuid[], $2) as c', [[BEN, CAL], 'Pickup soccer']);
  await as(CAL, 'select public.leave_chat($1)', [named]);
  await sent();
  await sendIn(ANA, plain, 'Pizza after?');
  await sendIn(ANA, named, 'Field 3 tonight');
  assert.deepEqual((await sent()).map((a) => [a.user_ids, a.kind, a.title, a.body]), [
    [[BEN], 'message', 'Pickup soccer', 'Ana: Field 3 tonight'],
    [[BEN, CAL].sort(), 'message', 'Ana Ruiz', 'Pizza after?']]);
});

test('a Going chat alerts only for the host\'s words, to who is Going, 18 or older, and still in it', async () => {
  await reset();
  for (const who of [ANA, BEN, CAL, KID, QUIET]) await going(who);
  const [{ c: chat }] = await as(HAL, 'select public.join_going_chat($1) as c', [EVENT]);
  await as(ANA, 'select public.join_going_chat($1)', [EVENT]);
  await as(BEN, 'select public.join_going_chat($1)', [EVENT]);
  await as(BEN, 'select public.leave_chat($1)', [chat]);
  await sendIn(ANA, chat, 'Is parking okay?');
  assert.deepEqual(await sent(), [], 'not the host: no alert');
  await sendIn(HAL, chat, 'Bring blankets, we start at 7');
  assert.deepEqual(await sent(), [{ user_ids: [ANA, CAL].sort(), kind: 'going_chat', title: 'Music in Millstream Park',
    body: 'Hal Meyer: Bring blankets, we start at 7', chat, thread: chat }],
    'Ben left, Kit is under 18, the anonymous account is no one in a chat, and Cal hears though he never opened it');
});

test('a Group chat alerts for everyone\'s words, to its members 18 or older, never across a block', async () => {
  await reset();
  for (const who of [ANA, BEN, CAL, KID]) await member(who);
  const [{ c: chat }] = await as(ANA, 'select public.join_group_chat($1) as c', [GROUP]);
  await db.query('insert into private.blocks (blocker_id, blocked_id) values ($1, $2)', [CAL, ANA]);
  await sendIn(ANA, chat, 'Meet at the bridge, 7:30');
  assert.deepEqual(await sent(), [{ user_ids: [BEN], kind: 'group_chat', title: 'St. Cloud River Runners',
    body: 'Ana: Meet at the bridge, 7:30', chat, thread: chat }]);
});

test('who an alert reaches in a chat is who the chat itself lets in, person by person', async () => {
  await reset();
  await friends(ANA, BEN);
  const { chat_id: direct } = await sendTo(ANA, BEN, 'hi');
  const { chat_id: asked } = await sendTo(CAL, BEN, 'hello?');
  await as(BEN, 'select public.decline_chat($1)', [asked]);
  for (const who of [ANA, BEN, KID, QUIET]) await going(who);
  const [{ c: going_ }] = await as(HAL, 'select public.join_going_chat($1) as c', [EVENT]);
  await as(ANA, 'select public.join_going_chat($1)', [EVENT]);
  await as(ANA, 'select public.leave_chat($1)', [going_]);
  for (const who of [BEN, CAL, KID, QUIET]) await member(who);
  const [{ c: club }] = await as(BEN, 'select public.join_group_chat($1) as c', [GROUP]);
  // A private Group's Event: Going from before it went private, not a member now.
  await db.query(`insert into public.clubs (id, name, status, private) values ($1, 'Quiet Group', 'approved', true)`, [id(904)]);
  await db.query(`insert into public.club_events (id, title, status, kind, event_date, submitted_by, club_id)
    values ($1, 'Members only', 'approved', 'event', '2037-12-11', $2, $3)`, [id(905), HAL, id(904)]);
  await db.query('insert into public.event_rsvps (event_id, user_id) values ($1, $2), ($1, $3)', [id(905), CAL, BEN]);
  await db.query('insert into public.club_members (club_id, user_id) values ($1, $2)', [id(904), BEN]);
  const [{ c: privateGoing }] = await as(HAL, 'select public.join_going_chat($1) as c', [id(905)]);
  for (const chat of [direct, asked, going_, club, privateGoing]) {
    for (const who of [HAL, ANA, BEN, CAL, KID, QUIET]) {
      const [{ inside }] = await as(who, 'select private.in_chat($1) as inside', [chat], { anonymous: who === QUIET });
      const [{ v }] = (await db.query('select private.in_chat_for($1, $2) as v', [chat, who])).rows;
      assert.equal(v, inside, `chat ${chat.slice(-3)}, person ${who.slice(-1)}`);
    }
  }
});

test('a friend request alerts once, a re-send never again, and the accept tells whoever asked', async () => {
  await reset();
  await as(SARAH, 'select public.send_friend_request($1)', [MARLENE]);
  assert.deepEqual(await sent(), [{ user_ids: [MARLENE], kind: 'friend_request',
    body: 'Sarah Lindgren sent you a friend request.', link: `https://blockpartymn.com/n/${SARAH}` }]);
  await as(SARAH, 'select public.cancel_friend_request($1)', [MARLENE]);
  await as(SARAH, 'select public.send_friend_request($1)', [MARLENE]);
  assert.deepEqual(await sent(), [], 'a re-send is no second alert');
  await as(MARLENE, 'select public.confirm_friend_request($1)', [SARAH]);
  assert.deepEqual(await sent(), [{ user_ids: [SARAH], kind: 'friend_accepted',
    body: 'Marlene Ostendorf accepted your friend request.', link: `https://blockpartymn.com/n/${MARLENE}` }]);
});

test('an Event you\'re Going to: moved, moved back, moved place, canceled, each told once to who is Going', async () => {
  await reset();
  await going(ANA); await going(BEN);
  const change = async (set) => { await db.query(`update public.club_events set ${set} where id = $1`, [EVENT]); return sent(); };
  const told = (body) => [{ user_ids: [ANA, BEN].sort(), kind: 'event_changed', body,
    link: `https://blockpartymn.com/e/${EVENT}`, collapse: `event-${EVENT}` }];
  assert.deepEqual(await change(`event_date = '2037-12-12', start_time = '7 PM'`),
    told('Music in Millstream Park moved to Sat, Dec 12 · 7 PM.'));
  assert.deepEqual(await change(`start_time = '7:10 PM'`), [], 'a 10-minute nudge is no move');
  assert.deepEqual(await change(`description = 'Bring a chair'`), [], 'nothing about when or where');
  assert.deepEqual(await change(`event_date = '2037-12-11', start_time = '6 PM'`),
    told('Music in Millstream Park is back to Fri, Dec 11 · 6 PM.'));
  assert.deepEqual(await change(`location = 'Sartell High School'`),
    told('Music in Millstream Park moved to Sartell High School.'));
  assert.deepEqual(await change(`moved_at = null, moved_from = null`), [], 'a mark cleared by hand: nothing moved');
  assert.deepEqual(await change(`cancelled_at = now()`), told('Music in Millstream Park is canceled.'));
  assert.deepEqual(await change(`cancelled_at = now() + interval '1 minute'`), [], 'once');
});

test('a post decided in Review tells its poster; the instant check and the poster themselves tell nobody', async () => {
  await reset();
  const post = (n) => db.query(`insert into public.club_events (id, title, status, kind, category, submitted_by)
    values ($1, 'Lost cat', 'pending', 'post', 'other', $2)`, [n, ANA]);
  await post(POST); await post(id(906)); await post(id(907));
  await as('service', `update public.club_events set status = 'approved' where id = $1`, [POST]);
  await assert.rejects(as(ANA, `update public.club_events set status = 'approved' where id = $1`, [id(906)]),
    /row-level security/);
  assert.deepEqual(await sent(), []);
  await asAdmin(`update public.club_events set status = 'approved' where id = $1`, [id(906)]);
  await asAdmin(`update public.club_events set status = 'rejected' where id = $1`, [id(907)]);
  assert.deepEqual(await sent(), [
    { user_ids: [ANA], kind: 'post_review', body: 'Your post is live.', post: id(906) },
    { user_ids: [ANA], kind: 'post_review', body: 'Your post wasn\'t approved.', post: id(907), thread: 'post-rejected' }],
    'turned down: thread post-rejected, which a tap opens on the bell (BP app break-it 55)');
});

test('an Event decided in Review tells its poster, live with its link (BP app break-it 03)', async () => {
  await reset();
  const event = (n) => db.query(`insert into public.club_events (id, title, status, kind, event_date, start_time, location,
    submitted_by) values ($1, 'Pint Night', 'pending', 'event', '2037-12-11', '6 PM', 'Bad Habit Brewing', $2)`, [n, ANA]);
  await event(id(908)); await event(id(909)); await event(id(910));
  await as('service', `update public.club_events set status = 'approved' where id = $1`, [id(910)]);
  assert.deepEqual(await sent(), [], 'the instant check tells nobody');
  await asAdmin(`update public.club_events set status = 'approved' where id = $1`, [id(908)]);
  await asAdmin(`update public.club_events set status = 'rejected' where id = $1`, [id(909)]);
  assert.deepEqual(await sent(), [
    { user_ids: [ANA], kind: 'post_review', body: 'Your event is live.', link: `https://blockpartymn.com/e/${id(908)}` },
    { user_ids: [ANA], kind: 'post_review', body: 'Your event wasn\'t approved.' }]);
});

test('a comment, once shown, tells the poster and whoever it names, with the bell\'s mutes, hides and blocks', async () => {
  await reset();
  await db.query(`insert into public.club_events (id, title, status, kind, category, submitted_by)
    values ($1, 'Rocktoberfest', 'approved', 'post', 'other', $2)`, [POST, MARLENE]);
  // As the app and the check do: written pending, claimed, then the check's verdict (after `meanwhile`, if any).
  const comment = async (who, body, names = null, verdict = 'shown', meanwhile = async () => {}) => {
    const cid = client();
    await as(who, 'insert into public.event_comments (id, event_id, user_id, body, at_names) values ($1, $2, $3, $4, $5)',
      [cid, POST, who, body, names && JSON.stringify(names)]);
    await as('service', 'select public.claim_comment($1, $2)', [cid, who]);
    await meanwhile();
    await as('service', 'update public.event_comments set status = $2 where id = $1', [cid, verdict]);
    return sent();
  };
  const to = (people, body) => ({ user_ids: people, kind: 'comment', body, post: POST, thread: POST });
  assert.deepEqual(await comment(ANA, 'Count me in!'), [to([MARLENE], 'Ana Ruiz commented: "Count me in!"')]);
  assert.deepEqual(await comment(BEN, '@Ana Ruiz See you there', [{ kind: 'user', id: ANA, name: 'Ana Ruiz' }]), [
    to([MARLENE], 'Ben Ortiz commented: "@Ana Ruiz See you there"'),
    to([ANA], 'Ben Ortiz replied to you: "@Ana Ruiz See you there"')]);
  assert.deepEqual(await comment(CAL, 'Spam spam', null, 'declined'), [], 'a declined comment tells nobody');
  assert.deepEqual(await comment(MARLENE, '@Ana Ruiz thanks', [{ kind: 'user', id: ANA, name: 'Ana Ruiz' }]),
    [to([ANA], 'Marlene Ostendorf replied to you: "@Ana Ruiz thanks"')], 'never the writer');
  await db.query(`insert into public.feed_mutes (user_id, host, name) values ($1, $2, 'Ben Ortiz')`, [MARLENE, BEN]);
  await db.query(`insert into public.feed_actions (user_id, item_id, action) values ($1, $2, 'not_interested')`, [ANA, POST]);
  assert.deepEqual(await comment(BEN, '@Ana Ruiz again', [{ kind: 'user', id: ANA, name: 'Ana Ruiz' }]), [],
    'Marlene muted Ben, and Ana hid the post');
  assert.deepEqual(await comment(CAL, 'hello?', null, 'shown', () =>
    db.query('insert into private.blocks (blocker_id, blocked_id) values ($1, $2)', [MARLENE, CAL])), [],
    'nobody across a block');
});

test('a comment on a post as a Place or page tells whoever runs it now, and a mute on it stops a reply', async () => {
  await reset();
  const PAGE = id(950);
  await db.query(`insert into public.town_pages (id, town, slug, name, kind, source_name)
                  values ($1, 'st-joseph-mn', 'river-chorale', 'River Chorale', 'Choir', 'River Chorale')`, [PAGE]);
  // Hal posted it as the page; Sarah runs it now, Hal no longer does.
  await db.query(`insert into public.place_claims (user_id, kind, target, state, proof) values ($1, 'page', $2, 'linked', 'jesse')`,
    [SARAH, PAGE]);
  await db.query(`insert into public.club_events (id, title, status, kind, category, submitted_by, as_page)
    values ($1, 'Concert Sunday', 'approved', 'post', 'other', $2, $3)`, [POST, HAL, PAGE]);
  const comment = async (who, body, names = null) => {
    const cid = client();
    await as(who, 'insert into public.event_comments (id, event_id, user_id, body, at_names) values ($1, $2, $3, $4, $5)',
      [cid, POST, who, body, names && JSON.stringify(names)]);
    await as('service', 'select public.claim_comment($1, $2)', [cid, who]);
    await as('service', 'update public.event_comments set status = $2 where id = $1', [cid, 'shown']);
    return sent();
  };
  const to = (people, body) => ({ user_ids: people, kind: 'comment', body, post: POST, thread: POST });
  assert.deepEqual(await comment(ANA, 'Lovely!'), [to([SARAH], 'Ana Ruiz commented: "Lovely!"')],
    'whoever runs the page, not who posted it');
  assert.deepEqual(await comment(BEN, '@Sarah Lindgren bravo', [{ kind: 'user', id: SARAH, name: 'Sarah Lindgren' }]),
    [to([SARAH], 'Ben Ortiz commented: "@Sarah Lindgren bravo"')], 'its runner hears once, as commented');
  await db.query(`insert into public.feed_mutes (user_id, host, name) values ($1, $2, 'River Chorale')`, [ANA, PAGE]);
  assert.deepEqual(await comment(CAL, '@Ana Ruiz you too?', [{ kind: 'user', id: ANA, name: 'Ana Ruiz' }]),
    [to([SARAH], 'Cal Lund commented: "@Ana Ruiz you too?"')], 'Ana muted the page: no reply push');
  await db.query(`update public.place_claims set state = 'removed' where user_id = $1`, [SARAH]);
  assert.deepEqual(await comment(BEN, 'Anyone?'), [], 'nobody runs it now');
  await db.exec(`delete from public.place_claims; delete from public.town_pages where id = '${PAGE}'`);
});

test('the switches: each kind off and on, only the eight, only your own, and send-push skips who turned it off', async () => {
  await reset();
  const set = (who, kind, off) => as(who, 'select public.set_push_off($1, $2) as k', [kind, off]).then((r) => r[0].k);
  assert.deepEqual(await set(ANA, 'comment', true), ['comment', 'friend_going']);
  assert.deepEqual(await set(ANA, 'comment', true), ['comment', 'friend_going'], 'once');
  assert.deepEqual(await set(ANA, 'message', true), ['comment', 'message', 'friend_going']);
  assert.deepEqual(await set(ANA, 'comment', false), ['message', 'friend_going']);
  assert.deepEqual((await as(ANA, 'select public.get_push_off() as k'))[0].k, ['message', 'friend_going'],
    'friend_going starts off (next_alerts.sql)');
  assert.deepEqual((await as(BEN, 'select public.get_push_off() as k'))[0].k, ['friend_going'], 'all on by default; Ana\'s are hers');
  await assert.rejects(set(ANA, 'hearts', true), /push_off_kinds/);
  await db.query('delete from public.town_profiles where user_id = $1', [CAL]);
  assert.deepEqual(await set(CAL, 'post_review', true), ['post_review', 'friend_going'], 'no profile yet: the row is made');
  for (const sql of ['select public.get_push_off()', `select public.set_push_off('comment', true)`, 'select public.my_badge()']) {
    await assert.rejects(as(null, sql), /permission denied/, sql);
  }
  const people = (kind) => as('service', 'select user_id, badge from public.push_people($1::uuid[], $2) order by user_id',
    [[ANA, BEN, ANA, null], kind]);
  assert.deepEqual((await people('message')).map((r) => r.user_id), [BEN]);
  assert.deepEqual((await people('test')).map((r) => r.user_id), [ANA, BEN], 'a test send reaches everyone');
  await assert.rejects(as(ANA, 'select * from public.push_people($1::uuid[], $2)', [[BEN], 'message']), /permission denied/);
});

test('the app icon counts unread chats as Messages lights them and friend requests not yet seen, and clears as read', async () => {
  await reset();
  await friends(ANA, BEN);
  assert.equal(await badge(ANA), 0, 'an accepted request is no request');
  const { chat_id: chat } = await sendTo(BEN, ANA, 'hi');
  await as(SARAH, 'select public.send_friend_request($1)', [ANA]);
  await going(ANA);
  const [{ c: going_ }] = await as(HAL, 'select public.join_going_chat($1) as c', [EVENT]);
  await as(ANA, 'select public.join_going_chat($1)', [EVENT]);
  await going(CAL);
  await as(CAL, 'select public.join_going_chat($1)', [EVENT]);
  await sendIn(CAL, going_, 'not the host: no dot');
  assert.equal(await badge(ANA), 2);
  assert.equal((await as(ANA, 'select count(*)::int n from public.get_chats() where lights'))[0].n, 1, 'Messages agrees');
  await as(ANA, 'select public.register_push_token($1, false)', ['ab'.repeat(32)]);
  assert.deepEqual(await as('service', 'select badge from public.push_people($1::uuid[], $2)', [[ANA], 'message']), [{ badge: 2 }],
    'send-push reads the same number');
  await as(ANA, 'select public.mark_friends_seen()');
  assert.equal(await badge(ANA), 1, 'a request seen on Friends no longer counts, though it still waits');
  await sendIn(HAL, going_, 'Doors at 6');
  assert.equal(await badge(ANA), 2, 'the host\'s words count');
  await as(ANA, 'select public.mark_chat_read($1)', [chat]);
  await as(ANA, 'select public.mark_chat_read($1)', [going_]);
  assert.equal(await badge(ANA), 0);
});

test('a send that fails, or no key in Vault, never undoes the message', async () => {
  await reset();
  await friends(ANA, BEN);
  await sent();
  await db.exec(`set fake.net_down = 'on'`);
  await sendTo(ANA, BEN, 'still here');
  await db.exec('reset fake.net_down; delete from vault.decrypted_secrets');
  await sendTo(ANA, BEN, 'me too');
  assert.deepEqual(await sent(), []);
  assert.deepEqual((await as(BEN, 'select body from public.chat_messages order by created_at')).map((r) => r.body),
    ['still here', 'me too']);
});

test('a signed-in person can\'t read the send-only key, send an alert, or read anyone\'s chats or number', async () => {
  await reset();
  for (const sql of ['select * from vault.decrypted_secrets',
    `select private.push(array['${BEN}'::uuid], 'message', 'Ana', 'hi')`,
    `select * from private.chats_of('${BEN}')`, `select private.badge_of('${BEN}')`,
    `select private.chat_audience('${EVENT}', '${BEN}')`]) {
    await assert.rejects(as(ANA, sql), /permission denied/, sql);
  }
});
