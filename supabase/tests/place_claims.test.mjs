// Fixed stories for the match and the link (supabase/migrations/*_place_claims.sql; BP app docs/plans/business-accounts,
// ticket 02, SPEC's Testing Decisions, "Stories owed"; postcards skipped for Launch). Every open St. Joseph Place is
// loaded from st_joseph_places.json (names and other names as live on 2026-12-06), beside a few made-up Places the
// stories claim. Run in PGlite like the others: `npm install && npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { realDatabase } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const as = signedIn(db);
const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const [OWNER, RIVAL, KID, ADMIN, ANON] = [1, 2, 3, 4, 5].map(id);
const TOWN = 'st-joseph-mn';
const PHONE = '+1 (320) 555-0101';   // Own Cafe's listed number, and the owner's own checked one
const real = JSON.parse(readFileSync(new URL('./st_joseph_places.json', import.meta.url), 'utf8'));

// [entry, name, website, phone, town, closed]
const MADE_UP = [
  ['own-cafe', 'Own Cafe', 'https://www.owncafe.com/', PHONE, TOWN, false],
  ['hosted-salon', 'Hosted Salon', 'https://hostedsalon.squarespace.com/', null, TOWN, false],
  ['chain-north', 'Chain Store North', 'https://chainstore.com/', null, TOWN, false],
  ['chain-south', 'Chain Store South', 'https://chainstore.com/', null, TOWN, false],
  ['gone-diner', 'Gone Diner', 'https://gonediner.com/', null, TOWN, true],
  ['far-cafe', 'Own Cafe Cold Spring', 'https://farcafe.com/', null, 'cold-spring-mn', false],
];

async function reset() {
  await db.exec(`reset role; reset request.jwt.claims;
    delete from public.place_claims; delete from public.place_facts; delete from public.places;
    delete from public.town_profiles; delete from auth.users; delete from fake.calls; delete from fake.answer;
    delete from vault.decrypted_secrets;
    insert into fake.answer values (200, '{"id": "sent"}');
    insert into vault.decrypted_secrets values ('resend', 're_test');`);
  for (const [who, birthday, phone] of [[OWNER, '1980-04-02', '13205550101'], [RIVAL, '1985-06-01', null],
                                        [KID, `${new Date().getFullYear() - 12}-12-31`, null], [ADMIN, '1990-01-01', null]]) {
    await db.query(`insert into auth.users (id, email, phone, phone_confirmed_at)
                    values ($1::uuid, $1 || '@example.com', $2::text, case when $2::text is not null then now() end)`, [who, phone]);
    await db.query('insert into public.town_profiles (user_id, display_name, birthday) values ($1, $2, $3)',
                   [who, `Person ${who.slice(-1)}`, birthday]);
  }
  await db.query('insert into auth.users (id, is_anonymous) values ($1, true)', [ANON]);
  await db.query(`insert into public.places (entry_id, name, lat, lon, family)
                  select e ->> 'entry_id', e ->> 'name', 45.56, -94.32, 'business' from jsonb_array_elements($1::jsonb) e`,
                 [JSON.stringify(real)]);
  await db.query(`insert into public.place_facts (entry_id, town, other_names)
                  select distinct on (e ->> 'entry_id') e ->> 'entry_id', $2,
                         array(select jsonb_array_elements_text(e -> 'other_names'))
                  from jsonb_array_elements($1::jsonb) e`, [JSON.stringify(real), TOWN]);  // two rows share 'coborns'
  for (const [entry, name, site, phone, town, closed] of MADE_UP) {
    await db.query(`insert into public.places (entry_id, name, lat, lon, family, links, closed_at)
                    values ($1, $2, 45.56, -94.32, 'business', $3, case when $4::boolean then now() end)`,
                   [entry, name, JSON.stringify([{ kind: 'website', url: site }]), closed]);
    await db.query('insert into public.place_facts (entry_id, town, phone) values ($1, $2, $3)', [entry, town, phone]);
  }
}

const match = (who, name, town = TOWN) => as(who, 'select * from public.match_places($1, $2)', [town, name]);
const claim = async (who, entry, typed = null) =>
  (await as(who, 'select public.claim_place($1, $2) as s', [entry, typed]))[0].s;
