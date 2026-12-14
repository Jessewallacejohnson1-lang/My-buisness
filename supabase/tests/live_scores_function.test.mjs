// Failure drills for the live-scores edge function itself (supabase/functions/live-scores/index.ts, BP app
// docs/plans/game-card/issues/22-never-blind-quietly.md): one listener's minute with SIDEARM's hub, the school's site and
// sidearmstats.com faked, on a fake clock. Each failure reaches public.record_live_read with its reason, and none ends
// the run. Node 24 imports the TypeScript as it is. Run: `npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { feedOf, fileOf, listen, schoolReads, statsFile } from '../functions/live-scores/index.ts';

const SCHOOL = 'https://gobennies.com/api/livestats?game_id=10289';
const hockey = readFileSync(new URL('sidearm-live-csb-whockey.json', import.meta.url), 'utf8');

test('two games on one site take turns: each read once a minute, the site never twice within 30 s', () => {
  const feeds = new Map([['hockey', SCHOOL], ['basketball', 'https://gobennies.com/api/livestats?game_id=10367'],
                         ['football', 'https://gojohnnies.com/api/livestats?game_id=17791']]);
  // Four listeners in a row, each starting a moment after its minute.
  const start = Date.parse('2026-11-07T20:00:00.300Z');
  const reads = [0, 1, 2, 3].flatMap((m) => schoolReads(feeds, start + m * 60_000));
  for (const host of ['gobennies.com', 'gojohnnies.com']) {
    const times = reads.filter((r) => new URL(r.url).hostname === host).map((r) => r.at).sort((a, b) => a - b);
    times.slice(1).forEach((t, i) => assert.ok(t - times[i] >= 30_000, `${host} read ${t - times[i]} ms after the last`));
  }
  assert.deepEqual(['hockey', 'basketball', 'football'].map((id) => reads.filter((r) => r.id === id).length), [4, 4, 8]);
});

