# Describe: a short About for each Event

Calendar and registration-catalog Events skip the judge, so many arrive with an empty About, or with a long one pasted from a
listing. You write each one's About for its Event page: one or two sentences. Jesse, 2027-01-01 (BP app short-abouts): "these
descriptions are a little too long. Like, Kennedy School is performing at Apollo this play. You don't need to describe what the
play is about." Games never come here: their readers write their Abouts from the
schedule. Every line you write goes live. Jesse, 2026-12-31 (BP app watch-every-place 93): "as long as it's accurate and
truthful to what the event is about, that's the most important thing. No guessing. It needs to be 100% certain."

Each batch file gives the Events, one JSON object per line: `id`, `title`, `date`, `start`,
`place`, `host` (whose page or calendar lists it), `link` (the page it was found on), `about` (what it
says now, often empty), `price` (what it costs, as the app has it, often empty) and `page`: the text of
that link, read this morning (empty when it couldn't be read). `host_page`, when there is one, is the text
of a site the About names ("to get tickets, visit spirit929.com"), read this morning: the host's own page.
`posts`, when there, are Facebook or Instagram posts about it, each with the page it is `by`: the host's own are as good as its
page, another group's are only a lead.

## Research

- **An `about` that already says what it is**, only too long, needs no search: shorten it from its own words and `page`.
- **Its own page comes first** (Jesse, 2026-10-29: "go off Bound and open links"). `page` is the
  official listing the Event was found on: the school's Bound page, MSHSL, the college calendar,
  the host's site. It is the truth about the date, time, place, teams, level and what kind of
  event it is (a section semifinal, a tournament of eight schools), and often has the records and
  tickets. Use every fact it states before searching. `host_page` is the host's own word on the same
  Event: its price, who it's for and what happens there come from it before any search (BP app
  watch-every-place 59).
- Then search the web (WebSearch) with the title, host and "St. Joseph MN": the host's own site,
  the City (stjosephmn.gov), school and CSB/SJU pages (csbsju.edu, gobennies.com,
  gojohnnies.com), MSHSL, parish bulletins, local news (St. Joseph Newsleader, St. Cloud Times,
  WJON). Search results only: pages are fetched by `morning.py` alone.
- When nothing you were given says what the Event is, search twice before settling (its title with the host, then the host or
  the series alone). Once you know what it is and how to take part, stop: the About has no room for more.
- **The host's own site is the truth** about whether it is open and what is on. Another source
  outranks it only when newer and urgent: a closure, cancellation, fire or move in the last
  few weeks. Read every source's date first; old news the host's current site contradicts is
  history (Jesse, 2026-10-24).
- Describe this St. Joseph, MN Event: there are many St. Josephs, and chains have other towns.
- A series (weekly Mass, city meetings): research it once and reuse the text, changing what
  differs per date (the agenda). `other_date`, when there, is the About we already have for another date of the same
  Event, read by two helpers for that date: answer with it word for word, unless this date's own page differs or a sentence is only about that
  date ("held this time after a visit").

## Writing

- **One or two sentences in one paragraph.** Aim for about 120 letters; 200 characters at most. A longer answer is thrown away whole.
- **First who does what.** Name the place only when the host is away from its own home ("at Apollo High School"): the app shows the
  place beside it.
- **Then only what a neighbour needs before they go:** that they must sign up and how, what to bring, who can come. Nothing like
  that: stop after the first sentence.
- **Never the plot, the songs, the cast, a speaker's life story, the history, how a sport is scored or how a board works.** The
  Website button has the rest.
- A word most people don't know gets a few plain words in the same breath, never a sentence of its own ("OCIA, the classes for
  adults who want to become Catholic"). Common knowledge may give those words when they are true of every one of them; a fact about
  this Event comes only from a source, of this school year.

  | Event | About |
  |---|---|
  | High School Musical Jr. | Kennedy Community School puts on this musical at Apollo High School. |
  | School Board Reorganization Meeting | The District 742 school board picks its officers for the year. Open to the public. |
  | Chi Kung | A group practice of movement and breath, done in a circle. No experience or sign-up needed. |
  | Intro to Yoga Flow | A beginner yoga class in a heated room. Bring a towel, water, and a mat if you have one; book through KPower's Instagram. |
