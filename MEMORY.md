# MEMORY.md

Standing corrections from Jesse. Read before every task. They outrank `AGENTS.md` where they
overlap.

**One dated line per topic, saying what is true today**: a rule, not a story. When Jesse
changes a rule, rewrite its line; never stack a new one under it. **Supersedes** marks only an
old version still written in another file. A rule that has hardened moves into `AGENTS.md`
or its `docs/rules/` file and leaves here.

---

## How to work with Jesse

- 2026-09-24 — Text-size (Dynamic Type) and dark-mode checks wait until Jesse picks them back
  up: verify at the default text size, in light mode. Keep `TypographyScalingGuardTests` and
  the `Hue` tokens so both come back cleanly; their passes wait in `docs/SHIP-CHECKLIST.md`.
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

## What this product is

- 2026-11-06 — **Back within 10 minutes of iOS shutting the app down, it opens as you left it** (Jesse: "the app constantly refeshes
  when you leave it and replays splash screen"; yes to all at Check-in 1): no launch, the same tab, the same Event page at its spot,
  the same feed in its order (`LeftOff`). Swiped away or longer away: launch, Town, a fresh order. Other pages land on their tab. A
  website opens in the in-app browser (`InAppBrowser`), and Facebook and Instagram in their own apps.

- Block Party is a hyperlocal community app: local Events, clubs, neighbours, around-town and
  civic news. St. Joseph, MN ("St. Joe", "JoeTown") first, then town by town: St. Cloud, Sauk
  Rapids, Cold Spring, Waite Park. Nothing in the shared UI, copy or icon may be St. Joe–specific.
- It is NOT a wellness or health app. Diet scores, fitness metrics, health content and progress
  rings are dead code from the Hygge/Korina era: delete them, never extend them, flag them.
  Hygge, Hygge Health, Korina and Grove are retired names.
- 2026-11-03 — **Five tabs: Town, Block Party, Friends, Search, You** (Jesse, BP app
  `docs/plans/five-tabs/SPEC.md`). **Town**: everything coming up in the Town, today included.
  **Block Party** (Daily until five-tabs 04; its code keeps the `Daily` names): your today (Event
  of the day, Suggestions). **Friends**: neighbours, Groups and People you may know, whose only
  other home is a Profile. **Search**: places, businesses and the Town feed's Events; typing still
  finds Groups and neighbours. **You**: your Profile, with your full Calendar and Agenda seen only
  by you (five-tabs 03). Ordered per person: the Town feed, friend suggestions, and the Block Party
  tab's Event of the day and Suggestions; every other list keeps a fixed order (BP app town-feed
  14). The map is not a tab: it opens full-screen from the yellow disc in the Town top bar.
  Business has no tab. **Supersedes** the Town top bar's friends mark and You as "the fourth
  tab" in `docs/rules/architecture.md`.
- 2026-11-06 — **A neighbour's code opened with no account sends the friend request by itself** (Jesse:
  "just goes to opening with onboarding then that person is automatically added as friend", BP app
  codebase-health-2 15). The Welcome and onboarding come first, then their page opens on Cancel request, and
  the neighbour still taps Confirm. Never friends at once: Share sends a picture of a code that never
  changes. Someone who already has an account lands on the page and taps Add friend.
- App Store target is spring 2027. The months before that are networking and local
  partnerships, not features.
- 2026-11-01 — **Users never pay** (Jesse). Block Party is a passion project, not a
  money-maker: every feature is free for everyone, with no paid tier. Revenue ideas are
  welcome as long as users never pay.

## Numbers and copy that keep going stale

- 2026-09-11 — Current public estimate: **200+ events a month across 150+ places** in
  JoeTown. Pitch line: Block Party combines all of it into one community app.
- Always search "St. Joseph MN" with the state appended. Without it you get Missouri or
  Michigan results.
- `stjosephmn.gov` and `joetownmn.com` block direct robot fetches. Use web search snippets.

## Brand

- 2026-10-22 — Block Party is neutral like Instagram (paper, white, greys), black/ink, Liquid
  Glass and touches of exact BP yellow `#FCE804`. Coral, plum, orange and peach were the old
  Hygge brand: never use or mention them (Jesse).
