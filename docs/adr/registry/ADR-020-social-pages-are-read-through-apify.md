# ADR-020 — Social pages are read through Apify, on purpose

**Status:** Accepted
**Amended 2026-10-18 (Jesse):** a place's Facebook **cover photo** is treated like a photo
from its own website: it can be shown as the place's picture before the place says yes,
credited to its page and taken down on request, like every place photo. Its file is
downloaded from Facebook's image server right after the Apify read, under this same
exception. Posts, their photos and their words still wait for the place's yes.
**Amended 2026-10-22 (Jesse, in a grilling session on how often to read social pages):**
- **Budget.** Jesse is on Apify's $19-a-month plan, so "free monthly credit only, never
  upgraded" below no longer holds: the budget is the monthly cap set in Apify, whatever
  `social.py spend` reports. It was the plan's $19; Jesse raised it to $25 on 2026-10-28 and $40 on
  2026-11-03; it reads $46 on 2026-11-29. The plan's $19 of credit stays, and past $39 in a month (the credit
  plus Apify's $20 overage line) Apify charges the card at once: an unpaid charge turned every run off on
  2026-11-16. Scheduled checks run on their own within it. One-off jobs (a Google Maps pass, logo fetches)
  still show their price first, and chats' one-off runs share $5 a month (Jesse, 2026-11-29; BP app CLAUDE.md). Each morning
  report carries one line ("Apify: $X of $Y"), with a heads-up past 3/4 of the cap and at the
  cap, and the 8 AM email says so the morning it first passes either (Jesse, 2026-11-04). There
  is no automatic slowdown; Jesse decides what to change.
- **What a check costs, measured 2026-10-22.** The posts scrapers bill every page they
  check, new posts or not: a page with nothing new still writes a `no_items` or
  `not_available` row, billed as a post. That is about 0.5¢ per Facebook page and 0.23¢ per
  Instagram account per check, so frequency is budgeted per page per check, not per post.
