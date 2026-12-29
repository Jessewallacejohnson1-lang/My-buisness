// Fixed stories for Organizers (supabase/migrations/*_organizers.sql; BP app docs/plans/business-accounts, ticket 08):
// an account Claims an Organizer's page and runs it; another account can't; a page with no own website waits for
// Jesse's Approve; only an Organizer's page is claimable; following it works as a page's does; its Events name it as
// host and keep their Place; and its page sends what the app draws. PGlite, like the others: `npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';
import { signedIn } from './as.mjs';
import { townDay } from './town_day.mjs';

const db = await realDatabase();
const as = signedIn(db);
const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const [OWNER, RIVAL, KID, ADMIN, ANON] = [1, 2, 3, 4, 5].map(id);
const TOWN = 'st-joseph-mn';
const FESTIVAL = 'Millstream Arts Festival';

const page = async (slug) => (await db.query('select id from public.town_pages where town = $1 and slug = $2', [TOWN, slug]))
  .rows[0].id;
const CITY = await page('city');
let ARTS, RUNS;   // two Organizers: one with its own website, one with only a Facebook page

async function reset() {
  await db.exec(`reset role; reset request.jwt.claims;
    delete from public.place_claims; delete from public.town_follows; delete from public.club_events;
    delete from public.place_photos; delete from public.places;
    delete from public.town_pages where organizer;
    delete from public.town_profiles; delete from auth.users; delete from fake.calls; delete from fake.answer;
    delete from vault.decrypted_secrets;
    insert into fake.answer values (200, '{"id": "sent"}');
    insert into vault.decrypted_secrets values ('resend', 're_test');`);
  for (const [who, birthday] of [[OWNER, '1980-04-02'], [RIVAL, '1985-06-01'], [KID, `${new Date().getFullYear() - 12}-12-31`], [ADMIN, '1990-01-01']]) {
    await db.query(`insert into auth.users (id, email) values ($1::uuid, $1 || '@example.com')`, [who]);
    await db.query('insert into public.town_profiles (user_id, display_name, birthday) values ($1, $2, $3)',
                   [who, `Person ${who.slice(-1)}`, birthday]);
  }
  await db.query('insert into auth.users (id, is_anonymous) values ($1, true)', [ANON]);
  await db.query(`insert into public.places (entry_id, name, lat, lon, family)
                  values ('millstream-park', 'Millstream Park', 45.56, -94.32, 'business')`);
  const organizer = async (slug, name, kind, entry, links) => (await db.query(
    `insert into public.town_pages (town, slug, name, kind, source_name, organizer, entry_id, about, links)
     values ($1, $2, $3, $4, $3, true, $5, $6, $7) returning id`,
    [TOWN, slug, name, kind, entry, `${name} in St. Joseph.`, JSON.stringify(links)])).rows[0].id;
  ARTS = await organizer('millstream-arts-festival', FESTIVAL, 'Arts festival', 'millstream-arts-festival',
                         [{ kind: 'website', url: 'https://www.millstreamartsfestival.org/' },
                          { kind: 'facebook', url: 'https://www.facebook.com/millstreamartsfestival' }]);
  RUNS = await organizer('run-beer-repeat', 'Run Beer Repeat', 'Run club', null,
                         [{ kind: 'facebook', url: 'https://www.facebook.com/runbeerrepeat' }]);
}

const claim = async (who, target, typed = null) =>
  (await as(who, 'select public.claim_page($1, $2) as s', [target, typed]))[0].s;
const runs = async (who, target) => (await as(who, 'select public.runs_page($1) as yes', [target]))[0].yes;
const sendCode = async (who, local) => (await as(who, 'select public.send_claim_code($1) as email', [local]))[0].email;
const checkCode = async (who, code) => (await as(who, 'select public.check_claim_code($1) as s', [code]))[0].s;
const lastCode = async () => {
  const { rows } = await db.query(`select content from fake.calls where uri = 'https://api.resend.com/emails'`);
  return JSON.parse(rows.at(-1).content);
};
const townPage = async (who, target) => (await as(who, 'select public.town_page_by_id($1) as p', [target]))[0].p;
async function asAdmin(sql, params = []) {
  await db.exec(`set role authenticated; set request.jwt.claims = '${JSON.stringify({ sub: ADMIN, app_metadata: { admin: true } })}'`);
  try { return (await db.query(sql, params)).rows; } finally { await db.exec('reset role; reset request.jwt.claims'); }
}

