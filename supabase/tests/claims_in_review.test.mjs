// Fixed stories for Claims in Jesse's Review (supabase/migrations/*_claims_in_review.sql; BP app
// docs/plans/business-accounts, ticket 04): what Review reads, the 5-minute job's alerts, and the 8 AM line.
// Run in PGlite like the others: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const as = signedIn(db);
const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const [OWNER, RIVAL, ADMIN] = [1, 2, 3].map(id);
const TOWN = 'st-joseph-mn';
const SEND = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/functions/v1/send-push';

// [entry, name, website, phone]
const PLACES = [
  ['own-cafe', 'Own Cafe', 'https://www.owncafe.com/', '+1 (320) 363-0200'],
  ['no-site-bar', 'No Site Bar', null, null],
];

async function reset() {
  await db.exec(`reset role; reset request.jwt.claims;
    delete from public.place_claims; delete from public.place_facts; delete from public.places;
    delete from public.town_profiles; delete from auth.users; delete from fake.calls; delete from fake.answer;
    delete from vault.decrypted_secrets;
    insert into fake.answer values (200, '{"id": "sent"}');
    insert into vault.decrypted_secrets values ('resend', 're_test'), ('push_send_key', 'send-only');`);
  for (const [who, first, last, admin] of [[OWNER, 'Sam', 'Rivera', false], [RIVAL, null, null, false],
                                           [ADMIN, 'Jesse', null, true]]) {
    await db.query(`insert into auth.users (id, email, raw_app_meta_data) values ($1::uuid, $1 || '@example.com', $2)`,
                   [who, JSON.stringify(admin ? { admin: true } : {})]);
    await db.query(`insert into public.town_profiles (user_id, display_name, birthday, first_name, last_name)
                    values ($1, $2, '1980-04-02', $3, $4)`, [who, `Person ${who.slice(-1)}`, first, last]);
  }
  for (const [entry, name, site, phone] of PLACES) {
    await db.query(`insert into public.places (entry_id, name, lat, lon, family, links)
                    values ($1, $2, 45.56, -94.32, 'business', $3)`,
                   [entry, name, JSON.stringify(site ? [{ kind: 'website', url: site }] : [])]);
    await db.query('insert into public.place_facts (entry_id, town, phone) values ($1, $2, $3)', [entry, TOWN, phone]);
  }
}

const claim = (who, entry, typed = null) => as(who, 'select public.claim_place($1, $2)', [entry, typed]);
async function asAdmin(sql, params = []) {
  await db.exec(`set role authenticated; set request.jwt.claims = '${JSON.stringify({ sub: ADMIN, app_metadata: { admin: true } })}'`);
  try { return (await db.query(sql, params)).rows; } finally { await db.exec('reset role; reset request.jwt.claims'); }
}
const review = () => asAdmin('select * from public.review_claims()');
const waited = (who, minutes) => db.query(`update public.place_claims set created_at = now() - make_interval(mins => $2)
                                           where user_id = $1`, [who, minutes]);
/** The pushes sent since the last look: who and what. */
async function pushes() {
  const rows = (await db.query('select uri, content from fake.calls where uri = $1', [SEND])).rows;
  await db.exec('delete from fake.calls');
  return rows.map((r) => JSON.parse(r.content)).map((b) => ({ to: b.user_ids, kind: b.kind, title: b.title, body: b.body }));
}
const tell = () => db.exec('select private.tell_claims()');

test('Review is Jesse\'s alone, and shows what he decides from', async () => {
  await reset();
  await claim(OWNER, 'own-cafe', 'own cafe');
  await claim(RIVAL, 'no-site-bar');
  await assert.rejects(as(OWNER, 'select * from public.review_claims()'), /claim_admin_only/);
  await assert.rejects(as(null, 'select * from public.review_claims()'), /permission denied/);
  const rows = await review();
  const own = rows.find((r) => r.target === 'own-cafe');
  assert.deepEqual([own.state, own.place, own.phone, own.who, own.typed, own.rung],
                   ['waiting', 'Own Cafe', '3203630200', 'Sam Rivera', 'own cafe', 'skipped']);
  const bar = rows.find((r) => r.target === 'no-site-bar');
  assert.deepEqual([bar.who, bar.phone, bar.rung], ['Person 2', null, 'no_site'], 'no full name: the name they go by');
});

