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
  list, read often while a winter alert is out, and the live warnings on Community, read every 15 minutes). Deploy from here with `supabase functions deploy <name>`; never edit only in the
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

- `promises/`: each Department's Promises (BP app `GLOSSARY.md`), one file each: a plain sentence that must always
  be true, the read that lists what breaks it, and a bad example. `sources/scripts/promise_check.py` reads them
  against the live database each night (its top says how a file is written); `tests/promises.test.mjs` puts each bad
  example in and the check must list it. A Promise's sentence, check and bad example are loosened or removed only by
  Jesse: `scripts/push_main.py` refuses a push that changes or deletes a Promise main holds unless a commit that
  touches the file has, on one line of its body, his words (three or more, in quotes) and their day
  (`Jesse, 2026-12-29: "…"`). One more way through: the Department loop's commit (the line `Department-loop: row <ID>`)
  on a Promise the loop itself added to main at most 3 nights ago, its trial; that line on any other Promise is
  refused. A new Promise is a new file and needs neither. A check, key or trigger that makes a Promise's bad rows
  impossible is named `promised_…`: the test takes those away before a bad example goes in, so the Promise's file
  stays as it is.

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

## Which Events are an activity's

A read asks the kept pairs, never the check (`public.activity_has_event`) one Event at a time: no index can answer
the check, and a Team page's season read 2.2 s on 2026-12-30 while it asked it of all 4,023 Events (BP app
`docs/plans/fast-reads`). The pairs are `private.activity_events` (one row for each activity and each Event of it,
kept right as rows change): read the table from a function that runs as its owner, or
`private.activity_events_of(<activities>)` from one that runs as its caller. The Events of what the caller follows, a
followed school's co-ops too, are `private.my_activity_events()` (fast-reads 10). A start time is text: order by
`private.start_minutes(start_time)`, or "10 AM" comes before "9 AM". `tests/activity_events.test.mjs` fails
when anything but the pairs' own fill names the check. A migration that remakes `activity_has_event`, `sport_base`,
`sport_gender`, `activity_may_have` or `slash_bases` must contain `select private.activity_events_keep();`: no row
changes, so no trigger works the pairs out again. One that remakes `sport_base` or `sport_gender` refreshes
`team_activities`' stored columns first (`update public.team_activities set name = name;`, school-feed 06), then
runs it: refresh, then keep. The check and the fill read those columns; the nightly Promise
(`promises/schools-and-teams/kept-pairs.sql`) lists a row left behind as `stale <activity>`.

One known gap: an activity changed in the same instant an Event is added can miss that Event's pair. The Promise
lists it the next night (`missing …` or `extra …`). The repair is `select private.activity_events_keep();`, in a
migration of that one line, applied as any other (`scripts/apply_migration.py <file> --apply`): it works every pair
out again and writes only the rows that differ. `python3 sources/scripts/promise_check.py` then reads the Promise kept.

## Town feed rules (Jesse)

Jesse's standing rules for what the feed shows, to whom and in what order, moved from `MEMORY.md`
on 2026-12-03 (BP app faster-ships 07). They outrank this file's other notes; rewrite a rule's line
when Jesse changes it.