test("the list's 21 Organizers are in, and each since, all named as their Events' host", async () => {
  const { rows } = await db.query(`select name, source_name from public.town_pages where town = $1 and organizer`, [TOWN]);
  assert.ok(rows.length >= 21, `${rows.length} Organizers`);   // the Town data loop adds a host's page at night
  assert.deepEqual(rows.filter((r) => !r.source_name), []);
  assert.equal(rows.find((r) => r.source_name === 'TVF MN').name, 'Traditional Values Foundation');
});

test("an account Claims an Organizer's page with a code at its own website, and runs it", async () => {
  await reset();
  assert.equal(await claim(OWNER, ARTS, 'millstream'), 'waiting');
  assert.equal(await runs(OWNER, ARTS), false, 'a waiting Claim runs nothing');
  assert.equal(await sendCode(OWNER, 'Hello'), 'hello@millstreamartsfestival.org');
  const mail = await lastCode();
  assert.match(mail.text, new RegExp(`run ${FESTIVAL} on Block Party`), "the email names the page");
  assert.equal(await checkCode(OWNER, mail.subject.slice(0, 6)), 'linked');
  assert.equal(await runs(OWNER, ARTS), true);
  assert.equal((await townPage(RIVAL, ARTS)).claimable, false, '"Is this your page?" goes once someone runs it');
});

test("another account can't: not while it's run, and a rival waiting is turned down", async () => {
  await reset();
  await claim(RIVAL, ARTS);
  await claim(OWNER, ARTS);
  await sendCode(OWNER, 'hello');
  await checkCode(OWNER, (await lastCode()).subject.slice(0, 6));
  assert.equal((await db.query('select state from public.place_claims where user_id = $1', [RIVAL])).rows[0].state,
               'turned_down');
  await assert.rejects(claim(RIVAL, ARTS), /claim_turned_down/);
  assert.equal(await runs(RIVAL, ARTS), false);
  assert.deepEqual(await as(RIVAL, 'select * from public.place_claims where user_id <> $1', [RIVAL]), [],
                   "one account can't read another's Claim");
  await assert.rejects(claim(ADMIN, ARTS), /claim_taken/, 'a third account finds it taken');
  await assert.rejects(claim(OWNER, RUNS), /claim_one_place/, 'one account runs one page or Place');
});

test("a page with no website of its own waits for Jesse's Approve", async () => {
  await reset();
  assert.equal(await claim(RIVAL, RUNS, 'run beer repeat'), 'waiting');
  await assert.rejects(sendCode(RIVAL, 'owner'), /claim_shared_domain/, 'a Facebook page is no own website');
  const [{ id: claimId }] = await db.query('select id from public.place_claims where user_id = $1', [RIVAL]).then((r) => r.rows);
  await assert.rejects(as(RIVAL, 'select public.decide_claim($1, $2)', [claimId, 'linked']), /claim_admin_only/);
  await asAdmin('select public.decide_claim($1, $2)', [claimId, 'linked']);
  assert.equal(await runs(RIVAL, RUNS), true);
  assert.equal((await db.query('select proof from public.place_claims where id = $1', [claimId])).rows[0].proof, 'jesse');
});

test("only an Organizer's page is claimable, by a real account 13 or older", async () => {
  await reset();
  await assert.rejects(claim(OWNER, CITY), /claim_no_page/, "the City's page is not an Organizer's");
  await assert.rejects(claim(OWNER, id(999)), /claim_no_page/);
  await assert.rejects(claim(KID, ARTS), /claim_owner_age/);
  await assert.rejects(as(ANON, 'select public.claim_page($1)', [ARTS], { anonymous: true }), /claim_needs_account/);
  await assert.rejects(as(null, 'select public.claim_page($1)', [ARTS]), /permission denied/);
  assert.equal((await townPage(OWNER, CITY)).claimable, false);
  assert.equal((await townPage(OWNER, ARTS)).claimable, true);
});

