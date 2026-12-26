// A day's limit on new photo files, and the list of files nothing names (supabase/migrations/*_unused_photos.sql;
// BP app break-it 34): an account can't use Storage as free picture hosting, and the nightly sweep never lists a
// file the app shows or still has waiting. Run: `npm test` in this folder.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { realDatabase, people } from './fixture.mjs';
import { signedIn } from './as.mjs';

const db = await realDatabase();
const as = signedIn(db);
const id = (n) => `00000000-0000-0000-0000-0000000034${String(n).padStart(2, '0')}`;
const [ANA, BEN, OWNER, CAFE] = [id(1), id(2), id(3), id(9)];
const link = (bucket, name) => `https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/${bucket}/${name}`;
await people(db, ANA, BEN, OWNER);

// A file as Storage keeps it, `days` old.
const file = (bucket, name, days = 3) => db.query(
  `insert into storage.objects (bucket_id, name, created_at) values ($1, $2, now() - make_interval(days => $3))`,
  [bucket, name, days]);
const upload = async (who, bucket, name) => {
  try { await as(who, 'insert into storage.objects (bucket_id, name) values ($1, $2)', [bucket, name]); return 'kept'; }
  catch (e) { return e.message; }
};
const unused = async () => (await as('service', 'select bucket, name from public.unused_photos()'))
  .map((r) => `${r.bucket}/${r.name}`).sort();

test('a day takes 30 profile files, 500 post files and 300 chat files from one account, and no more', async () => {
  for (const [bucket, limit] of [['avatars', 30], ['event-images', 500], ['chat-photos', 300]]) {
    await db.query(`insert into storage.objects (bucket_id, name) select $1, $2 || '/day-' || n || '.jpg'
                    from generate_series(1, $3::int - 1) n`, [bucket, ANA, limit]);
    assert.equal(await upload(ANA, bucket, `${ANA}/last.jpg`), 'kept', `${bucket}: file ${limit}`);
    assert.match(await upload(ANA, bucket, `${ANA}/over.jpg`), /row-level security/, `${bucket}: file ${limit + 1}`);
    assert.equal(await upload(BEN, bucket, `${BEN}/first.jpg`), 'kept', `${bucket}: another account has its own day`);
  }
  // Yesterday's files leave the count.
  await db.query(`update storage.objects set created_at = now() - interval '25 hours'
                  where bucket_id = 'avatars' and name like $1 || '/day-%'`, [ANA]);
  assert.equal(await upload(ANA, 'avatars', `${ANA}/next-day.jpg`), 'kept');
  await db.query(`delete from storage.objects where name like $1 || '/%' or name like $2 || '/%'`, [ANA, BEN]);
});

test('only a file older than 48 hours that nothing names is listed', async () => {
  await file('avatars', `${ANA}/stray-old.jpg`);
  await file('avatars', `${ANA}/stray-new.jpg`, 1);
  await file('event-images', `${ANA}/stray-post.jpg`);
  await file('chat-photos', `${ANA}/stray-chat.jpg`);
  await file('places', 'st-joseph/own-cafe/logo.webp');
  assert.deepEqual(await unused(), [`avatars/${ANA}/stray-old.jpg`, `chat-photos/${ANA}/stray-chat.jpg`,
                                    `event-images/${ANA}/stray-post.jpg`]);
  assert.deepEqual((await as('service', 'select name from public.unused_photos(2)')).length, 2, 'a run takes a part');
  await assert.rejects(as(ANA, 'select * from public.unused_photos()'), /permission denied/, 'only the server reads it');
});

test('a profile keeps its photo, shown or still waiting for its check', async () => {
  await file('avatars', `${ANA}/shown.jpg`);
  await file('avatars', `${ANA}/cover.jpg`);
  await file('avatars', `${BEN}/waiting.jpg`);
  await file('avatars', `${BEN}/read-now.jpg`);
  await file('avatars', `${BEN}/read-before.jpg`);
  await db.query(`insert into public.town_profiles (user_id, display_name, avatar_url, cover_url) values ($1, 'Ana Ruiz', $2, $3)`,
    [ANA, link('avatars', `${ANA}/shown.jpg`), link('avatars', `${ANA}/cover.jpg`)]);
  // Ben's first save, the app's own write: the photo waits (break-it 33).
  await as(BEN, `insert into public.town_profiles (user_id, display_name, avatar_url) values ($1, 'Ben Okafor', $2)`,
    [BEN, link('avatars', `${BEN}/waiting.jpg`)]);
  await db.query(`insert into private.profile_checks (user_id, edit, current) values ($1, $2, true), ($1, $3, false)`,
    [BEN, { avatar_url: link('avatars', `${BEN}/read-now.jpg`) }, { avatar_url: link('avatars', `${BEN}/read-before.jpg`) }]);
  const list = await unused();
  for (const kept of [`${ANA}/shown.jpg`, `${ANA}/cover.jpg`, `${BEN}/waiting.jpg`, `${BEN}/read-now.jpg`]) {
    assert.ok(!list.includes(`avatars/${kept}`), kept);
  }
  assert.ok(list.includes(`avatars/${BEN}/read-before.jpg`), 'a reading that is over names nothing');
});

