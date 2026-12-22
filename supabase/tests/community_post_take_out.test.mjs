// Take out of Community (supabase/migrations/*_community_post_take_out.sql, BP app friends 24): a post's own poster
// deletes its Community story row; nobody else can, and no one can take out a News story.
// Run in PGlite: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const as = signedIn(db);
const POSTER = '00000000-0000-0000-0000-0000000000c1';
const OTHER = '00000000-0000-0000-0000-0000000000c2';
await people(db, POSTER, OTHER);

let n = 0;
const id = () => `00000000-0000-0000-0000-${String(++n).padStart(12, '0')}`;
async function pickedPost(who) {
  const post = id();
  await db.query(`insert into public.club_events (id, submitted_by, category, kind, title, status)
                  values ($1, $2, 'other', 'post', 'New bakery on Minnesota Street', 'approved')`, [post, who]);
  await db.query(`insert into public.community_stories (post_id) values ($1)`, [post]);
  return post;
}
const rows = async (column, value) =>
  (await db.query(`select count(*)::int as n from public.community_stories where ${column} = $1`, [value])).rows[0].n;
const takeOut = (who, post) => as(who, `delete from public.community_stories where post_id = $1`, [post]);

test("the poster takes their own post out of Community", async () => {
  const post = await pickedPost(POSTER);
  await takeOut(POSTER, post);
  assert.equal(await rows('post_id', post), 0);
});

test("another neighbour, or someone signed out, can't take it out", async () => {
  const post = await pickedPost(POSTER);
  await takeOut(OTHER, post);
  await takeOut(null, post).catch(() => {});
  assert.equal(await rows('post_id', post), 1);
});

test('no one takes out a News story', async () => {
  const news = id();
  await db.query(`insert into public.board_items (id, title, category, source_name) values ($1, 'Prep cocoa sales', 'business', 'Krewe')`, [news]);
  await db.query(`insert into public.community_stories (news_id) values ($1)`, [news]);
  await as(POSTER, `delete from public.community_stories where news_id = $1`, [news]);
  assert.equal(await rows('news_id', news), 1);
});
