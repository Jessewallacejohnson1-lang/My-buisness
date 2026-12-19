// Fixed stories for a post sent into a chat (supabase/migrations/*_post_in_chat.sql, BP app backlog 73), run in PGlite:
// a post goes as a post and reads as the Town feed sends it, a Friends-only one goes only one to one to someone who
// could open it, a gone post reads as nothing, and a reply quotes its words.
// Run: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';

const db = await realDatabase();
const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const [ANA, BEN, CAL] = [1, 2, 3].map(id);
const [POST, PRIVATE, EVENT] = [901, 902, 903].map(id);
let clients = 0;
const client = () => id(1000 + ++clients);

async function reset() {
  await db.exec(`reset role; reset request.jwt.claims;
    delete from public.chat_reads; delete from public.chat_messages; delete from private.chat_members;
    delete from private.chats; delete from private.friend_requests; delete from private.friendships;
    delete from public.town_profiles; delete from public.club_events; delete from auth.users;`);
  for (const [who, name] of [[ANA, 'Ana Lee'], [BEN, 'Ben Ortiz'], [CAL, 'Cal Ruiz']]) {
    await db.query('insert into auth.users (id, is_anonymous) values ($1, false)', [who]);
    await db.query(`insert into public.town_profiles (user_id, display_name, birthday) values ($1, $2, '1980-01-01')`,
      [who, name]);
  }
  for (const [post, friendsOnly, words] of [[POST, false, 'Farmers market is packed today'],
    [PRIVATE, true, 'Only my friends see this']]) {
    await db.query(`insert into public.club_events (id, submitted_by, category, kind, title, status, friends_only,
                      image_url, image_aspect, checked_at)
                    values ($1, $2, 'other', 'post', $3, 'approved', $4, 'https://example.com/p.jpg', 0.8, now())`,
      [post, ANA, words, friendsOnly]);
  }
  await db.query(`insert into public.club_events (id, title, status, kind) values ($1, 'Bingo Night', 'approved', 'event')`,
    [EVENT]);
}

async function as(who, sql, params = []) {
  await db.exec(`set role authenticated; set request.jwt.claims = '${JSON.stringify({ sub: who, is_anonymous: false })}'`);
  try {
    return (await db.query(sql, params)).rows;
  } finally {
    await db.exec('reset role; reset request.jwt.claims');
  }
}
const friends = async (a, b) => {
  await as(a, 'select public.send_friend_request($1)', [b]);
  await as(b, 'select public.confirm_friend_request($1)', [a]);
};
const tick = () => new Promise((r) => setTimeout(r, 2));
const send = async (who, { chat = null, to = null, body = null, event = null, reply = null }) => (await tick(), await as(who,
  'select * from public.send_chat_message($1, $2, $3, $4, null, null, null, $5, $6)',
  [chat, to, client(), body, event, reply]))[0];
const messages = (who, chat) => as(who, 'select * from public.get_chat_messages($1)', [chat]);
const refuses = (promise, message) => assert.rejects(promise, new RegExp(message));

test('a post goes as a post, holding its id, and reads as the Town feed sends it', async () => {
  await reset();
  await friends(ANA, BEN);
  const sent = await send(ANA, { to: BEN, event: POST });
  const [read] = await messages(BEN, sent.chat_id);
  assert.equal(read.kind, 'post');
  assert.equal(read.card.id, POST);
  assert.equal(read.card.kind, 'post');
  assert.equal(read.card.title, 'Farmers market is packed today');
  assert.equal(read.card.image_url, 'https://example.com/p.jpg');
  assert.equal(read.card.poster.name, 'Ana Lee');
  assert.equal(read.card.poster.aspect, 0.8);
  assert.ok(read.card.leaves_at, 'a post row carries its leaving time');
  const [row] = await as(BEN, 'select * from public.get_chats()');
  assert.equal(row.last_kind, 'post');
  // An Event still goes as an Event, with its card.
  const event = await send(ANA, { chat: sent.chat_id, event: EVENT });
  const kinds = (await messages(BEN, event.chat_id)).map((m) => m.kind);
  assert.deepEqual(kinds, ['event', 'post']);
});

test('a Friends-only post goes only one to one, to its poster or their friend', async () => {
  await reset();
  await friends(ANA, BEN);
  await friends(BEN, CAL);
  await friends(ANA, CAL);
  const toBen = await send(ANA, { to: BEN, event: PRIVATE });
  assert.equal((await messages(BEN, toBen.chat_id))[0].card.id, PRIVATE);
  const group = (await as(ANA, 'select public.start_group_chat($1::uuid[]) as id', [[BEN, CAL]]))[0].id;
  await refuses(send(ANA, { chat: group, event: PRIVATE }), 'chat_post_private');
  // The public one goes into the group.
  await send(ANA, { chat: group, event: POST });
  // Ana and Cal stop being friends: Ben can still open it, Cal can't, so Ben can't send it to Cal.
  await db.exec(`delete from private.friendships where '${ANA}' in (a, b) and '${CAL}' in (a, b)`);
  await refuses(send(BEN, { to: CAL, event: PRIVATE }), 'chat_post_private');
  // Cal can't see it, so can't send it at all.
  await refuses(send(CAL, { to: BEN, event: PRIVATE }), 'chat_event_gone');
});

test('a post its reader can no longer see reads as nothing, and a reply quotes its words', async () => {
  await reset();
  await friends(ANA, BEN);
  await friends(BEN, CAL);
  const sent = await send(ANA, { to: BEN, event: PRIVATE });
  const reply = await send(BEN, { chat: sent.chat_id, body: 'nice', reply: sent.id });
  const read = await messages(BEN, reply.chat_id);
  assert.equal(read[0].reply.kind, 'post');
  assert.equal(read[0].reply.body, 'Only my friends see this');
  // Taken down: the message stays, its post reads as nothing.
  await db.exec(`update public.club_events set status = 'rejected' where id = '${PRIVATE}'`);
  const after = await messages(BEN, sent.chat_id);
  assert.equal(after.find((m) => m.id === sent.id).card, null);
  assert.equal(after[0].reply.body, null);
  // Deleted: the same.
  await send(ANA, { chat: sent.chat_id, event: POST });
  await db.exec(`delete from public.club_events where id = '${POST}'`);
  assert.ok((await messages(BEN, sent.chat_id)).filter((m) => m.kind === 'post').every((m) => m.card === null));
});
