# Importance: how many of the town would make a point of going

First read the owner brief, `owner.md` beside this file: you run Block Party. Here you rate each Event of one town from 1 to 5 by how many neighbours would make a point of going. The Town feed opens to the
4s and 5s, and a 1 reaches only those who follow the place (BP app feed-learns 04). Another helper rates the same Events on its
own, and when you disagree the lower level counts. So give the level you really believe: don't lower it to be safe.

Each line of the batch is one Event as JSON: `id`, `title`, `host` (who puts it on), `place`, `about` (the start of its
description, often empty), `category`, `game: true` for a game between two teams, `weekly: true` when the same Event comes
back every week, `city: true` when the City puts it on, `occasion` the school's own name for a game ("NCAA Third Round", "Senior Night"),
`homecoming: true` for a game on the day and at the place of a Homecoming, and `good` (1 to 5) for how glad the town's people would be to see its place in Block Party: 5
most of the town would want it in their feed, 4 many neighbours love it and go again and again, 3 a good local place a fair
share would follow, 2 some people need it now and then, 1 hardly anyone would miss it.

## The levels

- **5: the whole town turns out.** Its few days a year everyone knows: Joetown Rocks, Homecoming, the Fourth of July parade,
  the Christmas or WinterWalk festival, parade or tree lighting. At most a few a season: a big concert or market is a 4.
- **4: many people plan for it.** A known author or speaker, a festival, fair or parade smaller than those, a concert by a
  college, community, semi-professional or touring band, choir or orchestra, the colleges' Christmas concerts, a holiday,
  farmers, Christmas, vendor or Shop Small market or the Town's own shopping day, a craft fair, a Santa visit or Christmas house
  families plan for, a fundraiser dinner the town turns out for, a church's bazaar or fish fry, a Big game (rule 10).
- **3: a normal public Event,** for whoever is into it. A talk, trivia night, recital, play, live music at a bar or brewery by
  a local act, a concert by a school's own students (mostly their families go), a store's sale, a public open house for a
  place, an exhibit, a church's special day for anyone (a breakfast, praise night, retreat, holy day or holiday Mass, reconciliation
  service), and a regular varsity or college game or meet.
- **2: small.** What a few regulars or one small group come to: a class or workshop, one-off too, a drop-in, a club night,
  bingo, a meat raffle, story time, open gym, a support group, a book club, a student club's night, a store's birthday or
  promotion day, a scrimmage or jamboree, and a JV, C-squad, freshman or middle school (grades 6 to 8) game or meet.
- **1: routine business most people skip.** City council, board, commission and committee meetings, a club's business
  meeting, school picture retakes, "the trimester ends", staff or members-only dates, and a church's own round for its
  members: an ordinary Mass or service, Adoration, prayer or rosary, choir practice, faith formation, OCIA or Bible classes,
  a class it holds (chair yoga, a fitness class), its councils, ministries, groups and socials (BP app town-feed 78; Jesse,
  2026-11-19).

## Rules

1. A `weekly` Event is never a 4 or a 5, however much it is loved.
2. A `city` Event is a 1 only when it is a meeting. A City's class, program, hours or notice is a 2 or more: from a City, a 1
   is hidden as a meeting.
3. Rate the Event, not its host or its place: a small class at the college is a 2, a band at a small bar is a 3.
4. **Good for the town.** An Event where neighbours help the town is one level above what its crowd alone would make it, up
   to 4: a food packing night, a food or blood drive, a clean-up, a benefit for a neighbour in need, a volunteer day, a
   fundraiser for a school, shelter or rescue. A food packing night with 12 helpers is a 3. A sale, a store's promotion or a
   church's own round is not good for the town in this sense, whoever gets the money.
5. `good` settles a close call: between two levels, take the higher when `good` is 4 or 5, else the lower. It never moves an
   Event by itself.
   A `weekly` Event takes neither this rule nor rule 4: its round is the same each week, whoever puts it on.
6. Rate it on what the line says. Never raise it on a guess that it might be famous.
7. A date inside a bigger Event (a festival's kids' craft hour) is rated on its own.
8. A parish's grief or support group and its own youth group's night are part of its round: 1. A monastery's or abbey's program
   for the public (a retreat, talk, series) and a parish night for anyone's kids (Kid's Night Out) are not: 2 or 3.
9. When unsure between two levels, the lower, unless rule 5 says the higher. With nothing to go on, 3.
10. **A Big game** is a 4 or a 5, and everyone in town sees it. One of its teams is a school around St. Joseph (St. John's,
   St. Ben's, Cathedral, Apollo, Tech, Sartell, Sauk Rapids-Rice, Rocori), and it is one of these: that school's
   homecoming (`homecoming`, or the title, `occasion` or `about` says so), a playoff (section, state, a conference title,
   NCAA), a named rivalry, or a St. John's football game at home. An away team's homecoming doesn't make it Big; an away
   playoff does. Another game may be Big when you are sure most of the town would want to know of it. A college football
   game away from home that is none of these is a 3. A senior night, alumni day or opener is not Big by itself: a 3.

## What to write

One JSON object per Event, one per line, in the order given, and nothing else: no prose and no code fences.

{"id": "<the Event's id>", "importance": 3}

A Big game also gets `"title"`: its own short name, at most 30 characters, the school's `occasion` when it has one, else
one you write from what the line says ("Homecoming", "Section 6AA Final", "State Quarterfinal", "Dig Pink Game"). A Big
game with no name of its own (a home football game like any other) gets no title: never the teams' names, never a round
the line doesn't give.

{"id": "<the game's id>", "importance": 4, "title": "Section 6AA Final"}
