# Source registry

This folder is the list of **where Block Party gets local information and how to get it**.
One file per town: `sources/<town>-mn.md`. The `-mn` suffix is mandatory (ADR-006) — it is
the reason St. Joseph, Minnesota never gets confused with St. Joseph, Missouri.

These files own **what and how**: places, URLs, method, trust, quirks. They are written by
Jesse or by an agent, and never by a script. Runtime state — when a source was last checked,
what it hashed to, what error it returned — lives in the Supabase `sources` table and is
written only by a runner. Sync is one-way, md → DB, at the start of every run (ADR-002).

If you are about to write a timestamp, a hash, or an error message into a file in this
folder: stop. That belongs in the database.

---

## The rule (ADR-010)

**Completeness is the goal, not convenience.** The target is *every* business,
institution and public-benefit place in the town — churches, parks, trails, the library,
the food shelf and city services included, not businesses alone. Not the ones with good
websites. Not the ones we happen to know. A place with no website and no social media is
still a place a neighbour needs, and its absence from this registry is a **defect**, not
a limitation. A hard-to-reach place gets a harder method, never a quiet omission.

**Coverage is measured against an external count of what exists**, never against what we
have already collected. The question is not how many entries we have; it is how many
places exist that we do not have.

**Freshness is part of correctness.** A stale entry is a wrong entry. Every entry carries
a cadence (ADR-011) and a last-verified date, and one past its cadence is reported as
stale rather than served silently as current.

**The whitelist still holds.** The daily routine reads only this registry and does not
crawl (ADR-001). Discovery makes the whitelist bigger; it does not make it open.

Two thirds of St. Joseph has no website — measured, 23 of 69 named places. That third is
not the town. Closing the rest is outreach, not scraping.

The decisions behind every rule here live in [`docs/adr/registry/`](../docs/adr/registry/),
named `ADR-NNN-kebab-slug.md` and numbered from 001 in their own series, separate from the
app's ADRs in `docs/adr/`. ADRs are immutable; when a decision changes, a new ADR supersedes
the old one, and the old one is never edited (ADR-005).

---

## Entry format (ADR-007)

A town file is YAML frontmatter, then one entry per place. An entry is a `## Name` heading,
a fenced `yaml` block, and an optional freeform `Notes:` line that is never parsed.

````md
---
schema: 1
town: st-joseph-mn
---

## Krewe
```yaml
id: krewe
status: active
place_id: ChIJxxxxxxxxxxxxxxxxxxxxxxx
category: restaurant
partner: true
added_by: jesse
sources:
  - url: https://example.com/events
    kind: website
    method: fetch
    trust: official
```
Notes: freeform. Quirks, why this source is here, who to talk to.
````

**Required:** `id`, and at least one entry in `sources` with a `url` and a `method`.
Everything else is optional.

**Unknown keys are allowed.** Adding new information is always fine — `hours:`, `contact:`,
`logo:`, anything. Sync stores keys it does not recognise in the `extra` jsonb column, so no
migration is needed to record something new (ADR-007).

