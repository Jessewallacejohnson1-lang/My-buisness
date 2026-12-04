// Every migration file has a version of its own. Supabase keys applied migrations by the
// 14-digit prefix, so two files sharing one can't both be applied: on 2026-10-16 the friends
// migration and place_picture were both written as 20261016180000 by two chats at once (BP app
// retro, 2026-10-17). Run: `npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';

const dir = new URL('../migrations', import.meta.url).pathname;

test('every migration file has its own 14-digit version', () => {
  const files = readdirSync(dir).filter((f) => f.endsWith('.sql'));
  const badName = files.filter((f) => !/^\d{14}_[a-z0-9_]+\.sql$/.test(f));
  assert.deepEqual(badName, [], 'name it <yyyymmddhhmmss>_<what_it_does>.sql');
  // A plain fold, not Object.groupBy: GitHub's runner may carry Node 20.
  const byVersion = {};
  for (const f of files) (byVersion[f.slice(0, 14)] ??= []).push(f);
  const shared = Object.values(byVersion).filter((group) => group.length > 1);
  assert.deepEqual(shared, [], 'renumber the newer file past the newest migration on main');
});

// A function much copied into migrations is edited in its own source file, and each migration that remakes it holds
// that file word for word, so a change reads as a small diff of the file. The Town feed first (BP app codebase-health-2,
// ticket 12: a stale copy took the friends lift out of the live feed on 2026-10-17), then the three November copied
// whole into 8 to 13 migrations each (BP app faster-ships 04).
const SOURCES = {
  'town_feed.sql': ['private.town_feed', 'public.get_town_feed'],
  'apply_judged.sql': ['public.apply_judged'],
  'event_cards.sql': ['private.event_cards'],
  'event_picture.sql': ['public.event_picture'],
};

for (const [file, names] of Object.entries(SOURCES)) {
  test(`the newest migration that makes ${names.join(' or ')} holds supabase/${file} word for word`, () => {
    const makes = new RegExp(`create\\s+(or\\s+replace\\s+)?function\\s+(${names.join('|').split('.').join('\\.')})\\s*\\(`, 'i');
    const newest = readdirSync(dir).filter((f) => f.endsWith('.sql')).sort()
      .filter((f) => makes.test(readFileSync(`${dir}/${f}`, 'utf8'))).at(-1);
    const sql = readFileSync(`${dir}/${newest}`, 'utf8');
    const source = readFileSync(new URL(`../${file}`, import.meta.url), 'utf8').trim();
    assert.ok(sql.includes(source), `${newest} is not a copy of supabase/${file}. Edit that file, then ` +
      `\`supabase migration new <name>\` and \`cat supabase/${file} >> <the new file>\`. When it is your own ` +
      'and not applied yet, replace its copy instead.');
    // Nothing left over: an emptied or cut source file still passes the check above, and so does a
    // function hand-written below the copy.
    assert.doesNotMatch(sql.split(source).join(''), makes,
      `${newest} makes ${names.join(' or ')} outside its copy of supabase/${file}, or that file has lost part of it`);
  });
}