test('the failed proof: a code out, run out, or tried five times', async () => {
  await reset();
  await claim(OWNER, 'own-cafe');
  await as(OWNER, 'select public.send_claim_code($1)', ['sam']);
  let row = (await review())[0];
  assert.deepEqual([row.rung, row.code_email], ['live', 'sam@owncafe.com']);
  await db.exec(`update private.claim_codes set expires_at = now() - interval '1 minute'`);
  assert.equal((await review())[0].rung, 'ran_out');
  await db.exec(`update private.claim_codes set expires_at = now() + interval '5 minutes', tries = 5`);
  assert.equal((await review())[0].rung, 'tries');
});

test('linked Claims come after the waiting ones, with how they linked and no number', async () => {
  await reset();
  await claim(RIVAL, 'no-site-bar');
  await claim(OWNER, 'own-cafe');
  const own = (await review()).find((r) => r.target === 'own-cafe');
  await asAdmin('select public.decide_claim($1, $2)', [own.id, 'linked']);
  const rows = await review();
  assert.deepEqual(rows.map((r) => [r.target, r.state]), [['no-site-bar', 'waiting'], ['own-cafe', 'linked']]);
  assert.deepEqual([rows[1].proof, rows[1].phone, rows[1].rung], ['jesse', null, null]);
});

test('Jesse\'s phone hears once, 15 minutes on, and never while a code is out', async () => {
  await reset();
  await claim(OWNER, 'own-cafe');
  await tell();
  assert.deepEqual(await pushes(), [], 'under 15 minutes: the owner may still be at the email step');
  await as(OWNER, 'select public.send_claim_code($1)', ['sam']);
  await db.exec('delete from fake.calls');
  await waited(OWNER, 20);
  await tell();
  assert.deepEqual(await pushes(), [], 'a live code: they are typing it');
  await db.exec(`update private.claim_codes set expires_at = now() - interval '1 minute'`);
  await tell();
  assert.deepEqual(await pushes(), [{ to: [ADMIN], kind: 'claim', title: 'New Claim',
                                      body: 'Sam Rivera wants to run Own Cafe.' }]);
  await tell();
  assert.deepEqual(await pushes(), [], 'once');
});

test('the owner hears once when Jesse decides, or a rival\'s link turns theirs down', async () => {
  await reset();
  await claim(OWNER, 'own-cafe');
  await claim(RIVAL, 'own-cafe');
  await waited(OWNER, 20);
  await waited(RIVAL, 20);
  await tell();
  await pushes();
  const own = (await review()).find((r) => r.who === 'Sam Rivera');
  await asAdmin('select public.decide_claim($1, $2)', [own.id, 'linked']);
  await tell();
  assert.deepEqual((await pushes()).sort((a, b) => a.body.localeCompare(b.body)), [
    { to: [OWNER], kind: 'claim', title: undefined, body: 'Own Cafe is yours. You can post as it now.' },
    { to: [RIVAL], kind: 'claim', title: undefined,
      body: 'We couldn\'t confirm you run Own Cafe. Write to blockparty.mn.app@gmail.com' },
  ]);
  await tell();
  assert.deepEqual(await pushes(), [], 'once each');
  await asAdmin('select public.decide_claim($1, $2)', [own.id, 'removed']);
  await tell();
  assert.deepEqual(await pushes(), [], 'a link removed tells nobody');
});

test('an email code\'s link tells nobody: the owner just did it', async () => {
  await reset();
  await claim(OWNER, 'own-cafe');
  await as(OWNER, 'select public.send_claim_code($1)', ['sam']);
  const code = JSON.parse((await db.query(`select content from fake.calls where uri = 'https://api.resend.com/emails'`))
    .rows.at(-1).content).subject.slice(0, 6);
  await as(OWNER, 'select public.check_claim_code($1)', [code]);
  await db.exec('delete from fake.calls');
  await tell();
  assert.deepEqual(await pushes(), []);
});

test('the 8 AM email names the Claims waiting over a day', async () => {
  await reset();
  const lines = async () => (await db.query('select private.morning_problems() p')).rows.map((r) => r.p)
    .filter((p) => p.includes('Claim'));
  await claim(OWNER, 'own-cafe');
  await claim(RIVAL, 'no-site-bar');
  await waited(OWNER, 23 * 60);
  assert.deepEqual(await lines(), []);
  await waited(OWNER, 50 * 60);
  assert.deepEqual(await lines(), ['1 Claim waiting over a day: Own Cafe (2 days).']);
  await waited(RIVAL, 25 * 60);
  assert.deepEqual(await lines(), ['2 Claims waiting over a day: Own Cafe (2 days), No Site Bar (1 day).']);
});

test('the job runs every 5 minutes', async () => {
  const { rows } = await db.query(`select sched, cmd from fake.schedules where name = 'tell-claims'`);
  assert.deepEqual(rows, [{ sched: '*/5 * * * *', cmd: 'select private.tell_claims()' }]);
});
