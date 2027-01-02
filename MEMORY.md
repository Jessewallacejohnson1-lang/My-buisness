# MEMORY.md

Standing corrections from Jesse. Read before every task. They outrank `AGENTS.md` where they
overlap.

**One dated line per topic, saying what is true today**: a rule, not a story. When Jesse
changes a rule, rewrite its line; never stack a new one under it. **Supersedes** marks only an
old version still written in another file. A rule that has hardened moves into `AGENTS.md`
or its `docs/rules/` file and leaves here.

---

## How to work with Jesse

- 2026-09-24 — Text-size (Dynamic Type) checks wait until Jesse picks them back up: verify at the
  default text size. Keep `TypographyScalingGuardTests` so it comes back cleanly; its pass waits in
  `docs/SHIP-CHECKLIST.md`. Dark mode came back 2026-12-29 (Settings' Appearance page): check a
  screen you change in light and in dark.
- UI specs and prompts give numbers: spring response and damping, ms, scale, hex, pt. Never
  adjectives like "premium feel".
- 2026-11-03 — **A wrong Event or News comes out without asking** (Jesse, 2026-10-29; its push too,
  2026-11-03): junk, a double or a misleading one is hidden by a migration that is applied and
  pushed to `main` with no yes, an exception to `AGENTS.md` rule 7; tell Jesse after. How: the BP
  app `morning-report` skill.
- 2026-11-15 — **A bp-build run ships on Check-in 1's yes when its proof matches** (Jesse,
  2026-11-15): his yes to the mock or the plan covers the merge and the push to `main` with no
  "Merge?", an exception to `AGENTS.md` rule 7, while every line of the test holds. A glass or
  chrome change, a live database change that was not on Check-in 1's list, a value picked after
  his yes or any guessed value, and a `/implement-spec` run still ask. Tell Jesse after, with the
  proof page. The test: the BP app `bp-build` skill, step 6.
- 2026-12-11 — **A Learning loop lands its own fix without asking** (Jesse, 2026-12-11; BP app
  learning-loops map): a data fix, reader, writer or judge code, brief or registry text, a database
  function, or a live database change that only adds, once its check is green and a second agent
  agrees, is applied and pushed to `main` with no yes, an exception to `AGENTS.md` rule 7; Jesse reads
  it in the morning report's Learned block. Waits for his yes: a change that removes a column or
  deletes neighbours' rows. App code waits for the first update after Launch: the loop writes a
  ticket. Never by a loop: a message to a person, an App Store release, a glass, chrome or design
  change, deleting a neighbour's post, comment or account, spending past the caps (no paid Apify
  run). How: the BP app `town-data-loop` skill.

## What this product is

