// A corrected News drops its old summary (supabase/migrations/*_news_summary_follows_its_story.sql; BP app news 07): the
// page never says the day its card no longer does. Run: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';

test('a new day, number or link takes the summary off; another wording or a new summary does not', async () => {
  const db = await realDatabase();
  const { rows: [{ id }] } = await db.query(
    `insert into public.board_items (category, title, blurb, source_name, source_url, status)
     values ('announcement', 'Tree pickup Jan 1 and Jan 8', 'By the cart by 6 AM on Friday.', 'KNSI', 'https://knsiradio.com/a', 'published')
     returning id`);
  const after = async (set) => {
    await db.query(`update public.board_items set title = 'Tree pickup Jan 1 and Jan 8', blurb = 'By the cart by 6 AM on Friday.',
                    source_url = 'https://knsiradio.com/a' where id = $1`, [id]);
    await db.query(`update public.board_items set summary = 'Crews pick up trees on January 1 and 8.' where id = $1`, [id]);
    await db.query(`update public.board_items set ${set} where id = $1`, [id]);
    return (await db.query('select summary from public.board_items where id = $1', [id])).rows[0].summary;
  };
  const kept = 'Crews pick up trees on January 1 and 8.';
  assert.equal(await after(`title = 'Christmas trees: pickup Jan 8 and Jan 1'`), kept, 'another wording');
  assert.equal(await after(`blurb = blurb, source_url = source_url`), kept, 'the same words read again');
  assert.equal(await after(`title = 'Tree pickup Jan 1 and Jan 9'`), null, 'a new date');
  assert.equal(await after(`blurb = 'By the cart by 6 AM on Saturday.'`), null, 'a new weekday');
  assert.equal(await after(`source_url = 'https://knsiradio.com/b'`), null, 'another story');
  assert.equal(await after(`title = 'Tree pickup Jan 9', summary = 'Crews come on January 9.'`), 'Crews come on January 9.',
    'a summary written with the correction');
});