const runs = async (who, entry) => (await as(who, 'select public.runs_place($1) as yes', [entry]))[0].yes;
const sendCode = async (who, local) => (await as(who, 'select public.send_claim_code($1) as email', [local]))[0].email;
const checkCode = async (who, code) => (await as(who, 'select public.check_claim_code($1) as s', [code]))[0].s;
/** The code in the last email sent, read as the owner would read it. */
const lastCode = async () => {
  const { rows } = await db.query(`select content from fake.calls where uri = 'https://api.resend.com/emails'`);
  return JSON.parse(rows.at(-1).content).subject.slice(0, 6);
};
async function asAdmin(sql, params = []) {
  await db.exec(`set role authenticated; set request.jwt.claims = '${JSON.stringify({ sub: ADMIN, app_metadata: { admin: true } })}'`);
  try { return (await db.query(sql, params)).rows; } finally { await db.exec('reset role; reset request.jwt.claims'); }
}
const claimOf = async (who) => (await db.query('select * from public.place_claims where user_id = $1', [who])).rows[0];

test('the match never returns a phone number, and nobody but Jesse reads one', async () => {
  await reset();
  const rows = await match(OWNER, 'own cafe');
  assert.deepEqual(Object.keys(rows[0]).sort(), ['address', 'email_domain', 'entry_id', 'logo_url', 'name', 'phone_match', 'picture_kind']);
  assert.equal(JSON.stringify(rows).includes('555'), false);
  assert.deepEqual(await as(OWNER, 'select * from public.place_facts'), [], 'a neighbour reads no facts');
  await assert.rejects(as(null, 'select * from public.place_facts'), /permission denied/);
  await assert.rejects(as(null, 'select * from public.match_places($1, $2)', [TOWN, 'own cafe']), /permission denied/);
  assert.equal((await asAdmin(`select phone from public.place_facts where entry_id = 'own-cafe'`))[0].phone, PHONE);
});

test('a phone match comes first and marked, and alone it waits', async () => {
  await reset();
  assert.deepEqual((await match(OWNER, '')).map((r) => [r.entry_id, r.phone_match]), [['own-cafe', true]]);
  const typed = await match(OWNER, 'chain store');
  assert.equal(typed[0].entry_id, 'own-cafe', 'the phone match leads whatever name is typed');
  assert.equal(typed.slice(1).every((r) => !r.phone_match), true);
  assert.equal(await claim(OWNER, 'own-cafe'), 'waiting');
  assert.equal(await runs(OWNER, 'own-cafe'), false);
  const row = await claimOf(OWNER);
  assert.equal(row.phone_match, true);
  assert.equal(row.proof, null);
});

test('a name pick waits, and keeps what was typed for Review', async () => {
  await reset();
  const rows = await match(RIVAL, 'Own Cafe');
  assert.equal(rows[0].entry_id, 'own-cafe');
  assert.equal(rows[0].phone_match, false);
  assert.equal(await claim(RIVAL, 'own-cafe', 'Own Cafe'), 'waiting');
  assert.equal(await runs(RIVAL, 'own-cafe'), false);
  assert.equal((await claimOf(RIVAL)).typed, 'Own Cafe');
});

test('an email code at the Place\'s own domain links at once, and anyone else waiting is turned down', async () => {
  await reset();
  assert.equal((await match(RIVAL, 'own cafe'))[0].email_domain, 'owncafe.com');
  await claim(RIVAL, 'own-cafe');
  await claim(OWNER, 'own-cafe');
  assert.equal(await sendCode(OWNER, 'Jo.Owner'), 'jo.owner@owncafe.com');
  const sent = (await db.query('select content from fake.calls')).rows.map((r) => JSON.parse(r.content));
  assert.deepEqual(sent.map((m) => m.to), [['jo.owner@owncafe.com']]);
  const code = await lastCode();
  assert.match(code, /^\d{6}$/);
  assert.equal(await checkCode(OWNER, code === '000000' ? '000001' : '000000'), 'wrong');
  assert.equal(await runs(OWNER, 'own-cafe'), false, 'a wrong code links nothing');
  assert.equal(await checkCode(OWNER, code), 'linked');
  assert.equal(await runs(OWNER, 'own-cafe'), true);
  const row = await claimOf(OWNER);
  assert.deepEqual([row.state, row.proof, row.proof_email], ['linked', 'email', 'jo.owner@owncafe.com']);
  assert.equal((await claimOf(RIVAL)).state, 'turned_down');
});

