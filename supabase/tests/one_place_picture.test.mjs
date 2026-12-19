// One rule for a Place's picture (supabase/migrations/*_one_place_picture.sql; BP app codebase-health-4 01): its logo,
// else Search's logo, else its photo, else nothing (the app draws its first letter). Every read that gives the app a
// Place or a page gives the same picture and kind: the Town card's host, Following, a Place's or page's mark (Switch,
// New post, You), a post as the Place, the setup's Find, Review's Claims and a page's logo. PGlite, like the others.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase } from './fixture.mjs';
import { signedIn } from './as.mjs';
import { townDay } from './town_day.mjs';

const db = await realDatabase();
const as = signedIn(db);
const id = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, '0')}`;
const [ANA, ADMIN] = [1, 2].map(id);
const TOWN = 'st-joseph-mn';

// Four Places, one per rung, and an Organizer's page whose own registry entry has a logo only in place_photos.
const PLACES = [
  { entry: 'own-logo', name: 'Own Logo Bakery', want: { url: 'https://pic/own-logo', kind: 'logo' } },
  { entry: 'search-logo', name: 'Search Logo Bar', want: { url: 'https://pic/search-logo', kind: 'logo' } },
  { entry: 'photo-only', name: 'Photo Only Cafe', want: { url: 'https://pic/photo-only', kind: 'photo' } },
  { entry: 'no-picture', name: 'No Picture Shop', want: { url: null, kind: null } },
];
const PAGE = { entry: 'page-fair', name: 'Picture Fair', want: { url: 'https://pic/page-fair', kind: 'logo' } };
let PAGE_ID;

async function reset() {
  await db.exec(`reset role; reset request.jwt.claims;
    delete from public.place_claims; delete from public.town_follows; delete from public.club_events;
    delete from public.place_photos; delete from public.place_facts; delete from public.places;
    delete from public.town_pages where organizer; delete from public.town_profiles; delete from auth.users;`);
  for (const [who, admin] of [[ANA, false], [ADMIN, true]]) {
    await db.query(`insert into auth.users (id, email, raw_app_meta_data) values ($1::uuid, $1 || '@example.com', $2)`,
                   [who, JSON.stringify(admin ? { admin: true } : {})]);
    await db.query(`insert into public.town_profiles (user_id, display_name, birthday) values ($1, 'Ana', '1980-04-02')`, [who]);
  }
  for (const { entry, name } of PLACES) {
    await db.query(`insert into public.places (entry_id, name, lat, lon, family, primary_type, search_logo, logo_url)
                    values ($1, $2, 45.56, -94.32, 'business', 'store', $3, 'https://pic/map-pin')`,
                   [entry, name, entry === 'search-logo' ? JSON.stringify({ url: 'https://pic/search-logo', hue: 30, chroma: true }) : null]);
    await db.query('insert into public.place_facts (entry_id, town) values ($1, $2)', [entry, TOWN]);
  }
  await db.exec(`insert into public.place_photos (entry_id, url, source_url, kind, status, position) values
    ('own-logo', 'https://pic/own-logo', 'https://x/', 'logo', 'live', 0),
    ('own-logo', 'https://pic/own-logo-room', 'https://x/', 'photo', 'live', 1),
    ('search-logo', 'https://pic/search-logo-room', 'https://x/', 'photo', 'live', 1),
    ('photo-only', 'https://pic/photo-only', 'https://x/', 'photo', 'live', 1),
    ('page-fair', 'https://pic/page-fair', 'https://x/', 'logo', 'live', 0)`);
  PAGE_ID = (await db.query(`insert into public.town_pages (town, slug, name, kind, source_name, organizer, entry_id,
                                                            picture, picture_kind)
                             values ($1, 'picture-fair', $2, 'Festival', $2, true, $3, 'https://pic/page-own-photo', 'photo')
                             returning id`, [TOWN, PAGE.name, PAGE.entry])).rows[0].id;
}

const one = async (sql, params) => (await db.query(sql, params)).rows[0];
const asAdmin = async (sql) => {
  await db.exec(`set role authenticated; set request.jwt.claims = '${JSON.stringify({ sub: ADMIN, app_metadata: { admin: true } })}'`);
  try { return (await db.query(sql)).rows; } finally { await db.exec('reset role; reset request.jwt.claims'); }
};
const pick = (url, kind) => (url == null ? { url: null, kind: null } : { url, kind });

test("every read gives a Place the same picture and kind: logo, else Search's logo, else photo, else none", async () => {
  await reset();
  const ids = Object.fromEntries((await db.query('select entry_id, id from public.places')).rows.map((r) => [r.entry_id, r.id]));
  for (const { entry, name } of PLACES) {
    await db.query(`insert into public.town_follows (follower_id, target_type, target_id) values ($1, 'place', $2)`, [ANA, ids[entry]]);
    await db.query(`insert into public.club_events (status, title, source_name, place_entry_id, event_date, start_time)
                    values ('approved', $1, $2, $3, $4, '10:00')`, [`${name} night`, name, entry, townDay(2)]);
  }
  const follows = await as(ANA, 'select name, picture, picture_kind from public.my_follows()');
  const found = await as(ANA, 'select * from public.match_places($1, $2)', [TOWN, 'picture']);
  for (const { entry, name, want } of PLACES) {
    const said = (what, got) => assert.deepEqual(got, want, `${name}: ${what}`);
    said('entry_picture', pick(...Object.values(await one(`select e ->> 'url' u, e ->> 'kind' k from private.entry_picture($1) e`, [entry]))));
    const mark = (await one('select public.place_mark($1) m', [entry])).m;
    said('place_mark', pick(mark?.url, mark?.kind));
    const f = follows.find((r) => r.name === name);
    said('my_follows', pick(f.picture, f.picture_kind));
    const event = (await one('select id from public.club_events where place_entry_id = $1', [entry])).id;
    const { host } = (await one('select card from private.event_cards($1)', [[event]])).card;
    assert.equal(host.name, name);
    said("the Town card's host", pick(host.picture, host.picture_kind));
    const poster = (await one('select private.post_poster($1, $2, $3, null) p', [ANA, [], entry])).p;
    said('a post as the Place', pick(poster.host.picture, poster.host.picture_kind));
    const m = (await as(ANA, 'select * from public.match_places($1, $2)', [TOWN, name])).find((r) => r.entry_id === entry);
    said("the setup's Find", pick(m.logo_url, m.picture_kind));
    await db.query(`insert into public.place_claims (user_id, kind, target, state) values ($1, 'place', $2, 'waiting')`, [ANA, entry]);
    const [claim] = await asAdmin('select logo from public.review_claims()');
    assert.equal(claim.logo, want.url, `${name}: Review's Claims, not the map pin`);
    await db.exec('delete from public.place_claims');
  }
  assert.ok(found.length > 0);
});

