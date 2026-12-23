// Fixed stories for polls (supabase/migrations/*_polls.sql, BP app backlog 95): a poll is a post with 2 to 6 choices
// that runs 1 day, 3 days or a week; one vote each, never taken back; the counts show once you vote, to the poster
// from the start, and to everyone once it ends; nobody reads who voted. Run in PGlite: `npm install && npm test` in
// this folder.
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
const CHOICES = ['Saturday morning', 'Saturday afternoon', 'Sunday after church'];
let n = 0;

async function as(sub, anonymous = false) {
  await db.exec('reset role; set role authenticated;');
  await db.query(`select set_config('request.jwt.claims', $1, false)`, [JSON.stringify({ sub, role: 'authenticated', is_anonymous: anonymous })]);
}

/** ME's poll, `hours` old, approved unless `extra` says, its row put in as the app does (while pending). */
async function poll(hours = 1, extra = {}, { days = 3, choices = CHOICES } = {}) {
  await db.exec('reset role');
  const id = `00000000-0000-0000-0000-${String(++n).padStart(12, '0')}`;
  const row = { id, submitted_by: ME, category: 'other', kind: 'post', title: 'Which day works for a block cleanup?',
                status: 'pending', created_at: new Date(Date.now() - hours * 3600e3).toISOString(), ...extra };
  const cols = Object.keys(row);
  await db.query(`insert into public.club_events (${cols.join(', ')}) values (${cols.map((_, i) => `$${i + 1}`).join(', ')})`,
                 Object.values(row));
  await as(ME);
  await db.query(`insert into public.polls (post_id, choices, days) values ($1, $2, $3)`, [id, choices, days]);
  await db.exec('reset role');
  if (!extra.status) await db.query(`update public.club_events set status = 'approved', checked_at = now() where id = $1`, [id]);
  return id;
}
const vote = async (who, id, choice) => {
  await as(who);
  try { return (await db.query(`select public.vote_poll($1, $2) as p`, [id, choice])).rows[0].p; }
  finally { await db.exec('reset role'); }
};
/** The poll as `who`'s card reads it, through get_post, as the Town feed sends a post. */
const seen = async (who, id) => {
  await as(who);
  try { return (await db.query(`select poster->'poll' as p from public.get_post($1)`, [id])).rows[0]?.p; }
  finally { await db.exec('reset role'); }
};
const clean = () => db.exec('reset role; delete from public.club_events');

test('before you vote: the choices and when it ends, no counts; after: your pick and every count', async () => {
  await clean();
  const id = await poll();
  const before = await seen(YOU, id);
  assert.deepEqual(before.choices, CHOICES);
  assert.equal(before.mine, undefined, 'no vote yet (the reader strips nulls)');
  assert.equal(before.votes, undefined, 'no counts before you vote');
  assert.ok(new Date(before.ends_at) > new Date(Date.now() + 70 * 3600e3), '3 days from the post');
  const after = await vote(YOU, id, 1);
  assert.deepEqual([after.mine, after.votes], [1, [0, 1, 0]]);
  assert.deepEqual((await seen(YOU, id)).votes, [0, 1, 0]);
});

test('one vote each: a second tap changes nothing, and nobody can take it back or read who voted', async () => {
  await clean();
  const id = await poll();
  await vote(YOU, id, 0);
  const again = await vote(YOU, id, 2);
  assert.deepEqual([again.mine, again.votes], [0, [1, 0, 0]]);
  await as(YOU);
  assert.equal((await db.query(`delete from public.poll_votes`)).affectedRows, 0, 'no taking it back');
  assert.equal((await db.query(`update public.poll_votes set choice = 2`)).affectedRows, 0, 'no changing it');
  await as(PAL);
  assert.equal((await db.query(`select * from public.poll_votes`)).rows.length, 0, 'someone else\'s vote is never read');
  await db.exec('reset role');
});

test('the poster sees the counts from the start; everyone sees them once it ends, and a late tap gets them', async () => {
  await clean();
  const id = await poll();
  assert.deepEqual((await seen(ME, id)).votes, [0, 0, 0]);
  const ended = await poll(25, {}, { days: 1 });
  await db.query(`insert into public.poll_votes (post_id, user_id, choice) values ($1, $2, 2)`, [ended, PAL]);
  assert.deepEqual((await seen(YOU, ended)).votes, [0, 0, 1], 'ended: everyone');
  const late = await vote(YOU, ended, 0);
  assert.deepEqual([late.mine, late.votes], [null, [0, 0, 1]], 'a late tap: the final results, no vote');
});