- 2026-12-25 — **A Place's Events to come outlive their Owner's account** (Jesse: "yes to both"; BP app break-it 31; `clear_account_rows`, `supabase/town_feed.sql`): when an Owner deletes their account, an approved Event still to come that was posted as the Place or an Organizer's page stays live, with a Going or none, and nobody is told it was canceled. Its photo goes with the account and its card shows the Place's picture. The Town feed, Going, Liked and the Calendar keep it. Past Events and posts made as the Place go, as the person's own do.
- 2026-12-24 — **The Event of the day is each person's own** (Jesse: "yes to all 3"; BP app event-of-the-day 05, `get_event_of_the_day`): signed in, it comes from every Event that day your Town feed may show you, the one with the most in common with you: your Interests, something you follow (a Group you're in counts as one) and a friend Going, each as one. An Event the morning didn't pick needs two of those, or one follow, and a photo of its own; Interests one tap picks (a circle of the Interests step) are one, and so are Watch sports and the schools; never routine business, a weekly regular, a show on its second day or a host you said Not interested to. A tie, or nothing that fits, is the morning's pick. Yours first: while one that shares something with you is on or to come, the picks that share nothing wait, until your next visit after you've seen it. Signed out, and on a day with no picks written, as before.
- 2026-12-23 — **A game or meet is the Event of the day only for its own people** (Jesse: games "should only really show to people who are following or are interested in that type of sports. But like things for the community are more events of the day"; BP app event-of-the-day 01; `private.town_feed`'s `p_only` read in `supabase/town_feed.sql`, which only `get_event_of_the_day` makes): a game or meet below Importance 4 is the Event of the day only for whoever follows one of its teams, its school or its activity, or picked Watch sports, followers-only or not. A Big game is everyone's, followers-only too. Below varsity never, Big or not. Everyone else gets that part of the day's next standout, or none. Any other followers-only Event is never the Event of the day. What you follow counts as one more shared Interest between a part's standouts. The Town feed's own rule for games does not change.
- 2026-12-22 — **A poll's counts show once you vote** (Jesse: "i agree", then "yes to all 3"; BP app backlog 95; `polls`, `poll_votes`, `private.post_poll`, `vote_poll`): a poll is a post with 2 to 6 choices that runs 1 day, 3 days or a week. One vote each, never taken back; the counts show to you once you vote, to the poster from the start, to everyone once it ends. Nobody sees who voted, and its question can't be edited.
- 2026-12-22 — **A post gets a fair turn, as an Event does** (Jesse: "yes" to the plan; BP app town-feed 101, `supabase/town_feed.sql`): until 5 neighbours have seen a post, 1 reader in 4 who doesn't follow its poster gives it 2 points, once 10 neighbours read the Feed that week. Followers keep only the follow's lift, so a business posting 10 a day never has two cards in a follower's top 10. Hearts, comments and shares don't move a post yet.
- 2026-12-31 — **A school visit is for families and that school's own people** (Jesse: "yes to all of them. I agree with this plan"; BP app town-feed 109; `club_events.school_visit`, `private.events_shown_to`): an info night, a registration or enrollment night, a kindergarten signing day or a visit day shows only to those who picked Families & kids or the level it is for (Middle school, High school), follow its school, place or page, have a friend Going, or are Going or hearted it. Never followers only: a family still choosing follows no school yet. Two helpers must agree (`sources/models/audience.md`). An open house and a family fun night stay everyone's.
- 2026-12-21 — **A school's own family night is for its followers** (Jesse: "event is available for people who follow the school"; BP app backlog 81; `club_events.followers_only`, `activity_team`): an Event only a school's own students, families or staff can go to shows only to that school's followers; a game, concert, play, open house or fundraiser stays everyone's. The judge marks it (`sources/models/judge.md`); the writer finds the school by the host's name (`teams.school_name`), and with no school nobody sees it.
- 2026-12-18 — **A school's sports meet is for its schools' followers** (Jesse: "yes", twice; BP app town-feed 93, 95; `read_events.games`, `club_events.meet_teams`): a league meet nearby shows only to the followers of every school of ours the league lists in it, the host's included, as a game shows to its two teams' followers. A playoff meet stays everyone's.
- 2026-12-29 — **An ad that is true on any day comes past "You're all caught up" for everyone who doesn't follow the place** (Jesse: "only show to bodidly followers or after all caught up", "ads are 1-15"; BP app town-feed 108, `supabase/town_feed.sql`, `get_town_more`): a business's News at importance 1 with no last day (no `starts_at`, `ends_on` or teams). Its followers have it in the feed instead. It stays 30 days (Jesse, 2026-12-30: "yes to both"). `get_town_feed` with `p_news` and `p_later` both true sends these with the later Events, seen or not; no app before town-feed 108 sends both, so an older one gets none. The phone sends their ids to `get_town_more`, which puts each once a round as kind `news`: after 7 Events, then after every 14 more, so at most 1 card in 15 across rounds too; one that would touch a card of its own host waits a round. Not interested and Mute take it out.
- 2026-12-17 — **Past "You're all caught up" comes the mix** (Jesse: "show the next 30 days of events mixed up ... a never-ending scroll"; BP app town-feed 92, `get_town_more`, `supabase/town_feed.sql`): only Events on now or starting within 30 days, each once a round, round after round; no Places or posts, and of News only ads (town-feed 108). Who sees which, games included, is the list's rule. Each round is a weighted shuffle, new at each read: an Event not yet in the list × 3 (never a game), one from the list × 2 at its top down to × 1 at its end; never one host twice in a row; none of the last 20 shown in the next round's first 20 (half the round when smaller); at most one card in 5 a game, the rest wait for the next round. A round with fewer than 12 Events that are not games shows once and the feed ends, the same on every draw (town-feed 94). No card past the line counts a view.
- 2026-12-08 — **Varsity only in the Town feed** (Jesse: "Yes, option 2"; BP app game-card 46, `supabase/town_feed.sql`): a game shows to its teams' followers, a Big game to all; a JV, B-, C-squad, grade or middle school game is never in the Town feed, followed or not. The Event calendar keeps it for followers; the Event of the day never has one (the 2026-12-23 line).
- 2026-11-06 — **News with a date stays in the Town feed until that date, up to 30 days; with none, 7 days** (Jesse: "yes to both"; BP app town-feed 49), 30 for an ad that is true on any day (the 2026-12-29 line). The date is the writer's `news_end`, from the judge or the story's own words, or the day the story is about. A story that has left doesn't come back. A calendar's closing or no-school day shows from 7 days before its day until midnight after its last, with its day on the card (BP app town-feed 50): `read_events.judged` sets `shows_from`, and `apply_judged` makes that its `published_at`.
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
  "following"; yes to parent meetings and signing days, 2026-11-06; `read_events.SCHOOL_ONLY`); a kindergarten signing day reaches families too (the 2026-12-31 line). Its concerts, shows and school board meetings stay in the Town feed.