test('a code works five tries, and a Claim gets five codes', async () => {
  await reset();
  await claim(OWNER, 'own-cafe');
  await sendCode(OWNER, 'jo');
  const code = await lastCode();
  const wrong = code === '000000' ? '000001' : '000000';
  for (let i = 0; i < 5; i++) assert.equal(await checkCode(OWNER, wrong), 'wrong');
  await assert.rejects(checkCode(OWNER, code), /claim_code_expired/);
  for (let i = 0; i < 4; i++) await sendCode(OWNER, 'jo');
  await assert.rejects(sendCode(OWNER, 'jo'), /claim_code_limit/);
  assert.equal(await checkCode(OWNER, await lastCode()), 'linked', 'a new code starts its own five tries');
});

test('an account gets five codes a day, however often it switches Claims (onboarding-fixes 12)', async () => {
  await reset();
  const emails = async () => (await db.query(`select count(*)::int as n from fake.calls
                                              where uri = 'https://api.resend.com/emails'`)).rows[0].n;
  const tries = [];
  for (let i = 0; i < 6; i++) {
    await claim(OWNER, i % 2 ? 'far-cafe' : 'own-cafe');   // each switch deletes the old waiting Claim
    tries.push(await sendCode(OWNER, 'jo').then(() => 'sent', (e) => e.message));
  }
  console.log(tries.map((t, i) => `try ${i + 1}: ${t}`).join('\n'));
  assert.deepEqual(tries, ['sent', 'sent', 'sent', 'sent', 'sent', 'claim_code_limit']);
  assert.equal(await emails(), 5, 'the 6th try sends no email');
  await claim(RIVAL, 'own-cafe');
  assert.equal(await sendCode(RIVAL, 'sam'), 'sam@owncafe.com', 'another account still gets its own');
  await db.query(`update private.claim_code_sends set sent_at = now() - interval '25 hours' where user_id = $1`, [OWNER]);
  assert.equal(await sendCode(OWNER, 'jo'), 'jo@farcafe.com', 'a day later the account may send again');
});

test('a shared domain is refused: a site host\'s or a chain\'s, and only the part before the @ is typed', async () => {
  await reset();
  for (const [entry, name] of [['hosted-salon', 'hosted salon'], ['chain-north', 'chain store north']]) {
    const row = (await match(RIVAL, name)).find((r) => r.entry_id === entry);
    assert.equal(row.email_domain, null, entry);
    await claim(RIVAL, entry);
    await assert.rejects(sendCode(RIVAL, 'owner'), /claim_shared_domain/, entry);
  }
  await claim(RIVAL, 'own-cafe');
  await assert.rejects(sendCode(RIVAL, 'x@evil.com'), /claim_bad_email/, 'only the part before the @ is the owner\'s');
  assert.equal((await db.query('select count(*)::int as n from fake.calls')).rows[0].n, 0, 'no email went out');
});

test('approve links, and only Jesse\'s admin account decides', async () => {
  await reset();
  await claim(RIVAL, 'own-cafe');
  const { id: claimId } = await claimOf(RIVAL);
  await assert.rejects(as(RIVAL, 'select public.decide_claim($1, $2)', [claimId, 'linked']), /claim_admin_only/);
  assert.equal(await runs(RIVAL, 'own-cafe'), false);
  await asAdmin('select public.decide_claim($1, $2)', [claimId, 'linked']);
  assert.equal(await runs(RIVAL, 'own-cafe'), true);
  assert.equal((await claimOf(RIVAL)).proof, 'jesse');
});

test('turn down blocks a repeat; a removed link can\'t be claimed again either', async () => {
  await reset();
  await claim(RIVAL, 'own-cafe');
  await asAdmin('select public.decide_claim($1, $2)', [(await claimOf(RIVAL)).id, 'turned_down']);
  await assert.rejects(claim(RIVAL, 'own-cafe'), /claim_turned_down/);
  assert.equal(await claim(RIVAL, 'chain-north'), 'waiting', 'another Place is still open to them');
  await claim(OWNER, 'own-cafe');
  const { id: owners } = await claimOf(OWNER);
  await asAdmin('select public.decide_claim($1, $2)', [owners, 'linked']);
  await asAdmin('select public.decide_claim($1, $2)', [owners, 'removed']);
  assert.equal(await runs(OWNER, 'own-cafe'), false);
  await assert.rejects(claim(OWNER, 'own-cafe'), /claim_turned_down/);
});

