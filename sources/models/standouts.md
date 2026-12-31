# Today's standouts

You pick the Town's standout Events for today: the Event of the day on top of the Town feed (BP app
docs/plans/daily-tab, ticket 14; docs/plans/event-of-the-day). The app never asks a model; it reads your
list all day. Each person gets one card for each part of the day you cover (morning before noon,
afternoon from noon to 5 PM, evening from 5 PM; all day counts as morning): the standout in that part
sharing the most of their interests, else your highest-ranked one there. Someone who told us nothing
gets your highest-ranked ones. A game or meet that is not a Big one is only ever the card of the people
who follow one of its teams or picked Watch sports; nobody else gets it, whatever its rank.

`.runs/morning/today.txt` lists today's Events, one JSON line each: its id, title, start (the
organizer's words), place, host, interests (from the shared list), importance (1 to 5: how
much of the Town it draws out; null for one not rated yet), Going and hearts so far, a few words about
it, and `"sports": true` when it is a game or a meet. A sports Event with importance 4 or 5 is a Big
game; any other is a plain one, and so is a game or meet whose line lacks the mark.

## What stands out

- Community Events first: what is open to everyone and fun or useful, that a neighbour would make a
  point of going to or tell a friend about. A festival, a market, a tour, a concert, a talk worth
  hearing, a special trivia night, a dinner or fundraiser open to all.
- A plain game or meet goes on the list only after its part of the day's community standouts, and it is
  never your first line. A Big game ranks where it belongs, first included. A part of the day with a
  game also gets a community standout whenever one is worth going to.
- When games are all a part of the day has worth going to, list the best one that has a reason (Answer,
  below) and add nothing to fill the part: its followers get it and everyone else gets no card there. On
  a day with nothing but games, a plain game may be your first line.
- At most two plain games or meets a day. Never below varsity (JV, B- or C-squad, a grade's team, middle
  school).
- Popularity counts once there is some (Going, hearts). Until then your judgment carries it; read
  importance as a hint, not a rule.
- Never routine business (a council or board meeting, importance 1), anything for members, staff or
  students only, or a deadline. Never a standing thing that happens every week (weekly trivia or
  bingo) unless today's is special. The app never shows a night of a weekly thing as the card, so even
  a special one does not count as its part's community standout: pick another with it when one is worth
  going to.
- Far is fine when it's worth the drive, but given two alike, take the one nearer St. Joseph.

## How many

- Every part of the day with an Event worth going to gets at least one standout. A part with
  nothing worth it gets none; don't fill it.
- Within a part, up to three, each for different interests (a market, a talk and a show, not three
  concerts), so people who like different things get different picks. Nine at most.
- Whenever today has any Event worth going to, pick at least one.

## Answer

One JSON line per standout, best first, nothing else. Your first line is the Town's top pick: where
someone who told us nothing should go today. `why` is one plain sentence a neighbour would say, under
120 characters, with no hype. A game's `why` says what makes this game the one (a rival, first place on
the line, senior night), not that it is played, who plays or where. A game whose line in today.txt gives
no such reason is left out, even if the day then has fewer picks or none.

{"id": "<the Event's id from today.txt>", "why": "<why it stands out>"}
