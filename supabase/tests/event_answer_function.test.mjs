// The event answer (supabase/functions/event-answer/handle.ts, BP app onboarding 74): the app's body sent to handle()
// with the database and the model faked, checking the status, the Interests answered, what was kept on the row and
// what the model was shown. The token check and the real clients stay in index.ts. Run: `npm test` here.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { handle, INTERESTS, LIMIT } from '../functions/event-answer/handle.ts';

const ME = 'user-1';

// The database: the caller's town_profiles row (or none), the Events the title search finds, a failing read, and every
// call made: { read, where }, { upsert, row }, { events, like }.
function fakeDb({ row = null, events = [], failRead = false, failWrite = false } = {}) {
  const calls = [];
  return {
    calls,
    from(table) {
      const call = table === 'club_events' ? { events: true } : { read: table };
      calls.push(call);
      const q = {
        select: () => q,
        eq: (col, v) => (call.where = { ...call.where, [col]: v }, q),
        ilike: (_col, v) => (call.like = v, q),
        order: () => q,
        limit: async () => ({ data: events, error: null }),
        maybeSingle: async () => ({ data: failRead ? null : row, error: failRead ? { message: 'down' } : null }),
        upsert: async (set) => (Object.assign(call, { upsert: table, row: set }), delete call.read,
                                { error: failWrite ? { message: 'down' } : null }),
      };
      return q;
    },
  };
}

// The model: one answer, and what it was asked.
function fakeModel(answer) {
  const asked = [];
  const ask = async (request) => {
    asked.push(request);
    if (answer instanceof Error) throw answer;
    if (answer instanceof Response) return answer;
    return Response.json({ stop_reason: 'end_turn', usage: {}, content: [{ type: 'text', text: JSON.stringify(answer) }] });
  };
  return { ask, asked };
}

test('Joetown Rocks: kept on the row, read with the Town\'s Event of that name, answered with its Interests', async () => {
  const db = fakeDb({ events: [{ title: 'Joetown Rocks — Concert & Fireworks', description: 'The Joetown Rocks parish festival opens: live music and fireworks.' }] });
  const model = fakeModel({ interests: ['live_music', 'festivals'] });
  const out = await handle({ answer: '  Joetown   Rocks ' }, ME, db, model.ask);
  assert.deepEqual(out, { status: 200, body: { interests: ['live_music', 'festivals'] } });
  assert.deepEqual(db.calls.find((c) => c.upsert), { upsert: 'town_profiles', row: { user_id: ME, event_answer: 'Joetown Rocks' } });
  assert.equal(db.calls.find((c) => c.events).like, '%Joetown Rocks%');
  const shown = model.asked[0].messages[0].content[0].text;
  assert.match(shown, /^Answer: Joetown Rocks\nEvent in the town: Joetown Rocks — Concert & Fireworks \(The Joetown Rocks parish festival/);
  assert.equal(model.asked[0].model, 'claude-haiku-5-5');
});

test('nothing made up gets through: ids off the list, repeats and past three go', async () => {
  const model = fakeModel({ interests: ['live_music', 'concerts', 'live_music', 'networking', 'festivals', 'dining', 'bars', 7] });
  const out = await handle({ answer: 'Summerfest' }, ME, fakeDb(), model.ask);
  assert.deepEqual(out.body, { interests: ['live_music', 'festivals', 'dining'] });
});

test('an answer it can\'t read gives nothing, kept all the same', async () => {
  for (const said of [{ interests: [] }, { nope: 1 }, new Response('overloaded', { status: 529 }), new TypeError('fetch failed'),
                      Response.json({ stop_reason: 'refusal', content: [] }),
                      Response.json({ stop_reason: 'end_turn', content: [{ type: 'text', text: 'Sounds fun!' }] })]) {
    const db = fakeDb();
    const out = await handle({ answer: 'asdf' }, ME, db, fakeModel(said).ask);
    assert.deepEqual(out.body, { interests: [] });
    assert.ok(db.calls.some((c) => c.upsert), 'the answer is kept');
  }
});

test('the same words twice ask the model once', async () => {
  const model = fakeModel({ interests: ['live_music'] });
  const out = await handle({ answer: 'Joetown Rocks' }, ME, fakeDb({ row: { event_answer: 'Joetown Rocks', onboarded_at: null } }), model.ask);
  assert.deepEqual(out, { status: 200, body: { interests: [] } });
  assert.equal(model.asked.length, 0);
});

test('after onboarding, no read', async () => {
  const model = fakeModel({ interests: ['live_music'] });
  const db = fakeDb({ row: { event_answer: null, onboarded_at: '2026-12-26T01:00:00Z' } });
  const out = await handle({ answer: 'Joetown Rocks' }, ME, db, model.ask);
  assert.equal(out.status, 403);
  assert.equal(model.asked.length, 0);
  assert.ok(!db.calls.some((c) => c.upsert));
});

test('no words, too many or not words: refused, nothing kept, nothing asked', async () => {
  for (const answer of ['', '   ', 'x'.repeat(LIMIT + 1), 42, undefined]) {
    const db = fakeDb();
    const model = fakeModel({ interests: ['live_music'] });
    const out = await handle({ answer }, ME, db, model.ask);
    assert.equal(out.status, 400);
    assert.equal(db.calls.length + model.asked.length, 0);
  }
  assert.equal((await handle({ answer: 'é'.repeat(LIMIT) }, ME, fakeDb(), fakeModel({ interests: [] }).ask)).status, 200);
});

test('a database that fails keeps the model out', async () => {
  for (const db of [fakeDb({ failRead: true }), fakeDb({ failWrite: true })]) {
    const model = fakeModel({ interests: ['live_music'] });
    assert.equal((await handle({ answer: 'Joetown Rocks' }, ME, db, model.ask)).status, 502);
    assert.equal(model.asked.length, 0);
  }
});

test('a search wildcard in the answer is only a letter', async () => {
  const db = fakeDb();
  await handle({ answer: '100% fun, (really)' }, ME, db, fakeModel({ interests: [] }).ask);
  assert.equal(db.calls.find((c) => c.events).like, '%100  fun   really%');
});

test('the list is the Interests circles\' ids, Business & networking aside', () => {
  const swift = readFileSync(new URL('../../BlockParty/Backend/Interests.swift', import.meta.url), 'utf8');
  const rows = swift.slice(swift.indexOf('static let rows'), swift.indexOf('static let circles'));
  const saved = new Set([...rows.matchAll(/ids: \[([^\]]*)\]|saves: \[([^\]]*)\]/g)]
    .flatMap((m) => (m[1] ?? m[2]).match(/"[a-z_]+"/g) ?? []).map((s) => s.slice(1, -1)));
  // Campus life saves `collegeIds`, which the rows name by that word.
  const college = swift.match(/static let collegeIds = \[([^\]]*)\]/)[1].match(/"[a-z_]+"/g).map((s) => s.slice(1, -1));
  college.forEach((id) => saved.add(id));
  assert.deepEqual(Object.keys(INTERESTS).sort(), [...saved].sort());
  const labels = Object.fromEntries([...swift.matchAll(/Interest\(id: "([a-z_]+)", label: "([^"]+)"\)/g)].map((m) => [m[1], m[2]]));
  for (const [id, label] of Object.entries(INTERESTS)) assert.equal(label, labels[id], id);
});
