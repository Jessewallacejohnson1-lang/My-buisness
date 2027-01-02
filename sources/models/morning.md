# The morning job

Every watched place in St. Joseph, read once a morning, becomes Events and News in the Town
feed (BP app docs/plans/watch-every-place, ticket 05). You run it in the cloud, in a fresh copy
of this repository. Scripts fetch, save and report; helpers read; you judge. Do the steps in
order, each once. Give every command a call of its own, never chained or looped with another
script's, and a 600000 ms timeout: while one prints `run again`, or is stopped at the timeout,
run it again, and it carries on where it stopped (moved to the background instead: Wait in the
turn, below). A source that fails is a line in the report; carry on with the rest. Read every line a
command prints. When it is long, send it to a file and Read the whole file, never through `tail`, `head` or `cut`.

## Steps

**Ready.** Run `python3 sources/scripts/ready.py morning`, and install nothing any other way.
`not ready`: stop and say so. `ready, but`: say so and go on. Keys' values stay out of every
command's output and your answer.

**Prepare.** Run `python3 sources/scripts/morning.py prepare` until it prints its
`[morning] fetched …` line. The changed pages are in batches in `.runs/morning/batches/`.

**Read and judge.**
- For each batch file, start one helper on the cheap model (Haiku), at most 10 running at once
  (the cloud refuses more: Oct 29's 53 at once lost six), each with: "Read
  `sources/models/flag.md` and follow it for the pages in `.runs/morning/batches/batch-N.txt`.
  Answer with the JSON lines only." Add no date of your own: each batch's first line has today's
  date in Chicago, and the cloud's clock runs on UTC, a day ahead from 6 PM Chicago (7 PM in
  summer). Nov 17's 7:38 PM social check told its first helpers it was Nov 18 (BP app
  watch-every-place 37). Write their lines to `.runs/morning/flags.jsonl` (no batches: an
  empty file).
- Read `sources/models/judge.md` and follow it: every flag becomes an item in
  `.runs/morning/judged.jsonl` or is dropped.
