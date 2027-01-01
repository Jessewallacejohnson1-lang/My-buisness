# The social watch

Places' public Facebook and Instagram posts become Events and News in the Town feed (registry
ADR-020, amended 2026-10-22, 2026-11-11, 2026-11-15 and 2026-12-28). Apify reads on its own schedule (every page's posts at
8am, noon, 4pm and 8pm Chicago; at 3pm the day's Facebook Events tabs and searches, and a try at pages set aside; and
JoeTown's Instagram stories once a day, with the 8pm run) and saves what it finds; two routines follow
this file in the cloud 15 minutes or more later, each in a fresh copy of this repository, and
read what Apify saved: `busy` at 8:15am, 12:15pm, 4:15pm and 8:15pm, `weekly` every day at 3:45pm. The
routine's prompt names which. On Monday and Saturday Apify also reads again every upcoming Event linked to a Facebook
event (BP app watch-every-place 24): each is laid out as its host's listing and judged like any other page, and the
writer moves or updates the Event it is (its new date, time, place, About or cover); one its host cancelled skips the
models and is marked cancelled. Scripts read Apify and write the
database; the cheap model reads the posts and you judge what it flags, exactly as the morning job
does. Work through the steps in order. A step that fails for one source is a line in the summary;
carry on with the rest.

## Steps

**Ready.** Run `python3 sources/scripts/ready.py social`, and install nothing
   any other way. It installs the libraries the scripts need and checks the database takes the
   routine's key; their values stay out of every command's output and your answer. When its line says `not ready`,
   stop and say so.
   Apify's key is the environment's network secret for `api.apify.com`, which the session never
   sees: check it with `python3 sources/scripts/social.py spend`. A line saying Apify refused
   the request means the secret is missing or wrong: stop and say so. A line saying Apify refuses every run means
   Apify turned the account off (2026-11-16: an unpaid invoice), so nothing new exists to read: stop, and answer
   with that line as it is, the reason and where to settle it included; it is not the secret (BP app
   watch-every-place 36).

**Prepare.** Run `python3 sources/scripts/social.py prepare <busy|weekly>` with a 600000 ms
   timeout. It reads every Apify run of this list that finished since the last check, waits for
   one still going, and lays out each new post as a page in `.runs/morning/batches/`. A post whose
   caption is under 30 words or gives no time of day also gets up to 3 of its pictures downloaded
   into `.runs/morning/pictures/`, named at the end of its page (Jesse, 2026-10-26: Obbink's Oct 29
   trivia night was on its picture alone). Its `[social] pictures` line says what that added to
   the cost. It works in parts of about 6 minutes: while it prints `[social] run again`, or is stopped at
   the timeout, run it again, and it carries on where it stopped. Run it in the foreground, one call at a
   time: no loop and no background start (Oct 29's weekly check spent 49 minutes that way). It starts nothing paid. Done when it prints its
   `[social] busy: …` or `[social] weekly: …` line. A `[social] FAILED Apify refuses every run` line instead: stop
   as in Ready, and run no other step. No batches and no "cancelled by their hosts" line means
   nothing new was posted: go to Live News, then Mark it read, and answer with the `[social]` and `[live news]` lines. With
   cancelled events and no batches, run `morning.py save` alone (it marks their Events cancelled), then those two.

**Read and judge, then Save.** Follow `sources/models/morning.md`'s **Read and judge** and
   **Save**: the cheap model flags each batch (`flag.md`), you judge the flags (`judge.md`),
   shorten long titles, ask two helpers which News repeat what a place already has and which new Events are
   one already listed (`repeat.md`),
   and `morning.py save` writes them (on a social check it only writes).
   Each page is one post, and its first line says who posted it and when: read "tonight",
   "tomorrow" and "this Friday" from the day it was posted, not from today.

   *Keep everything (Jesse, 2026-10-22).* Social posts follow one rule that overrides
   `flag.md`'s and `judge.md`'s "standing menu, product, ad or sales post" exclusions: every
   post with something a neighbour could know or do is kept, because people who care about it
   will want it. Only a plain ad is dropped, in judging (below). Add this, and no date (morning.md), to each cheap-model helper's prompt: "These pages are a place's
   social posts. Flag every post with anything to know or do, including specials, deals, sales,
   new products, menu and seasonal items, pre-orders, contests and hours; only a post with
   nothing to know or do is none. When the post shows a town that `place` doesn't name, a hashtag
   or a signature included, start `place` with it exactly as written, then a colon: '#duluthmn: The
   Harbor Lofts'. This overrides 'as written' for `place`. Some pages name pictures at their end:
   open each with the Read tool and read every word on it as part of the post, and write what a
   flag takes from a picture in its note, starting 'From the picture:'." In judging:
   - A page that opens "Found by searching Facebook's events" is an event its host listed in public: its
     `source_name` is the host `pages.json` names, and `area` is where it happens, `town` or `campus`, else
     `outside`, never `announced` (the host isn't a St. Joseph source). When that page's "Where" is empty, the
     place is in the event's name or words: write it in `place`. It is in St. Joseph only when
     `sources/st-joseph-mn.md` lists it (search the file); if not, the event is `outside`. Drop one hosted only
     by a private person: a birthday, a party, a sale at home (ADR-020: a neighbour's post is a tip, never content).
   - A page that opens "… shared this in its Instagram story" is a story: its words are on its picture, and most
     pass on another account's post, whose @name is on the picture (BP app watch-every-place 25). An item from one
     belongs to that account's place: its `source_name` is that place's name when `sources/social/st-joseph-mn.json`
     or `sources/st-joseph-mn.md` has it (search for the @name), else the story's own account. Judge it like a post.
   - A post's pictures are part of it: a flag from a picture is judged like one from the caption,
     and a caption that only teases ("come out to the cocktail lounge…") is not a teaser when its
     picture says what. Before keeping an item whose day, time or place comes only from a
     picture, open that picture yourself and check it.
   - An event stays an event. A sale with its own dates is an event.
   - Everything else is News: `category` `business` for a place's own offers (a special, a
     deal, a new product or menu item, a pre-order, a contest, a weekly night), `announcement`
     for town news, `campus` for CSB and SJU. A sponsor's post about a school's team or athletes (The
     House sharing CSB's player of the week) is the school's news: its `source_name` is that school's
     athletics place, `CSB Athletic Activities` or `SJU Athletic Activities` (Jesse, 2026-11-10). Give a standing weekly special one item, not one
     per week, and fold many product posts from one place in one check into one item ("new fall
     arrivals").
   - A plain ad is not News: a post that only says come and buy this (a dish, a product, a menu, a
     listing), with no sale, deal, date or happening in it, is dropped. Jesse, 2026-11-08, on The House's
     "Joetown Burger and fries": "ads are fine as long as its a sale or something involved rather than just
     saying come buy this". A new sale or deal, a new product (one the place didn't sell before),
     a seasonal item (Collegeville Orchards' pumpkins and apples in fall: Jesse, "its new and seasonal"), a
     limited-time item or a date to order by is still News; a post being new doesn't count (Jesse: "new
     product or new sale not new post").
   - A post that gives the place's own hours for every week from now on (winter hours, new days, new
     times) also gets one `hours` item beside its News: `{"kind": "hours", "page": "<the flag's page id>",
     "days": {"mon": "Closed", "thu": "4 PM to 9 PM", "sat": "10 AM to 9 PM"}}`, with every day the post
     states, `mon` to `sun`, each written as Google writes hours ("Closed", "12 PM to 9 PM", two ranges with
     a comma). A post giving its whole week writes all seven, "Closed" for each day it leaves out. Open the
     post and its pictures and read the week there, not from the flag's line. `save` puts the week in the
     app on its own and says what changed (Jesse, 2026-11-07; BP app business-hours 02). Hours for one day or a few dates (closing early tonight, a private event, a holiday, a snow day,
     a season's first or last day) are never an `hours` item: the app's hours are a week. Neither are an
     event's times.
   - Drop only: a post with nothing to know or do (a quote, a joke, nostalgia, a thank-you,
     behind-the-scenes, a plain photo); something already over; a look back at old news ("Top Moments of 2026", a year in
     review, a throwback), however new its post (Jesse, 2026-12-28, BP app news 06); a teaser that doesn't say what;
     a place's daily "here's what we've got" list; anything in another town that isn't an event
     and has no tie to St. Joseph (a job at another location); and anything at a business's location in another town,
     events included (Jesse, 2026-10-24: Neighbors' Albertville bar is out of the area); and any post about a private person's health or troubles
     (ADR-020).
   - Other-town News with a tie to St. Joseph is kept, `area` `announced`: news of an area school (any District 742
     school, Tech and Apollo included, or a `nearby-school` in `sources/st-joseph-mn.md`) or of another place that
     file lists, whoever posts it. Jesse, 2026-11-16, on Tech senior Steven Zheng's math award from District 742's
     page: "We show news for all the schools in the area." This rule wins over the drop above.

**Check.** The new Events are hidden until two helpers call them right (`sources/models/morning.md`'s **Check**; BP app
   watch-every-place 92). Run `python3 sources/scripts/event_check.py prepare`; `0 new Events to check` skips to Photos. For each
   `.runs/morning/event-check/batch-N.txt`, start two helpers on your own model, at most 10 at once, each on its own and with
   the same words: "Read `sources/models/event-check.md` and follow it for `.runs/morning/event-check/batch-N.txt`. Answer
   with the JSON lines only." The first's lines go to `.runs/morning/event-check.jsonl`, the second's to
   `.runs/morning/event-check-2.jsonl`; never answer for them. Then run `python3 sources/scripts/event_check.py keep`. A
   failure here is a line, and the Events wait for the next check: go on.

**Photos.** Run `python3 sources/scripts/event_photos.py prepare`. For each
   `.runs/morning/photos/batch-N.txt`, start one helper on your own model, at most 10 at once (Jesse, 2026-11-07:
   Sonnet picks every photo, BP app dig-deeper 08), with:
   "Read `sources/models/event-photo.md` and follow it for `.runs/morning/photos/batch-N.txt`. Answer with
   the JSON lines only." Write their lines to `.runs/morning/event_photos.jsonl`, then run
   `python3 sources/scripts/event_photos.py keep`. Each new Event that isn't a game gets the real photo of
   it a helper picked from its post or its place's other posts, else its own flyer, or none (event-photos 09);
   each new News from a post gets the real photo from its own post that draws the eye most, else its post's own
   flyer, or none (BP app town-feed 53).

**News importance.** The News this check wrote is rated now, not the next morning, so a real alert posted in the evening
   gets its 24 hours first in the Feed (BP app feed-learns 05). Run `python3 sources/scripts/importance.py news-prepare`;
   `0 News to rate` or a `skipped` line skips to Feed judge. For each `.runs/morning/importance/news-batch-N.txt`, start two
   helpers on your own model, at most 10 at once, each on its own and with the same words: "Read
   `sources/models/news-importance.md` and follow it for `.runs/morning/importance/news-batch-N.txt`. Answer with the JSON
   lines only." The first's lines go to `.runs/morning/news-importance.jsonl`, the second's to
   `.runs/morning/news-importance-2.jsonl`; never answer for them. Then run `python3 sources/scripts/importance.py news-keep`.
   A failure here is a line: go on.

**Feed judge.** Two judges read what this check put in the feed beside its own posts, and the Events this morning's
   `[check]` lines named (BP app watch-every-place 52). Run `python3 sources/scripts/feed_judge.py prepare`; `nothing to
   judge` skips to Live News. For each `.runs/morning/feed-judge/batch-N.json`, start two helpers on your own model, at
   most 10 at once, each on its own and with the same words: "Read `sources/models/feed-judge.md` and follow it for
   `.runs/morning/feed-judge/batch-N.json`. Answer with the JSON lines only." The first's lines go to
   `.runs/morning/feed-judge/a.jsonl`, the second's to `b.jsonl` there. What both say is done (Jesse, 2026-11-25); never
   answer for them. Then run `python3 sources/scripts/feed_judge.py keep`. A failure here is a line: go on to Live News.

**Live News.** On the `busy` check only (`weekly` goes on to News squares; the next `busy` one is half an hour later). Every
   News in the app is read again for two things only: what is over, and what is told twice
   (Jesse, 2026-12-28, BP app news 06). Run `python3 sources/scripts/live_news.py prepare`; `nothing to go over` skips to Mark
   it read. Start two helpers on your own model, each on its own and with the same words: "Read
   `sources/models/live-news.md` and follow it for `.runs/morning/live-news/batch.txt`. Answer with the JSON lines only."
   The first's lines go to `.runs/morning/live-news/a.jsonl`, the second's to `b.jsonl` there; never answer for them. What
   both say comes out. Then run `python3 sources/scripts/live_news.py keep`. A failure here is a line: go on to News squares.

**News squares.** Every check ends its News with the picture a texted link shows (BP app share-sheet 04). Run
   `python3 sources/scripts/share_cards.py news`; its line's last number is the News still without one, 0 on a good check.
   A failure here is a line: go on.

**Mark it read.** Only after `morning.py save` has printed its summary, run
   `python3 sources/scripts/social.py done`. It marks this check's Apify runs read, so the next
   one starts after them; runs a check stopped before this line on (a usage limit, a failure)
   are read by the next. Run it once, at the end, and never before the write.

**Answer** with the summary as `save` printed it, the `[event check]` lines and each Event under them that waits, keep's `[photos]` line, the `[importance]` News lines, the `[feed judge]` lines, the `[live news]` lines, the `[share cards]` line, `done`'s lines (the pictures line is what
   reading pictures added to the cost), every `[social] FAILED`, `[social] Events tab lists events` and `[social] Hosts a found Event` line
   from Prepare, any `[helpers]` line (Wait in the turn), then one line per flag you dropped that a neighbour might have wanted, and why. After Prepare's
   `[social] stories:` line, say what each `stories-` page became: the Event or News title it gave (or the one it
   repeats), else left out and why (BP app watch-every-place 25). A
   page Apify says is not available, or returns nothing for, three days in a row sets itself aside
   and is named once in the summary; fixing its address or hiding it in
   `sources/social/st-joseph-mn.json` is the registry job's, with Jesse's yes.
   A `Hosts a found Event` line is a proposed page (watch-every-place 34): it joins the page list when two separate
   agent checks agree it is the own page of a place in or serving the town (the registry job's, after this check).
   The host's page in the app is not this list's: BP app's Town data loop makes it the next night (watch-every-place 73).

## Rules

- Every helper, the Photos ones included, starts and is waited for by `sources/models/morning.md`'s **Wait in the turn** rule,
  and so is a command the cloud moved to the background. Each command has a call of its own.
- Read every line a command prints. When it is long, send it to a file and Read the whole file, never through
  `tail`, `head` or `cut`.
- Pictures are read for their facts only, except the one a Photos helper picks as an Event's or a News's photo:
  it is saved, credited to its place and taken down on request (Jesse, 2026-10-30 and 2026-11-08; ADR-020). No other
  picture is shown, uploaded or kept past this check. `.runs/` goes with the copy.
- Apify's own schedules start every paid run, each task with its own spending cap; the routine
  starts none. A run that failed or is still going is a line in the answer.
- The database is written only by `morning.py save`, `event_check.py keep`, `event_photos.py keep`, `importance.py news-keep`, `feed_judge.py keep`,
  `live_news.py keep` and `share_cards.py news`. SQL by hand stays unused.
- Nothing is committed or pushed; `.runs/` is scratch.