test('a claimed or closed Place never comes back as a match, nor one in another Town', async () => {
  await reset();
  assert.equal((await match(RIVAL, 'gone diner')).some((r) => r.entry_id === 'gone-diner'), false);
  await assert.rejects(claim(RIVAL, 'gone-diner'), /claim_no_place/);
  assert.equal((await match(RIVAL, 'own cafe')).some((r) => r.entry_id === 'far-cafe'), false);
  assert.deepEqual((await match(RIVAL, 'own cafe', 'cold-spring-mn')).map((r) => r.entry_id), ['far-cafe']);
  await claim(OWNER, 'own-cafe');
  await asAdmin('select public.decide_claim($1, $2)', [(await claimOf(OWNER)).id, 'linked']);
  assert.equal((await match(RIVAL, 'own cafe')).some((r) => r.entry_id === 'own-cafe'), false);
  assert.deepEqual(await match(OWNER, ''), [], 'not even to its own number');
});

test('a second account can\'t claim a linked Place, and one account runs one Place', async () => {
  await reset();
  await claim(OWNER, 'own-cafe');
  await asAdmin('select public.decide_claim($1, $2)', [(await claimOf(OWNER)).id, 'linked']);
  await assert.rejects(claim(RIVAL, 'own-cafe'), /claim_taken/);
  await assert.rejects(claim(OWNER, 'chain-north'), /claim_one_place/);
});

test('an account holds one waiting Claim: a new pick replaces it', async () => {
  await reset();
  await claim(RIVAL, 'chain-north');
  await claim(RIVAL, 'own-cafe', 'own cafe');
  const { rows } = await db.query('select target, state from public.place_claims where user_id = $1', [RIVAL]);
  assert.deepEqual(rows, [{ target: 'own-cafe', state: 'waiting' }]);
});

test('delete account frees the Place; unlink frees it and keeps the account', async () => {
  await reset();
  await claim(OWNER, 'own-cafe');
  await asAdmin('select public.decide_claim($1, $2)', [(await claimOf(OWNER)).id, 'linked']);
  await db.query('delete from auth.users where id = $1', [OWNER]);   // what Delete account does last
  assert.equal((await match(RIVAL, 'own cafe'))[0].entry_id, 'own-cafe');
  await claim(RIVAL, 'own-cafe');
  await asAdmin('select public.decide_claim($1, $2)', [(await claimOf(RIVAL)).id, 'linked']);
  await as(RIVAL, 'select public.unlink_place()');
  assert.equal(await runs(RIVAL, 'own-cafe'), false);
  assert.equal((await match(KID, 'own cafe'))[0].entry_id, 'own-cafe');
  assert.equal((await db.query('select count(*)::int as n from auth.users where id = $1', [RIVAL])).rows[0].n, 1);
});

test('one account can\'t read another\'s claim, write a claim row, or read a code', async () => {
  await reset();
  await claim(OWNER, 'own-cafe');
  await claim(RIVAL, 'chain-north');
  await as(OWNER, 'select public.send_claim_code($1)', ['jo']);
  assert.deepEqual((await as(RIVAL, 'select target from public.place_claims')).map((r) => r.target), ['chain-north']);
  assert.deepEqual(await as(null, 'select * from public.match_places($1, $2)', [TOWN, '']).catch((e) => e.message),
                   'permission denied for function match_places');
  await assert.rejects(as(RIVAL, `update public.place_claims set state = 'linked', proof = 'jesse'`), /permission denied/);
  await assert.rejects(as(RIVAL, `insert into public.place_claims (user_id, target, state, proof)
                                  values ('${RIVAL}', 'own-cafe', 'linked', 'jesse')`), /permission denied/);
  await assert.rejects(as(OWNER, 'select * from private.claim_codes'), /permission denied/);
  assert.equal((await asAdmin('select count(*)::int as n from public.place_claims'))[0].n, 2, 'Jesse reads every Claim');
});