test("every read gives a page the same picture and kind: its Place's, else its own", async () => {
  await reset();
  await db.query(`insert into public.town_follows (follower_id, target_type, target_id) values ($1, 'page', $2)`, [ANA, PAGE_ID]);
  const reads = async () => {
    const [f] = await as(ANA, 'select picture, picture_kind from public.my_follows()');
    const mark = (await one('select public.page_mark($1) m', [PAGE_ID])).m;
    const poster = (await one('select private.post_poster($1, $2, null, $3) p', [ANA, [], PAGE_ID])).p;
    const [m] = await as(ANA, 'select * from public.match_pages($1, $2)', [TOWN, PAGE.name]);
    const host = (await one('select private.card_host(null, $1, null, null) h', [PAGE.name])).h;
    return {
      my_follows: pick(f.picture, f.picture_kind), page_mark: pick(mark?.url, mark?.kind),
      post: pick(poster.host.picture, poster.host.picture_kind), match_pages: pick(m.logo_url, m.picture_kind),
      card_host: pick(host.picture, host.picture_kind),
    };
  };
  for (const [read, got] of Object.entries(await reads())) assert.deepEqual(got, PAGE.want, `the page's logo: ${read}`);
  const page = (await one(`select public.town_page($1, 'picture-fair') p`, [TOWN])).p;
  assert.equal(page.logo.url, PAGE.want.url, "the page's own logo");
  await db.query(`insert into public.place_claims (user_id, kind, target, state) values ($1, 'page', $2, 'waiting')`, [ANA, PAGE_ID]);
  assert.equal((await asAdmin('select logo from public.review_claims()'))[0].logo, PAGE.want.url, "Review's Claims");

  await db.exec(`delete from public.place_photos where entry_id = 'page-fair'`);
  const own = { url: 'https://pic/page-own-photo', kind: 'photo' };
  for (const [read, got] of Object.entries(await reads())) assert.deepEqual(got, own, `no logo, its own picture: ${read}`);
  assert.equal((await one(`select public.town_page($1, 'picture-fair') p`, [TOWN])).p.logo, null, 'a photo is no logo');
});

test("the Town's own page keeps the app's Town logo", async () => {
  const town = (await one(`select id from public.town_pages where town = $1 and slug = 'town'`, [TOWN])).id;
  assert.equal((await one('select public.page_mark($1) m', [town])).m.kind, 'town');
});
