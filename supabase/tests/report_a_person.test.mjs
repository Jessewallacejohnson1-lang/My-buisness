// Fixed stories for reporting a person (supabase/migrations/*_report_a_person.sql, BP app launch-ready 38), run in
// PGlite: anyone real reports anyone else with a town profile, blocked people included; the report keeps their name,
// photo and bio as they stood and never who reported; only the admin reads and settles; Remove clears the photo and
// bio and resets the name to Neighbor; the 8 AM email counts open person and comment reports.
// Run: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, adminClaims } from './fixture.mjs';

const db = await realDatabase();
const ADMIN = JSON.parse(await adminClaims(db));
const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const [ANA, BEN, DEE, ANON, NOPROFILE] = [1, 2, 4, 6, 8].map(id);

async function reset() {
  await db.exec(`reset role; reset request.jwt.claims;
    delete from private.person_reports; delete from private.blocks; delete from public.town_profiles;
    delete from auth.users;`);
  for (const [who, name, anonymous] of [[ANA, 'Ana Lee', false], [BEN, 'Ben Ortiz', false], [DEE, 'Dee Moss', false],
                                        [ANON, 'Anon Ymous', true]]) {
    await db.query('insert into auth.users (id, is_anonymous) values ($1, $2)', [who, anonymous]);
    await db.query('insert into public.town_profiles (user_id, display_name, birthday) values ($1, $2, $3)',
      [who, name, '1980-01-01']);
  }
  await db.query('insert into auth.users (id, is_anonymous) values ($1, false)', [NOPROFILE]);
  await db.query(`update public.town_profiles set avatar_url = 'https://x.test/a.jpg', bio = ' rude bio ',
    first_name = 'Ana', last_name = 'Lee' where user_id = $1`, [ANA]);
}

async function as(who, sql, params = [], { anonymous = false, admin = false } = {}) {
  await db.exec(`set role authenticated; set request.jwt.claims = '${JSON.stringify({ sub: who, is_anonymous: anonymous, ...(admin ? ADMIN : {}) })}';`);
  try {
    return (await db.query(sql, params)).rows;
  } finally {
    await db.exec('reset role; reset request.jwt.claims');
  }
}
const refuses = (promise, message) => assert.rejects(promise, new RegExp(message));
const report = (who, person, reason = 'bullying', opts) =>
  as(who, 'select public.report_person($1, $2)', [person, reason], opts);
const queue = () => as(DEE, 'select * from public.get_person_reports()', [], { admin: true });

test('a report keeps the name, photo and bio as they stood, and never who reported', async () => {
  await reset();
  await report(BEN, ANA, 'bullying');
  await db.query(`update public.town_profiles set display_name = 'Ana Clean', bio = null where user_id = $1`, [ANA]);
  const [row] = await queue();
  assert.equal(row.person_id, ANA);
  assert.equal(row.name, 'Ana Lee');
  assert.equal(row.avatar_url, 'https://x.test/a.jpg');
  assert.equal(row.bio, 'rude bio');
  assert.deepEqual(row.reasons, ['bullying']);
  assert.equal(row.reports, 1);
  assert.equal(Object.keys(row).some((k) => k.includes('reporter')), false);
});

test('two reports on one person are one row; refusals', async () => {
  await reset();
  await report(BEN, ANA, 'bullying');
  await report(DEE, ANA, 'nudity');
  const rows = await queue();
  assert.equal(rows.length, 1);
  assert.equal(rows[0].reports, 2);
  assert.deepEqual([...rows[0].reasons].sort(), ['bullying', 'nudity']);
  await refuses(report(ANA, ANA), 'person_not_found');
  await refuses(report(BEN, NOPROFILE), 'person_not_found');
  await refuses(report(BEN, ANA, 'made_up'), 'check');
  await refuses(report(ANON, ANA, 'bullying', { anonymous: true }), 'real account');
  await refuses(as(BEN, 'select * from public.get_person_reports()'), 'admins only');
  await refuses(as(BEN, 'select public.settle_person_report($1, true)', [ANA]), 'admins only');
  await refuses(as(BEN, 'select * from private.person_reports'), 'permission denied');
});