test('an Owner is 13 or older, with a real account', async () => {
  await reset();
  await assert.rejects(claim(KID, 'own-cafe'), /claim_owner_age/);
  // 14 may run a page (Jesse, 2026-12-06: "any age above 13 can run a page").
  await db.query(`update public.town_profiles set birthday = current_date - interval '14 years' where user_id = $1`, [KID]);
  await claim(KID, 'own-cafe');
  await assert.rejects(as(ANON, 'select public.claim_place($1)', ['own-cafe'], { anonymous: true }), /claim_needs_account/);
});

// The name check (SPEC, Testing Decisions): 20 real Places from the census, drawn at random (seed 12) from the open
// businesses Block Party has a page for, each typed the way an owner would. The right Place is in the five returned
// for at least 19.
const TYPED = [
  ['mainstay insurance', 'Mainstay'],
  ['Finkens', 'Finken Companies'],
  ['six twelve', 'Six · Twelve Boutique'],
  ['Nami solutions', 'NAMI Solutions, Inc.'],
  ['solar nails', 'Solar Nails of St Joseph'],
  ['Hartland Door', 'Heartland Door Sales Inc'],
  ['chemdry', 'Chem-Dry of St. Cloud'],
  ['Huls Brothers Trucking', 'Huls Bros Trucking Inc'],
  ['adam mcarthur', 'Adam McArthur Agency LLC'],
  ['Hometown Title', 'Home Town Title'],
  ['mcdonalds', "McDonald's"],
  ['Flatten Taxidermy', 'Flaten Taxidermy'],
  ['Scott Investigations', 'Scott Investigation'],
  ['Little Shop Welding and Repair', 'Little Shop Welding & Repair'],
  ['Stearns Electric', 'Stearns Electric Association'],
  ["River's Bend Cottages", 'Rivers Bend Cottage Homes'],
  ['dollar general', 'Dollar General'],
  ['Kollman Monuments', 'Paul Kollmann Monuments, LLC'],
  ['24 North Lofts', '24 North: Lofts on College Avenue'],
  ['snap fitness st joe', 'Snap Fitness'],
];

test('a Place page learns where its Claim stands, its own email domain, and never who', async () => {
  await reset();
  const state = async (who, entry) => (await as(who, 'select * from public.place_claim_state($1)', [entry]))[0];
  assert.deepEqual(await state(RIVAL, 'own-cafe'), { state: 'open', email_domain: 'owncafe.com' });
  assert.equal((await state(RIVAL, 'hosted-salon')).email_domain, null, 'a shared domain offers no code');
  await claim(OWNER, 'own-cafe');
  assert.equal((await state(OWNER, 'own-cafe')).state, 'waiting');
  assert.equal((await state(RIVAL, 'own-cafe')).state, 'open', 'a waiting Claim is nobody else\'s business');
  await sendCode(OWNER, 'jo');
  assert.equal(await checkCode(OWNER, await lastCode()), 'linked');
  assert.equal((await state(OWNER, 'own-cafe')).state, 'linked');
  assert.deepEqual(Object.keys(await state(RIVAL, 'own-cafe')).sort(), ['email_domain', 'state']);
  assert.equal((await state(RIVAL, 'own-cafe')).state, 'taken');
  await assert.rejects(as(null, 'select * from public.place_claim_state($1)', ['own-cafe']), /permission denied/);
  assert.equal((await state(KID, 'chain-north')).state, 'young', 'under 13, nothing to claim');
});

test('the name check: the right Place is in the five for at least 19 of 20', async () => {
  await reset();
  const table = [];
  for (const [typed, place] of TYPED) {
    const names = (await match(RIVAL, typed)).map((r) => r.name);
    const at = names.indexOf(place);
    table.push({ typed, place, found: at >= 0 ? `#${at + 1} of ${names.length}` : `missed: ${names.join(' | ') || 'none'}` });
  }
  console.table(table);
  const found = table.filter((r) => r.found.startsWith('#')).length;
  console.log(`name check: ${found} of ${TYPED.length}`);
  assert.ok(found >= 19, `${found} of 20`);
});