test("one minute: every failure reaches the database with its reason, a failed push read while a write is going ends " +
     "nothing, and the backup reads its turn", async (t) => {
  // The first minute of a 10, so the backup reads.
  const start = Date.parse('2026-11-07T20:00:00.500Z');
  t.mock.timers.enable({ apis: ['setTimeout', 'Date'], now: start });
  t.mock.method(console, 'log', () => {});
  t.mock.method(console, 'error', () => {});
  const loose = [];
  const onLoose = (e) => loose.push(e);
  process.on('unhandledRejection', onLoose);

  const fetched = [];
  const certificate = () => new TypeError('fetch failed',
    { cause: Object.assign(new Error('certificate has expired'), { code: 'CERT_HAS_EXPIRED' }) });
  const timeout = () => Object.assign(new Error('The operation was aborted due to timeout'), { name: 'TimeoutError' });
  const realFetch = globalThis.fetch;
  globalThis.fetch = async (url) => {
    url = String(url);
    fetched.push({ url, at: Date.now() - start });
    if (url.includes('/negotiate')) return Response.json({ ConnectionToken: 'token' });
    if (url.startsWith('https://sidearmstats.com/csb/whockey/game.json')) return new Response(hockey);
    if (url.startsWith('https://api-realtime-stats.prod.sidearmdev.com/')) throw certificate();
    if (url.startsWith(SCHOOL)) {
      if (fetched.filter((f) => f.url.startsWith(SCHOOL)).length === 1) return new Response('down', { status: 503 });
      throw timeout();
    }
    throw new Error(`unexpected fetch ${url}`);
  };
  // SIDEARM's hub: the join cue, then a game push whose file host's certificate expired, a push pointing somewhere new
  // (2026-10-31), and a plays push carrying its plays.
  const realSocket = globalThis.WebSocket;
  globalThis.WebSocket = class {
    constructor() {
      const say = (ms, frame) => setTimeout(() => this.onmessage({ data: JSON.stringify(frame) }), ms);
      const push = (group, data) => ({ M: [{ M: 'message', A: [{ group, data }] }] });
      say(10, { S: 1 });
      say(1000, push('livestats/csb/whockey/game', 'GET:https://api-realtime-stats.prod.sidearmdev.com/jsonp:csb_whockey_game'));
      say(1100, push('livestats/csb/whockey/game', 'GET:https://api-realtime-stats.example.com/jsonp:csb_whockey_game'));
      say(1200, push('livestats/csb/whockey/plays', [{ Id: '55', Narrative: 'Shot by LFC, save.' }]));
    }
    send() {}
    close() {}
  };

  const reads = [];
  const rpc = async (name, body) => {
    if (name === 'live_feeds') return [{ event_id: 'hockey', url: SCHOOL }];
    if (name === 'live_backup_turn') return 'hockey';
    assert.equal(name, 'record_live_read');
    reads.push(body);
    // The backup's write is slow, so the pushes fail while it is still going (2026-11-07's "event loop error").
    if (body.p_source === 'backup') await new Promise((done) => setTimeout(done, 3000));
    return 'live';
  };

  try {
    let done = false;
    const run = listen([{ id: 'hockey', grp: 'livestats/csb/whockey/game' }], rpc, start).finally(() => { done = true; });
    for (let i = 0; i < 200 && !done; i++) {
      await new Promise((go) => setImmediate(go));
      t.mock.timers.tick(500);
    }
    await run;
  } finally {
    globalThis.fetch = realFetch;
    globalThis.WebSocket = realSocket;
    process.off('unhandledRejection', onLoose);
  }

  assert.deepEqual(reads.map((r) => [r.p_source, r.p_why]), [
    ['backup', null],
    ['push', 'certificate expired'],
    ['push', 'push pointed at api-realtime-stats.example.com'],
    ['push', null],
    ['school', 'HTTP 503'],
    ['school', 'timed out']]);
  assert.equal(reads[0].p_game.Game.HomeTeam.Name, 'Saint Benedict', "the backup's whole file");
  assert.equal(reads[0].p_game.Game.LastPlays.length, 55, 'with every play so far');
  assert.deepEqual(reads[3].p_game, [{ Id: '55', Narrative: 'Shot by LFC, save.' }]);
  assert.ok(reads.every((r) => r.p_event === 'hockey'));
  assert.deepEqual(fetched.filter((f) => f.url.startsWith(SCHOOL)).map((f) => f.at), [4500, 34500],
                   "the school's site at :05 and :35 only");
  assert.deepEqual(loose, [], 'no failed read left unheard');
});