- 2026-11-06 — **Back within 10 minutes of iOS shutting the app down, it opens as you left it** (Jesse: "the app constantly refeshes
  when you leave it and replays splash screen"; yes to all at Check-in 1): no launch, the same tab, the same Event page at its spot,
  the same feed in its order (`LeftOff`). Swiped away or longer away: launch, Town, a new order under the Splash screen, which holds until Town is all in, 2 s at most; an hour or more away without a restart plays it again (Jesse, 2026-12-26, BP app backlog 138). Other pages land on their tab. A
  website opens in the in-app browser (`InAppBrowser`), and Facebook and Instagram in their own apps.

- Block Party is a hyperlocal community app: local Events, clubs, neighbours, around-town and
  civic news. St. Joseph, MN ("St. Joe", "JoeTown") first, then town by town: St. Cloud, Sauk
  Rapids, Cold Spring, Waite Park. Nothing in the shared UI, copy or icon may be St. Joe–specific.
- It is NOT a wellness or health app. Diet scores, fitness metrics, health content and progress
  rings are dead code from the Hygge/Korina era: delete them, never extend them, flag them.
  Hygge, Hygge Health, Korina and Grove are retired names.
- 2026-12-30 — **Tabs: Town, Friends, Search** (Jesse: "flip flop seach and people tab", BP app backlog 165; BP app
  `docs/plans/five-tabs/SPEC.md`; the Block Party tab left 2026-12-10, five-tabs 17, You left 2026-12-17
  for a round button at the top right, you-tab 17, and an Owner's bar puts **Insights** in the middle, in Friends' place). **Town**: everything coming up in the Town, today included, the
  Event of the day on top. **Friends** (the leftover `Daily` code names stay): neighbours, Groups and People you may know, whose only
  other home is a Profile. **Search**: places, businesses and the Town feed's Events; typing still
  finds Groups and neighbours. **Your Profile**, with your full Calendar and Agenda seen only by you
  (five-tabs 03), opens from the round button at the top right of all three: your photo,
  else your initials, else the blank person. All three share one top (2027-01-01, you-tab 20, `TopRow`): the house and
  BlockParty. at Pinterest's logo size, then your picture, on Town with the bell at its left. Ordered per person: the Town feed, friend suggestions, the Event of the day
  and the Event calendar's day card (BP app feed-learns 24);
  every other list keeps a fixed order (BP app town-feed 14). The map is not a tab: it opens
  full-screen from Search's map and an Event page's (the Town bar's yellow disc left with you-tab 17).
  Business has no tab.
- 2026-11-06 — **A neighbour's code opened with no account sends the friend request by itself** (Jesse:
  "just goes to opening with onboarding then that person is automatically added as friend", BP app
  codebase-health-2 15). The Welcome and onboarding come first, then their page opens on Cancel request, and
  the neighbour still taps Confirm. Never friends at once: Share sends a picture of a code that never
  changes. Someone who already has an account lands on the page and taps Add friend.
- 2027-01-01 — **A game's page and its cards never show a photo**, only its teams' logos and colors, so its score, logos
  and words read at once (Jesse: "we never show a photo of the game. We just show like the logos in the background";
  BP app game-card 53; replaces 2026-11-30 and 2026-12-17). A Big game's name still leads. The Team page keeps its
  Action photo: no score is on it.
- App Store target is spring 2027. The months before that are networking and local
  partnerships, not features.
- 2026-11-01 — **Users never pay** (Jesse). Block Party is a passion project, not a
  money-maker: every feature is free for everyone, with no paid tier. Revenue ideas are
  welcome as long as users never pay.

## Numbers and copy that keep going stale

- 2026-09-11 — Current public estimate: **200+ events a month across 150+ places** in
  JoeTown. Pitch line: Block Party combines all of it into one community app.

## Brand

- 2026-10-22 — Block Party is neutral like Instagram (paper, white, greys), black/ink, Liquid
  Glass and touches of exact BP yellow `#FCE804`. Coral, plum, orange and peach were the old
  Hygge brand: never use or mention them (Jesse).
- 2026-09-27 — The tab bar copies Instagram's: icons only, all ink, the selected one filled;
  the You tab shows the neighbour's photo (Jesse).
- 2026-12-26 — Words a person reads spell the app BlockParty, one word, an AI check's reason included (its rule
  names the app, and the reason repeats it); a test in `moderate_post_function.test.mjs` fails on the two-word
  spelling there. VoiceOver labels keep "Block Party" (Jesse, break-it 33's Check-in 2: "make sure it says BlockParty").
- 2026-09-10 — The logo is the plain name: "BlockParty." (no space, trailing period), heavy
  rounded retro serif, black on bright yellow, no other mark. The app icon is a Robinhood-black (`#1B190C`, Jesse 2026-12-20) house with a
  chimney on the same yellow (2026-12-18, Jesse's Icon Composer file `BlockParty/AppIcon.icon`;
  details in `DESIGN.md`), also the sample alert's icon on the notifications ask (Jesse, 2026-12-20). The
  wordmark is the joined mark of 2026-12-19 (`docs/brand/wordmark-joined.svg`).

## Data and backend

- 2026-12-03 — **Data rules live with their code** (BP app faster-ships 07): what the Town feed
  shows, to whom and in what order is `supabase/README.md`, Town feed rules; the morning job's,
  places' and photos' rules are `sources/README.md`, Jesse's standing rules. Read the one your
  change touches.
- 2026-10-27 — The hello pill is the notification, and the bell keeps it (BP app hello-drop
  05): each kind is a `HelloItem` (`HelloInbox.swift`) whose pill `message` and bell `row` are
  exhaustive switches. At most 3 pills a day, an hour apart (`HelloInbox.mayDrop`), kept 7
  days. The day's lines (`HelloDrop.message`) never reach the bell.
- 2026-10-17 — Before a migration that drops and remakes a database function, copy that
  function from the newest migration on `origin/main` that makes it (Town feed, `apply_judged`,
  `event_cards`, `event_picture`: their source file in `supabase/`), then apply. A copy of an older version once took the friends lift
  out of the live Town feed.
- 2026-10-16 — Check the live Town feed the way the app reads it: POST
  `/rest/v1/rpc/get_town_feed` with the app's public key from `SupabaseConfig.swift`. A
  read-only SQL `select ... from get_town_feed()` fails "permission denied" on
  `private.heart_count`.
- 2026-10-13 — Anonymous sign-in is on in the live project, so a POST to `/auth/v1/signup`
  without an email quietly makes an anonymous account. Proof accounts are made through the admin
  API already proved (a sign-up waits for its emailed code since BP app onboarding 60), then log in with
  email and password; delete their avatar files through the Storage API (SQL
  deletes on `storage.objects` are refused) before deleting the users.
- 2026-11-05 — Supabase's publishable key ships in the app, on `apikey` only (BP app backlog 11). The
  master key is server-side only and never enters the client, a screenshot, or a commit.
- Both apps share one Supabase project. Logic belongs in Supabase and edge functions; do not
  re-implement server behaviour in the client.

## References and tooling

- Mobbin is the main UI Reference. Motion References come as screen recordings, frames pulled
  with ffmpeg. Match UI to a screenshot with the `design-match-loop` skill.
