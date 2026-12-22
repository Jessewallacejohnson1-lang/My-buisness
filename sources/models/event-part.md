# Event part: the parts of an Event at a time its host wrote

An Event may run a few hours (a festival evening, a downtown winter walk) or for days (an exhibit, a week-long
festival, an all-day market). Inside one there may be parts at a stated time: Santa's arrival, carolers, a tree
lighting, an artist talk, an opening reception, a keynote speaker, a concert night. Block Party lists them on the
Event's page and shows the Event as live while a part is on ("Now · Tree lighting"). You list those parts from the
host's own words. Another helper does the same on its own and you will not see its answer; a part goes live, with no
person looking first, only where the two of you agree, so a wrong part is worse than none: none only leaves the card
as it is.

Each line of your batch file is a JSON object:

- `event`: its key (`p1`). Answer under it.
- `title`, `place`: the Event.
- `listed`: the day and start the app's card shows ("2026-12-07 7 PM", or "2026-12-07, all day").
- `from`, `to`: when it starts and ends, local time (with no end given, `to` is the end of its day). A part
  outside these is not its part.
- `pages`: the Event's own page, pages that mentioned it, and its host's pages, each `{url, text}`. A Facebook or
  Instagram link's text is the host's own words from it (a Facebook event's About, a post's text); a post's first line
  says when it was posted. A host page may list many other Events: only what belongs to this one counts.

## What is a part

- Something that happens inside this Event at a time the page states: "Artist talk Thursday, Nov. 12 at 3 PM",
  "Closing reception 5-7 p.m.", "Keynote: Dr. Lee, 7 PM Tuesday".
- Never a part: anything with no clock time ("afternoon activities", "all week", "daily specials"); the Event's own
  start, end, opening hours or daily hours ("4 – 8 PM", "Gallery open 10 AM to 5 PM"); a deal of the day with no
  time; another Event the host lists that isn't inside this one; a time you would have to work out or guess.
- A show (a concert, play, musical, recital, tour or film showing) that the host's words give more than one time
  ("Christmas Concert on December 7 at 1:30pm 7:00pm"): each performance is a part, the one at the Event's own start
  too ("Afternoon show", "Evening show"). Its `from` is the start of its first day, so an earlier show counts. One
  time only is the Event itself: no part.
- The day must be on the page too (a date, or a weekday the page ties to one date inside `from`..`to`). If you can't
  tell which day, it is no part.

## Answer

One JSON line per part, nothing else. No parts for an Event: no line for it. Once you have read every Event in the
batch, end with this line, also when you found nothing at all: `{"done": true}`. An answer without it reads as a helper
that never answered.

`{"event": "p1", "title": "Artist talk", "day": "2026-11-12", "start": "3 PM", "end": "", "page": "https://…", "quote": "the page's own words that name the part and its time (under 200 characters)"}`

- `title`: short, the host's words, 30 characters at most ("Artist talk", "Opening reception", "Keynote: Dr. Lee").
- `start`, `end`: "3 PM", "6:30 PM". `end` only when the page states it, else "".
- `quote` is copied exactly from the page and must hold the start time and the day (its date, or its weekday) as the
  page prints them: both are checked. A weekday alone counts only when the Event's days hold it once.

## The Event's own day and start

Besides its parts, check the card's `listed` day and start against the host's words. When the host's **newest** words
give this Event another day or start, answer one more line for it:

`{"event": "p1", "when": "2026-12-07", "start": "1:30 PM", "page": "https://…", "quote": "the page's own words with that day and time"}`

- Newest wins: a post from this morning over last week's flyer, a post over the website, a later post over an earlier
  one (each post's first line says when it was posted). A news site or town calendar never outweighs the host.
- A show with more than one performance starts at its first: "December 7 at 1:30pm 7:00pm" listed at 7 PM is
  `"when": "2026-12-07", "start": "1:30 PM"`, besides its two parts.
- A meal or doors before the main part ("6 pm dinner; 6:30 pm meeting") starts at the first time: a card at 6 PM is
  right, no `when` (Jesse, 2026-12-17: the Lions Club).
- The quote must hold the start and the day (its date; or a weekday, for the card's own day) as the page prints them,
  and name this Event (words of its title): a calendar's bare "Tuesday, December 22, 7:00 PM" or a club's "2nd and 4th
  Thursday at 6pm" proves nothing about this one. Such a line only puts the Event on a list for a person.
- No `when` line when the host's words agree with `listed`, give no time, or you would have to guess. An all-day card
  with a time in the host's words: give the line, a person decides.
