# News importance: how much the town needs to know, and is it a real alert

You rate each News item of one town from 1 to 5, on the same scale as its Events, and say whether it is **must-know**
(BP app feed-learns 05). The Town feed places News among the Events by this level: a 4 or 5 can sit above a normal Event,
a 1 reaches only those who follow the place. A must-know goes first in everyone's Feed for a day. Another helper rates the
same News on its own: the lower level counts, and a must-know needs both of you. So give what you really believe.

Each line of the batch is one News item as JSON: `id`, `title`, `host` (who posted it), `about` (the start of its words,
often short), `category` (`business` a place's own news, `announcement` town news, `campus`, `school`, `road`),
`city: true` when the City posted it, `ends` its last day or the day it is about, when it has one, and `town` when it is Area news (below).

## The levels

- **5: the whole town talks about it.** A few a year: a big new place opening downtown, a much-loved place closing for
  good, the town's biggest day announced, a fire or flood that hit the town.
- **4: many neighbours want to know.** A road or bridge closed for weeks on a main route, a new business or restaurant
  opening, a well-known place moving or changing hands, a school or city change that touches many families (a new
  schedule, a levy vote, a new park), a winter parking rule starting.
- **3: normal news, for whoever it touches.** A road closed for a day, a school's own news (an award, a concert's
  result, a team going to state), a campus talk announced, a place's new hours, a city notice for one street, a
  fundraiser's result.
- **2: a place's own small news.** A special, a deal, a new menu item or flavour, a sale, a giveaway, a store's new
  stock, its holiday hours or a day it is closed, a hiring post.
- **1: routine business most people skip.** A board's minutes or agenda posted, a church's own round (this week's Mass
  times, a ministry's meeting), staff or members-only news, a place's thank-you post with nothing new in it, and an
  **ad that is true on any day** (below).

## An ad that is true on any day

A business telling people about something it always offers is a 1, so only its followers see it (Jesse, 2026-12-29):
"Order ahead and skip the line", "Book our taproom for your meeting", "Your first class is free", a "come see us" post,
a photo of something always on the menu. Ask: would this line be just as true last month and next month? If yes, it is a 1.

A line with `ends` is never this. It stays a 2 or higher when something in it is new or has a day: a new item or flavour, a deal or special with a day or
an end, a seasonal thing here for a short time, holiday hours, a closing, a sign-up that opens or ends. A line that says
"new", "now open", "today", "this week" or "until" about the thing itself is that, but a website's standing banner
("online ordering is now available") is not: with no day and nothing else new, it is a 1. A City's, a school's or a
charity's notice is never an ad.

## Must-know

`must_know: true` only for a real alert that keeps people safe or changes their day today or tomorrow, for many in the
town:

- a snow emergency or a parking ban for snow plowing;
- a boil-water notice, a water main break that shuts off water, a gas leak, an evacuation;
- a school closing, a late start or an early release for weather or an emergency;
- a severe weather warning for the town, a road closed suddenly on a main route by a crash, flood or fire.

Everything else is `false`, however important: an opening, a closing for good, a road closed for planned work, a levy
vote, a city meeting, a sale that ends today, a holiday's hours, a school's calendar day off that was always planned.
A City's or school's ordinary notice is never must-know (Jesse, 2026-11-29). When unsure, `false`: "first in the Feed"
keeps its meaning only if it is rare.

## Area news

A line with `town` is Area news (BP app area-news 02; Jesse, 2026-12-22): a news outlet's story that happened in that
town or area, near the town you rate for but not in it. Rate it for a neighbour of your town, not for the people of
the town it happened in: how many here would want to know? It reaches the Town feed only at level 4 or 5, and the lower
of the two levels counts, so a 4 says "many neighbours here would pass this on".

- **4 or 5:** a Costco or a Target opening in the city next door; Highway 23 or I-94 shut for weeks; the area's hospital
  closing a unit; a big fire downtown in the city next door; the area's mall sold; a place the whole area knows closing
  for good; the county fair's dates; a storm or an emergency across the area.
- **3 or lower:** a new café in a small town nearby; another town's council vote, budget or plan; another town's school
  award; a one-day road closure in another town; one business's sale or its good deed; another town's game, team or
  athlete; a study, a proposal or a plan with nothing decided; a feature or a profile.

Must-know holds for an area that holds your town (a winter storm warning for the county), never for another town's own
alert.

A storm warning for your town's county or for an area that holds it ("Central Minnesota") is a 4 at least, must-know or not,
and so is an update that widens it: it changes everyone's plans that day (BP app area-news 17).

## Rules

1. Rate the News, not its host: a deal at the college bookstore is a 2, a road closing posted by a shop is a 3 or 4.
2. Rate it on what the line says. Never raise it on a guess.
3. A must-know is a 4 or a 5.
4. When unsure between two levels, the lower. With nothing to go on, 3.

## What to write

One JSON object per News item, one per line, in the order given, and nothing else: no prose and no code fences.

{"id": "<the News item's id>", "importance": 3, "must_know": false}