test("following an Organizer's page works as a page's does", async () => {
  await reset();
  const follow = async (who) => (await as(who, `select public.follow_target('page', $1) as r`, [ARTS]))[0].r;
  const card = async (who) => (await as(who, `select * from public.follow_card('page', $1)`, [ARTS]))[0];
  assert.equal(await follow(OWNER), true);
  assert.equal(await follow(RIVAL), true);
  assert.deepEqual(await card(ADMIN), { following: false, followers: 2, friends: [], friends_count: 0 });
  assert.equal((await as(OWNER, `select public.unfollow_target('page', $1) as r`, [ARTS]))[0].r, false);
  assert.equal((await card(ADMIN)).followers, 1);
  await assert.rejects(as(ANON, `select public.follow_target('page', $1)`, [ARTS], { anonymous: true }), /real account/);
});

test('its Events name it as host and keep their Place; its page lists them', async () => {
  await reset();
  const [{ id: event }] = (await db.query(
    `insert into public.club_events (title, status, source_name, place_entry_id, event_date, start_time, location)
     values ('Art in the park', 'approved', $1, 'millstream-park', $2, '10:00', 'Millstream Park') returning id`,
    [FESTIVAL, townDay(3)])).rows;
  const card = (await as(OWNER, 'select card from private.event_cards($1)', [[event]]))[0].card;
  assert.deepEqual([card.host.target_type, card.host.target_id, card.host.name], ['page', ARTS, FESTIVAL],
                   'the Host mark opens the Organizer');
  assert.equal(card.location, 'Millstream Park', 'the Event is still where it happens');
  assert.deepEqual((await townPage(OWNER, ARTS)).events.map((e) => e.title), ['Art in the park']);
});

test('its page sends what the app draws: About, links, its logo, and whether it is an Organizer', async () => {
  await reset();
  await db.query(`insert into public.place_photos (entry_id, town, url, source_url, status, kind, position, hue)
                  values ('millstream-arts-festival', $1, 'https://example.com/logo.png', 'https://millstreamartsfestival.org/',
                          'live', 'logo', 0, 210)`, [TOWN]);
  const p = await townPage(null, ARTS);
  assert.equal(p.organizer, true);
  assert.equal(p.about, `${FESTIVAL} in St. Joseph.`);
  assert.deepEqual(p.links.map((l) => l.kind), ['website', 'facebook']);
  assert.deepEqual(p.logo, { url: 'https://example.com/logo.png', hue: 210 });
  assert.equal(p.picture, null, 'no photo of its own yet, and none carried');
  await db.query(`insert into public.place_photos (entry_id, town, url, source_url, status, kind, position, credit)
                  values ('millstream-arts-festival', $1, 'https://example.com/fair.webp', 'https://millstreamartsfestival.org/',
                          'live', 'photo', 1, 'millstreamartsfestival.org')`, [TOWN]);
  const lit = await townPage(null, ARTS);
  assert.deepEqual([lit.picture, lit.picture_kind, lit.picture_credit],
                   ['https://example.com/fair.webp', 'photo', 'millstreamartsfestival.org'], 'its own photo is its cover');
  assert.equal(p.email_domain, 'millstreamartsfestival.org');
  assert.equal((await townPage(null, RUNS)).email_domain, null, 'a Facebook page is no own website');
  const city = await townPage(null, CITY);
  assert.deepEqual([city.organizer, city.about, city.links, city.claimable, city.email_domain],
                   [false, null, [], false, null]);
});

test("a website both a Place and an Organizer list proves neither", async () => {
  await reset();
  await db.query(`update public.places set links = $1 where entry_id = 'millstream-park'`,
                 [JSON.stringify([{ kind: 'website', url: 'https://millstreamartsfestival.org/' }])]);
  await claim(OWNER, ARTS);
  await assert.rejects(sendCode(OWNER, 'hello'), /claim_shared_domain/);
  assert.equal((await townPage(null, ARTS)).email_domain, null);
  const [{ d }] = await db.query(`select private.own_domain('millstream-park') as d`).then((r) => r.rows);
  assert.equal(d, null, "the Place's email code goes too");
});

test("two pages of one Town can't share a source name", async () => {
  await reset();
  await assert.rejects(db.query(`insert into public.town_pages (town, slug, name, kind, source_name, organizer)
                                 values ($1, 'arts-2', 'Arts', 'Festival', 'millstream arts festival', true)`, [TOWN]),
                       /town_pages_one_source/);
});