- 2026-09-27 — The tab bar copies Instagram's: icons only, all ink, the selected one filled;
  the You tab shows the neighbour's photo (Jesse).
- 2026-09-10 — The logo is the plain name: "BlockParty." (no space, trailing period), heavy
  rounded retro serif, black on bright yellow, no other mark. The app icon is "Bp!" in the
  same black on yellow (2026-10-29, Jesse's Icon Composer file `BlockParty/AppIcon.icon`;
  details in `DESIGN.md`).

## Data and backend

- 2026-11-06 — **News with a date stays in the Town feed until that date, up to 30 days; with none, 7 days** (Jesse: "yes to both"; BP app town-feed 49). The date is the writer's `news_end`, from the judge or the story's own words, or the day the story is about. A story that has left doesn't come back. A calendar's closing or no-school day shows from 7 days before its day until midnight after its last, with its day on the card (BP app town-feed 50): `read_events.judged` sets `shows_from`, and `apply_judged` makes that its `published_at`.
- 2026-11-05 — **The Town feed sinks what you've seen** (Jesse; BP app town-feed 41, `supabase/town_feed.sql`). Each open you've
  seen a card counts × 0.6, down to × 0.3, by series. It comes back once on its own day (a real happening only) and when a friend
  taps Going. Up to 3 live cards lead, then points; News you haven't seen is placed by its own score, at most one card in 5
  (2026-11-29, BP app feed-learns 05). A fresh order comes after 10 minutes.
- 2026-11-05 — **Live and "Now" mean a real happening** (Jesse: "has to be like an event or actually action"; the talk at the
  gallery could be live, the gallery shouldn't last 5 days): `private.is_live_kind`, on every Event card as `live_kind`. Exhibits,
  sales, open houses, promotions, routine meetings and runs over days never are. **Supersedes** "the whole of something that
  runs over days" in earlier notes.
- 2026-11-05 — **Middle school sports and Knowledge Bowl reach only those who picked Middle school, follow the team or school,
  have a friend Going, or are Going or hearted it** (a heart is a save since BP app inside-cards 16; Jesse: "junior high sports typically are not gonna be very popular"; yes to Knowledge Bowl).
  Its concerts and shows stay in the Town feed.
- 2026-11-06 — **A school's club meetings, assemblies, PTO and parent meetings and signing days reach only those following the school** (Jesse:
  "following"; yes to parent meetings and signing days, 2026-11-06; `read_events.SCHOOL_ONLY`). Its concerts, shows and school board meetings stay in the Town feed.
- 2026-11-25 — **Events carry importance 1 to 5, in place of the draw's 1 to 3** (Jesse, 2026-11-22; BP app feed-learns 04): 1 routine
  business, 2 small (a class, bingo), 3 a normal public Event, 4 many people plan for it, 5 the whole Town turns out. Two Sonnet
  helpers rate each Event apart and the lower level wins (`sources/scripts/importance.py`). A weekly Event is 3 at most; a City's
  Event is 1 only when it is a meeting.
- 2026-11-29 — **News carries importance 1 to 5 too, and a real alert is must-know** (Jesse; BP app feed-learns 05): the same two
  Sonnet helpers rate it (`sources/models/news-importance.md`), the lower level wins; level 1 News reaches only its place's
  followers. Must-know needs both helpers and only a real alert (snow emergency, boil-water, a school closing for weather):
  first in every Feed for 24 hours, the normal News card, no push; a hide removes it.