test("an Owner's logo and photo, saved through the app's own edit, stay", async () => {
  await db.query(`insert into public.places (id, name, lat, lon, family, primary_type, entry_id)
                  values ($1, 'Own Cafe', 45.56, -94.32, 'business', 'cafe', 'own-cafe-34')`, [CAFE]);
  await db.query(`insert into public.place_claims (user_id, kind, target, state, proof) values ($1, 'place', 'own-cafe-34', 'linked', 'jesse')`,
    [OWNER]);
  await file('avatars', `${OWNER}/place-own-cafe-34-logo.png`);
  await file('avatars', `${OWNER}/place-own-cafe-34-photo.jpg`);
  await file('avatars', `${OWNER}/place-own-cafe-34-never-saved.jpg`);
  await as(OWNER, 'select public.edit_place($1, $2)', ['own-cafe-34', JSON.stringify({
    logo: link('avatars', `${OWNER}/place-own-cafe-34-logo.png`), photos: [link('avatars', `${OWNER}/place-own-cafe-34-photo.jpg`)] })]);
  const list = (await unused()).filter((f) => f.includes(OWNER));
  assert.deepEqual(list, [`avatars/${OWNER}/place-own-cafe-34-never-saved.jpg`]);
});

test('a post, an Event, a Group and its waiting edit, and a chat message each keep their photos', async () => {
  const named = ['event-images/' + `${ANA}/post.jpg`, 'event-images/' + `${ANA}/post-2.jpg`, 'event-images/' + `${ANA}/group-a.jpg`,
                 'event-images/' + `${ANA}/group-a-edit.jpg`, 'event-images/' + `${ANA}/group-a-read.jpg`,
                 'chat-photos/' + `${ANA}/message.jpg`, 'chat-photos/' + `${ANA}/reported.jpg`];
  for (const f of named) await file(f.split('/')[0], f.split('/').slice(1).join('/'));
  await db.query(`insert into public.club_events (title, kind, status, submitted_by, image_url, more_photos)
                  values ('Garage sale', 'post', 'pending', $1, $2, array[$3])`,
    [ANA, link('event-images', `${ANA}/post.jpg`), link('event-images', `${ANA}/post-2.jpg`) + '?v=2']);
  const club = (await db.query(`insert into public.clubs (name, status, submitted_by, image_url) values ('Ash Street Readers', 'approved', $1, $2)
                                returning id`, [ANA, link('event-images', `${ANA}/group-a.jpg`)])).rows[0].id;
  await db.query('insert into private.group_edits (club_id, edit) values ($1, $2)',
    [club, { photo: link('event-images', `${ANA}/group-a-edit.jpg`) }]);
  await db.query('insert into private.group_edit_checks (user_id, club_id, edit) values ($1, $2, $3)',
    [ANA, club, { photo: link('event-images', `${ANA}/group-a-read.jpg`) }]);
  const chat = (await db.query(`insert into private.chats (kind, name) values ('group', 'Readers') returning id`)).rows[0].id;
  await db.query(`insert into public.chat_messages (chat_id, sender_id, client_id, kind, photo_path)
                  values ($1, $2, gen_random_uuid(), 'photo', $3)`, [chat, ANA, `${ANA}/message.jpg`]);
  await db.query(`insert into private.chat_reports (kind, photo_path, reason) values ('photo', $1, 'scam')`,
    [`${ANA}/reported.jpg`]);
  // A post taken out keeps its photo: put back, it comes back whole.
  await file('event-images', `${ANA}/taken-out.jpg`);
  named.push(`event-images/${ANA}/taken-out.jpg`);
  await db.query(`insert into public.club_events (title, kind, status, submitted_by, image_url)
                  values ('Yard games', 'post', 'rejected', $1, $2)`, [ANA, link('event-images', `${ANA}/taken-out.jpg`)]);
  const list = await unused();
  for (const f of named) assert.ok(!list.includes(f), f);
  assert.ok(list.includes(`event-images/${ANA}/stray-post.jpg`), 'the stray ones are still listed');
});

test('the sweep is asked for once a night', async () => {
  const job = (await db.query(`select sched, cmd from fake.schedules where name = 'sweep-photos'`)).rows[0];
  assert.deepEqual(job, { sched: '20 9 * * *', cmd: 'select private.wake_sweep_photos()' });
});