test("a Place's own source name names that Place as host, wherever its Event is held", async () => {
  await reset();
  await db.query(`insert into public.places (entry_id, name, lat, lon, family)
                  values ('kays-kitchen', 'Kay''s Kitchen', 45.56, -94.32, 'food')`);
  const [{ id: event }] = (await db.query(
    `insert into public.club_events (title, status, source_name, place_entry_id, event_date, start_time, location)
     values ('Treats in the park', 'approved', 'Kay''s Kitchen', 'millstream-park', $1, '10:00', 'Millstream Park')
     returning id`, [townDay(2)])).rows;
  const { host } = (await as(OWNER, 'select card from private.event_cards($1)', [[event]]))[0].card;
  assert.deepEqual([host.target_type, host.name], ['place', "Kay's Kitchen"]);
});

test("a School page whose entry is a Place shows that Place's Search logo and photo (business-accounts 12)", async () => {
  await reset();
  await db.exec(`
    insert into public.places (name, lat, lon, family, entry_id, search_logo) values
      ('Test School', 45.5, -94.3, 'business', 'test-school', '{"url": "https://x/school.webp", "hue": 200, "chroma": true}');
    insert into public.place_photos (entry_id, town, url, source_url, status, kind, position) values
      ('test-school', '${TOWN}', 'https://x/kids.webp', 'https://test-school.org/', 'live', 'photo', 1);
    insert into public.town_pages (town, slug, name, kind, source_name, entry_id)
      values ('${TOWN}', 'test-school', 'Test School', 'School', 'Test School', 'test-school');`);
  const p = await townPage(null, await page('test-school'));
  assert.deepEqual(p.logo, { url: 'https://x/school.webp', hue: 200 });
  assert.equal(p.picture, 'https://x/kids.webp');
  await db.exec(`insert into public.place_photos (entry_id, town, url, source_url, status, kind, position, hue) values
                   ('test-school', '${TOWN}', 'https://x/own.webp', 'https://test-school.org/', 'live', 'logo', 2, 10)`);
  assert.deepEqual((await townPage(null, await page('test-school'))).logo, { url: 'https://x/own.webp', hue: 10 },
                   'its own published logo first');
  await db.exec(`delete from public.town_pages where slug = 'test-school'; delete from public.places where entry_id = 'test-school';
                 delete from public.place_photos where entry_id = 'test-school'`);
});

// business-accounts 03: the setup's Find lists Organizer pages beside Places (`match_pages`, *_match_pages.sql).
test("the setup's Find lists an Organizer's page by name, with its kind and own email, till someone runs it", async () => {
  await reset();
  const find = (who, name) => as(who, 'select * from public.match_pages($1, $2)', [TOWN, name]);
  let [arts] = await find(OWNER, 'millstream arts');
  assert.equal(arts.logo_url, null, 'no logo, picture or photo yet: the app draws its letter');
  await db.query(`insert into public.place_photos (entry_id, kind, status, url, source_url, position)
                  values ('millstream-arts-festival', 'photo', 'live', 'https://x/fair.webp', 'https://x', 0)`);
  [arts] = await find(OWNER, 'millstream arts');
  assert.equal(arts.logo_url, 'https://x/fair.webp', 'its picture, Jesse\'s "pfp": a photo until a logo comes');
  arts.logo_url = null;
  assert.deepEqual({ ...arts, entry_id: arts.entry_id === ARTS },
                   { entry_id: true, name: FESTIVAL, address: 'Arts festival', logo_url: null,
                     email_domain: 'millstreamartsfestival.org', phone_match: false, page: true, picture_kind: 'photo' });
  assert.equal((await find(OWNER, 'run beer repeat'))[0].email_domain, null, 'a Facebook page is no own email');
  assert.ok((await find(OWNER, 'millstream park')).every((r) => r.page && r.name !== 'Millstream Park'),
            "a Place is match_places' to find, not this");
  assert.deepEqual(await find(OWNER, ''), []);
  await claim(OWNER, ARTS);
  await checkCode(OWNER, (await (sendCode(OWNER, 'hello').then(lastCode))).subject.slice(0, 6));
  assert.deepEqual(await find(RIVAL, 'millstream arts'), [], 'once someone runs it, nobody else finds it');
  await assert.rejects(as(null, 'select * from public.match_pages($1, $2)', [TOWN, 'millstream']), /permission denied/);
});