test('no vote on a choice it hasn\'t, a poll still waiting, or a Friends poll you can\'t see', async () => {
  await clean();
  const id = await poll();
  assert.equal((await vote(YOU, id, 3)).mine, null, 'no fourth choice');
  assert.equal((await vote(YOU, id, -1)).mine, null);
  const waiting = await poll(1, { status: 'pending' });
  await assert.rejects(vote(YOU, waiting, 0), /no poll/);
  const friends = await poll(1, { friends_only: true });
  await assert.rejects(vote(YOU, friends, 0), /no poll/, 'a stranger');
  assert.equal(await seen(YOU, friends), undefined);
  assert.equal((await vote(PAL, friends, 0)).mine, 0, 'a friend');
  await as(YOU);
  await assert.rejects(db.query(`insert into public.poll_votes (post_id, user_id, choice) values ($1, $2, 0)`, [friends, YOU]));
  await db.exec('reset role');
});

test('a guest sees the choices but can\'t vote', async () => {
  await clean();
  const id = await poll();
  await as(YOU, true);
  const answer = (await db.query(`select public.vote_poll($1, 0) as p`, [id])).rows[0].p;
  assert.equal(answer.mine ?? null, null, 'no vote went in');
  assert.equal(answer.votes ?? null, null, 'and no counts');
  await assert.rejects(db.query(`insert into public.poll_votes (post_id, user_id, choice) values ($1, $2, 0)`, [id, YOU]));
  await db.exec('reset role');
  assert.equal((await db.query('select count(*)::int as n from public.poll_votes where post_id = $1', [id])).rows[0].n, 0);
});

test('a poll goes only on your own post while it waits for its check, and goes with the post', async () => {
  await clean();
  const id = await poll();
  await as(ME);
  await assert.rejects(db.query(`insert into public.polls (post_id, choices) values ($1, $2)`, [id, ['A', 'B']]),
                       undefined, 'not after the check read it');
  await db.exec('reset role');
  const theirs = `00000000-0000-0000-0000-${String(++n).padStart(12, '0')}`;
  await db.query(`insert into public.club_events (id, submitted_by, category, kind, title, status)
                  values ($1, $2, 'other', 'post', 'Theirs', 'pending')`, [theirs, YOU]);
  await as(ME);
  await assert.rejects(db.query(`insert into public.polls (post_id, choices) values ($1, $2)`, [theirs, ['A', 'B']]));
  await db.exec('reset role');
  await vote(YOU, id, 0);
  await db.query(`delete from public.club_events where id = $1`, [id]);
  assert.equal((await db.query(`select count(*)::int as c from public.poll_votes`)).rows[0].c, 0);
});

test('2 to 6 choices, each 1 to 80 letters, none twice; 1, 3 or 7 days', async () => {
  await clean();
  for (const choices of [['Only one'], ['A', 'B', 'C', 'D', 'E', 'F', 'G'], ['A', ''], ['A', ' B'], ['Same', 'same'],
                         ['A', 'x'.repeat(81)]]) {
    await assert.rejects(poll(1, {}, { choices }), undefined, JSON.stringify(choices));
  }
  await assert.rejects(poll(1, {}, { days: 2 }));
  assert.ok(await poll(1, {}, { choices: ['A', 'B', 'C', 'D', 'E', 'F'], days: 7 }));
});

test('a poll\'s words can\'t be edited', async () => {
  await clean();
  const id = await poll();
  await db.exec('delete from private.post_edit_checks');
  assert.equal((await db.query(`select public.claim_edit($1, $2, 'A new question', null) as r`, [id, ME])).rows[0].r, 'refused');
});

test('the Town feed, a Profile\'s posts and a post on its own all carry the poll', async () => {
  await clean();
  const id = await poll();
  await as(YOU);
  const feed = (await db.query(`select poster->'poll' as p from public.get_town_feed(now(), true) where id = $1`, [id])).rows[0];
  const person = (await db.query(`select poster->'poll' as p from public.get_person_posts($1) where id = $2`, [ME, id])).rows[0];
  await db.exec('reset role');
  assert.deepEqual(feed.p.choices, CHOICES);
  assert.deepEqual(person.p.choices, CHOICES);
});
