# supabase/

The Block Party database: one Supabase project, `lxdgwhvqjqmqliobwjpi`, shared with the
waitlist website.

- `migrations/20260929000000_schema.sql`: the whole live schema in one file, read from
  the database on 2026-09-29. Every table, column, index, function, trigger, policy,
  grant, bucket and scheduled job. Checked by running it on an empty Postgres and
  comparing each of those against live: all match. The 41 older migrations it replaced
  are in git history.
- `functions/`: source of the live Edge Functions, among them `moderate-post` (Claude reviews a
  post), `live-scores` (a game card's live score) and `weather` (the weather tracker: school closings from WJON's
  list, read often while a winter alert is out). Deploy from here with `supabase functions deploy <name>`; never edit only in the
  dashboard.
- `config.toml`: the settings that deploy reads. `live-scores` and `weather` keep their login check off.
- `tests/`: fixed stories for the database functions, run in PGlite (Postgres compiled to
  WASM, so no Docker): `npm install && npm test` there. The Town feed's are in
  `town_feed.test.mjs`. Every story file starts from `realDatabase()` in `fixture.mjs`: every
  migration, oldest first, over stand-ins for what the platform provides. `npm test` builds that
  once (`globalSetup` in `fixture.mjs`) and each story file starts from a saved copy, with the
  session the build left; a file run on its own (`node --test <file>`) builds its own. The bar is
  1.5 s of CPU per story file's start. Measured 2026-11-29 on the M4 Air at 455 migrations: a copy
  0.18 s (0.38 s CPU), a build 1.1 to 1.4 s (2.4 to 3.2 s CPU). A
  story adds only its rows, and they meet the real required fields, foreign keys and read rules
  (`status` defaults to pending; `people()` adds whoever a row names). Don't copy a table, rule or
  function into a story: a copy keeps passing after the real one changes. Only something the
  platform provides gets a stand-in, and it goes in `fixture.mjs`. A function's story
  (`weather`, `live-scores`, `moderate-post`) fakes the database calls the function makes, inline: it
  tests the function, not the database.
  The migrations load on empty tables, so a migration's one-time change to rows already live has
  no story: read a count on the live database before and after applying it.

## Changing the schema

A schema change is a new migration file here, committed with the Swift change that needs
it (`supabase migration new <name>`), and applied after Jesse's yes with
`scripts/apply_migration.py <file> --apply`, which refuses a change that would undo another
chat's live work. Never a hand edit in the dashboard, and never the Supabase connector's own
`apply_migration` tool, which skips that check (BP app blocks it with a hook).

Four much-copied functions each have a source file here: the Town feed (`private.town_feed`,
`get_town_feed`) in `town_feed.sql`, and `apply_judged.sql`, `event_cards.sql`, `event_picture.sql`.
Change that file, make the migration with `supabase migration new <name>`, then run
`cat supabase/<file> >> <the new file>` and write what changed in comments above the copy.
`tests/migration_numbers.test.mjs` fails when the newest migration that makes the function is not a
word-for-word copy. After a merge or rebase, `git diff origin/main -- supabase/<file>` must show only
your lines: keeping one side of a conflict drops the other chat's change, and the test can't see
that. When that newest migration is your own and not applied yet, replace its copy instead of
making another: `apply_migration.py` reads the newest file as what is live.

## Known gaps

- The live migration history still lists the 34 changes this file replaced.
  `scripts/apply_migration.py` doesn't care; `supabase db push` refuses until
  `supabase migration repair` marks those 34 reverted and `20260929000000` applied.
- `is_admin()` hardcodes one email, so admin can't change without a migration.
- The `bizops_ro` password is set by hand and never committed.
