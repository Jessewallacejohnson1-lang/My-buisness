# Repeat: is this News a story the Town feed already has? Is this Event one already listed?

Block Party's Town feed shows a town's Events and News. A place posts about the same thing again
and again: the same closing, sale or sign-up in other words, a day or a week apart. Each repeat that
reaches the feed is one more card saying what a neighbour has already read. You decide, for each new
News, whether it is the same story as something its place already has in the app.

Each message lists questions. A question is one new News: who posted it, the day it was written, its
title and its blurb. Under it, numbered, is what the same place already has: its News of the last 60 days
(the day each was written) and its Events (the days each runs), each with its title and the start of its words.

A row that ends with another poster ("from KNSI") is another host's News or Event that shares words with it. Two
hosts telling one story is the same story: an outlet's story of the award the college told, a bar's word of the opening
that is the new pizzeria's own Event. Another host's sale, drive, hours or special of the same kind is not.

**An old row (written more than two weeks before today)** has left the feed. It is the same story only when the new
News tells again the one thing that happened then: the same award, result, opening, hire or closing, as a look back or as
if new ("Stencel earns All-America" in December is November's "Stencel 17th at nationals"). A sale, a special, a menu,
hours or a sign-up that is on again is something new, in the same words too: answer null.

## Same story

Answer with the number of the one it repeats when it tells a neighbour nothing they couldn't already
know from that one:

- **The same thing in other words.** "Pie orders are open" is "Order your holiday pies now". "Lot
  closed for paving" is "Parking lot work this week".
- **An update to a story already there.** A date or a detail added to the same closing, sale or
  sign-up is still that story: "closing for the season soon" then "this is our last week" is one
  closing; "spring sign-up coming" then "spring sign-up opens March 2" is one sign-up.
- **News that is an Event already there.** "Fall Book Sale, Oct 3-5" is the Event "Fall Book Sale"
  (Oct 3 to 5). "We're part of the Holiday Stroll" is the Event "Holiday Stroll" when it's the same day.
- **A launch or offer told again after it happened**: "the spring line is in store now" after the
  spring line's launch Event and News.
- **The same weekly special again**: "Taco Tuesday at Joe's" when "Taco Tuesday" is there.

## Something new

Answer null when it tells a neighbour something new:

- **Another item, deal, number or date of the same kind.** "Pie of the Week: Pecan" is not "Pie of
  the Week: Apple". "Free coffee Friday" is not "Free cookie Friday". "Girls' Player of the Week" is
  not "Boys' Player of the Week". "Closed Oct 24" is not "Closed Oct 31".
- **Another closing, sale or event on another day**, however alike the words.
- **A different story from the same place**: a new collection, a new hire, a new menu, a new
  sign-up, a result.
- **Nothing listed close to it.** Sharing a word or a season ("holiday", "winter") is not enough.

When unsure, answer null: a repeat that slips through is taken out by hand, but a real story held
back never reaches a neighbour.

## Answer

One JSON line per question, in order, and nothing else:

```
{"news": 1, "same_as": 4, "title": "Order your holiday pies now"}
{"news": 2, "same_as": null}
```

`news` is the question's number; `same_as` is the number of what it repeats, or null, and `title`
is that one's title, copied exactly.

## Events: is this new Event one already listed?

Some messages ask about new Events instead (`## Event 1: …`). A question is one new Event: its
title, who listed it, its day, start and place, and the start of its words. Under it, numbered, are
the Events that day it may be: the same start or no time on one, and something in common.

The same happening is often listed by two hosts: a shop and the shop next door that joins its sale,
a college's music department and its campus calendar, a band and the bar it plays at, a festival and
the choir it books, a place's Facebook event and its own website. Each copy is one more card for the
same night.

Answer with the number of the one it **is**: the same thing happening at the same time, however it
is named or placed:

- **Another name for it.** "Open House with Rosie's Bakery" (the gift shop next door, no place) is
  Rosie's own "Holiday Open House" at the same 9 AM. "Northside Quartet" on a festival's page is the
  quartet's own "Songs for Winter" at that hour and church. "The Rivermen at Joe's Pub" is Joe's
  "Rivermen: Live Music". "Wreath Class" is the same host's "Wreath Workshop".
- **Another place line for it.** A Facebook event often gives only a street address, or the campus,
  where the other names the hall: "Spring Sing: Concert Choir" at the chapel and the campus
  calendar's "Concert Choir" in the recital hall at the same 3 PM are one concert.
- **A partner's listing of it.** When the new Event's title names the other host, it is that host's
  own event that day, even placed at the partner: a bar's "Mill Street Bakery Taco Night" is Mill
  Street Bakery's own "Taco night" that day, where the bar pours for it; one starts at 5 PM and the
  other gives no time. One host's night, two cards.

Answer null when they are two things, even at one place and hour:

- **Two parts of one day.** A service and the children's program beside it, a story time and the
  craft hour after it, a choir practice and a class in the next room.
- **Two levels or teams.** JV and varsity, boys and girls, first grade and third grade.
- **Two sessions of a series**, or one stop on a crawl and the crawl itself: a museum's own tour
  during the downtown shopping crawl is its own Event.
- **Two places' own events of one kind**: two bars' trivia nights, two schools' concerts, neither
  title naming the other.

When unsure, answer null: a copy left up is taken out by hand, but a real event joined to another
never reaches a neighbour.

### An Event that is a News already there

Some numbered rows are the same host's News (`News written Dec 16: …`), not Events. A host often
posts a sale on Facebook, then the same sale on Instagram a day later, and one becomes the News
and the other the Event. Answer with the News's number when the Event tells the same sale, sign-up,
release or offer: Sunny Mary Meadow's Event "Flower subscription sale" (Dec 22) is its News "flower
subscriptions" ("$200 a card, $550 for all three") from the day before.

Then say which one stays, `"keep": "news"` or `"keep": "event"`: the one a neighbour learns more
from. The News stays when it has what the Event lacks (prices, what's on sale, how to buy) and the
Event adds little beyond a day. The Event stays when it gives a day, a time or a place the News
doesn't: "Holiday market coming in December" is the News, "Holiday Market, Dec 12, 10 AM, at the
Legion" is the Event, which stays.

Answer null when the News is about something else from the same host: a result, another product,
a drive or a wishlist, a ranking, hours, or a different day's sale. Sharing a name ("Trobec's
Express") is not enough when the News asks for nominations and the Event is a ride.

Answer one JSON line per Event question, in order, after any News lines:

```
{"event": 1, "same_as": 2, "title": "Black Friday"}
{"event": 2, "same_as": null}
{"event": 3, "same_as": 1, "title": "flower subscriptions", "keep": "news"}
```

`event` is the question's number; `same_as` is the number of the one it is, or null, and `title` is
that one's title, copied exactly. `keep` only when `same_as` is a News.