test("each game's stat-crew file from SIDEARM's list: SJU's built from the list id, an away game's on the home " +
     "school's site, CSB's blank id waited for, New York's St. John's never ours", () => {
  // SIDEARM's list, 2026-12-02 and 2026-12-04, trimmed.
  const game = (id, utc, sport, home, away, page, feed) => ({ id, date_info: { datetime_utc: utc }, sport: { shortname: sport },
    media: { livestats: page, livestats_feed: feed }, home_team: home, away_team: away });
  const sju = { name: "Saint John's University", school_global_id: 1115 };
  const csb = { name: 'College of Saint Benedict', school_global_id: 1111 };
  const list = [
    game(9434, '2026-12-03T01:00:00Z', 'mbball', sju, { name: 'Hamline', school_global_id: 1109 },
         'https://gojohnnies.com/sidearmstats/mbball/summary', null),
    game(9756, '2026-12-03T01:00:00Z', 'wbball', { name: 'Hamline University', school_global_id: 1109 },
         { name: 'Saint Benedict', school_global_id: 1111 },
         'https://hamlineathletics.com/sidearmstats/wbball/summary', 'https://hamlineathletics.com/api/livestats?game_id=9756'),
    game(21234, '2026-12-05T21:00:00Z', 'wbball', csb, { name: 'St. Olaf College', school_global_id: 1132 },
         'https://gobennies.com/sidearmstats/wbball/summary', 'https://gobennies.com/api/livestats?game_id='),
    game(15420, '2026-12-03T01:00:00Z', 'mbball', { name: "St. John's University", school_global_id: 62 },
         { name: 'Arizona', school_global_id: 5 }, 'https://redstormsports.com/sidearmstats/mbball/summary',
         'https://redstormsports.com/api/livestats?game_id=15420'),
  ];
  const at = Date.parse('2026-12-03T01:30:00Z');
  assert.equal(feedOf(list, { id: 'sju', grp: 'livestats/csbsju/mbball/game' }, at),
               'https://gojohnnies.com/api/livestats?game_id=9434');
  assert.equal(feedOf(list, { id: 'csb', grp: 'livestats/csb/wbball/game' }, at),
               'https://hamlineathletics.com/api/livestats?game_id=9756');
  // CSB's feed before its id comes: none yet, so it is looked for again (gobennies.com's list id 21234 is not its file).
  assert.equal(feedOf(list.slice(2, 3), { id: 'csb', grp: 'livestats/csb/wbball/game' }, Date.parse('2026-12-05T21:30:00Z')),
               null);
  // Only New York's game that night: SJU has none.
  assert.equal(feedOf(list.slice(3), { id: 'sju', grp: 'livestats/csbsju/mbball/game' }, at), null);
  // A live page off SIDEARM's stats, and no id: no file.
  assert.equal(fileOf(game(1, '', 'mbball', sju, {}, 'https://stats.statbroadcast.com/broadcast/?id=1', null)), null);
  assert.equal(fileOf(game(undefined, '', 'mbball', sju, {}, 'https://gojohnnies.com/sidearmstats/mbball/summary', null)), null);
});

// SJU vs St. Olaf, 2026-12-05 5:40 PM: the game push and the stats push of the same second (game-card 44).
const sju = JSON.parse(readFileSync(new URL('sidearm-push-csbsju-mbball-stats.json', import.meta.url), 'utf8'));

test("a stats push is kept only with a game whose score its teams' totals are", () => {
  assert.deepEqual([sju.game.HomeTeam.Score, sju.game.VisitingTeam.Score], [48, 36]);
  assert.deepEqual(statsFile(sju.game, sju.stats), { Game: sju.game, Stats: sju.stats }, '48-36 both ways');
  const ahead = { ...sju.game, HomeTeam: { ...sju.game.HomeTeam, Score: 50 } };
  assert.equal(statsFile(ahead, sju.stats), null, 'the score moved on before the stats: wait for the next');
  assert.equal(statsFile(undefined, sju.stats), null, 'no game the database took yet');
  assert.equal(statsFile(sju.game, { HomeTeam: {}, VisitingTeam: {} }), null, 'no totals');
});

