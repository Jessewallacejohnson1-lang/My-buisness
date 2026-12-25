// Fixed stories for the Tag pyramid (supabase/migrations/*_tag_parents.sql; BP app docs/plans/feed-learns, ticket 27): each
// placed Tag ends at an Interest, and what the table refuses. Run in PGlite: `npm test`.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { realDatabase, migrations } from './fixture.mjs';

const db = await realDatabase();
const rows = async (sql, params) => (await db.query(sql, params)).rows;

// The Tag list lives in the database, not in the migrations: the first batch's words go in, then its own insert runs.
const file = readFileSync(`${migrations}/${readdirSync(migrations).find((f) => f.endsWith('_tag_parents.sql'))}`, 'utf8');
const batch = file.match(/insert into private\.tag_parents[\s\S]*?;\n/)[0];
const words = [...batch.matchAll(/^ {2}\('((?:[^']|'')+)', [12],/gm)].map((m) => m[1].replaceAll("''", "'"));
const list = (tags) => db.query(`insert into private.tags (word, first_by, second_by) select distinct w, 'one', 'two' from unnest($1::text[]) w`, [tags]);

test('every placed Tag ends at an Interest, with no ring; a loose Tag has one row and no parent', async () => {
  await list(words);
  await db.exec(batch);
  const all = await rows('select tag, slot, parent_tag, parent_interest from private.tag_parents');
  assert.equal(all.length, words.length, 'every row went in');
  const of = new Map();
  for (const r of all) of.set(r.tag, [...(of.get(r.tag) ?? []), r]);
  const loose = (tag) => of.get(tag).some((r) => !r.parent_tag && !r.parent_interest);
  const ends = (tag, seen = []) => {
    assert.ok(!seen.includes(tag), `a ring: ${[...seen, tag].join(' > ')}`);
    assert.ok(of.has(tag) && !loose(tag), `${[...seen, tag].join(' > ')} stops short of an Interest`);
    for (const r of of.get(tag)) if (r.parent_tag) ends(r.parent_tag, [...seen, tag]);
  };
  for (const tag of of.keys()) loose(tag) ? assert.equal(of.get(tag).length, 1, tag) : ends(tag);
});

test('the table refuses a Tag as its own parent, two parents in one row, and a loose mark in slot 2', async () => {
  await list(['story one', 'story two']);
  const add = (...v) => db.query('insert into private.tag_parents (tag, slot, parent_tag, parent_interest) values ($1, $2, $3, $4)', v);
  await assert.rejects(add('story one', 1, 'story one', null), /check/);
  await assert.rejects(add('story one', 1, 'story two', 'games'), /check/);
  await assert.rejects(add('story one', 2, null, null), /check/);
  await assert.rejects(add('no such tag', 1, null, 'games'), /foreign key/);
  await add('story one', 1, 'story two', null);
  await db.exec(`update private.tags set word = 'story three' where word = 'story two'`);
  assert.deepEqual(await rows(`select parent_tag from private.tag_parents where tag = 'story one'`), [{ parent_tag: 'story three' }]);
});

test('no app key reads it', async () => {
  for (const role of ['anon', 'authenticated', 'watch']) {
    await db.exec(`set role ${role}`);
    try { await assert.rejects(db.query('select 1 from private.tag_parents'), /permission denied/, role); } finally { await db.exec('reset role'); }
  }
});