// Ticket 05: the business isn't in Block Party yet (migration *_place_proposals.sql). Jesse, 2026-12-07: an owner-made
// page needs only the AI check; a name we already have makes no page.
const propose = async (who, name, address = '1 Main St', kind = 'place', website = null) =>
  (await as(who, 'select public.propose_place($1, $2, $3, $4, $5, $6, $7) as id',
            [TOWN, kind, name, address, website, kind === 'page' ? 'instagram.com/joetownrocks' : null, null]))[0].id;
const decide = async (id, state, kind = null, target = null, note = null) =>
  (await as('service', 'select public.decide_proposal($1, $2, $3, $4, $5) as s', [id, state, kind, target, note]))[0].s;
const publish = async (id, lat = 45.56, lon = -94.32) =>
  (await as('service', 'select public.publish_ask($1, $2, $3) as t', [id, lat, lon]))[0].t;
const proposalOf = async (id) => (await db.query('select * from public.place_proposals where id = $1', [id])).rows[0];

test('an owner asks for their page, and a second ask while one is open is refused', async () => {
  await reset();
  const id = await propose(OWNER, '  Joetown Winter Rock Festival ', null, 'page', 'joetownrocks.com');
  const p = await proposalOf(id);
  assert.deepEqual([p.name, p.kind, p.town, p.state, p.website, p.instagram],
                   ['Joetown Winter Rock Festival', 'page', TOWN, 'open', 'joetownrocks.com', 'instagram.com/joetownrocks']);
  // Ticket 21: a request the AI check never read is sent again with what was typed now; once read, it's refused.
  assert.equal(await propose(OWNER, 'Another Cafe'), id, 'a never-read request is sent again, no second row');
  assert.equal((await proposalOf(id)).name, 'Another Cafe');
  await db.query('update public.place_proposals set checked_at = now() where id = $1', [id]);
  await assert.rejects(propose(OWNER, 'Third Cafe'), /proposal_open/);
  await assert.rejects(claim(OWNER, 'own-cafe'), /claim_proposal_open/, 'a Claim waits while a request is open');
  await assert.rejects(propose(RIVAL, 'No Street Cafe', ' '), /proposal_needs_address/, 'a business gives its street');
  await assert.rejects(propose(RIVAL, 'x'), /proposal_bad_name/);
  await assert.rejects(propose(KID, 'Kid Cafe'), /claim_owner_age/);
  await assert.rejects(propose(null, 'Anon Cafe'), /permission denied/);
  await assert.rejects(as(OWNER, `insert into public.place_proposals (user_id, town, kind, name) values ('${OWNER}', '${TOWN}', 'place', 'x')`),
                       /permission denied/);
  for (const call of ['select public.publish_ask($1)', 'select public.claim_ask($1, $1)']) {
    await assert.rejects(as(OWNER, call, [id]), /permission denied/, 'only the check publishes');
  }
  assert.deepEqual((await as(RIVAL, 'select id from public.place_proposals')), [], 'nobody reads another\'s ask');
  assert.equal((await asAdmin('select count(*)::int as n from public.place_proposals'))[0].n, 1, 'Jesse reads every ask');
});

test('a name we already have makes no page: the ask is refused and the owner claims it', async () => {
  await reset();
  await assert.rejects(propose(OWNER, 'own cafe'), /proposal_exists/);
  await assert.rejects(propose(OWNER, 'Own Café!'.replace('é', 'e')), /proposal_exists/);
  const before = (await db.query('select count(*)::int as n from public.places')).rows[0].n;
  const id = await propose(OWNER, 'Brand New Bakery');
  await db.query(`insert into public.places (entry_id, name, lat, lon, family) values ('bnb', 'Brand New Bakery', 1, 1, 'business')`);
  await db.query(`insert into public.place_facts (entry_id, town) values ('bnb', $1)`, [TOWN]);
  assert.equal(await publish(id), null, 'made meanwhile: no second page');
  assert.equal((await proposalOf(id)).note, 'already here');
  assert.equal((await db.query('select count(*)::int as n from public.places')).rows[0].n, before + 1);
});