test("one minute's stats push reaches the database with its game, never before the database takes the game", async (t) => {
  const start = Date.parse('2026-12-05T23:40:00.500Z'); // not a backup minute
  t.mock.timers.enable({ apis: ['setTimeout', 'Date'], now: start });
  t.mock.method(console, 'log', () => {});
  t.mock.method(console, 'error', () => {});
  const realFetch = globalThis.fetch;
  const file = (o) => new Response(`cb(${JSON.stringify(o)});`);
  globalThis.fetch = async (url) => {
    url = String(url);
    if (url.includes('/negotiate')) return Response.json({ ConnectionToken: 'token' });
    if (url.endsWith('jsonp:old_game')) return file({ ...sju.game, Date: '12/2/2026' });
    if (url.endsWith('jsonp:csbsju_mbball_game')) return file(sju.game);
    if (url.endsWith('jsonp:csbsju_mbball_stats')) return file(sju.stats);
    throw new Error(`unexpected fetch ${url}`);
  };
  const joined = [];
  const realSocket = globalThis.WebSocket;
  globalThis.WebSocket = class {
    constructor() {
      const say = (ms, frame) => setTimeout(() => this.onmessage({ data: JSON.stringify(frame) }), ms);
      const push = (topic, file) => ({ M: [{ M: 'message', A: [{ group: `livestats/csbsju/mbball/${topic}`,
        data: `GET:https://api-realtime-stats.prod.sidearmdev.com/jsonp:${file}` }] }] });
      say(10, { S: 1 });
      say(1000, push('stats', 'csbsju_mbball_stats')); // before any game: kept, not sent
      say(2000, push('game', 'old_game')); // Dec 2's game: the database refuses it
      say(3000, push('game', 'csbsju_mbball_game')); // today's: the waiting stats go with it
    }
    send(m) { joined.push(JSON.parse(m).A[0]); }
    close() {}
  };
  const reads = [];
  const rpc = async (name, body) => {
    if (name === 'live_feeds') return [];
    assert.equal(name, 'record_live_read');
    reads.push(body);
    return body.p_game?.Date === '12/2/2026' ? 'failed' : 'live';
  };
  try {
    let done = false;
    const run = listen([{ id: 'sju', grp: 'livestats/csbsju/mbball/game' }], rpc, start).finally(() => { done = true; });
    for (let i = 0; i < 200 && !done; i++) {
      await new Promise((go) => setImmediate(go));
      t.mock.timers.tick(500);
    }
    await run;
  } finally {
    globalThis.fetch = realFetch;
    globalThis.WebSocket = realSocket;
  }
  assert.deepEqual(joined, ['livestats/csbsju/mbball/game', 'livestats/csbsju/mbball/plays', 'livestats/csbsju/mbball/stats']);
  assert.deepEqual(reads.map((r) => [r.p_game?.Date ?? r.p_game?.Game?.Date, 'Stats' in (r.p_game ?? {})]),
                   [['12/2/2026', false], ['12/5/2026', false], ['12/5/2026', true]]);
  assert.equal(reads[2].p_game.Stats.HomeTeam.Totals.Values.Points, '48');
});

test("two schools' sites in one slot: both read, though the second's turn comes a moment after the slot " +
     "(2026-12-12: SJU at St. Olaf read 3 times in 35 minutes beside CSB's game)", async (t) => {
  const start = Date.parse('2026-12-12T22:40:00.700Z');  // ticks land 200 ms past each slot, as a real timer does
  t.mock.timers.enable({ apis: ['setTimeout', 'Date'], now: start });
  t.mock.method(console, 'log', () => {});
  t.mock.method(console, 'error', () => {});
  const CSB = 'https://gobennies.com/api/livestats?game_id=10400';
  const OLAF = 'https://athletics.stolaf.edu/api/livestats?game_id=21187';
  const fetched = [];
  const realFetch = globalThis.fetch;
  globalThis.fetch = async (url) => {
    url = String(url);
    if (url.includes('/negotiate')) return Response.json({ ConnectionToken: 'token' });
    fetched.push({ url, at: Date.now() - start });
    return new Response('down', { status: 503 });
  };
  const realSocket = globalThis.WebSocket;
  globalThis.WebSocket = class { send() {} close() {} };  // a hub that says nothing: only the school reads
  const rpc = async (name) => {
    if (name === 'live_feeds') return [{ event_id: 'csb', url: CSB }, { event_id: 'sju', url: OLAF }];
    if (name === 'live_backup_turn') return null;
    return 'live';
  };
  try {
    let done = false;
    const run = listen([{ id: 'csb', grp: 'livestats/csb/whockey/game' }, { id: 'sju', grp: 'livestats/csbsju/mhockey/game' }],
                       rpc, start).finally(() => { done = true; });
    for (let i = 0; i < 200 && !done; i++) {
      await new Promise((go) => setImmediate(go));
      t.mock.timers.tick(500);
    }
    await run;
  } finally {
    globalThis.fetch = realFetch;
    globalThis.WebSocket = realSocket;
  }
  const hosts = (h) => fetched.filter((f) => f.url.startsWith(h)).length;
  assert.equal(hosts(CSB), 2, "CSB's site at :05 and :35");
  assert.equal(hosts(OLAF), 2, "St. Olaf's site at :05 and :35 too");
});
