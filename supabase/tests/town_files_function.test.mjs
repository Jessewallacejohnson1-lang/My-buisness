// The town-files edge function (supabase/functions/town-files/index.ts, BP app launch-ready 32): each read in
// requests.json sent once as someone signed out, each answer kept as a file, files.json naming the ones that came
// back whole. Its reads and saves are faked; the read rules behind "everyone" are the real database's. Run: `npm test`
// in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { build } from '../functions/town-files/index.ts';
import requests from '../functions/town-files/requests.json' with { type: 'json' };
import { realDatabase } from './fixture.mjs';

const NOW = new Date('2026-12-11T04:01:00.000Z');
const answer = (r) => JSON.stringify([{ read: r.file }]);
const saving = () => {
  const saved = new Map();
  return { saved, put: async (file, bytes) => { saved.set(file, new TextDecoder().decode(bytes)); } };
};
const quiet = (t) => t.mock.method(console, 'error', () => {});

test('every read is sent as someone signed out would send it, kept whole, then named in files.json', async () => {
  const sent = [];
  const { saved, put } = saving();
  const did = await build(requests, async (r) => { sent.push(r); return new Response(answer(r)); }, put, null, NOW);
  assert.deepEqual(did, { kept: requests.map((r) => r.file), failed: [] });
  assert.deepEqual(sent, requests);
  for (const r of requests) assert.equal(saved.get(r.file), answer(r));
  const manifest = JSON.parse(saved.get('files.json'));
  assert.deepEqual(manifest, { built_at: NOW.toISOString(), files: requests.map(({ chain, ...r }) => r) });
  assert.equal([...saved.keys()].at(-1), 'files.json', 'files.json is saved last, once every file it names is in');
});

test("the Town feed's 12 rolls: each sent with the roll before it's first four cards, named without them", async () => {
  const rolls = requests.filter((r) => r.chain);
  assert.deepEqual(rolls.map((r) => r.body), [...Array(12)].map((_, i) => ({ p_news: true, p_top_seed: i + 1 })));
  assert.ok(rolls.every((r) => r.path === 'rpc/get_town_feed' && !r.everyone));
  const sent = [];
  const { saved, put } = saving();
  const ids = (r) => [...Array(6)].map((_, i) => ({ id: `${r.file}-${i}` }));
  await build(requests, async (r) => { sent.push(r); return new Response(JSON.stringify(ids(r))); }, put, null, NOW);
  const sentRolls = sent.filter((r) => r.chain);
  assert.equal(sentRolls[0].body.p_last_top, undefined, 'the first roll follows none');
  for (let i = 1; i < 12; i += 1) {
    assert.deepEqual(sentRolls[i].body.p_last_top, ids(rolls[i - 1]).slice(0, 4).map((x) => x.id));
  }
  assert.equal(sent.find((r) => r.file === 'feed-later.json').body.p_last_top, undefined, 'only the rolls chain');
  const named = JSON.parse(saved.get('files.json')).files.filter((r) => r.path === 'rpc/get_town_feed');
  assert.ok(named.every((r) => !('chain' in r) && !('p_last_top' in r.body)), 'files.json names the read the app sends');
});

test('a read that fails or answers no JSON is left out of files.json, so the app reads it from the database', async (t) => {
  quiet(t);
  const { saved, put } = saving();
  const get = async (r) => r.file === 'calendar.json' ? new Response('{"code":"57014"}', { status: 500 })
    : r.file === 'groups.json' ? new Response('<html>Bad gateway</html>') : new Response(answer(r));
  const did = await build(requests, get, put, null, NOW);
  assert.deepEqual(did.failed, ['calendar.json', 'groups.json']);
  const named = JSON.parse(saved.get('files.json')).files.map((r) => r.file);
  assert.ok(!named.includes('calendar.json') && !named.includes('groups.json'));
  assert.equal(named.length, requests.length - 2);
  assert.ok(!saved.has('calendar.json') && !saved.has('groups.json'), 'a bad answer never replaces a good file');
});

test('a read that throws (no answer) is left out too, and the rest go on', async (t) => {
  quiet(t);
  const { saved, put } = saving();
  const get = async (r) => { if (r.file === 'places.json') throw new TypeError('fetch failed'); return new Response(answer(r)); };
  const did = await build(requests, get, put, null, NOW);
  assert.deepEqual(did.failed, ['places.json']);
  assert.equal(JSON.parse(saved.get('files.json')).files.length, requests.length - 1);
});

test('a second call within a minute of files.json reads nothing; a minute on, it reads again', async () => {
  let reads = 0;
  const get = async (r) => { reads += 1; return new Response(answer(r)); };
  const last = { built_at: new Date(NOW.getTime() - 59_000).toISOString(), files: requests };
  assert.deepEqual(await build(requests, get, saving().put, last, NOW), { paced: last.built_at });
  assert.equal(reads, 0);
  const older = { built_at: new Date(NOW.getTime() - 60_000).toISOString(), files: requests };
  await build(requests, get, saving().put, older, NOW);
  assert.equal(reads, requests.length);
});

test('only a table read whose read rule is the same signed in and signed out answers everyone from its file', async () => {
  // A database function can answer by who asks (auth.uid()), so only a signed-out reader takes its file.
  for (const r of requests.filter((r) => r.path.startsWith('rpc/'))) assert.equal(r.everyone, false, r.file);
  const db = await realDatabase();
  for (const r of requests.filter((r) => r.everyone)) {
    const { rows } = await db.query(
      `select roles::text[] as roles, qual from pg_policies
        where schemaname = 'public' and tablename = $1 and cmd in ('SELECT', 'ALL')
          and roles && array['anon', 'authenticated', 'public']::name[]`, [r.path]);
    assert.ok(rows.length > 0, `${r.path}: a read rule for the app`);
    for (const p of rows) {
      const both = p.roles.includes('public') || (p.roles.includes('anon') && p.roles.includes('authenticated'));
      assert.ok(both, `${r.path}: a read rule for only one of signed in and signed out (${p.roles})`);
      assert.ok(!/auth\.uid|auth\.jwt|auth\.role|current_user/.test(p.qual ?? ''), `${r.path}: a rule by who reads`);
    }
  }
});

test("the next days' file is read signed in too (Search, by name): activities_next never asks who is reading", async () => {
  assert.ok(requests.some((r) => r.file === 'activities-next.json' && r.body.p_teams === null));
  const db = await realDatabase();
  const { rows } = await db.query(
    `select proname, prosrc from pg_proc where proname in ('activities_next', 'activities_next_build', 'activity_has_event')`);
  assert.equal(rows.length, 3);
  for (const r of rows) assert.ok(!/auth\.|current_user|request\.jwt/.test(r.prosrc), `${r.proname} answers by who reads`);
});