test('two yeses: the Place goes live and its owner runs it at once', async () => {
  await reset();
  const id = await propose(OWNER, 'Brand New Bakery', '12 Minnesota St E', 'place', 'brandnewbakery.com');
  assert.equal((await as('service', 'select id from public.claim_ask($1, $2)', [id, OWNER])).length, 1);
  assert.equal((await as('service', 'select id from public.claim_ask($1, $2)', [id, OWNER])).length, 0, 'one pass only');
  assert.equal((await as('service', 'select id from public.claim_ask($1, $2)', [id, RIVAL])).length, 0);
  await assert.rejects(publish(id, null, null), /ask_needs_pin/);
  const entry = await publish(id);
  assert.match(entry, /^brand-new-bakery-/);
  const [place] = (await db.query('select name, address, source, links from public.places where entry_id = $1', [entry])).rows;
  assert.deepEqual(place, { name: 'Brand New Bakery', address: '12 Minnesota St E', source: 'owner',
                            links: [{ kind: 'website', url: 'https://brandnewbakery.com' }] });
  assert.equal(await runs(OWNER, entry), true);
  assert.deepEqual([(await claimOf(OWNER)).proof, (await proposalOf(id)).state], ['made', 'linked']);
  assert.equal(await publish(id), null, 'twice does nothing');
  assert.equal((await match(RIVAL, 'brand new bakery')).length, 0, 'a run Place is no match for anyone else');
});

test('an Organizer\'s page needs no street and no pin', async () => {
  await reset();
  const id = await propose(OWNER, 'Joetown Winter Rock Festival', null, 'page');
  const page = await publish(id, null, null);
  const [g] = (await db.query('select name, organizer, links, source_name from public.town_pages where id::text = $1', [page])).rows;
  assert.deepEqual(g, { name: 'Joetown Winter Rock Festival', organizer: true, source_name: `ask:${id}`,
                        links: [{ kind: 'instagram', url: 'https://instagram.com/joetownrocks' }] });
  assert.deepEqual([(await claimOf(OWNER)).kind, (await claimOf(OWNER)).state], ['page', 'linked']);
});

// break-it 01: a host whose Events we already find is proved, never typed: its page would host every one of its cards.
test('an Organizer ask under a host\'s name makes no page: it waits for an agent and Jesse, and the Town must be real', async () => {
  await reset();
  await db.exec(`delete from public.club_events;
    insert into public.club_events (title, status, source_name, event_date, start_time)
    values ('Pancake Breakfast', 'approved', 'St. Joseph Lions Club', current_date + 3, '08:00')`);
  const id = await propose(OWNER, 'St Joseph Lions Club', null, 'page');
  assert.equal(await publish(id, null, null), null, 'no page');
  const place = await propose(RIVAL, 'ST. JOSEPH LIONS CLUB');
  assert.equal(await publish(place), null, 'nor a Place posting under its name');
  // break-it 50: a shortening or a lengthening, two words or more, in any order, waits too; one word does not.
  const short = await propose(ADMIN, 'Club Lions', null, 'page');
  assert.equal(await publish(short, null, null), null, 'a shortened name waits for proof');
  await decide(short, 'declined', null, null, 'no proof');
  const longer = await propose(ADMIN, 'Lions Club of St. Joseph MN', null, 'page');
  assert.equal(await publish(longer, null, null), null, 'the name with words added waits too');
  await decide(longer, 'declined', null, null, 'no proof');
  assert.notEqual(await publish(await propose(ADMIN, 'Lions', null, 'page'), null, null), null, 'one word is no host');
  assert.deepEqual([(await proposalOf(id)).state, (await claimOf(OWNER))], ['open', undefined], 'left open, nothing linked');
  assert.equal((await db.query(`select count(*)::int as n from public.town_pages where name ilike '%lions club%'`)).rows[0].n, 0);
  const page = (await db.query(`insert into public.town_pages (town, slug, name, kind, source_name, organizer)
    values ($1, 'lions', 'St. Joseph Lions Club', 'Organizer', 'St. Joseph Lions Club', true) returning id::text`,
    [TOWN])).rows[0].id;
  assert.equal(await decide(id, 'linked', 'page', page), 'linked');
  assert.equal((await claimOf(OWNER)).state, 'waiting', 'a Claim Jesse approves');
  await assert.rejects(as(RIVAL, 'select public.propose_place($1, $2, $3) as id', ['st-joseph', 'page', 'SJU Athletics']),
                       /proposal_bad_town/, 'another Town word skipped the name check');
});