**Additive only.** Never rename or repurpose an existing key. If a key turns out to be wrong,
add the new key and list the old one under [Deprecated keys](#deprecated-keys) below. That is
what keeps an entry written in 2026 readable in 2030.

`schema: 1` in the frontmatter is the format version. A file without it is invalid.

---

## Field reference

### Entry fields

| Field | Required | Meaning |
| --- | --- | --- |
| `id` | yes | Permanent lowercase slug. **Never changes**, not even if the business renames or moves. It is the join key to the database and to the run history (ADR-007). |
| `status` | no (defaults to `proposed`) | Lifecycle state. See [status values](#status-adr-008). |
| `place_id` | no | Google Places place ID. The **only** field that may be persisted from a Places response (ADR-001). |
| `category` | no | Freeform bucket — `restaurant`, `cidery`, `bakery`, `gov`, etc. Not an enum; used for grouping, not logic. |
| `partner` | no | `true` when the business is a Block Party partner. Absent means not a partner. |
| `added_by` | no | `jesse` or `agent:<name>` (e.g. `agent:claude`). Says who proposed the entry (ADR-008). |
| `tier` | no (defaults to `listed`) | What the entry is *for*, and how often it is checked. See [tier values](#tier-adr-011). |
| `aka` | no | Other names this place is known by. Discovery treats them as already held, so the same place stops being proposed under a second name every month. This is how a human settles "Kennedy Elementary is Kennedy Community School" permanently — no rule can work that out. |
| — | — | *Roster-side twin:* discovery's per-town `aliases` list folds two **candidate** names into one before either becomes an entry (Sal's Bar / Sal's Bar and Grill). `aka` settles a candidate against an entry that already exists; `aliases` settles two candidates against each other. |
| `venues` | no | Buildings, rooms and fields inside this place that events name as their place ("Sexton Arena" at Saint John's). An event held at one shows this place's picture. Not other names for the place itself: those are `aka`. A venue's town may follow a comma ("Koronis Civic Arena, Paynesville"): only the part before it is matched, and event photos taken in that town count as home (BP app event-photos 10). |
| `at` | no | `[lat, lng]` of the place's main door, hand-checked against its own site and OpenStreetMap's footprint, or from two separate checks that agree within 300 m (Overture's point and the Census geocoder, Jesse, 2026-11-29; or either with the state's address points or OpenStreetMap, which only confirm and are never stored; watch-every-place 60). Its comment names the two checks. An event whose place line is empty or names this place goes here on the map (`scripts/spots.py`, BP app map-reset). |
| `venue_at` | no | Each name a place line uses for a building of this place, mapped to that building's `[lat, lng]` (`"Sexton Arena": [45.57979, -94.39622]`). An event that names one goes there on the map, an away game included. Kept apart from `venues`, which stays a list of names. |
| `venue_only` | no | `true` when the place only lends its space (a field, an arena) and has nothing of its own to read: the morning report's "Busy but not watched" line, places that held Events in the last 60 days with no watched page, leaves it out (`scripts/morning.py` `busy_lines`, BP app watch-every-place 28). `true` or `false` only. |
| `newsroom` | no | `true` for a news outlet or a public office (city, county, newspaper, radio, post office, utility): its News keeps the News card (`write_judged.newsroom`, BP app post-card 02). |
| `outlet` | no | `true` for a newsroom that reports on the whole area (WJON, the Newsleaders, a nearby city's news flashes; BP app area-news 02). Its feed's stories come in by where they happen, not by who posted them: about the Town, News or an Event as from any source; from a town on the town file's `area_towns` or an area on its `area_regions`, Area news, shown only at level 4 or 5; from anywhere else, skipped (`write_judged.outlet_place`). Only its stories since the feed's last save reach the models (`morning.new_stories`). An outside outlet has no address, so no page in the app. |
| `names_area` | no | `true` for an outlet that writes for the whole state (Minnesota Public Radio; BP app area-news 14): only its stories whose headline or full text names the town, a name on the town file's `news_words` or an `area_towns` town reach the models, each with the sentences that name it (`morning.area_stories`). The full text is its feed's own, read again; "Minnesota" or "Central Minnesota" alone doesn't pass. |
| `shows` | no | The address of the newest page of an outlet's site map, `{year}` standing for the year in it, for the radio shows its feed leaves out (Minnesota Public Radio's `/episode/` links; BP app area-news 15). Each morning the shows since the feed's last save are read, each on its own page (its `<article>` only), and come in as `names_area` says, so the entry needs that too. One listed before it airs waits for its own time; one that can't be read is tried 3 mornings, and until then the feed's last save stays where it was (`morning.radio_shows`). |
| `paywall` | no | `true` for an outlet whose stories may ask for a subscription (St. Cloud LIVE). They still show, and a tap opens the story (Jesse, 2026-12-22); when a free outlet tells the same story the same morning, the free one is kept. |
| `home_only` | no | `true` for a place in another town kept only for what it holds at this town's places (the Stearns History Museum, St. Cloud, for its days at Bad Habit Brewing): the writer skips its `announced` items at its own building or a place the registry doesn't know (`scripts/write_judged.py` `skip_reason`, BP app data-audit 04, Jesse 2026-12-05), and finds the venue of the days it keeps by name before the judge's town (`event_of`). A nearby place whose own events belong in the feed (an area school, Hemker Park & Zoo) doesn't take it. |
| `inside` | no | The `id` of the place whose space this one runs in, as its own business or program: a kitchen in a food hall (Joetown Burgers in The House Food & Tap), a gift shop a monastery runs, a library building of a college. Sharing the host's address is then expected, never a sign of a double, and a sweep for doubles or closed places leaves it alone (Jesse, 2026-11-18: "joetown burgers is a place"). Its own page on the host's site goes in its `sources`; its pictures, logo and About are its own, never the host's (BP app place-pages 09). Separate businesses with their own suites in one building don't take it. |
| `run_by` | no | The group that runs this place, when the place has no logo of its own: an entry's `id`, or the group's own site (`https://…`) when it has no entry. The place then shows that group's logo, off the Businesses wall, and the group's social page counts as the place's on its page in the app (Kidstop is run by the Boys & Girls Clubs of Central Minnesota; Jesse, 2026-12-20); in the social watch's list that page is filed under the group's own entry, so its posts wear the group's name (2026-12-23, One account, one place). The Town data loop's `profile` Misses read it (BP app town-data-loop). Not for city parks or rental buildings: they keep their own photo (Jesse, 2026-12-20). |
| `clubs_page` | no | A school's page that lists its clubs. On Sundays the morning job reads it through the polite fetcher for each club's meeting time, kept in `team_activities.meets` (`scripts/meeting_times.py`, BP app nothing-scheduled 05). Never read for Events, so it isn't one of `sources`. |
| `place_type` | no | `Business`, `Community group`, `Church`, `School / college`, `Government` or `Park / historic`. Set by verification so "businesses only" is a filter, not a second list. |
| `address`, `phone` | no | Where the place is and how to reach it, from a non-Google source only (ADR-016). Verification's drafts fill them in. |
| `hours_from` | no | `website` when the place's own site or posts have newer hours than Google: the monthly accounts run then leaves its `places.hours` alone (Jesse, 2026-10-26). A week the social watch reads from a place's own post needs no switch: it carries `from` (the post, when, and what it changed) in `places.hours`, and the monthly run leaves that alone too (BP app business-hours 02). |
| `proposal` | no | The id (or a list of ids) of an owner's ask in `place_proposals`, from the app's "Not here? Add your business" (BP app business-accounts 05). Most asks go live at Send on the AI check's two yeses and need no entry here (BP app source-registry skill, "An owner asked for a page"); this is for one the check left open. On a new entry it holds the Place's row back until an agent's checks set `status: active`; once the row exists, `scripts/place_rows.py --apply` makes the owner's Claim, waiting for Jesse's Approve. An ask for a place already here goes on that entry, with the owner's name for it in `aka`: no second entry. |
| `entity` | no (defaults to `place`) | What kind of thing this is. The registry lists **places**; events live in their own table and are what a place's sources produce (ADR-013). |
| `sources` | yes | List of places to look. At least one. |

### Source fields (`sources[]`)

| Field | Required | Meaning |
| --- | --- | --- |
| `url` | yes | The URL to read, or the literal `TODO` when it is not known yet. **Never invent a URL** — a guessed URL scrapes a stranger's site under a local business's name (ADR-007). An `active` entry may not carry a `TODO` url **when its `method` is `fetch` or `api`** — those mean "go and read this", and there is nothing at TODO to read. A `submission` source may carry `TODO` at any status: it is never read, and two thirds of this town has no website (ADR-015). |
| `method` | yes | How this source is read. See [allowed values](#allowed-values). |
| `read_from` | no | `firecrawl`: a Finalsite calendar that refuses the cloud and whose school allows our reading (District 742, Jesse, 2026-12-25). The morning job reads it through Firecrawl's basic proxy on Mondays and Thursdays (7 credits for the three) and keeps the items in Storage (`place-sources/firecrawl-reads/`) for the days between; a failed read is a failing source, asked again the next day. Never for a site that refuses our reader by name or by robots. |
| `coops` | no | On a school's `mshsl` source: the names of the co-ops its teams play in that name none of its towns (`[River Lakes]`). A co-op joined with a hyphen or slash ("Royalton/Upsala") needs none. A game counts as ours when one of these plays in it (`read_events.ours`, BP app watch-every-place 77). |
| `added_by` | no | `agent:hunt <day>` on a page the Hunt set live with no yes from Jesse (ADR-024). Absent on every other page. |
| `kind` | no | What kind of thing the URL is. |
| `trust` | no | How much one mention from this source is worth. |

---

## Allowed values

### `method`

| Value | Meaning |
| --- | --- |
| `fetch` | The runner requests the URL directly and hashes the result. |
| `search_snippet` | The runner cannot fetch it — an agent answers with a web search instead, restricted to that site where possible. Used when a site blocks bots. |
| `submission` | The information arrives from a human submission, not from reading the URL. Not fetched. |
| `api` | Read through a structured API rather than a page fetch. Not yet handled by the runner. |

### `trust` (ADR-001)

| Value | Meaning |
| --- | --- |
| `official` | The place's own channel or a government channel. |
| `squishy` | Secondhand — a community page, an aggregator, someone else's post. |

Either publishes on its first mention (Jesse, 2026-10-26: "only hold back if its the exact same"); the trust is kept on each mention.

### `kind`

`website` · `instagram` · `facebook` · `ical` · `rss` · `gov`

### `status` (ADR-008)

| Value | Meaning |
| --- | --- |
| `proposed` | Not live. The runner ignores it. **This is the only status an agent may set**, but for the Hunt's pages (ADR-024). |
| `active` | Live. Read on every run. **Only Jesse sets this**; the Hunt may add a page to an entry that has it (ADR-024). |
| `paused` | Temporarily skipped — seasonal business, site down for weeks. |
| `retired` | Permanently out of use. |

**Never delete an entry.** Set `status: retired` and say why in `Notes:`. A deleted entry takes
its history with it; a retired one explains itself two years later (ADR-008).

### `tier` (ADR-011)

`status` says whether the runner may read an entry. `tier` says what it is for. They are
independent — a `listed` entry can be `proposed`, `active`, `paused` or `retired`.

| Value | What it is | Publishes | How it is promoted | Cadence |
| --- | --- | --- | --- | --- |
| `watched` | A real URL whose content changes — events, hours, announcements | yes | by Jesse, one approval page per batch (ADR-022); or by the Hunt while its nights are on, two agents agreeing (ADR-024) | every run |
| `listed` | The place exists: name, location, category. Nothing to fetch | no | **batch, by category** | re-verified quarterly |
| `submitted` | No web presence; the owner tells Block Party directly | yes | per entry, by Jesse | when something arrives |

`listed` is what makes batch approval safe: it is *defined* by publishing nothing, which
is the exact property ADR-008 was protecting. The worst case for a bad `listed` entry is
a wrong pin on a map — visible, and cheap to fix.

An entry moving from `listed` to `watched` crosses the publishing line, so Jesse sees each
one before it moves: `find_calendars.py --pick` chooses up to three pages per place, Jesse
unticks what he doesn't trust on one approval page, and `find_calendars.py --promote` applies
his ticks (ADR-022). Discovery never re-tiers on its own. One exception (Jesse, 2026-12-29: "yes to spec"), while he has
the Hunt's nights turned on: the Hunt adds the page behind an Event the app lacked. When two agents agree, at most 2 a night and
never Facebook or Instagram are that spec's conditions, the agent's default (ADR-024).

---

## Rules

- **Always append `MN` to St. Joseph searches.** Any web search for a St. Joseph source
  includes "MN"; without it, results are St. Joseph, Missouri and St. Joseph, Michigan
  (ADR-006).
- **Robots claims are measured, not asserted (ADR-012).** Before an entry is set to
  `search_snippet` because "the site blocks robots", read the robots rule and record it.
  `stjosephmn.gov` was marked blocked for weeks and is not — its robots.txt blocks
  `/admin`, `/search`, `/map` and `/currentevents`, and nothing else. That mistake cost
  the registry the city's calendar feeds until 2026-09-23. `joetownmn.com` does block and
  stays `search_snippet`. `stjosephchamber.com` permits crawlers but has blocked this
  Mac's IP since 2026-09-23 (next rule), so discovery reads the member list
  `scripts/harvest_chamber.py` saved through Firecrawl.
  `mblsportal.sos.mn.gov` (Minnesota Secretary of State filings) has `Disallow: /` for
  every agent (measured 2026-10-04): never fetched; filings count only as search snippets.
  `mshsl.org` bars every PDF (`Disallow: *.pdf`, measured 2026-12-09); Jesse said read its
  results PDFs anyway ("do it anyways", BP app team-pages 09): `team_seasons.get_pdf` only.
- **A page our fetch can't reach, or that is built by JavaScript, goes through Firecrawl**
  (`run.py`, Jesse 2026-10-22). That includes a page robots.txt keeps our own fetcher out of:
  Jesse lifted that limit for Firecrawl the same day (our fetcher still obeys robots.txt). A
  feed is read raw so its items survive. Not a 404 (Firecrawl gets the same 404), and not
  Facebook or Instagram, which Firecrawl refuses (Apify reads those, ADR-020). It stops at 40
  pages a run (1 credit each; the plan has 1,000 a month): when the run reports the cap was
  hit, tell Jesse, who will pay for a bigger plan. The morning report says how many credits are
  left, with a heads-up when the pace runs out before the reset. The cloud routine needs
  `FIRECRAWL_API_KEY`; on the Mac it goes through Composio.
- **A 403 usually means "slow down", not "go away" (ADR-014).** `stjosephchamber.com` was
  written off as blocking us and is not: it serves our honest bot user-agent HTTP 200 and
  **403s a Chrome user-agent**, which is an anti-scraper rule, not a wall. Its robots.txt
  has no `Disallow` at all — it asks only for `Crawl-delay: 10`, and every 403 we saw was
  it asking us to slow down while we ignored that. Obey `Crawl-delay`, count reading
  robots.txt as a request, back off and retry on a 403, and only then call a source
  blocked. A browser identity is the chamber's way *out*, not in.
- **When neither our fetch nor Firecrawl can read a page Jesse wants, Apify's proxy may
  (ADR-023, Jesse 2026-10-25).** Name the site and its cost to Jesse first. Public pages only.
- **Getting in is not the same as being able to read it.** The chamber page renders its
  member list client-side; the members are on the 22 category pages. Access and
  readability are two problems and both need solving before a source counts.
- **Prefer a feed to a page (ADR-012).** Where a site publishes iCal or RSS, that is the
  source. An HTML page that renders its content in JavaScript is not a source at all — the
  snapshot will be filter chrome. Find the feed, or fall back to `search_snippet`.
- **One file per town**, named `sources/<town>-mn.md` (ADR-006). Every other `.md` in this
  folder is read as a town file too, unless `scripts/registry.py` skips it by name (it skips
  `README.md` and `CONTEXT.md`). Put new docs elsewhere, or add them to that list.
- **Registry lives at the repo root**, in this folder. The Android repo and the waitlist repo
  link here instead of keeping their own copies (ADR-004).
- **Map spots: the registry first, then where two free maps agree (BP app inside-cards 20).**
  `scripts/spots.py` puts each upcoming Event at a spot, in this order: `spots/<town>-mn.yaml`
  (a place line matched whole with its town, chosen by hand: a downtown, an away place the maps
  miss, or `null` for a line naming no one place); an entry's `venue_at` and `at`; else where
  Overture and OpenStreetMap agree (`scripts/find_spots.py`, rules in its docstring). Online, a bare town
  (the near towns, and any Minnesota city on `spots/minnesota-cities.txt`), a town and another state ("Naples, Fla.")
  and a state or region alone ("Southern California") name no one place too (`where.is_nowhere`, BP app no-one-place
  01): `club_events.no_place` is set and the Event page shows no Map button. The morning report lists each line newly
  marked, with its case, under "New at no one place". Apple's spots are never used, since Apple's terms forbid storing them or drawing
  them on our Mapbox map (Jesse, 2026-11-06). A place line the maps can't agree on stays without
  a spot and opens Apple Maps, until someone adds it here, or until two searches agree on its street address:
  `spots/found-by-address.yaml` holds the 81 found by hand on 2026-11-09, and `scripts/venue_spots.py` does the same
  each morning for new lines (two helpers, `models/venue-spot.md`; the US Census geocoder turns the address into a
  point; `club_events.spot_looked_at` keeps a line from being looked up daily). The cloud can't read the OpenStreetMap
  file (Geofabrik resets its connection), so the morning doesn't read the maps at all (Jesse, 2026-11-10). Never run `spots.py --write` from a
  Mac with the maps: a spot placed by address is not the maps' answer, and that fill would empty it.
- **Runners default to dry-run.** Writing to production requires an explicit `--write`
  (ADR-009).
- **Run `sources/validate` after every edit.** It is instant, and it is the only thing between
  a typo and a broken 6am run.
- **Run `python3 sources/scripts/check_flags.py` after editing `sources/models/flag.md` or
  changing the cheap model.** It reads the saved test pages three times, must catch at
  least 9 of 10 of what the better model found (Jesse, 2026-10-13), and must put no flag on a day
  the host never set (last spring's list dated next spring; BP app backlog 162).
- **Measure coverage with `sources/discover`, not by counting entries.** ADR-010 measures
  against an external roster — Overture, OpenStreetMap, a Google Maps sweep and the local
  directories — so the number that matters is how many places exist that the registry
  does not have. A town is its ZIP codes (ADR-019); duplicates merge only on certainty
  (ADR-018).
- **Then `sources/verify` decides what is open** and writes the drafts, the retire list
  and the outreach list. A place only Google knows needs a non-Google source before it
  is proposed (ADR-016); a place is the organisation, not the building (ADR-017). Agents
  write `proposed` entries only; promoting and retiring stay with Jesse (ADR-008; the Hunt's pages: ADR-024). The
  `town-discovery` and `town-verify` skills are the playbook.
- **The census keeps its working files in `~/Documents/town-census/.runs`**, not in a
  checkout's `.runs/`: the research behind its verdicts took days of searching and is
  reused for 90 days, so it can't vanish with a worktree (ADR-009: what is worth keeping
  is written somewhere else). `BP_CENSUS_RUNS` points it elsewhere.

### Jesse's standing rules

Moved from `MEMORY.md` on 2026-12-03 (BP app faster-ships 07). They outrank the rules above;
rewrite a rule's line when Jesse changes it.

- 2026-12-24 — **Community Events lead the morning's standouts** (Jesse, 2026-12-23: "things for the community are
  more events of the day. So DJ Henry, I feel like should be above that because it's fun"; BP app event-of-the-day
  02). What is open to everyone and fun or useful ranks above every game and meet that is not a Big game
  (Importance 4 or 5); the Town's top pick is never a plain game while a community Event is worth going to. The
  model's rules say it (`sources/models/standouts.md`), and the step that saves its list holds it whatever the
  model answered (`plan_standouts` in `morning.py`: a `sports` line under Importance 4 goes after every other
  line). A part of the day with only games keeps its best game and is not filled.

- 2026-12-23 — **One account, one place: the body that runs it** (Jesse, on a District 742 post shown as Kennedy
  Community School's: "That is wrong. It should be District 742"; BP app news 04). A Facebook or Instagram account is
  filed in `sources/social/<town>.json` under the place whose own account it is, never under a member of the body
  that runs it: a district's is the district's, a parent company's the company's. A company's one account for every
  branch stays with its place here when the place goes by the company's name (Coborn's, Caribou Coffee; Jesse's
  yes, 2026-12-23): the name on the post is right. Every post wears the name it is filed under: its row's `name`,
  the entry's own or one of its `aka` (the post office's row is `US Postal Service`). A page joins the list with `owner_checked`, the day Two-checks (`accounts.py owner`, rule `both`) said
  it is that place's own; an account of a body the town doesn't need gets `skip` and its reason instead. `accounts.py`'s
  selftest refuses a row without the mark and a list that files one account under two places, and its monthly report
  never offers a place an account another place owns.
- 2026-11-05 — **Every game between two teams draws the white card, at every level, and says its level**
  (Jesse: "create the teams profile and card whenever theres a new one that comes up. they should all be white
  cards"). A name a schedule writes makes its own team in the morning run (`write_judged.team_of`); a placeholder stays
  a plain card with a "who is this" line. A game shows nowhere until both teams have logos (status `waiting_logo`, set by a
  trigger; the morning report names them; Jesse chose hidden over plain), except at middle school level or younger, where a
  team with no logo shows its first letter (Jesse: "letters are fine that should only be for middle school or younger"). A team from out of town gets no page of its own
  (Jesse: "dont give them their own page"). **Supersedes** "no reader makes a team" of 2026-10-26.
- 2026-12-27 — **An Event Jesse took off photos stays off, on every date** (Jesse, of the Knights of Columbus breakfast:
  "opt out of the photo for this ... just have that icon instead"): the morning's photo step never looks for a photo or
  a flyer for it, and it shows the small card with its host's logo (`place_photos.NO_PHOTO`). BP app event-photos 37.
- 2026-11-16 — **A sport without logos gets a photo of its own only when it's a special game** (Jesse: "we only show photos for special games season starters or playoffs ect. if we can find good ones"): an opener, a playoff, a section, state or championship meet, homecoming, senior night (`place_photos.SPECIAL`). Every other meet keeps the scene pool. BP app event-photos 22. A game between two teams never shows a photo, on its page or its card: only its teams' logos and colors (Jesse, 2027-01-01, BP app game-card 53; it replaces 2026-11-30's). Our team's action photo (`sources/scripts/game_photos.py`, two helpers agreeing it shows that team playing) tops that team's page alone.
- 2026-11-07 — **An Event's photo is the best fit, by judgment, not by a fixed order** (Jesse: "stop being so concrete with needs to be photo of live event", "keep flyer", "more tailored for best fitting and having judgment"). It needn't show the Event happening: a recent photo of the place set up or lit as the Event will look, or a shop's staff for its sale, fits, and fresh usually beats old. People, freshness, own-versus-elsewhere are weighed, none wins by rule: the WinterWalk festival's new post of downtown with the lit tree beat last December's crowd. The host's own flyer true of the Event stays. The picker works as a news photo editor (Jesse, 2026-11-07: "i agree", BP app dig-deeper 25): a picture runs only when its true caption shows this Event, its person, its thing or its place dressed for it; another place, another kind of event, the place's people doing something else, a building's outside or an empty room never do. `sources/models/event-photo.md`, `dig.md`; the dig lays a site or news pick beside the host's posts for one picker (BP app dig-deeper 23).
- 2026-11-22 — **The photo judge reasons out whether a photo shows exactly what its Event or News is about, and that is good**
  (Jesse, of a scoop of the week's flavour marked weak: "an image of what the news is directly about just like how protrait of
  person works. we need to have the ai use its reasoning"): the person, the product, the dish a post announces run like a
  portrait; examples guide it, not a list to match. Down only for what a neighbour would call wrong at a glance. BP app
  event-photos 30, `sources/models/photo-judge.md`. The same judge sees each photo the app matched to an
  upcoming Event (a scene, or its place's cover) on that Event, games between two teams aside: two judges saying down
  keep it off that Event only (`public.event_photo_fit`, BP app event-photos 38). For an Event people watch, a fresh look at the photo alone comes first
  (Jesse, 2026-11-23, of a play's cast reading to schoolchildren: "this photo is wrong"): its people off doing something
  else come down, even in costume. The same host's other play stays up (Jesse, 2026-11-23, "yes" to leaving that rule out).
  BP app event-photos 32, `sources/models/photo-look.md`.
- 2026-12-22 — **A news outlet's story comes in by what it is about** (Jesse's grill, BP app area-news map and 02).
  About St. Joseph (St. Joseph, or a St. Joseph place, school or person, CSB and SJU included, is its subject; a passing
  mention is not): in at any level. From within 25 miles, measured from where the story happens, or about an area that
  holds St. Joseph: **Area news**, in only at level 4 or 5 from the two importance helpers, rated for a St. Joseph
  neighbour, the lower level counting. Never in, for St. Joseph or the area: crime and arrests, court cases, obituaries,
  state or national politics, crashes, opinion columns, letters, paid or sponsored posts, contests, national wire
  stories; a danger people must act on stays under the must-know rule. A game story is News under the same bar until its
  team's followers can be shown it (area-news 05). One story from several outlets is one News: the free outlet's first.
  The judge calls the story (`models/judge.md`, A news outlet's stories), the writer decides by its town
  (`towns/<town>.yaml` `area_towns`, `area_regions`), `importance.py` publishes it. The check:
  `scripts/check_outlets.py`, 9 of 10 against the hand calls in BP app `docs/plans/area-news/assets/02-judge-check/`.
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
- 2026-12-30 — **An Event's own host takes it over from a paper's list** (Jesse, "yes to all"; the School of Theology's
  talk of Jan 15 stood under the diocese's paper, which has no page, so its page showed no host). Once the host's own
  calendar lists it, at a place that is the host's, the Event takes that host's name, link and id
  (`write_judged.host_listing`, `take_over`); the paper's listing stays its Mention. Never a game, and never over
  another official listing.
- 2026-11-06 — A host's read that gives no time leaves its Event's time alone (Jesse: "yes i agree"): a Mention
  only (`write_judged.plan`). A listing with its own id still updates when it drops its time.
- 2026-12-21 — **The host's newest post wins over its own listing** when the post comes from the host and names the
  Event's day (Jesse: "yes", BP app agent-architecture 20; Magic the Gathering's 6:30 PM post over the campus
  calendar's 6 PM). Every new day or start, from the parts step, the feed judges or the morning's `[check]` settle,
  goes through one rule, `main_source.time_rule`: a saved show is never dropped, no move makes a copy, only a newer
  post puts back what a post replaced, and a fix Sunday's follow-up makes again yields to a post its host made since.
  The fix leaves the stamp (`main_source.write_time`, backlog 55), so the next re-read keeps it. A saved part goes only
  when the page or post it came from, read again by both helpers, no longer gives it; a read that lacks it keeps it.
  **Supersedes**, for times only, "go closest to main source" of 2026-12-09: the listing still settles two checks
  that disagree.
- 2026-12-29 — **A game goes in only when a school or club we cover plays in it** (Jesse, of Spring Lake Park vs Duluth East at
  Sartell: "those teams aren't even like in the area"; BP app watch-every-place 77). Covered: every team the registry
  reads, its co-ops (`coops`), and a team with a page in the app (`teams.local`). The writer leaves the rest out
  (`write_judged.event_of`) and the morning report counts and names them. A game's host is a school that
  plays in it, never one that only lends its gym (Jesse, of ROCORI vs St. Croix Prep under St. John's Prep's logo: "make sure
  its a perminate fix"; watch-every-place 83), and its link a page of a team that plays or the game's own. **Supersedes** "whichever schools play" of
  2026-10-14. A meet keeps its own rule.
- 2026-12-25 — **A tournament's own page wins over the schools' calendars for its games' starts and places** (Jesse: "yes to
  both"; BP app watch-every-place 68; Apollo vs Champlin Park, 8 PM at St. Cloud State on every school's page, 5:30 PM at
  Apollo on the organizer's). The town file's `tournaments` names each page; `scripts/tournaments.py` reads it every morning,
  fixes through the one time rule above, and names a game of a team with a page in the app that the app lacks as a
  "Missing date" line. A host's own post still wins over the page.
- 2026-12-29 — **A tournament held in St. Joseph or Collegeville is one Event for everyone at each site there, even with no
  local team playing** (Jesse's "Yes", on the Granite City Classic; BP app watch-every-place 74). The sites are the town file's `here`;
  `tournaments.py` makes the Event through `write_judged`, from the first game's start to the last day, with no teams. Its games
  between two teams from away stay out. A site in another town makes none.
- 2026-12-21 — **Two separate checks agree through one module**, `scripts/two_checks.py` (BP app agent-architecture
  C), by one of three rules: `both` (each says yes or agree; anything else is no), `lower` (each gives a level, the
  lowest counts) and `same` (each gives a value; only one they all give counts). A check down means no verdict, the
  item waits. Splits are kept in `private.two_check_splits`, whose `settle` holds the rule's name.
- 2026-12-24 — **A News is held back as a repeat only when two helpers both call it a repeat** (Jesse's yes to "a News is
  held back only when two helpers name the same story"; BP app area-news 07): one helper held St. Cloud LIVE's "Buslee
  finds fit at CSB" back as another story. Two helpers read each batch (`models/morning.md`), and
  `write_judged.same_story_both` settles them by Two-checks' `both` (the agent's pick): a null from either, or a helper with no
  answer, lets the News go up; the row kept is the first helper's (a place that told a story twice has two right
  rows, and the same-row rule read under the bar). The Events' same-event check stays one helper's. The check:
  `scripts/check_repeats.py`, 9 of 10 repeats held back and at most 1 in 50 of the others.

---

## Glossary

The registry's words — Registry, Entry, Source, Place, Town, Discovery, Verification,
Verdict and the rest — are defined in [`CONTEXT.md`](CONTEXT.md).

---

## Deprecated keys

None yet. When a key is replaced, it is listed here with its replacement and the date — the
key itself is never renamed or reused (ADR-007).
