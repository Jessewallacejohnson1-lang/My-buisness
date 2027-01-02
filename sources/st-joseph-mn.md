---
schema: 1
town: st-joseph-mn
---

<!--
First draft of the St. Joseph registry, 2026-09-22.

Every entry is `status: active` — an agent may not set `active` (ADR-008). Jesse
flips the ones worth watching. Nothing here is fetched until he does.

Each entry also carries a `tier` (ADR-011): `watched` has a URL whose content changes and
is read every run; `listed` just says the place exists and is re-verified quarterly;
`submitted` has no web presence and waits on the owner. Tier decides how promotion works
— `watched` and `submitted` are approved one at a time, `listed` in batches by category
(ADR-010), because a `listed` entry publishes nothing.

This seed set is 10 `watched` to 1 `listed`, which is backwards and only because these
are the thirteen places that were easy to find. Two thirds of St. Joseph has no website
at all, so once discovery runs, `listed` should outnumber `watched` roughly five to one.
If it does not, the registry is still only describing the convenient town (ADR-010).

Every URL below was requested and returned 200 on 2026-09-22 before being written
down. Nothing is guessed. Where a real URL could not be confirmed the entry carries
`url: TODO` instead, which is what keeps this file from scraping a stranger's site
under a local business's name (ADR-007).

No `place_id` on any entry yet: those come from a Google Places lookup, and nothing
else from a Places response may be stored here (ADR-001).

Section headings below are `#` on purpose. The parser matches `^## ` followed by a
yaml fence, so an `#` heading is ignored and a `##` one would be swallowed into the
next entry's name.
-->

# Businesses

## Krewe
```yaml
id: krewe
aka: ["Krewe Restaurant"]
status: active
tier: watched
category: restaurant
added_by: agent:claude
phone: "+13205570083"
sources:
  - url: https://krewemn.com/
    kind: website
    method: fetch
    trust: official
  - url: https://krewemn.com/saint-joseph-krewe-restaurant-events
    kind: website
    method: fetch
    trust: official
  - url: https://krewemn.com/saint-joseph-krewe-restaurant-happy-hours-specials
    kind: website
    method: fetch
    trust: official
  - url: https://www.facebook.com/krewerestaurant/
    kind: facebook
    method: search_snippet
    trust: official
```
Notes: Cajun/Creole, in the 24 North Lofts building on College Ave N. The site is the
menu and hours; day-to-day specials and one-off nights go up on Facebook, which is why
both are listed. Named in the skill's own examples, so treat it as a flagship entry.
Events and specials pages added 2026-10-16: the page picker found them, Jesse said yes.

## The Local Blend
```yaml
id: local-blend
status: active
tier: watched
category: coffee
added_by: agent:claude
phone: "+13203631011"
sources:
  - url: https://thelocalblend.net/
    kind: website
    method: fetch
    trust: official
  - url: https://www.facebook.com/thelocalblend/
    kind: facebook
    method: search_snippet
    trust: official
```
Notes: Coffee shop on Minnesota St. Runs live music Fri/Sat and an open mic Tuesdays,
which is real recurring event content. **Quirk:** the site returns HTTP 406 to a
default curl user-agent and 200 to a browser one. If a run reports 406 here, that is
the user-agent, not an outage.

## Bad Habit Brewing
```yaml
id: bad-habit-brewing
status: active
tier: watched
category: brewery
added_by: agent:claude
phone: "+13202713108"
sources:
  - url: https://www.badhabitbeer.com/events
    kind: website
    method: fetch
    trust: official
at: [45.56557, -94.31863]
venue_at:
  "bad habit": [45.56557, -94.31863]
```
Notes: Taproom on E Minnesota St with a real events calendar page — trivia, live music,
rentals. `https` since 2026-11-24: the site refused it when first listed, and has a valid certificate now.

## Milk & Honey Ciders
```yaml
id: milk-and-honey-ciders
status: active
hours_from: website
tier: watched
category: cidery
added_by: agent:claude
phone: "+13202713111"
sources:
  - url: https://www.milkandhoneyciders.com/events
    kind: website
    method: fetch
    trust: official
at: [45.56048, -94.35205]
venue_at:
  "milk & honey": [45.56048, -94.35205]
```
Notes: Orchard and cidery on County Road 51, outside the downtown core. Hosts its own
event series, so the events page is the right source rather than the homepage. Its hours
come from its own posts: winter hours (Facebook and Instagram, 2026-11-02) close it Monday to
Wednesday, set by hand on 2026-11-06, so `hours_from: website` keeps the monthly Google check
from reopening Tuesday and Wednesday (BP app business-hours 02).

## Jupiter Moon Ice Cream
```yaml
id: jupiter-moon
status: active
tier: watched
category: dessert
added_by: agent:claude
phone: "+13205570141"
sources:
  - url: https://www.jupitermoonicecream.com/events
    kind: website
    method: fetch
    trust: official
```
Notes: Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). Two locations, St. Joseph and St. Cloud — anything pulled from here needs
checking for which one it refers to before it becomes a St. Joe posting. No events page
found; the site is flavors and hours, so this is a low-frequency source.

## Flour & Flower Bakery
```yaml
id: flour-and-flower
aka: ["Flour & Flower"]
status: active
tier: submitted
category: bakery
partner: true
added_by: agent:claude
phone: "+13205570170"
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
at: [45.56555, -94.31766]
venue_at:
  "flour & flower": [45.56555, -94.31766]
```
Notes: Partner bakery. **`url: TODO` on purpose** — no URL was confirmed on 2026-09-22, Not watched: Busy-place research 2026-11-15 (BP app watch-every-place 30) scored it 1 and 3 of 10, both 5 or below: Its pizza-night dates are only in an image the website read cannot see, and its daily Facebook and Instagram already bring every Event.
and a guessed one would point the runner at a stranger's site under the bakery's name
(ADR-007). Confirm the real page (site, or Instagram/Facebook if that is where they
actually post) before this is activated; an active entry may not carry a TODO url.

# School

## Kennedy Community School
```yaml
id: kennedy-community-school
status: active
tier: watched
aka:
  - Kennedy Elementary
  - Kennedy Theater
category: school
added_by: agent:claude
address: "1300 Jade Rd"
phone: "+13203707430"
clubs_page: https://kennedy.isd742.org/activities/athletics
sources:
  - url: https://www.gobound.com/mn/schools/kennedyisd742/calendar/ical
    kind: ical
    method: fetch
    trust: official
    reader: gobound
    game_levels: ["Middle School"]
  - url: https://kennedy.isd742.org/calendar
    kind: website
    method: fetch
    trust: official
    reader: finalsite-calendar
    read_from: firecrawl
    own_calendar: Kennedy Calendar
    # The page shows the district's calendar too: its events are District 742's, not Kennedy's (BP app right-host).
    calendars:
      District Calendar: District 742
    # Under the robots-disallowed /fs/: the school said yes to reading it (Jesse, 2026-11-16).
    descriptions: "https://kennedy.isd742.org/fs/calendar-manager/events.ics?calendar_ids[]=8"
  - url: https://kennedy.isd742.org/kennedy-news
    kind: website
    method: fetch
    trust: official
    reader: finalsite-news
    # The page shows the district's "742 News" board: a story from it is District 742's News, not Kennedy's (BP app news 04).
    boards:
      742-news-st-cloud-area-school-district-742-516: District 742
at: [45.5421, -94.30472]
venue_at:
  "kennedy community school": [45.5421, -94.30472]
  "Stride Academy": [45.51647, -94.20378]
  "stride academy": [45.51647, -94.20378]
  "Atonement Lutheran Church": [45.57254, -94.19237]
  "atonement lutheran": [45.57254, -94.19237]
  "King's Academy": [45.54178, -94.22492]
  "kings academy": [45.54178, -94.22492]
```
Notes: PK-8, part of St. Cloud Area School District 742, and the only K-12 school in
town — so this is the whole "School" category for St. Joe. Calendar and news are split
across two pages and both matter: concerts and conferences land on the calendar, closings
and announcements on the news page. 2026-10-25: its Bound activities calendar is read for plays, concerts and clubs (reader `gobound`; BP app school-activities ticket 05; Jesse: "yes to both", "I agree with your plan").

**Both were `search_snippet` until 2026-10-14**, after the first dry-run on 2026-09-22 came
back `robots.txt disallows` for both URLs. Measured again on 2026-10-14 (ADR-012): robots.txt
disallows `/fs/` (where the iCal and RSS exports live) and the story pages
(`/kennedy-news/kennedy-news-stories/~…`), and allows `/calendar` and `/kennedy-news`, with
`Crawl-delay: 5`. So both are read by `read_events.py` (watch-every-place ticket 10): the
calendar page with `?cal_date=YYYY-MM-01` for this month and next, the news page for titles.
The runner checks robots on every read, so a new refusal stops the read rather than being
worked around (ADR-001). The calendar mixes Kennedy and District 742 events.

2026-12-23 (BP app news 04): Kennedy has no Facebook or Instagram in the social watch's page list. The two filed here until today, `facebook.com/isd742.org` and `instagram.com/schooldistrict742`, are District 742's and moved to its entry: an account is filed under the body that runs it.

## College of Saint Benedict
```yaml
id: csb
aka: ["CSB"]
venues: ["Claire Lynch Hall", "Gorecki Center", "Gorecki Dining and Conference Center", "Haehn Campus Center", "Clemens Fieldhouse", "CSB Stadium", "CSB Mall", "Gorecki 204"]
status: active
tier: watched
category: college
added_by: agent:claude
address: "37 College Ave S"
phone: "+13203635011"
sources:
  - url: https://www.csbsju.edu/calendar/
    kind: website
    method: search_snippet
    trust: official
at: [45.56281, -94.31817]
venue_at:
  "Gorecki Fireside": [45.5604, -94.32176]
  "Claire Lynch Hall": [45.5589, -94.31824]
  "claire lynch": [45.5589, -94.31824]
  "Gorecki Center": [45.5604, -94.32176]
  "gorecki": [45.5604, -94.32176]
  "Haehn Campus Center": [45.55866, -94.31885]
  "o'connell's": [45.55866, -94.31885]
  "haehn campus center": [45.55866, -94.31885]
  "clemens fieldhouse": [45.55866, -94.31885]
  "CSB Stadium": [45.55779, -94.31508]
  "csb stadium": [45.55779, -94.31508]
```
Notes: CSB is IN St. Joseph — it is the largest thing in town and a lot of public
events (Benedicta Arts Center shows, lectures, athletics) are open to neighbours.
**Caveat before activating:** this calendar is the joint CSB+SJU feed, and SJU is in
Collegeville, not St. Joseph. Entries will need filtering by campus or this becomes a
Collegeville event firehose in a St. Joe app.

**`search_snippet`, not `fetch`:** csbsju.edu's robots.txt disallows automated fetching,
confirmed by the 2026-09-22 dry-run.

# City

## City of St. Joseph
```yaml
id: city-of-st-joseph
status: active
tier: watched
category: gov
newsroom: yes
added_by: agent:claude
sources:
  - url: https://www.stjosephmn.gov/common/modules/iCalendar/iCalendar.aspx?catID=25&feed=calendar
    kind: ical
    method: fetch
    trust: official
  - url: https://www.stjosephmn.gov/RSSFeed.aspx?ModID=58&CID=All-calendar.xml
    kind: rss
    method: fetch
    trust: official
  - url: https://www.stjosephmn.gov/common/modules/iCalendar/iCalendar.aspx?catID=14&feed=calendar
    kind: ical
    method: fetch
    trust: official
  - url: https://secure.rec1.com/MN/st-joseph-mn/catalog
    method: api
    trust: official
    reader: rec1
at: [45.56179, -94.31603]
venue_at:
  "Fire Hall": [45.56621, -94.3109]
  "fire hall": [45.56621, -94.3109]
  "Compost site": [45.56469, -94.26668]
  "compost site": [45.56469, -94.26668]
```
Notes: Council meetings, public notices, city-run events like Rocktoberfest.

The Recreation Department page (`/313/Recreation-Department-Events`) forwards to the City's Rec1
registration catalog, where every rec program is listed for sign-up; some never reach the
calendars (Winter Paint and Sip, Pilates, the seniors' trips, a youth league posted late). Its
page is built in the browser, so `read_events.py`'s `rec1` reader reads the JSON the page loads
(Jesse, 2026-10-24).

**This entry was `search_snippet` on `calendar.aspx` until 2026-09-23, on the belief that
stjosephmn.gov disallows robots. It does not** — see ADR-012. Its robots.txt blocks
`/admin`, `/search`, `/map` and `/currentevents`, and nothing else; `calendar.aspx` is
allowed and returns HTTP 200. The page itself is still the wrong source, because the
event list is rendered client-side and the HTML is chrome only, which is exactly the
"near-empty shell" case the runner warns about.

The feeds are the right source and are what CivicEngage publishes for this:
`catID=25` is **Community Events** — the neighbour-facing calendar, 6 events on the day
it was wired. The RSS calendar feed carries Rocktoberfest and the school reunion.
`catID=14` is the City calendar, 175 entries, mostly council and board meetings and
office holidays — real, but civic rather than social, so it is listed last. `catID=24`
exists and is empty; it is deliberately not listed.

Always append "MN" to any web search about this source or the results are St. Joseph,
Missouri (ADR-006).

## Saint John's University
```yaml
id: sju
status: active
tier: watched
category: college
place_type: School / college
added_by: agent:claude
aka: ["SJU", "Saint John's Campus", "Saint John's School of Theology"]
address: 2850 Abbey Plaza
phone: "+13203632011"
venues: ["Sexton Arena", "Clemens Stadium", "Warner Palaestra", "Warner Palaestra Pool", "Great Hall",
  "Alcuin Library", "Learning Commons", "Alcuin Learning Commons", "Saint John's Abbey Arboretum",
  "Outdoor U", "Haws Field", "Stephen B. Humphrey Theater", "New Science Center", "Alice R. Rogers and Target Gallery",
  "Alice R. Rogers and Target Galleries", "SBH Auditorium", "Stephen B. Humphrey Auditorium", "Radio Towers",
  "Gertken Organ Studio", "Emmaus Hall"]
sources:
  - url: https://www.csbsju.edu/outdooru/events/
    kind: website
    method: fetch
    trust: official
  - url: https://www.csbsju.edu/fine-arts/visual-arts/
    kind: website
    method: fetch
    trust: official
at: [45.57967, -94.39362]
venue_at:
  "Quad 264": [45.57967, -94.39362]
  "Alcuin Library": [45.58129, -94.39178]
  "alcuin librar": [45.58129, -94.39178]
  "learning commons": [45.58129, -94.39178]
  "Sexton Arena": [45.58373, -94.39257]
  "Emmaus Hall": [45.5786, -94.39502]
  "sexton arena": [45.58373, -94.39257]
  "New Science Center (Outdoor U)": [45.58147, -94.38988]
  "new science center": [45.58147, -94.38988]
  "outdoor u": [45.58147, -94.38988]
  "abbey arboretum": [45.58147, -94.38988]
  "Great Hall": [45.58008, -94.39325]
  "great hall": [45.58008, -94.39325]
  "Alice R. Rogers and Target Galleries": [45.58085, -94.3968]
  "alice r. rogers": [45.58085, -94.3968]
  "rogers and target galler": [45.58085, -94.3968]
  "Pellegrene Auditorium": [45.5806, -94.39063]
  "Stephen B. Humphrey Theater": [45.5808, -94.39328]
  "stephen b. humphrey": [45.5808, -94.39328]
  "sbh auditorium": [45.5808, -94.39328]
  "Clemens Stadium": [45.58279, -94.39174]
  "clemens stadium": [45.58279, -94.39174]
  "Haws Field": [45.58497, -94.39017]
  "haws field": [45.58497, -94.39017]
  "saint john's campus": [45.57967, -94.39362]
  "sju, collegeville": [45.57967, -94.39362]
  "Donald McNeely Spectrum": [45.58419, -94.39164]
  "mcneely spectrum": [45.58419, -94.39164]
  "Clemens and Alcuin": [45.58129, -94.39178]
```
Notes: Proposed 2026-10-16 so events at SJU's buildings show a Saint John's picture (`venues`). Watched since 2026-11-15: Busy-place research 2026-11-15 (BP app watch-every-place 30) scored it 7 and 8 of 10, both above 5 (Jesse's rule, 2026-11-15: "rank them 1-10 and every above 5 gets added"): Outdoor U's own program page (free, dates in text) is the only source of its programs, which arrived once by hand; 6 spring and winter programs are not in the feed and nothing else reads it each morning.
Its events already arrive through `csbsju-events` and `activities-athletic-sju`; this entry
publishes nothing.
2026-12-29 (BP app no-one-place 03): two venue names, each after two separate checks agreed on its building. "Rogers and Target Gallery", as its own visual arts page writes it, is the Art Center's two galleries, already above. Pellegrene Auditorium is joined to the Peter Engel Science Center (the campus map's 9a): Overture's pin for the auditorium, inside OpenStreetMap's outline of the Science Center.

## Saint John's Abbey
```yaml
id: saint-johns-abbey
status: active
tier: watched
category: church
place_type: Church
added_by: agent:claude
venues: ["Saint John's Abbey Church", "Abbey Church", "Saint John's Pottery Studio", "Liturgical Press"]
address: 2850 Abbey Plaza
phone: "+13203632011"
sources:
  - url: https://saintjohnsabbey.org/
    kind: website
    method: fetch
    trust: official
  - url: https://saintjohnsabbey.org/liturgy-schedule
    kind: website
    method: fetch
    trust: official
    reader: abbey
  - url: https://abbeyguesthouse.org/
    kind: website
    method: fetch
    trust: official
at: [45.58003, -94.39229]
venue_at:
  "saint john's abbey, collegeville": [45.58003, -94.39229]
  "Liturgical Press": [45.57925, -94.39548]
  "liturgical press": [45.57925, -94.39548]
```
Notes: Proposed 2026-10-16 so events at the Abbey show its picture (`venues`). Watched since 2026-11-15: Busy-place research 2026-11-15 (BP app watch-every-place 30) scored it 6 and 7 of 10, both above 5 (Jesse's rule, 2026-11-15: "rank them 1-10 and every above 5 gets added"): The Abbey Guesthouse lists 5 retreats not in the feed but changes only a few times a year; the Abbey's events page adds nothing the portal does not. Its schedule page joined on 2027-01-01 (Jesse, BP app watch-every-place 90: the 10 PM Christmas Eve Mass was missing): the `abbey` reader takes the season's own services from the page each season gets, Christmas's in the site's menu and Holy Week's at /triduum.

## CSB SJU events
```yaml
id: csbsju-events
aka: ["CSB SJU Campus Events"]
status: active
tier: watched
category: college
added_by: agent:claude
sources:
  - url: https://my.csbsju.edu/api/v2/events/unauthenticated/?calendar=2,193,212,224
    method: api
    trust: official
    reader: pathify
  - url: https://www.csbsju.edu/news/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: 2026-11-29: the joint newsroom's feed too (BP app data-audit 02, NW-08): two of its last four stories never reached
the app. robots.txt disallows nothing. The joint calendar of the College of Saint Benedict (St. Joseph) and Saint John's
University (Collegeville), on the campus portal that www.csbsju.edu now links its events to.
The page is built by JavaScript; this is the public JSON it loads (no key; my.csbsju.edu has
no robots file, its robots.txt answers with the portal's own page). Measured 2026-10-14.
The calendars in the url are the public ones (Jesse, 2026-10-14): 2 Campus Events, 165 CSB
Athletics, 166 SJU Athletics, 193 St. Benedict's Monastery, 212 School of Theology, 224
Library. Left out: 174 Academic Calendar, 169 Admission, 168 Alum, 195 Benedictine Institute,
221 CSLE (student life) and 220 Study Abroad. The full list is at
`/api/v2/events/unauthenticated/calendars/`. Home games only; the reader drops away games,
rec-center classes and halftime shows, and shows a repeating event once, at its next date.
2026-12-15 (BP app sourcing-costs 06, Jesse's yes 2026-11-30): 165 CSB Athletics and 166 SJU Athletics are out of the
url; the SIDEARM reader (`activities-athletic-sju`, `-csb`) is the one source of games. Its first two weeks made no
double game card, and each of the 35 games still listed under a portal id is in a SIDEARM feed on the same day, so
its re-read keeps those rows current. The portal's ids aren't SIDEARM's, so its schedule line never calls them off.

## CSB SJU Music
```yaml
id: csbsju-music
aka: ["CSB SJU Music Department"]
status: active
tier: watched
category: college
added_by: agent:claude
sources:
  - url: https://www.csbsju.edu/music/events-new/
    kind: website
    method: fetch
    trust: official
    reader: csbsju-music
```
Notes: Proposed 2026-11-13 (BP app dig-deeper 26). The music department's season page, plain
HTML with no feed; www.csbsju.edu's robots.txt disallows nothing. Its
concerts are not a calendar of their own on the campus portal (12 public calendars, none for
music), so they can't be added to `csbsju-events`' url. Measured 2026-11-13: 8 performances in
the next 90 days, 6 already arrive through `csbsju-events` (Campus Events); new: the Guitar
Ensemble & Studio Concert, Dec 11. The page dates "Faculty Recital: Gyehyun Jung" Dec 8; the
portal, Nov 19.
2026-11-13 (BP app nothing-scheduled 01): read by its own reader (`csbsju-music`), not the models, so it is read
every morning, a newly watched page included, with exact days, and each concert lands on its ensemble's row at the
college whose campus it is at. Only performances on campus (a place ending SJU, CSB or BAC); the Minneapolis and
St. Michael stops are left out, and the past events at the page's foot are never read. The concerts the campus
calendar also lists merge into its Events. The Jung recital: the page was edited on Nov 9 and its block moved
between Dec 6 and Dec 9, while its photo is still named "11_19" and the portal's entry hasn't changed since Oct 14,
so the page's Dec 8 is the newer word; the portal's Nov 19 copy is taken out (`wrong_when`) so the two are one Event.

## CSB SJU Libraries
```yaml
id: csbsju-libraries
status: active
tier: listed
category: college
added_by: agent:claude
sources:
  - url: https://www.csbsju.edu/libraries/
    kind: website
    method: fetch
    trust: official
```
Notes: The app's College page "CSB SJU Libraries" (BP app business-accounts 12, Jesse's yes 2026-12-06). Its events
come through `csbsju-events` (campus calendar 224), so nothing here is read. Website and Instagram found by two
separate agent checks.

## CSB SJU Literary Arts Institute
```yaml
id: csbsju-literary-arts-institute
aka: ["Literary Arts Institute"]
status: active
tier: watched
category: college
added_by: agent:claude
sources:
  - url: https://www.csbsju.edu/literary-arts-institute/upcoming-events/
    kind: website
    method: fetch
    trust: official
    added_by: agent:hunt 2026-12-29
```
Notes: The app's College page "CSB SJU Literary Arts Institute" (BP app backlog 161, Jesse's yes 2026-12-30). Its events page
was found by the Hunt on 2026-12-29 and first sat under `csbsju-events`; it is here since the page. Website and Facebook found
by two separate agent checks; its site links no Instagram of its own, only the colleges'.

## CSB SJU Outdoor U
```yaml
id: csbsju-outdoor-u
aka: ["Saint John's Outdoor University"]
status: active
tier: watched
category: college
added_by: agent:claude
sources:
  - url: https://www.csbsju.edu/outdooru/events/summercamp
    kind: website
    method: fetch
    trust: official
    added_by: agent:hunt 2027-01-01
```
Notes: The app's College page "CSB SJU Outdoor U" (BP app business-accounts 12, Jesse's yes 2026-12-06). Its events
come through `sju` (outdooru/events), so nothing here is read. Links found by two separate agent checks.

## The Central Minnesota Catholic events
```yaml
id: central-minnesota-catholic-events
aka: ["The Central Minnesota Catholic"]
status: active
tier: watched
category: diocese
added_by: agent:claude
sources:
  - url: https://thecentralminnesotacatholic.org/events/?ical=1
    kind: ical
    method: fetch
    trust: squishy
    reader: diocese
```
Notes: Proposed 2026-11-13 (BP app dig-deeper 26). The Diocese of St. Cloud's paper lists parish
events across the diocese (The Events Calendar on WordPress). robots.txt disallows only
`/events/map/` and `/wp-admin/`, Crawl-delay 10. The feed holds the next 30 events (about three
weeks); the site's REST API (`/wp-json/tribe/events/v1/events`) held 51 in the next 90 days, 42
within 20 miles of St. Joseph. Read by `read_events.py`'s `diocese` reader (BP app nothing-scheduled
02): an Event whose `GEO` is within 20 miles of St. Joseph (as `mshsl` and `gobound` keep theirs),
else one whose address names a nearby town (St. Cloud's Toys for Tots days have no GEO); "Virtual"
and online ones out. Not by the title's "— Town": "Our Sacred Universe Story — Little Falls" is at
the Franciscan Welcoming House in St. Cloud. The title loses that ending; the host is who the
description names ("Knights of Columbus hosts breakfast ... St. Joseph Church"), else the paper's
name for the venue, never the paper. A series shows once at its next date, and a drop-off open all
day on weekdays (Toys for Tots) is one Event to its last day. The monastery's retreats it repeats
merge into the monastery's own Events (trust squishy: the official copy stays the Event).
Read 2026-11-13: 11 of the 30 kept, 4 of them the monastery's; 7 new.

## Minnesota 511
```yaml
id: mn-511
status: active
tier: watched
category: gov
newsroom: yes
added_by: agent:claude
sources:
  - url: https://api-511x-mn.carsprogram.org/events/map-features?eventClassifications=closures,workZones
    method: api
    trust: official
    reader: cars511
    around: [45.5647, -94.3183]
    miles: 10
```
Notes: MnDOT's road reports (construction, closures, maintenance) within 10 miles of St.
Joseph (Jesse, 2026-10-14): St. Cloud, Sartell, Waite Park, Avon, Cold Spring, Collegeville.
Road work is News; crashes and other incidents are not, since they clear in hours (Jesse,
2026-11-01), so the address asks for closures and work zones only. 511mn.org is a map app; this
is the feed its map loads, every report in the state in one call (no robots file; 1 MB), and the
reader keeps those on a road inside the box.
511 moved to this map on 2026-10-21; the old GraphQL address (`511mn.org/api/graphql`) has
answered with the map's page since. It carries state and federal highways, rarely county roads. MnDOT's WZDx work-zone
feed (`https://mn.carsprogram.org/carsapi_v1/api/wzdx`, no key, no robots file) answered on
2026-10-14 after timing out in research; it has end dates but terse wording, so 511's own
words are read instead.

## Stearns County
```yaml
id: stearns-county
status: active
tier: watched
category: gov
newsroom: yes
place_type: Government
address: "705 Courthouse Square, St. Cloud, MN 56303"
phone: "+13206563600"
at: [45.561176, -94.162171]  # Overture's point for Stearns County MN Government; the Census geocoder's is 35 m off (two checks, BP app area-news 13)
added_by: agent:claude
sources:
  - url: https://content.civicplus.com/api/content/mn-stearnscounty/
    method: api
    trust: official
    reader: civicplus-hcms
    token_page: https://www.stearnscountymn.gov/
    news_category: 9f78411d-ed77-410c-ba41-975de2699f4d
    event_category: 47839bbc-950e-4018-82f1-bb1c6b5920c1
```
Notes: County news, public notices and events. The county's site (CivicPlus "Evolve") loads
them from CivicPlus's content service, which needs the read-only token every visitor's page
carries as `window.hcmsClientToken` (client `mn-stearnscounty:default`, read scopes only).
Jesse said yes on 2026-10-14; the reader takes it fresh from the home page each run and never
stores it. stearnscountymn.gov's robots.txt asks for `Crawl-delay: 20`; content.civicplus.com
disallows nothing. The old `/rss.aspx` answers 404. Kept: news and notices from the last 7
days, and events only in St. Joseph's ZIP code (most county meetings are in Waite Park and
St. Cloud). 2026-12-23 (BP app news 04): its parks department's Facebook, facebook.com/StearnsCountyParks, is filed here in the social watch's list, moved from `kraemer-lake-wildwood-county-park`; two separate checks agreed the county runs it. 2026-12-30 (BP app area-news 13; Jesse: "yes add to buildlist and merge"): a Place in the app at its Administration Center, so its News show its logo and its name opens its page. Address, phone and links: two separate readers found them on stearnscountymn.gov.

## JoeTown
```yaml
id: joetown
status: active
tier: watched
category: town
added_by: agent:claude
sources:
  - url: https://www.joetown.org/event-calendar
    kind: website
    method: fetch
    trust: official
  - url: https://www.joetown.org/explore
    kind: website
    method: fetch
    trust: official
```
Notes: The town's promotional/community site, separate from the city government one.
`/event-calendar` is the town-wide calendar, as plain text; `/explore` is effectively a business
directory and is the best single place to find businesses this registry is still missing.
`/events` (the menu's link) only holds a calendar block that JavaScript fills in, so a fetch
reads an empty page: it never changed from 2026-10-14 and gave no Event. Its events come
from the `/event-calendar` collection, which no menu links to (the site's sitemap lists it).
The block's data under `/api/` is robots-disallowed. Switched 2026-11-14 (Jesse: "yes").

**Do not confuse this with `joetownmn.com`**, which is a different domain that blocks
robots and must use `search_snippet`. `joetown.org` is a Squarespace site whose robots.txt
lists AI user-agents in the same group as `User-agent: *`, so the standard rules apply
and `fetch` is allowed. Checked 2026-09-22 — re-check if a run ever reports a refusal.

# Nearby high schools

<!--
High school games played within 20 miles of St. Joseph belong in its Town feed (Jesse,
2026-10-14; BP app docs/plans/watch-every-place, ticket 11): St. Joseph has no high school of
its own, so its families follow the teams nearby. These schools are outside the town's ZIP
codes, so they are sources for St. Joseph's feed, not places in it (category `nearby-school`,
which verification skips).

One source covers them all: the Minnesota State High School League's own schedule data,
varsity only. `reader: mshsl` reads the school's page for its sports and their seasons, then
each sport in season, and keeps games at venues within 20 miles (`NEARBY` in
scripts/read_events.py) that one of these schools, a co-op of theirs (`coops`) or another team we read
plays in (Jesse, 2026-12-29, BP app watch-every-place 77). robots.txt (www.mshsl.org) allows `/group/` and `/api/` and asks no
Crawl-delay; measured 2026-10-14 and re-checked by every run. About 100 requests a morning in
the fall. JV and younger teams' schedules are on Bound and Arbiter Live, which both refuse
bots. King's Academy (Waite Park, 4.8 miles) is left out: its own games aren't in the league's
data and its site's schedule page is empty. Research: BP app
docs/plans/watch-every-place/assets/03-high-school-sports.md. Jesse switched all 12 on for the
first live write on 2026-10-15.
-->

## St. John's Prep
```yaml
id: st-johns-prep
status: active
tier: watched
category: nearby-school
place_type: School / college
added_by: agent:claude
aka: ["Saint John's Preparatory School"]
sources:
  - url: https://sjprep.net/events/list/
    kind: website
    method: fetch
    trust: official
    added_by: agent:hunt 2026-12-30
  - url: https://sjprep.net/theatre/
    kind: website
    method: fetch
    trust: official
    added_by: agent:hunt 2026-12-29
  - url: https://www.mshsl.org/group/542/full-schedule
    method: api
    trust: official
    reader: mshsl
    league_id: 542
    team: St. John's Prep
    coops: [River Lakes]
at: [45.57972, -94.38854]
venue_at:
  "john's prep": [45.57972, -94.38854]
```
Notes: Collegeville, 3.6 miles from St. Joseph. "St. John's Prep" is how the league names the team.

## Apollo High School
```yaml
id: apollo-high-school
aka: ["St. Cloud Apollo High School", "Apollo"]
status: active
tier: watched
category: nearby-school
place_type: School / college
added_by: agent:claude
clubs_page: https://apollo.isd742.org/activities/activities-offered-at-apollo
sources:
  - url: https://apollo.isd742.org/calendar
    kind: website
    method: fetch
    trust: official
    reader: finalsite-calendar
    read_from: firecrawl
    own_calendar: Apollo Calendar
    own_calendar_only: true
  - url: https://www.gobound.com/mn/schools/stcloudapollo/calendar/ical
    kind: ical
    method: fetch
    trust: official
    reader: gobound
  - url: https://www.mshsl.org/group/635/full-schedule
    method: api
    trust: official
    reader: mshsl
    league_id: 635
    team: St. Cloud Apollo
    coops: [St. Cloud]
at: [45.57013, -94.21069]
venue_at:
  "apollo high school": [45.57013, -94.21069]
```
Notes: Page added 2026-11-21: Jesse ticked it on the nothing-scheduled walk's list (ADR-022, BP app nothing-scheduled 04); it found the Choir (Nov 23) and Orchestra (Dec 9) concerts Bound doesn't give. Only the Apollo Calendar is read: Tech's entry already reads the District Calendar (no-school days, board meetings). St. Cloud, 5.2 miles from St. Joseph. "St. Cloud Apollo" is how the league names the team. 2026-10-25: its Bound activities calendar is read for plays, concerts and clubs (reader `gobound`; BP app school-activities ticket 05; Jesse: "yes to both", "I agree with your plan").

## Tech High School
```yaml
id: tech-high-school
status: active
tier: watched
category: nearby-school
place_type: School / college
added_by: agent:claude
aka: ["Technical High School", "St. Cloud Tech High School"]
clubs_page: https://docs.google.com/document/d/143nZw_Svj1sBSFWWrjmWuH61ZQfZzM6zO0SQD0ZYF64/export?format=txt
sources:
  - url: https://www.gobound.com/mn/schools/stcloudtech/calendar/ical
    kind: ical
    method: fetch
    trust: official
    reader: gobound
  - url: https://www.mshsl.org/group/537/full-schedule
    method: api
    trust: official
    reader: mshsl
    league_id: 537
    team: St. Cloud Tech
    coops: [St. Cloud]
  - url: https://tech.isd742.org/calendar
    kind: website
    method: fetch
    trust: official
    reader: finalsite-calendar
    read_from: firecrawl
    own_calendar: Tech Calendar
    own_calendar_only: true
at: [45.51045, -94.21169]
venue_at:
  "st. cloud tech high school": [45.51045, -94.21169]
```
Notes: St. Cloud, 6.4 miles from St. Joseph. "St. Cloud Tech" is how the league names the team. 2026-10-25: its Bound activities calendar is read for plays, concerts and clubs (reader `gobound`; BP app school-activities ticket 05; Jesse: "yes to both", "I agree with your plan").
2026-11-13: its own school calendar, read like Kennedy's (BP app nothing-scheduled 01): its choir and band
concerts, dances and spirit weeks are on no other feed. The page shows District 742's calendar beside Tech's;
`own_calendar_only` reads Tech's alone, since Kennedy's calendar already gives the district's board meetings and
No School days. robots.txt allows `/calendar`, disallows `/fs/` (its iCal and RSS), Crawl-delay 5.

## North Junior High
```yaml
id: north-junior-high
aka: ["North Junior High School", "St. Cloud North Junior High"]
status: active
tier: watched
category: nearby-school
place_type: School / college
added_by: agent:claude
sources:
  - url: https://www.gobound.com/mn/schools/northisd742/calendar/ical
    kind: ical
    method: fetch
    trust: official
    reader: gobound
at: [45.57383, -94.19159]
venue_at:
  "north junior high school": [45.57383, -94.19159]
```
Notes: St. Cloud, 6.2 miles from St. Joseph; District 742's junior high (grades 6-8) that feeds Apollo. Added
2026-12-08: its Bound calendar is read for its own games and activities, followers only (no `game_levels`), as other
schools' middle school games are (BP app school-activities 10; Jesse, 2026-12-07, onboarding 63 Check-in 1: "Yes, I
agree" to their own game calendars joining the morning check). The heading stays "North Junior High": the reader makes its team
`north-junior-high` from it. Its Finalsite calendar (concerts, plays) is a later step.

## South Junior High
```yaml
id: south-junior-high
aka: ["South Junior High School", "St. Cloud South Junior High"]
status: active
tier: watched
category: nearby-school
place_type: School / college
added_by: agent:claude
sources:
  - url: https://www.gobound.com/mn/schools/southisd742/calendar/ical
    kind: ical
    method: fetch
    trust: official
    reader: gobound
at: [45.54686, -94.16724]
venue_at:
  "south junior high school": [45.54686, -94.16724]
```
Notes: St. Cloud, 7.4 miles from St. Joseph; District 742's junior high (grades 6-8) that feeds Tech. Added
2026-12-08: its Bound calendar is read for its own games and activities, followers only (no `game_levels`), as other
schools' middle school games are (BP app school-activities 10; Jesse, 2026-12-07, onboarding 63 Check-in 1: "Yes, I
agree" to their own game calendars joining the morning check). The heading stays "South Junior High": the reader makes its team
`south-junior-high` from it. Its Finalsite calendar (concerts, plays) is a later step.

## Cathedral High School
```yaml
id: cathedral-high-school
status: active
tier: watched
category: nearby-school
place_type: School / college
added_by: agent:claude
clubs_page: https://ccsprek12.org/activities-high
sources:
  - url: https://www.gobound.com/mn/schools/stcloudcathedral/calendar/ical
    kind: ical
    method: fetch
    trust: official
    reader: gobound
  - url: https://www.mshsl.org/group/535/full-schedule
    method: api
    trust: official
    reader: mshsl
    league_id: 535
    team: St. Cloud Cathedral
    coops: [St. Cloud]
at: [45.56343, -94.1626]
venue_at:
  "cathedral high school": [45.56343, -94.1626]
  "Holy Angels Performing Arts Center": [45.56357, -94.16217]  # Overture's point; the Census geocoder's for the school's 312 7th Ave N is 71 m off (two checks, watch-every-place 60)
```
Notes: St. Cloud, 7.5 miles from St. Joseph. "St. Cloud Cathedral" is how the league names the team. 2026-10-25: its Bound activities calendar is read for plays, concerts and clubs (reader `gobound`; BP app school-activities ticket 05; Jesse: "yes to both", "I agree with your plan").

## Sartell High School
```yaml
id: sartell-high-school
status: active
tier: watched
category: nearby-school
place_type: School / college
added_by: agent:claude
clubs_page: https://www.isd748.org/activities
sources:
  - url: https://www.gobound.com/mn/schools/sartellhs/calendar/ical
    kind: ical
    method: fetch
    trust: official
    reader: gobound
  - url: https://www.mshsl.org/group/504/full-schedule
    method: api
    trust: official
    reader: mshsl
    league_id: 504
    team: Sartell
at: [45.6609, -94.2254]
venue_at:
  "SMS Performing Arts Center": [45.62844, -94.219]
  "sartell high school": [45.6609, -94.2254]
  "Sartell Middle School": [45.62844, -94.219]
  "sartell middle school": [45.62844, -94.219]
  "Pine Meadow Primary School": [45.62764, -94.2256]
  "pmps": [45.62764, -94.2256]
  "Oak Ridge Early Learning Center": [45.65666, -94.22864]
  "oak ridge early learning center": [45.65666, -94.22864]
```
Notes: Sartell, 8.0 miles from St. Joseph. "Sartell" is how the league names the team. 2026-10-25: its Bound activities calendar is read for plays, concerts and clubs (reader `gobound`; BP app school-activities ticket 05; Jesse: "yes to both", "I agree with your plan"). 2026-12-23 (BP app news 04): Instagram @isd748 is the district's own, not this place's, and is filed under `sartell-st-stephen-schools` in the social watch's list; its posts wear that name. @sartelltheatre stays here.

## ROCORI High School
```yaml
id: rocori-high-school
venues: ["River Lakes Civic Arena, Richmond", "River Lakes Arena, Richmond", "Koronis Civic Arena, Paynesville"]
status: active
tier: watched
category: nearby-school
place_type: School / college
added_by: agent:claude
clubs_page: https://www.rocori.k12.mn.us/activities
sources:
  - url: https://www.gobound.com/mn/schools/rocori/calendar/ical
    kind: ical
    method: fetch
    trust: official
    reader: gobound
  - url: https://www.mshsl.org/group/491/full-schedule
    method: api
    trust: official
    reader: mshsl
    league_id: 491
    team: ROCORI
    coops: [River Lakes]
venue_at:
  "Richmond Elementary": [45.45716, -94.51752]
  "John Clark Elementary": [45.46954, -94.34333]
  "River Lakes Civic Arena": [45.44993, -94.52822]
  "river lakes": [45.44993, -94.52822]
  "Koronis Civic Arena": [45.36528, -94.71031]
at: [45.46426, -94.4285]
```
Notes: Cold Spring, 8.7 miles from St. Joseph. "ROCORI" is how the league names the team. 2026-10-25: its Bound activities calendar is read for plays, concerts and clubs (reader `gobound`; BP app school-activities ticket 05; Jesse: "yes to both", "I agree with your plan"). 2026-10-29: its hockey plays as the River Lakes co-op, at home in Richmond and at Koronis Civic Arena in Paynesville (Jesse); those rinks are its `venues` (BP app event-photos 10). 2026-12-23 (BP app news 04): Instagram @rocoridistrict is the district's own, not this place's, and is filed under `rocori-school-district` in the social watch's list; its posts wear that name. @rocorihighschoolmusical stays here.

## Sauk Rapids-Rice High School
```yaml
id: sauk-rapids-rice-high-school
venues: ["Sauk Rapids-Rice Middle School"]
status: active
tier: watched
category: nearby-school
place_type: School / college
added_by: agent:claude
clubs_page: https://storm.isd47.org/hs-activities-sports
sources:
  - url: https://www.gobound.com/mn/schools/saukrapidsrice/calendar/ical
    kind: ical
    method: fetch
    trust: official
    reader: gobound
  - url: https://www.mshsl.org/group/506/full-schedule
    method: api
    trust: official
    reader: mshsl
    league_id: 506
    team: Sauk Rapids-Rice
    coops: [SRR, Sauk Rapids]
at: [45.60967, -94.12642]
venue_at:
  "sauk rapids-rice high school": [45.60967, -94.12642]
  "Sauk Rapids-Rice Middle School": [45.59261, -94.15154]
```
Notes: Sauk Rapids, 9.8 miles from St. Joseph. "Sauk Rapids-Rice" is how the league names the team. 2026-10-25: its Bound activities calendar is read for plays, concerts and clubs (reader `gobound`; BP app school-activities ticket 05; Jesse: "yes to both", "I agree with your plan"). 2026-12-23 (BP app news 04): Instagram @srrschoolsisd47 is the district's own, not this place's, and is filed under `sauk-rapids-rice-schools` in the social watch's list; its posts wear that name.

## Albany High School
```yaml
id: albany-high-school
status: active
tier: watched
category: nearby-school
place_type: School / college
added_by: agent:claude
aka: ["Albany Area Secondary School"]
sources:
  - url: https://www.mshsl.org/group/8/full-schedule
    method: api
    trust: official
    reader: mshsl
    league_id: 8
    team: Albany
    coops: [River Lakes]
at: [45.63152, -94.56017]
venue_at:
  "albany high school": [45.63152, -94.56017]
```
Notes: Albany, 12.6 miles from St. Joseph. "Albany" is how the league names the team.

## Holdingford High School
```yaml
id: holdingford-high-school
status: active
tier: watched
category: nearby-school
place_type: School / college
address: "900 5th St, Holdingford"
at: [45.73408, -94.46494]  # Overture's point; the Census geocoder's for 900 5th St, Holdingford (the league's address) is 230 m off (two checks, watch-every-place 60)
added_by: agent:claude
sources:
  - url: https://www.mshsl.org/group/246/full-schedule
    method: api
    trust: official
    reader: mshsl
    league_id: 246
    team: Holdingford
```
Notes: Holdingford, 13.7 miles from St. Joseph. "Holdingford" is how the league names the team.

## Kimball Area High School
```yaml
id: kimball-area-high-school
status: active
tier: watched
category: nearby-school
place_type: School / college
added_by: agent:claude
sources:
  - url: https://www.mshsl.org/group/284/full-schedule
    method: api
    trust: official
    reader: mshsl
    league_id: 284
    team: Kimball Area
at: [45.314, -94.30359]
venue_at:
  "kimball area high school": [45.314, -94.30359]
```
Notes: Kimball, 17.4 miles from St. Joseph. "Kimball Area" is how the league names the team.

## Royalton High School
```yaml
id: royalton-high-school
status: active
tier: watched
category: nearby-school
place_type: School / college
added_by: agent:claude
aka: ["Royalton Middle/High School"]
sources:
  - url: https://www.mshsl.org/group/497/full-schedule
    method: api
    trust: official
    reader: mshsl
    league_id: 497
    team: Royalton
```
Notes: Royalton, 18.3 miles from St. Joseph. "Royalton" is how the league names the team.

## Eden Valley-Watkins High School
```yaml
id: eden-valley-watkins-high-school
status: active
tier: watched
category: nearby-school
place_type: School / college
added_by: agent:claude
sources:
  - url: https://www.mshsl.org/group/152/full-schedule
    method: api
    trust: official
    reader: mshsl
    league_id: 152
    team: Eden Valley-Watkins
    coops: [River Lakes, EVW]
at: [45.3251, -94.54466]
venue_at:
  "eden valley-watkins high school": [45.3251, -94.54466]
```
Notes: Eden Valley, 19.8 miles from St. Joseph. "Eden Valley-Watkins" is how the league names the team.

# Vendors and artists

## St. Joseph Farmers' Market
```yaml
id: st-joseph-farmers-market
status: active
tier: watched
category: market
added_by: agent:claude
seasonal: true
sources:
  - url: https://www.stjosephfarmersmarket.com/
    kind: website
    method: fetch
    trust: official
  - url: https://www.stjosephfarmersmarket.com/vendors
    kind: website
    method: fetch
    trust: official
```
Notes: Fridays, roughly May through mid-October, at the Lake Wobegon Trailhead. The
`/vendors` page is the single best list of local makers in town — produce, pottery,
soap, baked goods — so it is both an event source and the lead list for future
vendor/artist entries. **Seasonal:** expect it to go quiet from late October, which is
not breakage; `status: paused` is the right call over winter rather than chasing errors.

## Millstream Arts Festival
```yaml
id: millstream-arts-festival
status: active
tier: watched
category: festival
added_by: agent:claude
seasonal: true
sources:
  - url: https://www.millstreamartsfestival.org/
    kind: website
    method: fetch
    trust: official
```
Notes: Juried outdoor art show in downtown St. Joe, last Sunday in August. One day a
year, but it is the town's biggest arts event and its artist roster is a ready-made
list of regional makers. Site is dormant most of the year — a long run of "unchanged"
is the expected result, not a fault.

## Individual vendors and artists
```yaml
id: individual-vendors
status: active
tier: submitted
category: vendors
added_by: agent:claude
sources:
  - url: TODO
    kind: website
    method: submission
    trust: squishy
```
Notes: **Placeholder, and deliberately a TODO.** Individual makers mostly have no
website — they live on Instagram, inside the farmers' market vendor list, or nowhere
online at all. No URL is recorded because none was confirmed, and inventing one would
point the scraper at a stranger's site under a local artist's name (ADR-007).

The honest path is `method: submission`: artists tell Block Party directly. Work the
`/vendors` page and the Millstream roster above into real named entries as they are
confirmed one at a time. This entry exists to hold the category open, and cannot be
activated as-is — an active entry may not carry a TODO url.


# Discovered places — batch-approved 2026-09-24

<!--
Jesse approved every one of these in a single batch on 2026-09-24: "all are in".
That is the batch promotion ADR-010 allows, and it is safe because every entry here is
`tier: listed` — a pin on the map, nothing fetched, nothing published. An entry only
starts putting words in front of a neighbour when it is promoted to `tier: watched`,
and that crosses the publishing line, so it stays a per-entry decision (ADR-010/011).

Sources: OpenStreetMap, joetown.org/explore, and the St. Joseph Chamber member
directory. Roughly half carry `url: TODO` because the place has no website at all —
that is the town, not a gap in the harvest (ADR-010).
-->

## AMS Tax and Accounting Solutions
```yaml
id: accounting-ams-solutions-tax
aka: ["AMS Tax & Accounting Solutions, PA"]
status: active
tier: listed
category: banking-finance
added_by: agent:discover
phone: "+13205570047"
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## American Burger Bar
```yaml
id: american-bar-burger
status: retired
tier: listed
category: amenity=restaurant
added_by: agent:discover
address: "2010 County Road 75"
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56394, -94.28999. Retired 2026-11-16: closed long ago (Jesse: "American Burger Bar is not a business, they closed many moons ago"); hidden in the app (`places.closed_at`). It had no Apple Maps id, so the morning's Apple check never saw it (BP app watch-every-place 32).

## American Legion Post 328
```yaml
id: 328-american-legion-post
aka: ["St. Joseph American Legion", "John Kuebelbeck American Legion Post 328"]
status: active
tier: watched
added_by: agent:discover
sources:
  - url: https://johnkuebelbeckpost328.org/
    kind: website
    method: fetch
    trust: official
  - url: https://johnkuebelbeckpost328.org/site/eventscalendar
    kind: website
    method: fetch
    trust: official
at: [45.56355, -94.32078]
venue_at:
  "american legion": [45.56355, -94.32078]
```
Notes: Proposed by discovery on 2026-09-24 from www.joetown.org. Website moved 2026-10-19: https://stjoelegion.weebly.com no longer opens; https://johnkuebelbeckpost328.org/ is its site now (place-photos 07, Jesse's yes). Watched since 2026-11-15: Busy-place research 2026-11-15 (BP app watch-every-place 30) scored it 9 and 9 of 10, both above 5 (Jesse's rule, 2026-11-15: "rank them 1-10 and every above 5 gets added"): The Post's own calendar (checked 200 today) lists public 500 card games and bingo, about 8 public items a month plus game parties and drives, none in the feed, free.

## Amy Hedtke State Farm
```yaml
id: amy-farm-hedtke-state
status: active
tier: listed
category: insurance
added_by: agent:discover
phone: "+13204334011"
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Bank Vista
```yaml
id: bank-vista
status: active
tier: listed
category: banking-finance
added_by: agent:discover
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Bello Cucina
```yaml
id: bello-cucina
status: retired
tier: listed
category: amenity=restaurant
added_by: agent:discover
sources:
  - url: http://bellocucina.com/st-joseph/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56496, -94.31764. Unreviewed — tier `listed`, so it publishes nothing until promoted.
Retired 2026-11-01 (Jesse): closed. Its own Facebook said goodbye on 2026-10-24 and Apple Maps marks it Permanently Closed.

## Benedicta Arts Center
```yaml
id: arts-benedicta-center
venues: ["Colman Theater", "Escher Auditorium", "Gorecki Gallery", "Benedict and Dorothy Gorecki Gallery"]
status: active
tier: watched
category: amenity=arts_centre
added_by: agent:discover
phone: "+13203635777"
sources:
  - url: https://www.csbsju.edu/fine-arts/performances/
    kind: website
    method: fetch
    trust: official
at: [45.55921, -94.32159]
venue_at:
  "benedicta arts center": [45.55921, -94.32159]
  "colman theater": [45.55921, -94.32159]
  "escher auditorium": [45.55921, -94.32159]
  "gorecki gallery": [45.55919, -94.32142]
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.55921, -94.32159. Watched since 2026-11-15: Busy-place research 2026-11-15 (BP app watch-every-place 30) scored it 6 and 6 of 10, both above 5 (Jesse's rule, 2026-11-15: "rank them 1-10 and every above 5 gets added"): Fine Arts Programming's own show list caught one 5-night play the campus portal missed; most other shows reach the portal, so about one new item a month, free.
2026-12-29 (BP app no-one-place 03): `venue_at` names the Gorecki Gallery, so a line that ends with the wrong town ("Gorecki Gallery, CSB, Collegeville", from the colleges' shared visual arts page) still lands here: two separate checks agreed the gallery is inside this building, at Saint Ben's in St. Joseph. Its point is Overture's pin for the building, inside OpenStreetMap's outline.

## Bo-Diddley's
```yaml
id: bo-diddleys
status: active
tier: watched
category: amenity=fast_food
added_by: agent:discover
phone: "+13203637200"
sources:
  - url: https://www.bodiddleysdeli.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56522, -94.31836. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Brenny Transportation
```yaml
id: brenny-transportation
status: active
tier: watched
category: transportation-logistics
added_by: agent:discover
phone: "+13203636999"
sources:
  - url: https://brennytransportation.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com, www.joetown.org. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Bruno Press
```yaml
id: bruno-press
status: active
tier: watched
added_by: agent:discover
address: "154 5th Ave SE"
sources:
  - url: https://mcbrunopress.com/workshops-3
    kind: website
    method: fetch
    trust: official
    added_by: agent:hunt 2027-01-01
  - url: https://www.mcbrunopress.com/bpevents
    kind: website
    method: fetch
    trust: official
  - url: https://www.mcbrunopress.com/blog
    kind: website
    method: fetch
    trust: official
at: [45.56265, -94.30934]  # Overture's point; the state's address point is 23 m off, the Census geocoder's 70 m (watch-every-place 88)
```
Notes: Proposed by discovery on 2026-09-24 from www.joetown.org. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). Its address is its own contact page's (154 Southeast 5th Avenue, read 2027-01-01).

## CSB Athletic Activities
```yaml
id: activities-athletic-csb
aka: ["CSB Athletics"]
status: active
tier: watched
added_by: agent:discover
sources:
  - url: https://gobennies.com/calendar.ashx/calendar.ics
    kind: ical
    method: fetch
    trust: official
    reader: sidearm
```
Notes: Proposed by discovery on 2026-09-24 from www.joetown.org. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). 2026-11-30: SIDEARM's calendar feed in place of the home page the model read (BP app sourcing-costs 04): every game's exact time, away games for followers.

## CSB Events and Catering
```yaml
id: catering-csb-events
status: active
tier: listed
added_by: agent:discover
sources:
  - url: https://www.csbsju.edu/csb-events-and-catering/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from www.joetown.org. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Casey's General Store
```yaml
id: caseys-general-store
status: retired
tier: listed
category: amenity=fuel
added_by: agent:discover
address: "421 4th Ave NE"
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Retired 2026-11-08: Jesse, "there's no Casey's in town". OpenStreetMap and Overture both list one at 421 4th Ave NE; they are wrong, so its app page was deleted the same day (migration hide_caseys). Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56680, -94.31022. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007).

## Centennial Park
```yaml
id: centennial-park
status: active
tier: listed
category: leisure=park
added_by: agent:discover
address: "205 Birch St W"
phone: "+13203637201"
at: [45.56699, -94.32363]
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56699, -94.32363. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Central MN Realty
```yaml
id: central-mn-realty
status: active
tier: watched
hours_from: website
added_by: agent:discover
phone: "+13203634363"
sources:
  - url: https://www.centralmnrealty.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from www.joetown.org. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).
2027-01-01: its site says 8:30 to 4:30, Monday to Friday; Google says open 24 hours, so `hours_from: website` keeps the monthly hours read off it (BP app data-audit-2027-01).

## China One
```yaml
id: china-one
status: active
tier: listed
category: amenity=restaurant
added_by: agent:discover
phone: "+13205570388"
sources:
  - url: http://www.saintjosephchinaone.com
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56689, -94.30753. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Christine R Panek CPA
```yaml
id: christine-cpa-panek-r
status: active
tier: listed
category: banking-finance
added_by: agent:discover
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Clemens
```yaml
id: clemens
status: active
tier: listed
category: amenity=cafe
added_by: agent:discover
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56053, -94.32132. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Clemens Library
```yaml
id: clemens-library
aka: ["Clemens and Alcuin Libraries", "Clemens and Alcuin Library", "CSB SJU Libraries"]
status: active
tier: listed
category: amenity=library
inside: csb
added_by: agent:discover
address: "37 College Ave S"
phone: "+13203635611"
sources:
  - url: http://www.csbsju.edu/library
    kind: website
    method: submission
    trust: official
at: [45.56036, -94.32088]
venue_at:
  "clemens library": [45.56036, -94.32088]
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56036, -94.32088. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted. Not watched: Busy-place research 2026-11-15 (BP app watch-every-place 30) scored it 1 and 2 of 10, both 5 or below: Every page it has points to the campus portal's Library calendar and its Instagram, both already read. Inside `csb` since 2026-11-19: the College of Saint Benedict's main library (csbsju.edu/libraries/about); two separate checks agreed (BP app place-pages 09).

## Coborn's
```yaml
id: coborns
aka: ["Coborn's Grocery Store", "Coborn's Pharmacy"]
status: active
tier: listed
category: shop=supermarket
added_by: agent:discover
phone: "+13202711135"
sources:
  - url: https://www.coborns.com/cob-home
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56811, -94.29717. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted. Not watched: Busy-place research 2026-11-15 (BP app watch-every-place 30) scored it 1 and 2 of 10, both 5 or below: No events page on its website; its Facebook already brings its few store events.

## Coborn's Liquor
```yaml
id: coborns-liquor
status: active
tier: listed
category: shop=alcohol
added_by: agent:discover
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56839, -94.29711. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Consumer Directions
```yaml
id: consumer-directions
status: active
tier: watched
added_by: agent:discover
address: "1140 Elm St E Ste A"
phone: "+18664001017"
at: [45.56918, -94.30228]  # Overture's point; the state's address point is 21 m off (two checks, watch-every-place 60)
sources:
  - url: https://consumerdirections.info/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from www.joetown.org. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Daisy A Day
```yaml
id: daisy-day
status: active
tier: listed
category: shop=florist
added_by: agent:discover
phone: "+13203630306"
sources:
  - url: http://www.daisyadayfloral.com
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56824, -94.31916. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Dollar General
```yaml
id: dollar-general
status: active
tier: listed
category: shop=variety_store
added_by: agent:discover
address: "604 Elm Ct E"
phone: "+13204330336"
at: [45.56875, -94.30891]  # Overture's point; the Census geocoder's is 58 m off (two checks, watch-every-place 60)
sources:
  - url: https://www.dollargeneral.com/store-directory/mn/saint-joseph/25416
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56853, -94.30881. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Edward Jones
```yaml
id: edward-jones
status: active
tier: listed
category: office=financial_advisor
added_by: agent:discover
address: "24 W Birch Street"
phone: "+13203630294"
at: [45.56705, -94.3194]  # Overture's point; the Census geocoder's is 52 m off (two checks, watch-every-place 60)
sources:
  - url: https://www.edwardjones.com/us-en/financial-advisor/beau-hanowski?y_source=1_MjU1MTUxOC00ODMtbG9jYXRpb24ud2Vic2l0ZQ%3D%3D
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56705, -94.31936. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Evenson Decker P.A.
```yaml
id: decker-evenson-p
status: active
tier: listed
category: banking-finance
added_by: agent:discover
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Floor to Ceiling
```yaml
id: ceiling-floor-to
status: active
tier: watched
added_by: agent:discover
phone: "+13202711632"
sources:
  - url: https://www.floortoceilingmn.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from www.joetown.org. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Floral Arts Inc.
```yaml
id: arts-floral
status: active
tier: listed
category: arts-entertainment
added_by: agent:discover
phone: "+13203637705"
sources:
  - url: https://floralartsmn.com/?srsltid=AfmBOoq5tXNFg4SB4RQvVAGiwVCr3qyx_jk1bQcqOcP1_G_oD-z7RDIT
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com, www.joetown.org. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Gary's Pizza
```yaml
id: garys-pizza
status: active
tier: listed
category: amenity=fast_food
added_by: agent:discover
phone: "+13203637261"
sources:
  - url: http://www.garyspizza.com/
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56507, -94.31828. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Golden Hour Tanning
```yaml
id: golden-hour-tanning
aka: ["Golden Hour Wellness"]
status: active
tier: watched
category: hospitality-tourism
address: "109 W Ash St, Suite B"
phone: "+17632919719"
at: [45.56567, -94.32055]  # OpenStreetMap's 109 W Ash St; the Census geocoder's is 7 m off (two checks, watch-every-place 60)
added_by: agent:discover
sources:
  - url: https://www.goldenhourwellnessmn.com/blog
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com, www.joetown.org. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Groundsman LLC
```yaml
id: groundsman
status: active
tier: listed
category: construction-contractors
added_by: agent:discover
phone: "+13202457485"
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Hansen & Company Woodworks
```yaml
id: hansen-woodworks
status: active
tier: listed
added_by: agent:discover
phone: "+13203630051"
sources:
  - url: https://hcowoodworks.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from www.joetown.org. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Hedtke Insurance
```yaml
id: hedtke-insurance
status: active
tier: watched
added_by: agent:discover
sources:
  - url: https://www.statefarm.com/agent/us/mn/saint-joseph/amy-hedtke-8jzc2b342al
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from www.joetown.org. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Holiday
```yaml
id: holiday
status: active
tier: listed
category: amenity=fuel
added_by: agent:discover
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56807, -94.31814. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Hometown Title
```yaml
id: hometown-title
status: active
tier: listed
category: home-services
added_by: agent:discover
phone: "+13202711111"
sources:
  - url: http://www.httitle.com/
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Hudson & Co
```yaml
id: hudson
status: active
tier: listed
category: shop=gift
added_by: agent:discover
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56484, -94.31817. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Jolie Olie's Sweet Shoppe
```yaml
id: jolie-olies-shoppe-sweet
status: active
tier: watched
category: shop=bakery
added_by: agent:discover
sources:
  - url: https://jolieolies.com/feed
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56506, -94.31790. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## YOUnique Wellness
```yaml
id: justina-massage
aka: ["Justina Massage"]
status: active
tier: listed
category: shop=massage
added_by: agent:discover
address: "33 W Minnesota St"
phone: "+13204926035"
at: [45.56453, -94.31959]  # Overture's point; the Census geocoder's is 45 m off (two checks, watch-every-place 60)
sources:
  - url: https://youniquewellnessllc.massagetherapy.com/
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56454, -94.31962. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.
2026-12-04: renamed from Justina Massage: its own site and Birdeye say YOUnique Wellness (owner Justina); two agent checks agreed (BP app data-audit 03).

## KPower Yoga
```yaml
id: kpower-yoga
status: active
tier: watched
added_by: agent:discover
phone: "+13207741828"
sources:
  - url: https://kpoweryogastudio.com/feed/
    kind: rss
    method: fetch
    trust: official
  - url: https://kpoweryogastudio.com/events/
    kind: website
    method: fetch
    trust: official
venue_at:
  "KPower Yoga Sartell": [45.63172, -94.22407]
  "kpower yoga, sartell": [45.63172, -94.22407]
```
Notes: Proposed by discovery on 2026-09-24 from www.joetown.org. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Kay's Kitchen
```yaml
id: kays-kitchen
status: active
tier: listed
category: amenity=restaurant
added_by: agent:discover
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
at: [45.56791, -94.31921]
venue_at:
  "kay's kitchen": [45.56791, -94.31921]
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56795, -94.31925. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted. Not watched: Busy-place research 2026-11-15 (BP app watch-every-place 30) scored it 1 and 2 of 10, both 5 or below: No website; its Facebook is already read daily.

## Kensington Bank
```yaml
id: bank-kensington
status: active
tier: listed
category: banking-finance
added_by: agent:discover
phone: "+13204335817"
sources:
  - url: https://www.kensington.bank/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com, www.joetown.org. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Klinefelter Park
```yaml
id: klinefelter-park
status: active
tier: listed
category: leisure=park
added_by: agent:discover
address: "1000 Dale St E"
at: [45.55884, -94.30395]
sources:
  - url: http://www.cityofstjoseph.com/index.aspx?nid=112
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.55721, -94.30302. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Kwik Trip
```yaml
id: kwik-trip
status: active
tier: watched
category: amenity=fuel
added_by: agent:discover
address: "200 2nd Ave NW"
phone: "+13203634951"
at: [45.56691, -94.32188]  # Overture's point; the Census geocoder's is 61 m off (two checks, watch-every-place 60)
sources:
  - url: https://www.kwiktrip.com/savings/daily-deals
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56700, -94.32239. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## La Jam
```yaml
id: jam-la
status: retired
tier: listed
added_by: agent:discover
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from www.joetown.org. Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-10-19 on Jesse's yes: La Jam is a yearly party at La Playette (`la-playette`), an event, not a place (ADR-013). Its page (http://laplayettebar.com/service/calendar/view_event/15996) died with laplayettebar.com's old host (place-photos 07).

## Lee's Ace Hardware
```yaml
id: ace-hardware-lees
status: active
tier: listed
category: shop=hardware
added_by: agent:discover
phone: "+13203634281"
sources:
  - url: http://www.acehardware.com/store-details/07221?utm_source=bing&utm_medium=local&utm_campaign=localmaps&utm_content=07221
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56805, -94.31450. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Little Free Library
```yaml
id: free-library-little
status: active
tier: listed
category: amenity=public_bookcase
added_by: agent:discover
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56497, -94.31715. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Little Saints Academy
```yaml
id: academy-little-saints
status: active
tier: listed
category: education-training
added_by: agent:discover
phone: "+13205570123"
sources:
  - url: http://www.littlesaintsacademy.com/
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Magnifi Financial
```yaml
id: financial-magnifi
status: active
tier: listed
category: amenity=bank
added_by: agent:discover
phone: "+18883308482"
sources:
  - url: https://mymagnifi.org/
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56872, -94.30007. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Mary and Tom Darnall Ampitheater
```yaml
id: ampitheater-darnall-mary-tom
status: active
tier: listed
category: amenity=theatre
added_by: agent:discover
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.55981, -94.32105. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## McDonald's
```yaml
id: mcdonalds
status: active
tier: listed
category: amenity=fast_food
added_by: agent:discover
address: "1180 Elm St E"
phone: "+13203634223"
at: [45.56804, -94.30105]  # Overture's point; the state's address point is 42 m off (two checks, watch-every-place 60)
sources:
  - url: https://www.mcdonalds.com/us/en-us/location/mn/st-joseph/1180-e-elm-street/35317.html
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56805, -94.30118. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Memorial Park
```yaml
id: memorial-park
status: active
tier: listed
category: leisure=park
added_by: agent:discover
address: "28 3rd Ave NW"
phone: "+13203637201"
at: [45.56532, -94.32355]
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56532, -94.32355. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Midcontinent Communications
```yaml
id: communications-midcontinent
status: active
tier: listed
category: it-technology
added_by: agent:discover
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Millstream Park
```yaml
id: millstream-park
status: active
tier: listed
added_by: agent:discover
address: "725 County Rd 75 W"
phone: "+13203637201"
at: [45.57007, -94.32874]
sources:
  - url: https://www.cityofstjoseph.com/Facilities/Facility/Details/6
    kind: website
    method: fetch
    trust: official
venue_only: true
```
Notes: Proposed by discovery on 2026-09-24 from www.joetown.org. Unreviewed — tier `listed`, so it publishes nothing until promoted. Not watched: Busy-place research 2026-11-15 (BP app watch-every-place 30) scored it 1 and 2 of 10, both 5 or below: A City park whose page has hours only; its Events are the City's, already read.

## Minnesota Street Market
```yaml
id: market-minnesota-street
status: active
tier: watched
category: shop=greengrocer
added_by: agent:discover
phone: "+13203637733"
sources:
  - url: https://mnstreetmarket.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm, www.joetown.org. Mapped at 45.56463, -94.31911. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Newsleaders of St. Joseph and Sartell-St. Stephen
```yaml
id: joseph-newsleaders-of-sartell-st-st-step
aka: ["The Newsleaders", "Newsleaders"]
status: active
tier: watched
category: newspaper
newsroom: yes
outlet: yes
added_by: agent:discover
phone: "+13203637741"
sources:
  - url: https://thenewsleaders.com/category/news/st-joseph/feed/
    kind: rss
    method: fetch
    trust: squishy
  - url: https://thenewsleaders.com/feed/
    kind: rss
    method: fetch
    trust: squishy
```
Notes: No address on purpose: 32 First Ave NW is an old office, and its own page gives only PO Box 5054, St. Cloud (two checks, 2026-12-31; watch-every-place 94). Watched since 2026-10-16: one of the old town board curator's sites, kept when it retired
(watch-every-place 07; Jesse, 2026-10-13). The St. Joseph section's feed, read like a page by the
morning job (ADR-022). A newspaper reports on others, so its mentions are secondhand (`squishy`):
an event it alone reports needs a second mention, and the judge writes its own one-line blurb,
never the article's text. Anthropic's WebFetch gets a 403 here; the registry's polite fetcher
reads the feed. Proposed by discovery on 2026-09-24 from stjosephchamber.com. 2026-12-22: Jesse approved reading the whole paper (BP app area-news 01, scored 7): `https://thenewsleaders.com/feed/` (200, the newest 8 stories), read since area-news 02 by the judge's outlet rules: a Sartell or St. Stephen story is Area news, shown at level 4 or 5.

## Nichols WD
```yaml
id: nichols-wd
status: active
tier: listed
category: advertising-marketing
added_by: agent:discover
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Northland Park
```yaml
id: northland-park
status: active
tier: listed
category: leisure=park
added_by: agent:discover
address: "303 Gumtree St E"
at: [45.57285, -94.31153]
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.57285, -94.31153. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## O'Reilly Auto Parts
```yaml
id: auto-oreilly-parts
status: active
tier: watched
category: shop=car_parts
added_by: agent:discover
address: "1160 Elm Street East"
phone: "+13204333010"
at: [45.56892, -94.3011]  # Overture's point; the state's address point is 17 m off (two checks, watch-every-place 60)
sources:
  - url: https://locations.oreillyauto.com/en-us/mn/saintjoseph/autoparts-5771.html
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56874, -94.30113. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Obbink Distilling
```yaml
id: distillery-obbink
aka: ["Obbink Distillery"]
status: active
tier: watched
added_by: agent:discover
sources:
  - url: https://www.obbinkdistilling.com/events-1
    kind: website
    method: fetch
    trust: official
at: [45.56842, -94.31746]
venue_at:
  "obbink": [45.56842, -94.31746]
```
Notes: Proposed by discovery on 2026-09-24 from www.joetown.org. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Ocean Tobacco
```yaml
id: ocean-tobacco
status: active
tier: listed
category: shop=tobacco
added_by: agent:discover
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56799, -94.31383. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Omann Insurance Agency, LLC
```yaml
id: agency-insurance-omann
status: active
tier: listed
category: business-services
added_by: agent:discover
phone: "+13203637233"
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Pavlov Media
```yaml
id: media-pavlov
status: active
tier: listed
category: uncategorized
added_by: agent:discover
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Pierce Agency Inc.
```yaml
id: agency-pierce
status: active
tier: listed
category: insurance
added_by: agent:discover
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Pierce Insurance
```yaml
id: insurance-pierce
status: active
tier: watched
added_by: agent:discover
phone: "+13205579202"
sources:
  - url: https://www.pierceinsurance.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from www.joetown.org. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## River of Life Church
```yaml
id: church-life-of-river
status: active
tier: listed
category: church
added_by: agent:discover
address: "1300 Jade Rd"
phone: "+13203522315"
at: [45.54218, -94.305]  # Overture's point; the Census geocoder's is 273 m off (two checks, watch-every-place 60)
sources:
  - url: https://rlcmn.church/st-joseph
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted. 2026-11-20 (BP app watch-every-place 34): the St. Joseph campus of a church with four campuses, meeting at Kennedy Community School, 1300 Jade Rd, Sundays 10:30 AM. Its own Instagram @stjoechurch ("River of Life - St. Joseph") is read weekly; two separate checks agreed: rlcmn.church/st-joseph links it, and its bio gives the same address. The same page links the campus Facebook page facebook.com/rlcmnstj, not yet on the list (the whole church's riveroflifechurchmn is). 2026-11-23 (BP app community-value 07): its website is rlcmn.church/st-joseph, the campus's own page, which lets readers in; it lists no events. Its Events link forwards to Church Center (rlcmn.churchcenter.com), which keeps AI readers out: not added.

## Rock for Alzheimers
```yaml
id: alzheimers-for-rock
status: active
tier: watched
added_by: agent:discover
sources:
  - url: https://www.rock4alz.com
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from www.joetown.org. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Rodeway Inn
```yaml
id: inn-rodeway
status: active
tier: listed
category: tourism=motel
added_by: agent:discover
sources:
  - url: https://www.choicehotels.com/minnesota/st-cloud/country-inn-suites-hotels
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56464, -94.29214. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## SERVPRO Team Hickman
```yaml
id: hickman-servpro-team
status: active
tier: listed
category: construction-contractors
added_by: agent:discover
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## SJU Athletic Activities
```yaml
id: activities-athletic-sju
aka: ["SJU Athletics"]
status: active
tier: watched
added_by: agent:discover
sources:
  - url: https://gojohnnies.com/calendar.ashx/calendar.ics
    kind: ical
    method: fetch
    trust: official
    reader: sidearm
venue_at:
  "St. Catherine University (Butler Center)": [44.92484, -93.1818]
  "st. catherine university": [44.92484, -93.1818]
```
Notes: Proposed by discovery on 2026-09-24 from www.joetown.org. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). 2026-11-30: SIDEARM's calendar feed in place of the calendar page the model read (BP app sourcing-costs 04).

## Sacred Heart Chapel
```yaml
id: chapel-heart-sacred
status: active
tier: listed
category: amenity=place_of_worship
added_by: agent:discover
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
at: [45.56316, -94.31868]
venue_only: true
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56313, -94.31892. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted. Not watched: Busy-place research 2026-11-15 (BP app watch-every-place 30) scored it 1 and 2 of 10, both 5 or below: The monastery's chapel with no pages of its own; the monastery feeds and campus portal already carry it.

## Saint Joeseph Government Building
```yaml
id: building-government-joeseph-st
status: active
tier: listed
category: office=government
added_by: agent:discover
sources:
  - url: http://www.cityofstjoseph.com
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56179, -94.31603. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Saint Joseph Fire Department
```yaml
id: department-fire-joseph-st
status: active
tier: listed
category: amenity=fire_station
added_by: agent:discover
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56621, -94.31090. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Saint Joseph Meat Market
```yaml
id: joseph-market-meat-st
aka: ["St. Joe Meat Market"]
status: active
tier: watched
category: shop=butcher
added_by: agent:discover
phone: "+13203634913"
sources:
  - url: https://stjosephmeatmarket.com/specials
    kind: website
    method: fetch
    trust: official
at: [45.56518, -94.31989]
venue_at:
  "st. joseph meat market": [45.56518, -94.31989]
```
Notes: Proposed by discovery on 2026-09-24 from osm, www.joetown.org. Mapped at 45.56529, -94.31973. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Saint Joseph Park & Ride
```yaml
id: joseph-park-ride-st
status: active
tier: listed
category: amenity=parking
added_by: agent:discover
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56131, -94.33454. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Saint Joseph Police Department
```yaml
id: department-joseph-police-st
run_by: city-of-st-joseph
status: active
tier: listed
category: amenity=police
added_by: agent:discover
# No address: it sits inside the Government Center, 75 Callaway St E (the City's page), whose entry owns that address; 25 N College Ave was its old home (watch-every-place 60).
at: [45.56173, -94.31605]  # OpenStreetMap's station; the Census geocoder's 75 Callaway St E is 150 m off (two checks, watch-every-place 60)
phone: "+13203638250"
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56173, -94.31605. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Saint Joseph Post Office
```yaml
id: joseph-office-post-st
status: active
tier: watched
category: amenity=post_office
newsroom: yes
added_by: agent:discover
aka: ["United States Postal Service", "US Postal Service"]
sources:
  - url: https://tools.usps.com/locations/details/1380378
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56564, -94.32153. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). 2026-12-23 (BP app news 04; Jesse's yes to the account-owner sweep's picks): Instagram @uspostalservice is the national US Postal Service's account, so its row in the social watch's list is named `US Postal Service` and its posts wear that name. It stays under this entry: the Town's office is the Postal Service's own, and its page in the app already goes by that name. Not read since 2026-12-31 (BP app backlog 142, Jesse's yes): every post there is national ("Find Santa at the Post Office", taken out 2026-12-25), and the St. Joseph office has no account of its own. The row stays on the list with `skip`, so the monthly accounts check never offers it again.

## Sal's Bar and Grill
```yaml
id: bar-grill-sals
aka: ["Sal's Bar & Grill"]
status: active
tier: watched
category: amenity=bar
added_by: agent:discover
phone: "+13203638273"
sources:
  - url: https://salsbarstjoe.com/events/?ical=1
    kind: ical
    method: fetch
    trust: official
  - url: https://salsbarstjoe.com/feed/
    kind: rss
    method: fetch
    trust: official
at: [45.56443, -94.32055]
venue_at:
  "sal's bar": [45.56443, -94.32055]
```
Notes: Proposed by discovery on 2026-09-24 from osm, stjosephchamber.com, www.joetown.org. Mapped at 45.56454, -94.32060. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Sisters of the Order of Saint Benedict
```yaml
id: benedict-of-of-order-sisters-st
aka: ["Saint Benedict's Monastery"]
venues: ["Saint Scholastica Convent"]
status: active
tier: watched
category: nonprofits-charities
added_by: agent:discover
phone: "+13203637100"
sources:
  - url: https://sbm.osb.org/events/list/?ical=1
    kind: ical
    method: fetch
    trust: official
  - url: https://sbm.osb.org/feed/
    kind: rss
    method: fetch
    trust: official
at: [45.56306, -94.31861]
venue_at:
  "Art and Heritage Place": [45.56315, -94.32095]
  "saint benedict's monastery": [45.56306, -94.31861]
  "Saint Scholastica Convent": [45.5385, -94.12902]
  "scholastica convent": [45.5385, -94.12902]
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com, www.joetown.org. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). 2026-11-30: the list feed is read; `/events/?ical=1` had come to give only the day's Event, so five virtual Lenten Wednesdays never came in (BP app watch-every-place 55).

## Speedway
```yaml
id: speedway
status: retired
tier: listed
category: shop=convenience
added_by: agent:discover
address: "27 W Birch St"
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56730, -94.32002. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted. 2026-11-17: retired, hidden in the app (BP app place-pages 06, Jesse's yes): Apple Maps has no Speedway here; GasBuddy reviews say closed; 27 W Birch St listed as a former convenience store.

## St Joseph Off-Sale Liquor
```yaml
id: joseph-liquor-off-sale-st
aka: ["St. Joseph Offsale Liquor"]
status: active
tier: listed
category: shop=alcohol
added_by: agent:discover
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56802, -94.31309. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.
2026-12-04: the Hollander's name is gone from the app's name: the city's 2026-27 licence list says 'St. Joseph Offsale Liquor'; two agent checks agreed (BP app data-audit 03).

## Church of Saint Joseph
```yaml
id: church-jospehs-st
aka: ["St. Joseph Catholic Church", "Saint Joseph Catholic Church", "St. Joseph Parish"]
status: active
tier: watched
category: catholic_church
place_type: "Church"
added_by: agent:discover
address: "12 W Minnesota St"
phone: "+13203637505"
sources:
  - url: https://church-of-st-joseph-470993.churchcenter.com/calendar?view=list
    kind: website
    method: fetch
    trust: official
at: [45.56417, -94.31874]
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56410, -94.31887. Discovery found no URL, and town-verify's row "St. Joseph Catholic Church" (churchstjoseph.org) never matched this name, so it sat `listed` with a TODO; only its Facebook page was read (weekly). churchstjoseph.org now forwards to Benedictine Catholic Communities, the parish group it shares with St John the Baptist; its page is https://www.benedictinecatholiccommunities.org/saint-joseph. Its calendar is on Church Center (Planning Center), built by JavaScript, so it is read through Firecrawl (`run.py` `JS_HOSTS`): Masses, Adoration, groups, choirs, youth nights, socials. The group's own Calendar and Bulletin pages hold only the embed and a bulletin link, so they are not watched. Watched since 2026-11-15 (Jesse: "yes we want it because they host live masses and are connected to many things").
2026-11-15: "St. Joseph Parish" is the diocesan paper's name for it (the Knights of Columbus breakfasts; BP app
nothing-scheduled 02 and 07). A place line ending with another town never lands here (Waite Park has its own St. Joseph parish).

## St. Cloud Area Chamber of Commerce
```yaml
id: area-chamber-cloud-commerce-of-st
status: active
tier: watched
category: business-services
place_type: "Community group"
address: "1411 W St. Germain St, Ste 101, St. Cloud, MN 56301"
aka: [St. Cloud Area Chamber]
at: [45.55668, -94.1691]  # Overture's point; the Census geocoder's for its address is 34 m off (two checks, 2027-01-01)
added_by: agent:discover
sources:
  - url: https://stcloudareachamber.com/programs/professional-leadership-development/lunchtime-learning/
    kind: website
    method: fetch
    trust: official
venues: [Coldspring Conference Room]
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted. Watched since 2027-01-01 (BP app watch-every-place 96; Jesse: "Yes, to all" to reading the St. Cloud and Sartell Chamber pages every morning): in St. Cloud, kept for business Events a newcomer may come to (`judge.md`, Area). The Lunchtime Learning page (open to the public, $35). Not read: the Waite Park Chamber's page (its meetings name no place, "locations vary"; waits for Jesse), the Sauk Rapids page and Business After Hours (members and their guests), and its full calendar at chambermaster.stcloudareachamber.com, which answers 403. Its page is in the app since 2027-01-01 (BP app watch-every-place 99), a Place: it holds its lunches in its own office, and its contact page prints the address.

## St. Joseph Health & Wellness
```yaml
id: health-joseph-st-wellness
status: active
tier: watched
added_by: agent:discover
phone: "+13208287788"
sources:
  - url: https://stjoewellness.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from www.joetown.org. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## St. Joseph Joes
```yaml
id: joes-joseph-st
status: active
tier: watched
category: town-team
added_by: agent:discover
address: "28 3rd Ave NW"
sources:
  - url: https://www.facebook.com/stjosephjoes/?ref=py_c
    kind: website
    method: fetch
    trust: official
  - url: https://www.saintjosephjoes.com/teams/default.asp?u=SAUKVAL-STJOSEPHJOES&s=baseball
    method: fetch
    trust: official
    reader: hometeamsonline
    team: St. Joseph Joes
at: [45.56532, -94.32355]
venue_at:
  "schneider field": [45.56532, -94.32355]
```
Notes: Proposed by discovery on 2026-09-24 from www.joetown.org. The town baseball team (Class B, Sauk Valley League), home at Schneider Field in Memorial Park. Watched for its games since 2026-11-21 (Jesse, BP app school-search 11 and 12: town teams get their own team page); `team` is its row in public.teams. Its fish fry and camps on the same page are not read as games. The address is the City's own for Memorial Park (stjosephmn.gov, read 2027-01-01); the team's site says 33 2nd Ave NW, the park's other side.

## Sartell Area Chamber of Commerce
```yaml
id: sartell-area-chamber-of-commerce
status: active
tier: watched
category: business-services
place_type: "Community group"
phone: "+13202586061"
added_by: agent:claude
aka: [Sartell Chamber]
sources:
  - url: https://www.sartellchamber.com/events
    kind: website
    method: fetch
    trust: official
venue_at:
  "sartell community center": [45.59331, -94.21837]  # Overture's point, inside OpenStreetMap's outline; the Census geocoder's for 850 19th St S is 155 m off (two checks, 2027-01-01)
  "the waters church": [45.63819, -94.22427]  # Overture's point, inside OpenStreetMap's outline; the Census geocoder's for 1227 Pinecone Rd is 235 m off (two checks, 2027-01-01)
```
Notes: Added and watched 2027-01-01 (BP app watch-every-place 96; Jesse: "Yes, to all" to reading the St. Cloud and Sartell Chamber pages every morning). It is in Sartell and kept for the business Events a newcomer may come to (`judge.md`, Area): Coffee Connect is free and open to non-members, and a guest may come to two monthly meetings before joining. Its page gives only a mailing address (P.O. Box 82), so it has none here. The list gives days alone; each Event's own page, linked from it, has the time and place. Not its RSS feed: every link in it goes to sartellchamber.smartcms.site, which doesn't answer (2027-01-01). `/events/search` is disallowed by its robots.txt. Its page is in the app since 2027-01-01 (BP app watch-every-place 99), an Organizer with no photo: its pictures are on chambermaster.blob.core.windows.net, whose robots.txt refuses us.

## Sartell Muskies
```yaml
id: sartell-muskies
status: active
tier: watched
category: town-team
added_by: agent:claude
sources:
  - url: https://www.hometeamsonline.com/teams/default.asp?u=SARTELLMUSKIES&s=baseball
    method: fetch
    trust: official
    reader: hometeamsonline
    team: Sartell Muskies
at: [45.63712, -94.21797]
venue_at:
  "st. cloud orthopedics field": [45.63712, -94.21797]
```
Notes: Town baseball team (Class A), Sartell. BP app school-search 12 (Jesse, 2026-11-21). Home park St. Cloud Orthopedics Field, 920 12th St N, Sartell (map point from OpenStreetMap's address search, 2026-11-21), shared with the Stone Poneys.

## Sartell Stone Poneys
```yaml
id: sartell-stone-poneys
status: active
tier: watched
category: town-team
added_by: agent:claude
sources:
  - url: https://www.hometeamsonline.com/teams/default.asp?u=SARTELLSTONEPONEYS&s=baseball
    method: fetch
    trust: official
    reader: hometeamsonline
    team: Sartell Stone Poneys
at: [45.63712, -94.21797]
```
Notes: Town baseball team (Class A), Sartell. BP app school-search 12 (Jesse, 2026-11-21). Home park St. Cloud Orthopedics Field, shared with the Muskies (its map point is on that entry).

## Sauk Rapids Cyclones
```yaml
id: sauk-rapids-cyclones
status: active
tier: watched
category: town-team
added_by: agent:claude
sources:
  - url: https://www.hometeamsonline.com/teams/default.asp?u=SAUKRAPIDSCYCLONES&s=baseball
    method: fetch
    trust: official
    reader: hometeamsonline
    team: Sauk Rapids Cyclones
at: [45.59147, -94.15181]
venue_at:
  "veterans field- sauk rapids": [45.59147, -94.15181]
```
Notes: Town baseball team (Class B), Sauk Rapids. BP app school-search 12 (Jesse, 2026-11-21). Home park Veterans Field, 1020 1st St S (map point from OpenStreetMap's address search, 2026-11-21).

## Cold Spring Springers
```yaml
id: cold-spring-springers
status: active
tier: watched
category: town-team
added_by: agent:claude
sources:
  - url: https://www.coldspringspringers.com/teams/default.asp?u=CSSPRINGERS&s=baseball
    method: fetch
    trust: official
    reader: hometeamsonline
    team: Cold Spring Springers
at: [45.45456, -94.43522]
venue_at:
  "cold spring baseball park": [45.45456, -94.43522]
```
Notes: Town baseball team (Class B), Cold Spring. BP app school-search 12 (Jesse, 2026-11-21). Home park Cold Spring Baseball Park, 700 1st St S (map point from OpenStreetMap's address search, 2026-11-21).

## St. Cloud Norsemen
```yaml
id: st-cloud-norsemen
status: active
tier: watched
category: town-team
added_by: agent:claude
sources:
  - url: https://tickets.stcloudnorsemen.com/
    method: fetch
    trust: official
    reader: igniter
    team: St. Cloud Norsemen
    venue: Municipal Athletic Complex
    town: St. Cloud
at: [45.57017, -94.22059]
```
Notes: NAHL junior hockey (ages 16 to 21), home at the MAC in St. Cloud (its map point is the MAC's entry). BP app school-search 12 (Jesse, 2026-11-21). Its full schedule is only on GameSheet, whose robots.txt bars AI bots by name, so it is never read; the ticket site lists the home games.

## Granite City Lumberjacks
```yaml
id: granite-city-lumberjacks
status: active
tier: watched
category: town-team
added_by: agent:claude
sources:
  - url: https://www.tix.com/api_ots/onlinesales/events/organization/6478
    method: fetch
    trust: official
    reader: tix
    page: https://www.tix.com/ticket-sales/granitecity/6478  # the page a person opens; the url is its data
    team: Granite City Lumberjacks
    venue: Sports Arena East
    town: Sauk Rapids
at: [45.57638, -94.15631]
venue_at:
  "miller buick gmc rink at sports arena east": [45.57638, -94.15631]
```
Notes: NA3HL junior hockey, home at the Miller Buick GMC Rink, Sports Arena East, Benton County Fairgrounds, Sauk Rapids (map point from OpenStreetMap, 2026-11-21). BP app school-search 12 (Jesse, 2026-11-21). The ticket list is the JSON Tix.com's own page loads (https://www.tix.com/ticket-sales/granitecity/6478); GameSheet is never read. The list may not hold every home game.

## St. Joseph Vet Clinic
```yaml
id: clinic-joseph-st-vet
aka: ["St. Joseph Veterinary Clinic"]
status: active
tier: listed
category: amenity=veterinary
added_by: agent:discover
phone: "+13203637756"
sources:
  - url: http://www.cssjpvets.com
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56492, -94.29403. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Stearns Electric Association
```yaml
id: association-electric-stearns
status: active
tier: listed
category: professional-services
newsroom: yes
added_by: agent:discover
address: "29643 Frontage Rd"
phone: "+18009620655"
at: [45.55165, -94.33514]  # Overture's point; the Census geocoder's is 280 m off (two checks, watch-every-place 60)
sources:
  - url: http://www.stearnselectric.org/
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Stearns History Museum
```yaml
id: history-museum-stearns
status: active
tier: watched
category: nonprofits-charities
home_only: true  # in St. Cloud: only what it holds at St. Joseph's places counts (data-audit 04)
added_by: agent:discover
sources:
  - url: https://stearnshistorymuseum.wildapricot.org/events
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com. The museum is in St. Cloud (235 33rd Ave S) but holds events in St. Joseph: Gingerbread Architecture at the Church of Saint Joseph, Hops and History at Bad Habit Brewing (both in St. Joseph). `home_only`: what it holds in St. Cloud, at its own building (History Heist) or another (Gingerbread at Great River Children's Museum), is outside (Jesse, 2026-12-05). Its event list (Wild Apricot) is plain text. Found through a JoeTown Instagram story; watched since 2026-11-14 (Jesse: "yes").

## Subway
```yaml
id: subway
status: active
tier: watched
category: amenity=fast_food
added_by: agent:discover
address: "217 NW County Rd"
phone: "+13203637777"
at: [45.56811, -94.32049]  # Overture's point; OpenStreetMap's 'Subway' is 0 m off (two checks, watch-every-place 60)
sources:
  - url: https://restaurants.subway.com/united-states/mn/st-joseph/217-nw-county-rd
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56811, -94.32049. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Sunny Mary Meadow
```yaml
id: mary-meadow-sunny
venues: ["The Bloom Room", "Market at the Meadow"]
status: active
tier: watched
added_by: agent:discover
phone: "+15075306677"
sources:
  - url: https://sunnymarymeadow.com/events/
    kind: website
    method: fetch
    trust: official
at: [45.64415, -94.29044]
venue_at:
  "sunny mary meadow": [45.64415, -94.29044]
```
Notes: Proposed by discovery on 2026-09-24 from www.joetown.org. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). The Bloom Room is its event room (its page is sunnymarymeadow.com/bloomroom), so an event there is at Sunny Mary Meadow (smooth-mornings 08). "Market at the Meadow" is its own indoor market, which hosts' posts name as a place: a venue, so their Events are at Sunny Mary Meadow (BP app backlog 66, Jesse 2026-12-21).

## Taco John's
```yaml
id: johns-taco
status: active
tier: listed
category: amenity=fast_food
added_by: agent:discover
address: "211 County Road 75"
phone: "+13205570557"
at: [45.56811, -94.32009]  # Overture's point; the Census geocoder's is 40 m off (two checks, watch-every-place 60)
sources:
  - url: https://locations.tacojohns.com/mn/st-joseph/211-county-rd-75-w/
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56811, -94.32009. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## The Estates Bed & Breakfast
```yaml
id: bed-breakfast-estates
status: active
tier: watched
category: tourism=guest_house
added_by: agent:discover
phone: "+13205570300"
sources:
  - url: https://www.estatesbedandbreakfast.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm, www.joetown.org. Mapped at 45.56510, -94.31650. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## The House
```yaml
id: house
status: retired
tier: listed
address: "13 2nd Ave NW"
at: [45.56413, -94.32193]  # Overture's The House Food and Tap at 13 2nd Ave NW; the Census geocoder's is 23 m off (two checks, watch-every-place 60)
category: amenity=restaurant
added_by: agent:discover
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56414, -94.32192. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted. Not watched: Busy-place research 2026-11-15 (BP app watch-every-place 30) scored it 1 and 2 of 10, both 5 or below: A duplicate of the watched food-house-tap entry; all its pages are already read there. Retired 2026-12-15 (BP app inside-cards 44): one place, so a place line "The House" lands on food-house-tap, the app's Place, through its `aka`.

## The House Food & Tap
```yaml
id: food-house-tap
aka: ["The House Food and Tap", "The House"]
status: active
tier: watched
address: "13 2nd Ave NW"
phone: "+13202713133"
at: [45.56413, -94.32193]  # Overture's point; the Census geocoder's is 23 m off (two checks, watch-every-place 60)
added_by: agent:discover
sources:
  - url: https://www.thehousefoodandtap.com/happenings
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from www.joetown.org. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## The La Playette
```yaml
id: la-playette
status: active
tier: watched
aka: ["The La", "La Playette Bar"]
added_by: agent:discover
phone: "+13203637747"
sources:
  - url: https://laplayette.com/api/trpc/events.list
    page: https://laplayette.com/  # the page a person opens; the url is its data
    kind: website
    method: fetch
    trust: official
at: [45.5652, -94.31805]
```
Notes: Not watched from 2026-10-15: its site sent bots to a Cloudflare check; on 2026-11-15 the polite fetch read its event list. Proposed by discovery on 2026-09-24 from www.joetown.org. Website moved 2026-10-19: http://laplayettebar.com no longer opens; https://laplayette.com/ is its site now (place-photos 07, Jesse's yes). Watched since 2026-11-15: Busy-place research 2026-11-15 (BP app watch-every-place 30) scored it 9 and 9 of 10, both above 5 (Jesse's rule, 2026-11-15: "rank them 1-10 and every above 5 gets added"): The bar's own event list as small JSON (5.8 KB, checked 200 today): 18 items Oct 3 to Nov 28, about 9 a month, 6 upcoming not in the feed, free to read.

## The Middy
```yaml
id: middy
status: active
tier: watched
category: amenity=pub
added_by: agent:discover
sources:
  - url: https://visitstcloud.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm, www.joetown.org. Mapped at 45.56472, -94.31871. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). Its events page (`https://visitstcloud.com/events/`) left the watch 2026-11-29 (Jesse's yes, BP app sourcing-costs 03): a Timely embed the reader never saw (0 Events since Oct 16). The calendar's own feed, no login, is `https://events.timely.fun/api/calendars/54755972/export?format=ics` (2,885 events; on 2026-11-29 its 5 upcoming St. Joseph-area ones were already in the app from CSB SJU Outdoor U): read it when St. Cloud becomes a Town.

## The Wandering Cow
```yaml
id: cow-wandering
status: active
hours_from: website
tier: watched
category: amenity=ice_cream
added_by: agent:discover
phone: "+13209802695"
sources:
  - url: https://wanderingcowmn.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm, www.joetown.org. Mapped at 45.56515, -94.31794. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). Hours come from its own site, wanderingcowmn.com/contact: Google kept its summer hours into fall (Jesse, 2026-10-26).

## Thomsen’s Garden Center
```yaml
id: center-garden-thomsens
status: active
tier: watched
category: agriculture-farming
added_by: agent:discover
phone: "+13203637375"
sources:
  - url: https://www.thomsensgardencenter.com/
    kind: website
    method: fetch
    trust: official
at: [45.55476, -94.4319]
venue_at:
  "thomsens garden center": [45.55476, -94.4319]
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted. Watched since 2026-10-26 for its season and workshops: Jesse's yes to flagging seasonal places' new dates (BP app business-hours).

## Tiremaxx/Mid-State Wholesale Tire
```yaml
id: mid-state-tire-tiremaxx-wholesale
aka: ["TireMaxx Service Centers"]
status: active
tier: listed
category: automotive
added_by: agent:discover
phone: "+13203637246"
sources:
  - url: http://www.tiremaxx.com/
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Trobec’s Bus Service
```yaml
id: bus-service-trobecs
status: active
tier: watched
address: "618 21st Ave NE"
phone: "+13202511202"
at: [45.57096, -94.28781]  # Overture's point; its own ticket page says the bus departs 618 21st Ave NE, St. Joseph, and the state's address points along 21st Ave NE (623 and 943) put 618 148 m off (two checks, watch-every-place 60)
added_by: agent:discover
sources:
  - url: https://www.trobecsbus.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from www.joetown.org. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Uptown Styles Hair Salon
```yaml
id: hair-salon-styles-uptown
aka: ["Uptown Styles"]
status: active
tier: listed
category: shop=hairdresser
added_by: agent:discover
phone: "+13203634535"
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from osm. Mapped at 45.56455, -94.31949. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Urban Oasis
```yaml
id: oasis-urban
status: active
tier: listed
added_by: agent:discover
sources:
  - url: https://www.vrbo.com/4757153?dateless=true
    kind: website
    method: fetch
    trust: official
```
Notes: Not watched (2026-10-15): its page is a Vrbo rental listing that shows a different layout on every load, so it would read as changed every morning with nothing to find. Proposed by discovery on 2026-09-24 from www.joetown.org. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Wacosa
```yaml
id: wacosa
status: active
tier: listed
category: nonprofits-charities
added_by: agent:discover
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Well & Company
```yaml
id: well
status: active
tier: watched
added_by: agent:discover
phone: "+13202881403"
sources:
  - url: https://wellandcomn.com/feed/
    kind: rss
    method: fetch
    trust: official
at: [45.56554, -94.3221]
venue_at:
  "well & company": [45.56554, -94.3221]
```
Notes: Proposed by discovery on 2026-09-24 from www.joetown.org. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## White Peony Boutique
```yaml
id: boutique-peony-white
aka: ["White Peony"]
address: "25 1st Ave NW, Suite 200"
status: active
tier: watched
added_by: agent:discover
sources:
  - url: https://whitepeonyboutique.com/pages/events
    kind: website
    method: fetch
    trust: official
at: [45.56469, -94.32014]
venue_at:
  "white peony": [45.56469, -94.32014]
```
Notes: Proposed by discovery on 2026-09-24 from www.joetown.org. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). Address from its places row (bp_research), 2026-10-29: White Peony is Suite 200 and W|R Home Suite 100 of one building, so an event at "25 First Ave NW" is at both (smooth-mornings 08).

## Williams Dingmann Funeral Homes
```yaml
id: dingmann-funeral-homes-williams
status: active
tier: listed
category: funeral-homes
added_by: agent:discover
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Woodcrest of Country Manor
```yaml
id: country-manor-of-woodcrest
status: active
tier: watched
category: healthcare-medical
added_by: agent:discover
phone: "+13202711200"
sources:
  - url: https://www.woodcrestofcountrymanor.org/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed by discovery on 2026-09-24 from stjosephchamber.com, www.joetown.org. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). 2026-12-23 (BP app news 04): facebook.com/countrymanorcampus and Instagram @countrymanorcampus is Country Manor Campus's own, not this place's, and is filed under `country-manor-campus` in the social watch's list; its posts wear that name.

## W|R Home Company
```yaml
id: home-r-w
aka: ["W|R Home Co.", "WR Home"]
address: "25 1st Ave NW, Ste 100"
phone: "+13205570200"
status: active
tier: watched
added_by: agent:discover
sources:
  - url: https://wrhomecompany.com/pages/events
    kind: website
    method: fetch
    trust: official
at: [45.56486, -94.32]
venue_at:
  "wr home & clothing": [45.56486, -94.32]
```
Notes: Proposed by discovery on 2026-09-24 from www.joetown.org. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). Address from its places row (bp_research), 2026-10-29: Suite 100 of White Peony's building (smooth-mornings 08).

## 24 North: Lofts on College Avenue
```yaml
id: 24-north-lofts-on-college-avenue
status: proposed
tier: listed
category: "historic_site"
place_type: "Business"
address: "24 N College Ave"
at: [45.56557, -94.31801]  # Overture's point; the Census geocoder's is 18 m off (two checks, watch-every-place 60)
phone: "+13202573992"
added_by: agent:town-verify
sources:
  - url: https://gcremn.com/24-north-lofts/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.94). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website moved 2026-10-19: https://www.svngcre.com/apartments/24-north-lofts no longer opens; https://gcremn.com/24-north-lofts/ is its site now (place-photos 07, Jesse's yes).

## 2nd Avenue Cuts
```yaml
id: 2nd-avenue-cuts
status: active
tier: watched
place_type: "Business"
address: "17 2nd Ave NW"
at: [45.5644, -94.32215]  # Overture's point; the Census geocoder's is 25 m off (two checks, watch-every-place 60)
phone: "3207611089"
aka: ["Danzl's Barber Shop"]
added_by: agent:town-verify
sources:
  - url: http://www.2ndavecuts.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## 7 Hills Staurolites
```yaml
id: 7-hills-staurolites
status: retired
tier: listed
category: "hardware_home_and_garden_store"
place_type: "Business"
address: "115 9th Ave SE"
phone: "+17632600737"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: 7 Hills Jewelry Company LLC was filed July 2025 and is active at this exact address; also in recent Overture map data.. Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-11-16: no sign of life: not on Apple Maps or Google, nothing on the web. Hidden in the app (`places.closed_at`) on Jesse's yes; one check only (BP app watch-every-place 32).

## Adam McArthur Agency LLC
```yaml
id: adam-mcarthur-agency
status: active
tier: watched
category: "financial_service"
place_type: "Business"
address: "15 E Minnesota St Ste 105A"
at: [45.56501, -94.31719]  # Overture's point; the Census geocoder's is 34 m off (two checks, watch-every-place 60)
phone: "+13202519144"
aka: ["Adam McArthur Agency LLC American Family Insurance"]
added_by: agent:town-verify
sources:
  - url: https://www.amfam.com/resources/articles
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Adara Home Health
```yaml
id: adara-home-health
status: active
tier: watched
category: "medical_service"
place_type: "Business"
address: "710 County Road 75 E Suite 104"
at: [45.56685, -94.30811]  # Overture's point; the state's address point is 120 m off (two checks, watch-every-place 60)
phone: "+13202551882"
added_by: agent:town-verify
sources:
  - url: https://adarahomehealth.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.66). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Alderink Custom Landscaping
```yaml
id: alderink-custom-landscaping
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.youryardmn.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed. Named by its own website, http://www.youryardmn.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## All Occasion Floral and Gifts
```yaml
id: all-occasion-floral-gifts
status: active
tier: watched
category: "flowers_and_gifts_store"
place_type: "Business"
address: "38 E Birch St"
at: [45.56739, -94.31691]  # Overture's point; the Census geocoder's is 89 m off (two checks, watch-every-place 60)
phone: "3202532298"
aka: ["All Occasion Floral and Gifts featuring DJ's Flower Bar & Tea", "All Occasion Floral & Gifts"]
added_by: agent:town-verify
sources:
  - url: https://www.saukrapidsflorist.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Amcon Block & Precast
```yaml
id: amcon-block-precast
status: retired
tier: listed
category: "hardware_home_and_garden_store"
place_type: "Business"
address: "8644 Ridgewood Rd"
at: [45.56881, -94.28721]  # Overture's point; the state's address point is 234 m off (two checks, watch-every-place 60)
phone: "+13203630905"
added_by: agent:town-verify
sources:
  - url: http://www.amconblock.com
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Overture lists it open (confidence 0.66). Unreviewed — tier `listed`, so it publishes nothing until promoted.
Retired 2026-12-04: TCC Materials' St. Joseph yard: TCC's own St. Joseph page gives Amcon's 8644 Ridgewood Rd and phone (Amcon sold to Cemstone/TCC in 2016). Its name is tcc-materials' aka (two agent checks agreed; BP app data-audit 03).

## American Manufacturing Co Group
```yaml
id: american-manufacturing-group
status: active
tier: watched
category: "technical_service"
place_type: "Business"
address: "736 19th Ave NE"
at: [45.5733, -94.29171]  # Overture's point; the Census geocoder's is 55 m off (two checks, watch-every-place 60)
phone: "13203637273"
aka: ["American Manufacturing Inc"]
added_by: agent:town-verify
sources:
  - url: https://www.american-manufacturing.com/company/news
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 9 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## American Technology Group
```yaml
id: american-technology-group
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://americantechnologygroup.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Named by its own website, https://americantechnologygroup.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## AMI
```yaml
id: ami
status: active
tier: watched
place_type: "Business"
address: "30865 Kohler Court"
at: [45.57256, -94.275]  # Overture's point; the Census geocoder's is 172 m off (two checks, watch-every-place 60)
phone: "(320) 363-4650"
added_by: agent:town-verify
sources:
  - url: https://amiauction.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. Verified 2026-10-02: Live site amiauction.com shows the St. Joseph address and RV inventory photos dated 2025-2026.. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Ami Auction
```yaml
id: ami-auction
status: proposed
tier: listed
category: "specialty_store"
place_type: "Business"
address: "30865 Kohler Ct"
at: [45.57256, -94.275]  # Overture's point; the Census geocoder's is 172 m off (two checks, watch-every-place 60)
phone: "13203634650"
added_by: agent:town-verify
sources:
  - url: https://www.amiauction.com
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Amplified Electric
```yaml
id: amplified-electric
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.amplified-electric.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Named by its own website, https://www.amplified-electric.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Ams Electric, Inc.
```yaml
id: ams-electric
status: proposed
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: MapQuest lists Ams Electric Inc at the same County Road 51 address; no closure sign found.. Named by MapQuest listing (Ams Electric Inc, 14317 County Road 51, Saint Joseph, phone 320-290-1792) (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Amy Johnson Realty
```yaml
id: amy-johnson-realty
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://amyjohnsonrealty.com/f.atom
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed. Named by its own website, https://amyjohnsonrealty.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Haga Kommer
```yaml
id: anfinson-thompson-pa
status: active
tier: watched
category: "financial_service"
place_type: "Business"
address: "710 County Road 75 E  Ste 102"
at: [45.56708, -94.30802]  # Overture's point; the state's address point is 118 m off (two checks, watch-every-place 60)
phone: "13204412989"
aka: ["Anfinson Thompson & Company, Pa", "Anfinson Thompson & Company"]
added_by: agent:town-verify
sources:
  - url: https://www.hagakommer.com/st-joseph-office
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-02: Firm's live website lists the St. Joseph office with staff and current phone.. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).
2027-01-01: renamed from Anfinson Thompson & Company: its own address forwards to hagakommer.com, whose St. Joseph page has the same suite and phone; two checks agreed (BP app data-audit-2027-01).

## Angela Larcom Counseling
```yaml
id: angela-larcom-counseling
status: active
tier: watched
category: "behavioral_or_mental_health_clinic"
place_type: "Business"
address: "1511 E Minnesota St"
at: [45.56602, -94.29697]  # Overture's point; the Census geocoder's is 24 m off (two checks, watch-every-place 60)
phone: "+13202603471"
hours_from: website
added_by: agent:town-verify
sources:
  - url: https://www.angelalarcomcounseling.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Closed · Opens 8 AM Mon). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).
2027-01-01: its site says Monday 8 to 8, Tuesday 8 to 5, Wednesday 8 to 4, Thursday 8 to 3; Google differs on three days, so `hours_from: website` keeps the monthly hours read off it (BP app data-audit-2027-01).

## Angel's Touch Massage
```yaml
id: angels-touch-massage
status: active
tier: watched
category: "wellness_service"
place_type: "Business"
address: "1511 E Minnesota St"
at: [45.56602, -94.29698]  # Overture's point; the Census geocoder's is 23 m off (two checks, watch-every-place 60)
phone: "+13203637460"
added_by: agent:town-verify
sources:
  - url: https://www.angelstouchmassagemn.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 4 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Anne Renee Bridal Co.
```yaml
id: anne-renee-bridal
status: proposed
tier: listed
category: "fashion_and_apparel_store"
place_type: "Business"
address: "33 1st Ave NW"
at: [45.5654, -94.32048]  # Overture's point; the Census geocoder's is 48 m off (two checks, watch-every-place 60)
phone: "+13205570034"
added_by: agent:town-verify
sources:
  - url: https://linktr.ee/annereneebridalco
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Annette Auer Massage
```yaml
id: annette-auer-massage
status: proposed
tier: listed
category: "wellness_service"
place_type: "Business"
phone: "+13204930375"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Google listing still open (Sept 2026 snapshot, newest review Jan 2024) and her LinkedIn, crawled Sept 2026, shows her as current owner at 1511 E Minnesota St; soft evidence, no 2025-26 review.. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Arlington Place of St Joseph
```yaml
id: arlington-place-of-st-joseph
status: active
tier: watched
category: "senior_living_facility"
place_type: "Business"
address: "21 16th Ave SE"
at: [45.56515, -94.2965]  # Overture's point; the Census geocoder's is 49 m off (two checks, watch-every-place 60)
phone: "+13203631313"
aka: ["Arlington Place Assisted Living"]
added_by: agent:town-verify
sources:
  - url: https://www.legacycarehome.com/blog-list
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open 24 hours). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Armor Animal Health
```yaml
id: armor-animal-health
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.armoranimalhealth.com/blog.html
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed. Named by its own website, https://www.armoranimalhealth.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Artisan Renovation & Design
```yaml
id: artisan-renovation-design
status: active
tier: watched
category: "building_or_construction_service"
place_type: "Business"
address: "34788 95th Ave"
phone: "+13202491005"
added_by: agent:town-verify
sources:
  - url: https://www.artisanrd.com/blog-feed.xml
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Artistic Stone & Concrete
```yaml
id: artistic-stone-concrete
status: retired
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Named by its own website, http://www.artisticstoneandconcrete.com/contact/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). Retired 2026-10-19 on Jesse's yes: the same place as `w-gohman-construction`: W. Gohman Construction bought it in 2013 and it shares Gohman's address (815 County Road 75). Its site (https://www.artisticstoneandconcrete.com/contact) was taken over by a gambling page (place-photos 07).

## Asphalt Surface Technologies Corp
```yaml
id: asphalt-surface-technologies
status: retired
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.astechmn.com/contact
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 4:30 AM Sat). Named by its own website, https://www.astechmn.com/contact (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). Retired 2026-10-17 on Jesse's yes: the same place as `astech` (ASTECH is Asphalt Surface Technologies: same address, phone and website); its name is in that entry's aka.

## Astech Corp
```yaml
id: astech
status: active
hours_from: website
tier: watched
category: "b2b_service"
place_type: "Business"
address: "8348 Ridgewood Rd"
at: [45.56824, -94.28166]  # Overture's point; the state's address point is 196 m off (two checks, watch-every-place 60)
phone: "3203638500"
aka: ["Asphalt Surface Technologies Corp"]
added_by: agent:town-verify
sources:
  - url: https://www.astechmn.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Overture lists it open (confidence 0.85). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).
2027-01-01: its site says 8 to 4:30, Monday to Friday; Google's list says 4:30 AM, so `hours_from: website` keeps the monthly
hours read off it (BP app data-audit-2027-01 03).

## Audio Video Extremes
```yaml
id: audio-video-extremes
status: active
tier: watched
category: "electronics_store"
place_type: "Business"
address: "718 19th Ave NE"
at: [45.57236, -94.29186]  # Overture's point; the Census geocoder's is 84 m off (two checks, watch-every-place 60)
phone: "+13202175877"
added_by: agent:town-verify
sources:
  - url: https://www.audiovideoextremes.com/blog
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Auto Body 2000
```yaml
id: auto-body-2000
status: proposed
tier: listed
category: "automotive_service"
place_type: "Business"
address: "611 19th Ave NE"
at: [45.5704, -94.29289]  # Overture's point; the Census geocoder's is 113 m off (two checks, watch-every-place 60)
phone: "+13203631116"
aka: ["Autobody 2000 Inc"]
added_by: agent:town-verify
sources:
  - url: https://ab2k.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5:30 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website moved 2026-10-19: http://autobody2011161494-422835.hibustudio.com/ no longer opens; https://ab2k.com/ is its site now (place-photos 07, Jesse's yes).

## Auto Color & Industrial Supply
```yaml
id: auto-color-industrial-supply
status: retired
tier: listed
category: "vehicle_parts_store"
place_type: "Business"
address: "718 19th Ave NE"
phone: "3203631055"
aka: ["Autocolor & Bumper Supply"]
added_by: agent:town-verify
sources:
  - url: http://www.autocolor.cc/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Overture lists it open (confidence 0.92). Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-11-01: Google Maps says permanently closed (the monthly accounts check); Jesse approved that list ("give approval").

## Avon Ag-Lime
```yaml
id: avon-ag-lime
status: retired
tier: listed
place_type: "Business"
address: "13266 Collegeville Road"
at: [45.59905, -94.38324]  # the Census geocoder's point; the state's address point is 100 m off (two checks, watch-every-place 60)
phone: "(320) 363-7915"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. Verified 2026-10-02: MN SOS assumed name 'Avon Ag Lime' (Huls Bros Trucking) active, renewed 4/29/2026 at this address; old avonaglime.com domain no longer resolves.. Unreviewed — tier `listed`, so it publishes nothing until promoted. Website dropped 2026-10-19: http://www.avonaglime.com no longer exists (no DNS record). The place stays (place-photos 07, Jesse's yes). Retired 2026-12-10 on Jesse's yes (BP app thin-places 04, town-verify): the same business as Huls Bros Trucking (its state assumed name, same address and phone): its names are that entry's aka. Hidden in the app (migration 20261210135446).

## Baldwin Supply Company - St Cloud
```yaml
id: baldwin-supply-st-cloud
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.baldwinsupply.com/blog/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Named by its own website, http://www.baldwinsupply.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## The Barn
```yaml
id: barn
status: retired
tier: listed
category: "farm"
place_type: "Business"
address: "30233 Lilac Rd"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Overture lists it open (confidence 0.54). Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-11-16: no sign of life: not on Apple Maps or Google, the address isn't on property sites. Hidden in the app (`places.closed_at`) on Jesse's yes; one check only (BP app watch-every-place 32).

## Barrett’s Music
```yaml
id: barretts-music
status: retired
tier: listed
category: "books_music_and_video_store"
place_type: "Business"
address: "708 Elm St E"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.75). Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-10-19 on Jesse's yes: closed its storefront on 2022-11-02 (the owners' Facebook post, mirrored by globuya.com). Its site (https://barrettsmusic.com) has no address (place-photos 07).

## BDH Service & Performance Inc.
```yaml
id: bdh-service-performance
status: active
tier: watched
category: "professional_service"
place_type: "Business"
address: "7402 Ridgewood Rd"
at: [45.56541, -94.26338]  # Overture's point; the state's address point is 82 m off (two checks, watch-every-place 60)
phone: "+13204920545"
added_by: agent:town-verify
sources:
  - url: https://www.bdhservice.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Bee Line Auto & Sport
```yaml
id: bee-line-auto-sport
status: active
tier: watched
category: "auto_dealer"
place_type: "Business"
address: "8805 Ridgewood Ct"
at: [45.56571, -94.29045]  # Overture's point; the state's address point is 35 m off (two checks, watch-every-place 60)
phone: "+13203631270"
aka: ["Bee Line Service Center", "Bee Line Yamaha Super Store"]
added_by: agent:town-verify
sources:
  - url: https://www.beelineautoandsport.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Best-Way Fabricating
```yaml
id: best-way-fabricating
status: proposed
tier: listed
category: "supplier_or_distributor"
place_type: "Business"
address: "710 15th Avenue"
phone: "3203634600"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Google Maps lists it, not closed (Closed · Opens 6 AM Mon). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Better Design Enterprises LLC
```yaml
id: better-design-enterprises
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.latchblocker.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Named by its own website, http://www.latchblocker.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Beumer Outdoors
```yaml
id: beumer-outdoors
status: retired
tier: listed
place_type: "Business"
address: "15517 Fruit Farm Road"
phone: "(320) 356-2252"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: BBB profile shows it active with no closure; same Beumer family farm runs Collegeville Orchards, open for the 2026 season.. Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-11-16: a double: the Beumers own Collegeville Orchards, at the same address (collegeville-orchards). Hidden in the app (`places.closed_at`); two separate checks agreed (Google Maps and web research), Jesse's yes (BP app watch-every-place 32).

## Birchwood Electric, Security and Home Technology
```yaml
id: birchwood-electric-security-home-technol
status: retired
tier: listed
category: "home_service"
place_type: "Business"
address: "8551 County Road 75"
at: [45.56132, -94.28636]  # Overture's point; the state's address point is 186 m off (two checks, watch-every-place 60)
phone: "(320) 363-8228"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.92). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website dropped 2026-10-19: http://www.birchwoodstandard.com no longer exists (no DNS record). The place stays (place-photos 07, Jesse's yes). Retired 2026-12-10 on Jesse's yes (BP app thin-places 04, town-verify): Closed: its electrical contractor licence ended by voluntary termination (expired 2024-02-29), its security licence in 2022; no sign of life in a year. Hidden in the app (migration 20261210135446).

## Birdie’s Pizza & Garden Bar
```yaml
id: birdies-pizza-garden-bar
status: retired
tier: listed
category: "restaurant"
place_type: "Business"
address: "13 2nd Ave NW"
phone: "+13202823492"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
venue_only: true
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Overture lists it open (confidence 0.92). Unreviewed — tier `listed`, so it publishes nothing until promoted. Not watched: Busy-place research 2026-11-15 (BP app watch-every-place 30) scored it 1 and 2 of 10, both 5 or below: A restaurant inside The House with no page of its own; its one Event is St. John's Prep's (and likely a duplicate). Retired 2026-11-16: closed: gone from The House food hall by Jan 2026 (Brick Oven Pizza there now); Google Maps doesn't list it. Hidden in the app (`places.closed_at`); two separate checks agreed (Google Maps and web research), Jesse's yes (BP app watch-every-place 32).

## BL Grafx
```yaml
id: bl-grafx
status: retired
tier: listed
category: "home_service"
place_type: "Business"
address: "126 16th Ave SE"
at: [45.56332, -94.29607]  # Overture's point; the Census geocoder's is 78 m off (two checks, watch-every-place 60)
phone: "+13202004893"
aka: ["B L GrafX LLC"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 7 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website dropped 2026-10-19: http://blgrafx.com/ no longer exists (no DNS record). The place stays (place-photos 07, Jesse's yes). Retired 2026-12-09: likely closed: its website has no DNS record since 2024 and no page of its own was found (Unknown in the Dec 4 data audit). Hidden in the app (`places.closed_at`), Jesse's yes (BP app come-back 04).

## Bliss Direct Media
```yaml
id: bliss-direct-media
status: active
tier: watched
category: "professional_service"
place_type: "Business"
address: "641 15th Ave NE"
at: [45.57106, -94.29835]  # Overture's point; the Census geocoder's is 115 m off (two checks, watch-every-place 60)
phone: "13202711600"
added_by: agent:town-verify
sources:
  - url: https://www.blissdirect.com
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 4:30 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## The Bloom Room
```yaml
id: bloom-room
status: retired
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.sunnymarymeadow.com/bloomroom
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed. Named by its own website, https://www.sunnymarymeadow.com/bloomroom (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-10-29: The Bloom Room is Sunny Mary Meadow's event room (its page is sunnymarymeadow.com/bloomroom), now a venue of `mary-meadow-sunny`, so one entry answers to its name (smooth-mornings 08).

## Bloom Styling & Events
```yaml
id: bloom-styling-events
status: active
tier: watched
place_type: "Business"
address: "St Joseph"
phone: "+13202916307"
aka: [" Bloom Styling & Events"]
added_by: agent:town-verify
sources:
  - url: https://www.bloomstyledevents.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-02: Bloom Styling & Events website (copyright 2026) says it is based in St. Joseph and offers The Bloom Booth DSLR photo booth; nominated best new business 2026.. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). Its `/photobooth` page went 404 by
2026-10-25 (the site was rebuilt); the homepage stands in, the only page the picker found.

## Blooming Buds Dispensary
```yaml
id: blooming-buds-dispensary
status: proposed
tier: listed
category: "cannabis_store"
place_type: "Business"
address: "710 County Road 75 E, Unit 106"
at: [45.567085, -94.308017]  # the St. Joseph Business Center's point (Overture's, as anfinson-thompson-pa at 710 County Road 75 E)
phone: "+13202145100"
added_by: agent:data-audit-03
sources:
  - url: https://www.bloomingbudsdispensary.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Added 2026-12-04 (BP app data-audit 03 PL-07; Jesse: "Add both"). A cannabis dispensary, grand opening Sept. 26, 2026 (Newsleaders, 2026-09-23); 21 and over only, so its app page is adults-only. Its old domain bloomingbudsmn.com points to this site.

## Thai Bodywork
```yaml
id: thai-bodywork
status: retired
tier: listed
category: "massage"
place_type: "Business"
address: "106 2nd Ave NW"
at: [45.56551, -94.32212]  # the Census geocoder's point
phone: "+17633707102"
added_by: agent:data-audit-03
sources:
  - url: https://www.fresha.com/a/thai-bodywork-blush-salon-and-suites-saint-joseph-106-2nd-avenue-northwest-lhm1k5v3
    kind: website
    method: fetch
    trust: official
```
Notes: Added 2026-12-04 (BP app data-audit 03 PL-07; Jesse: "Add both"). Kate Meemken's Thai yoga bodywork studio in the Blush Salon building, open since March 2026 (Newsleaders, 2026-03-06). Its own pages are its Fresha booking page (the Newsleaders' tinyurl.com/thaibodywork goes there) and Instagram @yogi_kate16; it has no website of its own. Not added to the app (2026-12-04): two agent checks found no current St. Joseph sign of life. Its Fresha page now says it is no longer listed, and Kate Meemken's own site (katemthaihealing.com, 'Thai Healing') gives only St. Cloud and Waite Park; recheck before adding.

## Blush Salon
```yaml
id: blush-salon
status: active
tier: watched
category: "personal_or_beauty_service"
place_type: "Business"
address: "106 2nd Ave NW"
at: [45.56568, -94.32199]  # Overture's point; the Census geocoder's is 21 m off (two checks, watch-every-place 60)
phone: "+13202678958"
added_by: agent:town-verify
sources:
  - url: https://www.blushsalonmn.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 8 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Boulder Ridge Apartments
```yaml
id: boulder-ridge-apartments
status: active
tier: watched
category: "historic_site"
place_type: "Business"
address: "535 Northland Dr"
at: [45.56959, -94.31041]  # Overture's point; the Census geocoder's is 62 m off (two checks, watch-every-place 60)
phone: "+13203634900"
added_by: agent:town-verify
sources:
  - url: https://www.boulderridgestjoe.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Overture lists it open (confidence 0.99). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Breth-zenzen Fire Protection
```yaml
id: breth-zenzen-fire-protection
status: active
tier: watched
category: "home_service"
place_type: "Business"
address: "8053 Sterling Dr  Ste 101"
at: [45.56728, -94.27611]  # Overture's point; the Census geocoder's is 45 m off (two checks, watch-every-place 60)
phone: "13203630900"
added_by: agent:town-verify
sources:
  - url: https://brethzenzen.com
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.75). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Brinkman Excavating LLC
```yaml
id: brinkman-excavating
status: proposed
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: BuildZoom and septic-contractor directories list Brinkman Excavating LLC at 13865 287th St, St. Joseph, with an active MN DLI license L3063.. Named by BuildZoom; septicandwell.com (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Brush & Roll Painting & Deck Refinishing
```yaml
id: brush-roll-painting-deck-refinishing
status: active
tier: watched
category: "home_service"
place_type: "Business"
address: "206 9th Ave SE"
at: [45.56201, -94.30442]  # Overture's point; the Census geocoder's is 28 m off (two checks, watch-every-place 60)
phone: "3204202625"
added_by: agent:town-verify
sources:
  - url: https://www.brushandrollpainting.net/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## BSN SPORTS
```yaml
id: bsn-sports
status: active
tier: watched
place_type: "Business"
aka: ["Game Day Athletic"]
added_by: agent:town-verify
sources:
  - url: https://www.bsnsports.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 6 PM). Named by its own website, http://www.bsnsports.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Builders Millwork Inc.
```yaml
id: builders-millwork
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://buildersmillworkinc.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Named by its own website, https://buildersmillworkinc.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## C & L Excavating Inc
```yaml
id: c-l-excavating
status: active
tier: watched
category: "home_service"
place_type: "Business"
address: "7939 Ridgewood Rd"
at: [45.56392, -94.27338]  # Overture's point; the Census geocoder's is 160 m off (two checks, watch-every-place 60)
phone: "13203631221"
added_by: agent:town-verify
sources:
  - url: https://www.clexcavating.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-02: Live website clexcavating.com with the same phone (320-363-1221) and St. Joseph address.. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Capital Storage Rental of St Joseph
```yaml
id: capital-storage-rental-of-st-joseph
status: active
tier: watched
category: "storage_facility"
place_type: "Business"
address: "8850 Ridgewood Ct"
at: [45.56642, -94.29079]  # Overture's point; the Census geocoder's is 25 m off (two checks, watch-every-place 60)
phone: "+13202533488"
aka: ["Ridgewood Storage"]
added_by: agent:town-verify
sources:
  - url: https://www.capitalstoragerental.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open 24 hours). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Caribou Coffee
```yaml
id: caribou-coffee
status: active
tier: watched
category: "coffee_shop"
place_type: "Business"
address: "1500 Elm St E"
at: [45.56806, -94.29717]  # Overture's point; the Census geocoder's is 286 m off (two checks, watch-every-place 60)
phone: "+13203630011"
added_by: agent:town-verify
sources:
  - url: https://locations.cariboucoffee.com/us/mn/st.-joseph/1500-elm-st-east
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 7 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Carlson Crossing Townhomes
```yaml
id: carlson-crossing-townhomes
status: active
tier: watched
category: "real_estate_service"
place_type: "Business"
address: "912 E Baker St"
at: [45.56203, -94.30295]  # Overture's point; the Census geocoder's is 66 m off (two checks, watch-every-place 60)
phone: "+13205570195"
aka: ["Cloverdale Townhouses"]
added_by: agent:town-verify
sources:
  - url: https://brutgerequities.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Overture lists it open (confidence 0.59). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Cedar Street Salon and Spa
```yaml
id: cedar-street-salon-spa
status: proposed
tier: listed
category: "personal_or_beauty_service"
place_type: "Business"
address: "235 Cedar St E"
at: [45.56791, -94.31263]  # Overture's point; the Census geocoder's is 158 m off (two checks, watch-every-place 60)
phone: "+13203630200"
aka: ["Aveda", "Cedar Street Salon & Spa"]
hours_from: website
added_by: agent:town-verify
sources:
  - url: https://cedarstreetsalonandspa.squarespace.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Closed · Opens 9 AM Mon). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website moved 2026-10-19: https://www.aveda.com no longer opens; https://cedarstreetsalonandspa.squarespace.com/ is its site now (the old link was aveda.com's homepage, not the salon's) (place-photos 07, Jesse's yes). 2026-11-01: Google now lists facebook.com/MEKAR99 and instagram.com/MEKAR99 for it, an Indonesian online-gambling account, so the social watch follows neither; turn them down when the monthly accounts check proposes them again (Jesse: "yes to all").
2027-01-01: its site says Monday to Wednesday 9 to 7 and Thursday 9 to 2, no other day; Google differs, so `hours_from: website` keeps the monthly hours read off it (BP app data-audit-2027-01).

## Cedar Trails Apartments
```yaml
id: cedar-trails-apartments
status: proposed
tier: listed
place_type: "Business"
aka: ["Campus Park Villas & Townhomes"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## CentraCare Clinic - St. Joseph
```yaml
id: centracare-clinic-st-joseph
status: proposed
tier: listed
category: "diagnostics_imaging_or_lab_service"
place_type: "Business"
address: "1360 Elm St E"
at: [45.5679, -94.29946]  # Overture's point; the Census geocoder's is 157 m off (two checks, watch-every-place 60)
phone: "3203637765"
aka: ["Centracare Clinic", "Christopher Thompson, MD", "Dr. Thomas J. Newton, MD", "Katrina Wherry, MD", "Newton Thomas MD", "Sean Wherry, MD", "St. Joe Clinic", "CentraCare - St. Joseph Clinic"]
added_by: agent:town-verify
sources:
  - url: http://www.centracare.com/locations/profile/?id=11
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Central Canvas Manufacturing
```yaml
id: central-canvas-manufacturing
status: proposed
tier: listed
category: "manufacturer"
place_type: "Business"
address: "636 19th Ave NE"
at: [45.57146, -94.29203]  # Overture's point; the Census geocoder's is 30 m off (two checks, watch-every-place 60)
phone: "+13203631065"
aka: ["Central Canvas Mfg Inc", "Central Canvas Mfg. Inc"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Overture lists it open (confidence 0.65). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website dropped 2026-10-19: https://wearepoparts.com has no address, and was never this company's site. The place stays (place-photos 07, Jesse's yes).

## Central Lakes Mutual Insurance Co
```yaml
id: central-lakes-mutual-insurance
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.clmutual.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Closed · Opens 8 AM Mon). Named by its own website, http://www.clmutual.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Central Minnesota Detailing
```yaml
id: central-minnesota-detailing
status: active
tier: watched
category: "automotive_service"
place_type: "Business"
address: "803 21st Ave NE #3"
phone: "+13208030849"
added_by: agent:town-verify
sources:
  - url: https://www.centralminnesotadetailing.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-02: Live paid Wix site with services, phone and staff emails at this address (footer still says 2023).. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Central Minnesota Prefinish
```yaml
id: central-minnesota-prefinish
status: proposed
tier: listed
category: "home_service"
place_type: "Business"
address: "8068 Sterling Dr"
at: [45.56664, -94.27707]  # Overture's point; the Census geocoder's is 54 m off (two checks, watch-every-place 60)
phone: "+13203634301"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: Overture lists it open (confidence 0.92). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Chem-Dry of St. Cloud
```yaml
id: chem-dry-of-st-cloud
status: proposed
tier: listed
category: "home_service"
place_type: "Business"
address: "33078 County Rd Ste 2"
at: [45.60234, -94.30292]  # Overture's point; the state's address point is 21 m off (two checks, watch-every-place 60)
phone: "3202529799"
added_by: agent:town-verify
sources:
  - url: https://chemdryofstcloud.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-02: Live website chemdryofstcloud.com, current hours and reviews on Yelp/Birdeye at the same address and phone.. Unreviewed — tier `listed`, so it publishes nothing until promoted. Website moved 2026-10-19: http://www.chem-dry.net/stcloud.mn no longer opens; https://chemdryofstcloud.com/ is its site now (place-photos 07, Jesse's yes).

## Chiropractic Connection, PC
```yaml
id: chiropractic-connection-pc
status: active
tier: watched
category: "complementary_and_alternative_medicine"
place_type: "Business"
address: "709 County Road 75"
at: [45.56895, -94.32661]  # Overture's point; the Census geocoder's is 266 m off (two checks, watch-every-place 60)
phone: "+13203634694"
aka: ["Chiropractic Connection"]
added_by: agent:town-verify
sources:
  - url: https://www.drschleper.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Closed · Opens 7:30 AM Mon). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## CMS Autobody
```yaml
id: cms-autobody
status: active
tier: watched
category: "automotive_service"
place_type: "Business"
address: "109 Cedar St E"
at: [45.56787, -94.31667]  # Overture's point; the Census geocoder's is 19 m off (two checks, watch-every-place 60)
phone: "+13203637575"
aka: ["CMS Auto Body"]
added_by: agent:town-verify
sources:
  - url: https://cmsautobody0.wixsite.com/website/blog
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Cole Papers
```yaml
id: cole-papers
status: proposed
tier: listed
place_type: "Business"
address: "30701 Pearl Drive # 1"
phone: "(320) 251-5312"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Cole Papers' own contact page lists its St. Cloud branch at 30701 Pearl Drive, St. Joseph.. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Collegeville Brokerage
```yaml
id: collegeville-brokerage
status: retired
tier: listed
category: "real_estate_service"
place_type: "Business"
address: "15 E Minnesota St"
at: [45.56492, -94.31716]  # Overture's point; the Census geocoder's is 27 m off (two checks, watch-every-place 60)
phone: "+13203637656"
aka: ["Collegeville Development Group", "Jon Petters Collegeville Brokerage"]
added_by: agent:town-verify
sources:
  - url: http://www.collegevillebrokerage.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted.
Retired 2026-12-04: moved to Avon: its own site (2025-2026 copies) gives 31426 Hundred Acre Rd, Avon, MN 56310, same phone (two agent checks agreed; BP app data-audit 03).

## Collegeville Communities Llc
```yaml
id: collegeville-communities
status: retired
tier: listed
category: "real_estate_service"
place_type: "Business"
address: "24 College Ave N"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.95). Watched from 2026-10-15 until 2026-11-04, when Jesse took collegevillecu.com off the watch: its feed now posts articles in Hebrew about index funds, so the site no longer looks like theirs. Retired 2026-11-16: not a place: a company record at 24 College Ave N, where Krewe is now. Hidden in the app (`places.closed_at`); two separate checks agreed (Google Maps and web research), Jesse's yes (BP app watch-every-place 32).

## Collegeville Orchards
```yaml
id: collegeville-orchards
status: active
tier: watched
category: "farm"
place_type: "Business"
address: "15517 Fruit Farm Rd"
at: [45.57753, -94.42982]  # Overture's point; the Census geocoder's is 150 m off (two checks, watch-every-place 60)
phone: "+13203567609"
added_by: agent:town-verify
sources:
  - url: https://www.collegevilleorchardsmn.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-02: Official website advertises the 2026 season, 10AM-6PM, same phone.. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Complete Coverage Rental LLC
```yaml
id: complete-coverage-rental
status: active
tier: watched
category: "event_or_party_service"
place_type: "Business"
address: "8274 Delta Cir"
at: [45.56765, -94.27933]  # Overture's point; the Census geocoder's is 23 m off (two checks, watch-every-place 60)
phone: "3204120623"
added_by: agent:town-verify
sources:
  - url: https://completecoveragerental.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 8 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Computer Repair Unlimited
```yaml
id: computer-repair-unlimited
status: active
tier: watched
category: "technical_service"
place_type: "Business"
address: "24 W Birch St"
at: [45.56705, -94.31946]  # Overture's point; the Census geocoder's is 53 m off (two checks, watch-every-place 60)
phone: "+13203098645"
added_by: agent:town-verify
sources:
  - url: https://computerrepairunlimited.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open now). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Concrete Plus
```yaml
id: concrete-plus
status: proposed
tier: listed
place_type: "Business"
address: "15 W Minnesota Street"
at: [45.56467, -94.31848]  # the Census geocoder's point; the state's address point is 14 m off (two checks, watch-every-place 60)
phone: "(320) 363-8866"
added_by: agent:town-verify
sources:
  - url: http://www.concreteplus.info
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. Verified 2026-10-02: Concrete Plus, Inc. active in MN SOS, annual renewal filed 9/28/2026; principal office 15 E Minnesota St.. Unreviewed — tier `listed`, so it publishes nothing until promoted. Kept 2026-11-01: Google Maps says permanently closed, but the MN SOS renewal above is newer; left for town-verify.

## Cone Castle
```yaml
id: cone-castle
status: retired
tier: listed
category: "casual_eatery"
place_type: "Business"
address: "118 1st Ave NW"
phone: "(320) 363-4406"
added_by: agent:town-verify
sources:
  - url: http://conecastle.com
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.92). Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-11-01: Google Maps says permanently closed (the monthly accounts check); Jesse approved that list ("give approval").

## Contardo Laser Dentistry
```yaml
id: contardo-laser-dentistry
status: retired
tier: watched
category: "dental_clinic"
place_type: "Business"
address: "26 2nd Ave NW"
phone: "(320) 363-4468"
aka: ["Contardo, Michael F DDS", "Laser Dentistry- Dr. Contardo", "Laser Dentistry"]
added_by: agent:town-verify
sources:
  - url: https://www.laserdentistrymn.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Retired 2026-10-24 (Jesse): its own site says Dr. Contardo retired and the practice now
runs from 13734 1st St., Becker; no St. Joseph office is listed.
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Overture lists it open (confidence 0.92). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Cost Cutters
```yaml
id: cost-cutters
status: retired
tier: listed
category: "personal_or_beauty_service"
place_type: "Business"
address: "710 Highway 75 E Ste 6, St Joseph Business Center"
phone: "3202714247"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Overture lists it open (confidence 0.85). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website dropped 2026-10-19: http://costcutters.regiscorp.com/salondetail/default.asp?salonid=16700 has no address. The place stays (place-photos 07, Jesse's yes). Retired 2026-11-16: no sign of life: not on Apple Maps; Google's only nearby Cost Cutters (Sauk Rapids) is closed; suites at its address for lease. Hidden in the app (`places.closed_at`) on Jesse's yes; one check only (BP app watch-every-place 32).

## Crafted Skin Clinic
```yaml
id: crafted-skin-clinic
status: active
tier: watched
category: "wellness_service"
place_type: "Business"
address: "15 E Minnesota St #107"
phone: "+13204798500"
added_by: agent:town-verify
sources:
  - url: https://www.craftedskinclinic.com/
    kind: website
    method: fetch
    trust: official
at: [45.56502, -94.31719]
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Creamery Lofts
```yaml
id: creamery-lofts
status: proposed
tier: listed
category: "historic_site"
place_type: "Business"
address: "120 2nd Ave NW"
at: [45.56634, -94.32211]  # Overture's point; the Census geocoder's is 45 m off (two checks, watch-every-place 60)
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Overture lists it open (confidence 0.92). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Creations In Candles
```yaml
id: creations-in-candles
status: active
tier: watched
category: "flowers_and_gifts_store"
place_type: "Business"
address: "32716 Pamela Ln"
at: [45.59716, -94.30632]  # Overture's point; the Census geocoder's is 7 m off (two checks, watch-every-place 60)
phone: "+13203637557"
added_by: agent:town-verify
sources:
  - url: https://www.creationsincandles.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-02: Creations in Candles, LLC is active with its 2026 annual renewal filed at this address; still listed with Mon-Sat hours.. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Creative Custom Building LLC
```yaml
id: creative-custom-building
status: proposed
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: BBB lists Creative Custom Builders, LLC in St. Joseph with phone 320-363-7206; MN license BC447879 valid to 2028.. Named by BBB profile (as Creative Custom Builders, LLC); MN contractor license (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Creekwood Acres
```yaml
id: creekwood-acres
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://floorguy.net/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed. Named by its own website, http://www.floorguy.net/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Curtis Group
```yaml
id: curtis-marketing-group
aka: ["Curtis Marketing Group"]
status: proposed
tier: listed
place_type: "Business"
address: "9402 November Dr"
at: [45.58949, -94.30576]  # the Census geocoder's point for 9402 November Dr
phone: "(320) 363-0210"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Same phone on live curtisgroup.com (dental marketing); site pages updated Sept 2026; now at a rural St. Joseph address.. Unreviewed — tier `listed`, so it publishes nothing until promoted.
2026-12-04: moved within town to 9402 November Dr (its own site, curtisgroup.com); two agent checks agreed (BP app data-audit 03).
2026-12-15: renamed from Curtis Marketing Group: its own site's title, header, text and Facebook link say Curtis Group ('Curtis Marketing Group, Inc.' only in the footer's legal line); the third check agreed with the second (BP app data-audit 03).

## Custom Vinyl Graphics and Signs
```yaml
id: custom-vinyl-graphics-signs
status: proposed
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: Business site is live, lists the same phone and vinyl wrap and sign services; no closure sign.. Named by Own website (customvinylgraphicsandsigns.godaddysites.com, same phone 320-339-4247) (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Cutters Lawn Service
```yaml
id: cutters-lawn-service
status: active
tier: watched
category: "home_service"
place_type: "Business"
address: "36271 County Road 2"
at: [45.64957, -94.2907]  # Overture's point; the Census geocoder's is 128 m off (two checks, watch-every-place 60)
phone: "(320) 333-8387"
added_by: agent:town-verify
sources:
  - url: https://www.saintcloudmnlawncare.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.77). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## D R Construction
```yaml
id: d-r-construction
status: proposed
tier: listed
place_type: "Business"
address: "314 Pondview Lane"
phone: "(320) 363-4361"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: DR Construction, LLC is active, renewed 9/14/2026, registered office 314 Pond View Ln E (manager's principal office now listed in Cold Spring).. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Dan DeMark Realtor
```yaml
id: dan-demark-realtor
status: retired
tier: listed
category: "real_estate_service"
place_type: "Business"
address: "38 E Birch St"
phone: "+13204283124"
added_by: agent:town-verify
sources:
  - url: http://demarkcentralmnhomes.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open 24 hours). Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-10-17 on Jesse's yes: the same place as `golden-rule-real-estate` (an agent of Golden Rule Real Estate: same phone and office); its name is in that entry's aka.

## Dancing Bears Company B&B
```yaml
id: dancing-bears-b-b
status: proposed
tier: listed
category: "bed_and_breakfast"
place_type: "Business"
address: "12822 County Road 51"
at: [45.56133, -94.37514]  # Overture's point; the state's address point is 13 m off (two checks, watch-every-place 60)
phone: "(320) 363-7723"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.92). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website dropped 2026-12-09: http://www.dancingbearscompany.com is a parked domain (it sends you to a /lander page). The place stays (BP app come-back 08, Jesse's yes).

## Dancing Pines Retreat
```yaml
id: dancing-pines-retreat
status: proposed
tier: listed
place_type: "Business"
aka: ["DANCING PINES SUITE at Dancing Pines Retreat \u2022 A Luxury Log Home & Pet Friendly.", "DANCING PINES SUITE near SJU, CSB Wobegon Trail", "LOG BEAR DEN near SJU, CSB Wobegon Trail. Relaxing. Romantic. Refined. Rustic.", "Log Bear Den at Dancing Pines Retreat \u2022 A Luxury Log Home & Pet Friendly."]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: Vacation rental in the Avon Hills, Collegeville Township, with two units listed on Vrbo and resellers showing 2026 availability.. Named by Vrbo listings (Dancing Pines Suite and Log Bear Den at Dancing Pines Retreat, St. Joseph) (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Daniel Funeral Home
```yaml
id: daniel-funeral-home
status: active
tier: watched
category: "family_service"
place_type: "Business"
address: "120 College Ave S"
at: [45.56269, -94.31666]  # Overture's point; the Census geocoder's is 69 m off (two checks, watch-every-place 60)
phone: "+13203637783"
added_by: agent:town-verify
sources:
  - url: https://www.danielfuneralhome.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Overture lists it open (confidence 0.92). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Darling Dog Care
```yaml
id: darling-dog-care
status: active
tier: watched
category: "animal_or_pet_service"
place_type: "Business"
address: "12463 Co Rd 160"
at: [45.52569, -94.36705]  # Overture's point; the state's address point is 43 m off (two checks, watch-every-place 60)
phone: "+13204910522"
hours_from: website
added_by: agent:town-verify
sources:
  - url: https://darlingdogcare.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Closed · Opens 3 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).
2027-01-01: its site says weekdays 7:30 to 11 and 2:30 to 5:30; Google says 7 to 11 and 3 to 5:30, so `hours_from: website` keeps the monthly hours read off it (BP app data-audit-2027-01).

## Dented K Auto Body
```yaml
id: dented-k-auto-body
status: proposed
tier: listed
place_type: "Business"
address: "33202 County Road 3 (Avon/St. Joseph), MN"
phone: "(320) 363-8697"
aka: ["Dented K Auto Ranch"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Same Kaeter family place on County Rd 3 now posts as Dented K Auto Body, with car-restoration posts through Aug 2026.. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Deters Accounting and Tax Service
```yaml
id: deters-accounting-tax-service
status: proposed
tier: listed
category: "financial_service"
place_type: "Business"
address: "111 College Ave N Ste 6"
at: [45.56652, -94.31893]  # Overture's point; the Census geocoder's is 53 m off (two checks, watch-every-place 60)
phone: "+13204054741"
added_by: agent:town-verify
sources:
  - url: http://www.deterstax.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Closed · Opens 9 AM Mon). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Diamond Energy Systems
```yaml
id: diamond-energy-systems
status: proposed
tier: listed
category: "hardware_home_and_garden_store"
place_type: "Business"
address: "601 County Road 75 W"
at: [45.56882, -94.32549]  # Overture's point; the state's address point is 15 m off (two checks, watch-every-place 60)
phone: "(320) 363-8338"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website dropped 2026-10-19: http://diamondenergysystems.com has no address (Installed Building Products bought the company in May 2026). The place stays (place-photos 07, Jesse's yes).

## Diesel Knight Repairs
```yaml
id: diesel-knight-repairs
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.dieselknightrepairs.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 7 PM). Named by its own website, https://www.dieselknightrepairs.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## DJ's Flower Bar & Tea
```yaml
id: djs-flower-bar-tea
status: proposed
tier: listed
category: "flowers_and_gifts_store"
place_type: "Business"
address: "38 E Birch St"
at: [45.56701, -94.31591]  # the Census geocoder's point; the state's address point is 82 m off (two checks, watch-every-place 60)
phone: "+13203637920"
added_by: agent:town-verify
sources:
  - url: https://www.saukrapidsflorist.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-02: Own website (c) 2026 lists 38 E Birch St with current hours and delivery.. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## DKT Auto & Diesel Repair
```yaml
id: dkt-auto-diesel-repair
status: proposed
tier: listed
category: "automotive_service"
place_type: "Business"
address: "545 8th Ave NE"
phone: "+17632503039"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-02: DKT Auto & Diesel Repair LLC formed April 2025 and is active with MN Secretary of State; has an active Facebook page and truck-service listings (its website is currently down).. Unreviewed — tier `listed`, so it publishes nothing until promoted. Website dropped 2026-10-19: http://dktautoanddiesel.com/ no longer exists (no DNS record). The place stays (place-photos 07, Jesse's yes).

## Dovetail Design & Remodeling
```yaml
id: dovetail-design-remodeling
status: active
tier: watched
category: "home_service"
place_type: "Business"
address: "31820 Cedar Ridge Rd"
at: [45.58439, -94.30238]  # Overture's point; the Census geocoder's is 58 m off (two checks, watch-every-place 60)
phone: "+13205570043"
added_by: agent:town-verify
sources:
  - url: https://dovetaildesignremodel.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-02: Live website with 2026 copyright; Dovetail Kitchen Designs, LLC active at this address; CMBA member.. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## DPF Alternatives St Joseph MN
```yaml
id: dpf-alternatives-st-joseph-mn
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://dpfalternatives.com/blog
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Named by its own website, https://dpfalternatives.com/locations/st-joseph-mn (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Dr. Lisa Platt
```yaml
id: dr-lisa-platt
status: proposed
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: Doximity and WebMD list psychologist Lisa Platt at 15 E Minnesota St #107, St. Joseph; LinkedIn profile updated Aug 2026.. Named by Doximity; WebMD; NPI registry (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Drew's Adjusting Service
```yaml
id: drews-adjusting-service
status: proposed
tier: listed
place_type: "Business"
address: "PO Box 547"
phone: "(320) 363-1342"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Active USDOT record with MCS-150 filed April 2026 and insurance verified Oct 2026; same 363-1342 phone in adjuster listings.. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## DSL Saint Joseph
```yaml
id: dsl-st-joseph
status: retired
tier: watched
place_type: "Business"
address: "21 College Ave N"
phone: "2183034404"
added_by: agent:town-verify
sources:
  - url: http://www.dslsaintjoseph.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.85). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).
2026-11-16: retired (Jesse's yes, BP app search-helpful 05): not a place, a page by Internet Service Partners that sells CenturyLink by phone; 21 College Ave N is not on it. Hidden from the app the same day.

## Ehlinger Lawn Service
```yaml
id: ehlinger-lawn-service
status: active
tier: watched
category: "home_service"
place_type: "Business"
address: "8232 Delta Cir"
at: [45.56853, -94.27957]  # Overture's point; the Census geocoder's is 123 m off (two checks, watch-every-place 60)
phone: "+13202509337"
added_by: agent:town-verify
sources:
  - url: https://ehlingerlawn.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Elite Refrigeration Heating & Air Conditioning
```yaml
id: elite-refrigeration-heating-air-conditio
status: proposed
tier: listed
category: "home_service"
place_type: "Business"
address: "9324 November Dr"
at: [45.59076, -94.30346]  # Overture's point; the Census geocoder's is 59 m off (two checks, watch-every-place 60)
phone: "+13204060864"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Google Maps lists it, not closed (Open 24 hours). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Emerald Companies
```yaml
id: emerald-companies
status: proposed
tier: listed
category: "home_service"
place_type: "Business"
address: "30659 Pearl Dr"
at: [45.56909, -94.27653]  # Overture's point; the Census geocoder's is 37 m off (two checks, watch-every-place 60)
phone: "13202515296"
aka: ["Emerald Lawn Care"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Overture lists it open (confidence 0.75). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## EmptyPageStudios
```yaml
id: emptypagestudios
status: active
tier: watched
category: "media_service"
place_type: "Business"
address: "602 2nd Ave NE"
at: [45.5705, -94.31497]  # Overture's point; the Census geocoder's is 82 m off (two checks, watch-every-place 60)
phone: "+13204202105"
added_by: agent:town-verify
sources:
  - url: https://www.emptypagestudios.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 10 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Exclusive Bat Proofing
```yaml
id: exclusive-bat-proofing
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.batproof.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Named by its own website, https://www.batproof.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Executive Express
```yaml
id: executive-express
status: active
tier: watched
category: "travel_and_transportation"
place_type: "Business"
address: "1111 Elm St E"
at: [45.56933, -94.30218]  # Overture's point; the state's address point is 29 m off (two checks, watch-every-place 60)
phone: "+13202532226"
added_by: agent:town-verify
sources:
  - url: https://www.executiveexpress.biz/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Exponential Chiropractic Healing Center
```yaml
id: exponential-chiropractic-healing-center
status: proposed
tier: listed
category: "complementary_and_alternative_medicine"
place_type: "Business"
address: "103 N College Ave"
at: [45.5662, -94.31889]  # Overture's point; the Census geocoder's is 29 m off (two checks, watch-every-place 60)
phone: "+13203634573"
aka: ["Brian Koltes", "Jerry Wetterling DC", "St. Joseph Family Chiropractic"]
added_by: agent:town-verify
sources:
  - url: https://www.exponentialchiropractic.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Closes soon · 1 PM · Opens 9 AM Sat). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website moved 2026-10-19: http://www.jlwchiro.com no longer opens; https://www.exponentialchiropractic.com/ is its site now (place-photos 07, Jesse's yes).

## Fabral
```yaml
id: fabral
status: active
tier: watched
category: "supplier_or_distributor"
place_type: "Business"
address: "600 15th Ave"
at: [45.56959, -94.29644]  # Overture's point; the Census geocoder's is 51 m off (two checks, watch-every-place 60)
phone: "+19295217326"
added_by: agent:town-verify
sources:
  - url: https://fabral.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-02: Fabral's own contact page lists the St. Joseph, MN plant among its eight current facilities.. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Fieldstone Farm
```yaml
id: fieldstone-farm
status: retired
tier: listed
category: "sport_or_fitness_facility"
place_type: "Business"
address: "31746 Collegeville Rd"
at: [45.58329, -94.35201]  # Overture's point; the Census geocoder's is 195 m off (two checks, watch-every-place 60)
phone: "+13203630135"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Overture lists it open (confidence 0.92). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website dropped 2026-10-19: http://fieldstonefarmmn.com/ no longer exists (no DNS record). The place stays (place-photos 07, Jesse's yes).
Retired 2026-12-04: closed: house listings (2024 to Nov 2026) on Collegeville Rd describe 'formerly Fieldstone Farm', now a home (two agent checks agreed; BP app data-audit 03).

## Fifth Gear Repair
```yaml
id: fifth-gear-repair
status: retired
tier: listed
place_type: "Business"
address: "8274 Delta Circle"
phone: "(320) 363-7250"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Fifth Gear Repair Inc. is active/in good standing with MN Secretary of State, renewed July 2025, principal office 8274 Delta Circle.. Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-11-16: no sign of life: not on Apple Maps or Google, one old directory listing. Hidden in the app (`places.closed_at`) on Jesse's yes; one check only (BP app watch-every-place 32).

## Fine Line Entertainment
```yaml
id: fine-line-entertainment
status: retired
tier: watched
category: "event_or_party_service"
place_type: "Business"
address: "109 17th Ave SE"
at: [45.5641, -94.29517]  # Overture's point; the Census geocoder's is 28 m off (two checks, watch-every-place 60)
phone: "+13204286064"
added_by: agent:town-verify
sources:
  - url: https://finelineentertainment.net/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.92). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).
Retired 2026-12-04: moved to Watkins: its own site gives only 250 Central Ave S, Watkins, MN 55389, with the same phone (two agent checks agreed; BP app data-audit 03).

## Finken Companies
```yaml
id: finken-companies
status: active
tier: watched
category: "home_service"
place_type: "Business"
address: "628 19th Ave NE"
at: [45.57109, -94.2917]  # Overture's point; the Census geocoder's is 60 m off (two checks, watch-every-place 60)
phone: "+17634935288"
added_by: agent:town-verify
sources:
  - url: https://finkens.com/blog
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.55). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Five Star Transport Solutions
```yaml
id: five-star-transport-solutions
status: active
tier: watched
category: "travel_service"
place_type: "Business"
address: "617 19th Ave NE"
at: [45.57064, -94.29309]  # Overture's point; the Census geocoder's is 110 m off (two checks, watch-every-place 60)
phone: "3204334391"
added_by: agent:town-verify
sources:
  - url: https://fivestarlogistics.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Flaten Taxidermy
```yaml
id: flaten-taxidermy
status: proposed
tier: listed
category: "technical_service"
place_type: "Business"
address: "11843 Co Rd 51"
at: [45.55899, -94.35303]  # Overture's point; the Census geocoder's is 7 m off (two checks, watch-every-place 60)
phone: "+13202600441"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.58). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website dropped 2026-10-19: http://flatentaxidermy.com no longer exists (no DNS record). The place stays (place-photos 07, Jesse's yes).

## Forest Mushrooms
```yaml
id: forest-mushrooms
status: active
tier: watched
category: "food_and_beverage_store"
place_type: "Business"
address: "14715 Co Rd 51"
at: [45.564, -94.41171]  # Overture's point; the Census geocoder's is 198 m off (two checks, watch-every-place 60)
phone: "+13203637956"
added_by: agent:town-verify
sources:
  - url: https://www.forestmushrooms.com/pages/news-stories
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-02: Live website with customer reviews dated through September 2026; corporation active at this address.. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## FORM Charge
```yaml
id: form-charge
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.formcharge.com/blogs/golf-cart-charger-knowledge/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 4:30 PM). Named by its own website, https://www.formcharge.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Frontgate Inc.
```yaml
id: frontgate
status: retired
tier: listed
category: "travel_service"
place_type: "Business"
address: "8274 Delta Circle"
phone: "3204334391"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: fetch
    trust: official
```
Notes: Retired 2026-10-24 (Jesse): a duplicate of `five-star-transport-solutions` under an old name. 2026-10-24: its website was Five Star Transport's (fivestarlogistics.com), whose trucks then showed as Frontgate's photos; same phone as `five-star-transport-solutions`, so it may be a stale name for that company. No site of its own found; `url: TODO` until one is. Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Full Circle - Photo Booth
```yaml
id: full-circle-photo-booth
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.full360mn.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 2 AM). Named by its own website, https://www.full360mn.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Full Circle Water
```yaml
id: full-circle-water
status: active
tier: watched
category: "b2b_service"
place_type: "Business"
address: "30801 Pearl Dr"
at: [45.57102, -94.27336]  # Overture's point; the Census geocoder's is 42 m off (two checks, watch-every-place 60)
phone: "3205294035"
aka: ["Avista", "Pristine Environmental"]
added_by: agent:town-verify
sources:
  - url: https://fullcirclewater.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 4 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## G & A Builders Inc
```yaml
id: g-builders
status: proposed
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: Contractor directory lists G & A Builders Inc as a St. Joseph general building contractor; no closure found.. Named by minnesota.building-us.org (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## A and G Corn Maze
```yaml
id: g-corn-maze
status: retired
tier: listed
category: "food_and_beverage_store"
place_type: "Business"
address: "10448 345th St"
phone: "+13203210006"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.96). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website dropped 2026-10-19: https://www.aandgcornmaze.com/ no longer exists (no DNS record); aandgcornmaze.co is gone too. The place stays (place-photos 07, Jesse's yes). Retired 2026-11-01: Google Maps says permanently closed (the monthly accounts check); Jesse approved that list ("give approval").

## Donabauer Taxidermy
```yaml
id: donabauer-taxidermy
status: proposed
tier: listed
place_type: "Business"
address: "910 Dale St"
at: [45.55941, -94.30413]  # the Census geocoder's point; the state's address point is 34 m off (two checks, watch-every-place 60)
phone: "(320) 363-8215"
aka: ["Donabauer Taxidermy", "Gary Donabauer Taxidermy"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Google Maps listing (via Composio search), same address, open with hours. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Geri's Country Kennels
```yaml
id: geris-country-kennels
status: proposed
tier: listed
category: "animal_or_pet_service"
place_type: "Business"
address: "7704 322nd St"
at: [45.59128, -94.26787]  # Overture's point; the Census geocoder's is 104 m off (two checks, watch-every-place 60)
phone: "+13202400458"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Live website with a 2026 footer, daily hours and the same address and phone.. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## GM Drilling
```yaml
id: gm-drilling
status: active
tier: watched
category: "home_service"
place_type: "Business"
address: "8914 Ridgewood Ct"
phone: "3203637453"
aka: ["G M Drilling"]
added_by: agent:town-verify
sources:
  - url: https://www.gmdrilling.com/feed/rss2
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Gold Country Trucking
```yaml
id: gold-country-trucking
status: proposed
tier: listed
category: "b2b_transportation_and_storage_service"
place_type: "Business"
address: "7924 Sterling Dr"
at: [45.56933, -94.27306]  # Overture's point; the Census geocoder's is 66 m off (two checks, watch-every-place 60)
phone: "13202710161"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 4 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Golden Hill Doodles
```yaml
id: golden-hill-doodles
status: active
tier: watched
category: "animal_or_pet_service"
place_type: "Business"
address: "10474 Norway Rd"
at: [45.59095, -94.32481]  # Overture's point; the Census geocoder's is 138 m off (two checks, watch-every-place 60)
phone: "3202605717"
added_by: agent:town-verify
sources:
  - url: https://www.goldenhilldoodlesofmn.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 10 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Golden Rule Real Estate
```yaml
id: golden-rule-real-estate
status: active
tier: watched
place_type: "Business"
aka: ["Dan DeMark Realtor"]
added_by: agent:town-verify
address: "38 E Birch St"
phone: "+13204283124"
at: [45.56728, -94.31695]  # Overture's point; the Census geocoder's is 86 m off (two checks, watch-every-place 60)
sources:
  - url: https://goldenrulerealestateservices.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed. Named by its own website, https://www.goldenrulerealestateservices.com/contact-us/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Goodin Company
```yaml
id: goodin
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.goodinco.com/resources/events
    kind: website
    method: fetch
    trust: official
  - url: https://www.goodinco.com/resources/news
    kind: website
    method: fetch
    trust: official
at: [45.57262, -94.28895]
venue_at:
  "goodin company": [45.57262, -94.28895]
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open now). Named by its own website, https://www.goodinco.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Graceview Estates
```yaml
id: graceview-estates
status: proposed
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.inhproperties.com/apartments/mn/st-joseph/graceview-estates/default
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed. Named by its own website, https://www.inhproperties.com/apartments/mn/st-joseph/graceview-estates/default (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted. Its Facebook, `inhproperties`, is the manager's whole portfolio (Pine Pointe in St. Cloud, Oak Landing in Cambridge), so it stays off the social list (Jesse, 2026-11-06).

## Grandview Buildings
```yaml
id: grandview-buildings
status: active
tier: watched
category: "hardware_home_and_garden_store"
place_type: "Business"
address: "8850 Ridgewood Ct"
at: [45.566, -94.29]  # Overture's point; the Census geocoder's is 79 m off (two checks, watch-every-place 60)
phone: "3203634435"
added_by: agent:town-verify
sources:
  - url: https://www.grandviewbuildings.com/blog
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 2 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Granite City Gymnastics
```yaml
id: granite-city-gymnastics
status: active
tier: watched
category: "sport_or_fitness_facility"
place_type: "Business"
address: "922 21st Ave NE"
at: [45.57592, -94.28827]  # Overture's point (its own site says 922 21st Ave NE, St. Joseph); the state's address points along 21st Ave NE (623 and 943) put 922 66 m off (two checks, watch-every-place 60). OpenStreetMap still has its old Waite Park gym.
phone: "+13202513547"
added_by: agent:town-verify
sources:
  - url: https://www.granitecitygymnastics.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 1.0). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Granite City Motor Car
```yaml
id: granite-city-motor-car
status: proposed
tier: listed
category: "auto_dealer"
place_type: "Business"
address: "8055 Co Rd 75"
at: [45.55943, -94.27552]  # Overture's point; the state's address point is 57 m off (two checks, watch-every-place 60)
phone: "+13202819007"
added_by: agent:town-verify
sources:
  - url: http://www.granitecitymotorcar.com
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 6 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Granite City Window Cleaning Inc
```yaml
id: granite-city-window-cleaning
status: active
tier: watched
category: "home_service"
place_type: "Business"
address: "Polar Ct"
phone: "3202176319"
added_by: agent:town-verify
sources:
  - url: https://granitecitywindow.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Overture lists it open (confidence 0.85). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Granite Services Llc
```yaml
id: granite-services
status: active
tier: watched
category: "supplier_or_distributor"
place_type: "Business"
address: "30736 Pearl Dr"
at: [45.56958, -94.27391]  # Overture's point; the Census geocoder's is 49 m off (two checks, watch-every-place 60)
phone: "13203634640"
added_by: agent:town-verify
sources:
  - url: https://www.graniteservicesllc.com
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-02: Live website with same phone, St. Joseph chamber member; current listings (Yelp updated March 2026) show it moved down Pearl Drive.. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Greg Muehring Construction
```yaml
id: greg-muehring-construction
status: proposed
tier: listed
place_type: "Business"
address: "8821 349th Street"
phone: "(320) 654-9091"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Minnesota residential contractor licenses verified active in March/April 2026; LLC in good standing.. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Grilled Cravings & Quality Ice Cream
```yaml
id: grilled-cravings-quality-ice-cream
status: retired
tier: listed
category: "casual_eatery"
place_type: "Business"
address: "118 1st Ave NW"
phone: "3203634776"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Overture lists it open (confidence 0.96). Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-11-01: Google Maps says permanently closed (the monthly accounts check); Jesse approved that list ("give approval").

## Gutter Shutter of St. Cloud
```yaml
id: gutter-shutter-of-st-cloud
status: active
tier: watched
category: "home_service"
place_type: "Business"
address: "8856 Ridgewood Ct"
at: [45.56617, -94.29084]  # Overture's point; the Census geocoder's is 24 m off (two checks, watch-every-place 60)
phone: "3205601100"
added_by: agent:town-verify
sources:
  - url: https://www.guttershutterofstcloud.com/about-us/news-and-events.html
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 4:30 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Hair by Hanna
```yaml
id: hair-by-hanna
status: proposed
tier: listed
category: "personal_or_beauty_service"
place_type: "Business"
address: "33 W Minnesota St Ste 101"
at: [45.56459, -94.31962]  # Overture's point; the Census geocoder's is 48 m off (two checks, watch-every-place 60)
phone: "+13204291838"
added_by: agent:town-verify
sources:
  - url: https://www.vagaro.com/hairbyhanna1
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-02: Its Vagaro booking page is active, with service records edited Feb–Mar 2026, at 33 Minnesota St W Unit 101.. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Hair By Mel LLC
```yaml
id: hair-by-mel
status: proposed
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://hairbymelllc.square.site/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Named by its own website, https://hairbymelllc.square.site/ (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## HCo 2.0
```yaml
id: hco-2-0
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://hcowoodworks.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Closed · Opens 8 AM Mon). Named by its own website, https://hcowoodworks.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## HD Specialties LLC
```yaml
id: hd-specialties
status: proposed
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: FMCSA lists HD Specialties LLC (USDOT 3554922) in St. Joseph with phone 320-309-3816; directories list shop, mobile repair and towing at 30890 County Road 2.. Named by FMCSA motor-carrier record (USDOT 3554922); autoyas.com (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Hdc Development Co
```yaml
id: hdc-development
status: active
tier: watched
category: "building_or_construction_service"
place_type: "Business"
address: "703 19th Ave NE"
at: [45.57169, -94.29376]  # Overture's point; the Census geocoder's is 294 m off (two checks, watch-every-place 60)
phone: "13203634733"
added_by: agent:town-verify
sources:
  - url: https://www.hdcdevelopment.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.65). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Heartland Door Sales Inc
```yaml
id: heartland-door-sales
status: active
tier: watched
category: "home_service"
place_type: "Business"
address: "30489 Pearl Dr."
at: [45.56672, -94.27993]  # Overture's point; the state's address point is 43 m off (two checks, watch-every-place 60)
phone: "3203637423"
added_by: agent:town-verify
sources:
  - url: https://www.heartlanddoorsales.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-02: Own website (c) 2026 with the same address and phone.. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Heim-kins Rescued Treasures
```yaml
id: heim-kins-rescued-treasures
status: proposed
tier: listed
category: "second_hand_store"
place_type: "Business"
address: "219 Cedar St E"
phone: "+13202481944"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
at: [45.56805, -94.31388]
venue_at:
  "heim-kins": [45.56805, -94.31388]
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Overture lists it open (confidence 0.92). Unreviewed — tier `listed`, so it publishes nothing until promoted. Not watched: Busy-place research 2026-11-15 (BP app watch-every-place 30) scored it 1 and 2 of 10, both 5 or below: No website; its Facebook is already read weekly.

## Heinen Photography
```yaml
id: heinen-photography
status: proposed
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: Non-Google directory names Heinen Photography run by Robin Heinen, but at a Rice address with a near-identical phone (393 vs 363); no dated sign of life outside Google, so the address is worth a recheck.. Named by photo-studio.co directory (Heinen Photography, Robin Heinen, but at 9635 Sucker Creek Rd, Rice MN 56367) (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Heirborn Kennels
```yaml
id: heirborn-kennels
status: active
tier: watched
category: "animal_or_pet_service"
place_type: "Business"
address: "28982 Kelp Rd"
at: [45.54394, -94.33809]  # Overture's point; the Census geocoder's is 98 m off (two checks, watch-every-place 60)
phone: "+13207615856"
added_by: agent:town-verify
sources:
  - url: http://heirbornkennels.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.92). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Her Hair Studio
```yaml
id: her-hair-studio
status: active
tier: watched
category: "personal_or_beauty_service"
place_type: "Business"
address: "21 1st Ave NW"
at: [45.56489, -94.3202]  # Overture's point; the Census geocoder's is 22 m off (two checks, watch-every-place 60)
phone: "+13204433899"
added_by: agent:town-verify
sources:
  - url: https://www.herhairstudiomn.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 7 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Hi-tec Electric
```yaml
id: hi-tec-electric
status: active
tier: watched
category: "home_service"
place_type: "Business"
address: "833 19th Ave NE"
at: [45.57489, -94.29294]  # Overture's point; the Census geocoder's is 36 m off (two checks, watch-every-place 60)
phone: "13203638808"
added_by: agent:town-verify
sources:
  - url: https://www.hitecelectricstcloud.com
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 4 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Holistic Flower Farm
```yaml
id: holistic-flower-farm
status: active
tier: watched
category: "flowers_and_gifts_store"
place_type: "Business"
address: "33026 Nettle Rd"
at: [45.60218, -94.32255]  # Overture's point; the Census geocoder's is 85 m off (two checks, watch-every-place 60)
added_by: agent:town-verify
sources:
  - url: https://www.holisticflowerfarm.com/events
    kind: website
    method: fetch
    trust: official
venue_at:
  "Northern Hollow Winery": [45.65718, -93.94624]
  "northern hollow winery": [45.65718, -93.94624]
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-05: Own website is live with a current events page (Mondays at the St. Cloud VA farmers market) and names the Nettle Rd farm.. Named by holisticflowerfarm.com (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Huls Bros Trucking Inc
```yaml
id: huls-bros-trucking
status: active
tier: watched
aka: ["Avon Ag-Lime", "Avon Ag Lime"]
category: "travel_and_transportation"
place_type: "Business"
address: "13266 Collegeville Rd"
at: [45.59884, -94.38247]  # Overture's point; the Census geocoder's is 64 m off (two checks, watch-every-place 60)
phone: "+13203637915"
added_by: agent:town-verify
sources:
  - url: https://hulstrucking.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 10 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## illuminet, LLC
```yaml
id: illuminet
status: active
tier: watched
category: "b2b_office_and_professional_service"
place_type: "Business"
address: "38 E Birch St"
at: [45.56719, -94.31691]  # Overture's point; the Census geocoder's is 81 m off (two checks, watch-every-place 60)
phone: "+13203330865"
added_by: agent:town-verify
sources:
  - url: https://myilluminet.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Iman Carrier, Inc.
```yaml
id: iman-carrier
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://safer.fmcsa.dot.gov/missing.aspx
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Named by its own website, https://safer.fmcsa.dot.gov/query.asp (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Impressions Hair Studio
```yaml
id: impressions-hair-studio
status: proposed
tier: listed
category: "personal_or_beauty_service"
place_type: "Business"
address: "36585 County Road 2"
at: [45.65207, -94.28961]  # Overture's point; the Census geocoder's is 141 m off (two checks, watch-every-place 60)
phone: "+13202529960"
added_by: agent:town-verify
sources:
  - url: http://www.yelp.com/biz/impressions-hair-studio-saint-joseph
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-02: MN Board of Cosmetology lists salon license 1507902 for Impressions Hair Studio at 36585 Co Rd 2 as Active (checked 10/2/2026, ZIP 56374 search).. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Innovative Concrete construction
```yaml
id: innovative-concrete-construction
status: retired
tier: listed
category: "home_service"
place_type: "Business"
address: "20 3rd Ave SE"
phone: "3204926733"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Overture lists it open (confidence 0.92). Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-11-01: Google Maps says permanently closed (the monthly accounts check); Jesse approved that list ("give approval").

## Insurance Advisors: St. Joseph
```yaml
id: insurance-advisors-st-joseph
status: retired
tier: listed
place_type: "Business"
address: "26 E Birch St"
phone: "3203630007"
aka: ["KIA Insurance Inc", "Insurance Advisors"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 4:30 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website dropped 2026-10-19: http://www.divingrates.com/ no longer exists (no DNS record), and was never this agency's site. The place stays (place-photos 07, Jesse's yes). 2026-11-17: retired, hidden in the app (BP app place-pages 06, Jesse's yes): Apple Maps has no Insurance Advisors in St. Joseph; BBB's address for it is Mainstay's, already in the app.

## Interstate Bearing Systems
```yaml
id: interstate-bearing-systems
status: proposed
tier: listed
category: "manufacturer"
place_type: "Business"
address: "622 Elm St E"
at: [45.56846, -94.30781]  # Overture's point; the Census geocoder's is 137 m off (two checks, watch-every-place 60)
phone: "+13202550804"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## J.G. Auto Detail
```yaml
id: j-g-auto-detail
status: proposed
tier: listed
category: "automotive_service"
place_type: "Business"
address: "806 Morningside Loop"
at: [45.55019, -94.31874]  # Overture's point; the Census geocoder's is 46 m off (two checks, watch-every-place 60)
phone: "+16128761281"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: JG Auto Detail LLC formed Sept 2024 at this address and is active; current Facebook/Yelp listings and 2025 promotions.. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## JR's Mobil & Radiator Repair
```yaml
id: jrs-mobil-radiator-repair
status: retired
tier: listed
place_type: "Business"
address: "13 2nd Ave NW, St. Joseph, MN 56374"
phone: "(320) 363-7500"
aka: ["J R's Auto Repair"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Same address and 363-7500 phone now listed as JR's Mobil & Radiator Repair with weekday hours (Yelp updated Jan 2026).. Unreviewed — tier `listed`, so it publishes nothing until promoted.
2026-11-16: retired (Jesse's yes, BP app search-helpful 05): closed, the building torn down and the land sold (WJON, 2023-11-08, https://wjon.com/jr-mobile-site-st-joseph). Hidden from the app the same day.

## Jet Black
```yaml
id: jet-black
status: retired
tier: listed
place_type: "Business"
address: "30593 Pearl Drive # 5"
phone: "(320) 529-0697"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Jet-Black's current national locations page lists Jet-Black of St. Cloud MN with the same phone 320-529-0697 (street address not shown).. Unreviewed — tier `listed`, so it publishes nothing until promoted. 2026-11-01: facebook.com/MyJetBlack and instagram.com/myjetblack are the national franchise's pages, not the St. Cloud shop's, so the social watch follows neither (Jesse: "yes to all"). Retired 2026-12-31 by the monthly check of places Apple Maps can't see: Google Maps has it in another town, and an agent's own research found its BBB profile lists only Osakis and Fergus Falls; Jesse's yes; hidden in the app (`places.closed_at`) (BP app watch-every-place 33).

## JK Monuments LLC*
```yaml
id: jk-monuments
status: active
tier: watched
category: "family_service"
place_type: "Business"
address: "34194 83rd Ave"
at: [45.61818, -94.27759]  # Overture's point; the Census geocoder's is 235 m off (two checks, watch-every-place 60)
phone: "3203872350"
added_by: agent:town-verify
sources:
  - url: https://info2851788.wixsite.com/jkmonumentsmn
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.92). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Joe's Auto Parts
```yaml
id: joes-auto-parts
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: http://www.joesautowrecking.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Named by its own website, http://www.joesautowrecking.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Joe's Auto Wrecking
```yaml
id: joes-auto-wrecking
status: proposed
tier: listed
place_type: "Business"
address: "8503 320th Street"
phone: "(320) 229-5803"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Live website (Joe's Auto Parts, LLC) shows current hours and phones at 31005 County Road 133, not the 320th Street address in the input.. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Joe's Countryside Excavating
```yaml
id: joes-countryside-excavating
status: proposed
tier: listed
place_type: "Business"
address: "9462 Tallow Road"
at: [45.68082, -94.30416]  # the Census geocoder's point; the state's address point is 22 m off (two checks, watch-every-place 60)
phone: "(320) 253-6756"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Joe's Countryside LLC active in MN SOS, annual renewal filed 3/19/2026 at 9462 Tallow Rd.. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Joetown Apartments
```yaml
id: joetown-apartments
status: proposed
tier: listed
category: "historic_site"
place_type: "Business"
address: "1055 College Ave S"
at: [45.54699, -94.31512]  # Overture's point; the state's address point is 64 m off (two checks, watch-every-place 60)
phone: "+13202586000"
added_by: agent:town-verify
sources:
  - url: https://www.rentcafe.com/apartments/mn/st-joseph/joetown-apartment-homes/default.aspx
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.92). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website moved 2026-10-19: https://inhproperties.com/property/joe-town-apartments/ no longer opens; https://www.rentcafe.com/apartments/mn/st-joseph/joetown-apartment-homes/default.aspx is its site now (the RentCafe listing published by its manager, INH Property Management) (place-photos 07, Jesse's yes).

## John Mondloch Remodeling
```yaml
id: john-mondloch-remodeling
status: retired
tier: listed
place_type: "Business"
address: "8046 Sterling Dr"
phone: "3202591244"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.85). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website dropped 2026-10-19: http://mondlochremodeling.com/ answers 404 on every page. The place stays (place-photos 07, Jesse's yes). Retired 2026-11-16: no sign of life: not on Apple Maps or Google, its website is gone (404). Hidden in the app (`places.closed_at`) on Jesse's yes; one check only (BP app watch-every-place 32).

## Jon Mueller Roofing
```yaml
id: jon-mueller-roofing
status: proposed
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: Jon Mueller Roofing LLC appears in an OSHA/MN DLI inspection record and a business directory at 32672 Meadow Ln with phone 320-493-6259; no closure sign.. Named by OSHA establishment inspection record (Jon Mueller Roofing LLC, MN DLI 2014) and localbusinessfinder411 directory listing with same address and phone (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## K&A Autobody
```yaml
id: k-autobody
status: retired
tier: watched
category: "automotive_service"
place_type: "Business"
address: "30659 Pearl Dr #2"
at: [45.56883, -94.27644]  # Overture's point; the Census geocoder's is 23 m off (two checks, watch-every-place 60)
phone: "+13202376004"
added_by: agent:town-verify
sources:
  - url: https://www.kandaautobodyshop.com
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.92). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). Retired 2026-12-10 on Jesse's yes (BP app thin-places 04, town-verify): Moved to 1149 29th Ave NE, Sauk Rapids (same phone; its own Facebook page), outside the Town. Its website link was a Philadelphia namesake. Hidden in the app (migration 20261210135446).

## K & L Lawncare
```yaml
id: k-l-lawncare
status: retired
tier: listed
place_type: "Business"
address: "11768 280th St"
at: [45.52974, -94.35253]  # Overture's point; the Census geocoder's is 35 m off (two checks, watch-every-place 60)
phone: "3202488839"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Overture lists it open (confidence 0.85). Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-12-31 by the monthly check of places Apple Maps can't see: Google Maps doesn't have it, and an agent's own research found a house, no storefront, no website and no dated post (nothing shows it stopped trading); Jesse's yes; hidden in the app (`places.closed_at`) (BP app watch-every-place 33).

## K Welz Counseling and Coaching
```yaml
id: k-welz-counseling-coaching
status: active
tier: watched
category: "behavioral_or_mental_health_clinic"
place_type: "Business"
address: "1511 E Minnesota St"
at: [45.56612, -94.29702]  # Overture's point; the Census geocoder's is 27 m off (two checks, watch-every-place 60)
phone: "+13202161654"
added_by: agent:town-verify
sources:
  - url: "https://kwelz.clientsecure.me/#home"
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.92). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## KD Performance Horses
```yaml
id: kd-performance-horses
status: active
tier: watched
category: "animal_or_pet_service"
place_type: "Business"
address: "12564 County Road 160"
at: [45.5265, -94.36936]  # Overture's point; the Census geocoder's is 54 m off (two checks, watch-every-place 60)
phone: "+13202606519"
added_by: agent:town-verify
sources:
  - url: https://www.kdperformancehorses.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.92). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Keltic Konstruction
```yaml
id: keltic-konstruction
status: proposed
tier: listed
category: "home_service"
place_type: "Business"
address: "10213 345th St"
at: [45.62268, -94.31987]  # Overture's point; the Census geocoder's is 220 m off (two checks, watch-every-place 60)
phone: "(320) 492-6609"
added_by: agent:town-verify
sources:
  - url: http://keltickonstruction.com
    kind: website
    method: fetch
    trust: official
```
Notes: Not watched (2026-10-15): its website is a parked domain (a Porkbun placeholder), so there is nothing to read. Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.92). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## King of Hearths
```yaml
id: king-of-hearths
status: retired
tier: watched
category: "home_service"
place_type: "Business"
address: "8646 Ridgewood Rd"
at: [45.56702, -94.28934]  # Overture's point; the state's address point is 143 m off (two checks, watch-every-place 60)
phone: "+13203634671"
added_by: agent:town-verify
sources:
  - url: https://www.tccmaterials.com/about/news/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.92). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).
Retired 2026-12-04: kingofhearths.com forwards to tccmaterials.com and it shares TCC Materials' address and phone; its name is tcc-materials' aka; its app page was hidden 2026-11-29 (BP app data-audit 03 PL-04, Jesse's yes).

## King's Kennels
```yaml
id: kings-kennels
status: active
tier: watched
category: "animal_or_pet_service"
place_type: "Business"
address: "14797 325th St"
at: [45.59376, -94.41266]  # Overture's point; the Census geocoder's is 142 m off (two checks, watch-every-place 60)
phone: "+13202490465"
added_by: agent:town-verify
sources:
  - url: http://www.kingskennelsmn.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-02: Live website taking reservations at same address and phone; Yelp listing updated June 2026.. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Klein Builders
```yaml
id: klein-builders
status: active
tier: watched
category: "building_or_construction_service"
place_type: "Business"
address: "15703 Fruit Farm Rd"
at: [45.57759, -94.43309]  # Overture's point; the Census geocoder's is 94 m off (two checks, watch-every-place 60)
phone: "+13203567233"
added_by: agent:town-verify
sources:
  - url: http://www.kleinbuildersmn.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 4 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Knife River
```yaml
id: knife-river
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.kniferiver.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open now). Named by its own website, https://www.kniferiver.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Kostreba Appliance Services Center
```yaml
id: kostreba-appliance-services-center
status: retired
tier: listed
category: "home_service"
place_type: "Business"
address: "545 8th Ave NE"
phone: "17633906267"
aka: ["Kostreba Appliance Services Center"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.95). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). 2026-11-01: back to `listed`, website TODO. Overture's website, omegaforceappliancerepair.com, is a different Twin Cities company (its vans and staff say Omega Force), so its photos and pages were never this place's; a web search finds no site for Kostreba (Jesse: "yes").
Retired 2026-12-04: gone: by 2024 kostrebaappliance.com sent visitors to Omega Force Appliance Repair (St. Cloud), which now answers Kostreba's old phone (two agent checks agreed; BP app data-audit 03).

## Kraft Mechanical St Cloud
```yaml
id: kraft-mechanical-st-cloud
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://kraftcm.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 4 PM). Named by its own website, https://www.kraftcm.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Kwik Trip #575
```yaml
id: kwik-trip-575
status: proposed
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.kwiktrip.com/locator/store
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open 24 hours). Named by its own website, https://www.kwiktrip.com/locator/store (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Lacey Eidem Art
```yaml
id: lacey-eidem-art
status: proposed
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: June 2026 Newsleaders story covers a show at Eidem Studio; studio at 235 E Cedar St #101 with posted hours.. Named by The Newsleaders story (June 2026); own website lacey-eidem.squarespace.com (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted. Not watched: Busy-place research 2026-11-15 (BP app watch-every-place 30) scored it 4 and 5 of 10, both 5 or below: A single past workshop page with nothing upcoming; the next workshop may get a new page, and her Facebook is already read.

## Lake Country Land Egg
```yaml
id: lake-country-land-egg
status: proposed
tier: listed
place_type: "Business"
address: "11312 County Road 5"
at: [45.7029, -94.34287]  # the Census geocoder's point; the state's address point is 102 m off (two checks, watch-every-place 60)
phone: "(320) 654-9262"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Active LLC (manager Christopher Marthaler), renewed every year including Feb 2025, now due 12/31/2027.. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Lake Wobegon Visitor Center
```yaml
id: lake-wobegon-visitor-center
status: proposed
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: Same place as the city's Wobegon Trail Welcome Center/trailhead building at 605 1st Ave NE; the phone is City Hall's main line.. Named by Newsleaders 2024-25 St. Joseph Resource Guide (Wobegon Trail Welcome Center, 605 First Ave NE); City of St. Joseph parks page (Wobegon Trailhead); lakewobegontrail.com trailheads (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Lakeland Excavating Inc
```yaml
id: lakeland-excavating
status: proposed
tier: listed
place_type: "Business"
address: "11455 380th Street"
at: [45.67187, -94.34509]  # Overture's point; the Census geocoder's is 209 m off (two checks, watch-every-place 60)
phone: "(320) 654-8720"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Lakeland Excavating, Inc. is active and in good standing, renewed 1/24/2026 at 11455 380th St, St. Joseph.. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Lane Marie Hair
```yaml
id: lane-marie-hair
status: retired
tier: listed
category: "wellness_service"
place_type: "Business"
address: "106 2nd Ave NW"
added_by: agent:town-verify
sources:
  - url: http://www.blushsalonmn.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.91). Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-11-16: a double: one stylist's chair inside Blush Salon (blush-salon), same website. Hidden in the app (`places.closed_at`); two separate checks agreed (Google Maps and web research), Jesse's yes (BP app watch-every-place 32).

## Leaps and Bounds Childcare & Preschool
```yaml
id: leaps-bounds-childcare-preschool
status: proposed
tier: listed
category: "family_service"
place_type: "Business"
address: "110 E Able St"
at: [45.56357, -94.3148]  # Overture's point; the Census geocoder's is 67 m off (two checks, watch-every-place 60)
phone: "3202674202"
aka: ["Leaps and Bounds Childcare"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Overture lists it open (confidence 0.92). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Lilac Retreat
```yaml
id: lilac-retreat
status: proposed
tier: listed
place_type: "Business"
aka: ["Lilac Retreat lake house sauna + pickleball close to St. Johns and St. Bens"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: Lakefront vacation rental on Big Watab Lake listed on Vrbo and Airbnb, with resellers showing 2026 dates.. Named by Vrbo listing (Lilac Retreat lake house, St. Joseph, p4893413) (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Little Shop Welding & Repair
```yaml
id: little-shop-welding-repair
status: proposed
tier: listed
place_type: "Business"
address: "31247 County Road 2"
at: [45.57843, -94.31679]  # the Census geocoder's point; the state's address point is 146 m off (two checks, watch-every-place 60)
phone: "(320) 363-0485"
aka: ["Little Shop Welding, LLC"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com, overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Google Maps lists it, not closed (Closed · Opens 9 AM Tue). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Lookin Good Tint
```yaml
id: lookin-good-tint
status: proposed
tier: listed
category: "automotive_service"
place_type: "Business"
address: "819 19th Ave NE"
at: [45.57381, -94.29297]  # Overture's point; the Census geocoder's is 54 m off (two checks, watch-every-place 60)
phone: "+13203637690"
aka: ["Lookin Good"]
added_by: agent:town-verify
sources:
  - url: http://WWW.lgtint.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Mainstay
```yaml
id: mainstay
status: active
tier: watched
category: "financial_service"
place_type: "Business"
address: "235 Cedar St E Ste 103"
at: [45.56773, -94.31258]  # Overture's point; the Census geocoder's is 162 m off (two checks, watch-every-place 60)
phone: "+13203586000"
added_by: agent:town-verify
sources:
  - url: https://mainstayinsure.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Making Creative Connections
```yaml
id: making-creative-connections
status: active
tier: watched
category: "arts_crafts_and_hobby_store"
place_type: "Business"
phone: "+13202823669"
added_by: agent:town-verify
sources:
  - url: https://creativememories.com/pages/events
    kind: website
    method: fetch
    trust: official
  - url: https://creativememories.com/collections/deals
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-02: Sarah Blommer's LinkedIn (Sept 2026) lists her as a current Creative Memories advisor in St. Joseph, and her advisor link still works (made-up advisor links 404); the business name itself shows up nowhere.. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Marissa's Manes
```yaml
id: marissas-manes
status: proposed
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://marissasmanes.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed. Named by its own website, https://marissasmanes.com/ (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Mark's Wallcoating Inc
```yaml
id: marks-wallcoating
status: proposed
tier: listed
category: "home_service"
place_type: "Business"
address: "12564 Co Rd 160"
at: [45.52602, -94.36937]  # Overture's point; the Census geocoder's is 13 m off (two checks, watch-every-place 60)
phone: "+13203634714"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Google Maps lists it, not closed (Open now). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Marquee Apparel
```yaml
id: marquee-apparel
status: proposed
tier: listed
place_type: "Business"
address: "PO Box 56374"
phone: "(320) 251-2848"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Google Maps listing (via Composio search), same phone, St. Joseph listing with hours. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## The Master Engraving Shoppe
```yaml
id: master-engraving-shoppe
status: retired
tier: listed
category: "fashion_and_apparel_store"
place_type: "Business"
address: "507 1st Ave NW"
phone: "+17633335410"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Overture lists it open (confidence 0.95). Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-11-16: no sign of life: not on Apple Maps or Google, nothing on the web. Hidden in the app (`places.closed_at`) on Jesse's yes; one check only (BP app watch-every-place 32).

## Mathew Hall Components
```yaml
id: mathew-hall-components
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://simonson-lumber.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Named by its own website, https://www.simonson-lumber.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). No Facebook page of its own (2026-11-15): Simonson Lumber's page, its parent's, came off the list (Apify could never read it; BP app watch-every-place 27).

## Mattressota
```yaml
id: mattressota
status: proposed
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: Non-Google directory names Mattressota at its older Waite Park address; Google now puts it in a multi-tenant industrial building at 30659 Pearl Dr, and mattressota.com no longer resolves, so recheck the address.. Named by wheretobuyamattress.com store directory (Mattressota, but at 810 Sundial Dr, Waite Park; data Aug 2025) (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Metro Plumbing & Heating, Inc.
```yaml
id: metro-plumbing-heating
status: proposed
tier: listed
category: "home_service"
place_type: "Business"
address: "545 8th Ave NE"
phone: "13203637761"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website dropped 2026-10-19: http://www.metroplumbingmn.com no longer exists (no DNS record); the bare domain is a parked GoDaddy page. The place stays (place-photos 07, Jesse's yes).

## Midwest Deer Trees Nursery and Orchard LLC
```yaml
id: midwest-deer-trees-nursery-orchard
status: proposed
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: Own site lists 9967 380th St and phone, says inventory updates late Oct 2026 and Spring 2027 orders open in January.. Named by Own website midwestdeertrees.com (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Michelich Granite (Sunburst Memorials)
```yaml
id: michelich-granite-sunburst-memorials
status: proposed
tier: listed
place_type: "Business"
address: "7808 County Road 75, St. Cloud, MN 56301"
phone: "(320) 363-7779"
aka: ["Mihelich Jones Granite Co"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Same site and phone (320-363-7779) now run as Michelich Granite by Monumental Sales/Sunburst Memorials; MN assumed name renewed 12/2025.. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Mike's Electric
```yaml
id: mikes-electric
status: proposed
tier: listed
category: "home_service"
place_type: "Business"
address: "210 Jasmine Ln"
at: [45.57516, -94.31382]  # Overture's point; the Census geocoder's is 26 m off (two checks, watch-every-place 60)
phone: "3203333110"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Overture lists it open (confidence 0.92). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Milbert, Johnson & Cotton Family Dentistry
```yaml
id: milbert-johnson-cotton-family-dentistry
status: active
tier: watched
category: "dental_clinic"
place_type: "Business"
address: "1514 E Minnesota St"
at: [45.56573, -94.29684]  # Overture's point; the Census geocoder's is 53 m off (two checks, watch-every-place 60)
phone: "+13203637729"
aka: ["Dr. Curt Cotton", "Milbert Kelsey K DDS", "Styles & Cotton Dental Office", "Styles Dr, Cotton Dr & Milbert Dr...", "Milbert Johnson Family Dentistry"]
added_by: agent:town-verify
sources:
  - url: https://www.stjoedds.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Closed · Opens 7:30 AM Mon). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Mill Stream Village
```yaml
id: mill-stream-village
status: proposed
tier: listed
category: "lodging"
place_type: "Business"
address: "308 College Ave N"
phone: "+13203637656"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 3 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website dropped 2026-10-19: http://www.millstreamvillage.net/ no longer exists (no DNS record); it may now be GC Real Estate's "308 Cottages" (unconfirmed). The place stays (place-photos 07, Jesse's yes).

## Millan Brothers Construction Inc.
```yaml
id: millan-brothers-construction
status: active
tier: watched
category: "building_or_construction_service"
place_type: "Business"
address: "109 Iris Ln E"
at: [45.57431, -94.31453]  # Overture's point; the Census geocoder's is 289 m off (two checks, watch-every-place 60)
phone: "+13209053499"
added_by: agent:town-verify
sources:
  - url: https://millanbrothers.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-02: Live website, copyright 2026, with current projects and hours.. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Millstream Communications
```yaml
id: millstream-communications
status: retired
tier: listed
category: "electronics_store"
place_type: "Business"
address: "710 County Road 75"
phone: "+13203634562"
aka: ["Verizon Wireless Zone"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.92). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). Listed again 2026-10-17 (Jesse): its one page was dgcoursereview.com's weekly disc golf calendar for the whole country, which Overture gave this company by mistake (category "park"), so nothing is read for it until its own site is known. It wrote no events. Its social pages came off 2026-11-15: bnnorthtown is Barnes & Noble Northtown, not this place (BP app watch-every-place 27). Retired 2026-11-16: not a place: made from Millstream Park's disc golf page; no listing anywhere. Hidden in the app (`places.closed_at`); two separate checks agreed (Google Maps and web research), Jesse's yes (BP app watch-every-place 32).

## Minnesota Association of Farm Mutual Insurance Companies
```yaml
id: minnesota-association-of-farm-mutual-ins
status: active
tier: watched
category: "social_or_community_service"
place_type: "Business"
address: "601 Elm St E E"
at: [45.56925, -94.30934]  # Overture's point; the Census geocoder's is 21 m off (two checks, watch-every-place 60)
phone: "+13202710909"
aka: ["Minnesota Assn of Farm Mutual", "Minnesota Association of Farm Mutual"]
added_by: agent:town-verify
sources:
  - url: https://www.mafmic.org/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Closed · Opens 8 AM Mon). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Minnesota Home Improvements
```yaml
id: minnesota-home-improvements
status: proposed
tier: listed
category: "home_service"
place_type: "Business"
address: "8850 Ridgewood Ct"
at: [45.56646, -94.29062]  # Overture's point; the Census geocoder's is 37 m off (two checks, watch-every-place 60)
phone: "3204348804"
aka: ["Minnesota Home Improvement"]
added_by: agent:town-verify
sources:
  - url: https://www.mnhomeimprovements.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 4:30 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Minnesota Public Radio
```yaml
id: minnesota-public-radio
aka: ["MPR", "MPR News"]
status: active
tier: watched
category: radio
newsroom: yes
outlet: yes
names_area: yes
shows: https://www.mprnews.org/api/sitemap/year/{year}/1
place_type: "Business"
address: "31802 County Road 159, Collegeville, MN 56321"
phone: "(320) 363-7702"
at: [45.579313, -94.394573]  # the Census geocoder's point for the address, 40 m from Wimmer Hall, where its studio is (Jesse's yes 2026-12-30, BP app area-news 13)
added_by: agent:town-verify
sources:
  - url: https://www.mprnews.org/feed/homepage
    kind: rss
    method: fetch
    trust: squishy
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. Verified 2026-10-02: St. Cloud Area Chamber lists MPR KSJR/KNSR at this St. John's University address with the same phone; stations broadcast now. 2026-12-30 (BP app area-news 13; Jesse: "yes to all"): a Place in the app at its St. John's studio, so its News show its logo and its name opens its page. About and links: two separate readers found them on mpr.org. 2026-12-30 (BP app area-news 14; Jesse: "yes that should be automated", "yes to both ship on its own"): read every morning by the judge's outlet rules, as KNSI. Its homepage feed (about 30 stories, a day and a half, the whole state, each with its full text) is the only one it has: `mprnews.org/st-cloud` is dead and its feed empty. `names_area: yes`: only the stories naming the town, CSB, SJU, the Monastery, Stearns or Benton County or an area town reach the judge (Dec 2026: about 2 or 3 of its 600 stories a month are ours). Its radio shows (`/episode/` links, about 5 a day) aren't in the feed, so `shows` reads them from its site map (BP app area-news 15; Jesse, 2026-12-31: "yes to both"); its robots.txt allows both. Its Facebook stays as it is.

## MinnWebb
```yaml
id: minnwebb
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.minnwebb.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 12 AM). Named by its own website, http://www.minnwebb.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Mission Nutrition
```yaml
id: mission-nutrition
status: proposed
tier: listed
category: "personal_or_beauty_service"
place_type: "Business"
address: "235 Cedar St E Ste 103"
at: [45.56782, -94.31256]  # Overture's point; the Census geocoder's is 163 m off (two checks, watch-every-place 60)
phone: "+13205570190"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 2 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted. Not watched: Busy-place research 2026-11-15 (BP app watch-every-place 30) scored it 1 and 2 of 10, both 5 or below: No website; its Facebook is already read daily.

## MN HEAVY TOWING
```yaml
id: mn-heavy-towing
status: proposed
tier: listed
category: "automotive_service"
place_type: "Business"
address: "30890 Co Rd 2"
at: [45.57207, -94.3353]  # Overture's point; the state's address point is 22 m off (two checks, watch-every-place 60)
phone: "3204295634"
aka: ["24 HOUR SEMI TRUCK TOWING", "MN HEAVY TRUCK REPAIR"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open 24 hours). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website dropped 2026-10-19: https://mn-heavy-towing-llc.business.site/ is gone: Google closed its business.site sites. The place stays (place-photos 07, Jesse's yes).

## Morningside Townhomes
```yaml
id: morningside-townhomes
status: proposed
tier: listed
place_type: "Business"
address: "198 Iverson Street W"
at: [45.54908, -94.32017]  # the Census geocoder's point; the state's address point is 20 m off (two checks, watch-every-place 60)
phone: "(320) 363-4887"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Current rental listings (RentCafe, Zillow, Apartment Finder) show units and pricing at this address.. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Mortgages on Main
```yaml
id: mortgages-on-main
status: proposed
tier: listed
place_type: "Business"
address: "303 Cedar St E"
at: [45.567922, -94.312138]  # Apple Maps' point for the office; Google's is 4 m off (thin-places 04)
phone: "(320) 271-4666"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Google Maps listing in St. Joseph, open; moved from County Road 75 to 303 Cedar St E. Unreviewed — tier `listed`, so it publishes nothing until promoted. Rechecked 2026-12-10 (thin-places 04): open at 303 Cedar St E (BBB lists M.O.M. St. Joseph, LLC there; a Google review 2026-08-28); its own site shows only Sauk Centre since early 2024.

## Malibu Tan
```yaml
id: malibu-tan
status: retired
tier: listed
place_type: "Business"
address: "708 Elm St E, St. Joseph, MN 56374"
phone: "(320) 363-8485"
aka: ["Movies Etc & Tanning"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Movies Etc ended movie rentals in 2024; Malibu Tan's site lists 708 Elm St E, St. Joseph with the same phone 320-363-8485.. Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-11-16: not in St. Joseph: Malibu Tan is only in St. Cloud on Google, and 708 Elm St E is for lease. Hidden in the app (`places.closed_at`); two separate checks agreed (Google Maps and web research), Jesse's yes (BP app watch-every-place 32).

## NAMI Solutions, Inc.
```yaml
id: nami-solutions
status: active
tier: watched
place_type: "Business"
address: "30593 Pearl Dr Ste 3"
at: [45.5684, -94.27733]  # Overture's point; the Census geocoder's is 115 m off (two checks, watch-every-place 60)
phone: "3202305297"
added_by: agent:town-verify
sources:
  - url: https://www.namisolutions.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.96). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Neighbors Route 75
```yaml
id: neighbors-route-75
status: active
tier: watched
category: "restaurant"
place_type: "Business"
address: "2010 County Road 75"
at: [45.56402, -94.2902]  # Overture's point; the state's address point is 38 m off (two checks, watch-every-place 60)
phone: "+13205570268"
aka: ["Neighbors Route 75 Bar and Grill", "Stonehouse Tavern & Eatery", "Neighbors Bar & Grill"]
added_by: agent:town-verify
sources:
  - url: https://neighborsbarandgrill.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 10 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). 2026-11-20 (BP app watch-every-place 34): Instagram @neighborseatery ("Neighbors Eatery & Saloon") is read weekly. It is the account of the Albertville and St. Joseph restaurants together: two separate checks agreed (its posts say "Albertville & St. Joseph", and neighborsbarandgrill.com names the same group), so a post about Albertville alone is the judge's wrong place, as on 2026-10-23. 2026-12-23 (BP app news 04): the account-owner sweep's two checks called it Albertville's; neighborsbarandgrill.com lists the group's three restaurants, St. Joseph's among them, and its specials say "Albertville & St. Joseph", so it stays here as the company's own account (`sources/README.md`, One account, one place).

## North Central Distributing
```yaml
id: north-central-distributing
status: retired
tier: listed
category: "auto_dealer"
place_type: "Business"
address: "575 15th Ave NE"
at: [45.57042, -94.29725]  # Overture's point; the Census geocoder's is 34 m off (two checks, watch-every-place 60)
phone: "+18008928561"
added_by: agent:town-verify
sources:
  - url: https://truckaccessoriesdirect.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open now). Unreviewed — tier `listed`, so it publishes nothing until promoted.
Retired 2026-12-04: the same shop as truck-accessories-direct (same building, website and Instagram; its own About says it sells through Truck Accessories Direct). Its name is that entry's aka; its app page was hidden 2026-11-29 (BP app data-audit 03 PL-04, Jesse's yes).

## North Floors
```yaml
id: north-floors
status: proposed
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: Owner Cody Ferreira's LinkedIn (Aug 2026) lists North Floors, St. Joseph, as current since Mar 2023; site northfloorsmn.com exists.. Named by LinkedIn (owner Cody Ferreira) (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## The North Table
```yaml
id: north-table
status: proposed
tier: listed
category: "restaurant"
place_type: "Business"
address: "11738 Co Rd 51"
at: [45.56048, -94.35201]  # Overture's point; the Census geocoder's is 191 m off (two checks, watch-every-place 60)
phone: "+19524655931"
added_by: agent:town-verify
sources:
  - url: https://order.toasttab.com/online/the-north-table-5810-5th-st-ne
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Closed · Opens 3 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Nrg Savers LLC
```yaml
id: nrg-savers
status: proposed
tier: listed
place_type: "Business"
address: "9805 320th Street"
phone: "(320) 363-4614"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Own site is live and still takes orders at the 320th St address (last updated June 2024, newer phone 320-247-0563), though its LLC lapsed in 2005.. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## The Oaks on 20th
```yaml
id: oaks-on-20th
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.prairielakesmanagement.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Named by its own website, https://www.prairielakesmanagement.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## The Oasis Bar and Pit
```yaml
id: oasis-bar-pit
status: retired
tier: listed
category: "restaurant"
place_type: "Business"
address: "22 12th Ave SE"
phone: "+13205555555"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Overture lists it open (confidence 0.56). Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-11-16: not a place: the address is a family home, sold in 2022; Google doesn't list it. Hidden in the app (`places.closed_at`); two separate checks agreed (Google Maps and web research), Jesse's yes (BP app watch-every-place 32).

## One Hour Heating & Air Conditioning
```yaml
id: one-hour-heating-air-conditioning
status: retired
tier: listed
category: "home_service"
place_type: "Business"
address: "545 8th Ave NE"
phone: "3202476607"
added_by: agent:town-verify
sources:
  - url: http://www.onehourheatandairstcloud.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.92). Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-11-16: not in St. Joseph: the local site forwards to the national brand, the business now trades as Opie's Gold Heat n' Air in St. Cloud; Google lists only Opie's. Hidden in the app (`places.closed_at`); two separate checks agreed (Google Maps and web research), Jesse's yes (BP app watch-every-place 32).

## Opie's Gold
```yaml
id: opies-gold
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.opiesgold.com/feed/rss2
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open now). Named by its own website, https://opiesgold.com/about-us/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Opus Motorcar Company
```yaml
id: opus-motorcar
status: retired
tier: listed
category: "vehicle_dealer"
place_type: "Business"
address: "417 1st Ave NE"
phone: "13204061529"
added_by: agent:town-verify
sources:
  - url: https://opusmotorcar.com
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.92). Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-11-01: Google Maps says permanently closed (the monthly accounts check); Jesse approved that list ("give approval").

## Outlet Bait & Tackle
```yaml
id: outlet-bait-tackle
status: retired
tier: watched
category: "sporting_goods_store"
place_type: "Business"
address: "641 15th Ave NE"
phone: "+18002665134"
added_by: agent:town-verify
sources:
  - url: https://bass365.com/blogs/news
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.52). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). Retired 2026-11-16: no sign of life: not on Apple Maps or Google; its website on file is a national fishing site. Hidden in the app (`places.closed_at`) on Jesse's yes; one check only (BP app watch-every-place 32).

## Paquin Seasonal/Self Storage
```yaml
id: paquin-seasonal-self-storage
status: proposed
tier: listed
category: "storage_facility"
place_type: "Business"
address: "7230 322nd St"
at: [45.59183, -94.25772]  # Overture's point; the Census geocoder's is 206 m off (two checks, watch-every-place 60)
phone: "+13202679067"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Overture lists it open (confidence 0.59). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Party Bus
```yaml
id: party-bus
status: active
tier: watched
category: "rental_service"
place_type: "Business"
address: "205 Hickory St E"
at: [45.57326, -94.31452]  # Overture's point; the Census geocoder's is 40 m off (two checks, watch-every-place 60)
phone: "+13202930670"
added_by: agent:town-verify
sources:
  - url: https://www.thepartybusonline.com
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-02: Own website (c) 2026 with phone 320-293-0670; directory lists 205 Hickory St NE, St. Joseph.. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Patents Minnesota
```yaml
id: patents-minnesota
status: retired
tier: listed
category: "legal_service"
place_type: "Business"
address: "30884 1st Ave NE"
phone: "3203637296"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Overture lists it open (confidence 0.85). Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-10-17 on Jesse's yes: the same place as `quill-disc` (the same patent firm: same phone and street); its name is in that entry's aka.

## Patricia A. Martini, MA
```yaml
id: patricia-martini-ma
status: proposed
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: NPI 1598979346 lists Patricia A. Martini, MA LP at 100 W Minnesota St, St. Joseph, phone 320-363-7163.. Named by NPI registry (opennpi.com); WebMD; Doximity (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Paul Eisenschenk-LakePlace.com
```yaml
id: paul-eisenschenk-lakeplace-com
status: retired
tier: listed
category: "real_estate_service"
place_type: "Business"
address: "14724 325th Street"
phone: "(320) 293-9585"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.77). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website dropped 2026-10-19: https://www.paulsellsmn.com no longer exists (no DNS record). The place stays (place-photos 07, Jesse's yes). Retired 2026-11-16: not a place: one real estate agent at a home address, website gone; Google doesn't list it. Hidden in the app (`places.closed_at`); two separate checks agreed (Google Maps and web research), Jesse's yes (BP app watch-every-place 32).

## Paul Kollmann Monuments, LLC
```yaml
id: paul-kollmann-monuments
status: active
tier: watched
category: "family_service"
place_type: "Business"
address: "1403 E Minnesota St"
at: [45.56589, -94.29866]  # Overture's point; the Census geocoder's is 19 m off (two checks, watch-every-place 60)
phone: "+16128069695"
added_by: agent:town-verify
sources:
  - url: https://paulkollmann.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Overture lists it open (confidence 0.72). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Peaceful Village Imports Inc.
```yaml
id: peaceful-village-imports
status: proposed
tier: listed
place_type: "Business"
aka: ["Peaceful Village"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Named by its own website, http://www.peacefulvillage.com/ (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## the Perfect Fit
```yaml
id: perfect-fit
status: active
tier: watched
category: "gym"
place_type: "Business"
address: "32 1st Ave NW"
at: [45.56552, -94.31995]  # Overture's point; the Census geocoder's is 32 m off (two checks, watch-every-place 60)
phone: "3208287788"
inside: health-joseph-st-wellness
added_by: agent:town-verify
sources:
  - url: https://stjoewellness.com/mat-services/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Closes soon · 1 PM · Opens 10 AM Mon). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). Inside `health-joseph-st-wellness` since 2026-11-19: Julia Krengel's business, one of the businesses that make up St. Joseph Health & Wellness (stjoewellness.com/mat-services/); two separate checks agreed (BP app place-pages 09).

## Petrek Law Office
```yaml
id: petrek-law-office
status: proposed
tier: listed
category: "attorney_or_law_firm"
place_type: "Business"
address: "710 County Road 75 E"
at: [45.56708, -94.30802]  # Overture's point; the state's address point is 118 m off (two checks, watch-every-place 60)
phone: "+13202711113"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open now). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website dropped 2026-10-19: https://www.petrekcriminallaw.com no longer exists (no DNS record). The place stays (place-photos 07, Jesse's yes).

## Phillipp Construction
```yaml
id: phillipp-construction
status: proposed
tier: listed
place_type: "Business"
address: "123 9th Avenue SE"
phone: "(320) 267-4869"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Phillipp Construction, Inc. is in good standing with its annual renewal current at this address (state record is the only evidence found).. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Piper's Plumbing
```yaml
id: pipers-plumbing
status: proposed
tier: listed
category: "home_service"
place_type: "Business"
address: "30659 Pearl Dr  Ste 1"
at: [45.56909, -94.27653]  # Overture's point; the Census geocoder's is 37 m off (two checks, watch-every-place 60)
phone: "13203630379"
aka: ["Piper's Inc of St. Cloud", "Pipers Inc Of St Cloud", "Pipers Inc of St Cloud"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Google Maps lists it, not closed (Open now). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Powerhouse Outdoor Equipment
```yaml
id: powerhouse-outdoor-equipment
status: active
tier: watched
category: "sporting_goods_store"
place_type: "Business"
address: "207 Cedar St E"
at: [45.56801, -94.31471]  # Overture's point; the Census geocoder's is 26 m off (two checks, watch-every-place 60)
phone: "+13203637478"
aka: ["Powerhouse Inc"]
added_by: agent:town-verify
sources:
  - url: https://www.powerhouse.cc/
    kind: website
    method: search_snippet
    trust: official
  - url: https://www.facebook.com/pages/Powerhouse-Outdoor-Equipment/133545816696986/
    kind: facebook
    method: search_snippet
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).
Website moved to `search_snippet` on 2026-10-20 (Jesse's yes): the server refuses our client,
not a robots rule. Its robots.txt answers 200 and allows us, but Cloudflare 403s
`BlockPartyBot` on the home page, from the cloud routine every morning since 2026-10-15 and
from the Mac on 2026-10-20. A browser user agent stays off the table (ADR-012, ADR-014).
Facebook page added the same day: an Apify read (ADR-020) showed the census phone, street and
website, and posts every few days (newest 2026-10-19), all Toro product posts so far.

## Prairie Supply, Inc.
```yaml
id: prairie-supply
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.prairiesupply.com/news/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 4 PM). Named by its own website, https://www.prairiesupply.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Prairiescapes
```yaml
id: prairiescapes
status: proposed
tier: listed
category: "home_service"
place_type: "Business"
address: "29641 95th Ave"
at: [45.55202, -94.30717]  # Overture's point; the Census geocoder's is 135 m off (two checks, watch-every-place 60)
phone: "+13203335931"
aka: ["PrairieScapes", "Steve's Landscape Service", "Steve's Landscape Services"]
added_by: agent:town-verify
sources:
  - url: https://www.prairie-scapes.com
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.92). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Precise Heating, A/C, Plumbing & Refrigeration
```yaml
id: precise-heating-c-plumbing-refrigeration
status: active
tier: watched
category: "home_service"
place_type: "Business"
address: "628 19th Ave NE"
at: [45.57109, -94.2917]  # Overture's point; the Census geocoder's is 60 m off (two checks, watch-every-place 60)
phone: "13203637401"
aka: ["Precise Refrigeration", "Precise Refrigeration Heating"]
added_by: agent:town-verify
sources:
  - url: https://precisemn.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open 24 hours). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Precision Motorsports
```yaml
id: precision-motorsports
status: active
tier: watched
category: "vehicle_parts_store"
place_type: "Business"
address: "109 Cedar St E"
at: [45.56793, -94.31658]  # Overture's point; the Census geocoder's is 28 m off (two checks, watch-every-place 60)
phone: "+13203634637"
aka: ["Precision Motor Sports", "Precision Propeller & Cycle"]
added_by: agent:town-verify
sources:
  - url: https://www.precision-motorsports.net/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 6 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Premier Stone Design
```yaml
id: premier-stone-design
status: active
tier: watched
category: "home_service"
place_type: "Business"
address: "2050 Jasmine Ct"
phone: "+13202508492"
added_by: agent:town-verify
sources:
  - url: https://www.psdgranite.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Closes soon · 1 PM · Opens 8 AM Mon). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Pristine Environmental
```yaml
id: pristine-environmental
status: retired
tier: listed
category: "manufacturer"
place_type: "Business"
address: "30801 Pearl Dr"
at: [45.57116, -94.27353]  # Overture's point; the Census geocoder's is 57 m off (two checks, watch-every-place 60)
phone: "13205294035"
added_by: agent:town-verify
sources:
  - url: http://www.fullcirclewater.com
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 4 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted.
Retired 2026-12-04: the same business as full-circle-water (same address, phone, website and About; 'Full Circle Water a division of Pristine Environmental, LLC'). Its name is that entry's aka; its app page was hidden 2026-11-29 (BP app data-audit 03 PL-04, Jesse's yes).

## Pro-Tech Forklift Service Inc.
```yaml
id: pro-tech-forklift-service
status: active
tier: watched
category: "vehicle_dealer"
place_type: "Business"
address: "32653 County Road 2"
at: [45.59612, -94.31122]  # Overture's point; the Census geocoder's is 70 m off (two checks, watch-every-place 60)
phone: "3203637474"
added_by: agent:town-verify
sources:
  - url: https://www.protechforklift1.com/feed/rss2
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-02: Google Maps listing (via Composio search), same address and phone, open, 20 reviews. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Promotional Resources
```yaml
id: promotional-resources
status: active
tier: watched
category: "professional_service"
place_type: "Business"
address: "702 19th Ave NE"
at: [45.57185, -94.29219]  # Overture's point; the Census geocoder's is 97 m off (two checks, watch-every-place 60)
phone: "+18663630177"
added_by: agent:town-verify
sources:
  - url: https://promotionalresourcesinc.net/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Closed · Opens 8 AM Mon). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Protrim of Central Minnesota
```yaml
id: protrim-of-central-minnesota
status: proposed
tier: listed
place_type: "Business"
address: "9493 Watab Drive"
at: [45.5998, -94.30248]  # the Census geocoder's point; the state's address point is 164 m off (two checks, watch-every-place 60)
phone: "(320) 363-8609"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: ProTrim of Central Minnesota, Inc. active in MN SOS, annual renewal filed 4/11/2026 at 9493 Watab Dr.. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Quill & Disc
```yaml
id: quill-disc
status: active
tier: watched
category: "legal_service"
place_type: "Business"
address: "30844 1st Ave NE"
at: [45.57124, -94.31658]  # Overture's point; the Census geocoder's is 31 m off (two checks, watch-every-place 60)
phone: "3206403271"
aka: ["Patents Minnesota"]
added_by: agent:town-verify
sources:
  - url: http://quilldisc.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## R J's Auto Repair
```yaml
id: r-js-auto-repair
status: proposed
tier: listed
place_type: "Business"
address: "30999 115th Avenue"
phone: "(320) 363-4540"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Google Maps listing (via Composio search), same address and phone, open with hours. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Reading Resources, LLC
```yaml
id: reading-resources
status: proposed
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: D&B lists the LLC at this address; its likely site readingresources.us (dyslexia reading help since 2010) currently returns an error, but no sign of closing.. Named by Dun & Bradstreet business directory (dandb.com) at 704 W Birch St (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Reliable Rolloff
```yaml
id: reliable-rolloff
status: proposed
tier: listed
place_type: "Business"
address: "919 College Avenue S"
at: [45.54956, -94.3166]  # the Census geocoder's point; the state's address point is 47 m off (two checks, watch-every-place 60)
phone: "(320) 363-1194"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Still operating with same phone at a new St. Joseph address; joined Tom Kraemer Inc in 2018 and its site now redirects to TKI's Reliable Roll-off page.. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Renner Roofing Inc.
```yaml
id: renner-roofing
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.rennerroofingmn.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Named by its own website, http://rennerroofingmn.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Restoring Hope Individual & Family Therapy LLC
```yaml
id: restoring-hope-individual-family-therapy
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.restoringhopetherapyllc.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Closed · Opens 10 AM Mon). Named by its own website, https://www.restoringhopetherapyllc.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Riff City Guitar & Music Company
```yaml
id: riff-city-guitar-music
status: retired
tier: listed
category: "musical_instrument_and_pro_audio_store"
place_type: "Business"
address: "708 Elm St E"
phone: "18772607301"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.92). Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-10-19 on Jesse's yes: closed in 2019 (WJON, 2019-10-22; Barrett's Music opened in its building). Its site (https://www.riffcityguitaroutlet.com) showed ads on a broken certificate (place-photos 07).

## Rivers Bend Cottage Homes
```yaml
id: rivers-bend-cottage-homes
status: active
tier: watched
category: "apartment"
place_type: "Business"
address: "209 Keystone Ct"
at: [45.54708, -94.31385]  # Overture's point; the state's address point is 16 m off (two checks, watch-every-place 60)
phone: "3206569324"
hours_from: website
added_by: agent:town-verify
sources:
  - url: https://www.athomeapartments.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).
2027-01-01: its leasing office's hours on athomeapartments.com are 8:30 to 5, Monday to Friday; Google differs, so `hours_from: website` keeps the monthly hours read off it (BP app data-audit-2027-01).

## Roadway Sport-N-Trailer
```yaml
id: roadway-sport-n-trailer
status: active
tier: watched
category: "vehicle_dealer"
place_type: "Business"
address: "9 17th Ave SE"
at: [45.56563, -94.29522]  # Overture's point; the Census geocoder's is 12 m off (two checks, watch-every-place 60)
phone: "+13203638430"
added_by: agent:town-verify
sources:
  - url: https://www.roadwaysport-n-trailer.com/closeouts-specials.html
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Rockhouse Productions
```yaml
id: rockhouse-productions
status: active
tier: watched
category: "media_service"
place_type: "Business"
address: "23 W Minnesota St"
at: [45.56466, -94.31879]  # Overture's point; the Census geocoder's is 8 m off (two checks, watch-every-place 60)
phone: "+13203631000"
added_by: agent:town-verify
sources:
  - url: https://www.rockhousepro.com/community-events
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Overture lists it open (confidence 0.92). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Rocky Acre Gardens
```yaml
id: rocky-acre-gardens
status: retired
tier: listed
category: "hardware_home_and_garden_store"
place_type: "Business"
address: "35282 CR-2"
phone: "+13202507928"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Overture lists it open (confidence 0.72). Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-11-16: no sign of life: not on Apple Maps or Google, nothing on the web. Hidden in the app (`places.closed_at`) on Jesse's yes; one check only (BP app watch-every-place 32).

## Roger Preusser Inc
```yaml
id: roger-preusser
status: proposed
tier: listed
place_type: "Business"
address: "8822 349th Street"
phone: "(320) 267-6068"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Roger Preusser Construction, Inc. is active/in good standing at this address, last renewed February 2026.. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Roger Tamm Photography
```yaml
id: roger-tamm-photography
status: active
tier: watched
category: "professional_service"
place_type: "Business"
address: "203 Cedar St E"
at: [45.56782, -94.31509]  # Overture's point; the Census geocoder's is 6 m off (two checks, watch-every-place 60)
phone: "+13203637406"
aka: ["R Tamm Photography"]
added_by: agent:town-verify
sources:
  - url: https://www.rtammphotography.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Rolling Ridge Wedding & Event Center
```yaml
id: rolling-ridge-wedding-event-center
aka: ["Rolling Ridge"]
status: active
tier: watched
category: "event_or_party_service"
place_type: "Business"
address: "31101 Co Rd 133"
at: [45.57517, -94.29386]  # Overture's point; the Census geocoder's is 66 m off (two checks, watch-every-place 60)
phone: "+13202577755"
added_by: agent:town-verify
sources:
  - url: https://rollingridgeevents.com/blog
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open 24 hours). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Rosenberger Cleaning Services LLC
```yaml
id: rosenberger-cleaning-services
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.rosenbergercs.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open 24 hours). Named by its own website, https://www.rosenbergercs.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Rosie's Gyps Ranch
```yaml
id: rosies-gyps-ranch
status: retired
tier: listed
category: "sports_and_recreation"
place_type: "Business"
address: "12564 County Road 160"
phone: "+13202606519"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: fetch
    trust: official
```
Notes: Retired 2026-10-24 (Jesse): a duplicate of `kd-performance-horses` under an old name. 2026-10-24: its website was KD Performance Horses' (kdperformancehorses.com), whose horses then showed as its photos; same address and phone as `kd-performance-horses`, so it may be an old name for that farm. No site of its own found; `url: TODO` until one is. Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.69). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Ross Nesbit Agencies
```yaml
id: ross-nesbit-agencies
status: proposed
tier: listed
place_type: "Business"
address: "33 W Minnesota St"
at: [45.56461, -94.31913]  # Overture's point; the Census geocoder's is 11 m off (two checks, watch-every-place 60)
phone: "3203637350"
aka: ["Ross Nesbit Agencies St. Joseph"]
added_by: agent:town-verify
sources:
  - url: https://nesbitagencies.com/contact/st-joseph-mn-insurance/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website moved 2026-10-19: http://www.rossnesbitagenciesstjoseph.com/ no longer opens; https://nesbitagencies.com/contact/st-joseph-mn-insurance/ is its site now (found by search; not opened from the Mac, whose network filter blocked it that day) (place-photos 07, Jesse's yes).

## Rothstein Christmas Tree Farm
```yaml
id: rothstein-christmas-tree-farm
status: active
tier: watched
category: "farm"
place_type: "Business"
address: "29765 156th Ave"
at: [45.55493, -94.43377]  # Overture's point; the Census geocoder's is 133 m off (two checks, watch-every-place 60)
phone: "+13203639499"
added_by: agent:town-verify
sources:
  - url: https://rothsteinchristmastreefarm.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.92). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Rpm Athletics
```yaml
id: rpm-athletics
status: active
tier: watched
category: "manufacturer"
place_type: "Business"
address: "30753 Pearl Dr"
at: [45.57025, -94.27481]  # Overture's point; the Census geocoder's is 42 m off (two checks, watch-every-place 60)
phone: "13205570707"
added_by: agent:town-verify
sources:
  - url: https://www.rpmtf.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Russell Eyecare & Associates
```yaml
id: russell-eyecare-associates
status: proposed
tier: listed
category: "vision_or_eye_care_clinic"
place_type: "Business"
address: "15 E Minnesota St  Ste 107"
at: [45.56514, -94.31682]  # Overture's point; the Census geocoder's is 36 m off (two checks, watch-every-place 60)
phone: "13204334326"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.92). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website dropped 2026-10-19: https://www.russelleyecaremn.com no longer exists (no DNS record). The place stays (place-photos 07, Jesse's yes).

## Rustic River Gear
```yaml
id: rustic-river-gear
status: active
tier: watched
category: "fashion_and_apparel_store"
place_type: "Business"
address: "636 19th Ave NE"
at: [45.57142, -94.2917]  # Overture's point; the Census geocoder's is 56 m off (two checks, watch-every-place 60)
phone: "3203631065"
added_by: agent:town-verify
sources:
  - url: https://www.rusticrivergear.com/blog
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 3:30 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Sam's Outdoor & More
```yaml
id: sams-outdoor-more
status: retired
tier: listed
category: "sporting_goods_store"
place_type: "Business"
address: "219 Cedar St E"
phone: "+13205570090"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.92). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website dropped 2026-10-19: https://samsoutdoorsllc.com/ answers 404 on every page. The place stays (place-photos 07, Jesse's yes). Retired 2026-11-16: no sign of life: not on Apple Maps or Google, its website and store page are gone. Hidden in the app (`places.closed_at`) on Jesse's yes; one check only (BP app watch-every-place 32).

## Scenic Specialties Landscape Professionals
```yaml
id: scenic-specialties-landscape-professiona
status: active
tier: watched
category: "home_service"
place_type: "Business"
address: "31101 County Road 133"
at: [45.57467, -94.29433]  # the Census geocoder's point; the state's address point is 53 m off (two checks, watch-every-place 60)
phone: "+13203637479"
aka: ["Pond Shop", "Scenic Specialties Landscape"]
added_by: agent:town-verify
sources:
  - url: https://www.scenicspecialties.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-02: Live website with a 2026 footer and news posts from January 2026, at the same address.. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Scherer Trucking and Sons
```yaml
id: scherer-trucking-sons
status: active
tier: watched
category: "travel_and_transportation"
place_type: "Business"
address: "1007 E Minnesota St"
at: [45.56623, -94.30169]  # Overture's point; the Census geocoder's is 122 m off (two checks, watch-every-place 60)
phone: "+13203638846"
added_by: agent:town-verify
sources:
  - url: https://scherertrucking.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 4:30 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Schwegel's Landscaping & Tree Service
```yaml
id: schwegels-landscaping-tree-service
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://schwegelsllc.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 7 PM). Named by its own website, http://www.schwegelsllc.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). No Facebook page (2026-11-15): its site's only Facebook link is its WordPress theme's default, facebook.com/WordPresscom; none found by search (BP app watch-every-place 27).

## Scott Investigation
```yaml
id: scott-investigation
status: active
tier: watched
category: "financial_service"
place_type: "Business"
address: "9047 Crestview Dr"
at: [45.60041, -94.2953]  # Overture's point; the Census geocoder's is 29 m off (two checks, watch-every-place 60)
phone: "(320) 363-7559"
added_by: agent:town-verify
sources:
  - url: https://www.piscott.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.92). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Seed to Glass
```yaml
id: seed-to-glass
status: proposed
tier: listed
category: "hardware_home_and_garden_store"
place_type: "Business"
phone: "+13203183316"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Google Maps lists it, not closed (Open 24 hours). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Semi Legal Service
```yaml
id: semi-legal-service
status: proposed
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: Loc8NearMe lists Semi Legal Service, truck repair at 30890 County Road 2, St. Joseph; it shares phone and address with HD Specialties LLC.. Named by loc8nearme.com (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Sentry Bank
```yaml
id: sentry-bank
status: active
tier: watched
category: "bank_or_credit_union"
place_type: "Business"
address: "400 4th Ave NE"
phone: "+13203637721"
aka: ["First State Bank of St. Joseph"]
added_by: agent:town-verify
sources:
  - url: https://mysentrybank.com/about/blog/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5:30 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Serenity Place on 7th
```yaml
id: serenity-place-on-7th
status: active
tier: watched
category: "senior_living_facility"
place_type: "Business"
address: "329 7th Ave SE"
at: [45.55942, -94.30723]  # Overture's point; the Census geocoder's is 50 m off (two checks, watch-every-place 60)
phone: "+13202713400"
added_by: agent:town-verify
sources:
  - url: https://serenityon7.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open 24 hours). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Shamrock Leathers
```yaml
id: shamrock-leathers
status: active
tier: watched
place_type: "Business"
address: "9722 320th Street"
phone: "(320) 363-7441"
added_by: agent:town-verify
sources:
  - url: https://www.shamrockleathers.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. Verified 2026-10-02: Active Shopify store at shamrockleathers.com selling trapshooting gear; Yelp listing at same address updated August 2026.. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Sisters & Company
```yaml
id: sisters
status: retired
tier: listed
category: "second_hand_store"
place_type: "Business"
address: "31 W Minnesota St"
at: [45.56459, -94.31931]  # Overture's point; the Census geocoder's is 25 m off (two checks, watch-every-place 60)
phone: "+13202829598"
aka: ["Sisters & Co. Consignment Boutique"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 4:30 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-12-09: likely closed: nothing after its 2014 opening story; no website or Facebook page (Unknown in the Dec 4 data audit). Hidden in the app (`places.closed_at`), Jesse's yes (BP app come-back 04).

## Six · Twelve Boutique
```yaml
id: six-twelve-boutique
status: proposed
tier: listed
category: "shopping"
place_type: "Business"
address: "11 N College Ave"
at: [45.56487, -94.31817]  # Overture's point; the Census geocoder's is 8 m off (two checks, watch-every-place 60)
phone: "+13202375683"
added_by: agent:town-verify
sources:
  - url: http://www.sixtwelveboutique.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-02: Its Square website, updated Sept 2026, lists the store at 11 College Ave N with hours and phone 320-237-5683 (sister gift shop Gifted at 13 W Minnesota St).. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Snap Fitness
```yaml
id: snap-fitness
status: active
tier: watched
category: "gym"
place_type: "Business"
address: "708 Elm St E"
at: [45.56846, -94.30829]  # Overture's point; the Census geocoder's is 64 m off (two checks, watch-every-place 60)
phone: "+13203637757"
aka: ["Snap Fitness St. Joseph", "St. Joseph, MN"]
added_by: agent:town-verify
sources:
  - url: https://www.snapfitness.com/us/blog
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open 24 hours). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Sojourn Counseling Group
```yaml
id: sojourn-counseling-group
status: proposed
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: Own site and the state Help Me Connect directory list the St. Joseph office at 111 College Ave N, Door 2.. Named by sojourncounselinggroup.com; MN Dept of Health Help Me Connect (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Solar Nails of St Joseph
```yaml
id: solar-nails-of-st-joseph
status: proposed
tier: listed
category: "personal_or_beauty_service"
place_type: "Business"
address: "710 Co Rd 75 #107"
phone: "+13202713117"
aka: ["J L Nails"]
added_by: agent:town-verify
sources:
  - url: https://solarnailsmn.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 9 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Sound Connection
```yaml
id: sound-connection
status: active
tier: watched
category: "automotive_service"
place_type: "Business"
address: "8055 County Road 75"
at: [45.5589, -94.27221]  # Overture's point; the state's address point is 293 m off (two checks, watch-every-place 60)
phone: "3202711916"
added_by: agent:town-verify
sources:
  - url: https://www.soundconnectioninc.com/pages/blog
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.97). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Spectrum Supply Co
```yaml
id: spectrum-supply
run_by: https://dacotahpaper.com/
status: active
tier: watched
category: "hardware_home_and_garden_store"
place_type: "Business"
address: "700 15th Ave NE"
at: [45.5716, -94.29598]  # Overture's point; the Census geocoder's is 121 m off (two checks, watch-every-place 60)
phone: "3202533305"
added_by: agent:town-verify
sources:
  - url: https://dacotahpaper.com/blog/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## St. Cloud Acoustics
```yaml
id: st-cloud-acoustics
status: active
tier: watched
category: "hardware_home_and_garden_store"
place_type: "Business"
address: "833 19th Ave NE"
at: [45.57491, -94.29269]  # Overture's point; the Census geocoder's is 25 m off (two checks, watch-every-place 60)
phone: "8552082830"
added_by: agent:town-verify
sources:
  - url: https://www.stcloudacoustics.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Overture lists it open (confidence 0.93). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## St Joe Mini-Storage
```yaml
id: st-joe-mini-storage
status: proposed
tier: listed
category: "storage_facility"
place_type: "Business"
address: "8480 Co Rd 75"
at: [45.56292, -94.28315]  # Overture's point; the Census geocoder's is 24 m off (two checks, watch-every-place 60)
phone: "+13203634953"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: St. Joe Mini-Storage, LLC is active/in good standing (renewed January 2025) and the site appears in current Overture place data.. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## St Joe Sand & Gravel
```yaml
id: st-joe-sand-gravel
status: proposed
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: Federal motor-carrier record lists St. Joseph Sand & Gravel, LLC on County Road 2 with the same phone, status active (record data from 2021); no closure sign.. Named by USDOT/FMCSA carrier registry (USDOT 2884266, St. Joseph Sand & Gravel, LLC, same phone 320-363-4953) (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## St. Joseph Equine Clinic
```yaml
id: st-joseph-equine-clinic
status: proposed
tier: listed
category: "animal_or_pet_service"
place_type: "Business"
address: "809 County Road 75"
phone: "+13203634908"
aka: ["St. Joseph Cold Spring Vet"]
added_by: agent:town-verify
sources:
  - url: https://www.cssjpvets.com/st-joseph-equine-clinic/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 4 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website moved 2026-10-19: http://saintjosephequineclinic.com/ no longer opens; https://www.cssjpvets.com/st-joseph-equine-clinic/ is its site now (found by search; not opened from the Mac, whose network filter blocked it that day) (place-photos 07, Jesse's yes).

## St Joseph Laundromat
```yaml
id: st-joseph-laundromat
status: proposed
tier: listed
category: "laundry_service"
place_type: "Business"
address: "31 West MN Street"
at: [45.56457, -94.31931]  # Overture's point; the Census geocoder's is 25 m off (two checks, watch-every-place 60)
phone: "+13203634953"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 9 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## St Joseph Plumbing Heating & Irrigation
```yaml
id: st-joseph-plumbing-heating-irrigation
status: retired
tier: watched
category: "home_service"
place_type: "Business"
address: "217 16th Ave SE"
at: [45.56235, -94.29656]  # Overture's point; the Census geocoder's is 22 m off (two checks, watch-every-place 60)
phone: "(320) 363-7224"
aka: ["St. Joseph Plumbing & Heating"]
added_by: agent:town-verify
sources:
  - url: http://stjosephplumbing.com
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open now). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).
Retired 2026-12-04: closed: its owner since 1967, Nicholas Froehle, died Oct. 6, 2015 (Newsleaders obituary), no trace since (two agent checks agreed; BP app data-audit 03).

## St. Stephen Storage
```yaml
id: st-stephen-storage
status: proposed
tier: listed
place_type: "Business"
address: "9301 Tallow Road"
at: [45.67737, -94.30111]  # the Census geocoder's point; the state's address point is 15 m off (two checks, watch-every-place 60)
phone: "(320) 654-0850"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: St. Stephen Storage, LLC is in good standing with its 2026 annual renewal filed at this address.. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Heymans Design
```yaml
id: heymans-design
status: proposed
tier: listed
place_type: "Business"
address: "29641 95th Ave"
phone: "(320) 363-0132"
aka: ["Steve Heyman's Word & Design"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Google Maps listing (via Composio search), same address and phone, listed as Heymans Design, open. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Steve's Landscape Service
```yaml
id: steves-landscape-service
status: retired
tier: listed
place_type: "Business"
address: "29641 95th Avenue"
phone: "(320) 333-5931"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Google Maps lists it open at the same address and phone; its LLC ended in 2018, so it likely runs without one. Unreviewed — tier `listed`, so it publishes nothing until promoted.
2026-12-04: renamed from Steve's Landscape Service: prairie-scapes.com names Steve Heymans with the same phone and address; two agent checks agreed (BP app data-audit 03).
Retired 2027-01-01: the same business as `prairiescapes` (same address, website and Facebook); its About moved there and its app page is closed (BP app data-audit-2027-01).

## StorageLink
```yaml
id: storagelink
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.storagelink.net/locations/saint-joseph-mn-56374/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 10 PM). Named by its own website, https://www.storagelink.net/locations/saint-joseph-mn-56374/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Strack Construction Co Inc
```yaml
id: strack-construction
status: active
tier: watched
category: "building_or_construction_service"
place_type: "Business"
address: "715 15th Ave NE"
at: [45.57192, -94.29779]  # Overture's point; the Census geocoder's is 76 m off (two checks, watch-every-place 60)
phone: "13202515933"
added_by: agent:town-verify
sources:
  - url: https://strackco.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 4 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Straight And Square Distributing Llc
```yaml
id: straight-square-distributing
status: active
tier: watched
category: "vehicle_parts_store"
place_type: "Business"
address: "30659 Pearl Dr  Ste 3"
at: [45.56909, -94.27653]  # Overture's point; the Census geocoder's is 37 m off (two checks, watch-every-place 60)
phone: "13203634107"
added_by: agent:town-verify
sources:
  - url: https://straight-square.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.75). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Styledbykyliep
```yaml
id: styledbykyliep
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://styledbykyliep.glossgenius.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Closed · Opens 10 AM Mon). Named by its own website, https://styledbykyliep.glossgenius.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Sunset Manufacturing / Sunset Equipment
```yaml
id: sunset-manufacturing-sunset-equipment
status: active
tier: watched
category: "b2b_service"
place_type: "Business"
address: "417 1st Ave NE"
at: [45.56899, -94.31728]  # Overture's point; the Census geocoder's is 63 m off (two checks, watch-every-place 60)
phone: "18003283841"
aka: ["Sunset Equipment And Supply", "Sunset Equipment Supply", "Sunset Equipment and Supply", "Sunset Manufacturing Co"]
added_by: agent:town-verify
sources:
  - url: https://www.sunset-eq.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 4:30 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## T & R Glass & Woodworks
```yaml
id: t-r-glass-woodworks
status: proposed
tier: listed
category: "specialty_store"
place_type: "Business"
address: "104 Hill St W"
at: [45.55134, -94.31799]  # Overture's point; the Census geocoder's is 85 m off (two checks, watch-every-place 60)
phone: "+13203631486"
added_by: agent:town-verify
sources:
  - url: http://www.trglassandwoodworks.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Overture lists it open (confidence 0.92). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Tamarack Materials
```yaml
id: tamarack-materials
status: active
tier: watched
category: "hardware_home_and_garden_store"
place_type: "Business"
address: "31068 County Road 133"
at: [45.57418, -94.29458]  # Overture's point; the state's address point is 57 m off (two checks, watch-every-place 60)
phone: "3203634442"
aka: ["Tamarack Materials Northland"]
added_by: agent:town-verify
sources:
  - url: https://tamarackmaterials.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 4 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Tanner Systems Inc
```yaml
id: tanner-systems
status: active
tier: watched
category: "manufacturer"
place_type: "Business"
address: "625 19th Ave NE"
at: [45.57102, -94.29327]  # Overture's point; the Census geocoder's is 112 m off (two checks, watch-every-place 60)
phone: "+18004616454"
added_by: agent:town-verify
sources:
  - url: https://tannersystems.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Overture lists it open (confidence 0.92). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Tastefully Simple Independent Consultant Lori Tiffany
```yaml
id: tastefully-simple-independent-consultant
status: retired
tier: watched
category: "professional_service"
place_type: "Business"
address: "9634 Wildwood Dr"
phone: "(320) 363-1009"
aka: ["Tastefully Simple Independent"]
added_by: agent:town-verify
sources:
  - url: https://www.tastefullysimple.com
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Overture lists it open (confidence 0.92). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). Retired 2026-11-16: not a place: a home seller for a national brand, no storefront; Google doesn't list it. Hidden in the app (`places.closed_at`); two separate checks agreed (Google Maps and web research), Jesse's yes (BP app watch-every-place 32).

## TCC Materials
```yaml
id: tcc-materials
status: active
tier: watched
category: "manufacturer"
place_type: "Business"
address: "8646 Ridgewood Rd"
at: [45.56882, -94.28946]  # Overture's point; the state's address point is 276 m off (two checks, watch-every-place 60)
phone: "13203634671"
aka: ["Borgert Products Inc", "Bremix", "King of Hearths", "Amcon Block & Precast"]
added_by: agent:town-verify
sources:
  - url: https://www.tccmaterials.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 4 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Teddy Bear Family Daycare
```yaml
id: teddy-bear-family-daycare
status: proposed
tier: listed
place_type: "Business"
address: "27 4th Avenue SE"
phone: "(320) 363-1093"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Owner Jenifer Schmitz's family child care license 235737 (listed as Teddybear Daycare) is active, renewed 1/1/2026, reviewed 4/29/2026, now at 425 7th Ave SE.. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Terwey Brothers
```yaml
id: terwey-brothers
status: proposed
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: Farm partnership at this address listed in a farmers' directory with USDA dairy/crop payments; no sign of closing.. Named by StarvingFarmer.com Farmers' Directory (Terwey Brothers Prtn, Arnold & Jacob Terwey, 11468 282nd St); SubsidyLookup USDA payment records (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Thunder Valley Classic Cars Inc.
```yaml
id: thunder-valley-classic-cars
status: proposed
tier: listed
place_type: "Business"
aka: ["Thunder Valley Performance"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: Facebook page (facebook.com/1478722339012678), MapQuest and Speed Shop Source list it at 9778 385th St, St. Joseph.. Named by Facebook page; MapQuest; Speed Shop Source (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## TMT Integrity Flooring, LLC
```yaml
id: tmt-integrity-flooring
status: proposed
tier: listed
category: "hardware_home_and_garden_store"
place_type: "Business"
address: "13127 County Road 160"
phone: "+13203637926"
aka: ["TMT Vintage LLC"]
added_by: agent:town-verify
sources:
  - url: http://www.floorguy.net
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.92). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Traut Companies
```yaml
id: traut-companies
status: active
tier: watched
category: "water_utility_provider"
place_type: "Business"
address: "32640 County Road 133"
at: [45.59509, -94.26818]  # Overture's point; the state's address point is 102 m off (two checks, watch-every-place 60)
phone: "+13202515090"
added_by: agent:town-verify
sources:
  - url: https://trautcompanies.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Truck Accessories Direct
```yaml
id: truck-accessories-direct
aka: ["North Central Distributing"]
status: proposed
tier: listed
category: "vehicle_parts_store"
place_type: "Business"
address: "575 15th Ave"
at: [45.5704, -94.29726]  # Overture's point; the Census geocoder's is 33 m off (two checks, watch-every-place 60)
phone: "+13205574394"
added_by: agent:town-verify
sources:
  - url: https://truckaccessoriesdirect.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Truck & Trailer 24HR Mobile Repair
```yaml
id: truck-trailer-24hr-mobile-repair
status: proposed
tier: listed
category: "agricultural_service"
place_type: "Business"
address: "30890 County Road 2"
at: [45.57184, -94.33473]  # Overture's point; the state's address point is 34 m off (two checks, watch-every-place 60)
phone: "3202913202"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Overture lists it open (confidence 0.92). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## True Freedom Physical Therapy
```yaml
id: true-freedom-physical-therapy
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.truefreedomphysicaltherapy.com/blog-feed.xml
    kind: rss
    method: fetch
    trust: official
  - url: https://www.truefreedomphysicaltherapy.com/event-registration
    kind: website
    method: fetch
    trust: official
at: [45.56554, -94.3221]
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Named by its own website, https://truefreedomphysicaltherapy.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Two Bits Mens Grooming Salon
```yaml
id: two-bits-mens-grooming-salon
status: active
tier: watched
category: "personal_or_beauty_service"
place_type: "Business"
address: "21 1st Ave NW"
at: [45.5649, -94.32009]  # Overture's point; the Census geocoder's is 19 m off (two checks, watch-every-place 60)
phone: "+13204692861"
added_by: agent:town-verify
sources:
  - url: https://www.twobitsgrooming.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 3 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Underground Water Locating
```yaml
id: underground-water-locating
status: active
tier: watched
place_type: "Business"
address: "28391 Kelp Road"
phone: "(320) 363-7564"
aka: ["James Kuebelbeck Water Loc Service"]
added_by: agent:town-verify
sources:
  - url: https://undergroundwaterlocating.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. Verified 2026-10-02: Google Maps listing (via Composio search), same address and phone, listed open. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Unwind
```yaml
id: unwind
status: proposed
tier: listed
category: "complementary_and_alternative_medicine"
place_type: "Business"
address: "19 Ash St E"
at: [45.5667, -94.31834]  # Overture's point; the Census geocoder's is 75 m off (two checks, watch-every-place 60)
phone: "+13203044873"
aka: ["Unwind: Craniosacral, Myofascial, Lactation Clinic", "Unwind: Collaborative Healing Center"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Google Maps lists it, not closed (Closed · Opens 9 AM Thu). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## V-Twin Tavern
```yaml
id: v-twin-tavern
status: retired
tier: listed
category: "bar"
place_type: "Business"
address: "520 7th Ave SE"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Overture lists it open (confidence 0.86). Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-11-16: not a place: no sign it ever existed, the address is on a street of houses; Google doesn't list it. Hidden in the app (`places.closed_at`); two separate checks agreed (Google Maps and web research), Jesse's yes (BP app watch-every-place 32).

## Verizon Wireless Zone
```yaml
id: verizon-wireless-zone
status: retired
tier: listed
category: "electronics_store"
place_type: "Business"
address: "710 County Road 75 E Ste 105"
phone: "3203634562"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Overture lists it open (confidence 0.85). Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-10-17 on Jesse's yes: the same place as `millstream-communications` (Millstream Communications runs this store: same phone and building); its name is in that entry's aka.

## Victory Nutrition
```yaml
id: victory-nutrition
status: retired
tier: listed
place_type: "Business"
address: "14 College Ave N Ste B"
at: [45.56509, -94.31807]  # Overture's point; the Census geocoder's is 7 m off (two checks, watch-every-place 60)
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.85). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website dropped 2026-10-19: https://victory-nutrition.business.site/ is gone: Google closed its business.site sites. The place stays (place-photos 07, Jesse's yes).
Retired 2026-12-04: closed: the building's sale listing (Dec 3, 2026) has Suite B leased to Wandering Cow Ice Cream Shop (two agent checks agreed; BP app data-audit 03).

## Viking Log Furniture
```yaml
id: viking-log-furniture
status: active
tier: watched
place_type: "Business"
aka: ["Viking Industries"]
added_by: agent:town-verify
sources:
  - url: https://vikinglogfurniture.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 4:30 PM). Named by its own website, https://www.vikinglogfurniture.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Vista Apartments
```yaml
id: vista-apartments
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.move2vista.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Named by its own website, http://www.move2vista.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Von Meyer Publishing Inc
```yaml
id: von-meyer-publishing
status: proposed
tier: listed
place_type: "Business"
address: "209 E Cedar Street"
phone: "(320) 363-4195"
aka: ["Music & Dance News"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Google Maps listing (via Composio search), same address and phone, listed open. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## W Gohman Construction Co
```yaml
id: w-gohman-construction
aka: ["Artistic Stone & Concrete"]
status: active
tier: watched
category: "home_service"
place_type: "Business"
address: "815 County Road 75"
phone: "+13203637781"
added_by: agent:town-verify
sources:
  - url: https://wgohman.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 5 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Watab Inc-Environmental
```yaml
id: watab-environmental
status: proposed
tier: listed
place_type: "Business"
address: "14234 Fruit Farm Road"
phone: "(320) 363-1300"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Watab Inc. active in MN SOS, annual renewal filed 1/16/2026; watab.net is live with this address.. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## We Haul For You
```yaml
id: we-haul-for-you
status: proposed
tier: listed
place_type: "Business"
address: "PO Box 75"
phone: "(320) 250-2855"
aka: ["We Haul"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Google Maps listing (via Composio search), same phone, open, 198 reviews. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Wendy Loso
```yaml
id: wendy-loso
run_by: central-mn-realty
status: active
tier: watched
category: "real_estate_service"
place_type: "Business"
address: "111 College Ave N"
at: [45.56645, -94.31919]  # Overture's point; the Census geocoder's is 60 m off (two checks, watch-every-place 60)
phone: "+13209805920"
aka: ["Wendy Loso Central MN Realty"]
inside: central-mn-realty
added_by: agent:town-verify
sources:
  - url: https://www.centralmnrealty.com/team/wendy-loso/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open 24 hours). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). Inside `central-mn-realty` since 2026-11-19: a Realtor at Central MN Realty's St. Joseph office (centralmnrealty.com/real-estate-agents/); two separate checks agreed (BP app place-pages 09).

## West Apartments
```yaml
id: west-apartments
status: active
tier: watched
category: "real_estate_service"
place_type: "Business"
address: "710 County Road 75"
at: [45.56113, -94.3214]  # Overture's point; OpenStreetMap's 'West Apartments' is 27 m off (two checks, watch-every-place 60)
phone: "+13202711222"
added_by: agent:town-verify
sources:
  - url: https://east-westrealty.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.5). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## West Suburban Tree Care
```yaml
id: west-suburban-tree-care
status: active
tier: watched
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: https://www.westsuburbantreecare.com/specials/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 7 PM). Named by its own website, https://westsuburbantreecare.com/ (ADR-016). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Whitby Gift Shop & Gallery
```yaml
id: whitby-gift-shop-gallery
status: proposed
tier: listed
place_type: "Business"
address: "104 Chapel Lane"
at: [45.56273, -94.32029]  # the Census geocoder's point; the state's address point is 103 m off (two checks, watch-every-place 60)
phone: "(320) 363-7113"
aka: ["Art and Heritage Place | Whitby Gift Shop and Gallery/Haehn Museum"]
inside: benedict-of-of-order-sisters-st
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: Saint Benedict's Monastery site lists current hours (Tue-Sat) and same phone for the shop.. Unreviewed — tier `listed`, so it publishes nothing until promoted. Inside `benedict-of-of-order-sisters-st` since 2026-11-19: the monastery's Art and Heritage Place houses Whitby Gift Shop (sbm.osb.org/?p=36910); two separate checks agreed (BP app place-pages 09).

## The Whole You Wellness Collective
```yaml
id: whole-you-wellness-collective
status: active
tier: watched
category: "complementary_and_alternative_medicine"
place_type: "Business"
address: "32 1st Ave NW #72"
at: [45.56549, -94.31991]  # Overture's point; the Census geocoder's is 30 m off (two checks, watch-every-place 60)
phone: "+13204062888"
aka: ["The Whole You Wellness Collective-Trisha Kubasek LLC"]
added_by: agent:town-verify
sources:
  - url: https://thewholeyouwellnesscollective.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-02: Live website lists the St. Joseph address, founder Trisha Kubasek and current services.. Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Wildwood Ranch Maple Syrup
```yaml
id: wildwood-ranch-maple-syrup
status: proposed
tier: listed
category: "farm"
place_type: "Business"
address: "29709 Kipper Rd"
at: [45.5528, -94.36812]  # Overture's point; the Census geocoder's is 71 m off (two checks, watch-every-place 60)
phone: "3202487784"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Overture lists it open (confidence 0.86). Unreviewed — tier `listed`, so it publishes nothing until promoted. Phone 320-248-7784 from KNSI (2026-03-19, Shelly Carlson); Minnesota Grown lists 320-363-7784. Open only for its late-March sugar-shack tours (knsiradio.com/?p=818065). Not watched: Busy-place research 2026-11-15 (BP app watch-every-place 30) scored it 1 and 2 of 10, both 5 or below: No website; its March tours come through its Facebook and Stearns County, both already read.

## Winston's Doggy Motel
```yaml
id: winstons-doggy-motel
status: proposed
tier: listed
place_type: "Business"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: Pet directories list Winston's Doggy Motel at 809 County Road 75, St. Joseph, 320-363-7917; no closure found.. Named by dogdog.org; petgroominginfo.com (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Winters Family Chiropractic
```yaml
id: winters-family-chiropractic
status: retired
tier: watched
category: "complementary_and_alternative_medicine"
place_type: "Business"
address: "1511 E Minnesota St"
at: [45.566, -94.29697]  # Overture's point; the Census geocoder's is 23 m off (two checks, watch-every-place 60)
phone: "+13202020284"
added_by: agent:town-verify
sources:
  - url: https://www.wintersfamilychiro.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Closes soon · 1 PM · Opens 12 PM Wed). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).
Retired 2026-12-04: its own home page says 'OUR SAINT JOSEPH PRACTICE IS NOW CLOSED'; Dr. Mark Winters practices only in Sauk Centre. App page hidden 2026-11-29 (BP app data-audit 03 PL-08, Jesse's yes).

## Yamry Construction
```yaml
id: yamry-construction
status: active
tier: watched
category: "home_service"
place_type: "Business"
address: "33117 CR-2"
at: [45.6031, -94.30186]  # Overture's point; the Census geocoder's is 207 m off (two checks, watch-every-place 60)
phone: "+13203634159"
added_by: agent:town-verify
sources:
  - url: https://yamryconstruction.com/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 7 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## Grey Face Rescue & Retirement
```yaml
id: grey-face-rescue-retirement
status: active
tier: watched
category: "animal_or_pet_service"
place_type: "Community group"
address: "30593 Pearl Dr"
at: [45.56858, -94.27774]  # Overture's point; the Census geocoder's is 125 m off (two checks, watch-every-place 60)
phone: "+13202246156"
added_by: agent:town-verify
sources:
  - url: http://www.greyfacerescue.org/
    kind: website
    method: fetch
    trust: official
venue_at:
  "Just Peachy Collective": [45.75509, -94.22207]
  "just peachy collective": [45.75509, -94.22207]
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Closed · Opens 5 PM Mon). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## St Joe Rod and Gun Club
```yaml
id: st-joe-rod-gun-club
status: active
tier: watched
category: "social_or_community_service"
place_type: "Community group"
address: "29495 Kraemer Lake Rd"
at: [45.55178, -94.35861]  # Overture's point; the Census geocoder's is 121 m off (two checks, watch-every-place 60)
aka: ["St. Joe Rod and Gun Club boat launch"]
added_by: agent:town-verify
sources:
  - url: https://stjoerodandgunclub.org/events/?ical=1
    kind: ical
    method: fetch
    trust: official
  - url: https://stjoerodandgunclub.org/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 9 PM). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## St. Joseph Community Food Shelf
```yaml
id: st-joseph-community-food-shelf
status: proposed
tier: listed
category: "food_bank"
place_type: "Community group"
address: "18 E Birch St"
at: [45.56716, -94.31814]  # Overture's point; the Census geocoder's is 168 m off (two checks, watch-every-place 60)
phone: "+14782132700"
added_by: agent:town-verify
sources:
  - url: https://st-joseph-community-food-shelf.square.site/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Closed · Opens 1 PM Tue). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## St. Joseph Lions Club
```yaml
id: st-joseph-lions-club
status: active
tier: watched
category: "social_or_community_service"
place_type: "Community group"
added_by: agent:nothing-scheduled
sources:
  - url: https://www.facebook.com/stjoelion
    kind: facebook
    method: search_snippet
    trust: official
  - url: https://e-clubhouse.org/sites/stjosephmn/calendar.php
    kind: website
    method: fetch
    trust: official
```
Notes: Watched since 2026-11-21: Jesse ticked its e-clubhouse.org calendar on the nothing-scheduled walk's list (ADR-022, BP app nothing-scheduled 04); the calendar is current again (Holiday Extravaganza board meeting, Dec 1, 2026). Added 2026-11-16 (BP app nothing-scheduled 08). No address: it is a Group, not a Place, and meets at the Lions Building in Millstream Park. The Group's `clubs.own_entry_id` is this entry, so an Event the social watch reads from this page names the Lions Club on its card. The Facebook page is not watched: the 2026-11-21 read found no post with a date and a time.

## Tour of Saints (run by Bicycle Alliance of Minnesota)
```yaml
id: tour-of-saints-run-by-bicycle-alliance-o
status: proposed
tier: listed
place_type: "Community group"
address: "524 College Ave S, St. Joseph, MN 56374"
at: [45.55572, -94.31678]  # the Census geocoder's point; the state's address point is 122 m off (two checks, watch-every-place 60)
phone: "(320) 363-1311"
aka: ["Tour Of Saints Cycling Assn"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: tourofsaints.com now redirects to BikeMN, which runs the ride from the St. Ben's Athletic Complex; 2026 ride held, 2027 set for July 18.. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Baha'i Faith Baha'is-Stearns
```yaml
id: bahai-faith-bahais-stearns
status: proposed
tier: listed
place_type: "Church"
address: "29422 Kiwi Court"
at: [45.55126, -94.30006]  # the Census geocoder's point; the state's address point is 74 m off (two checks, watch-every-place 60)
phone: "(320) 363-4479"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: The Stearns County Bahá'í community is still listed on bahai.us (contact via the national office); 29422 Kiwi Ct is a private home, not a public venue.. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Redeeming Love Lutheran Church
```yaml
id: redeeming-love-lutheran-church
status: proposed
tier: listed
category: "christian_place_of_worship"
place_type: "Church"
added_by: agent:town-verify
sources:
  - url: http://redeeminglovelutheranchurch.placeweb.site
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.57). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Resurrection Lutheran Church
```yaml
id: resurrection-lutheran-church
status: active
tier: watched
category: "christian_place_of_worship"
place_type: "Church"
address: "610 County Road 2"
phone: "+13203634232"
added_by: agent:town-verify
sources:
  - url: https://rlcstjoe.com/calendar/
    kind: website
    method: fetch
    trust: official
at: [45.57133, -94.31736]
venue_at:
  "610 county rd 2": [45.57133, -94.31736]
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Overture lists it open (confidence 1.0). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## St John the Baptist Parish
```yaml
id: st-john-baptist-parish
status: proposed
tier: listed
category: "christian_place_of_worship"
place_type: "Church"
address: "14241 Fruit Farm Rd"
phone: "+13203632569"
aka: ["St. John the Baptist Church", "St. John's Parish Center"]
added_by: agent:town-verify
sources:
  - url: https://www.benedictinecatholiccommunities.org/saint-john-the-baptist
    kind: website
    method: fetch
    trust: official
at: [45.58365, -94.40224]  # Overture's point; the Census geocoder's is 70 m off (two checks, watch-every-place 60). The parish center is on its grounds.
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Overture lists it open (confidence 0.92). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website moved 2026-10-19: https://stjohnthebaptistparish.org/ no longer opens; https://www.benedictinecatholiccommunities.org/saint-john-the-baptist is its site now (found by search; not opened from the Mac, whose network filter blocked it that day; the old domain's name servers stopped answering by 2026-10-16) (place-photos 07, Jesse's yes). Not watched: Busy-place research 2026-11-15 (BP app watch-every-place 30) scored it 1 and 2 of 10, both 5 or below: Its calendar page is an empty placeholder and its flyers are images; Church Center, the diocese paper and its Facebook already cover it.

## Sacred Heart Parish in Sauk Rapids
```yaml
id: sacred-heart-parish-sauk-rapids
status: active
tier: listed
category: "christian_place_of_worship"
place_type: "Church"
address: "2875 10th Ave NE, Sauk Rapids, MN 56379"
added_by: agent:claude
sources:
  - url: https://www.sacredheartsaukrapids.org/
    kind: website
    method: fetch
    trust: official
```
Notes: Added 2026-12-28 on Jesse's yes (BP app town-feed 104), so its Events carry its own logo; it has no page in the app. The diocese's calendar calls it "Sacred Heart Church" (`host_entries`). No `aka` for that name, nor a comma in this one, on purpose: a name is matched up to its comma, and Freeport's Sacred Heart would land here. The address is its own site's.

## Greater Minnesota Mentoring Academy
```yaml
id: greater-minnesota-mentoring-academy
status: retired
tier: listed
category: "education"
place_type: "School / college"
address: "111 College Ave N Ste 9"
at: [45.56653, -94.31892]  # Overture's point; the Census geocoder's is 54 m off (two checks, watch-every-place 60)
phone: "+10123456789"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Overture lists it open (confidence 0.92). Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-12-09: likely closed: its GiveMN page now shows OneCommunity Alliance in St. Cloud (Unknown in the Dec 4 data audit). Hidden in the app (`places.closed_at`), Jesse's yes (BP app come-back 04).

## Kidstop
```yaml
id: kidstop
status: active
tier: watched
category: "day_care_center"
place_type: "School / college"
address: "1300 Jade Rd"
at: [45.54218, -94.305]  # Overture's point; the Census geocoder's is 273 m off (two checks, watch-every-place 60)
phone: "(320) 363-4737"
aka: ["Kids Stop"]
inside: kennedy-community-school
run_by: https://www.bgcmn.org/
added_by: agent:town-verify
sources:
  - url: https://www.bgcmn.org/events/
    kind: website
    method: fetch
    trust: official
  - url: https://www.bgcmn.org/news/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Overture lists it open (confidence 0.92). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). Inside `kennedy-community-school` since 2026-11-19: the Boys & Girls Clubs' before- and after-school care held at Kennedy Community School, 1300 Jade Rd (bgcmn.org/kidstop/); two separate checks agreed (BP app place-pages 09). Its club's Facebook page (facebook.com/BGCMN, the whole region's) read weekly since 2026-12-20: Jesse's yes. 2026-12-23 (BP app news 04): facebook.com/BGCMN is the Boys & Girls Clubs of Central Minnesota's own, not this place's, and is filed under `boys-girls-clubs-of-central-minnesota` in the social watch's list; its posts wear that name. `run_by` still gives Kidstop the club's logo.

## Lillian Leonard Primary
```yaml
id: lillian-leonard-primary
status: retired
tier: listed
category: "elementary_school"
place_type: "School / college"
address: "124 1st Ave SE"
at: [45.56304, -94.31548]  # Overture's point; the Census geocoder's is 32 m off (two checks, watch-every-place 60)
phone: "+13202917099"
inside: academy-little-saints
added_by: agent:town-verify
sources:
  - url: http://www.LillianLeonardPrimary.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.9). Unreviewed — tier `listed`, so it publishes nothing until promoted. Inside `academy-little-saints` since 2026-11-19: held in Little Saints Academy's building (The Newsleaders, 2017, thenewsleaders.com/?p=108362); neither check found proof it still runs after 2017; two separate checks agreed (BP app place-pages 09). Retired 2026-12-09: likely closed: nothing after its 2017 opening story; Little Saints Academy no longer names it (Unknown in the Dec 4 data audit). Hidden in the app (`places.closed_at`), Jesse's yes (BP app come-back 04).

## Meyer Farm Project
```yaml
id: meyer-farm-project
status: active
tier: watched
place_type: "School / college"
address: "29482 Co Rd 121"
at: [45.55083, -94.31489]  # Overture's point; the Census geocoder's is 156 m off (two checks, watch-every-place 53)
phone: "+13208280019"
added_by: agent:town-verify
sources:
  - url: https://meyerfarmproject.com/feed/
    kind: rss
    method: fetch
    trust: official
  - url: https://meyerfarmproject.com/events/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.78). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## St. Joseph Catholic School
```yaml
id: st-joseph-catholic-school
status: active
tier: watched
category: "place_of_learning"
place_type: "School / college"
address: "32 W Minnesota St"
at: [45.56404, -94.31939]  # Overture's point; the Census geocoder's is 46 m off (two checks, watch-every-place 60)
phone: "+13203637769"
aka: ["St Joseph Laboratory School", "St. Joseph Laboratory School"]
added_by: agent:town-verify
sources:
  - url: https://ccsprek12.org/events
    kind: website
    method: fetch
    trust: official
  - url: https://ccsprek12.org/newsletters
    kind: website
    method: fetch
    trust: official
venue_at:
  "The Park Event Center": [45.55219, -94.22243]
  "park event center": [45.55219, -94.22243]
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Overture lists it open (confidence 0.96). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022). 2026-10-14: the old address, stjosephparish.org, now forwards to a parish in Seattle; the school's page is on Catholic Community Schools' site. Its events are at ccsprek12.org/events, shared by every Catholic Community School. 2026-11-09: /news answered 404 since Nov 6 (the site's news is now /newsletters, "News from Our Schools", with St. Joseph's own items among the other schools'; /press-and-news is the same list), so the watched page is /newsletters. 2026-12-23 (BP app news 04): facebook.com/ccsstcloud and Instagram @catholicschools_mn is Catholic Community Schools's own, not this place's, and is filed under `catholic-community-schools` in the social watch's list; its posts wear that name.

## City of St. Joseph Dog Park
```yaml
id: city-of-st-joseph-dog-park
status: proposed
hours_from: website
tier: listed
category: "dog_park"
place_type: "Government"
address: "725 County Rd 75 W"
at: [45.57195, -94.33221]  # Overture's point; the Census geocoder's is 294 m off (two checks, watch-every-place 60)
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 4:30 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted.
2026-12-04: it is in Millstream Park (WJON 2017; the city's park page gives 725 County Rd 75 W); no source backs 31015 County Rd 3. Two agent checks agreed (BP app data-audit 03).
2027-01-01: its hours were City Hall's (8 to 4:30), so they are cleared; `hours_from: website` keeps the monthly hours read off it
until the city gives the park's own (BP app data-audit-2027-01 03).

## St. Joseph Government Center
```yaml
id: st-joseph-government-center
run_by: city-of-st-joseph
aka: ["City Hall", "St. Joseph City Hall"]
address: 75 Callaway St E
phone: "+13203637201"
status: proposed
tier: listed
place_type: "Government"
added_by: agent:town-verify
sources:
  - url: https://www.stjosephmn.gov/
    kind: website
    method: fetch
    trust: official
at: [45.56179, -94.31603]
venue_at:
  "city hall": [45.56179, -94.31603]
  "75 callaway st": [45.56179, -94.31603]
venue_only: true
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 4:30 PM). Named by its own website, https://www.stjosephmn.gov/ (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted. Not watched: Busy-place research 2026-11-15 (BP app watch-every-place 30) scored it 1 and 2 of 10, both 5 or below: City Hall's Events are all the City's own, already read through city-of-st-joseph.

## St. Joseph Maintenance Department
```yaml
id: st-joseph-maintenance-department
status: proposed
tier: listed
place_type: "Government"
address: "500 NW 2nd Avenue"
phone: "(320) 363-7727"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from lakesnwoods.com. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-02: City site lists Public Works/Maintenance (Director Ryan Wensmann) at 75 Callaway St E, phone 320-363-7201.. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## St. Joseph Township Hall
```yaml
id: st-joseph-township-hall
status: proposed
tier: listed
category: "government_office"
place_type: "Government"
address: "935 College Ave S"
at: [45.54837, -94.31705]  # Overture's point; the Census geocoder's is 118 m off (two checks, watch-every-place 60)
phone: "+13203638825"
aka: ["St. Joseph Town Hall"]
added_by: agent:town-verify
sources:
  - url: https://stjosephtownship.org/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 4:30 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website fixed 2026-11-15: sjct.org (and its Facebook page) is St. Joseph Charter Township, Michigan; this township's own site is stjosephtownship.org, which links no social page (BP app watch-every-place 27).

## US Army Reserve Training
```yaml
id: us-army-reserve-training
run_by: https://www.army.mil/reserve
status: proposed
tier: listed
category: "military_site"
place_type: "Government"
address: "110 20th Ave SE"
phone: "+13202517942"
aka: ["Saint Joseph Deers Office"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Google Maps lists it, not closed (Opens soon · 1 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website dropped 2026-10-19: https://rapids-appointments-scheduler.dmdc.osd.mil no longer exists (no DNS record), and was a DoD ID-card appointment scheduler, never this place's site. The place stays (place-photos 07, Jesse's yes).

## City of St. Joseph Archery Range
```yaml
id: city-of-st-joseph-archery-range
status: proposed
tier: listed
place_type: "Park / historic"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: City range at the water-treatment-plant site off Kelp Road opened May 2013; Park Board in 2025 was getting bids for a shelter at the range.. Named by City of St. Joseph Park Board minutes (May 2025); Newsleaders 2013 grand-opening story (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Cloverdale Park
```yaml
id: cloverdale-park
status: proposed
tier: listed
place_type: "Park / historic"
added_by: agent:town-verify
address: "800 Able St E"
phone: "+13203637201"
at: [45.564391, -94.30518]
sources:
  - url: https://www.cityofstjoseph.com/Facilities/Facility/Details/2
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 10 PM). Named by its own website, https://www.cityofstjoseph.com/Facilities/Facility/Details/2 (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Hollow Park Tot Lot
```yaml
id: hollow-park-tot-lot
status: proposed
tier: listed
place_type: "Park / historic"
added_by: agent:town-verify
sources:
  - url: https://www.cityofstjoseph.com/Facilities/Facility/Details/3
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 10 PM). Named by its own website, https://www.cityofstjoseph.com/Facilities/Facility/Details/3 (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Kraemer Lake-Wildwood County Park
```yaml
id: kraemer-lake-wildwood-county-park
run_by: https://www.stearnscountymn.gov/
status: proposed
tier: listed
category: "park"
place_type: "Park / historic"
address: "12857 Co Rd 51"
phone: "+13202556172"
at: [45.55721, -94.37513]  # Overture's point; the Census geocoder's is 157 m off (two checks, watch-every-place 53)
aka: ["Kraemer Lake & Wildwood Park", "Wildwood Park Maple Sugar Shack", "Wildwood park picnic shelter and fishing pier"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Google Maps lists it, not closed (Open · Closes 11 PM). Unreviewed — tier `listed`, so it publishes nothing until promoted. 2026-12-23 (BP app news 04): facebook.com/StearnsCountyParks (every county park's page) is Stearns County's own, not this place's, and is filed under `stearns-county` in the social watch's list; its posts wear that name.

## Lions Park
```yaml
id: lions-park
status: proposed
tier: listed
place_type: "Park / historic"
aka: ["St. Joseph MN Lions Park"]
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from a Google Maps sweep. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-05: The pin sits about 180 m from the Township Hall at 935 College Ave S (Co Rd 121), where the township park's Lions-funded shelter and playground are; officially called St. Joseph Township Park.. Named by Newsleaders 2024-25 St. Joseph Resource Guide and stjosephtownship.org (as St. Joseph Township Park and Shelter); St. Joseph Lions Club projects page (ADR-016). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Art and Heritage Place
```yaml
id: st-benedicts-art-heritage
run_by: benedict-of-of-order-sisters-st
aka: ["Art & Heritage Place", "St Benedicts Art & Heritage"]
status: proposed
tier: listed
category: "museum"
place_type: "Park / historic"
address: "104 Chapel Ln"
at: [45.56333, -94.31971]  # Overture's point; the Census geocoder's is 81 m off (two checks, watch-every-place 60)
phone: "+13203637098"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Overture lists it open (confidence 0.95). Unreviewed — tier `listed`, so it publishes nothing until promoted. Website dropped 2026-10-19: http://www.cityseekr.com/st-joseph/museums-galleries/poi-haehn-museum-934496.html was a cityseekr.com directory page, never the museum's own, and is now filtered as a gambling site. The place stays (place-photos 07, Jesse's yes).
2026-12-04: renamed from St Benedicts Art & Heritage: the monastery's own page heads it 'Art and Heritage Place'; two agent checks agreed (BP app data-audit 03).

## St. Joseph Blockhouse
```yaml
id: st-joseph-blockhouse
status: retired
tier: listed
category: "monument"
place_type: "Park / historic"
address: "190 2nd Ave NW"
added_by: agent:town-verify
sources:
  - url: TODO
    kind: website
    method: submission
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. No URL was found, so this is `submission`: it waits on the owner rather than guessing an address (ADR-007). Verified 2026-10-04: Overture lists it open (confidence 0.95). Unreviewed — tier `listed`, so it publishes nothing until promoted.
Retired 2026-12-15: the same spot as Monument Park: the 1862 blockhouse is gone, and only its early-1940s marker stands, in Monument Park (city facility page; 190 2nd Ave NW is about 25 m from 202 Birch St W). Its name is an aka on monument-park. Two of three agent checks agreed (BP app data-audit 03).

## St Joseph Manufactured Home Community
```yaml
id: st-joseph-manufactured-home-community
status: active
tier: watched
category: "real_estate_service"
place_type: "Park / historic"
address: "407 1st Ave NW"
at: [45.5707, -94.32115]  # Overture's point; the Census geocoder's is 47 m off (two checks, watch-every-place 60)
phone: "+13203631004"
aka: ["W J Properties"]
added_by: agent:town-verify
sources:
  - url: https://www.summitproperties.info/st-joseph-mobile-home-community
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture, lakesnwoods.com. Verified 2026-10-04: Overture lists it open (confidence 0.85). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## St. Joseph Trailhead of Lake Wobegon Trail
```yaml
id: st-joseph-trailhead-of-lake-wobegon-trai
status: active
tier: watched
category: "sports_and_recreation"
place_type: "Park / historic"
address: "605 1st Ave NE"
phone: "+13202939364"
aka: ["Lake Wobegon Trail"]
added_by: agent:town-verify
sources:
  - url: https://lakewobegontrail.com/events/
    kind: website
    method: fetch
    trust: official
at: [45.57008, -94.31773]  # Overture's point; the Lake Wobegon Trail Association's own map has it 17 m off (two checks, watch-every-place 88)
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.98). Watched since 2026-10-15: Jesse approved it in one batch with its picked pages (ADR-022).

## St. Wendel Tamarack Bog Scientific & Natural Area
```yaml
id: st-wendel-tamarack-bog-scientific-natura
run_by: https://www.dnr.state.mn.us/
status: proposed
tier: listed
category: "park"
place_type: "Park / historic"
address: "County Road 4"
phone: "6512595800"
added_by: agent:town-verify
sources:
  - url: http://www.dnr.state.mn.us/snas/detail.html?id=sna02038
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-05 from overture. Verified 2026-10-04: Overture lists it open (confidence 0.85). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## A New Direction
```yaml
id: new-direction
status: proposed
tier: listed
category: "social_or_community_service"
place_type: "Community group"
address: "1140 Elm St E"
at: [45.56852, -94.30213]  # Overture's point; the state's address point is 53 m off (two checks, watch-every-place 60)
phone: "+13202576058"
added_by: agent:town-verify
sources:
  - url: http://anewdirection.info/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-17 from overture. Verified 2026-10-17: Overture lists it open (confidence 0.92). Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Hollow Park
```yaml
id: hollow-park
status: proposed
tier: listed
category: "leisure=park"
place_type: "Park / historic"
address: "207 5th Ave NW"
added_by: agent:place-photos
at: [45.5660231, -94.3266238]
sources:
  - url: https://www.stjosephmn.gov/Facilities/Facility/Details/3
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-18 for BP app place-photos 04 (a picture for every event place). Search's city park (CityParks id hollow-park); its photo is saved under this id. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Monument Park
```yaml
id: monument-park
aka: ["St. Joseph Blockhouse"]
status: proposed
tier: listed
category: "leisure=park"
place_type: "Park / historic"
address: "202 Birch St W"
added_by: agent:place-photos
at: [45.566421, -94.3227439]
sources:
  - url: https://www.stjosephmn.gov/Facilities/Facility/Details/7
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-18 for BP app place-photos 04 (a picture for every event place). Search's city park (CityParks id monument-park); its photo is saved under this id. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Episcopal House of Prayer
```yaml
id: episcopal-house-of-prayer
status: proposed
tier: listed
category: "religious_organization"
place_type: "Church"
address: "14215 Fruit Farm Road"
phone: "+13203633293"
added_by: agent:place-photos
sources:
  - url: http://ehouseofprayer.org/
    kind: website
    method: fetch
    trust: official
at: [45.58516, -94.40087]
venue_at:
  "14215 fruit farm": [45.58516, -94.40087]
```
Notes: Proposed on 2026-10-18 for BP app place-photos 04 (a picture for every event place). Campus calendar events name only its address, "14215 Fruit Farm Road, Collegeville". Unreviewed — tier `listed`, so it publishes nothing until promoted. Not watched: Busy-place research 2026-11-15 (BP app watch-every-place 30) scored it 4 and 5 of 10, both 5 or below: Its weekly sits already come from the portal; the JSON adds about one special a month but is 185 KB to 800 KB with dates in the address, so without a new reader the daily model read costs too much (with a reader it would score 6).

## District 742
```yaml
id: st-cloud-area-school-district-742
status: proposed
tier: listed
category: "gov"
place_type: "School / college"
address: "1201 2nd St S"
phone: "+13203708000"
aka: ["St. Cloud Area School District 742", "ISD 742", "District Administration Office"]
added_by: agent:place-photos
sources:
  - url: https://www.isd742.org/
    kind: website
    method: fetch
    trust: official
at: [45.55019, -94.23178]
venue_at:
  "district administration office": [45.55019, -94.23178]
  "South Junior High School": [45.54686, -94.16724]
  "south junior high school": [45.54686, -94.16724]
  "North Junior High School": [45.57383, -94.19159]
  "north junior high school": [45.57383, -94.19159]
```
Notes: Proposed on 2026-10-18 for BP app place-photos 04 (a picture for every event place). Kennedy Community School's school board meetings are held at its District Administration Office in Waite Park. Unreviewed — tier `listed`, so it publishes nothing until promoted. Not watched: Busy-place research 2026-11-15 (BP app watch-every-place 30) scored it 1 and 2 of 10, both 5 or below: A Waite Park office; its board meetings already arrive through Kennedy's calendar. 2026-12-23 (BP app news 04; Jesse: "It should be District 742"): named District 742, and its own Facebook and Instagram are filed under it in `sources/social/st-joseph-mn.json`, moved from Kennedy Community School, whose name every district post had worn since 2026-10-22. The stories of its "742 News" board that Kennedy's news page shows are its News too (`boards:` on that source).

## Sartell-St. Stephen Schools
```yaml
id: sartell-st-stephen-schools
status: proposed
tier: listed
category: school_district
place_type: "School / college"
address: "212 3rd Ave N, Sartell, MN 56377"
phone: "+13206563701"
at: [45.622515, -94.207933]  # Overture's point; the Census geocoder's is 79 m off (two checks, BP app news 05)
added_by: agent:claude
sources:
  - url: https://www.isd748.org/
    kind: website
    method: fetch
    trust: official
```
Notes: Added 2026-12-23 (BP app news 04; Jesse's yes to the account-owner sweep's picks): the body that runs Instagram @isd748, which the social watch had filed under `sartell-high-school` since it joined the list; two separate checks agreed it is this body's own (`sources/README.md`, One account, one place). Its posts wear this name. Unreviewed — tier `listed`, so its website publishes nothing until promoted. 2026-12-23 (BP app news 05; Jesse: "Yes make sure there's a page fix", and "Yes" to Place pages like District 742's): a Place in the app at its District Service Center, so its posts show its logo and its name opens its page. Address, phone and links: two separate checks agreed.

## ROCORI School District
```yaml
id: rocori-school-district
status: proposed
tier: listed
category: school_district
place_type: "School / college"
address: "534 5th Ave N, Cold Spring, MN 56320"
phone: "+13206854901"
at: [45.464079, -94.428239]  # Overture's point; the Census geocoder's is 143 m off (two checks, BP app news 05)
added_by: agent:claude
sources:
  - url: https://www.rocori.k12.mn.us/
    kind: website
    method: fetch
    trust: official
```
Notes: Added 2026-12-23 (BP app news 04; Jesse's yes to the account-owner sweep's picks): the body that runs Instagram @rocoridistrict, which the social watch had filed under `rocori-high-school` since it joined the list; two separate checks agreed it is this body's own (`sources/README.md`, One account, one place). Its posts wear this name. Unreviewed — tier `listed`, so its website publishes nothing until promoted. 2026-12-23 (BP app news 05; Jesse: "Yes make sure there's a page fix", and "Yes" to Place pages like District 742's): a Place in the app at its District Office, in the high school's building, so its posts show its logo and its name opens its page. Address, phone and links: two separate checks agreed.

## Sauk Rapids-Rice Schools
```yaml
id: sauk-rapids-rice-schools
status: proposed
tier: listed
category: school_district
place_type: "School / college"
address: "1833 Osauka Rd NE, Sauk Rapids, MN 56379"
phone: "+13202534703"
at: [45.609714, -94.125878]  # Overture's point; the Census geocoder's is 397 m off (two checks, BP app news 05)
added_by: agent:claude
sources:
  - url: https://www.isd47.org/
    kind: website
    method: fetch
    trust: official
```
Notes: Added 2026-12-23 (BP app news 04; Jesse's yes to the account-owner sweep's picks): the body that runs Instagram @srrschoolsisd47, which the social watch had filed under `sauk-rapids-rice-high-school` since it joined the list; two separate checks agreed it is this body's own (`sources/README.md`, One account, one place). Its posts wear this name. Unreviewed — tier `listed`, so its website publishes nothing until promoted. 2026-12-23 (BP app news 05; Jesse: "Yes make sure there's a page fix", and "Yes" to Place pages like District 742's): a Place in the app at its district office, in the high school's building, so its posts show its logo and its name opens its page. Address, phone and links: two separate checks agreed.

## Catholic Community Schools
```yaml
id: catholic-community-schools
status: proposed
tier: listed
category: "place_of_learning"
place_type: "School / college"
address: "207 7th Ave N, St. Cloud, MN 56303"
phone: "+13202587653"
at: [45.562112, -94.162561]  # Overture's point; the Census geocoder's is 32 m off (two checks, BP app news 05)
added_by: agent:claude
sources:
  - url: https://ccsprek12.org/
    kind: website
    method: fetch
    trust: official
```
Notes: Added 2026-12-23 (BP app news 04; Jesse's yes to the account-owner sweep's picks): the body that runs facebook.com/ccsstcloud and Instagram @catholicschools_mn (the six schools' system), which the social watch had filed under `st-joseph-catholic-school` since it joined the list; two separate checks agreed it is this body's own (`sources/README.md`, One account, one place). Its posts wear this name. Unreviewed — tier `listed`, so its website publishes nothing until promoted. 2026-12-23 (BP app news 05; Jesse: "Yes make sure there's a page fix", and "Yes" to Place pages like District 742's): a Place in the app at its Main Office, so its posts show its logo and its name opens its page. Address, phone and links: two separate checks agreed.

## Boys & Girls Clubs of Central Minnesota
```yaml
id: boys-girls-clubs-of-central-minnesota
status: proposed
tier: listed
category: nonprofits-charities
place_type: "Community group"
address: "345 30th Ave N, St. Cloud, MN 56303"
phone: "+13202527616"
at: [45.560074, -94.195063]  # Overture's point; the Census geocoder's is 89 m off (two checks, BP app news 05)
added_by: agent:claude
sources:
  - url: https://www.bgcmn.org/
    kind: website
    method: fetch
    trust: official
```
Notes: Added 2026-12-23 (BP app news 04; Jesse's yes to the account-owner sweep's picks): the body that runs facebook.com/BGCMN (the whole region's page), which the social watch had filed under `kidstop`, the site it runs at Kennedy Community School, since it joined the list; two separate checks agreed it is this body's own (`sources/README.md`, One account, one place). Its posts wear this name. Unreviewed — tier `listed`, so its website publishes nothing until promoted. 2026-12-23 (BP app news 05; Jesse: "Yes make sure there's a page fix", and "Yes" to Place pages like District 742's): a Place in the app at its office, in the Roosevelt Club's building, so its posts show its logo and its name opens its page. Address, phone and links: two separate checks agreed.

## Country Manor Campus
```yaml
id: country-manor-campus
status: proposed
tier: listed
category: healthcare-medical
place_type: "Business"
address: "520 1st St NE, Sartell, MN 56377"
phone: "+13202531920"
at: [45.617064, -94.190041]  # Overture's point; the Census geocoder's is 8 m off (two checks, BP app news 05)
added_by: agent:claude
sources:
  - url: https://www.countrymanorcampus.org/
    kind: website
    method: fetch
    trust: official
```
Notes: Added 2026-12-23 (BP app news 04; Jesse's yes to the account-owner sweep's picks): the body that runs facebook.com/countrymanorcampus and Instagram @countrymanorcampus (its Sartell campus), which the social watch had filed under `country-manor-of-woodcrest` since it joined the list; two separate checks agreed it is this body's own (`sources/README.md`, One account, one place). Its posts wear this name. Unreviewed — tier `listed`, so its website publishes nothing until promoted. 2026-12-23 (BP app news 05; Jesse: "Yes make sure there's a page fix", and "Yes" to Place pages like District 742's): a Place in the app at its Sartell Administrative Office, so its posts show its logo and its name opens its page. Address, phone and links: two separate checks agreed.

## Scheels Athletic Complex
```yaml
id: scheels-athletic-complex
venue_only: true
venues: ["Bernick's Arena, Sartell", "RDR Arena, Sartell"]
status: proposed
tier: listed
category: "sports_complex"
place_type: "Park / historic"
address: "1109 1st St S"
phone: "+13202409233"
added_by: agent:place-photos
sources:
  - url: https://scheels-ac.com/
    kind: website
    method: fetch
    trust: official
at: [45.6178, -94.23039]
venue_at:
  "scheels athletic complex": [45.6178, -94.23039]
```
Notes: Proposed on 2026-10-18 for BP app place-photos 04 (a picture for every event place). In Sartell; Sartell High School games are played here. Unreviewed — tier `listed`, so it publishes nothing until promoted. 2026-10-29: its two rinks, Bernick's Arena and RDR Arena, are its `venues` (BP app event-photos 10).

## Municipal Athletic Complex
```yaml
id: municipal-athletic-complex
venue_only: true
status: proposed
tier: listed
category: "sports_complex"
place_type: "Park / historic"
address: "5001 Veterans Dr"
phone: "+13202557223"
added_by: agent:place-photos
sources:
  - url: http://www.stcloudmac.com/
    kind: website
    method: fetch
    trust: official
at: [45.57017, -94.22059]
venue_at:
  "Ritsche Arena": [45.57017, -94.22059]
  "municipal athletic center": [45.57017, -94.22059]
  "municipal athletic complex": [45.57017, -94.22059]
```
Notes: Proposed on 2026-10-18 for BP app place-photos 04 (a picture for every event place). In St. Cloud; campus athletics events are played here. Unreviewed — tier `listed`, so it publishes nothing until promoted.

## Hemker Park & Zoo
```yaml
id: hemker-park-zoo
status: proposed
tier: listed
category: "zoo"
place_type: "Park / historic"
address: "26715 County Road 39"
phone: "+13208362426"
added_by: agent:place-photos
sources:
  - url: http://www.hemkerzoo.com/
    kind: website
    method: fetch
    trust: official
at: [45.67194, -94.66934]
```
Notes: Proposed on 2026-10-18 for BP app place-photos 04 (a picture for every event place). In Freeport; a City of St. Joseph outing went here. Unreviewed — tier `listed`, so it publishes nothing until promoted. Not watched: Busy-place research 2026-11-15 (BP app watch-every-place 30) scored it 5 and 4 of 10, both 5 or below: Its own events page is free but lists about 8 events a year, mostly May to October, 20 miles away in Freeport, and its Facebook already brings some.

## Sheryl Matters Massage
```yaml
id: sheryl-matters-massage
status: retired
tier: listed
category: "massage"
place_type: "Business"
address: "201 Pondview Ln E"
added_by: agent:place-photos
sources:
  - url: http://www.sherylmattersmassage.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-18 for BP app place-photos 04 (a picture for every event place). An app place (Search) that had no entry; its Google Maps listing names this website. Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-11-16: no sign of life: not on Apple Maps or Google, newest web date 2024, her licences now in Kansas and Indiana. Hidden in the app (`places.closed_at`) on Jesse's yes; one check only (BP app watch-every-place 32).

## Joetown Burgers
```yaml
id: joetown-smashburger
status: proposed
tier: listed
category: "restaurant"
place_type: "Business"
address: "13 2nd Ave NW"
phone: "+13202713133"
at: [45.56413, -94.32193]  # The House's: Overture's point; the Census geocoder's is 23 m off (two checks, watch-every-place 60)
aka: ["Joetown Smashburger"]
inside: food-house-tap
added_by: agent:place-photos
sources:
  - url: https://www.thehousefoodandtap.com/joetown-burgers
    kind: website
    method: fetch
    trust: official
```
Notes: Proposed on 2026-10-18 for BP app place-photos 04: an app place (Search) that had no entry. One of four restaurants inside The House (13 2nd Ave NW), each run on its own (Jesse, 2026-10-18); Google Maps lists only The House Food and Tap there. Named Joetown Burgers, as its crest reads (Jesse, 2026-10-19); the id keeps the old name. Unreviewed — tier `listed`, so it publishes nothing until promoted. Retired 2026-11-16: a double: Joetown Smashburger is the kitchen inside The House Food and Tap (food-house-tap). Hidden in the app (`places.closed_at`); two separate checks agreed (Google Maps and web research), Jesse's yes (BP app watch-every-place 32). Back 2026-11-18 (Jesse: "joetown burgers is a place"): a place by his word, not a double; a sweep for closed places or doubles leaves it alone (BP app watch-every-place 38). Its own page on The House's site and Instagram @joetownsmash, run by chefs Mateo Mackbee and Erin Lucas; `inside: food-house-tap` since 2026-11-19 (Jesse: "i agree", BP app place-pages 09).

## Jeanne B's Tours
```yaml
id: jeanne-bs-tours
status: active
tier: listed
category: "travel_service"
place_type: "Business"
address: "124 1st Ave SE"
at: [45.562, -94.31488]  # Overture's point; the Census geocoder's is 152 m off (two checks, watch-every-place 60)
phone: "+13203451581"
aka: ["Jeanne B's Tours and Shoppe", "What Not's Shoppe"]
added_by: agent:source-registry
sources:
  - url: https://www.jeannebstours.com/
    kind: website
    method: fetch
    trust: official
```
Notes: Added 2026-11-20 for BP app watch-every-place 34: the social search kept finding its Facebook events (Holiday Hooplah sale, Fly-Out Tour Meet & Greet, Mystery Daycation tours) with no entry to read them from. A tour company with a gift shop (What Not's Shoppe) at its office, 124 1st Ave SE, the building Little Saints Academy uses too. Two separate checks agreed: its own website gives the office address, phone (320) 345-1581 and Facebook page jeannebstoursandshoppe, and that page's own Facebook events name the same office. Its Facebook page and Events tab are read weekly (`sources/social/st-joseph-mn.json`); the website (`/upcomingtours`, `/meet-greet-schedule`) stays `listed` until Jesse says to watch it.

## Dented K Quarter Horse Ranch
```yaml
id: dented-k-quarter-horse-ranch
status: active
tier: listed
place_type: "Business"
category: horse_ranch
address: "33202 County Road 3, Avon, MN 56310"
at: [45.603825, -94.332542]
aka: ["Dented K Ranch", "Dented K"]
added_by: agent:claude
sources:
  - url: https://www.facebook.com/dentedkranch
    kind: facebook
    method: search_snippet
    trust: official
```
Notes: Place, added 2026-12-28: it puts on Events here and had no page (BP app watch-every-place 73; Jesse, 2026-12-28). Two separate checks agreed. Website dentedkquarterhorseranch.com left out 2026-12-28: it answers with a restored Wayback Machine copy whose inner pages show that tool's adverts; its Facebook page still names it. Same address and family as dented-k-auto-body.

# Organizers: put on Events here with no spot of their own (BP app business-accounts 08)

<!-- Jesse, 2026-12-06: "yes to all three" (each Organizer gets a registry entry and an app page, a `town_pages` row).
`tier: listed`: nothing here is read or publishes. A link is written only when two separate agent checks found the same
one; else the entry waits as `submission` with url TODO. -->

## JoeTown WinterWalk Festival
```yaml
id: joetown-winterwalk-festival
status: active
tier: listed
place_type: "Community group"
category: festival
added_by: agent:claude
sources:
  - url: TODO
    kind: facebook
    method: submission
    trust: official
```
Notes: Organizer, added 2026-12-06 on Jesse's yes (BP app business-accounts 08). Winter festival in downtown St. Joseph (Dec 4, 2026: 17 Events at Bad Habit, Obbink, the church and downtown). Two checks found two different Facebook pages (joetownwinterwalk, joetownwinterwalkfestival), so neither is written here.

## The Hero and The Villain
```yaml
id: the-hero-and-the-villain
status: active
tier: listed
place_type: "Business"
category: band
added_by: agent:claude
sources:
  - url: https://www.facebook.com/herovillainmusic/
    kind: facebook
    method: search_snippet
    trust: official
```
Notes: Organizer, added 2026-12-06 on Jesse's yes (BP app business-accounts 08). A St. Cloud singer-songwriter act; plays Obbink Distillery.

## Run Beer Repeat - Saint Cloud
```yaml
id: run-beer-repeat-saint-cloud
status: active
tier: listed
place_type: "Community group"
category: run-club
added_by: agent:claude
sources:
  - url: https://www.facebook.com/people/Run-Beer-Repeat-Saint-Cloud/61563801324375/
    kind: facebook
    method: search_snippet
    trust: official
```
Notes: Organizer, added 2026-12-06 on Jesse's yes (BP app business-accounts 08). St. Cloud chapter of the Twin Cities run club Run Beer Repeat; 2nd and 4th Thursday runs from St. Cloud breweries. The page that hosts its Facebook events is the chapter's own; web search doesn't list it, so both checks missed it on 2026-12-06 (corrected 2026-12-28, BP app town-feed 104). The parent club's pages are not the chapter's. Its events give no place, but each one's picture is that night's brewery's logo: right on all 4 past runs whose place its words or Facebook gave (2026-12-28).

## St. Cloud Symphony Orchestra
```yaml
id: st-cloud-symphony-orchestra
status: active
tier: listed
place_type: "Community group"
category: orchestra
added_by: agent:claude
sources:
  - url: https://stcloudsymphony.com/
    kind: website
    method: search_snippet
    trust: official
  - url: https://www.facebook.com/StCloudSymphony
    kind: facebook
    method: search_snippet
    trust: official
```
Notes: Organizer, added 2026-12-06 on Jesse's yes (BP app business-accounts 08). Plays the Benedicta Arts Center. Its own site links its Facebook page.

## Central Minnesota Americana Music Venues
```yaml
id: central-minnesota-americana-music-venues
status: active
tier: listed
place_type: "Community group"
category: concert-series
added_by: agent:claude
sources:
  - url: TODO
    kind: facebook
    method: submission
    trust: official
```
Notes: Organizer, added 2026-12-06 on Jesse's yes (BP app business-accounts 08). Songwriter shows at Meyer's Barn. Neither check found its page.

## STMA Youth Hockey Association
```yaml
id: stma-youth-hockey-association
status: active
tier: listed
place_type: "Community group"
category: youth-hockey
added_by: agent:claude
sources:
  - url: https://www.stmayha.org/
    kind: website
    method: search_snippet
    trust: official
  - url: https://www.facebook.com/STMAYouthHockey/
    kind: facebook
    method: search_snippet
    trust: official
  - url: https://www.instagram.com/stmayha
    kind: instagram
    method: search_snippet
    trust: official
```
Notes: Organizer, added 2026-12-06 on Jesse's yes (BP app business-accounts 08). St. Michael-Albertville youth hockey; its weekly meat raffle is at Neighbors on 75. Its own site links Facebook and Instagram.

## Moxie Events
```yaml
id: moxie-events
status: active
tier: listed
place_type: "Business"
category: promoter
added_by: agent:claude
sources:
  - url: https://www.facebook.com/mymoxieevents/
    kind: facebook
    method: search_snippet
    trust: official
```
Notes: Organizer, added 2026-12-06 on Jesse's yes (BP app business-accounts 08). A touring show producer from Warren, Ohio (The Magic of Motown at Saint John's), not a local one.

## Minnesota Center Chorale
```yaml
id: minnesota-center-chorale
status: active
tier: listed
place_type: "Community group"
category: choir
added_by: agent:claude
sources:
  - url: https://www.facebook.com/mncenterchorale/
    kind: facebook
    method: search_snippet
    trust: official
```
Notes: Organizer, added 2026-12-06 on Jesse's yes (BP app business-accounts 08). St. Cloud community chorus (PO Box 471, St. Cloud); its holiday Cabaret is at Saint John's. One check also found minnesotacenterchorale.org; the other didn't, so it isn't written yet.

## MacDowell Male Chorus
```yaml
id: macdowell-male-chorus
aka: ["Appleton MacDowell Male Chorus"]
status: active
tier: listed
place_type: "Community group"
category: choir
added_by: agent:claude
sources:
  - url: https://www.macdowellchorus.com/
    kind: website
    method: search_snippet
    trust: official
```
Notes: Organizer, added 2026-12-06 on Jesse's yes (BP app business-accounts 08). Both checks found it in Appleton, Wisconsin. Its Event here is the 2027 Big Sing at Saint John's Abbey, hosted by the Cold Spring Maennerchor.

## Traditional Values Foundation
```yaml
id: tvf-mn
aka: ["TVF MN"]
status: active
tier: listed
place_type: "Community group"
category: nonprofit
added_by: agent:claude
sources:
  - url: https://tvfmn.org/
    kind: website
    method: search_snippet
    trust: official
```
Notes: Organizer, added 2026-12-06 on Jesse's yes (BP app business-accounts 08). A Big Lake nonprofit; its 2A Bingo is at Sand Pine Pheasants.

## Great River Chorale
```yaml
id: great-river-chorale
status: active
tier: listed
place_type: "Community group"
category: choir
added_by: agent:claude
sources:
  - url: https://greatriverchorale.org/
    kind: website
    method: search_snippet
    trust: official
  - url: https://www.facebook.com/greatriverchorale/
    kind: facebook
    method: search_snippet
    trust: official
```
Notes: Organizer, added 2026-12-06 on Jesse's yes (BP app business-accounts 08). St. Cloud community choir; its Dec 4, 2026 concert was at the Church of Saint Joseph. Its own site links its Facebook page.

## Chamber Music Society of Saint Cloud
```yaml
id: chamber-music-society-of-saint-cloud
status: active
tier: listed
place_type: "Community group"
category: concert-series
added_by: agent:claude
sources:
  - url: https://chambermusicstcloud.org/
    kind: website
    method: search_snippet
    trust: official
  - url: https://www.facebook.com/p/Chamber-Music-Society-of-Saint-Cloud-100063669725071/
    kind: facebook
    method: search_snippet
    trust: official
```
Notes: Organizer, added 2026-12-06 on Jesse's yes (BP app business-accounts 08). Concerts at Saint John's Humphrey Theater. Its own site links its Facebook page.

## Trivia Mafia
```yaml
id: trivia-mafia
status: active
tier: listed
place_type: "Business"
category: trivia
added_by: agent:claude
sources:
  - url: https://triviamafia.com/
    kind: website
    method: search_snippet
    trust: official
  - url: https://www.facebook.com/triviamafia
    kind: facebook
    method: search_snippet
    trust: official
  - url: https://www.instagram.com/triviamafia
    kind: instagram
    method: search_snippet
    trust: official
```
Notes: Organizer, added 2026-12-06 on Jesse's yes (BP app business-accounts 08). Minneapolis trivia company; Thursday trivia at Obbink Distilling (its own page triviamafia.com/obbink).

## Jindo Music Bingo
```yaml
id: jindo-music-bingo
aka: ["Jindo Music Bingo - Minnesota Events & Community"]
status: active
tier: listed
place_type: "Business"
category: bingo
added_by: agent:claude
sources:
  - url: https://www.facebook.com/PlayJindoMN
    kind: facebook
    method: search_snippet
    trust: official
```
Notes: Organizer, added 2026-12-06 on Jesse's yes (BP app business-accounts 08). Music bingo nights at Bad Habit Brewing. The page that hosts its Facebook events is the Minnesota host's own; web search doesn't list it, so both checks missed it on 2026-12-06 (corrected 2026-12-28, BP app town-feed 104). Jindo the national company (playjindo.com) is not it.

## Paint & Sip Minnesota
```yaml
id: paint-and-sip-minnesota
status: active
tier: listed
place_type: "Business"
category: classes
added_by: agent:claude
sources:
  - url: TODO
    kind: facebook
    method: submission
    trust: official
```
Notes: Organizer, added 2026-12-06 on Jesse's yes (BP app business-accounts 08). Craft classes at Bad Habit Brewing. One check found paintandsipmn.com and its Facebook (Minneapolis); the other found nothing, so neither is written yet.

## Stone Road
```yaml
id: stone-road
status: active
tier: listed
place_type: "Business"
category: band
added_by: agent:claude
sources:
  - url: https://stoneroadband.com/
    kind: website
    method: search_snippet
    trust: official
  - url: https://www.facebook.com/stoneroadbandrocks/
    kind: facebook
    method: search_snippet
    trust: official
  - url: https://www.instagram.com/stoneroadbandrocks/
    kind: instagram
    method: search_snippet
    trust: official
```
Notes: Organizer, added 2026-12-06 on Jesse's yes (BP app business-accounts 08). Central Minnesota variety band; plays La Playette. Its own site links Facebook and Instagram.

## Nordic Ski Club of Central Minnesota
```yaml
id: nordic-ski-club-of-central-minnesota
status: active
tier: listed
place_type: "Community group"
category: ski-club
added_by: agent:claude
sources:
  - url: https://www.facebook.com/CentralMNNordicSkiClub/
    kind: facebook
    method: search_snippet
    trust: official
```
Notes: Organizer, added 2026-12-06 on Jesse's yes (BP app business-accounts 08). St. Cloud ski club; hikes and skis at Kraemer Lake-Wildwood park.

## 13th Senate District DFL
```yaml
id: 13th-senate-district-dfl
aka: ["Senate District 13 DFL"]
status: active
tier: listed
place_type: "Community group"
category: political
added_by: agent:claude
sources:
  - url: https://www.facebook.com/MNSD13DFL
    kind: facebook
    method: search_snippet
    trust: official
```
Notes: Organizer, added 2026-12-06 on Jesse's yes (BP app business-accounts 08). Meets the third Wednesday at Sal's Bar & Grill. One check also found 13thsenatedistrictdfl.com; not written until both agree.

## Minnesota Prescribed Fire Council
```yaml
id: minnesota-prescribed-fire-council
status: active
tier: listed
place_type: "Community group"
category: council
added_by: agent:claude
sources:
  - url: https://www.mnprescribedfire.org/
    kind: website
    method: search_snippet
    trust: official
  - url: https://www.facebook.com/minnesotarxfire/
    kind: facebook
    method: search_snippet
    trust: official
```
Notes: Organizer, added 2026-12-06 on Jesse's yes (BP app business-accounts 08). Statewide council; its annual meeting is at the College of Saint Benedict. Its own site links its Facebook page.

# News outlets around St. Joseph (BP app area-news 01; Jesse approved the nine on 2026-12-22; `outlet: yes`, read since area-news 02). Each has its office's address, so each is a Place in the app with its own page (BP app area-news 06; Jesse, 2026-12-25: "make an account for that news station", and "yes toall 8"): its News card shows its logo and its name opens the page.

## WJON
```yaml
id: wjon
aka: ["WJON News", "AM 1240 WJON"]
status: active
tier: watched
category: radio
newsroom: yes
outlet: yes
address: "640 Lincoln Ave SE, St. Cloud, MN 56304"
phone: "+13202514422"
at: [45.559781, -94.140628]  # Overture's point for WJON; the Census geocoder's is 146 m off (two checks, BP app area-news 06)
added_by: agent:claude
sources:
  - url: https://wjon.com/category/local-news/feed/
    kind: rss
    method: fetch
    trust: squishy
  - url: https://wjon.com/tags/st-joseph/feed/
    kind: rss
    method: fetch
    trust: squishy
```
Notes: Radio newsroom in St. Cloud, the area's biggest: about 50 stories a week, and its St. Joseph tag about one every five weeks (both feeds answered 200 with 35 items on 2026-12-22). Approved by Jesse on 2026-12-22, scored 9 of 10 (BP app area-news 01); Read since area-news 02 (2026-12-22, Jesse's yes), by the judge's outlet rules (about St. Joseph, Area news at level 4 or 5, never crime, courts, obituaries or politics). Mix 94.9, The Loon and 98.1 repeat its stories: never add them. Its closings list is read by its own reader (BP app school-activities 08), not this entry. A newsroom reports on others, so its mentions are secondhand (`squishy`) and the judge writes its own line, never the story's text. 2026-12-25 (BP app area-news 06; Jesse: "make an account for that news station", "yes toall 8"): a Place in the app, so its News card shows its logo and its name opens its page. Its studio and office, and its business line; its own Help page also lists a studio line. Two separate readers read the address and phone on its own site.

## KNSI
```yaml
id: knsi
aka: ["KNSI Radio", "KNSI News", "AM 1450 KNSI"]
status: active
tier: watched
category: radio
newsroom: yes
outlet: yes
address: "619 W St. Germain St, St. Cloud, MN 56301"
phone: "+13202511990"
at: [45.560544, -94.160279]  # Overture's point for KNSI; the Census geocoder's is 55 m off (two checks, BP app area-news 06)
added_by: agent:claude
sources:
  - url: https://knsiradio.com/category/local-news/feed/
    kind: rss
    method: fetch
    trust: squishy
  - url: https://knsiradio.com/category/community-news/feed/
    kind: rss
    method: fetch
    trust: squishy
```
Notes: Radio newsroom in St. Cloud: local news about 17 stories a week, community news about 10 (both feeds answered 200 with 10 items on 2026-12-22). Approved by Jesse on 2026-12-22, scored 8 (BP app area-news 01); read since area-news 02 (2026-12-22). `knsiradio.com/feed/` is national wire and its St. Joseph tag feed is empty: neither is read. KCLD and Wild Country 99 repeat its stories: never add them. 2026-12-25 (BP app area-news 06; Jesse: "make an account for that news station", "yes toall 8"): a Place in the app, so its News card shows its logo and its name opens its page. Its own site writes ZIP 56303; the Census geocoder and Overture both give 56301. Two separate readers read the address and phone on its own site.

## St. Cloud LIVE
```yaml
id: st-cloud-live
aka: ["St. Cloud Live", "stcloudlive.com"]
status: active
tier: watched
category: newspaper
newsroom: yes
outlet: yes
paywall: yes
address: "113 5th Ave S, St. Cloud, MN 56301"
at: [45.559646, -94.157202]  # Overture's point for this address; the Census geocoder's is 37 m off (two checks, BP app area-news 06)
added_by: agent:claude
sources:
  - url: https://www.stcloudlive.com/news/local.rss
    kind: rss
    method: fetch
    trust: squishy
  - url: https://www.stcloudlive.com/sports.rss
    kind: rss
    method: fetch
    trust: squishy
```
Notes: Forum Communications' daily paper for St. Cloud: local news about 17 stories a week, sports about 13 (both feeds answered 200 on 2026-12-22). Some stories ask for a subscription; Jesse, 2026-12-22: they still show and a tap opens the story. Approved by Jesse on 2026-12-22, scored 8 (BP app area-news 01); read since area-news 02 (2026-12-22). `index.rss` carries state and Forum network stories: not read. 2026-12-25 (BP app area-news 06; Jesse: "make an account for that news station", "yes toall 8"): a Place in the app, so its News card shows its logo and its name opens its page. No phone: its site lists only Forum's toll-free customer line. Two separate readers read the address on its own site.

## The Record
```yaml
id: the-record-csbsju
aka: ["The Record (CSB/SJU)", "CSB/SJU Record"]
status: active
tier: watched
category: newspaper
newsroom: yes
outlet: yes
inside: sju
address: "Mary Hall 025, 2746 Sexton Dr, Collegeville, MN 56321"
phone: "+13203632540"
at: [45.581203, -94.39437]  # Overture's point for 2746 Sexton Dr; OpenStreetMap's Saint Mary Hall is 63 m off, and the Census geocoder has no match (two checks, BP app area-news 06)
added_by: agent:claude
sources:
  - url: https://www.csbsjurecord.com/feed/
    kind: rss
    method: fetch
    trust: squishy
```
Notes: The student paper of the College of Saint Benedict and Saint John's University: about 10 stories an issue, in term only (the feed answered 200 with 10 items, newest Nov 19, on 2026-12-22). Approved by Jesse on 2026-12-22, scored 7 (BP app area-news 01); read since area-news 02 (2026-12-22). 2026-12-25 (BP app area-news 06; Jesse: "make an account for that news station", "yes toall 8"): a Place in the app, so its News card shows its logo and its name opens its page. Its office is a room in Mary Hall on the Saint John's campus (`inside: sju`). Two separate readers read the address and phone on its own site.

## City of St. Cloud
```yaml
id: city-of-st-cloud
status: active
tier: watched
category: gov
newsroom: yes
outlet: yes
place_type: Government
address: "1201 7th St S, St. Cloud, MN 56301"
phone: "+13202557200"
at: [45.55424, -94.16557]  # Overture's point for City of St. Cloud; the Census geocoder's is 126 m off, at the street (two checks, BP app area-news 06)
added_by: agent:claude
sources:
  - url: https://www.ci.stcloud.mn.us/RSSFeed.aspx?ModID=1&CID=All-newsflash.xml
    kind: rss
    method: fetch
    trust: official
```
Notes: The city's News Flash feed, police and fire notices included: about 2 a week (answered 200 with 7 items on 2026-12-22). Approved by Jesse on 2026-12-22, scored 7 (BP app area-news 01); read since area-news 02 (2026-12-22). Its Alert Center feed (ModID=63) was empty that day. 2026-12-25 (BP app area-news 06; Jesse: "make an account for that news station", "yes toall 8"): a Place in the app, so its News card shows its logo and its name opens its page. City Hall. Two separate readers read the address and phone on its own site.

## KVSC
```yaml
id: kvsc
aka: ["KVSC 88.1", "KVSC News"]
status: active
tier: watched
category: radio
newsroom: yes
outlet: yes
address: "27 Stewart Hall, 720 4th Ave S, St. Cloud, MN 56301"
phone: "+13203083053"
at: [45.552919, -94.147822]  # Overture's point for KVSC 88.1 FM; Overture's Stewart Hall is 35 m off. The Census geocoder gives the campus's mail address, 370 m west (two checks, BP app area-news 06)
added_by: agent:claude
sources:
  - url: https://www.kvsc.org/feed/
    kind: rss
    method: fetch
    trust: squishy
  - url: https://www.kvsc.org/tag/st-joseph/feed/
    kind: rss
    method: fetch
    trust: squishy
```
Notes: St. Cloud State University's radio station: area news about 5 stories a week, its St. Joseph tag a few a year (both feeds answered 200 on 2026-12-22). Approved by Jesse on 2026-12-22, scored 6 (BP app area-news 01); read since area-news 02 (2026-12-22). `/news/area-news/feed/` is a comments feed: not read. 2026-12-25 (BP app area-news 06; Jesse: "make an account for that news station", "yes toall 8"): a Place in the app, so its News card shows its logo and its name opens its page. Its studio in Stewart Hall at St. Cloud State, and its management line (its site lists no main number). Two separate readers read the address and phone on its own site.

## City of Waite Park
```yaml
id: city-of-waite-park
status: active
tier: watched
category: gov
newsroom: yes
outlet: yes
place_type: Government
address: "19 13th Ave N, Waite Park, MN 56387"
phone: "+13202526822"
at: [45.554074, -94.233857]  # Overture's point for Waite Park City Hall; the Census geocoder's is 43 m off (two checks, BP app area-news 06)
added_by: agent:claude
sources:
  - url: https://www.ci.waitepark.mn.us/RSSFeed.aspx?ModID=1&CID=All-newsflash.xml
    kind: rss
    method: fetch
    trust: official
```
Notes: The city's News Flash feed: 1 or 2 notices a week (answered 200 with 4 items on 2026-12-22). Waite Park is 5 miles from St. Joseph. Approved by Jesse on 2026-12-22, scored 6 (BP app area-news 01); read since area-news 02 (2026-12-22). 2026-12-25 (BP app area-news 06; Jesse: "make an account for that news station", "yes toall 8"): a Place in the app, so its News card shows its logo and its name opens its page. City Hall. Two separate readers read the address and phone on its own site.

## Cold Spring Record
```yaml
id: cold-spring-record
status: active
tier: watched
category: newspaper
newsroom: yes
outlet: yes
address: "403 West Wind Ct, Cold Spring, MN 56320"
phone: "+13206858621"
at: [45.449757, -94.437492]  # Overture's point for Cold Spring Record; the Census geocoder's is 59 m off (two checks, BP app area-news 06)
added_by: agent:claude
sources:
  - url: https://csrecord.net/index.php/feed/
    kind: rss
    method: fetch
    trust: squishy
```
Notes: Weekly paper (Tuesdays) for Cold Spring, Richmond and Rockville, ROCORI schools included: about 6 stories a week, legal notices and classifieds among them (answered 200 with 10 items on 2026-12-22). Approved by Jesse on 2026-12-22, scored 6 (BP app area-news 01); read since area-news 02 (2026-12-22). 2026-12-25 (BP app area-news 06; Jesse: "make an account for that news station", "yes toall 8"): a Place in the app, so its News card shows its logo and its name opens its page. Its office. Two separate readers read the address and phone on its own site.

## Red Dirt Road
```yaml
id: red-dirt-road
status: active
tier: listed
place_type: "Business"
category: band
added_by: agent:claude
sources:
  - url: https://www.reddirtroadband.com/
    kind: website
    method: fetch
    trust: official
  - url: https://www.facebook.com/RedDirtRoadBandMN
    kind: facebook
    method: search_snippet
    trust: official
  - url: https://www.instagram.com/reddirtroadband/
    kind: instagram
    method: search_snippet
    trust: official
```
Notes: Organizer, added 2026-12-28: it puts on Events here and had no page (BP app watch-every-place 73; Jesse, 2026-12-28). Two separate checks agreed.

## Frank Jaymes & The Saints
```yaml
id: frank-jaymes-and-the-saints
status: active
tier: listed
place_type: "Business"
category: band
added_by: agent:claude
sources:
  - url: https://www.facebook.com/people/Frank-Jaymes-The-Saints/61594979337984/
    kind: facebook
    method: search_snippet
    trust: official
```
Notes: Organizer, added 2026-12-28: it puts on Events here and had no page (BP app watch-every-place 73; Jesse, 2026-12-28). Two separate checks agreed.

## The BLT Band
```yaml
id: the-blt-band
status: active
tier: listed
place_type: "Business"
category: band
added_by: agent:claude
sources:
  - url: https://www.facebook.com/bltbandmn
    kind: facebook
    method: search_snippet
    trust: official
```
Notes: Organizer, added 2026-12-28: it puts on Events here and had no page (BP app watch-every-place 73; Jesse, 2026-12-28). Two separate checks agreed.

## Yellow Brick Knits
```yaml
id: yellow-brick-knits
status: active
tier: listed
place_type: "Business"
category: knitting-classes
added_by: agent:claude
sources:
  - url: https://www.facebook.com/people/Yellow-Brick-Knits/61580946884776/
    kind: facebook
    method: search_snippet
    trust: official
```
Notes: Organizer, added 2026-12-28: it puts on Events here and had no page (BP app watch-every-place 73; Jesse, 2026-12-28). Two separate checks agreed.

## Pacesetter Sports
```yaml
id: pacesetter-sports
status: active
tier: listed
place_type: "Business"
category: youth-sports
added_by: agent:claude
sources:
  - url: https://www.pacesettersports.net/
    kind: website
    method: fetch
    trust: official
```
Notes: Organizer, added 2026-12-30: it puts on Events here and had no page (BP app watch-every-place 73; Jesse, 2026-12-28). Two separate checks agreed. Organizer: its only address is P.O. Box 222, Paynesville, MN 56362 (its home page); it holds region playoffs at St. Ben's (CSB) in February and March 2027. No Facebook page in our saved reads.

## Paramount Center for the Arts
```yaml
id: paramount-center-for-the-arts
aka: ["The Paramount", "Paramount Theatre", "Paramount Theater", "Paramount Arts"]
status: active
tier: watched
place_type: "Community group"
category: amenity=theatre
address: "913 W St. Germain St, St. Cloud, MN 56301"
phone: "+13202595463"
at: [45.559031, -94.163433]  # Overture's point for Paramount Center for the Arts; the Census geocoder's is 42 m off (two checks)
added_by: agent:claude
sources:
  - url: https://paramountarts.org/events/?ical=1
    kind: ical
    method: fetch
    trust: official
  - url: https://paramountarts.org/feed/
    kind: rss
    method: fetch
    trust: official
```
Notes: Added 2026-12-30 (Jesse: "add these three places to the app the paramount in st. cloud avon folk school and ledge aplatheater"). Downtown St. Cloud's theatre and visual arts centre, a nonprofit by its own site, 6.7 miles from St. Joseph. Its own site gives the address and phone. Its calendar feed listed 27 coming shows on 2026-12-30 (through August 2027); its news feed (`/feed/`: gallery exhibitions and community calls, about 6 a month) is read since 2026-12-31 (Jesse, told "The Paramount's news feed is not read. Tell me if you want it.": "yes"). Its own site names Facebook and Instagram `paramountartsmn`; the social watch reads its Facebook since 2026-12-30 (Jesse: one social each, the one that posts more). Watched since 2026-12-30 on Jesse's yes ("yes to all": the push, the Place, its Events pages).

## The Ledge Amphitheater
```yaml
id: the-ledge-amphitheater
aka: ["The Ledge", "Ledge Amphitheater", "The Ledge Waite Park Amphitheater", "Ledge Amp"]
status: active
tier: watched
place_type: "Park / historic"
category: amphitheater
address: "1700 Parkway Dr, Waite Park, MN 56387"
at: [45.544133, -94.238827]  # Overture's point for The Ledge Amphitheater; the Census geocoder's is 160 m off, at the road (two checks)
added_by: agent:claude
sources:
  - url: https://www.theledgeamp.com/ledgeevents
    kind: website
    method: fetch
    trust: official
```
Notes: Added 2026-12-30 (Jesse: "add these three places to the app the paramount in st. cloud avon folk school and ledge aplatheater"). The City of Waite Park's outdoor concert venue (its own site's footer names the city), 3.4 miles from St. Joseph. Its own site gives the address. On 2026-12-30 its events page listed no dated show (the 2027 season was not announced); its Updates page (`/updates`, show-day gate times) was an empty template and is left out. Its own site names Facebook `TheLedgeAmp` and Instagram `theledgeamp`. Watched since 2026-12-30 on Jesse's yes ("yes to all": the push, the Place, its Events pages).

## Avon Hills Folk School
```yaml
id: avon-hills-folk-school
aka: ["Avon Folk School"]
status: active
tier: watched
place_type: "Community group"
category: "place_of_learning"
address: "31335 Kalla Lake Rd, Avon, MN 56310"
phone: "+13208448511"
at: [45.576122, -94.470627]  # Overture's point for Avon Hills Folk School; the Census geocoder's is 288 m off, at the road (two checks)
added_by: agent:claude
sources:
  - url: https://avonhillsfolkschool.org/courses
    kind: website
    method: fetch
    trust: official
  - url: https://avonhillsfolkschool.org/events
    kind: website
    method: fetch
    trust: official
```
Notes: Added 2026-12-30 (Jesse: "add these three places to the app the paramount in st. cloud avon folk school and ledge aplatheater"). A nonprofit that teaches traditional crafts and skills, 8.2 miles from St. Joseph; it holds some classes at Milk & Honey Ciders in St. Joseph, and those reached the app through Facebook events before it had an entry (6 live on 2026-12-30). Its own site (intheavonhills.com forwards to it) gives the address and phone. Its courses page listed 15 dated courses on 2026-12-30 and its events page 2 coming gatherings. Its own site names Facebook and Instagram `avonhillsfolkschool`. Watched since 2026-12-30 on Jesse's yes ("yes to all": the push, the Place, its Events pages).