test('an ask the check left open: an agent links it to a live page as a waiting Claim, or declines it', async () => {
  await reset();
  const id = await propose(OWNER, 'Owns Coffee House');   // an agent finds it is Own Cafe
  assert.equal(await decide(id, 'linked', 'place', 'own-cafe'), 'linked');
  assert.deepEqual(await as(OWNER, 'select kind, target, state, typed from public.place_claims'),
                   [{ kind: 'place', target: 'own-cafe', state: 'waiting', typed: 'Owns Coffee House' }]);
  assert.equal(await decide(id, 'linked', 'place', 'own-cafe'), 'linked', 'twice does nothing more');
  await as(OWNER, 'select public.unlink_place()');
  const no = await propose(OWNER, 'Not Real Cafe');
  assert.equal(await decide(no, 'declined', null, null, 'no such business'), 'declined');
  assert.equal((await proposalOf(no)).note, 'no such business');
  await assert.rejects(decide(await propose(OWNER, 'Odd Ask'), 'maybe'), /proposal_bad_decision/);
});

test('an ask never takes a run Place, and none while running a page or with a Claim waiting', async () => {
  await reset();
  await claim(RIVAL, 'own-cafe');
  await asAdmin('select public.decide_claim($1, $2)', [(await claimOf(RIVAL)).id, 'linked']);
  const taken = await propose(OWNER, 'Owns Coffee House');
  assert.equal(await decide(taken, 'linked', 'place', 'own-cafe'), 'declined');
  assert.equal((await proposalOf(taken)).note, 'someone runs it');
  await assert.rejects(propose(RIVAL, 'Rival Ask'), /claim_one_place/);
  await claim(OWNER, 'chain-north');
  await assert.rejects(propose(OWNER, 'My Other Cafe'), /proposal_claim_waiting/);
});

test('the owner\'s category goes on the Place, and a street kept private goes nowhere', async () => {
  await reset();
  const ask = async (who, name, category, show) => (await as(who,
    'select public.propose_place($1, $2, $3, $4, $5, $6, $7, $8, $9) as id',
    [TOWN, 'place', name, '9 Home Ln', null, null, null, category, show]))[0].id;
  const home = await ask(OWNER, 'Anita\'s Dog Walking', 'home_business', false);
  assert.equal((await proposalOf(home)).address, '9 Home Ln', 'the check still reads the street for its pin');
  const entry = await publish(home, 45.56471, -94.31832);
  const place = (await db.query('select address, primary_type, types, lat, lon from public.places where entry_id = $1',
                                [entry])).rows[0];
  assert.deepEqual([place.address, place.primary_type, place.types], [null, 'home_business', ['home_business']]);
  assert.deepEqual([place.lat, place.lon], [45.56, -94.32], 'the neighbourhood, never the front door');
  const odd = await ask(RIVAL, 'Odd Kind Shop', 'Robert\'); drop table x;--', true);
  const shop = (await db.query('select address, primary_type, types, lat from public.places where entry_id = $1',
                               [await publish(odd, 45.56471, -94.31832)])).rows[0];
  assert.deepEqual([shop.address, shop.primary_type, shop.types], ['9 Home Ln', null, []], 'a key or nothing');
  assert.equal(shop.lat, 45.56471, 'a street on its page keeps its own spot');
});

test('a handle becomes its Instagram or Facebook page, and five asks a day is the cap', async () => {
  await reset();
  const id = (await as(OWNER, 'select public.propose_place($1, $2, $3, $4, $5, $6, $7) as id',
                       [TOWN, 'page', 'Handle Fest', null, null, '@handlefest', 'facebook.com/handlefest']))[0].id;
  const page = await publish(id, null, null);
  const links = (await db.query('select links from public.town_pages where id::text = $1', [page])).rows[0].links;
  assert.deepEqual(links.map((l) => l.url), ['https://instagram.com/handlefest', 'https://facebook.com/handlefest']);
  await as('service', 'select public.decide_proposal($1, $2)', [await propose(RIVAL, 'Try One'), 'declined']);
  for (const n of ['Two', 'Three', 'Four', 'Five']) await decide(await propose(RIVAL, `Try ${n}`), 'declined');
  await assert.rejects(propose(RIVAL, 'Try Six'), /proposal_limit/, 'each Send costs two AI readings');
});