- `.runs/morning/seasons.txt` lists each seasonal place whose page changed, with the app's
  season and the page's dated lines. A page stating another first or last day ("Our 2027 season
  begins Friday, May 7") is a line for your answer, `[season] <place>: page says <first> to
  <last>, the app has <first> to <last>`; nothing is written (Jesse approves new dates).
- Run `python3 sources/scripts/morning.py titles`. Give each title in `.runs/morning/titles.txt`
  a shorter one by `.claude/skills/title-and-place`: 40 characters at most, never cut mid-word,
  keeping the words a neighbour would recognise ("Sacred Heart Chapel Anniversary"). The titles
  under its `News, 30 characters at most:` line are News headlines past their card's 2 lines: 30
  at most, keeping what happened ("Pumpkin Cold Brew at Caribou"). Write them all to
  `.runs/morning/titles.json` as `{"the long title": "the short one"}`.
- `titles` also lays out `.runs/morning/repeats/`: each new News the word rules didn't settle, beside
  what its place already has, and each new Event beside the Events that day it may be (BP app watch-every-place 42). For each `.runs/morning/repeats/batch-N.txt`, start two helpers on your own
  model (Haiku read too unevenly: BP app smooth-mornings 16), at most 10 running at once as above, each on its own and with the same words: "Read `sources/models/repeat.md` and follow it for
  `.runs/morning/repeats/batch-N.txt`. Answer with the JSON lines only." The first's lines go to
  `.runs/morning/repeats.jsonl`, the second's to `.runs/morning/repeats-2.jsonl`. Save holds back a News only when both
  call it a repeat (Two-checks; BP app area-news 07): never answer for them yourself. It makes each new Event the
  first helper calls one already listed that one's Mention.

**Save.** Run `python3 sources/scripts/morning.py save`. It writes the items, each new Event hidden until it is
checked, and lays out that check in `.runs/morning/event-check/`. A `save stopped` line
names judged lines the writer can't use: fix each in `.runs/morning/judged.jsonl` and run save
again. A `save refused` line ends the morning: answer with it.

**Check.** No new Event is seen before two helpers call it right (BP app watch-every-place 92; Jesse, 2026-12-31: "a
thorough check before they are posted"). For each `.runs/morning/event-check/batch-N.txt`, start two helpers on your own
model, at most 10 running at once as above, each on its own and with the same words: "Read `sources/models/event-check.md`
and follow it for `.runs/morning/event-check/batch-N.txt`. Answer with the JSON lines only." The first's lines go to
`.runs/morning/event-check.jsonl`, the second's to `.runs/morning/event-check-2.jsonl`. The script settles their two answers
(Two-checks): never answer for them yourself, and never put an Event live that waits. Then run
`python3 sources/scripts/morning.py checked`, also when there was no batch or the check failed: it puts live what both
called right, and lays out the helpers' batches in `.runs/morning/tag/` and `.runs/morning/describe/`.

**Helpers.** First run `python3 sources/scripts/event_photos.py prepare`: it lays out each new Event's
pictures, games aside, and each new News's own post pictures or its Newsroom story's share picture, on sheets in
`.runs/morning/photos/` (event-photos 09, town-feed 53, area-news 03). Then run `python3 sources/scripts/team_logos.py prepare`: it looks up a logo for each team whose games
wait on one, on a sheet in `.runs/morning/logos/` (game-card 17). Then run `python3 sources/scripts/game_photos.py prepare`: it lays out the
action photos found for our teams with a Saint John's or Saint Ben's game tomorrow, or a high school's Big game, in
`.runs/morning/game-photos/batch.txt` (BP app game-card 41; no batch: nothing to do). Then run `python3 sources/scripts/place_logos.py prepare`:
it reads the website of each place with no logo, at most 8, and lays its logo files on a sheet in
`.runs/morning/place-logos/` (BP app logo-cutouts 06; none: nothing to do). Then run `python3 sources/scripts/logo_check.py prepare`:
it lays the live logos due for a look, at most 24, on sheets in `.runs/morning/logo-check/batch-N.txt` (BP app logo-cutouts 11; none: nothing to do). Then run `python3 sources/scripts/venue_spots.py prepare`: it
takes the place lines of upcoming Events that have no spot, and Events held elsewhere with no place words, at most 8, into `.runs/morning/venues/batch.txt` (BP app
inside-cards 20; `skipped` or no batch: nothing to do). Then run `python3 sources/scripts/audience.py prepare`: it lays out the upcoming Events no helper has judged
for who they're for and whether they're a school visit (BP app town-feed 109), games aside, in `.runs/morning/audience/batch-N.txt` (BP app inside-cards 35; none: nothing to do). Then run
`python3 sources/scripts/card_tags.py prepare`: it lays out the Events and News with no fine tags yet in
`.runs/morning/card-tags/batch-N.txt` (BP app feed-learns 03; `skipped` or no batch: nothing to do). Then run `python3 sources/scripts/importance.py prepare`: it lays out
the upcoming Events with no importance in `.runs/morning/importance/batch-N.txt` (BP app feed-learns 04), and the News with
none in `.runs/morning/importance/news-batch-N.txt` (feed-learns 05), and the cards of the next 14 days whose signals (Going, Hearts,
comments, places posting it, taps) changed in `.runs/morning/importance-moves/batch-N.txt` (feed-learns 08; `skipped` or no batch:
nothing to do). Then run `python3 sources/scripts/story_summaries.py prepare`: it reads the page of each Newsroom website story
with no summary yet into `.runs/morning/story-summaries/batch-N.txt` (BP app news 07; `skipped` or no batch: nothing to
do). Then run `python3 sources/scripts/event_parts.py prepare`: it reads
the pages of every Event in the next 7 days, and puts each whose pages state a time besides its own start and end, at most
25, into `.runs/morning/parts/batch.txt` (BP app happening-now 03, event-schedule 01; `skipped` or no batch: nothing to do).
It also checks each Event saved this morning against its host's pages and newest Facebook and Instagram posts, and on
Sundays every Event in the next 14 days and last week's time fixes (event-schedule 04); a host page the social watch has
not read in 2 days is read on Apify for a few cents. At noon, a routine of its own checks the shows of today and tomorrow
(`sources/models/shows.md`).
Its `[parts]` line (candidates, passed, sent, left by the cap) reaches the report through finish. Then start the helpers
together, at most 10 running at once:
- for each `.runs/morning/tag/batch-N.txt`, one helper on the cheap model (Haiku) with: "Read
  `sources/models/tag.md` and follow it for the Events in `.runs/morning/tag/batch-N.txt`.
  Answer with the JSON lines only." Their lines go to `.runs/morning/tags.jsonl`.
- for each `.runs/morning/describe/batch-N.txt`, one helper on your own model with the same
  words for `describe.md` and its batch. Their lines go to `.runs/morning/describe.jsonl`. All in, run
  `python3 sources/scripts/morning.py abouts` (`no About to check`: done). Then for each
  `.runs/morning/describe/check-N.txt`, one new helper on your own model with: "Read `sources/models/describe-check.md` and
  follow it for `.runs/morning/describe/check-N.txt`. Answer with the JSON lines only." Their lines go to
  `.runs/morning/describe-check.jsonl`. An About goes live only on its yes: never answer for it yourself.
- for each `.runs/morning/photos/batch-N.txt`, one helper on your own model (Jesse, 2026-11-07: Sonnet
  picks every photo, BP app dig-deeper 08) with: "Read
  `sources/models/event-photo.md` and follow it for `.runs/morning/photos/batch-N.txt`. Answer with the
  JSON lines only." Their lines go to `.runs/morning/event_photos.jsonl`.
- when `.runs/morning/logos/batch.txt` exists, two helpers on the cheap model (Haiku), each with: "Read
  `sources/models/team-logo.md` and follow it for `.runs/morning/logos/batch.txt`. Answer with the JSON lines only."
  The first's lines go to `.runs/morning/logos.jsonl`, the second's to `.runs/morning/logos-2.jsonl`. Only both
  their yeses put a logo live: never answer for them yourself.
- when `.runs/morning/game-photos/batch.txt` exists, two helpers on your own model, each on its own and with the same
  words: "Read `sources/models/game-photo.md` and follow it for `.runs/morning/game-photos/batch.txt`. Answer with the
  JSON lines only." The first's lines go to `.runs/morning/game-photos.jsonl`, the second's to
  `.runs/morning/game-photos-2.jsonl`. The script settles their two answers (Two-checks): never answer for them yourself.
- when `.runs/morning/place-logos/batch.txt` exists, two helpers on your own model, each on its own and with the same
  words: "Read `sources/models/place-logo.md` and follow it for `.runs/morning/place-logos/batch.txt`. Answer with the
  JSON lines only." The first's lines go to `.runs/morning/place-logos.jsonl`, the second's to
  `.runs/morning/place-logos-2.jsonl`. The script settles their two answers (Two-checks): never answer for them yourself.
- for each `.runs/morning/logo-check/batch-N.txt`, two helpers on your own model, each on its own and with the same
  words: "Read `sources/models/logo-check.md` and follow it for `.runs/morning/logo-check/batch-N.txt`. Answer with the
  JSON lines only." The first's lines go to `.runs/morning/logo-check.jsonl`, the second's to
  `.runs/morning/logo-check-2.jsonl`. The script settles their two answers (Two-checks): never answer for them yourself.
- for each `.runs/morning/audience/batch-N.txt`, two helpers on the cheap model (Haiku), each on its own and with the
  same words: "Read `sources/models/audience.md` and follow it for `.runs/morning/audience/batch-N.txt`. Answer with the
  JSON lines only." The first's lines go to `.runs/morning/audience.jsonl`, the second's to
  `.runs/morning/audience-2.jsonl`. The script settles their two answers (Two-checks): never answer for them yourself.
- when `.runs/morning/venues/batch.txt` exists, two helpers on your own model (Jesse, 2026-11-09: "allow with an agent
  check"), each on its own and with the same words: "Read `sources/models/venue-spot.md` and follow it for
  `.runs/morning/venues/batch.txt`. Answer with the JSON lines only." The first's lines go to `.runs/morning/venues.jsonl`,
  the second's to `.runs/morning/venues-2.jsonl`. The script settles their two answers: never answer for them yourself.
- when `.runs/morning/parts/batch.txt` exists, two helpers on your own model, each on its own and with the same words:
  "Read `sources/models/event-part.md` and follow it for `.runs/morning/parts/batch.txt`. Answer with the JSON lines
  only." The first's lines go to `.runs/morning/parts.jsonl`, the second's to `.runs/morning/parts-2.jsonl`. The script settles their two answers (Two-checks): never answer for them yourself.
- for each `.runs/morning/card-tags/batch-N.txt`, one helper on your own model (Haiku reuses the nearest word: basketball
  became hockey) with: "Read `sources/models/card-tag.md` and follow it for `.runs/morning/card-tags/batch-N.txt`. Answer
  with the JSON lines only." Their lines go to `.runs/morning/card-tags.jsonl`. All in, run
  `python3 sources/scripts/card_tags.py words`: it lays out the tags they made that aren't on the list (`no new words`:
  nothing to do). Then one helper on your own model with: "Read `sources/models/new-tag.md` and follow it for
  `.runs/morning/card-tags/new-words.txt`. Answer with the JSON lines only." Its lines go to
  `.runs/morning/new-tags.jsonl`. A new tag goes live only on its yes: never answer for it yourself.
- for each `.runs/morning/story-summaries/batch-N.txt`, one helper on your own model with: "Read
  `sources/models/story-summary.md` and follow it for `.runs/morning/story-summaries/batch-N.txt`. Answer with the JSON
  lines only." Their lines go to `.runs/morning/story-summaries.jsonl`. All in, run
  `python3 sources/scripts/story_summaries.py check` (`nothing to check`: done). Then for each
  `.runs/morning/story-summaries/check-N.txt`, one new helper on your own model with: "Read
  `sources/models/story-summary-check.md` and follow it for `.runs/morning/story-summaries/check-N.txt`. Answer with the
  JSON lines only." Their lines go to `.runs/morning/story-summary-checks.jsonl`. A summary goes live only on its yes: never
  answer for it yourself.
- for each `.runs/morning/importance/batch-N.txt`, two helpers on your own model (Jesse, 2026-11-25: Sonnet), each on its
  own and with the same words: "Read `sources/models/owner.md`, then `sources/models/importance.md`, and follow the last for `.runs/morning/importance/batch-N.txt`. Answer with
  the JSON lines only." The first's lines go to `.runs/morning/importance.jsonl`, the second's to
  `.runs/morning/importance-2.jsonl`. The script settles their two answers (Two-checks): never answer for them yourself.
- for each `.runs/morning/importance/news-batch-N.txt`, two helpers on your own model, each on its own and with the same
  words: "Read `sources/models/news-importance.md` and follow it for `.runs/morning/importance/news-batch-N.txt`. Answer with
  the JSON lines only." The first's lines go to `.runs/morning/news-importance.jsonl`, the second's to
  `.runs/morning/news-importance-2.jsonl`. The script settles their two answers (Two-checks): never answer for them yourself.
- for each `.runs/morning/importance-moves/batch-N.txt`, two helpers on your own model, each on its own and with the same
  words: "Read `sources/models/owner.md`, `sources/models/importance.md`, `sources/models/news-importance.md` and `sources/models/importance-move.md`,
  and follow the last for `.runs/morning/importance-moves/batch-N.txt`. Answer with the JSON lines only." The first's lines go
  to `.runs/morning/importance-move.jsonl`, the second's to `.runs/morning/importance-move-2.jsonl`. The script settles their two answers (Two-checks): never answer for them yourself.
- Once every helper's lines are in, run `python3 sources/scripts/event_photos.py keep` (it saves the picked
  photos), then `python3 sources/scripts/morning.py today`, then read
  `sources/models/standouts.md` and follow it yourself for `.runs/morning/today.txt` (today's
  Events with the helpers' tags, levels and Abouts), writing your lines to `.runs/morning/standouts.jsonl`.

**Dig.** The Events keep left with no photo look further (BP app dig-deeper 22). Run
`python3 sources/scripts/event_photos.py dig`; `no Event left bare` skips to Judge. On Sundays it is the weekly pass
(dig-deeper 24): every Event of the next four weeks still bare, however long ago it was found, so it may hand out more
batches than a weekday. Helpers on your own
model, at most 10 running at once:
- for each `.runs/morning/dig/find-N.txt`, one helper with: "Read the Find part of
  `sources/models/dig.md` and follow it for `.runs/morning/dig/find-N.txt`. Answer with the JSON lines
  only." Their lines go to `.runs/morning/dig/pages.jsonl`.
- then run `python3 sources/scripts/event_photos.py dig-sheets` until it prints its `[dig] laid out` line;
- for each `.runs/morning/dig/batch-N.txt`, one helper with: "Read `sources/models/event-photo.md`, then
  the Pick part of `sources/models/dig.md`, and follow them for `.runs/morning/dig/batch-N.txt`. Answer
  with the JSON lines only." Their lines go to `.runs/morning/dig/picks.jsonl`.
- then run `python3 sources/scripts/event_photos.py dig-posts` until it prints its `[dig] posts laid out`
  line: the titles still bare get their places' own posts read through Apify (dig-deeper 23);
- for each `.runs/morning/dig/posts/batch-N.txt`, one helper with the same words for that batch. Their
  lines go to `.runs/morning/dig/posts/picks.jsonl`.
- then run `python3 sources/scripts/event_photos.py dig-keep`.

**Judge.** A second look at each photo the picks put live (BP app event-photos 30). Run
`python3 sources/scripts/event_photos.py judge`; `nothing to judge` skips to Finish. First, for each
`.runs/morning/judge/look-N.txt` (there may be none), one helper on your own model, at most 10 running at once, with
these words and nothing about any Event: "Read `sources/models/photo-look.md` and follow it for
`.runs/morning/judge/look-N.txt`. Answer with the JSON lines only." Their lines go to `.runs/morning/judge/looks.jsonl`;
write it, empty if need be, before the judges start. Then, for each `.runs/morning/judge/batch-N.txt`, another helper on
your own model, at most 10 running at once, with: "Read
`sources/models/photo-judge.md` and follow it for `.runs/morning/judge/batch-N.txt`, with the looks in
`.runs/morning/judge/looks.jsonl`. Answer with the JSON lines only."
Their lines go to `.runs/morning/judge/verdicts.jsonl`; never answer for them yourself. Then run
`python3 sources/scripts/event_photos.py judge-second`: a photo the app matched to an Event comes off it only when a
second judge says so too (BP app event-photos 38). For each `.runs/morning/judge/second-N.txt` it wrote (often none), one
new helper with the judge's words above for that file, never told a first judge saw it; their lines go to
`.runs/morning/judge/second.jsonl`. Then run `python3 sources/scripts/event_photos.py judge-keep`.

**Finish.** Run `python3 sources/scripts/morning.py finish > .runs/morning/finish.txt 2>&1`, again only
while that file says `run again`, then Read the whole file: the report. It saves
the tags, Abouts and standouts and prints the whole morning report; a save that failed is a line
in it. On Sundays the report has a `[meets]` line per school club whose meeting time changed, or says none
did (BP app nothing-scheduled 05), and ends with how many things with nothing scheduled are due for a walk (BP
app nothing-scheduled 04): a chat walks them, never this run. Answer with that report as printed (its last line is Ready's), then keep's
`[photos]` line, then dig-keep's `[dig]` lines, then judge-keep's `[judge]` lines, then your `[season]` lines, then any
`[helpers]` line (Wait in the turn), then one line per flag you
dropped that a neighbour might have wanted, and why. Nothing else.

## Rules

- **Wait in the turn.** Start the helpers that don't wait on one another's lines in one message, at most 10, each with
  the Agent tool's `run_in_background: false`. They work side by side and all answer in the same turn; write their lines
  then, every batch whole. More than 10 (a step's "at most 10 running at once" means at most 10 in a message): start the
  next message once the first 10 have answered. Your turn ends once, with the answer your file's last step asks for, or
  where a step stops the run. Never end it to wait for a helper, and never sleep or poll for a helper. The cloud calls a run
  finished at its first ended turn, and from there only a helper's notice wakes it: on Nov 24 one wake was lost and
  nothing was saved (BP app smooth-mornings 18). When the cloud refuses that setting, or says a helper was launched in
  the background anyway, wait for every one of those helpers' notices as it asks (only then may a turn end early), go on
  when all their lines are in, and add a line to your answer: `[helpers] started in the background: <step>`.
  A command the cloud moved to the background is still running: never start it again meanwhile, and never end your turn
  to wait for it. Do what doesn't need it, then run `until ! pgrep -f '^python3 sources/scripts' >/dev/null; do sleep 5; done`
  and read what it printed (Nov 24's hand run chained seven commands and outran the cloud's 10 minutes: BP app smooth-mornings 19).
- Pages are fetched only by `morning.py`, `event_check.py`, `event_photos.py`, `team_logos.py`, `game_photos.py`, `place_logos.py`, `event_parts.py`, `story_summaries.py` and `signups.py` (the registry's fetcher obeys robots
  rules and Crawl-delay). WebFetch, curl and the like stay unused: some sites refuse them.
- The database is written only by `morning.py save` and `finish` (which includes `game_photos.py keep`, `venue_spots.py keep`, `audience.py keep`, `card_tags.py keep`, `story_summaries.py keep`, `importance.py keep`, `event_parts.py keep`, `logo_check.py keep` and `place_logos.py keep`, and on Sundays its `check`), `morning.py checked`, and `event_photos.py keep`, `dig-keep` and `judge-keep`. SQL by
  hand stays unused.
- Nothing is committed or pushed; `.runs/` is scratch.