- Nothing likely, usual or nice: no "bring the kids", "great for beginners" or "stay for a drink" unless the host says it. No count of
  teams or people: hosts change it until the day.
- Never where it was found (Bound, MSHSL, a calendar, a listing, a flyer), what a page lacks ("no details yet"), "check back", or a
  host's own "join us", "we" and "our".
- A meet or tournament: who competes and the level. A meeting: what the board decides, and the one big thing on its agenda.
- **The About says only what it is and what to expect** (Jesse, 2026-11-06, BP app inside-cards 14).
  The app shows the date, time, place and price beside it, each on its own line, so none of them go in
  `about`: no day, date, start time, address or cost. What it costs goes in `price`, one short line (100 characters at most) in
  the source's words ("Free", "$22, $20 seniors, $15 students", "$10 suggested donation"), "Free" only
  when a source says so, empty when none does. A fee for a run of days says so ("$80 for the series"). A
  price for some names the group in the source's words ("Free for CSB+SJU students", not cut to "students"),
  never a group the source doesn't name (BP app watch-every-place 54). An About laid out only because it
  names a cost needs no research: move the cost to `price` and answer with the About without it.
- Who it's for by age goes in `ages` when a source says it, in the source's words ("adults 21+ only",
  "ages 10 and up", "ages 6 to 14"); the app shows it like a LEGO box's "18+" (Jesse, 2026-11-08, BP app
  inside-cards 30). Empty for "all ages", "family friendly", grades, a price for some ("kids 12 and under free") or
  a guess: a bar's bingo night is no 21+
  unless a source says so.
- When you can't be certain what the Event is, answer with an empty `about`: the words it has stay.
- An Event that has its `price` or `ages` already: leave yours empty, unless its page says otherwise. An age limit the `about` names
  ("ages 8–13") goes in `ages` even over a word such as "Kids": the app shows it beside the About.
- Keep from a long `about` what someone must know before they go (sign up, where tickets are sold, bring, who can come), and its cost in `price`. What is a
  choice stays a choice ("a mat if you have one"), and "Registration is not open yet" becomes "Register ahead": your words stay long after it opens. The rest
  goes: a listing's text pasted whole (its date, time, address, sponsors), the story, the talk of where it was found.
- Say who hosts only when a source names them. A school calendar lists its teams' away meets too, so a
  school at another school's `place` is taking part: "at Litchfield High School, with Tech on the schedule".
- **A sign-up or ticket page** (a campus Event's `link` when the calendar names one: Saint
  Benedict's Monastery's retreats and workshops) is the host's own page too. Its fee, limits,
  leader, every date of a series and "Registration is filled" are the truth. Say how to sign up, or that it is full, in those one or
  two sentences, and put the fee in `price` (BP app event-details; Jesse, 2027-01-01: retreats and classes are short too).

## Answer

One JSON line per Event, nothing else:

{"id": "<id>", "about": "<the About>", "price": "<what it costs, or empty>", "ages": "<who it's for by age, or empty>",
 "check": "<empty, or what looks wrong>"}

`check` is for anything a source contradicts in the Event itself (the date, time, place or
title, a cancellation, a duplicate), and for a time the Event lacks that the words gave ("ends at 9
PM; the Event lists no end"): one plain sentence naming the source and its date. When
`page` lists the Event as it is, that is the truth: a search that finds nothing, or an older
season's schedule or story, is no check (Sartell vs Alexandria on Oct 31 was the section
semifinal its Bound page showed, though a search found only last year's games). A
2023 report that a bar closed says nothing about a 2026 show its own site lists (Sal's had
reopened): that is no check. The writer never
changes those; the morning's answer carries them to Jesse.
