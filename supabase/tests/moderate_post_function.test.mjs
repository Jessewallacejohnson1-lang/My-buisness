// The instant check itself (supabase/functions/moderate-post/handle.ts, BP app docs/plans/codebase-health-3, ticket
// 11): one story per request kind, each sending the app's body to handle() with the database and the model faked, and
// checking the status, the answer, the database calls made, the photo files taken down and what the model was asked.
// The token check and the real clients stay in index.ts. Node 24 imports the TypeScript as it is. Run: `npm test` here.
import { test, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import { handle, inTown } from '../functions/moderate-post/handle.ts';

const ME = 'user-1';

// The app's name is one word (BP app GLOSSARY, BlockParty.): a check's reason repeats the name its rule gives it.
test("no check's rule spells the app's name as two words", async () => {
  const { readFile } = await import('node:fs/promises');
  const source = await readFile(new URL('../functions/moderate-post/handle.ts', import.meta.url), 'utf8');
  assert.doesNotMatch(source, /Block Party/);
});
const PHOTO = (file) => `https://db.example/storage/v1/object/public/event-images/${file}`;

// The database: each rpc's answer by name ({ data, error }), each table's row for .single() (only the columns asked
// for come back, as from the real one), each table's write error, and every call made, in order: { rpc, args },
// { read, where }, { write, set, where }, { drop, where }, { remove }.
function fakeDb({ rpc = {}, rows = {}, failWrite = {} }) {
  const calls = [];
  return {
    calls,
    rpc: async (name, args) => (calls.push({ rpc: name, args }), rpc[name] ?? { data: null, error: null }),
    from(table) {
      const call = { read: table };
      calls.push(call);
      let cols = [];
      const row = rows[table];
      const q = {
        select: (list) => (cols = list.split(',').map((c) => c.trim()), q),
        update: (set) => (delete call.read, Object.assign(call, { write: table, set }), q),
        delete: () => (delete call.read, Object.assign(call, { drop: table }), q),
        eq: (col, v) => (call.where = { ...call.where, [col]: v }, q),
        in: (col, v) => (call.where = { ...call.where, [col]: v }, q),
        // An embedded table, `polls(choices)`, comes back under its own name, as PostgREST sends it.
        single: async () => ({ data: row ? Object.fromEntries(cols.map((c) => c.replace(/\(.*\)$/, '')).map((c) => [c, row[c] ?? null]))
                                         : null, error: null }),
        then: (done, failed) => Promise.resolve({ error: failWrite[table] ?? null }).then(done, failed),
      };
      return q;
    },
    storage: {
      from: (bucket) => ({
        remove: async (files) => (calls.push({ remove: files, bucket }), { data: [], error: null }),
      }),
    },
  };
}

// The model: its answers in the order the readings are asked. A plain { ok, reason } is a clean answer; the others
// below are its ways of giving none. Each request is kept as its rule and what it was shown (words, then photo links).
const yes = { ok: true, reason: '' };
const no = (reason) => ({ ok: false, reason });
const busy = () => new Response('overloaded', { status: 529 });
const refused = () => Response.json({ stop_reason: 'refusal', content: [] });
const rambled = () => Response.json({ stop_reason: 'end_turn', content: [{ type: 'text', text: 'Looks fine to me.' }] });
const offline = () => new TypeError('fetch failed');

const RULES = {
  post: /^You moderate posts/, note: /^You read short notes/, comment: /^You read comments/,
  group: /^You check new groups/, 'group second': /^You are a second.*wants to start a group/s,
  place: /^You check where a group/, 'place second': /^You are a second.*wrote where it meets/s,
  ask: /^You check new pages/, 'ask second': /^You are a second.*added a page/s,
  profile: /^You check what a neighbor shows about themselves/, 'profile second': /^You are a second.*beside what they post/s,
};
const SETTINGS = { model: 'claude-haiku-5-5', max_tokens: 1024, output_config: { effort: 'low' } };

function fakeModel(answers) {
  const asked = [];
  const settings = [];
  const ask = async ({ system, messages, ...rest }) => {
    settings.push({ ...rest, turns: messages.map((m) => m.role) });
    asked.push({
      rule: Object.keys(RULES).find((k) => RULES[k].test(system)),
      says: messages[0].content.map((c) => c.type === 'text' ? c.text : c.source.url),
    });
    const a = answers[asked.length - 1];
    if (a instanceof Error) throw a;
    if (a instanceof Response) return a;
    return Response.json({ stop_reason: 'end_turn', usage: {}, content: [{ type: 'text', text: JSON.stringify(a) }] });
  };
  return { ask, asked, settings };
}

// One request: what handle() answered, every database call, and what the model was asked.
async function send(body, { rpc = {}, rows = {}, failWrite = {}, answers = [], pin = async () => null } = {}) {
  const db = fakeDb({ rpc, rows, failWrite });
  const model = fakeModel(answers);
  const { status, body: answer } = await handle(body, ME, db, model.ask, pin);
  assert.equal(model.asked.length, answers.length, 'the model was asked once per answer given');
  for (const s of model.settings) assert.deepEqual(s, { ...SETTINGS, turns: ['user'] }, 'the model and its settings');
  return { status, answer, calls: db.calls, asked: model.asked };
}

beforeEach((t) => {
  t.mock.method(console, 'log', () => {});
  t.mock.method(console, 'error', () => {});
});

const EVENT = {
  id: 'e1', kind: 'event', title: 'Pancake breakfast', event_date: '2026-12-06', start_time: '08:00',
  location: 'Church of St. Joseph', more_places: ['Parish Center'], description: 'All you can eat.',
  image_url: PHOTO('user-1/e1.jpg'), more_photos: null,
};

test('submit, yes: the Event goes live while it is still pending', async () => {
  assert.deepEqual(await send({ submit: 'e1' }, {
    rpc: { claim_submit: { data: true, error: null } }, rows: { club_events: EVENT }, answers: [yes],
  }), {
    status: 200, answer: { ok: true, reason: '' },
    calls: [
      { rpc: 'claim_submit', args: { p_event: 'e1', p_user: ME } },
      { read: 'club_events', where: { id: 'e1' } },
      { write: 'club_events', set: { status: 'approved' }, where: { id: 'e1', status: 'pending' } },
    ],
    asked: [{ rule: 'post', says: [
      'Kind: event\nTitle: Pancake breakfast\nWhen: 2026-12-06 08:00\nLocation: Church of St. Joseph; Parish Center\n' +
      'Description: All you can eat.',
      PHOTO('user-1/e1.jpg'),
    ] }],
  });
});

const POST = {
  id: 'e1', kind: 'post', title: 'First sledding of the year', event_date: null, start_time: null,
  location: 'Klinefelter Park', more_places: null, description: null,
  image_url: PHOTO('user-1/e1.jpg'), more_photos: [PHOTO('user-1/e1-2.jpg'), 'https://elsewhere.example/hill.jpg'],
};

test('submit, no: declined with the reason, and every photo of ours comes down with it', async () => {
  assert.deepEqual(await send({ submit: 'e1' }, {
    rpc: { claim_submit: { data: true, error: null } }, rows: { club_events: POST },
    answers: [no('The third photo shows a phone number.')],
  }), {
    status: 200, answer: { ok: false, reason: 'The third photo shows a phone number.' },
    calls: [
      { rpc: 'claim_submit', args: { p_event: 'e1', p_user: ME } },
      { read: 'club_events', where: { id: 'e1' } },
      { write: 'club_events', set: { status: 'rejected', review_reason: 'declined' }, where: { id: 'e1' } },
      { remove: ['user-1/e1.jpg', 'user-1/e1-2.jpg'], bucket: 'event-images' },
    ],
    asked: [{ rule: 'post', says: [
      'Kind: post\nWords: First sledding of the year\nLocation: Klinefelter Park',
      'Photo 1 of 3', PHOTO('user-1/e1.jpg'), 'Photo 2 of 3', PHOTO('user-1/e1-2.jpg'),
      'Photo 3 of 3', 'https://elsewhere.example/hill.jpg',
    ] }],
  });
});

test('submit, no answer: it stays pending and claimed for the Review queue; sent twice or past the 10 is a 429', async () => {
  const claimed = { rpc: { claim_submit: { data: true, error: null } }, rows: { club_events: EVENT } };
  for (const none of [busy(), refused(), rambled(), offline()]) {
    const r = await send({ submit: 'e1' }, { ...claimed, answers: [none] });
    assert.deepEqual([r.status, r.answer, r.calls.length], [502, { ok: false, reason: 'Could not auto-check.' }, 2]);
  }
  const unclaimed = await send({ submit: 'e1' }, { rpc: { claim_submit: { data: false, error: null } } });
  assert.deepEqual([unclaimed.status, unclaimed.answer], [429, { ok: false, reason: 'Not checked.' }]);
  const failed = await send({ submit: 'e1' }, { rpc: { claim_submit: { data: null, error: { message: 'down' } } } });
  assert.deepEqual([failed.status, failed.answer], [502, { ok: false, reason: 'Could not auto-check.' }]);
  const gone = await send({ submit: 'e1' }, { rpc: claimed.rpc });
  assert.deepEqual([gone.status, gone.calls.length], [502, 2]);
  const notWritten = await send({ submit: 'e1' }, { ...claimed, failWrite: { club_events: { message: 'down' } }, answers: [yes] });
  assert.deepEqual([notWritten.status, notWritten.answer], [502, { ok: false, reason: 'Could not auto-check.' }]);
});

test('submit, a post (backlog 74): the same reading names its kind, sent back only with a yes', async () => {
  const claimed = { rpc: { claim_submit: { data: true, error: null } }, rows: { club_events: POST } };
  const pet = await send({ submit: 'e1' }, { ...claimed, answers: [{ ...yes, kind: 'pet' }] });
  assert.deepEqual([pet.status, pet.answer, pet.asked.map((a) => a.rule)], [200, { ok: true, reason: '', kind: 'pet' }, ['post']]);
  const unsure = await send({ submit: 'e1' }, { ...claimed, answers: [{ ...yes, kind: 'none' }] });
  assert.deepEqual(unsure.answer, { ok: true, reason: '' });
  const declined = await send({ submit: 'e1' }, { ...claimed, answers: [{ ...no('Keep it kind.'), kind: 'pet' }] });
  assert.deepEqual(declined.answer, { ok: false, reason: 'Keep it kind.' });
  // An Event is never asked, and a kind it gives anyway stays off its answer.
  const event = await send({ submit: 'e1' }, { ...claimed, rows: { club_events: EVENT }, answers: [{ ...yes, kind: 'pet' }] });
  assert.deepEqual(event.answer, { ok: true, reason: '' });
  // What each was asked: the kind's rule follows the post's own, for a post alone.
  const systems = [];
  for (const row of [POST, EVENT]) {
    const ask = async ({ system }) => (systems.push(system),
      Response.json({ stop_reason: 'end_turn', usage: {}, content: [{ type: 'text', text: JSON.stringify(yes) }] }));
    await handle({ submit: 'e1' }, ME, fakeDb({ ...claimed, rows: { club_events: row } }), ask);
  }
  assert.match(systems[0], /^You moderate posts[\s\S]*"kind": "<one name or none>", "emergency": "danger"\|"missing"\|false\}$/);
  assert.doesNotMatch(systems[1], /kind"/);
});

test('submit, an emergency post (BP app friends 38): once live, its Community story is asked for; nothing else asks', async () => {
  const claimed = { rpc: { claim_submit: { data: true, error: null } }, rows: { club_events: POST } };
  const asks = (r) => r.calls.filter((c) => c.rpc === 'add_emergency_story');
  const live = await send({ submit: 'e1' }, { ...claimed, answers: [{ ...yes, emergency: 'danger' }] });
  assert.deepEqual([live.answer, live.calls.at(-1)],
    [{ ok: true, reason: '' }, { rpc: 'add_emergency_story', args: { p_post: 'e1', p_missing: false } }]);
  // A missing person is marked so: it stays 7 days, not 2.
  const missing = await send({ submit: 'e1' }, { ...claimed, answers: [{ ...yes, emergency: 'missing' }] });
  assert.deepEqual(missing.calls.at(-1), { rpc: 'add_emergency_story', args: { p_post: 'e1', p_missing: true } });
  // Approved first: the database's rule reads the post as live.
  assert.deepEqual(live.calls.map((c) => c.rpc ?? c.read ?? c.write), ['claim_submit', 'club_events', 'club_events', 'add_emergency_story']);
  // Not one: everyday, unsure, or a name it doesn't have; declined; an Event; or approving it failed.
  for (const [answer, row, failWrite] of [[yes, POST], [{ ...yes, emergency: false }, POST], [{ ...yes, emergency: true }, POST],
                                          [{ ...yes, emergency: 'fire' }, POST],
                                          [{ ...no('Keep it kind.'), emergency: 'danger' }, POST], [{ ...yes, emergency: 'danger' }, EVENT],
                                          [{ ...yes, emergency: 'danger' }, POST, { club_events: { message: 'down' } }]]) {
    assert.deepEqual(asks(await send({ submit: 'e1' }, { ...claimed, rows: { club_events: row }, failWrite, answers: [answer] })), []);
  }
  // One a rule keeps out says so in the logs; a written one doesn't.
  const logged = [];
  const log = console.log;
  console.log = (...a) => logged.push(a.join(' '));
  try {
    await send({ submit: 'e1' }, { rpc: { ...claimed.rpc, add_emergency_story: { data: false, error: null } }, rows: claimed.rows,
                                   answers: [{ ...yes, emergency: 'danger' }] });
    await send({ submit: 'e1' }, { rpc: { ...claimed.rpc, add_emergency_story: { data: true, error: null } }, rows: claimed.rows,
                                   answers: [{ ...yes, emergency: 'danger' }] });
  } finally { console.log = log; }
  assert.deepEqual(logged.filter((l) => l.includes('emergency')), ['moderate-post: emergency kept out e1']);
  // A story the database won't write leaves the post live.
  const refused = await send({ submit: 'e1' }, { rpc: { ...claimed.rpc, add_emergency_story: { data: null, error: { message: 'down' } } },
                                                 rows: claimed.rows, answers: [{ ...yes, emergency: 'danger' }] });
  assert.deepEqual([refused.status, refused.answer], [200, { ok: true, reason: '' }]);
});

test('submit, a poll (BP app backlog 95): its choices are read with its question', async () => {
  const poll = { ...POST, title: 'Best pizza in town?', image_url: null, more_photos: null, location: null,
                 polls: { choices: ['Bad Habit', "Kay's Kitchen"] } };
  const said = await send({ submit: 'e1' }, { rpc: { claim_submit: { data: true, error: null } }, rows: { club_events: poll },
                                             answers: [yes] });
  assert.deepEqual(said.asked[0].says, ["Kind: post\nWords: Best pizza in town?\nPoll choices: Bad Habit / Kay's Kitchen"]);
});

const CLUB = { name: 'Thursday Runners', kind: 'Running', image_url: PHOTO('user-1/group-g1.jpg') };
const newGroup = (answers) => send({ group: 'g1' }, {
  rpc: { claim_group_check: { data: true, error: null } }, rows: { clubs: CLUB }, answers,
});
const groupRead = { says: ['Group name: Thursday Runners\nKind of group: Running', PHOTO('user-1/group-g1.jpg')] };

test('a new Group, both readings yes: it goes live while it is still pending', async () => {
  assert.deepEqual(await newGroup([yes, yes]), {
    status: 200, answer: { ok: true, reason: '' },
    calls: [
      { rpc: 'claim_group_check', args: { p_club: 'g1', p_user: ME } },
      { read: 'clubs', where: { id: 'g1' } },
      { write: 'clubs', set: { status: 'approved' }, where: { id: 'g1', status: 'pending' } },
    ],
    asked: [{ rule: 'group', ...groupRead }, { rule: 'group second', ...groupRead }],
  });
});

test("a new Group, both readings no: rejected with the first one's reason, and its photo comes down", async () => {
  assert.deepEqual(await newGroup([no('Please pick a kinder name.'), no('The name mocks a person.')]), {
    status: 200, answer: { ok: false, reason: 'Please pick a kinder name.' },
    calls: [
      { rpc: 'claim_group_check', args: { p_club: 'g1', p_user: ME } },
      { read: 'clubs', where: { id: 'g1' } },
      { write: 'clubs', set: { status: 'rejected', image_url: null }, where: { id: 'g1', status: 'pending' } },
      { remove: ['user-1/group-g1.jpg'], bucket: 'event-images' },
    ],
    asked: [{ rule: 'group', ...groupRead }, { rule: 'group second', ...groupRead }],
  });
});

test('a new Group, a split or no answer: it waits for the Review queue (202), and nothing is written', async () => {
  for (const answers of [[yes, no('Selling.')], [no('Selling.'), yes], [yes, busy()], [offline(), no('Selling.')],
                         [refused(), rambled()]]) {
    const r = await newGroup(answers);
    assert.deepEqual([r.status, r.answer, r.calls.map((c) => c.rpc ?? c.read ?? c.write)],
      [202, { ok: false, reason: 'Waiting.' }, ['claim_group_check', 'clubs']]);
  }
  const gone = await send({ group: 'g1' }, { rpc: { claim_group_check: { data: true, error: null } } });
  assert.deepEqual([gone.status, gone.answer], [502, { ok: false, reason: 'Could not auto-check.' }]);
  const failed = await send({ group: 'g1' }, { rpc: { claim_group_check: { data: null, error: { message: 'down' } } } });
  assert.deepEqual([failed.status, failed.calls.length], [502, 1]);
});

const EDIT = {
  name: 'Thursday Runners', kind: 'Running', about: 'A slow 5k from the Millstream.', photo: PHOTO('user-1/group-g1-3.jpg'),
  drop: [PHOTO('user-1/group-g1-2.jpg')], check: 'c1',
};
const groupEdit = (edit, answers, rpc = {}) => send({ group: 'g1' }, {
  rpc: { claim_group_check: { data: null, error: null }, claim_group_edit: { data: edit, error: null }, ...rpc }, answers,
});
const editRead = { says: ['Group name: Thursday Runners\nKind of group: Running\nAbout: A slow 5k from the Millstream.',
                          PHOTO('user-1/group-g1-3.jpg')] };
const shape = (r) => [r.status, r.answer, r.calls.map((c) => c.rpc ?? c.remove)];

test('a new Group with an About and two Kinds: both readings are shown them (start-a-group 11)', async () => {
  const r = await send({ group: 'g1' }, {
    rpc: { claim_group_check: { data: true, error: null } },
    rows: { clubs: { ...CLUB, kind2: 'Walking', description: 'A slow 5k from the Millstream.' } }, answers: [yes, yes],
  });
  const read = { says: ['Group name: Thursday Runners\nKind of group: Running, Walking\nAbout: A slow 5k from the Millstream.',
                        PHOTO('user-1/group-g1.jpg')] };
  assert.deepEqual([r.status, r.asked], [200, [{ rule: 'group', ...read }, { rule: 'group second', ...read }]]);
});

test("an Admin's edit with two Kinds: both readings are shown both (start-a-group 11)", async () => {
  const r = await groupEdit({ ...EDIT, kind2: 'Walking' }, [yes, yes], { apply_group_edit: { data: true, error: null } });
  const read = { says: ['Group name: Thursday Runners\nKind of group: Running, Walking\nAbout: A slow 5k from the Millstream.',
                        PHOTO('user-1/group-g1-3.jpg')] };
  assert.deepEqual([r.status, r.asked], [200, [{ rule: 'group', ...read }, { rule: 'group second', ...read }]]);
});

test("a Group edit: a replaced photo comes down first; both yes puts it live, anything less keeps the Group as it was " +
     "and takes the new photo down", async () => {
  assert.deepEqual(await groupEdit(EDIT, [yes, yes], { apply_group_edit: { data: true, error: null } }), {
    status: 200, answer: { ok: true, reason: '' },
    calls: [
      { rpc: 'claim_group_check', args: { p_club: 'g1', p_user: ME } },
      { rpc: 'claim_group_edit', args: { p_club: 'g1', p_user: ME } },
      { remove: ['user-1/group-g1-2.jpg'], bucket: 'event-images' },
      { rpc: 'apply_group_edit', args: { p_club: 'g1', p_user: ME, p_edit: EDIT } },
    ],
    asked: [{ rule: 'group', ...editRead }, { rule: 'group second', ...editRead }],
  });
  const before = ['claim_group_check', 'claim_group_edit', ['user-1/group-g1-2.jpg']];
  const newPhoto = ['user-1/group-g1-3.jpg'];
  assert.deepEqual(shape(await groupEdit(EDIT, [yes, no('Please leave out the web link.')])),
    [200, { ok: false, reason: 'Please leave out the web link.' }, [...before, newPhoto]]);
  assert.deepEqual(shape(await groupEdit(EDIT, [no('Please pick a kinder name.'), no('The name mocks a person.')])),
    [200, { ok: false, reason: 'Please pick a kinder name.' }, [...before, newPhoto]]);
  assert.deepEqual(shape(await groupEdit(EDIT, [no('Please pick a kinder name.'), busy()])),
    [502, { ok: false, reason: 'Could not auto-check.' }, [...before, newPhoto]]);
  // Odd but today's: both yes and the edit no longer applies (a newer one came) answers no with no reason.
  assert.deepEqual(shape(await groupEdit(EDIT, [yes, yes], { apply_group_edit: { data: false, error: null } })),
    [200, { ok: false, reason: '' }, [...before, 'apply_group_edit', newPhoto]]);
  assert.deepEqual(shape(await groupEdit(EDIT, [yes, yes], { apply_group_edit: { data: null, error: { message: 'down' } } })),
    [502, { ok: false, reason: 'Could not auto-check.' }, [...before, 'apply_group_edit']]);
  assert.deepEqual(shape(await groupEdit({ ...EDIT, photo: null }, [yes, no('Selling.')])),
    [200, { ok: false, reason: 'Selling.' }, before], 'no new photo, nothing more to take down');
  // Only a replaced photo (the edit taken back to the Group as it is): nothing to read.
  assert.deepEqual(shape(await groupEdit({ drop: EDIT.drop }, [])), [200, { ok: true, reason: '' }, before]);
  for (const edit of [null, { limit: true }]) {
    assert.deepEqual(shape(await groupEdit(edit, [])),
      [429, { ok: false, reason: 'Not checked.' }, ['claim_group_check', 'claim_group_edit']]);
  }
  assert.deepEqual(shape(await groupEdit(EDIT, [], { claim_group_edit: { data: null, error: { message: 'down' } } })),
    [502, { ok: false, reason: 'Could not auto-check.' }, ['claim_group_check', 'claim_group_edit']]);
});

const WAS = { meets: null, schedule: null, location: null };
const meets = (place, answers, rpc = {}) => send({ group: 'g1', meets: { days: ['thu'], time: '18:00', place } }, {
  rpc: { claim_group_meets: { data: { name: 'Thursday Runners', was: WAS }, error: null }, ...rpc }, answers,
});
const placeRead = { says: ['Group name: Thursday Runners\nMeets at: Millstream Park'] };

test('where a Group meets: read before the plain Group check; both yes saves the days, time and Place together, ' +
     'any no gives the shorter reason and saves nothing', async () => {
  assert.deepEqual(await meets('  Millstream \n Park ', [yes, yes], { apply_group_meets: { data: 'Thursdays, 6 PM', error: null } }), {
    status: 200, answer: { ok: true, reason: '', schedule: 'Thursdays, 6 PM' },
    calls: [
      { rpc: 'claim_group_meets', args: { p_club: 'g1', p_user: ME } },
      { rpc: 'apply_group_meets', args: { p_club: 'g1', p_user: ME, p_was: WAS, p_days: ['thu'], p_weeks: null,
                                          p_time: '18:00', p_where: 'Millstream Park' } },
    ],
    asked: [{ rule: 'place', ...placeRead }, { rule: 'place second', ...placeRead }],
  });
  const names = (r) => [r.status, r.answer, r.calls.map((c) => c.rpc)];
  assert.deepEqual(names(await meets('Millstream Park', [no('Please leave out the phone number.'), no('Leave out the number.')])),
    [200, { ok: false, reason: 'Leave out the number.' }, ['claim_group_meets']]);
  assert.deepEqual(names(await meets('Millstream Park', [yes, no('Please leave out the drugs.')])),
    [200, { ok: false, reason: 'Please leave out the drugs.' }, ['claim_group_meets']]);
  assert.deepEqual(names(await meets('Millstream Park', [no('Please leave out the drugs.'), refused()])),
    [502, { ok: false, reason: 'Could not auto-check.' }, ['claim_group_meets']]);
  assert.deepEqual(names(await meets('Millstream Park', [yes, yes], { apply_group_meets: { data: null, error: null } })),
    [200, { ok: false, reason: 'That just changed. Try again.' }, ['claim_group_meets', 'apply_group_meets']]);
  assert.deepEqual(names(await meets('Millstream Park', [yes, yes], { apply_group_meets: { data: null, error: { message: 'down' } } })),
    [502, { ok: false, reason: 'Could not auto-check.' }, ['claim_group_meets', 'apply_group_meets']]);
  assert.deepEqual(names(await meets('Millstream Park', [], { claim_group_meets: { data: { limit: true }, error: null } })),
    [200, { ok: false, reason: "You've hit today's limit." }, ['claim_group_meets']]);
  assert.deepEqual(names(await meets('Millstream Park', [], { claim_group_meets: { data: null, error: null } })),
    [403, { ok: false, reason: 'Not checked.' }, ['claim_group_meets']]);
  assert.deepEqual(names(await meets('Millstream Park', [], { claim_group_meets: { data: null, error: { message: 'down' } } })),
    [502, { ok: false, reason: 'Could not auto-check.' }, ['claim_group_meets']]);
  assert.equal((await meets('é'.repeat(120), [yes, yes], { apply_group_meets: { data: 'Thursdays', error: null } })).status, 200);
  for (const place of [undefined, '   ', 'a'.repeat(121)]) {
    assert.deepEqual(names(await meets(place, [])), [400, { ok: false, reason: 'Bad request.' }, []], String(place));
  }
});

const PHOTOS = { image_url: PHOTO('user-1/e1.jpg'), more_photos: [PHOTO('user-1/e1-2.jpg')] };
const postEdit = (body, answers, rpc = {}, rows = { club_events: PHOTOS }) => send({ edit: 'e1', ...body }, {
  rpc: { claim_edit: { data: 'claimed', error: null }, ...rpc }, rows, answers,
});

test("a post edit: read with the post's own photos; only a yes writes the words, Place and @ names, and nothing " +
     'ever takes a photo down', async () => {
  const body = { words: 'Sledding again', place: ' Klinefelter Park ', names: ['user-2'] };
  assert.deepEqual(await postEdit(body, [yes], { apply_post_edit: { data: true, error: null } }), {
    status: 200, answer: { ok: true, reason: '' },
    calls: [
      { rpc: 'claim_edit', args: { p_event: 'e1', p_user: ME, p_words: 'Sledding again', p_place: 'Klinefelter Park' } },
      { read: 'club_events', where: { id: 'e1' } },
      { rpc: 'apply_post_edit', args: { p_event: 'e1', p_user: ME, p_words: 'Sledding again', p_place: 'Klinefelter Park',
                                        p_names: ['user-2'] } },
      // New words are not the emergency the check read (friends 38): its Community story goes, any other stays.
      { drop: 'community_stories', where: { post_id: 'e1', why: ['emergency', 'missing person'] } },
    ],
    asked: [{ rule: 'post', says: ['Kind: post\nWords: Sledding again\nLocation: Klinefelter Park',
                                   'Photo 1 of 2', PHOTO('user-1/e1.jpg'), 'Photo 2 of 2', PHOTO('user-1/e1-2.jpg')] }],
  });
  const steps = (r) => [r.status, r.answer, r.calls.map((c) => c.rpc ?? c.read ?? c.write ?? c.remove)];
  const read = ['claim_edit', 'club_events'];
  const turnedDown = await postEdit({}, [no('Please leave out the phone number.')]);
  assert.deepEqual(steps(turnedDown), [200, { ok: false, reason: 'Please leave out the phone number.' }, read]);
  assert.deepEqual(turnedDown.asked[0].says[0], 'Kind: post\nWords: (none, just the photo)', 'no words, no Place');
  assert.deepEqual(turnedDown.calls[0].args, { p_event: 'e1', p_user: ME, p_words: '', p_place: '' });
  assert.deepEqual(steps(await postEdit(body, [busy()])), [502, { ok: false, reason: 'Could not auto-check.' }, read]);
  assert.deepEqual(steps(await postEdit(body, [yes], { apply_post_edit: { data: false, error: null } })),
    [410, { ok: false, reason: 'Gone.' }, [...read, 'apply_post_edit']]);
  assert.deepEqual(steps(await postEdit(body, [yes], { apply_post_edit: { data: null, error: { message: 'down' } } })),
    [502, { ok: false, reason: 'Could not auto-check.' }, [...read, 'apply_post_edit']]);
  assert.deepEqual(steps(await postEdit(body, [], {}, {})), [410, { ok: false, reason: 'Gone.' }, read]);
  assert.deepEqual(steps(await postEdit(body, [], { claim_edit: { data: 'limit', error: null } })),
    [429, { ok: false, reason: 'Not checked.' }, ['claim_edit']]);
  assert.deepEqual(steps(await postEdit(body, [], { claim_edit: { data: null, error: null } })),
    [403, { ok: false, reason: 'Not checked.' }, ['claim_edit']]);
  assert.deepEqual(steps(await postEdit(body, [], { claim_edit: { data: null, error: { message: 'down' } } })),
    [502, { ok: false, reason: 'Could not auto-check.' }, ['claim_edit']]);
});

test("a report's notes: each read once with its Event's title; a yes keeps it for the admin, a no or no answer " +
     'clears it and the report stays', async () => {
  const notes = [{ id: 'r1', note: 'It moved to 7 PM.' }, { id: 'r2', note: 'Call me at 320-555-0100.' },
                 { id: 'r3', note: 'Called off.' }];
  assert.deepEqual(await send({ note: 'e1' }, {
    rpc: { claim_notes: { data: notes, error: null } }, rows: { club_events: EVENT },
    answers: [yes, no('Please leave out the phone number.'), offline()],
  }), {
    status: 200, answer: { ok: true, reason: '' },
    calls: [
      { rpc: 'claim_notes', args: { p_event: 'e1' } },
      { read: 'club_events', where: { id: 'e1' } },
      { write: 'reports', set: { note_ok: true }, where: { id: 'r1' } },
      { write: 'reports', set: { note: null, note_ok: null }, where: { id: 'r2' } },
      { write: 'reports', set: { note: null, note_ok: null }, where: { id: 'r3' } },
    ],
    asked: notes.map((n) => ({ rule: 'note', says: [`Event: Pancake breakfast\nNote: ${n.note}`] })),
  });
  const gone = await send({ note: 'e1' }, { rpc: { claim_notes: { data: notes.slice(0, 1), error: null } } });
  assert.deepEqual([gone.status, gone.calls.at(-1)], [200, { write: 'reports', set: { note: null, note_ok: null }, where: { id: 'r1' } }],
    'its Event gone: the note is cleared unread');
  for (const data of [[], null]) {
    const none = await send({ note: 'e1' }, { rpc: { claim_notes: { data, error: null } } });
    assert.deepEqual([none.status, none.answer, none.calls.length], [200, { ok: true, reason: '' }, 1]);
  }
  const failed = await send({ note: 'e1' }, { rpc: { claim_notes: { data: null, error: { message: 'down' } } } });
  assert.deepEqual([failed.status, failed.answer], [502, { ok: false, reason: 'Could not auto-check.' }]);
});

const COMMENT = { body: 'See you there!', event_id: 'e1' };
const comment = (answers, { rpc = {}, rows = { event_comments: COMMENT, club_events: POST }, failWrite } = {}) =>
  send({ comment: 'c1' }, { rpc: { claim_comment: { data: 'claimed', error: null }, ...rpc }, rows, failWrite, answers });

test("a comment: read with its post's words; a yes shows it, a no declines it with the reason", async () => {
  assert.deepEqual(await comment([yes]), {
    status: 200, answer: { ok: true, reason: '' },
    calls: [
      { rpc: 'claim_comment', args: { p_comment: 'c1', p_user: ME } },
      { read: 'event_comments', where: { id: 'c1' } },
      { read: 'club_events', where: { id: 'e1' } },
      { write: 'event_comments', set: { status: 'shown' }, where: { id: 'c1', status: 'pending' } },
    ],
    asked: [{ rule: 'comment', says: ['Post: First sledding of the year\nComment: See you there!'] }],
  });
  const declined = await comment([no('Please keep it kind.')]);
  assert.deepEqual([declined.status, declined.answer, declined.calls.at(-1)], [200, { ok: false, reason: 'Please keep it kind.' },
    { write: 'event_comments', set: { status: 'declined' }, where: { id: 'c1', status: 'pending' } }]);
  // Odd but today's: a post gone (or one with no words) reads as a photo.
  const noPost = await comment([yes], { rows: { event_comments: COMMENT } });
  assert.deepEqual([noPost.status, noPost.asked[0].says], [200, ['Post: (just a photo)\nComment: See you there!']]);
  const steps = (r) => [r.status, r.answer, r.calls.map((c) => c.rpc ?? c.read ?? c.write)];
  const failure = { ok: false, reason: 'Could not auto-check.' };
  assert.deepEqual(steps(await comment([rambled()])), [502, failure, ['claim_comment', 'event_comments', 'club_events']],
    'no answer: left pending, which no read shows');
  assert.deepEqual(steps(await comment([], { rows: {} })), [502, failure, ['claim_comment', 'event_comments']]);
  assert.deepEqual(steps(await comment([yes], { failWrite: { event_comments: { message: 'down' } } })),
    [502, failure, ['claim_comment', 'event_comments', 'club_events', 'event_comments']]);
  assert.deepEqual(steps(await comment([], { rpc: { claim_comment: { data: 'limit', error: null } } })),
    [429, { ok: false, reason: 'Not checked.' }, ['claim_comment']]);
  assert.deepEqual(steps(await comment([], { rpc: { claim_comment: { data: null, error: null } } })),
    [409, { ok: false, reason: 'Not checked.' }, ['claim_comment']]);
  assert.deepEqual(steps(await comment([], { rpc: { claim_comment: { data: null, error: { message: 'down' } } } })),
    [502, failure, ['claim_comment']]);
});

test("a comment on a News: read with the News's headline (BP app news 03)", async () => {
  const onNews = await comment([yes], { rows: { event_comments: { body: 'Dropping off cans', news_id: 'n1' },
                                                board_items: { title: 'Annual Food Drive' } } });
  assert.deepEqual(onNews.calls.slice(1, 3), [{ read: 'event_comments', where: { id: 'c1' } },
                                              { read: 'board_items', where: { id: 'n1' } }]);
  assert.deepEqual(onNews.asked[0].says, ['News: Annual Food Drive\nComment: Dropping off cans']);
});

test('a recheck: a reported posting read again once; no takes it out as reported, no answer hands the claim back', async () => {
  const recheck = (answers, rpc = { claim_recheck: { data: true, error: null } }, rows = { club_events: EVENT }) =>
    send({ recheck: 'e1' }, { rpc, rows, answers });
  assert.deepEqual(await recheck([yes]), {
    status: 200, answer: { ok: true, reason: '' },
    calls: [{ rpc: 'claim_recheck', args: { p_event: 'e1' } }, { read: 'club_events', where: { id: 'e1' } }],
    // Its read leaves out the day and time: a recheck shows the model no When line.
    asked: [{ rule: 'post', says: [
      'Kind: event\nTitle: Pancake breakfast\nLocation: Church of St. Joseph; Parish Center\nDescription: All you can eat.',
      PHOTO('user-1/e1.jpg'),
    ] }],
  });
  const out = await recheck([no('This reads as an ad.')]);
  assert.deepEqual([out.status, out.answer, out.calls.at(-1)], [200, { ok: false, reason: 'This reads as an ad.' },
    { write: 'club_events', set: { status: 'rejected', review_reason: 'reported' }, where: { id: 'e1' } }]);
  const none = await recheck([busy()]);
  assert.deepEqual([none.status, none.answer, none.calls.at(-1)], [502, { ok: false, reason: 'Could not auto-check.' },
    { write: 'club_events', set: { rechecked_at: null }, where: { id: 'e1' } }]);
  for (const r of [await recheck([], { claim_recheck: { data: false, error: null } }), await recheck([], undefined, {})]) {
    assert.deepEqual([r.status, r.answer], [200, { ok: true, reason: '' }]);
  }
  const failed = await recheck([], { claim_recheck: { data: null, error: { message: 'down' } } });
  assert.deepEqual([failed.status, failed.answer], [502, { ok: false, reason: 'Could not auto-check.' }]);
});

test('a body with no kind it knows is a 400 and reaches neither the database nor the model', async () => {
  for (const body of [{}, null, { words: 'hello' }, { recheck: '' }]) {
    assert.deepEqual(await send(body), { status: 400, answer: { ok: false, reason: 'Bad request.' }, calls: [], asked: [] });
  }
});

test('submit as a Place (business-accounts 09): the model is told who it speaks for, so its own news is not an ad', async () => {
  const r = await send({ submit: 'e1' }, {
    rpc: { claim_submit: { data: true, error: null } },
    rows: { club_events: { ...POST, title: 'Winter bouquets are in!', more_photos: null, as_place: 'own-cafe' },
            places: { name: 'Own Cafe' } },
    answers: [yes],
  });
  assert.equal(r.status, 200);
  assert.deepEqual(r.calls[2], { read: 'places', where: { entry_id: 'own-cafe' } });
  assert.match(r.asked[0].says[0], /^Posted by: Own Cafe, a local business or organizer, as itself\nKind: post\n/);
  // A neighbour's own post says nothing of the kind.
  const mine = await send({ submit: 'e1' }, { rpc: { claim_submit: { data: true, error: null } }, rows: { club_events: POST },
                                             answers: [yes] });
  assert.doesNotMatch(mine.asked[0].says[0], /Posted by/);
});

// An owner's page (BP app business-accounts 05): two yeses publish it; two noes decline it with the reason; anything
// less, or a street with no pin, leaves it open for an agent.
const ASK = { id: 'a1', kind: 'place', name: 'Brand New Bakery', address: '12 Minnesota St E', town: 'st-joseph-mn',
              website: 'brandnewbakery.com', instagram: null, facebook: null };
const ASK_SAYS = ['Kind: a local business\nName: Brand New Bakery\nStreet address: 12 Minnesota St E\nWebsite: brandnewbakery.com'];

test('an owner\'s page, two yeses: its pin from its street, then it goes live and they run it', async () => {
  const pinned = [];
  const r = await send({ ask: 'a1' }, {
    rpc: { claim_ask: { data: [ASK], error: null }, publish_ask: { data: 'brand-new-bakery-a1b2', error: null } },
    answers: [yes, yes], pin: async (street, town) => (pinned.push([street, town]), [45.565, -94.318]),
  });
  assert.deepEqual([r.status, r.answer], [200, { ok: true, reason: '', target: 'brand-new-bakery-a1b2' }]);
  assert.deepEqual(r.calls, [{ rpc: 'claim_ask', args: { p_id: 'a1', p_user: ME } },
                             { rpc: 'publish_ask', args: { p_id: 'a1', p_lat: 45.565, p_lon: -94.318 } }]);
  assert.deepEqual(pinned, [['12 Minnesota St E', 'st-joseph-mn']]);
  assert.deepEqual(r.asked, [{ rule: 'ask', says: ASK_SAYS }, { rule: 'ask second', says: ASK_SAYS }]);
});

test('an owner\'s page, two noes: declined with the first reason; a split or no pin waits for an agent', async () => {
  const no2 = await send({ ask: 'a1' }, { rpc: { claim_ask: { data: [ASK], error: null } },
                                          answers: [no('Please use the business name.'), no('Not a business.')] });
  assert.deepEqual([no2.status, no2.answer], [200, { ok: false, reason: 'Please use the business name.' }]);
  assert.deepEqual(no2.calls.at(-1), { rpc: 'decide_proposal', args: { p_id: 'a1', p_state: 'declined', p_note: 'Please use the business name.' } });
  const split = await send({ ask: 'a1' }, { rpc: { claim_ask: { data: [ASK], error: null } }, answers: [yes, no('Hmm.')] });
  assert.deepEqual([split.status, split.calls.length], [202, 1]);
  const nopin = await send({ ask: 'a1' }, { rpc: { claim_ask: { data: [ASK], error: null } }, answers: [yes, yes] });
  assert.deepEqual([nopin.status, nopin.calls.length], [202, 1], 'no pin, nothing published');
  const page = await send({ ask: 'a1' }, { rpc: { claim_ask: { data: [{ ...ASK, kind: 'page', address: null }], error: null },
                                                   publish_ask: { data: 'p1', error: null } }, answers: [yes, yes] });
  assert.deepEqual(page.calls.at(-1), { rpc: 'publish_ask', args: { p_id: 'a1', p_lat: null, p_lon: null } }, 'a page needs no pin');
  const again = await send({ ask: 'a1' }, { rpc: { claim_ask: { data: [], error: null } } });
  assert.equal(again.status, 429, 'one pass only');
});

test('a pin in another town is no pin: the ask waits', () => {
  assert.equal(inTown([45.565164, -94.318208], 'st-joseph-mn'), true, '25 College Ave N');
  assert.equal(inTown([45.5579, -94.1632], 'st-joseph-mn'), false, 'St. Cloud, 12 km east');
  assert.equal(inTown([45.5647, -94.3183], 'elsewhere-mn'), false, 'a town with no middle known');
});

// A person's own name, bio and photo (BP app break-it 33): the edit the database holds back, read by two readings.
const AVATAR = (file) => `https://db.example/storage/v1/object/public/avatars/${file}`;
const PROFILE = { display_name: 'Nell Park', bio: 'Fiddle player.', avatar_url: AVATAR('user-1/avatar-9.jpg'), check: 7 };
const profile = (edit, answers, rpc = {}) => send({ profile: true }, {
  rpc: { claim_profile_edit: { data: edit, error: null }, ...rpc }, answers,
});
const profileRead = { says: ['Name they go by: Nell Park\nBio: Fiddle player.', AVATAR('user-1/avatar-9.jpg')] };

test('a profile edit, both yes: it is written; both readings saw the name, the bio and the photo', async () => {
  const r = await profile(PROFILE, [yes, yes], { apply_profile_edit: { data: true, error: null } });
  assert.deepEqual(r, {
    status: 200, answer: { ok: true, reason: '' },
    calls: [{ rpc: 'claim_profile_edit', args: { p_user: ME } },
            { rpc: 'apply_profile_edit', args: { p_user: ME, p_edit: PROFILE } }],
    asked: [{ rule: 'profile', ...profileRead }, { rule: 'profile second', ...profileRead }],
  });
});

test('a profile edit, a no from either reading: it is forgotten, its new photo comes down, the reason goes back', async () => {
  for (const answers of [[no('That name has a word we do not allow.'), yes], [yes, no('That name has a word we do not allow.')]]) {
    const r = await profile(PROFILE, answers, { drop_profile_edit: { data: true, error: null } });
    assert.deepEqual(shape(r), [200, { ok: false, reason: 'That name has a word we do not allow.' },
                                ['claim_profile_edit', 'drop_profile_edit', ['user-1/avatar-9.jpg']]]);
    assert.equal(r.calls[2].bucket, 'avatars');
  }
  // A newer save came while it was read: the photo may be the newer edit's too, so it stays.
  const late = await profile(PROFILE, [no('No.'), no('No.')], { drop_profile_edit: { data: false, error: null } });
  assert.deepEqual(shape(late), [200, { ok: false, reason: 'No.' }, ['claim_profile_edit', 'drop_profile_edit']]);
});

test('a profile edit: no answer leaves it waiting; nothing waiting and the limit ask no model', async () => {
  for (const answers of [[busy(), yes], [yes, refused()], [offline(), rambled()]]) {
    assert.deepEqual(shape(await profile(PROFILE, answers)),
                     [502, { ok: false, reason: 'Could not auto-check.' }, ['claim_profile_edit']]);
  }
  assert.deepEqual(shape(await profile(null, [])), [200, { ok: true, reason: '' }, ['claim_profile_edit']]);
  assert.deepEqual(shape(await profile({ limit: true }, [])), [429, { ok: false, reason: 'Not checked.' }, ['claim_profile_edit']]);
  const down = await send({ profile: true }, { rpc: { claim_profile_edit: { data: null, error: { message: 'down' } } } });
  assert.deepEqual(shape(down), [502, { ok: false, reason: 'Could not auto-check.' }, ['claim_profile_edit']]);
  // Both yes, but a newer save came: nothing was written, so the app is told to ask again.
  const late = await profile(PROFILE, [yes, yes], { apply_profile_edit: { data: false, error: null } });
  assert.deepEqual(shape(late), [409, { ok: false, reason: '' }, ['claim_profile_edit', 'apply_profile_edit']]);
});

test("a profile edit: a name alone is read with no photo; a photo outside the caller's own folder is never read or taken down", async () => {
  const name = await profile({ display_name: 'Nell', check: 8 }, [yes, yes], { apply_profile_edit: { data: true, error: null } });
  assert.deepEqual(name.asked.map((a) => a.says), [['Name they go by: Nell'], ['Name they go by: Nell']]);
  const photo = await profile({ avatar_url: AVATAR('user-1/avatar-2.jpg'), check: 9 }, [no('That photo is not okay here.'), yes],
                              { drop_profile_edit: { data: true, error: null } });
  assert.deepEqual(photo.asked[0].says, ['Their profile photo alone.', AVATAR('user-1/avatar-2.jpg')]);
  const other = await profile({ display_name: 'Nell', avatar_url: AVATAR('user-2/avatar-1.jpg'), check: 10 }, [no('No.'), no('No.')],
                              { drop_profile_edit: { data: true, error: null } });
  assert.deepEqual(other.asked.map((a) => a.says), [['Name they go by: Nell'], ['Name they go by: Nell']]);
  assert.deepEqual(shape(other), [200, { ok: false, reason: 'No.' }, ['claim_profile_edit', 'drop_profile_edit']]);
});

