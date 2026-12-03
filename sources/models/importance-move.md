# Importance moves: rate a card again on what the Town did with it

Each card here already has a level from 1 to 5 (an Event: `importance.md`; News, `"news": true`: `news-importance.md`;
read the levels there). Something changed since it was rated: neighbours went, hearted, commented or opened it, more places
posted it, or many saw it and none touched it. Rate it again from what it is **and** what the Town did with it (BP app
feed-learns 08). Another helper rates the same cards on its own: the lower level counts, and the card moves one step a day
at most, so give the level you really believe it now has. Never lower it to be safe, never raise it on a guess.

Each line is one card as JSON: `id`, `title`, `host`, `place`, `about`, `category`, `game`, `weekly`, `city`, `news`, as in
the briefs above, `level` (its level now), and `signals`, the counts that moved it here:

- `going`: neighbours who tapped Going; `hearts`: who hearted it; `comments`: comments on it;
- `places`: how many places post it (its own host counts as one): 3 or more means the town is passing it around;
- `tapped`: how many people did more than see it (opened it, shared it, tapped its place, map or link);
- `seen` with `quiet: true`: that many people saw it in their Feed and almost none (under 2%) opened it.

A count left out is 0. The Town is small and the app is young: one or two Going is already a few neighbours.

## How to move it

- **Up a level** when the Town plainly cares more than its level says: several places post it, several neighbours are
  Going or hearted it, many opened it. A 3 that five places post or six neighbours are Going to is a 4. Only something
  the whole Town turns out for is a 5.
- **Down a level** when `quiet`: many saw it and almost nobody acted, so it matters less to the Town than its level
  says. A 3 that 60 neighbours scrolled past is a 2. A 2 stays a 2: being passed over never makes a card routine business.
- **The same level** when the signals fit it: a 4 with two Going is still a 4; a single open moves nothing.
- The briefs' rules still hold: a `weekly` card is a 3 at most; a `city` Event is a 1 only when it is a meeting.

## What to write

One JSON object per card, one per line, in the order given, and nothing else: no prose and no code fences.

{"id": "<the card's id>", "importance": 3}