test('someone you blocked can still be reported', async () => {
  await reset();
  await db.query('insert into private.blocks (blocker_id, blocked_id) values ($1, $2) on conflict do nothing', [BEN, ANA]);
  await report(BEN, ANA);
  assert.equal((await queue()).length, 1);
});

test('Keep settles the reports; Remove clears the photo and bio and resets the name first', async () => {
  await reset();
  await report(BEN, ANA);
  await as(DEE, 'select public.settle_person_report($1, false)', [ANA], { admin: true });
  assert.deepEqual(await queue(), []);
  let [ana] = (await db.query('select avatar_url, bio from public.town_profiles where user_id = $1', [ANA])).rows;
  assert.equal(ana.avatar_url, 'https://x.test/a.jpg', 'Keep leaves the profile');
  await report(BEN, ANA);
  await as(DEE, 'select public.settle_person_report($1, true)', [ANA], { admin: true });
  assert.deepEqual(await queue(), []);
  [ana] = (await db.query('select avatar_url, bio, display_name, first_name, last_name from public.town_profiles where user_id = $1', [ANA])).rows;
  assert.equal(ana.avatar_url, null);
  assert.equal(ana.bio, null);
  assert.equal(ana.display_name, 'Neighbor');
  assert.equal(ana.first_name, null);
  assert.equal(ana.last_name, null);
});

test('a deleted account takes its reports with it', async () => {
  await reset();
  await report(BEN, ANA);
  await db.query('delete from auth.users where id = $1', [ANA]);
  assert.deepEqual(await queue(), []);
});

test('the 8 AM email counts people reported and comment reports', async () => {
  await reset();
  const lines = async () => (await db.query('select private.morning_problems() p')).rows.map((r) => r.p);
  assert.equal((await lines()).some((l) => l.includes('reported:')), false);
  await report(BEN, ANA, 'bullying');
  await report(DEE, ANA, 'scam');
  assert.ok((await lines()).includes('1 person is reported: bullying, scam. See the Review queue.'));
  await db.query(`insert into private.comment_reports (body, reason) values ('mean', 'bullying')`);
  assert.ok((await lines()).includes('1 comment report is waiting: bullying. See the Review queue.'));
  await db.exec('delete from private.comment_reports');
});

// The January audit's SEC-05 (supabase/migrations/*_post_report_group_safety.sql, BP app data-audit-2027-01).
test('20 reports a day for an account, all four kinds together; only who and the day is kept', async () => {
  await reset();
  const event = id(900);
  await db.query(`insert into public.club_events (id, title, event_date, status) values ($1, 'Porch concert', current_date, 'approved')
                  on conflict do nothing`, [event]);
  for (let i = 0; i < 19; i++) await report(BEN, ANA);
  await refuses(report(BEN, NOPROFILE), 'person_not_found');
  await as(BEN, 'select public.report_event($1, $2)', [event, 'wrong_info']);
  for (const [call, args] of [['report_person($1, $2)', [ANA, 'bullying']], ['report_event($1, $2)', [event, 'wrong_info']],
                              ['report_comment($1, $2)', [id(901), 'bullying']], ['report_chat_message($1, $2)', [id(902), 'bullying']]]) {
    await refuses(as(BEN, `select public.${call}`, args), 'report_limit');
  }
  const { rows } = await db.query('select * from private.report_counts');
  assert.deepEqual(rows.map((r) => [r.user_id, r.reports]), [[BEN, 20]], 'a refused one is not counted');
  assert.deepEqual(Object.keys(rows[0]).sort(), ['day', 'reports', 'user_id']);
  await report(DEE, ANA);
  await refuses(as(BEN, 'select * from private.report_counts'), 'permission denied');
  await db.query(`update private.report_counts set day = day - 1 where user_id = $1`, [BEN]);
  await report(BEN, ANA);
});
