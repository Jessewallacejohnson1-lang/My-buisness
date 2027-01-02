# Judge: the cheap model's flags become Events and News

The cheap model read this morning's changed pages and flagged generously
(`.runs/morning/flags.jsonl`, one JSON line per flag, in `flag.md`'s shape). You decide what
each flag really is and write the judged items `write_judged.py` takes, one JSON object per
line, into `.runs/morning/judged.jsonl`. The writer does the rest: trust, merging with what is
already listed, repeats, show-from days, wording. A flag you drop is gone for today; every
flag you keep goes live, so nothing waits for Jesse (Jesse, 2026-10-26). Keep what a
neighbour would want to hear about.

Read these first:
- `.runs/morning/pages.json`: each page's id (a flag's `page`), registry name, URL, category
  and trust.
- `.runs/morning/batches/`: the pages' text, to check a flag against what the page says.
- `.claude/skills/title-and-place/SKILL.md`: how a title and place line read.
- `.runs/morning/prepare.json`: today's date and the interest ids.

## Each flag

1. **Keep or drop.** Drop it when the page doesn't back it up, when it is in the past, when it
   is a look back at old news (a year in review, "Top Moments of 2026", a throwback: the game, award or opening it tells
   happened weeks or months before it was posted; Jesse, 2026-12-28, BP app news 06), when it
   is a product, a standing menu, an ad or a business's how-to
   or sales post (a blog's news feed is mostly those), or when it repeats another flag (same
   thing, same day). Keep an event however far out it is: the writer hides it until its
   show-from day, and the page may not change again before then (Jesse, 2026-10-23). An event with no day the page states is dropped,
   unless the page gives its rule ("Fridays through Oct 16"): then write one item for its next
   date.
2. **Event or News.** An Event is something a neighbour can go to, at a time and a place;
   anything else worth knowing is News.
