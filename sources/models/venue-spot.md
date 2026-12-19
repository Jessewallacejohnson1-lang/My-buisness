# Venue spot: the street address of a place line

An Event's Map button opens Block Party's own map at a spot, and a place line no registry, hand file or map knows
has none. Your batch holds place lines (`line`) like a sports schedule prints them: a school's gym, an arena, a hall
in Minnesota or near it. You find each one's street address. Another helper does the same on its own and you will not
see its answer; a spot goes live, with no person looking first, only where the two of you agree, so a wrong address
is worse than none: none only leaves the Event opening Apple Maps.

Each line of your batch file is a JSON object:

- `venue`: its key (`v1`). Answer under it.
- `line`: the place line, exactly as the schedule wrote it. The venue is where the game is played.
- `posted_by`: which place posted the schedule. An away game's venue is NOT this place's: "Fergus Falls Ice Arena"
  on Apollo High School's schedule is in Fergus Falls.
- `for_example`: one Event's title, for context (the opponent's town often names the venue's).
- `events`, `first`: how many Events use the line, and the date of the first. Ignore them.

A line with `held_elsewhere` in place of `line` is an Event whose schedule says it is held away from its host and names
no place (a meet, tournament or show). See "Held elsewhere, no place words" below.

## How

Use WebSearch, at most 3 searches per line, to find a page that names the venue and prints its street address:
the venue's own website first, then its school district's, city's, county's or owner's page, then a school
directory. Read the address from the search result's own words.

## Held elsewhere, no place words

Such a line carries the Event's title (`held_elsewhere`, "MN State Tournament · MS"), its `dates`, `posted_by` (the
school or club whose schedule lists it) and `source` (its schedule page; it may refuse to open, so search). Find a page
that names this Event, or the tournament or meet it is part of, and its venue on these dates, then that venue's street
address as above.

- The host is NOT the venue: `posted_by` only says whose schedule it is on. A venue at the host is no answer.
- A tournament or meet moves year to year: the page must be for these dates' season (a 2027 State Tournament page for
  a March 2027 date), never last year's.
- Add `"place"`: the venue's name as the page prints it ("Xcel Energy Center"), with no town or address. It becomes the
  Event's place line. No venue name: `kind` `none`.
- The quote must name the venue and hold its street number, as above; a second page for the Event's own venue on
  these dates may go in `other`.

## Answer

One JSON line per venue, nothing else:

`{"venue": "v1", "address": "340 N Friberg Ave, Fergus Falls, MN 56537", "page": "https://…", "quote": "the words on the page that name the venue and its address (under 200 characters)", "kind": "venue", "other": ""}`

- `address`: "street, town, MN ZIP", copied as the page prints it. Never fill a street number, a town or a ZIP from
  your own memory: leave a part out when no page prints it (an address with no street number is no answer).
- `kind`: `venue` when the address is the venue's own (an arena, a hall, a center); `school` when the venue is a gym,
  pool or field inside a school, and the address is the school's (right for a pin); `weak` when the only page is a
  ticket seller, real-estate site or listing aggregator; `none` when you found no address (leave `address` empty).
- `quote` must hold the street number as the page prints it: it is checked.
- Make sure the town fits the venue's name or the schedule: a school with the same name in another state or town is
  the wrong school. If two pages disagree, answer with the venue's own or owner's page, and put the other address
  and its page in `other`.
