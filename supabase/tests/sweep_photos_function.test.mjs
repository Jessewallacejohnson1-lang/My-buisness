// The sweep-photos edge function (supabase/functions/sweep-photos/index.ts, BP app break-it 34): it removes what the
// database lists, a bucket at a time, until the list is empty. The list and Storage are faked; what the list holds
// is the real database's story (unused_photos.test.mjs). Run: `npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { sweep } from '../functions/sweep-photos/index.ts';

// Storage holding `files`; `stuck` names never go.
function storage(files, stuck = []) {
  const held = new Set(files.map((f) => `${f.bucket}/${f.name}`));
  const calls = [];
  return {
    held, calls,
    list: async () => [...held].slice(0, 2).map((k) => ({ bucket: k.split('/')[0], name: k.split('/').slice(1).join('/') })),
    remove: async (bucket, names) => {
      calls.push({ bucket, names });
      const going = names.filter((n) => !stuck.includes(n));
      for (const n of going) held.delete(`${bucket}/${n}`);
      return going.length;
    },
  };
}

test('it lists and removes until nothing is listed, each bucket in its own call', async () => {
  const s = storage([{ bucket: 'avatars', name: 'a/1.jpg' }, { bucket: 'event-images', name: 'a/2.jpg' },
                     { bucket: 'avatars', name: 'b/3.jpg' }]);
  assert.deepEqual(await sweep(s.list, s.remove), { removed: 3, stuck: 0 });
  assert.equal(s.held.size, 0);
  assert.deepEqual(s.calls, [{ bucket: 'avatars', names: ['a/1.jpg'] }, { bucket: 'event-images', names: ['a/2.jpg'] },
                             { bucket: 'avatars', names: ['b/3.jpg'] }]);
});

test('an empty list removes nothing', async () => {
  const s = storage([]);
  assert.deepEqual(await sweep(s.list, s.remove), { removed: 0, stuck: 0 });
  assert.deepEqual(s.calls, []);
});

test('a file Storage will not give up stops the run and is counted, it does not spin', async () => {
  const s = storage([{ bucket: 'avatars', name: 'a/stuck.jpg' }], ['a/stuck.jpg']);
  assert.deepEqual(await sweep(s.list, s.remove), { removed: 0, stuck: 1 });
  assert.equal(s.calls.length, 1);
});

test('a list that never empties ends after 20 rounds', async () => {
  let rounds = 0;
  const did = await sweep(async () => (rounds++, [{ bucket: 'avatars', name: `a/${rounds}.jpg` }]), async () => 1);
  assert.deepEqual({ did, rounds }, { did: { removed: 20, stuck: 0 }, rounds: 20 });
});