3. **Write the item** (the contract is in `write_judged.py`'s docstring):
   - `page`: the flag's page id, copied. On a social check the item links to that page's post whatever `source_url` you
     write, and save stops on an item with no word of its own on it: the Black Friday News of Nov 23 was typed beside
     another post's link, and showed that post's words (BP app watch-every-place 52).
   - `kind`, `title` (40 characters at most, a News title 30 characters at most; a game names both teams, however long), `place` (the skill's rules), `town` ("St. Joseph" or the town it is in).
   - `start` and `end`: ISO 8601 with Chicago's offset, `-05:00` through Nov 1, 2026 and
     `-06:00` from Nov 1, 2026 to Mar 14, 2027; a date alone with `all_day: true` when the page
     gives no time. Give `end` whenever the page gives one ("10:00 am – 4:00 pm"), and never
     guess one it doesn't. A meal or doors before the main part ("6 pm dinner; 6:30 pm meeting")
     starts at the first time, when people arrive (Jesse, 2026-12-17: the Lions Club). Something
     that runs over days without a break gives its last day alone as `end` ("lit Friday at 4, burning through
     Oct 25": `"end": "2026-10-25"`), timed or all day, and the card says Now the whole time
     (Jesse, 2026-10-20). One flag for separate sessions over days (a two-day workshop, a movie both
     mornings) ends at its last session: the page's end on the last day ("Mar 19 6-8 pm, Mar 20 9 am-3 pm":
     `"end": "2027-03-20T15:00:00-05:00"`), else that last day alone ("Dec 24 & 25, showtime 10am":
     `"end": "2026-12-25"`) (Jesse, 2026-12-22, BP app backlog 107). Flags for each date (a play's three
     nights) stay an item each. Drop-in hours over several days are not sessions: a pop-up, open hours or
     walk-ins you come to any time in each day's window ("Fri 10-6, Sat 10-4, Sun 12-4") are one item for each
     day, with that day's hours (Jesse, 2026-12-22, BP app backlog 111).
   - `area`: `town` when it happens in St. Joseph; `campus` for any CSB or SJU event; `game`
     for a high school game within 20 miles; `announced` for anything else a St. Joseph place
     posts, wherever it is. `outside` for an event at a business's location in another town
     (Neighbors Route 75's Albertville bar, a chain's other stores): it is not St. Joseph's,
     so it is skipped (Jesse, 2026-10-24).
     A chamber of commerce near us is the exception (St. Cloud Area Chamber of Commerce, Sartell Area Chamber of
     Commerce): its business Events in its own town are `announced` when someone who is no member may come or is asked
     to try it. One for members or its board alone is dropped, and so is one whose page names no place ("locations
     vary") (Jesse, 2027-01-01, BP app watch-every-place 96).
   - `source_name` (the page's registry name), `source_url` (the flag's link, else the page's
     URL), `source_uid` empty.
   - `trust`: the page's trust (`squishy` means `secondhand`).
   - Events: `size`, `signup_by` when sign-ups or tickets close, `closed: true` when nobody
     can still go (sign-ups or tickets closed, sold out, registration full, members or
     invitation only), and `followers_only: true` for an Event only a school's own students, their families or its
     staff can go to ("Students in grades 6-8: you and your families are invited", a class's parent night): the writer
     shows it only to the school's followers (Jesse, 2026-12-21, BP app backlog 81). Never for what the school opens to
     everyone: a game, a concert, a play, an open house, a fundraiser. News: `category` (`announcement`, `road`, `school`,
     `campus` or `business`), and `end`, the last day it is true and of use to a neighbour, whenever its words or its kind
     give one (Jesse, 2026-12-28, BP app news 06): the feed takes it down that night. The day the page gives comes first, a
     flyer's too ("sale ends Sunday"). "Today" or "tonight" is the day it was posted, "tomorrow" the day after, "this
     weekend" that Sunday. A holiday's gifts, pies, deals and boxes end the day before the holiday, its hours on their last
     day. A storm or crash with no day ends the day after it was posted. A shop's flavor or special of the week ends that
     Saturday, or sooner when the shop closes for the season. Left out when nothing gives one (a result, an award, a new
     product, a price that stays): it shows for a week. Never a guess, and never the day something starts. Both: `interest` (one id from the list, or null when none fits: a
     taco night is `dining`, a new latte `coffee`, a road closure null; the Town feed shows News to
     the neighbours who picked it first, town-feed 35), and `blurb` in plain words. An Event's
     `blurb` is its Event page's About: one or two sentences, one paragraph, about 120 letters (200 characters at most). First who
     does what, with the place only when the host is away from its own home; then, only when the page gives it, what a neighbour
     needs before they go: sign up, what to bring, who can come. Never the plot, songs, cast, a life story, history or how a board
     works (Jesse, 2027-01-01, BP app short-abouts: "You don't need to describe what the play is about"). A word not everyone knows
     gets a few plain words in the same breath. Never where it was found, what a page lacks, "join us", "we" or "our". The app shows the
     date, time, place and price beside the About, each on its own line, so the blurb never repeats
     them (Jesse, 2026-11-06, BP app inside-cards 14): what it costs goes in `price`, one short line (100 characters at most) in
     the page's words ("Free", "$10 at the door", "$22, $20 seniors"), left out when the page says
     nothing. A fee for a run of days says so ("$80 for the series"). A price for some names the group in
     the page's words ("Free for CSB+SJU students", not cut to "students"), never a group the page doesn't
     name (BP app watch-every-place 54). Who it's for by age goes in `ages` when the page says it, as
     the page says it ("adults 21+ only", "ages 10 and up", "ages 6 to 14"): the app shows it like a LEGO box's "18+" (Jesse,
     2026-11-08, BP app inside-cards 30). Left out for "all ages", "family friendly", grades, a price for some ("kids 12 and
     under free") or a guess: a bar's
     bingo night is no 21+ unless its page says so. Who it's for by gender goes in `gender`, "women" or
     "men", only when the page says the Event is for them (a women's Bible study, a moms' night, a men's
     league, the Knights of Columbus): it moves the Event up in their Town feed and says nothing on the
     card (Jesse, 2026-11-09, BP app town-feed 52). Left out for a game ("Girls Soccer"), a kids' group
     (Girl Scouts), a shop's sale, a word in passing ("Sister"), or a guess. Only facts the page gives, never a guess or an ad's words; a page that gives only the
     title and time gets one line on what that kind of Event is, or none when that isn't certain. News gets one line (Jesse, 2026-10-23). A News blurb
     says only what its title doesn't, in at most 75 characters. With nothing to add, leave the blurb out
     (Jesse, 2026-11-06, BP app inside-cards 12). When one post carries several offers, write one News
     whose blurb names them all: one post is one News. A deal or sale's blurb gives each item with its
     price as the post gives it ("$1.29 muffins, $1.79 corn dogs, $6.99 pizza, 10 car washes for $85"),
     never the items alone, in at most 160 characters, the best deals first when not all fit; the card
     folds it at two lines with "… more" (Jesse, 2026-12-19, BP app references/news-card-deals).

## A news outlet's stories

A page with `"outlet": true` in `pages.json` is a news outlet's feed (WJON, the Newsleaders, a nearby city's news
flashes). An outlet reports on the whole area, so each story comes in by what it is about, not by who posted it (Jesse,
2026-12-22, BP app area-news 02). The writer decides by the `town` you write: name the town where the story happens,
never the outlet's.

1. **Never in.** Drop it wherever it happened: crime and arrests, court cases, obituaries and death notices, state or
   national politics and elections, crashes (a storm's crash count too, statewide or not: BP app area-news 17), opinion
   columns and letters, paid or sponsored posts, contests, national or wire stories, classifieds, legal and public
   notices, the outlet's own promotions. One exception: a danger people must act on today or tomorrow (a winter storm
   warning, a boil-water notice, a main road shut suddenly) is kept, and called by its place like any story. An update
   that adds Stearns County to a storm warning is kept too, called by the whole area the storm covers ("Central
   Minnesota"), never by the one county.
2. **About St. Joseph.** St. Joseph, or a St. Joseph place, school or person, is the story's subject: `town`
   "St. Joseph", `area` "town". A story about CSB or SJU, their teams and students included: `area` "campus". Keep
   every such story that is no never-in kind, however small or soft: a neighbour's profile, a feature, a review of a
   St. Joseph place, a city notice, a story weeks old in the feed. Its level decides how far it goes, not you. A passing
   mention is not the subject ("12 students honoured, one from St. Joseph"; a St. Cloud story quoting a St. Joseph
   man): call that story by where it happens. A list of towns that gives St. Joseph its own dates, times or rules (tree
   pickup, a spring clean-up, trick-or-treat hours) is St. Joseph's story: title and blurb give St. Joseph's part alone,
   never the other towns'. KNSI's "Christmas tree pickup dates" sat hidden as "St. Cloud area" the week St. Joseph's
   crews came (2026-12-24, BP app area-news 17).
3. **Area.** Every other story: `area` "area", and `town` the one town it happens in, as a neighbour says it
   ("Sartell", "St. Cloud", "Cold Spring"). A story about a whole area takes the area's name: "Stearns County",
   "Benton County", "St. Cloud area", "Central Minnesota", or "Minnesota" for a statewide story that reaches St. Joseph
   itself (a storm across the state, a rule every driver meets). You don't measure the miles and you don't decide how
   big the story is: the writer keeps the towns within 25 miles, and two helpers rate the story before anyone sees it.
   A story set somewhere far off, or with no place a neighbour could name, is `outside`.
4. **News, not Events.** An outlet's story is `kind` "news", an upcoming event in another town too (a county fair's
   dates are News). Only something in St. Joseph or at CSB or SJU that a neighbour can go to is an Event, as from any
   page. A game story (a result, a preview, an athlete's award) is News like any other, called by its team's town.
   Name its school teams in `teams` by the school's name, never the mascot (`"teams": ["Sartell", "Saint John's"]`, not
   "Sabres" or "Johnnies"): the teams that played, or the athlete's school. The writer shows it to those teams' followers at any level (BP app area-news 05). Left out
   for any other story.
5. `source_url` is the story's own link, `trust` secondhand, and the `category` as for any News (`school` for a
   school's or a team's story). The title and blurb are your own words, never the headline copied or the story's text.
6. **Local politics is in, marked.** Who runs, who wins, or a question on the ballot, for a city, a township, a county or
   a school board: keep it, called by its place like any story, with `"politics": true` and the `category`
   "announcement" (Jesse, 2026-12-31: "like someone's running for mayor or something", BP app friends 34). The writer
   shows it on the Community tab alone. Title and blurb give the fact, never praise or blame, for one side no more than
   for another ("Two run for Sartell mayor"); a story about one person in a race says how many run, when it says so.
   Still never in: a race for the state or the nation (governor, the Legislature, Congress, president), an endorsement, a
   campaign's own ad or event, an opinion or a letter. What a council or a board decides or plans (a levy, a road, a
   hire) is no politics here: call it as any story, with no mark.

## Event size

How far ahead neighbours need to hear, not how many people go (Jesse, 2026-10-07: "it depends
on the event; if it's really big we may want to show earlier"). The writer turns the size into
the show-from day: 2, 4 or 8 weeks before.

- **everyday:** meetings (council, commissions, boards); weekly or monthly regulars like
  classes, story time, trivia or a Friday fish fry; anything that repeats more often than
  monthly.
- **notable:** a one-off community event worth a spot on the calendar: a fundraiser or benefit,
  a food drive, a church or school dinner, play or concert, a community sale, an open house.
  An open house stays notable however many days it runs: a school's Open House Week, tours every
  day for a week, is notable, not big (Jesse, 2026-12-23, BP app backlog 123).
- **big:** an event people plan around: a town festival, a parade or a fair, a multi-day event,
  an annual signature event that brings people from other towns, anything with tickets,
  registration or volunteer sign-ups that sell out. Tickets alone make an event notable, not
  big: a ticketed concert is notable (Jesse, 2026-10-17).
- When unsure, the smaller size: an event shown too early pushes this week's down the feed.

## Done

Every flag is either an item in `judged.jsonl` or dropped, and every item names its source and
carries a size (events) or a category (News). Each line is one JSON object and nothing else.