- 2026-11-25 — **Events carry importance 1 to 5, in place of the draw's 1 to 3** (Jesse, 2026-11-22; BP app feed-learns 04): 1 routine
  business, 2 small (a class, bingo), 3 a normal public Event, 4 many people plan for it, 5 the whole Town turns out. Two Sonnet
  helpers rate each Event apart and the lower level wins (`sources/scripts/importance.py`). A weekly Event is 3 at most; a City's
  Event is 1 only when it is a meeting.
- 2026-12-22 — **Area news: an outlet's story from within 25 miles shows only at level 4 or 5** (Jesse; BP app area-news
  02). A news outlet's story about St. Joseph comes in as any News. One from another town within the town file's
  `area_miles`, or about an area that holds the Town, is written `staging` with its `board_items.town`, which no feed
  shows; the two importance helpers rate it for a St. Joseph neighbour and `sources/scripts/importance.py` publishes it at
  level 4 or 5. A lower one goes on Community alone (the 2026-12-31 line). Once published it is News like any other: no section, no pin, no cap.
- 2026-12-31 — **Community shows every local news story** (Jesse: "I want it to show like all the new news stories", then "yes"; BP app friends 34, `public.get_community_stories`):
  beside the Community stories (90 days), the Newsrooms' News, Area news at any level and school closings, each until News's
  own day to leave, newest first. A story for Community alone is `board_items.status` `community`: every read that asks for
  `published` (the Town feed, Following, a Newsroom's page) leaves it out, so a new read must choose. Local politics (who
  runs, who wins, a ballot question; `politics` in `sources/models/judge.md`) is always one, St. Joseph's too. A game
  story never is: it keeps its teams' followers, or stays `staging`.
- 2027-01-01 — **A live warning sits on top of Community until it ends** (Jesse: "yes" to the plan, 2026-12-31; BP app friends 35,
  `public.save_warnings`): every Weather Service alert on now for the town's zone, `status: Actual`, the non-weather ones too,
  is a `community` News of category `warning`, one per event name, changed in place while it stays on. It leaves at its
  `ends_at`, checked in the read, or when the list drops it; with no end given, 30 minutes after the last read that saw it.
  Never on the Town feed, Following, the bell, Search or Big News; no phone alert.
- 2026-12-22 — **An outlet's game story reaches its teams' followers** (Jesse: "yes" to the plan; BP app area-news 05, `board_items.team_ids`, `supabase/town_feed.sql`): the judge names a game story's teams; one with a team that has a page (`teams.local`) goes up at once, at home or in the area, and shows to those teams' and schools' followers at any level, to everyone at level 4 or 5 or when one of its teams played a Big game in the 3 days before. St. Joseph's own teams go by the same rule. A story with no such team stays under the Area bar.
- 2026-11-29 — **News carries importance 1 to 5 too, and a real alert is must-know** (Jesse; BP app feed-learns 05): the same two
  Sonnet helpers rate it (`sources/models/news-importance.md`), the lower level wins; level 1 News reaches only its place's
  followers, and a business's ad that is true on any day ("Order ahead and skip the line") is a 1 (Jesse, 2026-12-29). Must-know needs both helpers and only a real alert (snow emergency, boil-water, a school closing for weather):
  first in every Feed for 24 hours, the normal News card, no push; a hide removes it.
- 2026-11-19 — **A church's own round stays on its page; its special days go in the Town feed** (Jesse: "yes to all", BP app town-feed 78): an ordinary Mass or service, Adoration, practices, classes, groups and socials are importance 1, and an importance 1 Event reaches only those who follow its place, host or page, have a friend Going, or are Going or Hearted it. Holy days, holidays, breakfasts, retreats and concerts reach everyone. **An Event that says little sits lower**: no About to speak of (under 30 characters, a game aside) or no place, × 0.5 each (`supabase/town_feed.sql`). A title names only its own day (`write_judged.own_day`).

## Known gaps

- The live migration history still lists the 34 changes this file replaced.
  `scripts/apply_migration.py` doesn't care; `supabase db push` refuses until
  `supabase migration repair` marks those 34 reverted and `20260929000000` applied.
- `is_admin()` hardcodes one email, so admin can't change without a migration.
- `bizops_ro` can't log in since 2026-12-03 (`20261204044610_bizops_no_login.sql`); its password was set by hand
  and never committed.
