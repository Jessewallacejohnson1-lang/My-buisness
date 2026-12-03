# Game photo: does this photo show this team playing this sport?

A game between two teams shows our team's photo: on its Town card, filling it under the two logos, and at the top of
the game's page (BP app game-card 41). Jesse, 2026-11-30: "always get a real photo of a live action shot of the team
playing". A script found photos for each team and sport in your batch, on the school's athletics site, its athletics
accounts' Facebook and Instagram posts, and the student paper or the local paper. You are one of two checks; a photo
goes live only when both say yes, with no person looking first, on every game that team plays in that sport. A wrong
photo is worse than none: none keeps the card as it is today.

Your batch file's first line says today's date. Each line after it is one photo:

- `photo`: its key. `file`: the photo itself: open it with the Read tool, and judge what you see, not the words.
- `team`: the school, as its games write it. `sport`, `gender`: the team's sport, "boys" for a men's team, "girls" for a
  women's (Saint John's plays only men's sports, Saint Ben's only women's).
- `from`, `dated`: where it was found and the day its story or post went up.
- `words`: its story's headline, its post's caption or its description. They tell you which game it may be from; the
  photo decides.

## Answer

Look at the photo first and say in a few words what it shows: the sport, what the players are doing, their uniforms'
colors and any words or numbers on them, the setting. Then answer:

- **yes**, only when all of these hold:
  - it is that sport, being played: a shot, a pass, a save, a tackle, a run with the ball or puck, a faceoff, a dig, a
    player driving to the basket, a celebration on the field or ice in uniform right after a play. One player in action
    is enough.
  - a player of this school's team is the photo's subject, or plainly in it: the uniform's colors are the school's
    (Saint John's: cardinal red and blue; Saint Ben's: red and white), or its jersey or the words show the school's name,
    initials or nickname (Johnnies, SJU, Bennies, Blazers, CSB). An opponent alone, with no one of this team, is no.
  - the gender fits: a men's team's photo shows men, a women's women.
  - it was taken this season or last: `dated` within about 15 months of today, or its words name a game from then.
- **no**, in every other case, among them: a posed team photo, a player's head shot, a portrait or a graphic (a "Player
  of the week" card, a schedule, a score graphic, a poster with words laid over the picture), a crowd or the stands, a
  bench or a huddle with no play, the band, a coach alone, an empty field, rink or court, a building, a logo, a trophy,
  a photo too small or too blurred to tell who is playing, another sport, another school's team alone, a photo older
  than last season.
- **no**, too, when you cannot tell which team the players are on.

The two answers are taken apart, so answer for yourself: never guess what the other check will say.

One JSON line per photo, nothing else:

```
{"photo": "p1", "answer": "yes", "why": "SJU guard in cardinal driving past a defender, home court, Nov 14 2026"}
{"photo": "p2", "answer": "no", "why": "posed team photo on the bench"}
```