- 2026-11-19 — **A church's own round stays on its page; its special days go in the Town feed** (Jesse: "yes to all", BP app town-feed 78): an ordinary Mass or service, Adoration, practices, classes, groups and socials are importance 1, and an importance 1 Event reaches only those who follow its place, host or page, have a friend Going, or are Going or Hearted it. Holy days, holidays, breakfasts, retreats and concerts reach everyone. **An Event that says little sits lower**: no About to speak of (under 30 characters, a game aside) or no place, × 0.5 each (`supabase/town_feed.sql`). A title names only its own day (`write_judged.own_day`).
- 2026-11-05 — **Every game between two teams draws the white card, at every level, and says its level**
  (Jesse: "create the teams profile and card whenever theres a new one that comes up. they should all be white
  cards"). A name a schedule writes makes its own team in the morning run (`write_judged.team_of`); a placeholder stays
  a plain card with a "who is this" line. A game shows nowhere until both teams have logos (status `waiting_logo`, set by a
  trigger; the morning report names them; Jesse chose hidden over plain), except at middle school level or younger, where a
  team with no logo shows its first letter (Jesse: "letters are fine that should only be for middle school or younger"). A team from out of town gets no page of its own
  (Jesse: "dont give them their own page"). **Supersedes** "no reader makes a team" of 2026-10-26.
- 2026-11-16 — **A sport without logos gets a photo of its own only when it's a special game** (Jesse: "we only show photos for special games season starters or playoffs ect. if we can find good ones"): an opener, a playoff, a section, state or championship meet, homecoming, senior night (`place_photos.SPECIAL`). Every other meet keeps the scene pool. BP app event-photos 22. A game between two teams shows our team's action photo when two helpers agree it shows that team playing (Jesse, 2026-11-30; BP app game-card 41, `sources/scripts/game_photos.py`), else its split card.
- 2026-11-07 — **An Event's photo is the best fit, by judgment, not by a fixed order** (Jesse: "stop being so concrete with needs to be photo of live event", "keep flyer", "more tailored for best fitting and having judgment"). It needn't show the Event happening: a recent photo of the place set up or lit as the Event will look, or a shop's staff for its sale, fits, and fresh usually beats old. People, freshness, own-versus-elsewhere are weighed, none wins by rule: the WinterWalk festival's new post of downtown with the lit tree beat last December's crowd. The host's own flyer true of the Event stays. The picker works as a news photo editor (Jesse, 2026-11-07: "i agree", BP app dig-deeper 25): a picture runs only when its true caption shows this Event, its person, its thing or its place dressed for it; another place, another kind of event, the place's people doing something else, a building's outside or an empty room never do. `sources/models/event-photo.md`, `dig.md`; the dig lays a site or news pick beside the host's posts for one picker (BP app dig-deeper 23).
- 2026-11-22 — **The photo judge reasons out whether a photo shows exactly what its Event or News is about, and that is good**
  (Jesse, of a scoop of the week's flavour marked weak: "an image of what the news is directly about just like how protrait of
  person works. we need to have the ai use its reasoning"): the person, the product, the dish a post announces run like a
  portrait; examples guide it, not a list to match. Down only for what a neighbour would call wrong at a glance. BP app
  event-photos 30, `sources/models/photo-judge.md`. For an Event people watch, a fresh look at the photo alone comes first
  (Jesse, 2026-11-23, of a play's cast reading to schoolchildren: "this photo is wrong"): its people off doing something
  else come down, even in costume. The same host's other play stays up (Jesse, 2026-11-23, "yes" to leaving that rule out).
  BP app event-photos 32, `sources/models/photo-look.md`.
- 2026-11-01 — Venue photos come only from our own store (`public.place_photos`): the app has
  no Google Places code, call or key (Jesse: "I don't want any of the Google photos
  anymore"; Google at runtime cost about $40,000 a month at 10,000 users). Photos from a
  place's own website show before the owner's OK, credited, and come down on request; a
  refresh only proposes, Jesse's yes swaps. Full rule: `docs/rules/design.md`.
- 2026-10-27 — The hello pill is the notification, and the bell keeps it (BP app hello-drop
  05): each kind is a `HelloItem` (`HelloInbox.swift`) whose pill `message` and bell `row` are
  exhaustive switches. At most 3 pills a day, an hour apart (`HelloInbox.mayDrop`), kept 7
  days. The day's lines (`HelloDrop.message`) never reach the bell.
- 2026-10-26 — Every Event and News item the morning and social watches keep goes live on its
  first mention, official or secondhand, sure or not (Jesse: "only hold back if its the exact
  same"). Only a repeat is kept out (`write_judged.repeat_of`, `same_event`). **Supersedes**
  ADR-001's two-tier trust: held items sat unreviewed for six weeks.
- 2026-11-01 — **Apple Maps decides whether a place has closed** (Jesse: "use Apple Maps, Apple Maps
  is correct"): Google still listed Bello Cucina's hours a week after its goodbye post. Each app place
  keeps its Apple Maps id (`places.apple_place_id`); the morning finish reads its Apple Maps page and
  hides a place Apple calls Permanently Closed (`places.closed_at`, `sources/scripts/apple_maps.py`),
  telling Jesse after. Google's closed list, goodbye posts and news stories are only hints.
- 2026-11-18 — **A business run on its own inside another one is a place, not a double** (Jesse: "joetown
  burgers is a place"): Joetown Burgers, one of the restaurants inside The House, was hidden on 2026-11-16 as
  "the kitchen inside The House" and came back. Before a place is called a double, gone or not a place, read
  its registry entry's `Notes:`: Jesse's word there outranks Google Maps and web research. A hidden page
  (`places.closed_at`) is not proof a place closed: read why it was hidden.
- 2026-11-20 — From Google, store only the place id, a place's weekly hours, whether it is
  still open (Jesse: "its a fact were not copying", "lets do ur rec"; ADR-016) and the category its owner
  picked, Search's word for it, once its own site agrees (`places.category`; Jesse 2026-11-19: "use the
  terminology the place uses", yes to the fill; BP app search-helpful 09). Hours go in
  `places.hours` via the map search (`sources/scripts/maps.py`), else the place's own site or Facebook, which
  wins when newer (`hours_from: website`). Names, addresses, phones, photos, ratings and
  reviews never come from Google; the monthly accounts check reads a missing registry address
  from the app's `places` row and never writes it back. **Supersedes** "only `place_id`
  persists" in `sources/README.md` and ADR-001.
- 2026-11-05 — Two Events with the same date, start time and place are one Event (Jesse).
  When the titles match, a missing place on either still counts as the same place
  (`write_judged.same_event`). A host's own two ids count too when one name sits inside the other, in
  the Town feed only (`listed_twice`). One host's same Facebook event link on one day, at agreeing times, is one
  Event whatever its titles (`one_facebook_event`). Two levels of one meet stay two cards, each saying its level
  (`read_events.bound_meet_title`). A close call shows both until the morning review settles it, never
  hidden (BP app loopholes 11).
- 2026-11-06 — A host's read that gives no time leaves its Event's time alone (Jesse: "yes i agree"): a Mention
  only (`write_judged.plan`). A listing with its own id still updates when it drops its time.
- 2026-10-17 — Before a migration that drops and remakes a database function, copy that
  function from the newest migration on `origin/main` that makes it (Town feed, `apply_judged`,
  `event_cards`, `event_picture`: their source file in `supabase/`), then apply. A copy of an older version once took the friends lift
  out of the live Town feed.
- 2026-10-16 — Check the live Town feed the way the app reads it: POST
  `/rest/v1/rpc/get_town_feed` with the app's public key from `SupabaseConfig.swift`. A
  read-only SQL `select ... from get_town_feed()` fails "permission denied" on
  `private.heart_count`.
- 2026-10-13 — Anonymous sign-in is on in the live project, so a POST to `/auth/v1/signup`
  without an email quietly makes an anonymous account. Proof accounts sign up with email and
  password (sign-up confirms itself); delete their avatar files through the Storage API (SQL
  deletes on `storage.objects` are refused) before deleting the users.
- 2026-11-05 — Supabase's publishable key ships in the app, on `apikey` only (BP app backlog 11). The
  master key is server-side only and never enters the client, a screenshot, or a commit.
- Both apps share one Supabase project. Logic belongs in Supabase and edge functions; do not
  re-implement server behaviour in the client.

## References and tooling

- Mobbin is the main UI Reference. Motion References come as screen recordings, frames pulled
  with ffmpeg. Match UI to a screenshot with the `design-match-loop` skill.