- **Schedule.** A busy list (26 places that post events, town pages included, approved by
  Jesse on 2026-10-22: 24 Facebook pages and 13 Instagram accounts) is checked at noon and
  9pm Chicago time (6pm until Jesse's change on 2026-11-09); every other place on Thursday at 3pm. Both Facebook and Instagram are
  checked where a place has both. Each check asks only for posts since the last one. The
  busy list's Facebook Events tabs are read weekly, and public town groups weekly for tips
  (Events tabs and a town events search widened 2026-11-03, below).
  Estimated $19 a month with real page counts (busy list $9.40, everyone else weekly $8.50,
  Events tabs about $1); a noon check was dropped because it took the total to about $24.
  If the cap is hit early, Jesse rethinks the schedule. Checking every 15 minutes was priced
  at about $590 a month and dropped.
- **Route.** A Claude routine like the 6am job, "Block Party social watch", starts the
  checks and reads them right away (`sources/models/social.md`, `sources/scripts/social.py`):
  each post goes through the morning job's own cheap-model flags, judge and writer, so the
  title, place, merging and trust rules are the same for every source. Not Make.com (weighed
  and skipped, as a second place for the logic that cannot be tested here), and not a
  Supabase function calling the Anthropic API (first approved, then dropped the same day:
  Jesse, "Yes, run the social watch as a routine like the 6am job", because it would have
  rewritten or skipped the writer's rules). The routine reaches Apify with `APIFY_TOKEN` in
  its cloud environment and runs on Jesse's Claude plan.
- **Finding pages.** One Apify Google Maps pass per town, with its contact-details add-on,
  refreshes and fills places' Facebook and Instagram links. The naming rule below (same
  phone or street, or a link to the place's own website) still decides.
- **Hidden pages stay unread.** Pages Facebook shows only to signed-in viewers (bars'
  21+ pages, pages the owner limited, deleted pages behind an old link) come back
  `not_available`. A search of Apify's store found that every tool that reads them signs in
  with a real account's login cookies; the no-login rule stands. These places are reached
  through a refreshed link, their Instagram or website, and are first in line for Meta's
  official connection.
- **Profile pictures.** A place's own Facebook or Instagram profile picture may become its
  logo where it has none, treated like the cover photo above.
- **Keep everything.** From social posts, every item a neighbour could know or do is kept:
  events as Events, and specials, deals, new products, menu items, pre-orders and contests as
  News (category `business`), shown to the people who care rather than dropped (Jesse: "we
  kind of want everything"). Only posts with nothing to know or do, things already over, and
  posts about a private person's health or troubles are dropped (`sources/models/social.md`).
  Still facts in Block Party's words with a link to the post: the post itself waits for the
  place's yes.
**Amended 2026-10-26 (Jesse):** when a post's caption is short or gives no time, the check
reads the words on the post's pictures too: Obbink's Oct 29 trivia night was on its picture
alone, and the caption-only read dropped it as a teaser. The pictures are downloaded from
Meta's image servers at the addresses Apify already returned (no extra Apify cost), read for
their facts like the caption, and deleted with the check's scratch folder: never shown,
uploaded or kept, so "posts, their photos and their words still wait for the place's yes"
stands. Each check reports what the pictures cost on the Claude plan
(`sources/models/social.md`).
**Amended 2026-10-29 (Jesse):** photos in a school team's own Facebook page's posts (rocorihoops,
ROCORI boys' basketball) may show as event photos on that team's event cards, before the team
says yes: credited to the post and taken down on request, like a photo from a place's website.
The page is read through Apify like any other, each photo is picked by eye and saved to Block
Party's storage (BP app `docs/plans/event-photos`). Every other page's posts, their photos and
their words still wait for the place's yes.
**Amended again 2026-10-29 (Jesse, "Yes to all"):** the same holds for a school club's or program's own
page (its theatre, choir, band, dance team, knowledge bowl): its posts' photos may show on its own events'
cards, credited and taken down on request.
**Amended 2026-10-30 (Jesse, "for each event when the event is found or when you bring it to me they
should all have a photo of event", and yes to using a place's own post photos):** every place's posts'
photos may now show as its own Events' photos, before the place says yes: the one real photo a cheap model
picks from the Event's own post, else from the same page's other recent posts, is saved to Block Party's
storage, credited to the place and taken down on request (`sources/scripts/event_photos.py`, BP app
`docs/plans/event-photos` 09). Flyers and pictures with words are never picked. The pictures come from the
Apify runs already made, so this costs no extra Apify reads. A post's words, and every picture not picked,
still wait for the place's yes.
**Amended 2026-11-08 (Jesse, "yes" to a News showing its post's own photo, BP app town-feed 53):** a News
found in a place's post may show one real photo from that post, picked and saved the same way (kind `news`,
credited to the place, taken down on request). Only the post's own pictures, never its place's other posts,
and never a flyer.
**Amended 2026-11-03 (Jesse, "yes to all", after a $1.20 search test):** the watch also searches. Every
Thursday one Apify run searches Facebook's public events for the town ("St. Joseph, Minnesota", at most 50
events, about 1¢ each): the test found 8 upcoming in-town events Block Party lacked for 35¢, hosted by a
band, a parish, a paint-and-sip company and shops it never watched. An event pinned more than 10 km from
town, with no town word in its place, is left out; one hosted only by a private person is dropped by the
judge. The weekly Events tabs now cover the busy list's Facebook pages and the hidden ones (their posts are
hidden, their events are not), and every Facebook page's in the first week of each month: Apify bills a cent
for each tab, empty or not. To pay for it, 13 busy pages that posted twice or less in 23 checks moved to
the Thursday read. Searching Instagram (hashtags, places) found no events and was dropped; Facebook post
and page searches were left off the schedule, since the store's tool for them may sign in on its side.
**Amended 2026-11-08 (Jesse, "yes", after a 20-cent test):** the Thursday search also reads Facebook's own
events page for the town (`events/explore/saint-joseph-minnesota/<Facebook city id>`), the location-based
list: the test's 20 events overlapped the words search on one, and 8 were in-town events Block Party lacked
(a church craft fair, a history talk at Bad Habit, a band at Obbink, two bus tours, a giveaway). Up to 50
events a week from each page, a cent each. Facebook's location filter on a search URL gives a logged-out
reader nothing, so the explore page is the way.
**Amended 2026-11-11 (Jesse, "i agree with all", plus "divide the type of events up so a reading can get a
variety"):** every other page is read once a week, a seventh of them each day at 3pm, not all on Thursday:
the Thursday read brought about 700 posts into the app at once. Each page's day (`day` in the page list) was
set so every day reads a mix of kinds (food, shops, services, health, schools, churches, town pages), and its
Events tab is read on the same day. The weekly routine runs every day at 3:45pm. Apify bills each page read,
a post or none (Facebook half a cent, Instagram a fifth), not each run, so seven small runs cost what one big
one did. Every read now reaches back to an hour before its task's last good read, not a fixed window, so a run
that the monthly cap or Facebook stopped is read up by the next. 23 pages that posted 7 or more times in the
Nov 5 read moved to the busy list (5 of them had hit the 20-post limit, so posts were lost). 11 pages that only
advertise (house listings, cars for sale, national chains' pages) are marked `skip`: never read, but kept on the
list so the monthly accounts check doesn't offer them again. Iman Carrier's two pages were the federal FMCSA's,
not the place's, and left the list; so did the St. Wendel Tamarack Bog's Instagram, the statewide Minnesota DNR
account (its statewide tips showed as the bog's News; Jesse, "i agree"). A weekly page with no new post 4 reads in a row is read in the first week of
each month until it posts.
**Amended 2026-11-15 (Jesse, "yes to all", after a study of every Apify run since Oct 16; BP app watch-every-place
26):** 37% of what the watch paid for were reads that found nothing new, and three changes cost nothing in Events:
- The busy list is read once a day, at 7pm, not at 9:30am and 7pm: 69% of its reads found nothing new. Replayed on
  three weeks of real posts it saves about $4.70 a month and shows 2 more of 131 Events late.
- A Facebook page's Events tab is read weekly only when its page is marked `events` (its tab lists events: 15 pages),
  and every page's in the first week of each quarter, not each month: 178 of 193 tabs never listed an event. A
  quarter's read names each tab with events that isn't marked yet.
- An Event linked to a Facebook event is not read again on a day whose town search returned it last time: 34 of 41
  were paid twice. The "Collegeville, Minnesota" words search is dropped (16 of its 28 events were past and billed
  every week), and Facebook's events page for the town, the cheapest source of new Events (4 cents each), is read on
  Mondays and Saturdays.
**Amended 2026-11-17 (Jesse, "yes to all", after checking the first runs; BP app watch-every-place 26 and 36):**
- Every upcoming Event linked to a Facebook event is read again on both Monday and Saturday, with no skip. Apify bills an
  event once a run however many of the run's pages return it (Nov 16: 103 rows, 103 events), so the 34 of 41 were never
  paid twice, and the skip saved money only when the search stopped returning an Event, the read that matters.
- The "St. Joseph, Minnesota" words search is dropped too: on Nov 16, 36 of its 43 events were past, and it found 4 the
  town's events page didn't, 2 of them out of town. The town's events page is the one search left.
- When Apify turns the account off (Nov 16 to 17: an unpaid invoice), the spend line, the routines and the morning
  report's email line say so and why, and a check reads nothing: for two days the checks had blamed the network secret
  and judged days of old posts again.
**Amended 2026-11-29 (Jesse, "yes", BP app sourcing-costs 02):** the watch reads through cheaper no-login actors from
Apify's store: Facebook posts `alfalfa~facebook-posts-scraper`, Events tabs `alfalfa~facebook-events-scraper`, Instagram
`topapi~instagram-scraper`, stories `memo23~instagram-stories-highlights-scraper`; the photo dig uses the same posts
actors. Each README says it reads signed out, with no account or cookies (the rule above stands for a vendor too). Side by
side on the same pages for $0.18 they matched the paid runs, and they bill nothing for a page with nothing new, so a page
with no row read fine (`social.py` EMPTY_ROWS), and a busy read with no posts at all is reported as a broken actor. The
town's events page stays on `apify~facebook-events-scraper`: the cheaper one gave only its first 12 of 20 events. The old
actors stay named in `social.py` OFFICIAL to switch back.
**Amended 2026-12-28 (Jesse, "yes", BP app news 06), a one-week trial:** every page's posts are read four times a day, at 8am,
noon, 4pm and 8pm. A News had waited 9 hours in the middle, and up to a week on a page read weekly; since the actors above
bill nothing for a page with nothing new, more reads of more pages cost about the same. The weekly read at 3pm keeps the
Events tabs, the town's events page and a try at each page set aside. A page is set aside after three days it can't be read,
not three reads, and the rule for quiet pages (once a month) is gone, `monthly` marks included. Each `busy` check also goes
over every live News for what is over or told twice (`sources/models/live-news.md`). Past $15 a month on Apify, the reads go
back to the 2026-11-15 times.
**Amended 2026-12-30 (Jesse, "yes", BP app sourcing-costs 07):** Monday's read of the town's events page goes to 100
events (it came back full at 50 on Nov 30, Dec 7 and Dec 28); Saturday's stays at 50, so the rise is $2.50 a month at
most. A page's Events tab is read to 25 events, not 10 (the Sisters of Saint Benedict's came back full four weeks running).
**Date:** 2026-10-05
**Decided by:** Jesse, 2026-10-05, in a grilling session on how to use Apify. His reason:
live posts from businesses are Block Party's essential feature, and taking them straight
from the places' own Instagram and Facebook removes the friction of posting twice.
**Makes an exception to:** the ban on getting past a block in
[ADR-012](ADR-012-robots-facts-and-feeds.md) and on impersonating a browser in
[ADR-014](ADR-014-a-403-is-slow-down-not-go-away.md), for Facebook and Instagram only.
Everywhere else both bans stand.
**Relates to:** [ADR-001](ADR-001-daily-routine-and-trust-tiers.md) (trust tiers),
[ADR-008](ADR-008-status-lifecycle-and-who-sets-it.md) (who retires),
[ADR-013](ADR-013-places-and-events-are-separate.md),
[ADR-016](ADR-016-google-finds-another-source-names.md)

## Context

Most St. Joseph places speak through Facebook or Instagram, not a website: of 471 places
verified open on 2026-10-05, 101 have no website at all. Verification needs a recent sign
of life from the place's own channel (ADR-016), and the registry exists to hear what places
announce. Both point at social pages.

Facebook, Instagram and Nextdoor all disallow automated reading. Measured 2026-10-05:
each `robots.txt` has `User-agent: *` / `Disallow: /`, and Facebook's and Instagram's add a
notice that automated collection needs their written permission. Until now the registry
treated that like any other block: search snippets only, never the page.

Apify (connected through Composio) runs scrapers that read those pages anyway, using its
own servers and browser-shaped clients. That is the very thing ADR-012 and ADR-014 forbid.
The alternatives were to keep social pages search-only, which leaves the town's main
channel unread, or to read them narrowly for verification only. Jesse chose broad reading,
because a neighbour-facing app that misses what places post is missing its point.

**Amended 2026-11-14 (Jesse: "read theres cus they post city events and new things downtown it will help us find sources to check"):** a page marked `stories` in the list (JoeTown's Instagram) also has its stories read, once a day with the 7pm busy run, through a no-login story actor (about $3 a month for one account). The accounts its stories tag go on the monthly accounts list at their first tag (BP app watch-every-place 25).

## Decision

**Block Party reads public Facebook and Instagram through Apify**: places' own social
pages, their posts and events, and public town groups. It never logs in. Private groups
are out for now; a logged-in read would hand an account's cookies to Apify and risk that
account, and members posted for members.

**What a place posts is used in two ways.** The facts (an event, a closure, a
cancellation, a temporary closure) are taken from every place. The post itself, photo and
words, is shown as a live post only once that place has said yes. The page's cover photo
is the exception (amended above). A place that says yes
connects through Meta's official connection rather than Apify.

**What neighbours post is a tip, never content.** A town-group post is secondhand
(`squishy` under ADR-001). Block Party keeps the fact and never the person's name, photo
or words, and skips posts about a private person. A tip sends Block Party to check:

- A place closed for good goes on Jesse's retire list with the proof. Nothing changes in
  the app until he retires it (ADR-008 stands).
- An event is shown cancelled as soon as its own channel says so, or when two separate
  people say so.
- A temporary closure follows the same rule as a cancellation, ends on its own date, and
  never changes the place's verdict.

**A social page counts as naming a place** under ADR-016 only when it shows the same phone
or street as the census, or links to the place's own website. A matching name alone is not
enough; the place stays Unknown with a note.

**Apify runs on its free monthly credit only.** The plan is never upgraded. The price is
shown before each run, and any single run over $1 waits for Jesse.

## Consequences

- The no-workaround rule is no longer absolute. Its exception is exactly two sites, and a
  later chat that finds Apify reading Facebook should read this ADR, not undo it.
- Reading social pages can break at any time: Meta changes its pages, Apify actors change
  hands or prices, and an IP gets blocked. A source that stops returning anything has to
  show up as stale (ADR-011), not as a quiet day.
- The free credit bounds the reading. Each post read costs money, so not every place can
  be watched daily. Places that say yes cost nothing, which makes the official connection
  the long-term route and Apify the bridge until then.
- The "say yes" step needs a business screen the app does not have yet, plus a Meta
  developer app and Meta's review. Until it exists, every place gets facts only.
- Private town groups, where most neighbour chatter lives (Happenings of Saint Joseph,
  about 5,600 members, is private), stay unread until a new ADR decides how.
