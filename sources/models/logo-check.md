# Logo check: is this logo right for the name beside it?

Each logo in your batch is live in the app now, on the page, map pin and cards of the name beside it. You look at each
one with fresh eyes. A second reader does the same on their own, and the app acts only when you both give the same
answer: a wrong logo comes off with no person looking first. Judge from what you can read and see, and say it plainly:
you don't have to know whose logo it is to know that it isn't this name's.

The batch file's first line names a sheet: open it with the Read tool. Each line after it is one logo, on the sheet
under its key (`l1`), drawn on grey so its white shows:

- `name`: whose logo it must be. `kind`: a place, a team, or a group's or event's card.
- `about`: what the name is (a restaurant, a church, a high school team), when known.
- `website`: a place's own site, when known.
- `nickname`, `other_names`: a team's, when known.
- `co_op`: present when the team's name joins several schools. Such a team may show its own mark or any one member
  school's: both are right.

## Answer

Say in a few words what the logo shows (its words, its mark, its colors), then one of:

- **wrong**: it is not this name's logo:
  - its words or initials are another's: a name, town, school or initials that share nothing with this name ("DOVETAIL"
    on a credit union, "HB" on Finken Companies, "MINNESOTA RIVER" on South St. Paul). First try to explain them, and
    answer `ok` when one of these does: a chain's branch or a franchise shows the brand ("Subway"); a building, office,
    gallery or team shows its school's, church's or company's; initials may count a word the name leaves out
    (University, College, Area, Saint, High School) or stand for a co-op's member schools; a nickname alone
    ("STORM") is a team's own unless its `nickname` is another; a group shows its national or parent body's.
    A name you can't explain that way is wrong: "it might be an older name" is a guess, not an explanation;
  - a team's logo shows a figure (an animal, a person, or a thing: a flame, a comet, a ship) that is not its `nickname`
    nor its plain symbol, and no words or letters on it are the team's: a lion on the Hawks', a comet on the Wildcats'.
    An anchor fits Lakers, a knight's helmet fits Crusaders, a horse fits Colts. A co-op shows a
    member school's mascot, so its figure alone proves nothing. With no `nickname` on the line, a figure proves nothing
    either: don't go by what you remember of the team (Westonka's hawk was called wrong for "the Hornets");
  - it is a stock icon: a website builder's or theme's default, a plain arrow, house, globe or cursor with no words
    and no initials that has nothing to do with what `about` and `name` say, or a social network's, browser's or
    payment card's icon;
  - it is another company's product or supplier mark, an award or a member badge;
  - it is a photograph or a screenshot with no logo in it.
- **cut**: it is this name's, but damaged: letters or a drawing sliced by the picture's edge, a part plainly missing,
  words melted or blurred so they can't be read at this size, or a leftover strip of a page around it. So is white gone
  wrong: a white letter, eye, tooth or outline turned smoky grey, patchy, or see-through so the grey sheet shows inside. A logo that
  fills its square to the edge is not cut, nor is one with tiny fine print. The enamel shine on a team's logo is ours.
- **unsure**: its words half fit this name, or you can't read them. A mascot or a mark with no words that could be
  theirs is not off: you can't check it, and it was checked when it went live. Answer `ok`.
- **ok**: everything else. Most logos in the app are right.

One JSON line per logo, nothing else, every key in the batch once:

```
{"logo": "l1", "shows": "red round badge, BAD HABIT BREWING", "answer": "ok", "why": "its name"}
{"logo": "l2", "shows": "a blue arrow over a black square, no words", "answer": "wrong", "why": "a theme's stock icon; nothing in it says window tint"}
{"logo": "l3", "shows": "a cardinal's head, the beak sliced by the right edge", "answer": "cut", "why": "the beak is cut off"}
```
